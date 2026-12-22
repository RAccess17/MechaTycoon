--!strict
-- Poses a Frame's legs through their Hip, Knee and Ankle Motor6Ds (Logic/LegIK): the client's steps
-- (LegsController) and a Frame on show that only stands (FrameBuilder.statue) use the same solve and
-- the same shooter's stance (GameFeel.STAND).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmIK = require(ReplicatedStorage.Shared.Logic.ArmIK)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local LegIK = require(ReplicatedStorage.Shared.Logic.LegIK)
local Locomotion = require(ReplicatedStorage.Shared.Data.Locomotion)

local LegPose = {}

local SIDES = { "L", "R" }
local POLE_AHEAD = 20 -- studs ahead of the knee: the knees bend forward

export type Leg = {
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

export type Legs = {
	pelvis: Motor6D,
	pelvisRest: CFrame, -- the Pelvis bone in the legs Root's space, at rest
	legs: { Leg },
	ankle: number, -- ankle height above the ground, standing
}

local function motor(parent: Instance?, name: string): Motor6D?
	local found = parent and parent:FindFirstChild(name)
	return if found and found:IsA("Motor6D") then found else nil
end

-- A joint's offset from Part0 to Part1 at rest.
local function restOffset(joint: Motor6D): CFrame
	return joint.C0 * joint.C1:Inverse()
end

function LegPose.toVec(v: Vector3): ArmIK.Vec
	return ArmIK.vec(v.X, v.Y, v.Z)
end

function LegPose.fromVec(v: ArmIK.Vec): Vector3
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

-- Reads a legs model's joints as it is saved, or nil if it is not complete.
function LegPose.read(legsModel: Model): Legs?
	local legsRoot = legsModel.PrimaryPart
	local rig = legsModel:FindFirstChild("Rig")
	local pelvis = motor(legsRoot, "Pelvis")
	local pelvisBone = rig and rig:FindFirstChild("Pelvis")
	if not (legsRoot and rig and pelvis and pelvisBone) then
		return nil
	end
	local pelvisRest = restOffset(pelvis)
	local legs: { Leg } = {}
	local ankle = 0
	for _, side in SIDES do
		local hip = motor(pelvisBone, "Hip" .. side)
		local knee = motor(rig:FindFirstChild("Thigh" .. side), "Knee" .. side)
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
	end
	return { pelvis = pelvis, pelvisRest = pelvisRest, legs = legs, ankle = ankle }
end

-- Where the shooter's stance puts a foot from its place at rest, legs Root space: the left ahead, the
-- right, on the weapon's side, behind, both further apart. `side`: -1 left, 1 right.
local function stanceOffset(side: number, class: Locomotion.ChassisClass): Vector3
	local stand = GameFeel.STAND
	if side < 0 then
		return Vector3.new(-stand.splayFront[class], 0, -stand.front[class])
	end
	return Vector3.new(stand.splay[class], 0, stand.back[class])
end

function LegPose.stanceOffset(leg: Leg, class: Locomotion.ChassisClass): Vector3
	return stanceOffset(leg.side, class)
end

-- How the stance turns a leg, knee and foot alike, `amount` of the way: out, the one behind more.
function LegPose.stanceTurn(leg: Leg, class: Locomotion.ChassisClass, amount: number): CFrame
	local stand = GameFeel.STAND
	return CFrame.Angles(
		0,
		-leg.side * (if leg.side > 0 then stand.turnBack[class] else stand.turnFront[class]) * amount,
		0
	)
end

-- How the stance moves the hips, `amount` of the way: down, and turned with the left one ahead.
function LegPose.stanceHips(class: Locomotion.ChassisClass, amount: number): CFrame
	local stand = GameFeel.STAND
	return CFrame.new(0, -stand.drop[class] * amount, 0) * CFrame.Angles(0, -stand.hips * amount, 0)
end

-- Whether a Frame at `speed` stands, 0 to 1.
function LegPose.still(speed: number, walkSpeed: number): number
	return 1 - math.clamp(speed / math.max(walkSpeed, 1e-6) / GameFeel.STAND.untilPace, 0, 1)
end

-- How much of the stance it keeps while it moves `forward` and `aside` studs per second, 0 to 1, and how
-- much of that move is sideways.
function LegPose.hold(forward: number, aside: number, walkSpeed: number, runSpeed: number): (number, number)
	local speed = math.sqrt(forward * forward + aside * aside)
	local still = LegPose.still(speed, walkSpeed)
	if speed < 1e-3 then
		return 1, 0
	end
	local sideways = (aside / speed) ^ 2
	local from = walkSpeed * 1.1
	local walks = 1 - math.clamp((speed - from) / math.max(runSpeed - from, 1e-3), 0, 1)
	local kept = walks * (sideways + GameFeel.STAND.ahead * (1 - sideways))
	return still + (1 - still) * kept, sideways
end

-- How far into the stance a Frame is `dt` seconds later, on its way to `hold`: the same on every screen
-- and for the server's hitboxes.
function LegPose.settle(standing: number, hold: number, dt: number): number
	return standing + (hold - standing) * (1 - math.exp(-GameFeel.STAND.ease * dt))
end

-- Which leg a Legs hitbox covers, by its name: -1 left, 1 right, 0 the hips.
function LegPose.boxSide(name: string): number
	return if string.match(name, "_I$") then -1 elseif string.match(name, "_D$") then 1 else 0
end

-- A Legs hitbox in the stance: `rest` is where it is at rest, in the Root's axes. A leg's leans from the
-- hip to where its foot went; the hips' comes down with them.
function LegPose.standBox(
	rest: CFrame,
	half: Vector3,
	side: number,
	class: Locomotion.ChassisClass,
	amount: number
): CFrame
	if amount <= 0 then
		return rest
	elseif side == 0 then
		return CFrame.new(0, -GameFeel.STAND.drop[class] * amount, 0) * rest
	end
	local top = rest.Position + Vector3.new(0, half.Y, 0)
	local way = stanceOffset(side, class) * amount - Vector3.new(0, 2 * half.Y, 0)
	local axis = (-Vector3.yAxis):Cross(way)
	local lean = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(-way.Unit.Y, -1, 1)))
	return CFrame.new(top) * lean * CFrame.new(-top) * rest
