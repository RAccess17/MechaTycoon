--!strict
-- Mechanical limits for the Frame's legs (docs/direccion-arte.md, "Reglas de peso"; the steps
-- come from Logic/Gait). Before the two-bone solve (Logic/ArmIK), a foot's target is pulled
-- back inside what the leg can do: no stretching past its reach (a dash drags the feet instead),
-- no folding past the knee's stop, and no crossing toward the other foot, so the legs never
-- clip into each other. Everything is in the legs Root's space: x to the right, y up, z back.
-- Plain numbers, so Lune can test it.

local ArmIK = require("./ArmIK")

export type Vec = ArmIK.Vec

export type Limits = {
	upper: number, -- hip to knee
	lower: number, -- knee to ankle
	reach: number, -- share of the straight leg the foot may reach, below 1
	kneeMax: number, -- radians the knee may bend from straight
	footGap: number, -- studs: the closest a foot may come to the middle line
	lateral: number, -- studs: how far a foot may go out past its hip
}

local LegIK = {}

local vec = ArmIK.vec

local function length(v: Vec): number
	return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
end

-- The longest and shortest hip-to-ankle distance the leg allows.
function LegIK.range(limits: Limits): (number, number)
	local u, l = limits.upper, limits.lower
	local longest = (u + l) * limits.reach
	-- The knee's inner angle is pi - kneeMax at the stop: law of cosines.
	local shortest = math.sqrt(u * u + l * l - 2 * u * l * math.cos(math.pi - limits.kneeMax))
	return longest, shortest
end

--[[
	Returns where the foot (the ankle) may go, nearest to `foot`, and whether it had to move.
	`hip` is the hip joint, `side` -1 for the left leg and 1 for the right. Height is kept when
	the foot is pulled in from too far (it stays on the ground and slides toward the hip); a foot
	too close is pushed straight away from the hip.
]]
function LegIK.limitFoot(hip: Vec, foot: Vec, side: number, limits: Limits): (Vec, boolean)
	local x, y, z = foot.x, foot.y, foot.z
	local moved = false

	-- Sideways: never past the middle gap, never far out.
	local inner, outer = limits.footGap, math.abs(hip.x) + limits.lateral
	local out = side * x
	if out < inner or out > outer then
		x = side * math.clamp(out, inner, outer)
		moved = true
	end

	local longest, shortest = LegIK.range(limits)
	local dx, dy, dz = x - hip.x, y - hip.y, z - hip.z
	local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
	if distance > longest then
		if math.abs(dy) < longest then
			-- Keep the height, pull in on the ground plane.
			local flat = math.sqrt(dx * dx + dz * dz)
			local allowed = math.sqrt(longest * longest - dy * dy)
			local k = if flat > 1e-9 then allowed / flat else 0
			dx, dz = dx * k, dz * k
		else
			local k = longest / distance
			dx, dy, dz = dx * k, dy * k, dz * k
		end
		moved = true
	elseif distance < shortest then
		local k = if distance > 1e-9 then shortest / distance else 0
		if k == 0 then
			dy = -shortest
		else
			dx, dy, dz = dx * k, dy * k, dz * k
		end
		moved = true
	end
	-- The reach pull can move the foot sideways toward the middle again; the gap wins.
	local result = vec(hip.x + dx, hip.y + dy, hip.z + dz)
	if side * result.x < inner then
		result = vec(side * inner, result.y, result.z)
	end
	return result, moved
end

-- The knee for an ankle at `foot` (inside the limits), bent toward `pole`.
function LegIK.knee(hip: Vec, foot: Vec, pole: Vec, limits: Limits): Vec
	local knee = ArmIK.solve(hip, foot, pole, limits.upper, limits.lower)
	return knee
end

LegIK.length = length

return LegIK
