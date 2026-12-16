--!strict
-- Two-bone IK (the legs, Logic/LegIK, use it; the arms have their own 7-DoF solve in
-- ArmPose): given the shoulder, where the wrist must go and a pole that says which way the
-- elbow bends, finds the elbow. Plain numbers, no Roblox types, so Lune can test it; the caller turns the
-- result into joint rotations.

export type Vec = { x: number, y: number, z: number }

local ArmIK = {}

-- Keeps the arm a hair short of fully straight or fully folded, where the elbow is undefined.
local SLACK = 1e-4

local function vec(x: number, y: number, z: number): Vec
	return { x = x, y = y, z = z }
end

local function sub(a: Vec, b: Vec): Vec
	return vec(a.x - b.x, a.y - b.y, a.z - b.z)
end

local function addScaled(a: Vec, b: Vec, s: number): Vec
	return vec(a.x + b.x * s, a.y + b.y * s, a.z + b.z * s)
end

local function dot(a: Vec, b: Vec): number
	return a.x * b.x + a.y * b.y + a.z * b.z
end

local function length(a: Vec): number
	return math.sqrt(dot(a, a))
end

-- Any unit vector perpendicular to the unit vector `d`.
local function perpendicular(d: Vec): Vec
	local helper = if math.abs(d.y) < 0.9 then vec(0, 1, 0) else vec(1, 0, 0)
	local p = addScaled(helper, d, -dot(helper, d))
	local size = length(p)
	return vec(p.x / size, p.y / size, p.z / size)
end

ArmIK.vec = vec

--[[
	Returns the elbow, the point the wrist actually reaches and whether it reached `target`.

	The upper arm (`upper`, shoulder to elbow) and the forearm (`lower`, elbow to wrist) keep
	their lengths. If the target is out of reach the arm points at it, straight (or folded),
	and the wrist stops short. The elbow bends toward `pole`, a point in space; a pole on the
	shoulder-to-target line gives no direction, so any perpendicular one is used.
]]
function ArmIK.solve(shoulder: Vec, target: Vec, pole: Vec, upper: number, lower: number): (Vec, Vec, boolean)
	assert(upper > 0 and lower > 0, "arm bones need a positive length")
	local toTarget = sub(target, shoulder)
	local distance = length(toTarget)
	local reach = upper + lower
	local fold = math.abs(upper - lower)

	local direction: Vec
	if distance < 1e-9 then
		-- Target on the shoulder: any direction works, the pole decides the elbow.
		direction = perpendicular(vec(0, 1, 0))
	else
		direction = vec(toTarget.x / distance, toTarget.y / distance, toTarget.z / distance)
	end

	local reached = distance <= reach + SLACK and distance >= fold - SLACK
	local d = math.clamp(distance, fold + SLACK, reach - SLACK)

	-- Law of cosines: how far the elbow sits along the line and how far it stands off it.
	local along = (upper * upper + d * d - lower * lower) / (2 * d)
	local off = math.sqrt(math.max(upper * upper - along * along, 0))

	local toPole = sub(pole, shoulder)
	local bend = addScaled(toPole, direction, -dot(toPole, direction))
	local bendSize = length(bend)
	if bendSize < 1e-6 then
		bend = perpendicular(direction)
	else
		bend = vec(bend.x / bendSize, bend.y / bendSize, bend.z / bendSize)
	end

	local elbow = addScaled(addScaled(shoulder, direction, along), bend, off)
	local wrist = if reached then target else addScaled(shoulder, direction, d)
	return elbow, wrist, reached
end

return ArmIK
