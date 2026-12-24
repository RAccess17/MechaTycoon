--!strict
--!native
-- Where a Frame's chassis and arm bones are for a weapon pose blend (Logic/WeaponPose: 0 Rest,
-- 1 Fire) and the pilot's vertical aim, shared by the client (draws them) and the server
-- (hitboxes in the rewind). The chassis tilts at the hip (the Waist joint on the movement
-- Root); in Fire the weapon also turns around the line between the shoulders.
--
-- The weapon's grip (its Montaje) goes where WeaponPoses.GRIP says, relative to the chassis
-- Root; the right hand holds it by its Agarre and the left hand holds the weapon's Agarre_Apoyo
-- by its Apoyo (both Attachments on the Hand bone, at the palm). Each arm has 7 degrees of
-- freedom with a person's limits (Data/ArmLimits, Logic/ArmJoints): a ball shoulder, a hinged
-- elbow and a 3-DoF wrist whose collar turns the hand, so the forearm never turns. The elbow
-- may swing around the shoulder-to-wrist line; ArmPose picks the swing that keeps every joint
-- inside its limits, the elbow out and down. Everything is in the chassis Root's space and
-- read from the joints' C0/C1, never from where the parts happen to be.
--
-- The arm models are saved in the neutral pose: hanging straight down from the shoulder mount
-- (the arm's Root), elbow straight, palm toward the thigh and thumb forward. Each bone's frame
-- in the mount's space has Y along the bone toward its parent and X along the elbow's hinge;
-- at neutral all three are the mount's own axes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmJoints = require(ReplicatedStorage.Shared.Logic.ArmJoints)
local ArmLimits = require(ReplicatedStorage.Shared.Data.ArmLimits)
local Attr = require(ReplicatedStorage.Shared.Data.FrameState).Attr
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local ViewmodelFraming = require(ReplicatedStorage.Shared.Logic.ViewmodelFraming)
local WeaponPoses = require(ReplicatedStorage.Shared.Data.WeaponPoses)

local ArmPose = {}

export type ArmName = "ArmR" | "ArmL"
export type BoneName = "Clavicle" | "UpperArm" | "Forearm" | "Hand"
export type Bones = { [BoneName]: CFrame }

type Arm = {
	girdle: Motor6D?, -- Root -> Clavicle: the shoulder girdle (ArmLimits.GIRDLE), if the arm has one
	shoulder: Motor6D,
	elbow: Motor6D,
	wrist: Motor6D,
	base: CFrame, -- the arm's Root (the shoulder mount), parent of the Girdle joint
	girdlePivot: Vector3, -- where the girdle turns, mount space
	scale: number, -- the rig's
	side: number, -- 1 for the right arm, -1 for the left: which way is out from the body
	rest: Bones, -- as the model is saved: the neutral pose, chassis space
	neutral: Bones, -- each bone part's rotation off its joint frame (mount space, at neutral)
	pivot: Vector3, -- the shoulder's pivot, mount space, with the girdle at rest
	upperLength: number, -- shoulder pivot to elbow pivot
	lowerLength: number, -- elbow pivot to wrist pivot
	socket: CFrame, -- the weapon point this hand holds, relative to the weapon's Montaje
	hold: CFrame, -- the Hand relative to that point
	slides: boolean, -- the hand may turn around the barrel at its point (a foregrip hand)
	across: boolean, -- or around the grip itself, which lies across the weapon
	body: { Box }, -- the torso's hitboxes the arm must stay out of, mount space
	-- A remembering arm's swing and turn as last drawn (ArmPose.remember): they ease to each new choice.
	lastSwing: number?,
	lastTurn: number?,
	lastAt: number, -- os.clock() of it
	reach: number?, -- its swing while a reload moves it (ArmPose.bones, `carry`)
}

type Box = { frame: CFrame, half: Vector3, reach: number } -- reach: center to a corner

-- How hard a solve looks for the elbow's swing: "Quick" only tries the coarse steps (to
-- compare targets), "Near" only refines around a swing already known to be good, "Full" does both and
-- picks, and "At" takes the swing it is given.
type Search = "Quick" | "Near" | "Full" | "At"

-- What an arm may choose freely for a grip: its elbow's swing and, for a foregrip hand, its turn around the
-- barrel. The rest of the pose follows from them and the grip. `cost` is what it costs (solveArm).
type Choice = { swing: number, turn: number, cost: number }
type Choices = { [number]: Choice } -- by choiceKey