end

--[[
	Poses one leg so its ankle reaches `target` with the foot turned `footTurn`. Both are in the
	space of the pelvis at rest (the legs Root's space as if the pelvis had not moved): the
	solve and the limits use the rest pose as built, and the Pelvis joint carries the hips to
	where the sway put them.
]]
function LegPose.pose(pelvisRest: CFrame, leg: Leg, target: Vector3, footTurn: CFrame, turn: CFrame?)
	local hipPos = leg.thighRest.Position
	-- The knee points where the leg is turned to, and the whole leg turns with it.
	local pole = leg.shinRest.Position + (turn or CFrame.identity) * (leg.pole - leg.shinRest.Position)
	local knee =
		LegPose.fromVec(LegIK.knee(LegPose.toVec(hipPos), LegPose.toVec(target), LegPose.toVec(pole), leg.limits))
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
	leg.hip.Transform = leg.hip.C0:Inverse() * pelvisRest:Inverse() * thigh * leg.hip.C1
	leg.knee.Transform = leg.knee.C0:Inverse() * thigh:Inverse() * shin * leg.knee.C1
	leg.ankle.Transform = leg.ankle.C0:Inverse() * shin:Inverse() * foot * leg.ankle.C1
end

-- Stands a whole Frame in the shooter's stance: its legs and the hip its torso rides on (`waist`).
function LegPose.stand(legsModel: Model, waist: Motor6D?, class: Locomotion.ChassisClass)
	local posed = LegPose.read(legsModel)
	if posed == nil then
		return
	end
	local hips = LegPose.stanceHips(class, 1)
	posed.pelvis.Transform = hips
	if waist then
		waist.Transform = CFrame.new(0, -GameFeel.STAND.drop[class], 0)
	end
	local moved = posed.pelvisRest * hips * posed.pelvisRest:Inverse()
	for _, leg in posed.legs do
		local wanted = moved:PointToObjectSpace(leg.footRest.Position + LegPose.stanceOffset(leg, class))
		local limited =
			LegIK.limitFoot(LegPose.toVec(leg.thighRest.Position), LegPose.toVec(wanted), leg.side, leg.limits)
		local turn = LegPose.stanceTurn(leg, class, 1)
		LegPose.pose(
			posed.pelvisRest,
			leg,
			LegPose.fromVec(limited),
			moved.Rotation:Inverse() * turn * leg.footRest.Rotation,
			moved.Rotation:Inverse() * turn
		)
	end
end

return LegPose
