--!strict
-- Where a Frame's chassis and arm bones are for a weapon pose blend (Logic/WeaponPose: 0 Rest,
-- 1 Fire) and the pilot's vertical aim, shared by the client (draws them) and the server
-- (hitboxes in the rewind). The chassis tilts at the hip (the Waist joint on the movement
-- Root); in Fire the weapon also turns around the line between the shoulders.
--
-- The weapon's grip (its Montaje) goes where WeaponPoses.GRIP says, relative to the chassis
-- Root; the right hand holds it by its Agarre and the left hand holds the weapon's Agarre_Apoyo
-- by its Apoyo (both Attachments on the Hand bone, at the palm); two-bone IK (Logic/ArmIK)
-- finds each elbow. Everything is in the chassis
-- Root's space and read from the joints' C0/C1, never from where the parts happen to be.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmIK = require(ReplicatedStorage.Shared.Logic.ArmIK)
local ViewmodelFraming = require(ReplicatedStorage.Shared.Logic.ViewmodelFraming)
local WeaponPoses = require(ReplicatedStorage.Shared.Data.WeaponPoses)

local ArmPose = {}

export type ArmName = "ArmR" | "ArmL"
export type BoneName = "UpperArm" | "Forearm" | "Hand"
export type Bones = { [BoneName]: CFrame }

type Arm = {
	shoulder: Motor6D,
	elbow: Motor6D,
	wrist: Motor6D,
	base: CFrame, -- the arm's Root, parent of the Shoulder joint
	rest: Bones,
	upperLength: number, -- shoulder pivot to elbow pivot
	lowerLength: number, -- elbow pivot to wrist pivot
	bend: Vector3, -- which way the elbow points, off the shoulder-to-wrist line
	upperBasis: CFrame, -- each bone's direction and bend plane in Rest
	foreBasis: CFrame,
	socket: CFrame, -- the weapon point this hand holds, relative to the weapon's Montaje
	hold: CFrame, -- the Hand relative to that point
	slides: boolean, -- the hand may turn around the barrel at its point (a foregrip hand)
	wristRest: CFrame, -- the Hand relative to the Forearm in the model
	foreAxis: Vector3, -- the forearm's long axis, in the Forearm's space
}

export type Rig = {
	chassisRoot: BasePart,
	waist: Motor6D, -- movement Root -> chassis Root, pivot at the hip
	shoulders: Vector3, -- midpoint between the shoulder pivots, chassis space
	arms: { [ArmName]: Arm },
}

ArmPose.ARMS = table.freeze({ "ArmR", "ArmL" } :: { ArmName })

local POLE_REACH = 10 -- how far along the bend direction the pole point sits
local SLIDE_MAX = math.rad(80) -- how far a foregrip hand may turn around the barrel
local SLIDE_STEPS = 8 -- coarse steps each way when finding that turn
local FOREARM_TWIST = math.rad(80) -- how far a forearm turns about its own axis
local WRIST_MAX = math.rad(25) -- how far a foregrip hand's wrist bends off the model's hold

-- The grip of `pose`, relative to the chassis Root.
local function place(grip: WeaponPoses.GripPlacement): CFrame
	local p = grip.position
	return CFrame.new(p.x, p.y, p.z)
		* CFrame.fromEulerAnglesYXZ(math.rad(grip.pitch), math.rad(grip.yaw), math.rad(grip.roll))
end

function ArmPose.placement(pose: WeaponPoses.Pose): CFrame
	return place(WeaponPoses.GRIP[pose])
end

local GRIP_REST = ArmPose.placement("Rest")
local GRIP_FIRE = ArmPose.placement("Fire")
ArmPose.GRIP_FIRE = GRIP_FIRE
local GRIP_RUN = ArmPose.placement("Run")

-- The grip from the cockpit (client only), relative to the chassis Root as it sits level: the
-- weapon framed by `framing` (Logic/ViewmodelFraming) around the eye `eye` (movement Root
-- space). `muzzle` is the weapon's Boca seen from its Montaje (the grip), barrel along -Z.
function ArmPose.cockpit(rig: Rig, eye: Vector3, framing: ViewmodelFraming.Framing, muzzle: Vector3): CFrame
	local at, bore = ViewmodelFraming.muzzle(framing)
	local look = Vector3.new(bore.x, bore.y, bore.z)
	local muzzleFrame = CFrame.lookAt(Vector3.new(at.x, at.y, at.z), Vector3.new(at.x, at.y, at.z) + look)
		* CFrame.Angles(0, 0, -math.rad(framing.cant))
	return ArmPose.chassis(rig, 0):Inverse() * CFrame.new(eye) * muzzleFrame * CFrame.new(-muzzle)
end