export type Rig = {
	chassisRoot: BasePart,
	scale: number, -- MechaParts' armScale: every length of the poses is times this
	hold: WeaponPoses.Hold, -- how its weapon is held (WeaponPoses.HOLDS, or every weapon's)
	waist: Motor6D, -- movement Root -> chassis Root, pivot at the hip
	shoulders: Vector3, -- midpoint between the shoulder pivots, chassis space
	arms: { [ArmName]: Arm },
	remembers: boolean, -- ArmPose.remember: it eases from one choice to the next
	choices: Choices, -- shared by every Frame with the same chassis and weapon
	-- Moves the Rest and Run grips with shoulders moved off the model's (ArmPose.shiftShoulders).
	shoulderShift: Vector3,
}

ArmPose.ARMS = table.freeze({ "ArmR", "ArmL" } :: { ArmName })

local SLIDE_MAX = math.rad(40) -- how far a foregrip hand may turn around the barrel
local SLIDE_STEPS = 4 -- coarse steps each way when finding that turn
local SLIDE_REFINE = 6 -- golden-section steps refining that turn
local SWING_STEPS = 16 -- elbow positions tried around the shoulder-to-wrist line
local SWING_REFINE = 8 -- golden-section steps refining the best one
-- What an elbow's swing costs (Arm solve): a joint past its limits weighs far more than a
-- joint far from neutral, which weighs more than an elbow off its preferred side.
local OVER_LIMIT = 8
local COMFORT = 0.25
local OFF_POLE = 0.1
-- Each stud an arm sinks into the torso (its upper arm and forearm as capsules this thick, not
-- counting the stretch at the shoulder, which sits against the torso by design).
local INTO_BODY = 20
local UPPER_RADIUS = 1.2
local FORE_RADIUS = 1.7 -- the elbow's yoke and the forearm block's corners
local SHOULDER_SKIP = 0.4 -- of the upper arm's length, from the shoulder
local BODY_SAMPLES = 4 -- points tried along each bone
-- The choice is searched once for each STEP of the pose and kept (choiceFor): it only decides how
-- comfortable the arm looks and barely moves from one step to the next, while a search costs 1 to 4 ms. The
-- hands are solved exactly at every pose. Searching each arm of each Frame on every frame, and on the server
-- for every projectile, was most of a fight's cost (2026-12-24).
local ALPHA_STEPS, RUN_STEPS = 16, 8
local PITCH_STEP = math.rad(1)
local PITCH_SPAN = 200 -- steps either way that fit in a key
local RESEARCH = 0.5 -- a choice this much worse than its neighbor's is searched from scratch
local CHOICE_EASE = 14 -- 1/s: how fast a drawn arm eases to a new choice
local REACH_EASE = 24 -- and one that reaches for something
local NEAR_SLIDE_REFINE = 4 -- golden-section steps for the turn, within half a coarse step
local GOLDEN = (math.sqrt(5) - 1) / 2
local REACH_SLACK = 1e-3 -- keeps the elbow a hair off fully straight or fully bent
local UP = Vector3.yAxis
local POLE = ArmLimits.ELBOW_POLE

-- The grip of `pose`, relative to the chassis Root, for arms of `scale`.
local function place(grip: WeaponPoses.GripPlacement, scale: number): CFrame
	local p = grip.position
	return CFrame.new(p.x * scale, p.y * scale, p.z * scale)
		* CFrame.fromEulerAnglesYXZ(math.rad(grip.pitch), math.rad(grip.yaw), math.rad(grip.roll))
end

function ArmPose.placement(rig: Rig, pose: WeaponPoses.Pose): CFrame
	return place(rig.hold.grip[pose], rig.scale)
end

local BLEND_ARC = Vector3.new(WeaponPoses.BLEND_ARC.x, WeaponPoses.BLEND_ARC.y, WeaponPoses.BLEND_ARC.z)

-- The grip from the cockpit (client only), relative to the chassis Root as it sits level: the
-- weapon framed by `framing` (Logic/ViewmodelFraming) around the eye `eye` (movement Root
-- space). `muzzle` is the weapon's Boca seen from its Montaje (the grip), barrel along -Z.
function ArmPose.cockpit(rig: Rig, eye: Vector3, framing: ViewmodelFraming.Framing, muzzle: Vector3): CFrame
	-- Everything about the eye shrinks alike, so any body frames the same picture.
	local at, bore = ViewmodelFraming.muzzle({
		right = framing.right,
		down = framing.down,
		depth = framing.depth * rig.scale,
		converge = framing.converge,
		cant = framing.cant,
	})
	local look = Vector3.new(bore.x, bore.y, bore.z)
	local muzzleFrame = CFrame.lookAt(Vector3.new(at.x, at.y, at.z), Vector3.new(at.x, at.y, at.z) + look)
		* CFrame.Angles(0, 0, -math.rad(framing.cant))
	return ArmPose.chassis(rig, 0):Inverse() * CFrame.new(eye) * muzzleFrame * CFrame.new(-muzzle)
end

-- The shortest rotation that turns +Y onto the unit vector `v`.
local function swingTo(v: Vector3): CFrame
	local axis = UP:Cross(v)
	if axis.Magnitude < 1e-6 then
		return if v.Y > 0 then CFrame.identity else CFrame.fromAxisAngle(Vector3.xAxis, math.pi)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(v.Y, -1, 1)))
end

-- How far a rotation that is only a turn about +Y turns, in radians.
local function turnAboutY(turn: CFrame): number
	local x = turn.XVector
	return math.atan2(-x.Z, x.X)
end

-- Any unit vector perpendicular to the unit vector `d`.
local function perpendicular(d: Vector3): Vector3
	local helper = if math.abs(d.Y) < 0.9 then UP else Vector3.xAxis
	return (helper - d * helper:Dot(d)).Unit
end

-- The x in [low, high] where `f` is least, by golden-section search, and f there.
local function minimize(f: (number) -> number, low: number, high: number, steps: number): (number, number)
	local a, b = low, high
	local c, d = b - GOLDEN * (b - a), a + GOLDEN * (b - a)
	local fc, fd = f(c), f(d)
	for _ = 1, steps do
		if fc < fd then
			b, d, fd = d, c, fc
			c = b - GOLDEN * (b - a)
			fc = f(c)
		else
			a, c, fc = c, d, fd
			d = a + GOLDEN * (b - a)
			fd = f(d)
		end
	end
	return if fc < fd then c else d, math.min(fc, fd)
end

-- The angle `a` wrapped into (-pi, pi].
local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local choicesOf: { [string]: Choices } = {} -- by chassis and weapon

-- How deep a ball of `radius` at `point` sinks into the box (0 when clear).
local function depth(box: Box, point: Vector3, radius: number): number
	local p = box.frame:PointToObjectSpace(point)
	local h = box.half
	local outside = Vector3.new(
		math.max(math.abs(p.X) - h.X, 0),
		math.max(math.abs(p.Y) - h.Y, 0),
		math.max(math.abs(p.Z) - h.Z, 0)
	)
	local inside = math.min(h.X - math.abs(p.X), h.Y - math.abs(p.Y), h.Z - math.abs(p.Z))
	local distance = if outside.Magnitude > 0 then outside.Magnitude else -math.max(inside, 0)
	return math.max(radius - distance, 0)
end

-- How deep a bone from `from` to `to` sinks into the torso, summed over points along it from
-- the fraction `skip` on.
local function sink(body: { Box }, from: Vector3, to: Vector3, radius: number, skip: number): number
	local total = 0
	local start = from:Lerp(to, skip)
	local middle = (start + to) / 2
	local spread = (to - start).Magnitude / 2 + radius
	for _, box in body do
		-- Most bones are nowhere near most boxes: skip those whole.
		if (box.frame.Position - middle).Magnitude < box.reach + spread then
			for i = 0, BODY_SAMPLES - 1 do
				total += depth(box, start:Lerp(to, i / (BODY_SAMPLES - 1)), radius)
			end
		end
	end
	return total / BODY_SAMPLES
end

local function motor(model: Instance, name: string): Motor6D?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("Motor6D") then found else nil
end

local function attachment(model: Model, name: string): Attachment?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("Attachment") then found else nil
end

