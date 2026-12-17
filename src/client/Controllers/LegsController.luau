--!strict
-- The legs' steps and the body's weight on every deployed Frame (docs/combate-controles.md,
-- "Sensación": feet that plant on the terrain; docs/direccion-arte.md: legs and weight are
-- procedural). Logic/Gait decides where each foot is on the ground plane; here each foot's
-- height comes from a raycast, Logic/LegIK keeps the target inside what the leg can do (reach,
-- the knee's stop, the gap between the feet) and a two-bone solve poses the leg's Hip, Knee and
-- Ankle Motor6Ds. Logic/BodySway moves the Pelvis joint with the steps and gives the torso its
-- lag and lean, which MechaFxController adds to the Waist (LegsController.torso). Running, the
-- body drops into the run's stance (Logic/RunPose; LegsController.stance for the Waist): the
-- pelvis sinks, the torso leans and twists with the steps, and the steps lengthen (Gait).
--
-- Mechanical joints: the knee is a hinge that only bends forward (thigh and shin turn about one
-- shared axis), the hip never twists the leg about itself, and the ankle keeps the foot flat
-- only up to GameFeel.LEG_ANKLE_MAX before the foot tilts with the shin. During a dash no foot
-- lifts off: both feet skid along together a little behind the hips (GameFeel.DASH_FOOT_BACK).
--
-- Drawing only: Motor6D.Transform is never simulated nor replicated. No Animator either: one in
-- the Humanoid would reset every Transform each frame, the arms' aim pose included. The Legs
-- hitboxes ride on the legs Root (FrameBuilder), which neither the steps nor the pelvis move.
-- The own Frame keeps a still body: its cockpit has its own step sway (CameraController).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AirPose = require(ReplicatedStorage.Shared.Logic.AirPose)
local ArmIK = require(ReplicatedStorage.Shared.Logic.ArmIK)
local ArmPose = require(ReplicatedStorage.Shared.Simulation.ArmPose)
local BodySway = require(ReplicatedStorage.Shared.Logic.BodySway)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local DestructionFxController = require(script.Parent.DestructionFxController)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Gait = require(ReplicatedStorage.Shared.Logic.Gait)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local LegIK = require(ReplicatedStorage.Shared.Logic.LegIK)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local RunPose = require(ReplicatedStorage.Shared.Logic.RunPose)

local LegsController = {}

local Attr = FrameSimulation.Attr
local SIDES = { "L", "R" }
local DUMMY_TAG = "FrameDummy" -- StressService.DUMMY_TAG
local POLE_AHEAD = 20 -- studs ahead of the knee: the knees bend forward
-- Bounds on the body pendulum's step length (seconds): a dash or a stop would stretch it out.
local STEP_TIME_MIN = 0.2
local STEP_TIME_MAX = 1.5
local VY_EASE = 25 -- 1/s: how fast the measured vertical speed follows the real one

type Leg = {
	hip: Motor6D,
	knee: Motor6D,
	ankle: Motor6D,
	side: number, -- -1 left, 1 right
	-- Rest pose in the legs Root's space.
	thighRest: CFrame,
	shinRest: CFrame,
	footRest: CFrame,
	ankleInShin: Vector3, -- the ankle in the shin's space
	hinge: Vector3, -- the knee's axis at rest
	pole: Vector3,
	limits: LegIK.Limits,
	ground: Vector3?, -- where the ankle last stood on the ground, pelvis-at-rest space
}

type Tracked = {
	legsRoot: BasePart,
	root: BasePart,
	pelvis: Motor6D,
	pelvisRest: CFrame, -- the Pelvis bone in the legs Root's space, at rest
	legs: { Leg },
	gait: Gait.State,
	params: Gait.Params,
	body: BodySway.State,
	sways: boolean, -- false for the own Frame
	torso: CFrame, -- the torso's sway at the hip, for the Waist
	ankle: number, -- ankle height above the ground, standing
	motion: BodySway.Motion, -- how the legs Root moves, tracked near or far, as the server does
	omega: number, -- the body pendulum's rate, sqrt(gravity / pelvis height)
	support: number?, -- the foot that struck last and carries this step
	since: number, -- seconds since that strike
	run: number, -- blend into the run's stance (Logic/RunPose), as the server keeps it
	stance: CFrame, -- the run's stance at the hip, for the Waist
	resting: boolean, -- the joints hold their rest pose (far away)
	air: AirPose.State, -- the legs off the ground and the body's give on landing
	airborne: boolean, -- off the ground last frame
	lastY: number?, -- legs Root height last frame
	vy: number, -- eased vertical speed, studs/s
	dashing: boolean, -- in a dash last frame
}

local tracked: { [Model]: Tracked } = {}
local lastSpot: { [Model]: Vector3 } = {} -- each Frame's Root last frame (GameFeel.LEGS_TELEPORT)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function motor(parent: Instance?, name: string): Motor6D?
	local found = parent and parent:FindFirstChild(name)
	return if found and found:IsA("Motor6D") then found else nil
end

-- A joint's offset from Part0 to Part1 at rest.
local function restOffset(joint: Motor6D): CFrame
	return joint.C0 * joint.C1:Inverse()
end

local function toVec(v: Vector3): ArmIK.Vec
	return ArmIK.vec(v.X, v.Y, v.Z)
end

local function fromVec(v: ArmIK.Vec): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

-- A rotation whose Y axis runs along the bone and X axis along the knee's hinge.
local function boneBasis(along: Vector3, hinge: Vector3): CFrame
	local y = along.Unit
	local x = hinge - y * hinge:Dot(y)
	if x.Magnitude < 1e-6 then
		x = if math.abs(y.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
		x -= y * x:Dot(y)
	end
	return CFrame.fromMatrix(Vector3.zero, x.Unit, y)
end

local function hingeOf(hip: Vector3, knee: Vector3, ankle: Vector3): Vector3?
	local axis = (knee - hip):Cross(ankle - knee)
	return if axis.Magnitude > 1e-4 then axis.Unit else nil
end

local function rest(entry: Tracked)
	if entry.resting then
		return
	end
	entry.resting = true
	entry.pelvis.Transform = CFrame.identity
	entry.torso = CFrame.identity
	entry.body = BodySway.new()
	entry.support = nil
	entry.air = AirPose.new()
	entry.airborne = false
	for _, leg in entry.legs do
		leg.ground = nil
		leg.hip.Transform = CFrame.identity
		leg.knee.Transform = CFrame.identity
		leg.ankle.Transform = CFrame.identity
	end
end

local function build(character: Model, root: BasePart): Tracked?
	local legsModel = character:FindFirstChild("Legs")
	local legsRoot = legsModel and (legsModel :: Model).PrimaryPart
	local rig = legsModel and legsModel:FindFirstChild("Rig")
	local legsData = MechaParts[root:GetAttribute(Attr.Legs) :: string]
	local stats = FrameSimulation.statsFor(root)
	local pelvis = motor(legsRoot, "Pelvis")
	local pelvisBone = rig and rig:FindFirstChild("Pelvis")
	if not (legsRoot and rig and pelvis and pelvisBone and legsData and legsData.legsType and stats) then
		return nil
	end
	local pelvisRest = restOffset(pelvis)

	local legs: { Leg } = {}
	local homes: { { number } } = {}
	local ankle = 0
	for _, side in SIDES do
		local thigh = rig:FindFirstChild("Thigh" .. side)
		local hip = motor(pelvisBone, "Hip" .. side)
		local knee = motor(thigh, "Knee" .. side)
		local ankleJoint = motor(rig:FindFirstChild("Shin" .. side), "Ankle" .. side)
		if not (hip and knee and ankleJoint) then
			return nil
		end
		local thighRest = pelvisRest * restOffset(hip)
		local shinRest = thighRest * restOffset(knee)
		local footRest = shinRest * restOffset(ankleJoint)
		local hinge = hingeOf(thighRest.Position, shinRest.Position, footRest.Position)
		if hinge == nil then
			return nil -- a leg built straight gives no knee axis
		end
		ankle = footRest.Y + legsRoot.Size.Y / 2
		table.insert(legs, {
			hip = hip,
			knee = knee,
			ankle = ankleJoint,
			side = if thighRest.X < 0 then -1 else 1,
			thighRest = thighRest,
			shinRest = shinRest,
			footRest = footRest,
			ankleInShin = shinRest:PointToObjectSpace(footRest.Position),
			hinge = hinge,
			pole = shinRest.Position + Vector3.new(0, 0, -POLE_AHEAD),
			limits = {
				upper = (shinRest.Position - thighRest.Position).Magnitude,
				lower = (footRest.Position - shinRest.Position).Magnitude,
				reach = GameFeel.LEG_REACH,
				kneeMax = GameFeel.LEG_KNEE_MAX,
				footGap = GameFeel.LEG_FOOT_GAP,
				lateral = GameFeel.LEG_LATERAL,
			},
		})
		local world = legsRoot.CFrame * footRest
		table.insert(homes, { world.X, world.Z })
	end

	local params: Gait.Params = {
		stride = GameFeel.STRIDE[legsData.legsType],
		stance = GameFeel.GAIT_STANCE,
		refSpeed = stats.walkSpeed,
		runStride = GameFeel.RUN_STRIDE[legsData.legsType],
		runSpeed = stats.runSpeed,
		settle = GameFeel.GAIT_SETTLE,
		swingMin = GameFeel.GAIT_SWING_MIN,
		swingMax = GameFeel.GAIT_SWING_MAX,
		lift = GameFeel.GAIT_LIFT[legsData.legsType],
		liftPeak = GameFeel.GAIT_LIFT_PEAK,
		liftTime = GameFeel.GAIT_LIFT_TIME,
	}
	return {
		legsRoot = legsRoot,
		root = root,
		pelvis = pelvis,
		pelvisRest = pelvisRest,
		legs = legs,
		gait = Gait.new(homes),
		params = params,
		body = BodySway.new(),
		sways = character ~= Players.LocalPlayer.Character,
		torso = CFrame.identity,
		ankle = ankle,
		motion = BodySway.newMotion(),
		omega = math.sqrt(Workspace.Gravity / math.max(pelvisRest.Y + legsRoot.Size.Y / 2, 1)),
		support = nil,
		since = 0,
		run = 0,
		stance = CFrame.identity,
		resting = true,
		air = AirPose.new(),
		airborne = false,
		lastY = nil,
		vy = 0,
		dashing = false,
	}
end

local function groundBelow(x: number, top: number, z: number): number?
	local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -60, 0), rayParams)
	return hit and hit.Position.Y
