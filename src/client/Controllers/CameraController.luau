--!strict
-- First-person cockpit camera (docs/combate-controles.md, "Cámara"). Runs only on render:
-- the camera is local, and the simulation reads where it points through
-- Player:GetCameraState(), which travels with the inputs. The own Frame is hidden with
-- LocalTransparencyModifier (its arms, weapon and Tactical are drawn by ViewmodelController), and the
-- Zoom action narrows the view (Logic/CockpitZoom).
--
-- Feel (Logic/CameraFeel, Data/GameFeel): steps sway the eye down and back up (vertical only, at
-- most 0.3 studs) and shake it a little; landings sink it and shake it; each own shot pushes it
-- back along the view and rolls it (Logic/Recoil). A dash or a jump is not walking: the steps
-- pause and their sway fades out until the Frame is back on its feet. While running, the arms and
-- weapon swing to the side of each step (weaponSway, drawn by MechaFx). Every one of these moves the eye or rolls it around the
-- view, never turns it, so where the camera points (the aim, which the simulation reads) is
-- untouched.
--
-- Mouse look reads UserInputService:GetMouseDelta(): the exact movement since the last
-- frame, consumed on read. This is camera input, not simulation input (the rule in
-- CLAUDE.md); the simulation sees the result through GetCameraState(). An InputAction
-- bound to MouseDelta is not documented to report per-frame deltas, and reading it every
-- render frame doubled or dropped movement. The stick is a level, so its action is fine.
-- Touch look arrives as finger travel in HUD pixels (addTouchLook, from TouchControls).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraFeel = require(ReplicatedStorage.Shared.Logic.CameraFeel)
local CockpitCamera = require(ReplicatedStorage.Shared.Data.CockpitCamera)
local CockpitZoom = require(ReplicatedStorage.Shared.Logic.CockpitZoom)
local CombatInputs = require(ReplicatedStorage.Shared.Simulation.CombatInputs)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local InputController = require(script.Parent.InputController)
local InputTuning = require(ReplicatedStorage.Shared.Data.InputTuning)
local LookSway = require(ReplicatedStorage.Shared.Logic.LookSway)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Melee = require(ReplicatedStorage.Shared.Logic.Melee)
local MeleeData = require(ReplicatedStorage.Shared.Data.Melee)
local Recoil = require(ReplicatedStorage.Shared.Logic.Recoil)
local SettingsState = require(script.Parent.Parent.UI.State.SettingsState)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local CameraController = {}

local MOUSE_SENSITIVITY = 0.002 -- radians per pixel, before the player's Roblox mouse setting
local STICK_RATE = math.rad(220) -- radians per second at full stick
local touchLook = Vector2.zero -- HUD pixels of touch drag since the last frame
local PITCH_LIMIT = math.rad(80)
local STABILIZE_FACTOR = 0.5 -- camera turn rate during stabilization (C7)
local ON_FOOT_FIELD_OF_VIEW = 70 -- Roblox's default, for the avatar's own camera in the base
local player = Players.LocalPlayer
local yaw, pitch = 0, 0
local blowTarget: Vector3? = nil
local smoothEye: Vector3? = nil -- the eye the camera draws from (CockpitCamera.EYE_FOLLOW)
local lastTarget: Vector3? = nil -- where the Root put the eye last frame
local eyeVelocity = Vector3.zero -- the Root's measured velocity, studs/s
local lagVelocity = Vector3.zero -- the planned velocity, eased (GameFeel.ACCEL_VELOCITY_EASE)
local accelLag = 0 -- studs the arms and weapon trail back by (GameFeel.ACCEL_LAG)
local lookSway = LookSway.new() -- the arms and weapon trailing a turn of the view (GameFeel.LOOK_SWAY)
local zoom = CockpitZoom.new()
local steps = CameraFeel.newSteps()
local shake = CameraFeel.newShake()
local recoil = Recoil.new()
local lastShots: number? = nil
local peakFall = 0 -- fastest downward speed since the Frame last stood still, studs/s
local landing = Recoil.new()
local landDepth = 0
local landedAt = -math.huge
local jumpedAt = -math.huge
local rising = false
local stepBlend = 1 -- 0 during a dash or a jump, 1 walking
local downSince: number? = nil -- os.clock() when the own Frame was destroyed
local mouseLook: () -> Vector2
local giveBackCamera: (character: Model) -> ()
local destructionView: (camera: Camera, character: Model, root: BasePart) -> ()
local runBlend = 0 -- 0 not running, 1 running
local weaponSway = CFrame.identity