local function model(frame: Model, name: string): Model?
	local found = frame:FindFirstChild(name)
	return if found and found:IsA("Model") then found else nil
end

-- Reads one arm's bones from its joints, as they are in the model (the neutral pose).
local function readArm(arm: Model, base: CFrame, side: number): Arm?
	local shoulder, elbow, wrist = motor(arm, "Shoulder"), motor(arm, "Elbow"), motor(arm, "Wrist")
	if shoulder == nil or elbow == nil or wrist == nil then
		return nil
	end
	-- The girdle, if any, carries the shoulder joint: its bone sits on its pivot.
	local girdle = motor(arm, "Girdle")
	local clavicle = if girdle then base * girdle.C0 * girdle.C1:Inverse() else base
	local upper = clavicle * shoulder.C0 * shoulder.C1:Inverse()
	local fore = upper * elbow.C0 * elbow.C1:Inverse()
	local hand = fore * wrist.C0 * wrist.C1:Inverse()
	local mount = base.Rotation:Inverse()
	return {
		girdle = girdle,
		shoulder = shoulder,
		elbow = elbow,
		wrist = wrist,
		base = base,
		girdlePivot = base:PointToObjectSpace(clavicle.Position),
		scale = 1, -- set by ArmPose.read
		side = side,
		rest = { Clavicle = clavicle, UpperArm = upper, Forearm = fore, Hand = hand },
		neutral = {
			Clavicle = mount * clavicle.Rotation,
			UpperArm = mount * upper.Rotation,
			Forearm = mount * fore.Rotation,
			Hand = mount * hand.Rotation,
		},
		pivot = base:PointToObjectSpace(upper.Position),
		upperLength = (fore.Position - upper.Position).Magnitude,
		lowerLength = (hand.Position - fore.Position).Magnitude,
		socket = CFrame.identity, -- set by ArmPose.read
		hold = CFrame.identity,
		slides = false,
		across = false,
		body = {},
		lastAt = 0,
	}
end

-- A grip turned `degrees` where it is: around the barrel, or around itself when it lies across the
-- weapon (WeaponPoses.Hold).
local function turnGrip(grip: CFrame, degrees: number, across: boolean): CFrame
	local turn = math.rad(degrees)
	if across then
		return grip * CFrame.Angles(0, turn, 0)
	end
	return CFrame.new(grip.Position) * CFrame.Angles(0, 0, turn) * grip.Rotation
end

-- Reads an assembled Frame (FrameBuilder), or nil if it is not complete.
function ArmPose.read(frame: Model): Rig?
	local chassis, armR, armL = model(frame, "Chassis"), model(frame, "ArmR"), model(frame, "ArmL")
	local weapon = model(frame, "Weapon")
	if not (chassis and armR and armL and weapon) then
		return nil
	end
	local chassisRoot = chassis.PrimaryPart
	local root = frame.PrimaryPart
	local waist = root and motor(root, "Waist")
	local jointR, jointL = motor(chassis, "ShoulderR"), motor(chassis, "ShoulderL")
	local agarre, palm = attachment(armR, "Agarre"), attachment(armL, "Apoyo")
	local montaje, apoyo = attachment(weapon, "Montaje"), attachment(weapon, "Agarre_Apoyo")
	if not (chassisRoot and waist and jointR and jointL and agarre and palm and montaje and apoyo) then
		return nil
	end
	local right = readArm(armR, jointR.C0 * jointR.C1:Inverse(), 1)
	local left = readArm(armL, jointL.C0 * jointL.C1:Inverse(), -1)
	if right == nil or left == nil or right.wrist.Part1 ~= agarre.Parent or left.wrist.Part1 ~= palm.Parent then
		return nil
	end
	-- Right hand: its Agarre is the weapon's Montaje.
	right.hold = agarre.CFrame:Inverse()
	-- Left hand: its Apoyo is the weapon's Agarre_Apoyo.
	local hold = WeaponPoses.HOLDS[(root and root:GetAttribute(Attr.Weapon) or "") :: string]
		or WeaponPoses.DEFAULT_HOLD
	left.socket = turnGrip(montaje.CFrame:Inverse() * apoyo.CFrame, hold.turn, hold.across)
	left.hold = palm.CFrame:Inverse()
	left.slides = true
	left.across = hold.across
	-- The torso's hitboxes (all but the arms' and the legs'), in each arm's mount space.
	local hitbox = chassis:FindFirstChild("Hitbox")
	if hitbox then
		for _, part in hitbox:GetChildren() do
			local zone = HitZones.zoneOf(part.Name)
			if part:IsA("BasePart") and zone ~= "ArmR" and zone ~= "ArmL" and zone ~= "Legs" then
				local inRoot = chassisRoot.CFrame:ToObjectSpace(part.CFrame)
				for _, arm in { right, left } do
					table.insert(arm.body, {
						frame = arm.base:ToObjectSpace(inRoot),
						half = part.Size / 2,
						reach = part.Size.Magnitude / 2,
					})
				end
			end
		end
	end
	local data = root and MechaParts[root:GetAttribute(Attr.Chassis) :: string]
	local scale = (data and data.armScale) or 1
	-- Two Frames with the same chassis and weapon have the same arms and grips.
	local kind = root and `{root:GetAttribute(Attr.Chassis)}|{root:GetAttribute(Attr.Weapon)}` or ""
	local choices = choicesOf[kind] or {}
	choicesOf[kind] = choices
	right.scale, left.scale = scale, scale
	return {
		chassisRoot = chassisRoot,
		scale = scale,
		hold = hold,
		waist = waist,
		shoulders = (right.rest.UpperArm.Position + left.rest.UpperArm.Position) / 2,
		arms = { ArmR = right, ArmL = left },
		remembers = false,
		choices = choices,
		shoulderShift = Vector3.zero,
	}
end

-- The run's stance at the hip (Logic/RunPose): the chassis sinks `drop` studs and leans
-- `lean` radians forward. The server tilts the hitboxes by it and every screen draws it.
function ArmPose.run(lean: number, drop: number): CFrame
	return CFrame.new(0, -drop, 0) * CFrame.Angles(-lean, 0, 0)
end

-- The Waist's turn: on top of the torso's move at the hip (`body`), the run's stance (`run`),
-- the aim's `pitch` and last the bladed stance's `twist` (radians to the right). Turning last
-- lets ArmPose.bones undo it exactly for the weapon.
local function waistTurn(pitch: number, run: CFrame?, body: CFrame?, twist: number?): CFrame
	return (body or CFrame.identity)
		* (run or CFrame.identity)
		* CFrame.Angles(pitch, 0, 0)
		* CFrame.Angles(0, -(twist or 0), 0)
