--!strict
-- Pure weapon rules: trigger, magazine and reload; damage with range falloff and zone;
-- deterministic spread. The simulation runs `step` on client and server with the same
-- inputs, so both fire on exactly the same frames.

local Weapons = require("../Data/Weapons")

local Weapon = {}

-- Floating-point slack so 10 shots/s at 60 Hz fires every 6 frames, not every 7.
local EPSILON = 1e-6

export type State = {
	ammo: number,
	cooldown: number, -- seconds until the next shot may fire
	reload: number, -- seconds of reload left; 0 when not reloading
}

-- Whether the weapon is down and cannot fire (docs/combate-controles.md, "Correr" and C7):
-- while running, during a run-dash and during its stabilization, and while a Tactical or
-- Shoulder ability acts (RAccess17, 2026-12-21). A normal dash keeps it up.
function Weapon.lowered(running: boolean, runDashing: boolean, stabilize: number, acting: boolean?): boolean
	return running or runDashing or stabilize > 0 or acting == true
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
	dt: number
): (State, boolean)
	local ammo, cooldown, reload = state.ammo, math.max(0, state.cooldown - dt), state.reload
	local fired = false
	if reload > 0 then
		reload = math.max(0, reload - dt)
		if reload <= EPSILON then
			reload = 0
			ammo = weapon.magazine
		end
	elseif reloadPressed and ammo < weapon.magazine then
		reload = weapon.reloadTime
	elseif triggerHeld and ammo > 0 and cooldown <= EPSILON then
		fired = true
		ammo -= 1
		cooldown += 1 / weapon.fireRate
		if ammo == 0 then
			reload = weapon.reloadTime
		end
	end
	return { ammo = ammo, cooldown = cooldown, reload = reload }, fired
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
	local perShot = Weapon.damageAt(weapon, 0, multiplier)
	local shots = math.ceil(integrity / perShot)
	local reloads = math.floor((shots - 1) / weapon.magazine)
	return (shots - 1 - reloads) / weapon.fireRate + reloads * weapon.reloadTime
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

return Weapon
