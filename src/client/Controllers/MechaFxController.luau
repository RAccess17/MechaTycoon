--!strict
-- Visual effects on every deployed Frame. For now: the body's aim pose
-- (docs/direccion-arte.md, "Armas a dos manos"). A Frame keeps its weapon up, in Fire, and lowers it to Rest only
-- to run or at ease.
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

-- An ability (Data/Abilities) raises the left arm for the Tactical, on every screen and in the
-- server's hitboxes. In the pilot's own view it takes the weapon away, both arms with it, instead of
-- lowering it to Rest, and the Shoulder's launcher comes into the corner, kicks at each launch and
-- goes away again (RAccess17, 2026-12-21).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local ArmPose = require(ReplicatedStorage.Shared.Simulation.ArmPose)
local CameraController = require(script.Parent.CameraController)
local FallingPieces = require(script.Parent.Parent.FallingPieces)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local HandJoints = require(ReplicatedStorage.Shared.Simulation.HandJoints)
local LegsController = require(script.Parent.LegsController)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local Recoil = require(ReplicatedStorage.Shared.Logic.Recoil)
local ReloadFx = require(script.Parent.Parent.ReloadFx)
local Reloads = require(ReplicatedStorage.Shared.Data.Reloads)
local ShoulderMount = require(ReplicatedStorage.Shared.Simulation.ShoulderMount)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)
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
	leftHand: HandJoints.Hand?,
	reload: ReloadFx.State?,
	open: number, -- how open a reload has the left hand
	motor: number, -- how fast a reload turns its barrels, 0 to 1
	reloading: boolean, -- drawn on the last frame
	own: boolean, -- this player's Frame, itself or its cockpit copy
	bones: { [ArmPose.ArmName]: ArmPose.Bones }, -- as last solved, before the ability's move
	raise: number, -- 0 to 1, the left arm up (Ability.reach)
	launcher: number, -- 0 to 1, the weapon away for the launcher
	unfolded: number, -- 0 to 1, the launcher from the back to over the shoulder (Ability.unfold)
	punch: number, -- 0 to 1, the left arm in a melee blow, and how far stretched (Logic/Melee.pose)
	reach: number,
	pod: Motor6D?, -- the launcher's joint on the chassis
	lamps: { BasePart }, -- on the launcher, one for each shot left
	lit: number?, -- how many are on
	barrels: Motor6D?, -- a rotary weapon's turning barrels
	turned: number, -- radians they have turned
	launches: number?, -- last ShoUses seen
	launchedAt: number, -- os.clock() of the last one
	appliedRaise: number?,
	appliedAway: number?,
	appliedPod: CFrame?,
	steppedAt: number,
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

local KICK_TIME = 0.07 -- seconds a launch's kick takes to fade to a third

-- How far the launcher is kicked back now, in studs: each projectile of the salvo as it leaves.
local function launcherKick(entry: Tracked, now: number): number
	local uses = entry.source:GetAttribute(Attr.ShoUses)
	local count = if type(uses) == "number" then uses else 0
	if entry.launches and count > entry.launches then
		entry.launchedAt = now
	end
	entry.launches = count
	local ability = Abilities[entry.source:GetAttribute(Attr.Shoulder) :: string]
	local salvo = ability and ability.salvo
	if salvo == nil then
		return 0
	end
	local since = now - entry.launchedAt
	local index = if salvo.interval > 0
		then math.min(
			math.floor(since / salvo.interval),
			salvo.count + FrameSimulation.systemOf(entry.source).salvo - 1
		)
		else 0
	local kick = salvo.kick * math.exp(-(since - index * salvo.interval) / KICK_TIME)
	return if kick > 0.01 then kick else 0
end

