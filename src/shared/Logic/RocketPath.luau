--!strict
-- How an unguided rocket of a salvo flies (Data/Weapons.Wander; asked by RAccess17 on 2026-12-24): not in
-- a ruler's line but off the aim by a little, each its own way, and weaving around that line, wide and slow
-- one, tight and quick another. All of it comes from the use's id and the rocket's index, so the server
-- that flies it and every screen that draws it have it in the same place with nothing more to send.
-- Pure functions, tested with Lune (tests/RocketPath.spec.luau).

local Weapon = require("./Weapon")
local Weapons = require("../Data/Weapons")

local RocketPath = {}

local MODULUS = 2147483647
local PER_USE = 32 -- more than the rockets any salvo has

-- One number for each rocket of each use.
function RocketPath.seed(use: number, index: number): number
	return use * PER_USE + index
end

-- The next of a run of numbers from 0 to 1 (Park and Miller's), the same on every machine.
local function draw(state: number): (number, number)
	local new = state * 16807 % MODULUS
	return new, new / MODULUS
end

-- Yaw and pitch, in radians, its line leaves off the aim.
function RocketPath.scatter(seed: number, wander: Weapons.Wander): (number, number)
	return Weapon.spreadOffset(seed, wander.spread)
end

-- Studs to the right of its line (a positive yaw goes left) and above it, `flown` studs from the start: nothing as it leaves its tube.
function RocketPath.weave(seed: number, flown: number, wander: Weapons.Wander): (number, number)
	local state = seed * 7919 % (MODULUS - 1) + 1
	local wide, tall, long, high, start, lead
	state = draw(state) -- the first ones of close seeds are alike
	state = draw(state)
	state, wide = draw(state)
	state, tall = draw(state)
	state, long = draw(state)
	state, high = draw(state)
	state, start = draw(state)
	state, lead = draw(state)
	local ramp = math.min(flown / wander.settle, 1)
	ramp = ramp * ramp * (3 - 2 * ramp)
	local turn = 2 * math.pi * flown / wander.wave
	local x = math.sin(turn * (0.75 + 0.5 * long) + 2 * math.pi * start)
	local y = math.sin(turn * (0.75 + 0.5 * high) + 2 * math.pi * lead)
	-- Its line keeps opening for good: past `gather` this takes it back.
	local yaw, pitch = RocketPath.scatter(seed, wander)
	local past = math.max(flown - wander.gather, 0)
	return wander.sway * (0.5 + 0.5 * wide) * ramp * x + math.tan(yaw) * past,
		wander.sway * (0.5 + 0.5 * tall) * ramp * y - math.tan(pitch) * past
end

-- How fast a projectile goes, studs a second, `flown` studs from the start.
function RocketPath.speed(projectile: Weapons.Projectile, flown: number): number
	local speed, wander = projectile.rocket.speed, projectile.wander
	if wander == nil then
		return speed
	end
	local boost = wander.boost
	return speed + (boost.speed - speed) * math.clamp((flown - boost.from) / (boost.full - boost.from), 0, 1)
end

-- Whether a rocket that goes from (0, 0, 0) to (sx, sy, sz) on a step passes something at (x, y, z) as near
-- as `fuse`: the share of the step at which it is nearest. Each one it passes is told of on one step only.
function RocketPath.passes(sx: number, sy: number, sz: number, x: number, y: number, z: number, fuse: number): number?
	local length = sx * sx + sy * sy + sz * sz
	if length < 1e-9 then
		return nil
	end
	local share = (x * sx + y * sy + z * sz) / length
	if share < 0 or share >= 1 then
		return nil
	end
	local dx, dy, dz = x - sx * share, y - sy * share, z - sz * share
	return if dx * dx + dy * dy + dz * dz <= fuse * fuse then share else nil
end

return RocketPath
