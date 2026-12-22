--!strict
-- Weapon stats by part id (docs/combate-controles.md, "Armas, daño, habilidades y despliegue").
-- Values chosen by RAccess17 on 2026-12-14 for the PvP TTK target (7 to 9 s against a Medium
-- chassis, front torso): 67 shots = 6.6 s of fire plus one 2 s reload = 8.6 s.

export type Weapon = {
	damage: number, -- per shot, before range falloff and zone multiplier
	fireRate: number, -- shots per second while the trigger is held
	magazine: number,
	reloadTime: number, -- seconds
	falloffStart: number, -- studs: full damage up to here
	falloffEnd: number, -- studs: minimum damage from here on
	falloffMin: number, -- damage multiplier at falloffEnd
	maxRange: number, -- studs: the server rejects hits farther than this
	spread: number, -- degrees, radius of the cone around the crosshair
	recoil: Recoil, -- visual only: never changes where the shot goes
	-- Projectile weapons only (docs/combate-controles.md, "Proyectiles"): the server flies the
	-- rocket and decides the explosion. Their falloff fields stay flat: the blast has its own.
	rocket: Rocket?,
}

-- A rocket flies straight at `speed` until it meets the world or a Frame, or `maxRange`. Its
-- explosion ignores zones (x1.0): `damage` at the center, falling linearly to `edge` times that
-- at `radius`; a wall between the center and a Frame blocks it. The shooter takes `self` times
-- the damage (decided by RAccess17 on 2026-12-15).
export type Rocket = {
	read speed: number, -- studs/s
	read radius: number, -- studs
	read edge: number, -- damage multiplier at the edge of the radius
	read self: number, -- damage multiplier on the shooter's own Frame
}

-- How a target's dash shakes a guided projectile: one dashing with it `window` seconds away or less
-- leaves it turning at most `turn` radians per second for the rest of its flight.
export type Shake = { read window: number, read turn: number }

-- One projectile as the server flies it, from a weapon or a Shoulder part (Data/Abilities).
export type Projectile = {
	read damage: number, -- at the center of its blast
	read range: number, -- studs it flies before it bursts
	-- Radians per second it steers toward a locked target; nil flies straight. One launched well off its
	-- target may turn up to `turnMax`, what its arc needs (Logic/Ability.arcTurn).
	read turn: number?,
	read turnMax: number?,
	read shake: Shake?,
	read rocket: Rocket,
}

-- Recoil (docs/direccion-arte.md, "Reglas de peso"), drawn by the clients with Logic/Recoil.
-- The camera only moves along its view and rolls, so aim, spread and the server's checks are
-- untouched.
export type Recoil = {
	read kickBack: number, -- studs the weapon slides back along its barrel
	read kickPitch: number, -- degrees the muzzle rises
	read cameraPush: number, -- studs the cockpit camera is pushed back
	read cameraRoll: number, -- degrees the cockpit camera rolls, alternating side each shot
	read recover: number, -- seconds until the weapon is back at rest
	-- Other Frames' bodies (MechaFxController): the chassis rocks back at the hip and the
	-- shoulders turn, the stock's shoulder back, and shudder to a different side each shot.
	read torsoPitch: number, -- degrees the chassis rocks back
	read torsoYaw: number, -- degrees the shoulders turn, the right one back
	read torsoShudder: number, -- degrees of yaw and roll that change side each shot
}

local Weapons: { [string]: Weapon } = {
	rifle_assault_kestrel = {
		damage = 60,
		fireRate = 10,
		magazine = 40,
		reloadTime = 2,
		falloffStart = 120,
		falloffEnd = 300,
		falloffMin = 0.6,
		maxRange = 300,
		spread = 0.6,
		recoil = table.freeze({
			kickBack = 0.45,
			kickPitch = 3,
			cameraPush = 0.08,
			cameraRoll = 0.35,
			recover = 0.15,
			torsoPitch = 1.2,
			torsoYaw = 1.5,
			torsoShudder = 1,
		}),
	},
	-- Values chosen by RAccess17 on 2026-12-15. A projectile asks the shooter to lead the target,
	-- so it must kill faster than the Rifle when it lands: 6 direct hits (one magazine) destroy a
	-- Medium chassis in 4.2 s. Near misses deal less, back around the Rifle's 8 s.
	launcher_rocket_shrike = {
		damage = 750,
		fireRate = 1.2,
		magazine = 6,
		reloadTime = 3,
		falloffStart = 400,
		falloffEnd = 400,
		falloffMin = 1,
		maxRange = 400, -- the rocket's flight: 2.2 s
		spread = 0,
		recoil = table.freeze({
			kickBack = 1.2,
			kickPitch = 7,
			cameraPush = 0.25,
			cameraRoll = 0.8,
			recover = 0.35,
			torsoPitch = 3,
			torsoYaw = 4,
			torsoShudder = 1.5,
		}),
		rocket = table.freeze({
			speed = 180, -- 0.55 s to cross 100 studs: a dash dodges it
			radius = 12,
			edge = 0.3,
			self = 0.25,
		}),
	},
}

for _, weapon in Weapons do
	table.freeze(weapon)
end

return table.freeze(Weapons)