-- Own Frame parts to hide, every frame: the default camera's TransparencyController rewrites
-- LocalTransparencyModifier on the character each frame, and this step runs after it. All of
-- it: the pilot sees the viewmodel's copy of the arms, weapon and Tactical instead.
local ownParts: { BasePart } = {}
local partsConnection: RBXScriptConnection? = nil

local function trackOwnFrame(character: Model)
	local root = character.PrimaryPart
	if root then
		local _, y, _ = root.CFrame:ToOrientation()
		yaw, pitch = y, 0
	end
	zoom = CockpitZoom.new()
	lookSway = LookSway.new()
	steps = CameraFeel.newSteps()
	shake = CameraFeel.newShake()
	recoil = Recoil.new()
	lastShots = nil
	peakFall = 0
	landing = Recoil.new()
	table.clear(ownParts)
	-- Parts can replicate after CharacterAdded fires, so late ones are added as they arrive.
	local function track(descendant: Instance)
		if not descendant:IsA("BasePart") then
			return
		end
		table.insert(ownParts, descendant)
	end
	for _, descendant in character:GetDescendants() do
		track(descendant)
	end
	if partsConnection then
		partsConnection:Disconnect()
	end
	partsConnection = character.DescendantAdded:Connect(track)
end

-- Whether the Frame stands on something: the simulation's own ground sensor senses a part and
-- the Frame is not moving up or down. The sensor alone is not enough: it reaches below the feet,
-- so it still senses the floor through most of a jump.
local function grounded(character: Model, verticalSpeed: number): boolean
	local manager = character:FindFirstChildOfClass("ControllerManager")
	local sensor = manager and manager.GroundSensor
	return sensor ~= nil
		and sensor:IsA("ControllerPartSensor")
		and sensor.SensedPart ~= nil
		and math.abs(verticalSpeed) < GameFeel.GROUND_SPEED
end

