--!strict
-- Where a Frame's chassis and arm bones are for a weapon pose blend (Logic/WeaponPose: 0 Rest,
-- 1 Fire) and the pilot's vertical aim, shared by the client (draws them) and the server
-- (hitboxes in the rewind). The chassis tilts at the hip (the Waist joint on the movement
-- Root); in Fire the weapon also turns around the line between the shoulders.
--
-- The weapon's grip (its Montaje) goes where WeaponPoses.GRIP says, relative to the chassis
-- Root; each hand keeps the hold it has in the model (right hand on the grip, left hand on
-- Agarre_Apoyo); two-bone IK (Logic/ArmIK) finds each elbow. Everything is in the chassis
-- Root's space and read from the joints' C0/C1, never from where the parts happen to be.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmIK = require(ReplicatedStorage.Shared.Logic.ArmIK)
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
}

export type Rig = {
	chassisRoot: BasePart,
	waist: Motor6D, -- movement Root -> chassis Root, pivot at the hip
	shoulders: Vector3, -- midpoint between the shoulder pivots, chassis space
	arms: { [ArmName]: Arm },
}

ArmPose.ARMS = table.freeze({ "ArmR", "ArmL" } :: { ArmName })

local POLE_REACH = 10 -- how far along the bend direction the pole point sits

-- The grip of `pose`, relative to the chassis Root.
function ArmPose.placement(pose: WeaponPoses.Pose): CFrame
	local grip = WeaponPoses.GRIP[pose]
	local p = grip.position
	return CFrame.new(p.x, p.y, p.z)
		* CFrame.fromEulerAnglesYXZ(math.rad(grip.pitch), math.rad(grip.yaw), math.rad(grip.roll))
end

local GRIP_REST = ArmPose.placement("Rest")
local GRIP_FIRE = ArmPose.placement("Fire")
ArmPose.GRIP_FIRE = GRIP_FIRE
ArmPose.GRIP_COCKPIT = ArmPose.placement("CockpitFire")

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
	local agarre = attachment(armR, "Agarre")
	local montaje, apoyo = attachment(weapon, "Montaje"), attachment(weapon, "Agarre_Apoyo")
	if not (chassisRoot and waist and jointR and jointL and agarre and montaje and apoyo) then
		return nil
	end
	local right = readArm(armR, jointR.C0 * jointR.C1:Inverse())
	local left = readArm(armL, jointL.C0 * jointL.C1:Inverse())
	if right == nil or left == nil or right.wrist.Part1 ~= agarre.Parent then
		return nil
	end
	-- Right hand: its Agarre is the weapon's Montaje.
	right.hold = agarre.CFrame:Inverse()
	-- Left hand: on Agarre_Apoyo, holding it the way the model does in Rest.
	local montajeRest = right.rest.Hand * agarre.CFrame
	left.socket = montaje.CFrame:Inverse() * apoyo.CFrame
	left.hold = (montajeRest * left.socket):Inverse() * left.rest.Hand
	return {
		chassisRoot = chassisRoot,
		waist = waist,
		shoulders = (right.rest.UpperArm.Position + left.rest.UpperArm.Position) / 2,
		arms = { ArmR = right, ArmL = left },
	}
end

-- The chassis Root relative to the movement Root, tilted `pitch` radians (up positive) at the hip.
function ArmPose.chassis(rig: Rig, pitch: number): CFrame
	return rig.waist.C0 * CFrame.Angles(pitch, 0, 0) * rig.waist.C1:Inverse()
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

-- Drives the Waist joint to tilt the chassis `pitch` radians.
function ArmPose.tilt(rig: Rig, pitch: number)
	rig.waist.Transform = CFrame.Angles(pitch, 0, 0)
end

-- The bones of one arm, in chassis Root space, for the blend `alpha` (0 Rest, 1 Fire) and the
-- weapon's share of the vertical aim, `weaponPitch` radians (it only applies as far as the
-- weapon is raised). Turning around the shoulder line keeps both hands' distance to their
-- shoulders, so whatever the arms reach in Fire they still reach. `fire` replaces the Fire
-- grip (the own client passes GRIP_COCKPIT; the server never does).
function ArmPose.bones(rig: Rig, name: ArmName, alpha: number, weaponPitch: number, fire: CFrame?): Bones
	local arm = rig.arms[name]
	local lift = CFrame.new(rig.shoulders) * CFrame.Angles(weaponPitch * alpha, 0, 0) * CFrame.new(-rig.shoulders)
	local grip = lift * GRIP_REST:Lerp(fire or GRIP_FIRE, alpha)
	local hand = grip * arm.socket * arm.hold
	local shoulder = arm.rest.UpperArm.Position
	local elbowV, wristV = ArmIK.solve(
		toVec(shoulder),
		toVec(hand.Position),
		toVec(shoulder + arm.bend * POLE_REACH),
		arm.upperLength,
		arm.lowerLength
	)
	local elbow, wrist = toVector3(elbowV), toVector3(wristV)
	local normal = (elbow - shoulder):Cross(wrist - shoulder)
	return {
		UpperArm = CFrame.new(shoulder)
			* (basis(elbow - shoulder, normal) * arm.upperBasis:Inverse())
			* arm.rest.UpperArm.Rotation,
		Forearm = CFrame.new(elbow)
			* (basis(wrist - elbow, normal) * arm.foreBasis:Inverse())
			* arm.rest.Forearm.Rotation,
		Hand = CFrame.new(wrist) * hand.Rotation,
	}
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
