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
	spread: number, -- degrees, radius of the cone around the crosshair with the weapon at rest
	bloom: Bloom, -- and how firing opens it
	recoil: Recoil, -- visual only: never changes where the shot goes
	-- Projectile weapons only (docs/combate-controles.md, "Proyectiles"): the server flies the
	-- rocket and decides the explosion. Their falloff fields stay flat: the blast has its own.
	rocket: Rocket?,
	spin: Spin?, -- rotary weapons only
	-- Shotguns only: rays thrown at once, spread evenly over the cone. `damage` is each one's.
	pellets: number?,
	-- Sniper weapons only (the Light's railgun, Phase 2): whoever they are held on sees their glint and is told
	-- (WarningService).
	glare: boolean?,
}

-- Each shot opens the cone `step` degrees for the ones after it, up to `most`; it closes `recover` degrees a
-- second once the weapon could fire again and does not, so a pause gives the aim back (RAccess17, 2026-12-24).
-- The shots really scatter and the crosshair shows it; nothing on the screen kicks for it.
export type Bloom = { read step: number, read most: number, read recover: number }

-- Turning barrels: holding the trigger takes them to speed in `up` seconds, and only then do they
-- fire; let go, they stop in `down`, so a short pause costs only part of the wait. They turn one
-- barrel per shot.
export type Spin = { read up: number, read down: number, read barrels: number }

-- A rocket flies straight at `speed` until it meets the world or a Frame, or `maxRange`. Its
-- explosion ignores zones (x1.0): `damage` at the center, falling linearly to `edge` times that
-- at `radius`; a wall between the center and a Frame blocks it. The shooter takes `self` times
-- the damage (decided by RAccess17 on 2026-12-15).
export type Rocket = {
	read speed: number, -- studs/s
	read radius: number, -- studs
	read edge: number, -- damage multiplier at the edge of the radius
	read self: number, -- damage multiplier on the shooter's own Frame
	read arm: Arm?,
}

-- A warhead that arms as it flies: up to `from` studs from where it left it does `share` of its damage, and all
-- of it from `full` on. Turned back by a Repulsor it is armed already.
export type Arm = { read from: number, read full: number, read share: number }

-- How a target's dash shakes a guided projectile: one dashing with it `window` seconds away or less
-- leaves it turning at most `turn` radians per second for the rest of its flight.
export type Shake = { read window: number, read turn: number }

-- A lobbed shell (Logic/Arc): it goes to a point the pilot aims at, up to `reach` studs away, over what
-- is between.
export type Arc = {
	read gravity: number, -- studs/s²
	read time: number, -- seconds of flight to a point at its feet
	read perStud: number, -- more for each stud away
	read reach: number,
}

-- Thermite a projectile leaves burning on the ground (RAccess17, 2026-12-24). It hurts whoever stands on it, and
-- whoever the projectile itself met goes on burning for a while wherever they go. Pools and burns never add up.
export type Pool = {
	read radius: number, -- studs
	read height: number, -- studs over it that it still burns
	read life: number, -- seconds
	read damage: number, -- a second
	read burn: number, -- seconds it stays on whoever took a direct hit
}

-- An unguided rocket that does not fly in a ruler's line (Logic/RocketPath): it leaves up to `spread` degrees
-- off the aim and weaves up to `sway` studs around its own line, about once every `wave` studs, after the
-- `settle` studs it takes to come out of its tube.
-- From `gather` studs on they stop opening and fly side by side, and over `boost` they pick up speed: a salvo
-- still reaches who it was aimed at from further away, and close up nothing changes (RAccess17, 2026-12-24).
export type Wander = {
	read spread: number,
	read sway: number,
	read wave: number,
	read settle: number,
	read gather: number,
	read boost: { read from: number, read full: number, read speed: number }, -- studs, studs, studs/s
}

-- One projectile as the server flies it, from a weapon or a Shoulder part (Data/Abilities).
export type Projectile = {
	read damage: number, -- at the center of its blast
	read range: number, -- studs it flies before it bursts
	-- Radians per second it steers toward a locked target; nil flies straight. One launched well off its
	-- target may turn up to `turnMax`, what its arc needs (Logic/Ability.arcTurn).
	read turn: number?,
	read turnMax: number?,
	read shake: Shake?,
	read wander: Wander?, -- not with a target or an arc
	-- A player's bursts beside a drone it passes this close to, studs from its middle; nil only bursts on
	-- what it meets. Frames never set it off.
	read fuse: number?,
	read arc: Arc?, -- nil flies straight; turned back by a Repulsor, it does from there
	read pool: Pool?,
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
		bloom = table.freeze({ step = 0.1, most = 1.2, recover = 5 }),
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
		bloom = table.freeze({ step = 0.9, most = 1.8, recover = 1.5 }),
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
			-- Point blank it was worth more than any close weapon: a Light, which has to come close, went down in
			-- 2.5 s (RAccess17, 2026-12-24). From 60 studs on nothing changes.
			arm = table.freeze({ from = 20, full = 60, share = 0.35 }),
		}),
	},
	-- The Light's own (RAccess17, 2026-12-22): two barrels, then a reload it spends moving. Starting
	-- values: 500 a shot with every pellet, 7.3 s for a Medium's front torso at the end of its cone, and
	-- next to nothing from afar.
	shotgun_double_kestrel = {
		damage = 50,
		fireRate = 3,
		magazine = 2,
		reloadTime = 2,
		falloffStart = 30,
		falloffEnd = 90,
		falloffMin = 0.2,
		maxRange = 140,
		spread = 5,
		bloom = table.freeze({ step = 1.5, most = 1.5, recover = 3 }),
		recoil = table.freeze({
			kickBack = 1.5,
			kickPitch = 9,
			cameraPush = 0.3,
			cameraRoll = 1,
			recover = 0.3,
			torsoPitch = 3.5,
			torsoYaw = 4,
			torsoShudder = 1.5,
		}),
		pellets = 10,
	},
	-- The Heavy's own (RAccess17, 2026-12-22). Starting values: inside the same 7 to 9 s against a
	-- Medium's front torso, all of it in one magazine (112 shots, 7.4 s, plus the spin up), but only
	-- up close: it loses damage from 80 studs on, and its cone is over twice the Rifle's.
	minigun_heavy_vardek = {
		damage = 36,
		fireRate = 15,
		magazine = 120,
		reloadTime = 4.5,
		falloffStart = 80,
		falloffEnd = 220,
		falloffMin = 0.4,
		maxRange = 260,
		spread = 1.4,
		bloom = table.freeze({ step = 0.04, most = 1.1, recover = 3 }),
		recoil = table.freeze({
			kickBack = 0.2,
			kickPitch = 0.8,
			cameraPush = 0.05,
			cameraRoll = 0.2,
			recover = 0.1,
			torsoPitch = 0.7,
			torsoYaw = 0.8,
			torsoShudder = 0.8,
		}),
		spin = table.freeze({ up = 0.7, down = 1.2, barrels = 6 }),
	},
}

for _, weapon in Weapons do
	table.freeze(weapon)
end

return table.freeze(Weapons)