-- Step sway, landing and step shake, and the recoil kick: the eye's offset in camera space, a
-- roll around the view and the vertical step sway in world space.
local function feel(character: Model, root: BasePart, dt: number): (Vector3, number, number)
	local now = os.clock()
	local chassis = MechaParts[root:GetAttribute(FrameSimulation.Attr.Chassis) :: string]
	local stats = FrameSimulation.statsFor(root)

	local velocity = root.AssemblyLinearVelocity
	local onGround = grounded(character, velocity.Y)
	-- A landing is a fall stopping. The controller brakes over a few frames, so the shake comes
	-- from the fastest fall since the Frame last stood still, not from the last frame's speed.
	local fall = math.max(0, -velocity.Y)
	if fall >= GameFeel.GROUND_SPEED then
		peakFall = math.max(peakFall, fall)
	else
		if peakFall >= GameFeel.LAND_MIN then
			local trauma = CameraFeel.landing(peakFall, GameFeel.LAND_MIN, GameFeel.LAND_FULL, GameFeel.LAND_TRAUMA)
			CameraFeel.addTrauma(shake, trauma)
			landing = Recoil.new()
			Recoil.kick(landing, now)
			landDepth = GameFeel.LAND_DIP * trauma / GameFeel.LAND_TRAUMA
			landedAt = now
		end
		peakFall = 0
	end

	-- A takeoff: the Frame starts climbing fast. The arms and weapon come up with the push.
	local climbing = velocity.Y >= GameFeel.JUMP_MIN
	if climbing and not rising then
		jumpedAt = now
	end
	rising = climbing

	local dashLeft = root:GetAttribute(FrameSimulation.Attr.DashLeft)
	local dashing = type(dashLeft) == "number" and dashLeft > 0
	local walking = onGround and not dashing
	stepBlend = CameraFeel.ease(stepBlend, if walking then 1 else 0, GameFeel.STEP_FADE, dt)
	local running = walking and root:GetAttribute(FrameSimulation.Attr.Running) == true
	runBlend = CameraFeel.ease(runBlend, if running then 1 else 0, GameFeel.RUN_SWAY_FADE, dt)

	local sway = 0
	weaponSway = CFrame.identity
	if chassis and chassis.chassisClass and stats then
		local stride = GameFeel.STRIDE[chassis.chassisClass]
		local vx, vz = root:GetAttribute(FrameSimulation.Attr.VelX), root:GetAttribute(FrameSimulation.Attr.VelZ)
		local planned = if type(vx) == "number" and type(vz) == "number" then math.sqrt(vx * vx + vz * vz) else 0
		local measured = Vector3.new(eyeVelocity.X, 0, eyeVelocity.Z).Magnitude
		local speed = math.min(planned, measured * CockpitCamera.STEP_SPEED_SLACK)
		local pace = speed / stats.runSpeed
		-- During a dash or a jump the steps hold their place: no strikes, the sway fades out.
		local struck
		sway, struck = CameraFeel.step(steps, if walking then speed * dt else 0, stride, GameFeel.STEP_BOB, pace)
		sway *= stepBlend
		if struck then
			SoundController.play(Sounds.STEP, Sounds.OWN_STEP_VOLUME / Sounds.STEP.volume)
		end
		if struck and chassis and chassis.chassisClass then
			CameraFeel.addTrauma(shake, GameFeel.STEP_SHAKE[chassis.chassisClass] * math.clamp(pace, 0, 1))
		end
		local side, dip = CameraFeel.runSway(steps, stride)
		-- Walking sways a share of the run's; both fade with the steps (a dash, a jump).
		local share = runBlend + (1 - runBlend) * GameFeel.WALK_SWAY_SHARE
		local k = stepBlend * share * math.clamp(pace, 0, 1)
		weaponSway = CFrame.new(side * GameFeel.RUN_SWAY_SIDE * k, -dip * GameFeel.RUN_SWAY_DIP * k, 0)
			* CFrame.Angles(0, -side * GameFeel.RUN_SWAY_YAW * k, -side * GameFeel.RUN_SWAY_ROLL * k)
	end

	-- Speeding up, the arms and weapon trail back toward the eye; braking, they swing ahead.
	if dt > 0 then
		local vx, vz = root:GetAttribute(FrameSimulation.Attr.VelX), root:GetAttribute(FrameSimulation.Attr.VelZ)
		local planned = Vector3.new(if type(vx) == "number" then vx else 0, 0, if type(vz) == "number" then vz else 0)
		local eased = lagVelocity + (planned - lagVelocity) * (1 - math.exp(-GameFeel.ACCEL_VELOCITY_EASE * dt))
		local accel = (eased - lagVelocity) / dt
		lagVelocity = eased
		local forward = Vector3.new(math.sin(-yaw), 0, -math.cos(yaw)) -- the view's flat forward
		local wanted =
			math.clamp(accel:Dot(forward) * GameFeel.ACCEL_LAG, -GameFeel.ACCEL_LAG_MAX, GameFeel.ACCEL_LAG_MAX)
		accelLag += (wanted - accelLag) * (1 - math.exp(-GameFeel.ACCEL_LAG_EASE * dt))
	end
	weaponSway = CFrame.new(0, 0, accelLag) * weaponSway
	-- Turning, the arms and weapon trail behind the view and bank (Logic/LookSway).
	local trailYaw, trailPitch, trailRoll = LookSway.step(lookSway, yaw, pitch, dt, GameFeel.LOOK_SWAY)
	weaponSway = CFrame.Angles(trailPitch, trailYaw, trailRoll) * weaponSway

	local shots = root:GetAttribute(FrameSimulation.Attr.Shots)
	local count = if type(shots) == "number" then shots else 0
	if lastShots and count > lastShots then
		for _ = 1, math.min(count - lastShots, 3) do
			Recoil.kick(recoil, now)
		end
	end
	lastShots = count
	local weapon = Weapons[root:GetAttribute(FrameSimulation.Attr.Weapon) :: string]
	local push, roll = 0, 0
	if weapon then
		local kick = Recoil.amount(recoil, now, GameFeel.RECOIL_RISE, weapon.recoil.recover, GameFeel.RECOIL_MAX)
		push = weapon.recoil.cameraPush * kick
		-- Alternate the roll each shot so sustained fire shudders instead of leaning one way.
		roll = math.rad(weapon.recoil.cameraRoll) * kick * (if count % 2 == 0 then 1 else -1)
	end

	sway -= landDepth * Recoil.amount(landing, now, GameFeel.LAND_DIP_RISE, GameFeel.LAND_DIP_TIME, 1)
	-- The arms and weapon land late: they keep sinking after the eye and come back after it.
	local late = landDepth * Recoil.envelope(now - landedAt, GameFeel.LAND_WEAPON_RISE, GameFeel.LAND_WEAPON_TIME)
	if late ~= 0 then
		weaponSway = CFrame.new(0, -late * GameFeel.LAND_WEAPON_SHARE, 0)
			* CFrame.Angles(-GameFeel.LAND_WEAPON_PITCH * late / GameFeel.LAND_DIP, 0, 0)
			* weaponSway
	end
	local lift = Recoil.envelope(now - jumpedAt, GameFeel.JUMP_WEAPON_RISE, GameFeel.JUMP_WEAPON_TIME)
	if lift ~= 0 then
		weaponSway = CFrame.new(0, lift * GameFeel.JUMP_WEAPON_LIFT, 0)
			* CFrame.Angles(lift * GameFeel.JUMP_WEAPON_PITCH, 0, 0)
			* weaponSway
	end

	local x, y, r = CameraFeel.shake(shake, dt, GameFeel.SHAKE_DECAY)
	local scale = GameFeel.SHAKE_SCALE * SettingsState.get("shake")
	local offset = Vector3.new(x * GameFeel.SHAKE_OFFSET * scale, y * GameFeel.SHAKE_OFFSET * scale, push)
	return offset, r * GameFeel.SHAKE_ROLL * scale + roll, sway
