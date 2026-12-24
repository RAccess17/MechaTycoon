--!strict
-- Rules of the melee blow (Data/Melee): its button and times, whom it reaches and how the body moves.
-- Pure functions, the same in the simulation, on the server and on each client. Tested with Lune
-- (tests/Melee.spec.luau).

local MeleeData = require("../Data/Melee")

local Melee = {}

export type Event = "Begins" | "Swings"
export type Phase = "Windup" | "After"

-- Seconds in all, from the press until the pilot has the Frame back.
function Melee.length(blow: MeleeData.Blow): number
	return blow.windup + blow.swing + blow.recover
end

-- One simulation step with `left` seconds of a blow to go. Returns what is left after it and what
-- happens on it. `pressed` counts only between blows: a press during one is lost.
function Melee.step(
	left: number,
	blow: MeleeData.Blow,
	pressed: boolean,
	cancelled: boolean,
	dt: number
): (number, Event?)
	if cancelled then
		return 0, nil
	end
	if left <= 0 then
		if pressed then
			return Melee.length(blow), "Begins"
		end
		return 0, nil
	end
	local after = math.max(0, left - dt)
	if left > blow.recover + blow.swing and after <= blow.recover + blow.swing then
		return after, "Swings"
	end
	return after, nil
end

function Melee.phase(left: number, blow: MeleeData.Blow): Phase?
	if left <= 0 then
		return nil
	end
	return if left > blow.swing + blow.recover then "Windup" else "After"
end

-- Whether the fist is out, striking whatever it meets.
function Melee.active(left: number, blow: MeleeData.Blow): boolean
	return left <= blow.recover + blow.swing * (1 - MeleeData.OPENS) and left > blow.recover * (1 - MeleeData.HOLD)
end

-- Seconds until the fist, thrown ahead with the whole Frame, is about where a rival stands.
function Melee.contact(left: number, blow: MeleeData.Blow): number
	return math.max(0, left - blow.recover)
end

-- What is left of a blow cut short by a shove: one whose arm is not out yet never comes out, and its pilot
-- still pays the whole recovery. nil when there is nothing to cut.
function Melee.broken(left: number, blow: MeleeData.Blow): number?
	return if left > blow.recover then blow.recover else nil
end

-- The heading `from` turned toward `to` (radians) by at most `most`, the short way round.
function Melee.turn(from: number, to: number, most: number): number
	local off = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(off, -most, most)
end

-- Whether something (dx, dy, dz) away is in the way of a fist going to the flat unit (lx, lz). `slack`
-- studs more each way for what a pilot reports.
function Melee.reaches(lx: number, lz: number, dx: number, dy: number, dz: number, slack: number?): boolean
	local more = slack or 0
	local ahead, aside = dx * lx + dz * lz, math.abs(dx * lz - dz * lx)
	return ahead >= 0
		and math.sqrt(ahead * ahead + aside * aside) <= MeleeData.REACH + more
		and aside <= MeleeData.WIDTH + more
		and math.abs(dy) <= MeleeData.HEIGHT + more
end

-- How far off the aim (lx, lz) something is, in radians along the ground, for the lock to pick the
-- nearest; nil out of its range or its cone.
function Melee.lockable(lx: number, lz: number, dx: number, dz: number): number?
	local flat = math.sqrt(dx * dx + dz * dz)
	if flat > MeleeData.LOCK.range or flat < 1e-3 then
		return nil
	end
	local off = math.acos(math.clamp((dx * lx + dz * lz) / flat, -1, 1))
	return if off <= MeleeData.LOCK.angle then off else nil
end

-- Shares of the wind-up: when the body is fully wound, and when it starts to unwind, before the arm.
local WOUND = 0.72
local UNWINDS = 0.8

-- How the body is with `left` seconds to go:
-- `away`: 0 to 1, how far the left arm is out of its usual pose
-- `out`: 0 drawn back to 1 stretched
-- `turn`: 1 the whole body wound up behind the arm, -1 thrown past it, 0 at rest
-- As a punch is thrown (RAccess17, 2026-12-23): the hips and the torso turn first and the arm follows,
-- whipped by them. A `broken` blow only comes back from where it was wound.
function Melee.pose(left: number, blow: MeleeData.Blow, broken: boolean): (number, number, number)
	if left <= 0 then
		return 0, 0, 0
	end
	local since = Melee.length(blow) - left
	local hit = blow.windup + blow.swing
	if since < hit then
		local away = math.min(since / (blow.windup * 0.6), 1)
		local starts = blow.windup * UNWINDS
		local out = math.max(0, (since - blow.windup) / blow.swing)
		if since < starts then
			-- Heavy to start, then it sinks into the last of the wind-up.
			local t = math.min(since / (blow.windup * WOUND), 1)
			return away, 0, t * t * (3 - 2 * t)
		end
		local t = (since - starts) / (hit - starts)
		return away, out * out, 1 - 2 * t * t * (3 - 2 * t)
	end
	-- It stays stretched a moment, then the weight comes back.
	local t = 1 - math.min(left / (blow.recover * (1 - MeleeData.HOLD)), 1)
	local home = 1 - t * t * (3 - 2 * t)
	if broken then
		return home, 0, home
	end
	return home, 1, -home
end

return Melee