end

-- How far the chassis turns into the bladed stance for the Fire blend `alpha` (0 to 1).
function ArmPose.twist(rig: Rig, alpha: number): number
	return math.rad(rig.hold.twist) * math.clamp(alpha, 0, 1)
end

-- The chassis Root relative to the movement Root, tilted `pitch` radians (up positive) at the
-- hip, in the run's stance `run` (ArmPose.run), on top of the torso's move at the hip (`body`)
-- and turned `twist` radians into the bladed stance, when given: the same Waist ArmPose.tilt
-- drives.
function ArmPose.chassis(rig: Rig, pitch: number, run: CFrame?, body: CFrame?, twist: number?): CFrame
	return rig.waist.C0 * waistTurn(pitch, run, body, twist) * rig.waist.C1:Inverse()
end

-- The own Frame seen from its cockpit (client only): drives the Waist joint so the whole
-- chassis, arms and weapon included, turns `pitch` radians around the pilot's eye (`eye`, in
-- the movement Root's space), the way the camera turns. Arms and weapon then keep their place
-- on screen at any pitch. The chassis is hidden from its own pilot, so only they move visibly.
-- `sway`, in the eye's space, moves them on top of that (the run sway of the cockpit camera).
function ArmPose.tiltAroundEye(rig: Rig, eye: Vector3, pitch: number, sway: CFrame?)
	local level = ArmPose.chassis(rig, 0)
	local aimed = CFrame.new(eye) * CFrame.Angles(pitch, 0, 0) * (sway or CFrame.identity) * CFrame.new(-eye) * level
	-- chassis = C0 * Transform * C1:Inverse()
	rig.waist.Transform = rig.waist.C0:Inverse() * aimed * rig.waist.C1
end

-- Drives the Waist joint to tilt the chassis `pitch` radians, in the run's stance `run`
-- (ArmPose.run, as the server places the hitboxes) and on top of the body's sway at the hip
-- (`body`, from the client's LegsController; the server passes only the lean and turn lag).
function ArmPose.tilt(rig: Rig, pitch: number, body: CFrame?, run: CFrame?, twist: number?)
	rig.waist.Transform = waistTurn(pitch, run, body, twist)
end

-- One arm reaching the Hand part frame `hand` (chassis space), and what that pose costs. The
-- wrist goes to the hand's pivot (or stops short on the line to it, out of reach or too near
-- for the hinged elbow); the elbow then lies on a circle around the shoulder-to-wrist line, and
-- the point on it that costs least wins: joints past their limits (Logic/ArmJoints) first, then
-- joints far from neutral, then an elbow off its preferred side (ArmLimits.ELBOW_POLE). The
-- hand then stops at its wrist's limits, turning off the target a little: a foregrip hand lets
-- its palm leave the foregrip, and the weapon, which hangs from the right hand, aims a few
-- degrees less far down at the lowest aim (measured: up to 14° past -20° of weapon pitch).
-- Arms also stay out of the torso (INTO_BODY). `last` is the swing a "Near" or
-- an "At" search starts from. Returns the cost, then (except for a
-- "Quick" search) the bones and the swing. An "At" search costs nothing to know and says 0.
--
-- First the shoulder girdle follows the arm (ArmJoints.girdle, from the direction to the
-- target), and the arm then reaches from the shoulder where the girdle carried it.
local function solveArm(arm: Arm, hand: CFrame, search: Search, last: number?): (number, Bones?, number)
	local side = arm.side
	local girdleTurn = CFrame.identity
	local body: { Box } = arm.body
	if arm.girdle then
		local reach = arm.base:PointToObjectSpace(hand.Position) - arm.pivot
		local toward = if reach.Magnitude > 1e-6 then reach.Unit else -UP
		local lift, swing =
			ArmJoints.girdle(math.atan2(-toward.Z, side * toward.X), math.acos(math.clamp(-toward.Y, -1, 1)))
		if lift ~= 0 or swing ~= 0 then
			local pivot = arm.girdlePivot
			girdleTurn = CFrame.new(pivot)
				* CFrame.Angles(0, side * swing, 0)
				* CFrame.Angles(0, 0, side * lift)
				* CFrame.new(-pivot)
			-- The torso stays put: its boxes, seen from the turned mount.
			if search ~= "At" then
				local back = girdleTurn:Inverse()
				local turned: { Box } = {}
				for _, box in arm.body do
					table.insert(turned, { frame = back * box.frame, half = box.half, reach = box.reach })
				end
				body = turned
			end
		end
	end
	local base = arm.base * girdleTurn
	local inMount = base:ToObjectSpace(hand)
	local shoulder = arm.pivot
	local grip = inMount.Rotation * arm.neutral.Hand:Inverse() -- the hand's joint frame
	local upper, lower = arm.upperLength, arm.lowerLength
	local toTarget = inMount.Position - shoulder
	local distance = toTarget.Magnitude
	local line = if distance > 1e-6 then toTarget / distance else -UP
	local nearest, farthest = ArmJoints.elbowReach(upper, lower)
	local d = math.clamp(distance, nearest + REACH_SLACK, farthest - REACH_SLACK)
	local wrist = shoulder + line * d
	-- Law of cosines: how far along the line the elbow's circle sits, and its radius.
	local along = (upper * upper + d * d - lower * lower) / (2 * d)
	local radius = math.sqrt(math.max(upper * upper - along * along, 0))
	local center = shoulder + line * along
	local pole = Vector3.new(side * POLE.outward, -POLE.down, POLE.back)
	local first = pole - line * pole:Dot(line)
	first = if first.Magnitude > 1e-6 then first.Unit else perpendicular(line)
	local second = line:Cross(first)

	-- The elbow swung `swing` radians off the pole around the line, and the upper arm's and
	-- forearm's joint frames: Y along the bone toward its parent, X along the hinge.
	local function frames(swing: number): (Vector3, CFrame, CFrame)
		local bend = first * math.cos(swing) + second * math.sin(swing)
		local elbow = center + bend * radius
		local hinge = bend:Cross(line).Unit
		return elbow,
			CFrame.fromMatrix(Vector3.zero, hinge, (shoulder - elbow).Unit),
			CFrame.fromMatrix(Vector3.zero, hinge, (elbow - wrist).Unit)
	end

	-- The shoulder's plane, elevation and internal rotation and the wrist's pronation, flexion
	-- and radial deviation (Logic/ArmJoints signs), for these joint frames.
	local function angles(upperFrame: CFrame, foreFrame: CFrame, handFrame: CFrame)
		local bone = -upperFrame.YVector
		local elevation = math.acos(math.clamp(-bone.Y, -1, 1))
		local plane = math.atan2(-bone.Z, side * bone.X)
		local internal = side * turnAboutY(swingTo(upperFrame.YVector):Inverse() * upperFrame)
		-- The wrist: the collar's turn about the forearm, then the bend.
		local wristTurn = foreFrame:Inverse() * handFrame
		local axis = wristTurn.YVector
		local turn = turnAboutY(swingTo(axis):Inverse() * wristTurn)
		local bent = CFrame.Angles(0, -turn, 0):VectorToWorldSpace(axis)
		return plane, elevation, internal, side * turn, math.atan2(side * bent.X, bent.Y), math.atan2(bent.Z, bent.Y)
	end

	local function cost(swing: number): number
		local elbow, upperFrame, foreFrame = frames(swing)
		local plane, elevation, internal, pronation, flexion, radial = angles(upperFrame, foreFrame, grip)
		local over = ArmJoints.shoulderExcess(plane, elevation, internal)
			+ ArmJoints.wristExcess(pronation, flexion, radial)
		local strain = math.abs(internal) + math.abs(pronation) + math.abs(flexion) + math.abs(radial)
		local into = sink(body, shoulder, elbow, UPPER_RADIUS * arm.scale, SHOULDER_SKIP)
			+ sink(body, elbow, wrist, FORE_RADIUS * arm.scale, 0)
		return OVER_LIMIT * over + COMFORT * strain + OFF_POLE * math.abs(wrap(swing)) + INTO_BODY * into
	end

	-- Coarse steps all the way around, then a golden-section search around the best, which
	-- moves smoothly as the target does.
	local step = 2 * math.pi / SWING_STEPS
	local swing, best
	if search == "At" and last then
		swing, best = last, 0
	elseif search == "Near" and last then
		swing, best = minimize(cost, last - step, last + step, SWING_REFINE)
	else
		local bestI, coarse = 0, math.huge
		for i = 0, SWING_STEPS - 1 do
			local c = cost(i * step - math.pi)
			if c < coarse then
				bestI, coarse = i, c
			end
		end
		if search == "Quick" then
			return coarse, nil, 0
		end
		local around = bestI * step - math.pi
		swing, best = minimize(cost, around - step, around + step, SWING_REFINE)
	end

	local elbow, upperFrame, foreFrame = frames(swing)
	local handFrame = grip
	local _, _, _, pronation, flexion, radial = angles(upperFrame, foreFrame, grip)
	local p, f, r = ArmJoints.clampWrist(pronation, flexion, radial)
	if p ~= pronation or f ~= flexion or r ~= radial then
		local bent = Vector3.new(side * math.tan(f), 1, math.tan(r)).Unit
		handFrame = foreFrame * CFrame.Angles(0, side * p, 0) * swingTo(bent)
	end
	local function put(at: Vector3, frame: CFrame, neutral: CFrame): CFrame
		return base * CFrame.new(at) * frame * neutral
	end
	return best,
		{
			Clavicle = base * arm.base:ToObjectSpace(arm.rest.Clavicle),
			UpperArm = put(shoulder, upperFrame, arm.neutral.UpperArm),
			Forearm = put(elbow, foreFrame, arm.neutral.Forearm),
			Hand = put(wrist, handFrame, arm.neutral.Hand),
		},
		swing