end

-- While the own Frame is destroyed (Data/Destruction): the camera leaves the cockpit and pulls
-- back behind and above the wreck, looking at it, so the death reads from outside. The mouse,
-- stick and touch still turn it around the wreck; it stops short of walls.
local sightParams = ShotGroups.params(ShotGroups.SIGHT)
function destructionView(camera: Camera, character: Model, root: BasePart)
	local now = os.clock()
	if downSince == nil then
		downSince = now
	end
	for _, part in ownParts do
		part.LocalTransparencyModifier = 0
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = CockpitZoom.fieldOfView(0)
	local mouse = mouseLook()
	local touch = touchLook * InputTuning.TOUCH_LOOK_SENSITIVITY * SettingsState.get("touch")
	touchLook = Vector2.zero
	yaw -= mouse.X * MOUSE_SENSITIVITY * SettingsState.get("sensitivity") + touch.X

	local chassis = character:FindFirstChild("Chassis")
	local center = if chassis and chassis:IsA("Model") then chassis:GetPivot().Position else root.Position
	local t = math.clamp((now - (downSince :: number)) / Destruction.CAMERA_PULL_TIME, 0, 1)
	local pull = 1 - (1 - t) * (1 - t) -- Quad out
	local back = CFrame.fromOrientation(0, yaw, 0)
	local want = center
		+ back:VectorToWorldSpace(Vector3.new(0, Destruction.CAMERA_HEIGHT, Destruction.CAMERA_DISTANCE))
	local reach = want - center
	local hit = Workspace:Raycast(center, reach, sightParams)
	if hit then
		want = center + reach.Unit * math.max(hit.Distance - CockpitCamera.EYE_CLEARANCE, 0)
	end
	local eye = FrameSimulation.eye(root)
	local ahead = eye + CFrame.fromOrientation(pitch, yaw, 0).LookVector * 50
	camera.CFrame = CFrame.lookAt(eye:Lerp(want, pull), ahead:Lerp(center, pull))
