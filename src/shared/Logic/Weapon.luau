--!strict
-- Pure weapon rules: trigger, magazine and reload; damage with range falloff and zone;
-- deterministic spread. The simulation runs `step` on client and server with the same
-- inputs, so both fire on exactly the same frames.

local Weapons = require("../Data/Weapons")

local Weapon = {}

-- Floating-point slack so 10 shots/s at 60 Hz fires every 6 frames, not every 7.
local EPSILON = 1e-6
local GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5)) -- spaces points evenly over a disc

export type State = {
	ammo: number,
	cooldown: number, -- seconds until the next shot may fire
	reload: number, -- seconds of reload left; 0 when not reloading
	bloom: number?, -- degrees firing has opened its cone (Weapons.Bloom)
	spin: number?, -- 0 to 1: how fast a rotary weapon's barrels turn (Weapons.Spin)
}

-- Whether the weapon is down and cannot fire (docs/combate-controles.md, "Correr" and C7):
-- while running, during a run-dash and during its stabilization, and while a Tactical or
-- Shoulder ability acts (RAccess17, 2026-12-21). A normal dash keeps it up.
function Weapon.lowered(running: boolean, runDashing: boolean, stabilize: number, acting: boolean?): boolean
	return running or runDashing or stabilize > 0 or acting == true
end

-- Standing at ease (WeaponPoses.EASE_HOLD). `held`: seconds Reload has been down with nothing to reload; `held`
-- seconds of it change it once, until it is let go. `busy`: something needs the weapon up. Returns whether the
-- Frame is at ease now and the new `held`.
function Weapon.ease(
	atEase: boolean,
	held: number,
	reloadDown: boolean,
	full: boolean,
	busy: boolean,
	hold: number,
	dt: number
): (boolean, number)
	if busy then
		return false, 0
	elseif not reloadDown or not full then
		return atEase, 0
	end
	local now = math.min(held + dt, hold)
	return if held < hold and now >= hold then not atEase else atEase, now
end

-- Seconds left before the weapon is aimed again: held at `readyTime` while it is lowered,
-- then counting down. It can fire when this reaches 0.
function Weapon.aimIn(aimIn: number, lowered: boolean, readyTime: number, dt: number): number
	if lowered then
		return readyTime
	end
	local left = math.max(0, aimIn - dt)
	return if left <= EPSILON then 0 else left
end

-- Advances the weapon one simulation step. Returns the new state and whether it fired.
-- An empty magazine starts the reload on its own.
function Weapon.step(
	state: State,
	weapon: Weapons.Weapon,
	triggerHeld: boolean,
	reloadPressed: boolean,
	dt: number,
	busy: boolean? -- in a melee blow: a reload waits, or its blows would fill it for free
): (State, boolean)
	local ammo, cooldown, reload = state.ammo, math.max(0, state.cooldown - dt), state.reload
	local fired = false
	local spin, ready = state.spin, true
	local bloom = state.bloom or 0
	local rotary = weapon.spin
	if rotary then
		local turning = triggerHeld and ammo > 0 and reload <= 0
		local now = (spin or 0) + (if turning then dt / rotary.up else -dt / rotary.down)
		now = math.clamp(now, 0, 1)
		ready = now >= 1 - EPSILON
		spin = if ready then 1 else now
	end
	if reload > 0 then
		reload = if busy then reload else math.max(0, reload - dt)
		if reload <= EPSILON then
			reload = 0
			ammo = weapon.magazine
		end
	elseif reloadPressed and ammo < weapon.magazine then
		reload = weapon.reloadTime
	elseif triggerHeld and ready and ammo > 0 and cooldown <= EPSILON then
		fired = true
		ammo -= 1
		cooldown += 1 / weapon.fireRate
		bloom = math.min(bloom + weapon.bloom.step, weapon.bloom.most)
		if ammo == 0 then
			reload = weapon.reloadTime
		end
	end
	if not fired and cooldown <= EPSILON then
		bloom = math.max(0, bloom - weapon.bloom.recover * dt)
	end
	return { ammo = ammo, cooldown = cooldown, reload = reload, bloom = bloom, spin = spin }, fired
end

-- Damage of one hit at `distance` studs on a zone with `multiplier`, rounded to a whole
-- number. 0 past the weapon's maximum range.
function Weapon.damageAt(weapon: Weapons.Weapon, distance: number, multiplier: number): number
	if distance > weapon.maxRange then
		return 0
	end
	local falloff = 1
	if distance > weapon.falloffStart then
		local t = math.min(1, (distance - weapon.falloffStart) / (weapon.falloffEnd - weapon.falloffStart))
		falloff = 1 + (weapon.falloffMin - 1) * t
	end
	return math.floor(weapon.damage * falloff * multiplier + 0.5)
end

-- Seconds of continuous fire (with reloads) to deal `integrity` damage at full damage
-- with `multiplier`. Used by the balance tests.
function Weapon.timeToDestroy(weapon: Weapons.Weapon, integrity: number, multiplier: number): number
	local perShot = Weapon.damageAt(weapon, 0, multiplier) * (weapon.pellets or 1)
	local shots = math.ceil(integrity / perShot)
	local reloads = math.floor((shots - 1) / weapon.magazine)
	-- Barrels wind up once, and again after a reload long enough to stop them.
	local windups = if weapon.spin then weapon.spin.up * (1 + reloads) else 0
	return (shots - 1 - reloads) / weapon.fireRate + reloads * weapon.reloadTime + windups
end

-- Integer hash (xorshift-multiply), the same on every machine.
local function hash(n: number): number
	local x = bit32.bxor(n, 0x9E3779B9)
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = (x * 0x45D9F3B) % 0x100000000
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = (x * 0x45D9F3B) % 0x100000000
	return bit32.bxor(x, bit32.rshift(x, 16))
end

-- Spread offset for shot number `shot`, uniform inside a cone of `spread` degrees.
-- Returns (yaw, pitch) in radians. Deterministic: client and server get the same angles.
function Weapon.spreadOffset(shot: number, spread: number): (number, number)
	local a = hash(shot * 2) / 0x100000000
	local b = hash(shot * 2 + 1) / 0x100000000
	local radius = math.rad(spread) * math.sqrt(a)
	local angle = 2 * math.pi * b
	return radius * math.cos(angle), radius * math.sin(angle)
end

-- The radius of the cone now, degrees: the weapon's own and what firing has opened it.
function Weapon.cone(weapon: Weapons.Weapon, bloom: number): number
	return weapon.spread + bloom
end

-- The spread of a shot's one ray in a cone of `cone` degrees: a shotgun's leaves straight, its pellets spread
-- around it.
function Weapon.aimSpread(weapon: Weapons.Weapon, cone: number): number
	return if weapon.pellets then 0 else cone
end

-- Where pellet `index` of `count` leaves off the shot's ray, (yaw, pitch) in radians: evenly over the
-- cone, the whole pattern turned differently each shot. The same angles on every machine.
function Weapon.pelletOffset(shot: number, index: number, count: number, spread: number): (number, number)
	local radius = math.rad(spread) * math.sqrt((index - 0.5) / count)
	local angle = index * GOLDEN_ANGLE + 2 * math.pi * hash(shot) / 0x100000000
	return radius * math.cos(angle), radius * math.sin(angle)
end

return Weapon