-- A rotation whose X axis is the bone and whose Y axis is the normal of the arm's plane.
local function basis(along: Vector3, normal: Vector3): CFrame
	return CFrame.fromMatrix(Vector3.zero, along.Unit, normal.Unit)
end

local function toVec(v: Vector3): ArmIK.Vec
	return ArmIK.vec(v.X, v.Y, v.Z)
end

local function toVector3(v: ArmIK.Vec): Vector3
	return Vector3.new(v.x, v.y, v.z)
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

-- Reads one arm's bones from its joints, as they are in the model (Rest).
local function readArm(arm: Model, base: CFrame): Arm?
	local shoulder, elbow, wrist = motor(arm, "Shoulder"), motor(arm, "Elbow"), motor(arm, "Wrist")
	if shoulder == nil or elbow == nil or wrist == nil then
		return nil
	end
	local upper = base * shoulder.C0 * shoulder.C1:Inverse()
	local fore = upper * elbow.C0 * elbow.C1:Inverse()
	local hand = fore * wrist.C0 * wrist.C1:Inverse()

	local line = hand.Position - upper.Position
	local toElbow = fore.Position - upper.Position
	local bend = toElbow - line.Unit * toElbow:Dot(line.Unit)
	local normal = toElbow:Cross(line)
	return {
		shoulder = shoulder,
		elbow = elbow,
		wrist = wrist,
		base = base,
		rest = { UpperArm = upper, Forearm = fore, Hand = hand },
		upperLength = toElbow.Magnitude,
		lowerLength = (hand.Position - fore.Position).Magnitude,
		bend = bend.Unit,
		upperBasis = basis(toElbow, normal),
		foreBasis = basis(hand.Position - fore.Position, normal),
		socket = CFrame.identity, -- set by ArmPose.read
		hold = CFrame.identity,
		slides = false,
		wristRest = fore:ToObjectSpace(hand),
		foreAxis = fore:VectorToObjectSpace(hand.Position - fore.Position).Unit,
	}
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
	local right = readArm(armR, jointR.C0 * jointR.C1:Inverse())
	local left = readArm(armL, jointL.C0 * jointL.C1:Inverse())
	if right == nil or left == nil or right.wrist.Part1 ~= agarre.Parent or left.wrist.Part1 ~= palm.Parent then
		return nil
	end
	-- Right hand: its Agarre is the weapon's Montaje.
	right.hold = agarre.CFrame:Inverse()
	-- Left hand: its Apoyo is the weapon's Agarre_Apoyo.
	left.socket = montaje.CFrame:Inverse() * apoyo.CFrame
	left.hold = palm.CFrame:Inverse()
	left.slides = true
	return {
		chassisRoot = chassisRoot,
		waist = waist,
		shoulders = (right.rest.UpperArm.Position + left.rest.UpperArm.Position) / 2,
		arms = { ArmR = right, ArmL = left },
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
function ArmPose.twist(alpha: number): number
	return math.rad(WeaponPoses.FIRE_TWIST) * math.clamp(alpha, 0, 1)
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

-- The bones of one arm, in chassis Root space, for the blend `alpha` (0 Rest, 1 Fire) and the
-- weapon's share of the vertical aim, `weaponPitch` radians (it only applies as far as the
-- weapon is raised). Turning around the shoulder line keeps both hands' distance to their
-- shoulders, so whatever the arms reach in Fire they still reach. `fire` replaces the Fire
-- grip (the own client passes ArmPose.cockpit; the server never does). `run`, 0 to 1 (eased,
-- Logic/RunPose.ease), carries the lowered weapon across the chest into the Run grip. `twist`
-- is the chassis's turn into the bladed stance (ArmPose.twist, as the Waist has it): the
-- weapon turns back by it around the hip, so it keeps pointing where the legs face.
function ArmPose.bones(
	rig: Rig,
	name: ArmName,
	alpha: number,
	weaponPitch: number,
	fire: CFrame?,
	run: number?,
	twist: number?
): Bones
	local arm = rig.arms[name]
	-- From the unturned chassis into the turned one, around the hip (the Waist's pivot).
	local hip = rig.waist.C1
	local unturn = if twist and twist ~= 0 then hip * CFrame.Angles(0, twist, 0) * hip:Inverse() else CFrame.identity
	local shoulders = unturn:PointToObjectSpace(rig.shoulders)
	local lift = CFrame.new(shoulders) * CFrame.Angles(weaponPitch * alpha, 0, 0) * CFrame.new(-shoulders)
	local grip = unturn * lift * GRIP_REST:Lerp(fire or GRIP_FIRE, alpha)
	if run and run > 0 then
		grip = grip:Lerp(GRIP_RUN, math.clamp(run, 0, 1) * (1 - alpha))
	end
	local shoulder = arm.rest.UpperArm.Position
	local pole = shoulder + arm.bend * POLE_REACH
	local point = grip * arm.socket
	local barrel = grip.LookVector

	-- The arm for the hand turned `turn` radians around the barrel at its point: the bones, and
	-- how far the wrist bends off the model's hold (its swing; a turn about the forearm's own
	-- axis is the forearm's, as a real forearm turns).
	local function reach(turn: number): (Bones, number)
		local held = if turn == 0
			then point
			else CFrame.new(point.Position) * CFrame.fromAxisAngle(barrel, turn) * point.Rotation
		local hand = held * arm.hold
		local elbowV, wristV =
			ArmIK.solve(toVec(shoulder), toVec(hand.Position), toVec(pole), arm.upperLength, arm.lowerLength)
		local elbow, wrist = toVector3(elbowV), toVector3(wristV)
		local normal = (elbow - shoulder):Cross(wrist - shoulder)
		local forearm = CFrame.new(elbow)
			* (basis(wrist - elbow, normal) * arm.foreBasis:Inverse())
			* arm.rest.Forearm.Rotation
		local handFrame = CFrame.new(wrist) * hand.Rotation
		-- Where the hand's rest direction along the forearm points now, in the Forearm's space.
		local wristNow = forearm:ToObjectSpace(handFrame)
		local along = wristNow:VectorToWorldSpace(arm.wristRest:VectorToObjectSpace(arm.foreAxis))
		local swing = math.acos(math.clamp(along:Dot(arm.foreAxis), -1, 1))
		local swingAxis = along:Cross(arm.foreAxis)
		local bend = swing
		if arm.slides and swing > WRIST_MAX and swingAxis.Magnitude > 1e-6 then
			-- A foregrip hand bends no further: it turns the rest at the wrist, toward the
			-- forearm, and lets its palm leave the foregrip a little. (The weapon hangs from the
			-- right hand, which must hold its pose.)
			local excess = forearm:VectorToWorldSpace(swingAxis.Unit)
			handFrame = CFrame.new(wrist) * CFrame.fromAxisAngle(excess, swing - WRIST_MAX) * hand.Rotation
			wristNow = forearm:ToObjectSpace(handFrame)
			swing = WRIST_MAX
		end
		-- The twist left once the swing is taken out goes to the forearm.
		local unswing = if swingAxis.Magnitude > 1e-6
			then CFrame.fromAxisAngle(swingAxis.Unit, swing)
			else CFrame.identity
		local twisted = unswing * wristNow.Rotation * arm.wristRest.Rotation:Inverse()
		local twistAxis, twistAngle = twisted:ToAxisAngle()
		local signed = if twistAxis:Dot(arm.foreAxis) >= 0 then twistAngle else -twistAngle
		forearm *= CFrame.fromAxisAngle(arm.foreAxis, math.clamp(signed, -FOREARM_TWIST, FOREARM_TWIST))
		return {
			UpperArm = CFrame.new(shoulder)
				* (basis(elbow - shoulder, normal) * arm.upperBasis:Inverse())
				* arm.rest.UpperArm.Rotation,
			Forearm = forearm,
			Hand = handFrame,
		},
			bend
	end

	if not arm.slides then
		return (reach(0))
	end
	-- A foregrip hand turns around the barrel to where its wrist bends least: coarse steps,
	-- then a parabola through the best three, so the turn moves smoothly between frames.
	local bestI, best = 0, math.huge
	local swings = {}
	for i = -SLIDE_STEPS, SLIDE_STEPS do
		local _, swing = reach(SLIDE_MAX * i / SLIDE_STEPS)
		swings[i] = swing
		if swing < best then
			bestI, best = i, swing
		end
	end
	local step = SLIDE_MAX / SLIDE_STEPS
	local turn = bestI * step
	if bestI > -SLIDE_STEPS and bestI < SLIDE_STEPS then
		local a, b, c = swings[bestI - 1], swings[bestI], swings[bestI + 1]
		local curve = a - 2 * b + c
		if curve > 1e-9 then
			turn += step * math.clamp((a - c) / (2 * curve), -0.5, 0.5)
		end
	end
	return (reach(turn))
end

-- Drives the arm's Shoulder, Elbow and Wrist joints (Motor6D.Transform) to `bones`.
function ArmPose.apply(rig: Rig, name: ArmName, bones: Bones)
	local arm = rig.arms[name]
	-- Part1 = Part0 * C0 * Transform * C1:Inverse()
	arm.shoulder.Transform = (arm.base * arm.shoulder.C0):Inverse() * bones.UpperArm * arm.shoulder.C1
	arm.elbow.Transform = (bones.UpperArm * arm.elbow.C0):Inverse() * bones.Forearm * arm.elbow.C1
	arm.wrist.Transform = (bones.Forearm * arm.wrist.C0):Inverse() * bones.Hand * arm.wrist.C1
end

return ArmPose
