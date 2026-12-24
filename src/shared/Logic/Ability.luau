--!strict
-- Rules of the Tactical and Shoulder abilities (docs/combate-controles.md, "Tácticos y Hombros"):
-- the press, charge and cooldown, the cone of a wave, a shove's speed, the salvo's fan, the
-- target lock and the arc a guided projectile flies. Pure functions, the same in the simulation, on the server and on each client.
-- Tested with Lune (tests/Ability.spec.luau).

local Abilities = require("../Data/Abilities")
local ShoulderStow = require("../Data/ShoulderStow")
local Weapons = require("../Data/Weapons")

export type State = {
	cooldown: number, -- seconds until it can be used again
	charge: number, -- seconds until a started one acts; 0 when not charging
}

local Ability = {}

-- Seconds the arm or the launcher takes to come up and to go away. The way back fits in the time the
-- weapon needs to aim again (WeaponPoses.READY_TIME).
Ability.RAISE_TIME = 0.12
Ability.LOWER_TIME = 0.22

-- One simulation step. `pressed`: the button went down now and nothing blocks it. `cancelled`: the
-- Frame shut down, so a charge is lost. Returns the new state and whether it acts on this step.
function Ability.step(
	state: State,
	ability: Abilities.Ability,
	pressed: boolean,
	cancelled: boolean,
	dt: number
): (State, boolean)
	local cooldown = math.max(0, state.cooldown - dt)
	if cancelled then
		return { cooldown = cooldown, charge = 0 }, false
	end
	if state.charge > 0 then
		local charge = state.charge - dt
		if charge > 1e-6 then
			return { cooldown = cooldown, charge = charge }, false
		end
		return { cooldown = ability.cooldown, charge = 0 }, true
	end
	if pressed and cooldown <= 0 then
		if ability.charge > 0 then
			return { cooldown = 0, charge = ability.charge }, false
		end
		return { cooldown = ability.cooldown, charge = 0 }, true
	end
	return { cooldown = cooldown, charge = 0 }, false
end

-- How far the left arm is raised (Tactical) or the launcher is out (Shoulder), 0 to 1, `dt` seconds
-- later: toward 1 while the ability is `busy`, back to 0 after. The server runs it for the raised
-- arm's hitboxes and every client for what it draws. Ease it to draw it (WeaponPose.ease).
function Ability.reach(current: number, busy: boolean, dt: number): number
	return math.clamp(current + (if busy then dt / Ability.RAISE_TIME else -dt / Ability.LOWER_TIME), 0, 1)
end

-- How far a Shoulder weapon has unfolded from the back, 0 to 1, `dt` seconds later (Data/ShoulderStow): up just
-- before its charge ends, whatever that lasts, and back down slower. Ease it to draw it.
function Ability.unfold(current: number, busy: boolean, ability: Abilities.Ability?, dt: number): number
	if not busy then
		return math.max(current - dt / ShoulderStow.DOWN, 0)
	end
	local charge = if ability then ability.charge else 0
	local up = math.min(charge * ShoulderStow.UP_SHARE, ShoulderStow.UP)
	return if up > 0 then math.min(current + dt / up, 1) else 1
end

-- How many of the `lamps` on a launcher are lit: one for each share of the salvo still to leave, `since` seconds
-- after its first, and then one by one as it recharges.
function Ability.lamps(lamps: number, count: number, interval: number, since: number, readiness: number): number
	if readiness >= 1 then
		return lamps
	end
	local gone = if interval > 0 then math.floor(since / interval + 1e-6) + 1 else count
	local left = math.max(count - gone, 0) / math.max(count, 1)
	return math.max(math.ceil(left * lamps - 1e-6), math.floor(readiness * lamps + 1e-6))
end

-- How ready it is, 0 just used to 1 ready. `scale` is what the Frame's System does to its cooldown.
function Ability.readiness(cooldown: number, ability: Abilities.Ability, scale: number): number
	local full = ability.cooldown * scale
	return if full > 0 then 1 - math.clamp(cooldown / full, 0, 1) else 1
end

-- Speed of a shove with `left` of its time to go: it starts at twice the mean and falls evenly to
-- nothing, so the whole of it covers `distance`.
function Ability.shoveSpeed(distance: number, time: number, left: number): number
	if time <= 0 or left <= 0 then
		return 0
	end
	return 2 * distance / time * math.min(left / time, 1)
end

-- Angle in radians between the unit aim (ax, ay, az) and the way to a point (dx, dy, dz) from the eye.
function Ability.angleOff(ax: number, ay: number, az: number, dx: number, dy: number, dz: number): number
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	if length < 1e-3 then
		return 0
	end
	return math.acos(math.clamp((ax * dx + ay * dy + az * dz) / length, -1, 1))
end

-- Yaw and pitch, in radians, that rocket `index` of `count` leaves off the aim: spread evenly around
-- it, the first one up.
function Ability.fan(index: number, count: number, degrees: number): (number, number)
	if count <= 1 then
		return 0, 0
	end
	local around = 2 * math.pi * (index - 1) / count
	local off = math.rad(degrees)
	return off * math.sin(around), off * math.cos(around)
end

-- A lock `dt` seconds later, with or without its target near the aim and in sight (`held`). Returns its
-- progress, 0 to 1, and how many seconds a full one still stays on without the target.
function Ability.lockStep(
	progress: number,
	kept: number,
	held: boolean,
	lock: Abilities.Lock,
	dt: number
): (number, number)
	if held then
		local new = math.min(progress + dt / lock.time, 1)
		return new, if new >= 1 then lock.keep else 0
	elseif progress >= 1 then
		local left = kept - dt
		if left > 0 then
			return 1, left
		end
		return 0, 0 -- lost at once: nothing may trail a rival behind cover
	end
	return math.max(progress - dt / lock.decay, 0), 0
end

-- Radians per second that take a projectile at `speed` along the arc of a circle through a target
-- `distance` studs away and `off` radians from its heading. It gets there from as far to the side as
-- it was launched, so where the pilot looks when it leaves decides where it comes from.
local function arcRate(off: number, distance: number, speed: number): number
	return 2 * speed * math.sin(math.min(off, math.pi / 2)) / math.max(distance, 1)
end

-- Room over the turn of a perfect arc, to stay on it from one step to the next.
local ARC_MARGIN = 1.2

-- The fastest a projectile may ever turn, from how it was launched: `turn`, or what its arc needs if
-- that is more, up to `turnMax`.
function Ability.arcLimit(off: number, distance: number, speed: number, turn: number, turnMax: number): number
	return math.max(turn, math.min(arcRate(off, distance, speed) * ARC_MARGIN, turnMax))
end

-- How fast it turns now, within its limit.
function Ability.arcTurn(off: number, distance: number, speed: number, limit: number): number
	return math.min(arcRate(off, distance, speed), limit)
end

-- Its limit once its target dashes, `distance` studs from it: lower for good if that was within the
-- window, else the same.
function Ability.shaken(limit: number, distance: number, projectile: Weapons.Projectile): number
	local shake = projectile.shake
	if shake and distance <= projectile.rocket.speed * shake.window then
		return math.min(limit, shake.turn)
	end
	return limit
end

return Ability