end

-- Where the weapon's grip is, in chassis Root space (ArmPose.bones explains the arguments).
local function gripAt(rig: Rig, alpha: number, weaponPitch: number, fire: CFrame?, run: number, twist: number): CFrame
	-- From the unturned chassis into the turned one, around the hip (the Waist's pivot).
	local hip = rig.waist.C1
	local unturn = if twist ~= 0 then hip * CFrame.Angles(0, twist, 0) * hip:Inverse() else CFrame.identity
	local shoulders = unturn:PointToObjectSpace(rig.shoulders)
	local lift = CFrame.new(shoulders) * CFrame.Angles(weaponPitch * alpha, 0, 0) * CFrame.new(-shoulders)
	local shift = CFrame.new(rig.shoulderShift)
	local grip = unturn
		* lift
		* (shift * ArmPose.placement(rig, "Rest")):Lerp(fire or ArmPose.placement(rig, "Fire"), alpha)
	local carry = math.clamp(run, 0, 1) * (1 - alpha)
	if carry > 0 then
		grip = grip:Lerp(shift * ArmPose.placement(rig, "Run"), carry)
	end
	-- Halfway through a blend the weapon swings off the straight line (WeaponPoses.BLEND_ARC),
	-- so the hands arc in front of the hatch.
	local a = math.clamp(alpha, 0, 1)
	local arc = math.max(4 * a * (1 - a), 4 * carry * (1 - carry))
	if arc > 0 then
		grip = CFrame.new(BLEND_ARC * arc * rig.scale) * grip
	end
	return grip
end

-- The Hand holding its point of a weapon at `grip`, turned `turn` radians around the barrel there, or around
-- a grip across it.
local function handAt(arm: Arm, grip: CFrame, turn: number): CFrame
	local point = grip * arm.socket
	local held = if turn == 0
		then point
		else CFrame.new(point.Position) * CFrame.fromAxisAngle(
			if arm.across then point.YVector else grip.LookVector,
			turn
		) * point.Rotation
	return held * arm.hold
end

-- Searches the arm's choice near `last`, or everywhere without one.
local function search(arm: Arm, grip: CFrame, last: Choice?): Choice
	if last then
		local turn = 0
		if arm.slides then
			local half = SLIDE_MAX / SLIDE_STEPS / 2
			turn = minimize(function(t: number): number
				return (solveArm(arm, handAt(arm, grip, t), "Near", last.swing))
			end, math.max(last.turn - half, -SLIDE_MAX), math.min(last.turn + half, SLIDE_MAX), NEAR_SLIDE_REFINE)
		end
		local cost, _, swing = solveArm(arm, handAt(arm, grip, turn), "Near", last.swing)
		return { swing = wrap(swing), turn = turn, cost = cost }
	end
	local turn = 0
	if arm.slides then
		-- A foregrip hand turns around the barrel to where its joints sit most easily: coarse
		-- steps, then a golden-section search around the best.
		local step = SLIDE_MAX / SLIDE_STEPS
		local bestI, coarse = 0, math.huge
		for i = -SLIDE_STEPS, SLIDE_STEPS do
			local cost = solveArm(arm, handAt(arm, grip, i * step), "Quick")
			if cost < coarse then
				bestI, coarse = i, cost
			end
		end
		turn = minimize(function(t: number): number
			return (solveArm(arm, handAt(arm, grip, t), "Full"))
		end, math.max(bestI - 1, -SLIDE_STEPS) * step, math.min(bestI + 1, SLIDE_STEPS) * step, SLIDE_REFINE)
	end
	local cost, _, swing = solveArm(arm, handAt(arm, grip, turn), "Full")
	return { swing = wrap(swing), turn = turn, cost = cost }
end

local function choiceKey(right: boolean, alphaI: number, runI: number, pitchI: number): number
	return (((if right then 1 else 0) * (ALPHA_STEPS + 1) + alphaI) * (RUN_STEPS + 1) + runI) * (2 * PITCH_SPAN + 1)
		+ math.clamp(pitchI, -PITCH_SPAN, PITCH_SPAN)
		+ PITCH_SPAN
end

-- The arm's choice for a pose: the one found for the nearest step of it, searched the first time from a
-- neighbor's, so close poses choose alike. `twisted`: the chassis turns with the weapon (ArmPose.twist).
local function choiceFor(
	rig: Rig,
	name: ArmName,
	alpha: number,
	weaponPitch: number,
	fire: CFrame?,
	run: number,
	twisted: boolean
): Choice
	local choices, right = rig.choices, name == "ArmR"
	local alphaI = math.round(math.clamp(alpha, 0, 1) * ALPHA_STEPS)
	-- Fully in Rest the weapon does not follow the aim, and fully in Fire it does not follow the run.
	local runI = if alphaI == ALPHA_STEPS then 0 else math.round(math.clamp(run, 0, 1) * RUN_STEPS)
	local pitchI = if alphaI == 0 then 0 else math.round(weaponPitch / PITCH_STEP)
	local key = choiceKey(right, alphaI, runI, pitchI)
	local found = choices[key]
	if found then
		return found
	end
	local near: Choice? = choices[choiceKey(right, alphaI, runI, pitchI - 1)]
		or choices[choiceKey(right, alphaI, runI, pitchI + 1)]
	if near == nil and alphaI > 0 then
		near = choices[choiceKey(right, alphaI - 1, runI, pitchI)]
	end
	if near == nil and alphaI < ALPHA_STEPS then
		near = choices[choiceKey(right, alphaI + 1, runI, pitchI)]
	end
	if near == nil and runI > 0 then
		near = choices[choiceKey(right, alphaI, runI - 1, pitchI)]
	end
	local at = alphaI / ALPHA_STEPS
	local grip =
		gripAt(rig, at, pitchI * PITCH_STEP, fire, runI / RUN_STEPS, if twisted then ArmPose.twist(rig, at) else 0)
	local choice = search(rig.arms[name], grip, near)
	if near and choice.cost > near.cost + RESEARCH then
		choice = search(rig.arms[name], grip)
	end
	choices[key] = choice
	return choice
end

-- The bones of one arm, in chassis Root space, for the blend `alpha` (0 Rest, 1 Fire) and the
-- weapon's share of the vertical aim, `weaponPitch` radians (it only applies as far as the
-- weapon is raised). Turning around the shoulder line keeps both hands' distance to their
-- shoulders, so whatever the arms reach in Fire they still reach. `fire` replaces the Fire
-- grip (the own client passes ArmPose.cockpit; the server never does). `run`, 0 to 1 (eased,
-- Logic/RunPose.ease), carries the lowered weapon across the chest into the Run grip. `twist`
-- is the chassis's turn into the bladed stance (ArmPose.twist, as the Waist has it): the
-- weapon turns back by it around the hip, so it keeps pointing where the legs face.
-- A client drawing a reload also moves the weapon by `carry` from its grip, and sends the left hand to `hand`, a
-- place for its Apoyo as seen from the grip, instead of the foregrip.
function ArmPose.bones(
	rig: Rig,
	name: ArmName,
	alpha: number,
	weaponPitch: number,
	fire: CFrame?,
	run: number?,
	twist: number?,
	carry: CFrame?,
	hand: CFrame?
): Bones
	local arm = rig.arms[name]
	local grip = gripAt(rig, alpha, weaponPitch, fire, run or 0, twist or 0) * (carry or CFrame.identity)
	if carry then
		-- Off the grips its choices were searched for: the elbow is found again as it goes, and glides there.
		local target = if hand and name == "ArmL"
			then grip * hand * arm.hold
			else handAt(arm, grip, if arm.slides then arm.lastTurn or 0 else 0)
		local now = os.clock()
		local from = arm.reach or arm.lastSwing
		local _, _, found = solveArm(arm, target, if from then "Near" else "Full", from)
		if from then
			found = from + wrap(found - from) * (1 - math.exp(-REACH_EASE * math.min(now - arm.lastAt, 0.1)))
		end
		arm.reach, arm.lastSwing, arm.lastAt = found, wrap(found), now
		local _, reached = solveArm(arm, target, "At", found)
		return reached :: Bones
	end
	arm.reach = nil
	local choice = choiceFor(rig, name, alpha, weaponPitch, fire, run or 0, (twist or 0) ~= 0)
	local swing, turn = choice.swing, choice.turn
	if rig.remembers then
		-- Drawn frame after frame: the elbow and the hand glide to a new choice.
		local now = os.clock()
		local lastSwing, lastTurn = arm.lastSwing, arm.lastTurn
		if lastSwing and lastTurn then
			local k = 1 - math.exp(-CHOICE_EASE * (now - arm.lastAt))
			swing = lastSwing + wrap(swing - lastSwing) * k
			turn = lastTurn + (turn - lastTurn) * k
		end
		arm.lastSwing, arm.lastTurn, arm.lastAt = swing, turn, now
	end
	local _, bones = solveArm(arm, handAt(arm, grip, turn), "At", swing)
	return bones :: Bones