end

--[[
	Poses one leg so its ankle reaches `target` with the foot turned `footTurn`. Both are in the
	space of the pelvis at rest (the legs Root's space as if the pelvis had not moved): the
	solve and the limits use the rest pose as built, and the Pelvis joint carries the hips to
	where the sway put them.
]]
local function pose(entry: Tracked, leg: Leg, target: Vector3, footTurn: CFrame)
	local hipPos = leg.thighRest.Position
	local knee = fromVec(LegIK.knee(toVec(hipPos), toVec(target), toVec(leg.pole), leg.limits))
	local hinge = hingeOf(hipPos, knee, target) or leg.hinge
	if hinge:Dot(leg.hinge) < 0 then
		hinge = -hinge
	end

	local thighTurn = boneBasis(knee - hipPos, hinge) * boneBasis(leg.shinRest.Position - hipPos, leg.hinge):Inverse()
	local thigh = CFrame.new(hipPos) * thighTurn * leg.thighRest.Rotation
	local shinTurn = boneBasis(target - knee, hinge)
		* boneBasis(leg.footRest.Position - leg.shinRest.Position, leg.hinge):Inverse()
	local shin = CFrame.new(knee) * shinTurn * leg.shinRest.Rotation

	-- The foot stays flat while the ankle allows it.
	local restRelative = leg.shinRest.Rotation:Inverse() * leg.footRest.Rotation
	local relative = shin.Rotation:Inverse() * footTurn
	local axis, angle = (restRelative:Inverse() * relative):ToAxisAngle()
	if angle > GameFeel.LEG_ANKLE_MAX then
		relative = restRelative * CFrame.fromAxisAngle(axis, GameFeel.LEG_ANKLE_MAX)
	end
	local foot = CFrame.new((shin:PointToWorldSpace(leg.ankleInShin))) * shin.Rotation * relative

	-- Part1 = Part0 * C0 * Transform * C1:Inverse(); the hip's Part0 is the Pelvis bone at rest.
	leg.hip.Transform = leg.hip.C0:Inverse() * entry.pelvisRest:Inverse() * thigh * leg.hip.C1
	leg.knee.Transform = leg.knee.C0:Inverse() * thigh:Inverse() * shin * leg.knee.C1
	leg.ankle.Transform = leg.ankle.C0:Inverse() * shin:Inverse() * foot * leg.ankle.C1
end

-- The body's sway this frame from the steps and how the Frame moves.
local function sway(entry: Tracked, frame: CFrame, struck: number?, dt: number)
	local _, drop = RunPose.shape(entry.run, GameFeel.RUN_POSE)
	if not entry.sways then
		-- The own Frame: no sway, but its legs still crouch into the run so the long steps fit.
		entry.pelvis.Transform = CFrame.new(0, -drop, 0)
		return
	end
	if struck then
		entry.support, entry.since = struck, 0
	else
		entry.since += dt
	end
	local motion = entry.motion
	local localVelocity = frame:VectorToObjectSpace(Vector3.new(motion.vx, 0, motion.vz))
	local look = frame.LookVector

	local swingSide: number? = nil
	local swing = 0
	local split = 0 -- studs the right foot is ahead of the left
	for i, foot in entry.gait.feet do
		if foot.swing then
			swingSide, swing = entry.legs[i].side, foot.swing
		end
		local home = frame * entry.legs[i].footRest
		local ahead = (foot.x - home.X) * look.X + (foot.z - home.Z) * look.Z
		split += ahead * entry.legs[i].side
	end
	local fullSplit = 2 * entry.params.stride * entry.params.stance
	local speed = math.sqrt(motion.vx * motion.vx + motion.vz * motion.vz)

	-- The pendulum's step: from the last strike to the next, which at this speed comes after
	-- the body travels one step (Gait: reach / stance between strikes).
	local support: number? = nil
	if entry.support then
		local foot = entry.gait.feet[entry.support]
		support = frame:PointToObjectSpace(Vector3.new(foot.x, frame.Y, foot.z)).X
	end
	local travel = Gait.reach(entry.params, speed) / entry.params.stance
	local stepTime = math.clamp(travel / math.max(speed, 1e-6), STEP_TIME_MIN, STEP_TIME_MAX)
	local body = BodySway.step(entry.body, {
		swingSide = swingSide,
		swing = swing,
		pace = speed / entry.params.refSpeed,
		struck = struck ~= nil,
		accelForward = motion.accel,
		turnRate = motion.turn,
		stagger = split / fullSplit,
		support = support,
		phase = entry.since / stepTime,
		stepTime = stepTime,
		omega = entry.omega,
		velocityX = localVelocity.X,
		velocityZ = localVelocity.Z,
		run = RunPose.ease(entry.run),
		drop = drop,
	}, dt, GameFeel.BODY_SWAY)
	entry.pelvis.Transform = CFrame.new(body.pelvisX, body.pelvisY, body.pelvisZ)
		* CFrame.Angles(0, body.pelvisYaw, 0)
		* CFrame.Angles(0, 0, body.pelvisRoll)
	entry.torso = CFrame.new(body.torsoX, body.torsoY, body.torsoZ)
		* CFrame.Angles(body.torsoPitch, body.torsoYaw, body.torsoRoll)
end

local function step(entry: Tracked, dt: number, collapse: number)
	local legsRoot = entry.legsRoot
	local frame = legsRoot.CFrame
	local position = frame.Position

	local homes: { { number } } = {}
	for _, leg in entry.legs do
		local home = frame * leg.footRest
		table.insert(homes, { home.X, home.Z })
	end

	local bottom = position.Y - legsRoot.Size.Y / 2
	local top = position.Y + legsRoot.Size.Y / 2
	local under = groundBelow(position.X, top, position.Z)
	local airborne = under == nil or bottom - under > GameFeel.GAIT_AIRBORNE
	if entry.lastY and dt > 0 then
		-- Quicker than the walking speed's ease: a landing must see how fast it came down.
		local k = 1 - math.exp(-VY_EASE * dt)
		entry.vy += ((position.Y - entry.lastY) / dt - entry.vy) * k
	end
	entry.lastY = position.Y

	-- The end of a dash settles the body by the speed it carried (a run-dash sinks more).
	local dashLeft = entry.root:GetAttribute(Attr.DashLeft)
	local dashing = type(dashLeft) == "number" and dashLeft > 0
	if entry.dashing and not dashing and not airborne then
		AirPose.settle(entry.air, math.sqrt(entry.motion.vx ^ 2 + entry.motion.vz ^ 2), GameFeel.AIR_POSE)
	end
	entry.dashing = dashing
	local air, tuck, drop = AirPose.step(entry.air, airborne, entry.vy, dt, GameFeel.AIR_POSE)

	-- Where each ankle goes tucked in the air: drawn up and back, the left a little more, so
	-- the legs never hang as one block.
	local function tucked(leg: Leg): Vector3
		local p = GameFeel.AIR_POSE
		local share = if leg.side < 0 then 1 else 0.75
		local wanted = leg.footRest.Position + Vector3.new(0, p.tuck * tuck * share, p.back * tuck * share)
		return fromVec((LegIK.limitFoot(toVec(leg.thighRest.Position), toVec(wanted), leg.side, leg.limits)))
	end

	if airborne then
		-- In the air the feet blend from where they stood into the tuck; they plant again where
		-- they land, and the body gives as it touches down.
		entry.airborne = true
		entry.resting = false
		local _, runDrop = RunPose.shape(entry.run, GameFeel.RUN_POSE)
		entry.pelvis.Transform = CFrame.new(0, -runDrop, 0)
		entry.torso = entry.torso:Lerp(CFrame.identity, 1 - math.exp(-GameFeel.BODY_INPUT_EASE * dt))
		for _, leg in entry.legs do
			local from = leg.ground or leg.footRest.Position
			pose(entry, leg, from:Lerp(tucked(leg), air), leg.footRest.Rotation)
		end
		return
	end
	if entry.resting or entry.airborne then
		entry.resting = false
		entry.airborne = false
		Gait.reset(entry.gait, homes)
	end

	-- Collapsing, the feet stay where they stand: no new steps (the sinking hip pulled the feet
	-- past their limits, which read as steps and marched the legs, RAccess17's 2026-12-17 note).
	local struck: number? = nil
	if collapse > 0 then
		for _, foot in entry.gait.feet do
			foot.swing = nil
		end
	else
		struck = Gait.step(entry.gait, homes, entry.motion.vx, entry.motion.vz, dt, entry.params, not dashing)
	end
	if dashing then
		-- Both feet skid along a little behind the hips instead of one staying planted. The ease
		-- works on each foot's offset from its hip, which moves with the body: eased in the world,
		-- a foot would trail far behind at dash speed. A step in the air comes down at once.
		local vx, vz = entry.motion.vx, entry.motion.vz
		local speed = math.sqrt(vx * vx + vz * vz)
		local backX = if speed > 1e-6 then -vx / speed * GameFeel.DASH_FOOT_BACK else 0
		local backZ = if speed > 1e-6 then -vz / speed * GameFeel.DASH_FOOT_BACK else 0
		local k = 1 - math.exp(-GameFeel.DASH_FOOT_EASE * dt)
		for i, foot in entry.gait.feet do
			foot.swing = nil
			local offX, offZ = foot.x - homes[i][1], foot.z - homes[i][2]
			foot.x = homes[i][1] + offX + (backX - offX) * k
			foot.z = homes[i][2] + offZ + (backZ - offZ) * k
		end
	end
	sway(entry, frame, struck, dt)
	if drop ~= 0 then
		-- The landing's (or dash end's) give: the pelvis drops with the feet planted, so the knees
		-- bend, and the torso follows part of it.
		entry.pelvis.Transform = CFrame.new(0, drop, 0) * entry.pelvis.Transform
		entry.torso = CFrame.new(0, drop * GameFeel.AIR_TORSO_SHARE, 0) * entry.torso
	end
	if collapse > 0 then
		-- Destroyed (DestructionFxController.collapse): the hip sinks with the feet planted, so the
		-- knees fold, and the torso goes down with it and pitches forward at the hip.
		local sink = Destruction.COLLAPSE_DROP * collapse
		local slump = CFrame.new(0, -sink, 0) * CFrame.Angles(-math.rad(Destruction.COLLAPSE_PITCH) * collapse, 0, 0)
		entry.pelvis.Transform = CFrame.new(0, -sink, 0) * entry.pelvis.Transform
		-- The own Frame's torso has no sway to add to (sway leaves it alone).
		entry.torso = if entry.sways then slump * entry.torso else slump
	end

	-- From the legs Root's space to the space of the pelvis at rest (see pose).
	local moved = entry.pelvisRest * entry.pelvis.Transform * entry.pelvisRest:Inverse()
	local footTurn = moved.Rotation:Inverse()
	for i, leg in entry.legs do
		local foot = entry.gait.feet[i]
		local ground = groundBelow(foot.x, top, foot.z) or bottom
		local height = ground + entry.ankle + Gait.height(foot, entry.params)
		local wanted = moved:PointToObjectSpace(frame:PointToObjectSpace(Vector3.new(foot.x, height, foot.z)))
		local limited, clamped = LegIK.limitFoot(toVec(leg.thighRest.Position), toVec(wanted), leg.side, leg.limits)
		local target = fromVec(limited)
		if clamped and foot.swing == nil and collapse <= 0 then
			-- A planted foot the body pulled past its limits drags along with it.
			local world = frame:PointToWorldSpace(moved:PointToWorldSpace(target))
			foot.x, foot.z = world.X, world.Z
		end
		leg.ground = target
		if air > 0 then
			-- Just landed: the feet come down from the tuck onto the ground.
			target = target:Lerp(tucked(leg), air)
		end
		pose(entry, leg, target, footTurn * leg.footRest.Rotation)
	end
end

local function update(dt: number)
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
	rayParams.FilterDescendantsInstances = frames :: { any }

	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local seen: { [Model]: boolean } = {}
	for _, character in frames do
		local root = character.PrimaryPart
		if root == nil or root:GetAttribute(Attr.Legs) == nil then
			continue
		end
		local entry = tracked[character]
		if entry and not entry.legsRoot:IsDescendantOf(character) then
			entry = nil
		end
		local spot = lastSpot[character]
		if entry and spot and (root.Position - spot).Magnitude > GameFeel.LEGS_TELEPORT then
			entry = nil -- moved, not walked: start over
		end
		lastSpot[character] = root.Position
		if entry == nil then
			entry = build(character, root)
			if entry == nil then
				continue
			end
			tracked[character] = entry
		end
		seen[character] = true
		local current = entry :: Tracked
		-- The run's stance eases from the Running attribute alone, as the server's hitboxes do,
		-- near or far (MechaFxController draws it at any distance).
		current.run = RunPose.blend(current.run, root:GetAttribute(Attr.Running) == true, dt, GameFeel.RUN_POSE)
		current.stance = ArmPose.run(RunPose.shape(current.run, GameFeel.RUN_POSE))
		local legsFrame = current.legsRoot.CFrame
		local look = Vector3.new(legsFrame.LookVector.X, 0, legsFrame.LookVector.Z)
		if look.Magnitude > 1e-3 then
			look = look.Unit
			BodySway.track(
				current.motion,
				legsFrame.X,
				legsFrame.Z,
				look.X,
				look.Z,
				dt,
				GameFeel.GAIT_SPEED_EASE,
				GameFeel.BODY_INPUT_EASE
			)
		end
		if (current.legsRoot.Position - eye).Magnitude > GameFeel.GAIT_RANGE then
			rest(current)
			continue
		end
		step(current, dt, DestructionFxController.collapse(character))
	end
	for character in tracked do
		if not seen[character] then
			tracked[character] = nil
		end
	end
	for character in lastSpot do
		if not seen[character] then
			lastSpot[character] = nil
		end
	end
end

-- The torso's sway at the hip for `character` this frame (identity when it has none), for the
-- Waist joint (MechaFxController).
function LegsController.torso(character: Model): CFrame
	local entry = tracked[character]
	return if entry then entry.torso else CFrame.identity
end

-- The run's stance at the hip for `character` this frame (identity when it has none), for the
-- Waist joint: the same lean and drop the server gives its hitboxes.
function LegsController.stance(character: Model): CFrame
	local entry = tracked[character]
	return if entry then entry.stance else CFrame.identity
end

-- How far `character` is into the run's stance, eased (Logic/RunPose.ease), 0 if untracked.
function LegsController.run(character: Model): number
	local entry = tracked[character]
	return if entry then RunPose.ease(entry.run) else 0
end

function LegsController.Init() end

function LegsController.Start()
	-- Before MechaFx (Camera + 2), which reads the torso's sway for the Waist.
	RunService:BindToRenderStep("Legs", Enum.RenderPriority.Camera.Value, FrameBudget.wrap("Legs", update))
end

return LegsController