-- How many of the launcher's lights are on now (Logic/Ability.lamps).
local function lampsLit(entry: Tracked, now: number, lamps: number): number
	local ability = Abilities[entry.source:GetAttribute(Attr.Shoulder) :: string]
	local salvo = ability and ability.salvo
	local cooldown = entry.source:GetAttribute(Attr.ShoCd)
	if ability == nil or salvo == nil or type(cooldown) ~= "number" then
		return lamps
	end
	local system = FrameSimulation.systemOf(entry.source)
	local ready = Ability.readiness(cooldown, ability, system.cooldown)
	return Ability.lamps(lamps, salvo.count + system.salvo, salvo.interval, now - entry.launchedAt, ready)
end

-- Puts the arms where the ability wants them, on top of the pose they were solved for.
local function moveArms(entry: Tracked, raise: number, away: number)
	local offset = WeaponPoses.AWAY
	for _, name in ArmPose.ARMS do
		local bones = entry.bones[name]
		if bones == nil then
			continue
		end
		if entry.eye then
			if away > 0 then
				bones =
					ArmPose.moveInView(entry.rig, entry.eye, bones, Vector3.new(offset.x, offset.y, offset.z) * away)
			end
			if name == "ArmL" then
				bones = ArmPose.raiseInView(
					entry.rig,
					entry.eye,
					bones,
					raise,
					FrameSimulation.guardOf(entry.source) ~= nil
				)
				bones = ArmPose.punchInView(entry.rig, entry.eye, bones, entry.punch, entry.reach)
			end
		elseif name == "ArmL" then
			bones = ArmPose.raise(entry.rig, bones, raise, FrameSimulation.guardOf(entry.source) ~= nil)
			bones = ArmPose.punch(entry.rig, bones, entry.punch, entry.reach)
		elseif FrameSimulation.guardOf(entry.source) then
			bones = ArmPose.stow(entry.rig, bones, raise)
		end
		ArmPose.apply(entry.rig, name, bones)
	end
	-- Off the foregrip, for a blow or the Tactical, the left hand is a fist.
	if entry.leftHand then
		local fist = math.max(raise, entry.punch)
		if fist > 0 then
			HandJoints.pose(entry.leftHand, "Fist", fist)
		else
			HandJoints.pose(entry.leftHand, "Open", entry.open)
		end
	end
end

-- Where the left hand takes a new magazine from: beside the left hip, the arm hanging, its palm to the thigh.
local HIP = Vector3.new(-8, -9, -0.5) -- studs from the chassis's Root, for arms of size 1
local HIP_TURN = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.new(0, 0.15, -1).Unit)

-- The weapon's reload as it goes on this Frame, and its sounds.
local function stepReload(entry: Tracked, seconds: number): ReloadFx.Pose?
	local state = entry.reload
	if state == nil then
		return nil
	end
	local left = entry.source:GetAttribute(Attr.Reload)
	local t = if type(left) == "number" and left > 0 and seconds > 0 then math.clamp(1 - left / seconds, 0, 1) else nil
	if t == nil and state.t == nil then
		return nil
	end
	local weapon = (entry.root.Parent :: Model):FindFirstChild("Weapon")
	local grip = weapon and weapon:FindFirstChild("Montaje", true)
	local at = if grip and grip:IsA("Attachment") then grip.WorldCFrame else entry.root.CFrame
	local inside = entry.eye ~= nil
	local hip = if inside
		then nil
		else at:Inverse() * entry.rig.chassisRoot.CFrame * CFrame.new(HIP * entry.rig.scale) * HIP_TURN
	local pose =
		ReloadFx.step(state, t, seconds, ArmPose.foregrip(entry.rig), at, inside, entry.own and not inside, hip)
	entry.open = if pose then pose.open else 0
	entry.motor = if pose then pose.motor else 0
	if pose and pose.knocked then
		if inside then
			CameraController.addTrauma(Reloads.KNOCK.trauma)
			SoundController.play(Sounds.RELOAD_KNOCK, Sounds.OWN_VOLUME)
		elseif not entry.own then
			SoundController.playAt(Sounds.RELOAD_KNOCK, entry.root.Position, Sounds.NEAR)
		end
	end
	return pose
end