end

-- Where the left hand holds the weapon, from its grip, as last drawn.
function ArmPose.foregrip(rig: Rig): CFrame
	local arm = rig.arms.ArmL
	local turn = arm.lastTurn or 0
	if arm.across then
		return arm.socket * CFrame.Angles(0, turn, 0)
	end
	return CFrame.new(arm.socket.Position) * CFrame.Angles(0, 0, -turn) * arm.socket.Rotation
end

-- Makes `rig`'s arms ease from one choice of elbow to the next (the client, which draws them frame after
-- frame), so an elbow never jumps between two poses that cost about the same. The server solves poses out
-- of order (the rewind) and does not.
function ArmPose.remember(rig: Rig)
	rig.remembers = true
end

-- For a copy whose shoulder joints were moved `offset` studs (chassis space, the average of both
-- sides) off the model's, as the cockpit viewmodel's are (WeaponPoses.VIEW_SHOULDERS): the Rest
-- and Run grips move with them, so the hands reach them as they do on the real Frame. The left hand
-- also takes the turn its weapon asks for in that view (WeaponPoses.Hold).
function ArmPose.shiftShoulders(rig: Rig, offset: Vector3)
	rig.shoulderShift = offset
	rig.choices = {} -- its grips are its own now
	local left = rig.arms.ArmL
	left.socket = turnGrip(left.socket, rig.hold.viewTurn - rig.hold.turn, rig.hold.across)
