--!strict
-- Rules of the melee blow (Data/Melee): its button and times, whom it reaches and how the arm moves.
-- Pure functions, the same in the simulation, on the server and on each client. Tested with Lune
-- (tests/Melee.spec.luau).

local MeleeData = require("../Data/Melee")

local Melee = {}

export type State = {
	left: number, -- seconds the blow still lasts
	cooldown: number, -- seconds until another
}

-- One simulation step. Returns the new state, whether a blow begins and whether it lands on this step.
function Melee.step(
	state: State,
	blow: MeleeData.Blow,
	pressed: boolean,
	cancelled: boolean,
	dt: number
): (State, boolean, boolean)
	local cooldown = math.max(0, state.cooldown - dt)
	if cancelled then
		return { left = 0, cooldown = cooldown }, false, false
	end
	if pressed and state.left <= 0 and cooldown <= 0 then
		return { left = blow.time, cooldown = blow.cooldown }, true, false
	end
	local left = math.max(0, state.left - dt)
	local at = blow.time - blow.windup
	return { left = left, cooldown = cooldown }, false, state.left > at and left <= at
end

-- Whether something (dx, dy, dz) away is struck by a blow toward the flat unit (lx, lz).
function Melee.reaches(lx: number, lz: number, dx: number, dy: number, dz: number): boolean
	local flat = math.sqrt(dx * dx + dz * dz)
	if flat > MeleeData.REACH or math.abs(dy) > MeleeData.HEIGHT then
		return false
	end
	return flat < 1e-3 or (dx * lx + dz * lz) / flat >= math.cos(MeleeData.ANGLE)
end

-- Where the arm is with `left` seconds to go: how far out of its usual pose it is, and how far
-- stretched, both 0 to 1. It draws back while it winds up, shoots out for the hit and comes home.
function Melee.arm(left: number, blow: MeleeData.Blow): (number, number)
	if left <= 0 then
		return 0, 0
	end
	local since = blow.time - left
	if since < blow.windup then
		return math.min(since / (blow.windup * 0.6), 1), 0
	end
	local after = (since - blow.windup) / math.max(blow.time - blow.windup, 1e-3)
	local out = math.min(after / 0.15, 1)
	return 1 - math.max(0, (after - 0.6) / 0.4), out
end

return Melee
