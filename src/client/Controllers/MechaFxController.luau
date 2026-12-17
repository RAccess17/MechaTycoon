--!strict
-- Visual effects on every deployed Frame. For now: the body's aim pose
-- (docs/direccion-arte.md, "Armas a dos manos"). A Frame holds its weapon in Rest, raises it
-- to Fire on its first shot and lowers it again WeaponPoses.HOLD seconds after the last one.
-- Its chassis tilts at the hip toward the pilot's vertical aim (AimPitch, from the
-- simulation), and in Fire the weapon turns the rest of the way.
--
-- The blend and the split come from Logic/WeaponPose and the bones from Simulation/ArmPose,
-- the same code the server uses for the hitboxes. The pilot's own Frame is drawn like any other
-- (hidden from them by CameraController); what they see is the cockpit viewmodel
-- (ViewmodelController), a copy of its arms and weapon posed here in its weapon's cockpit grip
-- (ArmPose.cockpit, framed by WeaponPoses.VIEWMODEL) and turned with the pilot's eye
-- (ArmPose.tiltAroundEye). Each shot kicks the weapon back and up along its
-- barrel (Logic/Recoil, the weapon's recoil in Data/Weapons) on every client, and on other
-- Frames it also rocks the chassis back and turns the shoulders, shuddering a different way each
-- shot so sustained fire never freezes the body; the server's hitboxes never see the kick. Here it only turns joints
-- (Motor6D.Transform: not simulated, never replicated). The hitboxes are welded to the chassis
-- and the bones (FrameBuilder), so on this client they follow what it draws, and the shots it
-- reports hit what it sees.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArmPose = require(ReplicatedStorage.Shared.Simulation.ArmPose)
local CameraController = require(script.Parent.CameraController)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local DestructionFxController = require(script.Parent.DestructionFxController)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local LegsController = require(script.Parent.LegsController)
local Recoil = require(ReplicatedStorage.Shared.Logic.Recoil)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponPose = require(ReplicatedStorage.Shared.Logic.WeaponPose)
local WeaponPoses = require(ReplicatedStorage.Shared.Data.WeaponPoses)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local MechaFxController = {}

local Attr = FrameSimulation.Attr

type Tracked = {
	root: BasePart,
	source: BasePart, -- the movement Root whose attributes drive it: `root`, or the viewmodel's Frame's
	eye: Vector3?, -- the viewmodel only: its Vista on its Root, to draw the cockpit grip
	cockpit: CFrame?, -- the viewmodel only: its cockpit grip, worked out once
	rig: ArmPose.Rig,
	pose: WeaponPose.State,
	recoil: Recoil.State,
	shots: number?, -- last Shots seen, to kick once per new shot
	applied: number?,
	appliedPitch: number?,
	appliedKick: number?,
	appliedSway: CFrame?,
	appliedBody: CFrame?,
	appliedStance: CFrame?,
	appliedRun: number?,
	-- What the arms were last solved for: the same again needs no solve.
	solvedAlpha: number?,
	solvedPitch: number?,
	solvedFire: CFrame?,
	solvedRun: number?,
	solvedTwist: number?,
	solvedAt: number,
	-- The chassis's shoulder joints (ShoulderR, ShoulderL), which a destroyed Frame's arms hang
	-- from (Destruction.ARM_HANG). ArmPose leaves them at rest, so nothing else writes them.
	hang: { { joint: Motor6D, side: number } },
	hung: number?, -- the collapse the arms were last hung for
}

local tracked: { [Model]: Tracked } = {}

-- The viewmodel's cockpit grip: its weapon framed by the shooters' composition rules
-- (WeaponPoses.VIEWMODEL, or the weapon's own in WeaponPoses.COCKPIT), from where its Boca sits
-- on its Montaje. The copy is rebuilt when the weapon changes, so this is worked out once.
local function cockpitGrip(entry: Tracked, eye: Vector3): CFrame?
	if entry.cockpit then
		return entry.cockpit
	end
	local weapon = (entry.root.Parent :: Model):FindFirstChild("Weapon")
	local weaponRoot = weapon and weapon:IsA("Model") and weapon.PrimaryPart
	local montaje = weaponRoot and weaponRoot:FindFirstChild("Montaje")
	local boca = weaponRoot and weaponRoot:FindFirstChild("Boca")
	if not (montaje and montaje:IsA("Attachment") and boca and boca:IsA("Attachment")) then
		return nil
	end
	local weaponId = entry.source:GetAttribute(Attr.Weapon)
	local framing = if type(weaponId) == "string" then WeaponPoses.COCKPIT[weaponId] else nil
	entry.cockpit = ArmPose.cockpit(
		entry.rig,
		eye,
		framing or WeaponPoses.VIEWMODEL,
		montaje.CFrame:PointToObjectSpace(boca.Position)
	)
	return entry.cockpit
end

-- Dummy Frames of the development stress test (StressService.DUMMY_TAG): no player, same pose.
local DUMMY_TAG = "FrameDummy"

local function shoulderJoints(character: Model): { { joint: Motor6D, side: number } }
	local joints = {}
	local chassis = character:FindFirstChild("Chassis")
	for _, side in { { "ShoulderR", 1 }, { "ShoulderL", -1 } } do
		local joint = chassis and chassis:FindFirstChild(side[1] :: string, true)
		if joint and joint:IsA("Motor6D") then
			table.insert(joints, { joint = joint, side = side[2] :: number })
		end
	end
	return joints
end

-- A destroyed Frame's arms hang down from the shoulders as it collapses (DestructionFxController).
local function hangArms(entry: Tracked)
	local collapse = DestructionFxController.collapse(entry.root.Parent :: Model)
	if collapse <= 0 and entry.hung == nil then
		return
	end
	entry.hung = collapse
	local down = math.rad(Destruction.ARM_HANG) * collapse
	local out = math.rad(Destruction.ARM_SPREAD) * collapse
	for _, hang in entry.hang do
		local joint = hang.joint
		local turn = CFrame.Angles(0, 0, hang.side * out) * CFrame.Angles(-down, 0, 0)
		joint.Transform = joint.C0.Rotation:Inverse() * turn * joint.C0.Rotation
	end
end

local function step(entry: Tracked, now: number)
	if entry.eye == nil then
		hangArms(entry)
	end
	local shots = entry.source:GetAttribute(Attr.Shots)
	local count = if type(shots) == "number" then shots else 0
	if entry.shots and count > entry.shots then
		for shot = math.max(entry.shots + 1, count - 2), count do
			Recoil.kick(entry.recoil, now, Recoil.sideOf(shot))
		end
	end
	entry.shots = count
	local weapon = Weapons[entry.source:GetAttribute(Attr.Weapon) :: string]
	local kick = if weapon
		then Recoil.amount(entry.recoil, now, GameFeel.RECOIL_RISE, weapon.recoil.recover, GameFeel.RECOIL_MAX)
		else 0
	local shudder = if weapon then Recoil.side(entry.recoil, now, GameFeel.RECOIL_RISE, weapon.recoil.recover, 1) else 0
	local lowered = FrameSimulation.weaponLowered(entry.source)
	local alpha = if entry.eye
		then WeaponPose.stepCockpit(entry.pose, lowered, now)
		else WeaponPose.step(entry.pose, count, now, lowered)
	local aim = entry.source:GetAttribute(Attr.AimPitch)
	-- The viewmodel rides the camera, which already turns with the aim.
	local pitch = if entry.eye == nil and type(aim) == "number" then aim else 0
	local sway = if entry.eye then CameraController.weaponSway() else nil
	-- Other Frames' torsos sway with their steps (LegsController); the own cockpit does not.
	local body = if entry.eye then nil else LegsController.torso(entry.root.Parent :: Model)
	if body and weapon and kick ~= 0 then
		-- Each shot rocks the chassis back at the hip and turns the shoulders, the stock's back.
		local r = weapon.recoil
		local wobble = math.rad(r.torsoShudder) * shudder
		body *= CFrame.Angles(math.rad(r.torsoPitch) * kick, -math.rad(r.torsoYaw) * kick + wobble, wobble * 0.5)
	end
	-- Running they lean into the run's stance, as the server tilts their hitboxes.
	local stance = if entry.eye then nil else LegsController.stance(entry.root.Parent :: Model)
	-- and carry the weapon across the chest (WeaponPoses Run); the own cockpit keeps its view.
	local run = if entry.eye then 0 else LegsController.run(entry.root.Parent :: Model)
	-- The joints keep their Transform until it changes, except on the viewmodel: it is anchored
	-- and ViewmodelController.place puts its parts from the Transforms written here each frame.
	if
		entry.eye == nil
		and entry.applied == alpha
		and entry.appliedPitch == pitch
		and entry.appliedKick == kick
		and entry.appliedSway == sway
		and entry.appliedBody == body
		and entry.appliedStance == stance
		and entry.appliedRun == run
	then
		return
	end
	entry.applied = alpha
	entry.appliedPitch = pitch
	entry.appliedKick = kick
	entry.appliedSway = sway
	entry.appliedBody = body
	entry.appliedStance = stance
	entry.appliedRun = run
	local chassisPitch, weaponPitch = WeaponPose.splitPitch(pitch)
	local fire: CFrame? = nil
	local twist = 0
	if entry.eye then
		-- The viewmodel: everything turns with the eye, in the weapon's cockpit grip.
		ArmPose.tiltAroundEye(entry.rig, entry.eye, pitch, sway)
		fire = cockpitGrip(entry, entry.eye)
		weaponPitch = 0
	else
		twist = ArmPose.twist(alpha)
		ArmPose.tilt(entry.rig, chassisPitch, body, stance, twist)
	end
	if weapon and kick ~= 0 then
		-- Back along the barrel (+Z in the grip, the muzzle is at -Z) and muzzle up.
		local recoil = weapon.recoil
		fire = (fire or ArmPose.GRIP_FIRE)
			* CFrame.new(0, 0, recoil.kickBack * kick)
			* CFrame.Angles(math.rad(recoil.kickPitch) * kick, 0, 0)
	end
	-- The arms keep their joints until solved again: only when their pose changed, and for a
	-- Frame far from the camera at most ARM_SOLVE_FAR_RATE times a second.
	if
		entry.solvedAlpha == alpha
		and entry.solvedPitch == weaponPitch
		and entry.solvedFire == fire
		and entry.solvedRun == run
		and entry.solvedTwist == twist
	then
		return
	end
	if entry.eye == nil and entry.solvedAlpha ~= nil then
		local camera = workspace.CurrentCamera
		local far = camera and (camera.CFrame.Position - entry.root.Position).Magnitude > GameFeel.ARM_SOLVE_RANGE
		if far and now - entry.solvedAt < 1 / GameFeel.ARM_SOLVE_FAR_RATE then
			return
		end
	end
	entry.solvedAlpha, entry.solvedPitch, entry.solvedFire = alpha, weaponPitch, fire
	entry.solvedRun, entry.solvedTwist, entry.solvedAt = run, twist, now
	for _, name in ArmPose.ARMS do
		ArmPose.apply(entry.rig, name, ArmPose.bones(entry.rig, name, alpha, weaponPitch, fire, run, twist))
	end
end

local function update()
	local now = os.clock()
	local seen: { [Model]: boolean } = {}
	local frames: { Model } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(frames, player.Character)
		end
	end
	for _, dummy in CollectionService:GetTagged(DUMMY_TAG) do
		if dummy:IsA("Model") then
			table.insert(frames, dummy)
		end
	end
	local function track(character: Model, source: BasePart, eye: Vector3?)
		local root = character.PrimaryPart
		if root == nil or source:GetAttribute(Attr.Weapon) == nil then
			return
		end
		seen[character] = true
		local entry = tracked[character]
		if entry == nil or entry.root ~= root then
			local rig = ArmPose.read(character)
			if rig == nil then
				return
			end
			ArmPose.remember(rig)
			if eye then
				-- The viewmodel's shoulders sit ahead and down (ViewmodelController): its Rest grip,
				-- the weapon lowered while running, goes with them.
				local shift = WeaponPoses.VIEW_SHOULDERS
				ArmPose.shiftShoulders(rig, Vector3.new(0, shift.y, shift.z))
			end
			entry = {
				root = root,
				source = source,
				eye = eye,
				rig = rig,
				pose = WeaponPose.new(),
				recoil = Recoil.new(),
				shots = nil,
				applied = nil,
				appliedPitch = nil,
				appliedKick = nil,
				appliedSway = nil,
				appliedBody = nil,
				appliedStance = nil,
				appliedRun = nil,
				solvedAt = 0,
				hang = shoulderJoints(character),
				hung = nil,
			} :: Tracked
			tracked[character] = entry
		end
		step(entry :: Tracked, now)
	end
	for _, character in frames do
		local root = character.PrimaryPart
		if root then
			track(character, root, nil)
		end
	end
	local view, eye = ViewmodelController.step()
	local own = Players.LocalPlayer.Character
	if view and eye and own and own.PrimaryPart then
		track(view, own.PrimaryPart, eye)
		ViewmodelController.place()
	end
	for character in tracked do
		if not seen[character] then
			tracked[character] = nil
		end
	end
end

function MechaFxController.Init() end

function MechaFxController.Start()
	-- After the cockpit camera (Camera + 1), which the viewmodel rides; before WeaponFx (Camera +
	-- 3), so a tracer starts at the muzzle where it is drawn and the shot's raycast meets the arm
	-- hitboxes where the arms are drawn.
	RunService:BindToRenderStep("MechaFx", Enum.RenderPriority.Camera.Value + 2, FrameBudget.wrap("MechaFx", update))
end

return MechaFxController