local function step(entry: Tracked, now: number)
	local dt = math.min(now - entry.steppedAt, 0.1)
	entry.steppedAt = now
	entry.raise = Ability.reach(entry.raise, FrameSimulation.tacticalBusy(entry.source), dt)
	entry.launcher = Ability.reach(entry.launcher, FrameSimulation.shoulderBusy(entry.source), dt)
	local raise, launcher = WeaponPose.ease(entry.raise), WeaponPose.ease(entry.launcher)
	local drawn, reach, turn = FrameSimulation.blowPose(entry.source)
	local punch = WeaponPose.ease(drawn)
	local struck = entry.punch ~= punch or entry.reach ~= reach
	entry.punch, entry.reach = punch, reach
	local away = math.max(raise, launcher, punch)
	local podKick = launcherKick(entry, now)
	local shoulderId = entry.source:GetAttribute(Attr.Shoulder) :: string
	entry.unfolded =
		Ability.unfold(entry.unfolded, FrameSimulation.shoulderBusy(entry.source), Abilities[shoulderId], dt)
	local unfolded = WeaponPose.ease(entry.unfolded)
	if entry.eye then
		ViewmodelController.placeLauncher(unfolded, podKick)
		ViewmodelController.showUpperArm(punch > 0)
	elseif entry.pod then
		local chassisId = entry.source:GetAttribute(Attr.Chassis) :: string
		local at = ShoulderMount.at(chassisId, shoulderId, entry.rig.scale, unfolded, podKick)
		if entry.appliedPod ~= at then
			entry.appliedPod = at
			entry.pod.Transform = at
		end
	end
	local lamps = if entry.eye then ViewmodelController.launcherLamps() else entry.lamps
	if #lamps > 0 then
		local lit = lampsLit(entry, now, #lamps)
		if lit ~= entry.lit then
			entry.lit = lit
			ShoulderMount.light(lamps, lit)
		end
	end
	local rotary = Weapons[entry.source:GetAttribute(Attr.Weapon) :: string]
	local trigger = entry.source:GetAttribute(Attr.Spin)
	local spin = math.max(if type(trigger) == "number" then trigger else 0, entry.motor)
	if entry.barrels and rotary and rotary.spin and spin > 0 then
		-- One barrel per shot at full speed.
		entry.turned = (entry.turned + dt * spin * rotary.fireRate * 2 * math.pi / rotary.spin.barrels) % (2 * math.pi)
		entry.barrels.Transform = CFrame.Angles(0, 0, entry.turned)
	end
	local moved = struck or entry.appliedRaise ~= raise or entry.appliedAway ~= away
	entry.appliedRaise, entry.appliedAway = raise, away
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
	-- An ability takes it out of its own pilot's view instead of lowering it.
	local alpha = WeaponPose.step(entry.pose, FrameSimulation.weaponCarried(entry.source), now)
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
	if body and turn ~= 0 then
		body *= ArmPose.blow(entry.rig, turn) -- all its weight goes behind the fist
	end
	local held = FrameSimulation.weaponOf(entry.source)
	local reload = stepReload(entry, if held then held.reloadTime else 0)
	local reloading = reload ~= nil or entry.reloading -- once more after it ends, to put all in its place
	entry.reloading = reload ~= nil
	-- Running they lean into the run's stance, as the server tilts their hitboxes.
	local stance = if entry.eye then nil else LegsController.stance(entry.root.Parent :: Model)
	-- and carry the weapon across the chest (WeaponPoses Run); the own cockpit keeps its view.
	local run = if entry.eye then 0 else LegsController.run(entry.root.Parent :: Model)
	-- The joints keep their Transform until it changes, except on the viewmodel: it is anchored
	-- and ViewmodelController.place puts its parts from the Transforms written here each frame.
	if
		entry.eye == nil
		and not moved
		and not reloading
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
		twist = ArmPose.twist(entry.rig, alpha)
		ArmPose.tilt(entry.rig, chassisPitch, body, stance, twist)
	end
	if weapon and kick ~= 0 then
		-- Back along the barrel (+Z in the grip, the muzzle is at -Z) and muzzle up.
		local recoil = weapon.recoil
		fire = (fire or ArmPose.placement(entry.rig, "Fire"))
			* CFrame.new(0, 0, recoil.kickBack * kick)
			* CFrame.Angles(math.rad(recoil.kickPitch) * kick, 0, 0)
	end
	-- The arms keep their joints until solved again: only when their pose changed, and for a
	-- Frame far from the camera at most ARM_SOLVE_FAR_RATE times a second.
	if
		not reloading
		and entry.solvedAlpha == alpha
		and entry.solvedPitch == weaponPitch
		and entry.solvedFire == fire
		and entry.solvedRun == run
		and entry.solvedTwist == twist
	then
		if moved then
			moveArms(entry, raise, away)
		end
		return
	end
	if entry.eye == nil and entry.solvedAlpha ~= nil then
		local camera = workspace.CurrentCamera
		local far = camera and (camera.CFrame.Position - entry.root.Position).Magnitude > GameFeel.ARM_SOLVE_RANGE
		if far and now - entry.solvedAt < 1 / GameFeel.ARM_SOLVE_FAR_RATE then
			if moved then
				moveArms(entry, raise, away)
			end
			return
		end
	end
	entry.solvedAlpha, entry.solvedPitch, entry.solvedFire = alpha, weaponPitch, fire
	entry.solvedRun, entry.solvedTwist, entry.solvedAt = run, twist, now
	for _, name in ArmPose.ARMS do
		entry.bones[name] = ArmPose.bones(
			entry.rig,
			name,
			alpha,
			weaponPitch,
			fire,
			run,
			twist,
			reload and reload.carry,
			reload and reload.hand
		)
	end
	moveArms(entry, raise, away)
end

local updatedAt = 0
local function update()
	local now = os.clock()
	FallingPieces.step(now - updatedAt)
	updatedAt = now
	local seen: { [Model]: boolean } = {}
	local frames: { Model } = {}
	for _, player in Pilots.all() do
		local frame = Frames.of(player)
		if frame then
			table.insert(frames, frame)
		end
	end
	for _, dummy in CollectionService:GetTagged(DUMMY_TAG) do
		if dummy:IsA("Model") then
			table.insert(frames, dummy)
		end
	end
	local ownFrame = Frames.of(Players.LocalPlayer)
	local ownRoot = ownFrame and ownFrame.PrimaryPart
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
				local shift = rig.hold.viewShoulders.right
				ArmPose.shiftShoulders(rig, Vector3.new(0, shift.y, shift.z) * rig.scale)
			end
			local pod = character:FindFirstChild("ShoulderMount", true)
			local barrels = character:FindFirstChild("BarrelSpin", true)
			local weaponModel = character:FindFirstChild("Weapon")
			local shoulder = character:FindFirstChild("Shoulder")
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
				leftHand = HandJoints.read(
					character:FindFirstChild("ArmL") or character,
					"ArmL",
					source:GetAttribute(Attr.Weapon) :: string
				),
				reload = if weaponModel and weaponModel:IsA("Model")
					then ReloadFx.new(weaponModel, source:GetAttribute(Attr.Weapon) :: string, rig.scale)
					else nil,
				open = 0,
				motor = 0,
				reloading = false,
				own = source == ownRoot,
				bones = {},
				raise = 0,
				launcher = 0,
				unfolded = 0,
				punch = 0,
				reach = 0,
				pod = if pod and pod:IsA("Motor6D") then pod else nil,
				lamps = if shoulder then ShoulderMount.lamps(shoulder) else {},
				lit = nil,
				barrels = if barrels and barrels:IsA("Motor6D") then barrels else nil,
				turned = 0,
				launches = nil,
				launchedAt = -math.huge,
				steppedAt = now,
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
	local own = Frames.of(Players.LocalPlayer)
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