end

-- One bone of an arm as the model is saved (the neutral pose), in chassis Root space: what the
-- arm's hitboxes are placed around, on the server and in each client's welds alike.
function ArmPose.restBone(rig: Rig, name: ArmName, bone: BoneName): CFrame
	return rig.arms[name].rest[bone]
end

-- The arm moved from `bones` toward joint directions `toward`, `amount` of the way: each bone turns, and
-- each hangs from the one before, so the arm never comes apart on the way.
local function turnBones(
	arm: Arm,
	bones: Bones,
	toward: { [BoneName]: CFrame },
	amount: number,
	girdle: CFrame? -- the Clavicle at the end, if not at rest
): Bones
	local rest = arm.rest
	local clavicle = bones.Clavicle:Lerp(girdle or rest.Clavicle, amount)
	local function hang(parent: CFrame, parentRest: CFrame, name: BoneName): CFrame
		local at = parent * parentRest:ToObjectSpace(rest[name]).Position
		return CFrame.new(at) * bones[name].Rotation:Lerp(toward[name], amount)
	end
	local upper = hang(clavicle, rest.Clavicle, "UpperArm")
	local fore = hang(upper, rest.UpperArm, "Forearm")
	return { Clavicle = clavicle, UpperArm = upper, Forearm = fore, Hand = hang(fore, rest.Forearm, "Hand") }
end

local function vector(v: { read x: number, read y: number, read z: number }): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

-- The left Clavicle swung `degrees` forward about its pivot, in the chassis's own space.
local function protracted(arm: Arm, degrees: number): CFrame
	local rest = arm.rest.Clavicle
	return rest * CFrame.fromAxisAngle(rest:VectorToObjectSpace(UP), -math.rad(degrees))
end

-- An arm `amount` of the way from `bones` to pointing its upper arm and forearm the ways in `ways`
-- (chassis space), the wrist straight.
type Way = { read x: number, read y: number, read z: number }
local function pointArm(
	arm: Arm,
	bones: Bones,
	ways: { read upper: Way, read fore: Way },
	amount: number,
	protract: number? -- degrees the shoulder goes ahead on its girdle
): Bones
	if amount <= 0 then
		return bones
	end
	local upperWay, foreWay = vector(ways.upper).Unit, vector(ways.fore).Unit
	-- The hinge of a bent elbow, as solveArm has it: across the plane of both bones.
	local hinge = upperWay:Cross(upperWay + foreWay).Unit
	local base = arm.base.Rotation
	local function frame(way: Vector3, neutral: CFrame): CFrame
		return CFrame.fromMatrix(Vector3.zero, hinge, -way) * base * neutral
	end
	return turnBones(arm, bones, {
		UpperArm = frame(upperWay, arm.neutral.UpperArm),
		Forearm = frame(foreWay, arm.neutral.Forearm),
		Hand = frame(foreWay, arm.neutral.Hand),
	}, amount, if protract then protracted(arm, protract) else nil)
end

-- The left arm `amount` of the way from `bones` to raised for the Tactical (WeaponPoses.RAISED), in
-- chassis space: on every other screen, and where the server puts the arm's hitboxes.
function ArmPose.raise(rig: Rig, bones: Bones, amount: number, guard: boolean): Bones
	if amount <= 0 then
		return bones
	end
	local arm, ways = rig.arms.ArmL, if guard then WeaponPoses.GUARD_RAISED else WeaponPoses.RAISED
	local upper, fore = vector(ways.upper).Unit, vector(ways.fore).Unit
	-- The chassis rests a little tilted and the bones are saved plumb: this keeps the forearm level, or
	-- upright, and its Tactical's face, the bones' +Z, straight ahead.
	local plumb = ArmPose.chassis(rig, 0).Rotation
	local function frame(x: Vector3, way: Vector3, bone: BoneName): CFrame
		return plumb:Inverse() * CFrame.fromMatrix(Vector3.zero, x, -way) * plumb * arm.rest[bone].Rotation
	end
	local level = (-fore):Cross(-Vector3.zAxis).Unit
	return turnBones(arm, bones, {
		UpperArm = frame(upper:Cross(fore).Unit, upper, "UpperArm"),
		Forearm = frame(level, fore, "Forearm"),
		Hand = frame(level, fore, "Hand"),
	}, amount, protracted(arm, ways.protract))
end

-- The right arm `amount` of the way to its side, the weapon in it, behind an energy shield
-- (WeaponPoses.STOWED).
function ArmPose.stow(rig: Rig, bones: Bones, amount: number): Bones
	return pointArm(rig.arms.ArmR, bones, WeaponPoses.STOWED, amount)
end