end

-- The mouse aims, unless a menu is open: then it is a pointer and turns nothing.
function mouseLook(): Vector2
	local menu = InputController.menuOpen()
	UserInputService.MouseBehavior = if menu then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = menu
	local delta = UserInputService:GetMouseDelta()
	return if menu then Vector2.zero else delta
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local character = Frames.of(player)
	local root = character and character.PrimaryPart
	local context = player:FindFirstChild(CombatInputs.CONTEXT_NAME)
	if camera == nil or root == nil or context == nil then
		return
	end

	if player:GetAttribute(Destruction.DOWN) == true then
		destructionView(camera, character :: Model, root)
		return
	end
	downSince = nil
	for _, part in ownParts do
		part.LocalTransparencyModifier = 1
	end
	-- Zoom: held with the mouse, toggled on gamepad and touch (docs/combate-controles.md).
	local toggle = UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse
	local zoomed = CockpitZoom.step(zoom, CombatInputs.isDown(context, "Zoom"), toggle, dt)
	-- A melee blow comes first: it takes the zoom away and holds the view to how fast the body turns.
	local blow, blowLeft = FrameSimulation.blowOf(root), root:GetAttribute(FrameSimulation.Attr.Melee)
	local phase = if blow and type(blowLeft) == "number" then Melee.phase(blowLeft, blow) else nil
	local drawn, _, blowTurn = FrameSimulation.blowPose(root)
	zoomed *= 1 - drawn
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = CockpitZoom.fieldOfView(zoomed)

	local stabilize = root:GetAttribute(FrameSimulation.Attr.Stabilize)
	local factor = (if type(stabilize) == "number" and stabilize > 0 then STABILIZE_FACTOR else 1)
		* CockpitZoom.sensitivity(zoomed)
	local mouse = mouseLook()
	local stick = CombatInputs.direction(context, "LookStick")
	local touch = touchLook * InputTuning.TOUCH_LOOK_SENSITIVITY * SettingsState.get("touch")
	touchLook = Vector2.zero
	local mouseRate = MOUSE_SENSITIVITY * SettingsState.get("sensitivity")
	local stickRate = STICK_RATE * SettingsState.get("stick") * dt
	local eye0 = root.Position
	local turned = (mouse.X * mouseRate + stick.X * stickRate + touch.X) * factor
	if phase then
		local target = blowTarget
		if target then
			-- Drawn to what the blow is locked on (MeleeController): the look goes there, and with it the Frame.
			local off = (math.atan2(eye0.X - target.X, eye0.Z - target.Z) - yaw + math.pi) % (2 * math.pi) - math.pi
			turned -= math.clamp(off, -MeleeData.LOCK.turn * dt, MeleeData.LOCK.turn * dt)
		end
		local most = (if phase == "Windup" then MeleeData.WINDUP.turn else MeleeData.AFTER.turn) * dt
		turned = math.clamp(turned, -most, most)
	end
	yaw -= turned
	pitch -= (mouse.Y * mouseRate - stick.Y * stickRate + touch.Y) * factor
	pitch = math.clamp(pitch, -PITCH_LIMIT, PITCH_LIMIT)

	-- The eye moves with the Root's velocity every frame and closes the gap to where the Root
	-- puts it, so the physics steps never show (CockpitCamera.EYE_FOLLOW); then it is kept out of
	-- walls (FrameSimulation.eye).
	local target = FrameSimulation.eye(root)
	local eased = smoothEye
	if eased == nil or lastTarget == nil or dt <= 0 or (target - eased).Magnitude > CockpitCamera.EYE_SNAP then
		eased = target
		eyeVelocity = Vector3.zero
	else
		local measured = (target - lastTarget :: Vector3) / dt
		eyeVelocity += (measured - eyeVelocity) * (1 - math.exp(-CockpitCamera.EYE_VELOCITY_EASE * dt))
		eased += eyeVelocity * dt
		eased += (target - eased) * (1 - math.exp(-CockpitCamera.EYE_FOLLOW * dt))
	end
	smoothEye = eased
	lastTarget = target
	local eye = FrameSimulation.eye(root, eased)
	local offset, roll, sway = feel(character :: Model, root, dt)
	local look = CFrame.new(eye + Vector3.new(0, sway, 0)) * CFrame.fromOrientation(pitch, yaw, 0)
	-- The whole body goes behind the fist, and the view with it. In its own axes: the look's yaw stays.
	local lean = if blowTurn > 0 then GameFeel.MELEE_VIEW.back else GameFeel.MELEE_VIEW.ahead
	local share = math.abs(blowTurn) * SettingsState.get("shake")
	offset += Vector3.new(lean.x, lean.y, lean.z) * share
	camera.CFrame = look
		* CFrame.new(offset)
		* CFrame.Angles(math.rad(lean.pitch) * share, 0, 0)
		* CFrame.Angles(0, 0, roll + math.rad(lean.roll) * share)
end

-- Finger travel in HUD pixels at the reference height, consumed on the next frame.
function CameraController.addTouchLook(delta: Vector2)
	touchLook += delta
end

-- What the own melee blow is locked on, in the world, or nil (MeleeController, each frame).
function CameraController.setBlowTarget(at: Vector3?)
	blowTarget = at
end

-- Shakes the cockpit camera (a nearby blast, RocketController). Only moves the eye along its
-- view and rolls it, like every camera shake here, so aim is untouched.
function CameraController.addTrauma(amount: number)
	CameraFeel.addTrauma(shake, amount)
end

-- The run sway of the own Frame's arms and weapon this frame, in the eye's space (MechaFx).
function CameraController.weaponSway(): CFrame
	return weaponSway
end

function CameraController.Init()
	-- Nothing to prepare; everything waits for the Frame in Start().
end

-- Back from a screen with its own camera (the Hangar's, MenuController).
function CameraController.resumeOnFoot()
	if player.Character and not Frames.isFrame(player.Character) then
		giveBackCamera(player.Character)
	end
end

-- On foot in the base (the Character is the avatar): hand the camera and the mouse back to
-- Roblox's own camera, once.
function giveBackCamera(character: Model)
	local camera = Workspace.CurrentCamera
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
	if camera == nil or Frames.isFrame(player.Character) then
		return
	end
	camera.CameraType = Enum.CameraType.Custom
	if humanoid and humanoid:IsA("Humanoid") then
		camera.CameraSubject = humanoid
	end
	camera.FieldOfView = ON_FOOT_FIELD_OF_VIEW
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	if partsConnection then
		partsConnection:Disconnect()
		partsConnection = nil
	end
	table.clear(ownParts)
	smoothEye, lastTarget = nil, nil
end

local function onCharacter(character: Model)
	if Frames.isFrame(character) then
		trackOwnFrame(character)
	else
		giveBackCamera(character)
	end
end

function CameraController.Start()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	RunService:BindToRenderStep(
		"CockpitCamera",
		Enum.RenderPriority.Camera.Value + 1,
		FrameBudget.wrap("Camera", update)
	)
end

return CameraController