-- The left arm `amount` of the way from `bones` to where `view` has it from the eye. `square`: leaves the
-- chassis's rest tilt out.
type ArmView = { read elbow: Way, read fore: Way, read outer: Way }
local function placeInView(rig: Rig, eye: Vector3, bones: Bones, amount: number, view: ArmView, square: boolean): Bones
	local arm = rig.arms.ArmL
	local fromEye = ArmPose.chassis(rig, 0):Inverse() * CFrame.new(eye)
	local way, outer = vector(view.fore).Unit, vector(view.outer).Unit
	-- The bones' own axes: Y back toward the elbow, X in, away from the arm's outer side.
	local y = -way
	local x = (-outer - y * -outer:Dot(y)).Unit
	-- The chassis rests a little tilted and the arm hangs plumb from it: square to the rival, a guard's
	-- forearm leaves that tilt out.
	local plumb = if square then ArmPose.chassis(rig, 0).Rotation else CFrame.identity
	local turn = fromEye.Rotation * CFrame.fromMatrix(Vector3.zero, x, y) * plumb * arm.base.Rotation
	local elbow = fromEye * (vector(view.elbow) * rig.scale)
	local fore = CFrame.new(elbow) * turn * arm.neutral.Forearm
	local hand = CFrame.new(fore * arm.rest.Forearm:ToObjectSpace(arm.rest.Hand).Position) * turn * arm.neutral.Hand
	return {
		Clavicle = bones.Clavicle,
		UpperArm = bones.UpperArm,
		Forearm = bones.Forearm:Lerp(fore, amount),
		Hand = bones.Hand:Lerp(hand, amount),
	}
end

-- The same from the own cockpit (WeaponPoses.RAISED_VIEW), placed from the eye: the viewmodel hides
-- the upper arm, so the forearm goes straight to where it frames well. `guard`: as an energy
-- shield wants it (WeaponPoses.GUARD_VIEW).
function ArmPose.raiseInView(rig: Rig, eye: Vector3, bones: Bones, amount: number, guard: boolean): Bones
	if amount <= 0 then
		return bones
	end
	return placeInView(
		rig,
		eye,
		bones,
		amount,
		if guard then WeaponPoses.GUARD_VIEW else WeaponPoses.RAISED_VIEW,
		guard
	)
end

local function between(a: Way, b: Way, t: number): Way
	return { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t }
end

-- The left arm in a melee blow (WeaponPoses.PUNCH): `away` of the way from `bones` into it, `out` of the way
-- from drawn back to stretched. On every other screen; the server leaves the arm's hitboxes be.
function ArmPose.punch(rig: Rig, bones: Bones, away: number, out: number): Bones
	local back, ahead = WeaponPoses.PUNCH.back, WeaponPoses.PUNCH.ahead
	local ways = { upper = between(back.upper, ahead.upper, out), fore = between(back.fore, ahead.fore, out) }
	return pointArm(rig.arms.ArmL, bones, ways, away, back.protract + (ahead.protract - back.protract) * out)
end

-- The torso's move at the hip behind that arm, for Logic/Melee.pose's `turn`: on every other screen and,
-- the same, under the server's hitboxes.
function ArmPose.blow(rig: Rig, turn: number): CFrame
	local body = if turn > 0 then WeaponPoses.PUNCH_BODY.back else WeaponPoses.PUNCH_BODY.ahead
	local share = math.abs(turn)
	return CFrame.new(0, -body.drop * rig.scale * share, 0)
		* CFrame.Angles(0, math.rad(body.yaw) * share, 0)
		* CFrame.Angles(math.rad(body.lean) * share, 0, 0)
end

-- The same from the own cockpit (WeaponPoses.PUNCH_VIEW), its upper arm in sight too.
function ArmPose.punchInView(rig: Rig, eye: Vector3, bones: Bones, away: number, out: number): Bones
	if away <= 0 then
		return bones
	end
	local back, ahead = WeaponPoses.PUNCH_VIEW.back, WeaponPoses.PUNCH_VIEW.ahead
	local outer = between(back.outer, ahead.outer, out)
	local placed = placeInView(rig, eye, bones, away, {
		elbow = between(back.elbow, ahead.elbow, out),
		fore = between(back.fore, ahead.fore, out),
		outer = outer,
	}, false)
	-- The viewmodel's shoulder is not where this arm comes from: the upper arm hangs from its elbow.
	local arm = rig.arms.ArmL
	local fromEye = ArmPose.chassis(rig, 0):Inverse() * CFrame.new(eye)
	local y = -vector(between(back.upper, ahead.upper, out)).Unit
	local side = -vector(outer).Unit
	local x = (side - y * side:Dot(y)).Unit
	local turn = fromEye.Rotation * CFrame.fromMatrix(Vector3.zero, x, y) * arm.base.Rotation * arm.neutral.UpperArm
	local elbow = placed.Forearm.Position
	placed.UpperArm = CFrame.new(elbow) * turn * CFrame.new(-arm.rest.UpperArm:ToObjectSpace(arm.rest.Forearm).Position)
	return placed
end

-- An arm, with whatever its hand holds, moved `offset` studs (of the poses' own size) as the pilot's eye sees it.
function ArmPose.moveInView(rig: Rig, eye: Vector3, bones: Bones, offset: Vector3): Bones
	local fromEye = ArmPose.chassis(rig, 0):Inverse() * CFrame.new(eye)
	local by = fromEye:VectorToWorldSpace(offset * rig.scale)
	return {
		Clavicle = bones.Clavicle + by,
		UpperArm = bones.UpperArm + by,
		Forearm = bones.Forearm + by,
		Hand = bones.Hand + by,
	}
end

-- Drives the arm's Girdle, Shoulder, Elbow and Wrist joints (Motor6D.Transform) to `bones`.
function ArmPose.apply(rig: Rig, name: ArmName, bones: Bones)
	local arm = rig.arms[name]
	-- Part1 = Part0 * C0 * Transform * C1:Inverse()
	local girdle = arm.girdle
	if girdle then
		girdle.Transform = (arm.base * girdle.C0):Inverse() * bones.Clavicle * girdle.C1
	end
	arm.shoulder.Transform = (bones.Clavicle * arm.shoulder.C0):Inverse() * bones.UpperArm * arm.shoulder.C1
	arm.elbow.Transform = (bones.UpperArm * arm.elbow.C0):Inverse() * bones.Forearm * arm.elbow.C1
	arm.wrist.Transform = (bones.Forearm * arm.wrist.C0):Inverse() * bones.Hand * arm.wrist.C1
end

return ArmPose
