--!strict
-- What the Tactical and Shoulder parts do, by part id (docs/combate-controles.md, "Tácticos y
-- Hombros"). Behaviors chosen by RAccess17 on 2026-12-21; the numbers are starting values for
-- playtests. The simulation runs the press, the charge and the cooldown (Logic/Ability); the server
-- decides everything they do to others (AbilityService, RocketService).

local Weapons = require("./Weapons")

-- A shove along the ground: `distance` studs in `time` seconds, fastest at the start.
export type Shove = { read distance: number, read time: number }

-- A wave ahead of the Frame, `window` seconds long. It shoves what it catches once and turns
-- simulated projectiles back along the pilot's aim, as the pilot's own.
export type Repulse = {
	read range: number, -- studs from the cockpit
	read angle: number, -- radians, half the cone
	read window: number, -- seconds
	read push: Shove, -- on rival Frames and enemies
	read recoil: Shove, -- on the user, backward
	read immunity: number, -- seconds before the same Frame can be shoved again
}

-- Locking a target by keeping the aim near it.
export type Lock = {
	read time: number, -- seconds from 0 to a full lock
	read decay: number, -- seconds a lock on its way takes to empty without the target
	read keep: number, -- seconds a full lock stays on with the aim, or cover, off the target
	read range: number, -- studs
	read angle: number, -- radians from the aim to start a lock
	read hold: number, -- radians from the aim to keep it
}

-- Projectiles the server flies, like the Rocket Launcher's.
export type Salvo = {
	read count: number,
	read interval: number, -- seconds between two launches
	read fan: number, -- degrees each guided one leaves off the aim, all around it
	read projectile: Weapons.Projectile,
	read lock: Lock?,
	-- How clients draw one: a bolt of light, or a dark body with a flame.
	read bolt: boolean,
	read kick: number, -- studs the launcher jumps back at each one
	read width: number, -- studs
	read length: number,
}

-- An energy field held ahead of the Frame while its button is down, up to the ability's `hold`
-- seconds. It is a real box: what crosses it is stopped, whatever goes under it or around it is not.
export type Guard = {
	read share: number, -- of the chassis's Integrity it takes before it breaks
	read least: number, -- seconds it stays up after a short press
	-- The box, from the movement Root: studs up to its middle, ahead, and its half size.
	read up: number,
	read ahead: number,
	read half: { read x: number, read y: number, read z: number },
}

-- Optical camouflage. After `rise` seconds, in which the Frame is still seen and aimed at, nothing that
-- aims on its own sees it for `time` seconds, and screens draw it as a
-- distortion. Pressing the trigger or using the Shoulder ends it.
export type Cloak = { read rise: number, read time: number }

export type Ability = {
	read cooldown: number, -- seconds, from the moment it acts; a guard's, from the moment it ends
	read charge: number, -- seconds between the press and that moment
	read hold: number, -- seconds after it that the arm or the shoulder stays up, the weapon away
	read repulse: Repulse?,
	read salvo: Salvo?,
	read guard: Guard?,
	read cloak: Cloak?,
}

-- No cooldown is over 12 s (RAccess17, 2026-12-24; they went from 10 to 22): the harder it hits, the
-- longer it waits.
local Abilities: { [string]: Ability } = {
	tac_repulsor = {
		cooldown = 8,
		charge = 0,
		hold = 0.7, -- its window
		repulse = table.freeze({
			range = 25,
			angle = math.rad(50),
			window = 0.7, -- 0.5 at first: turning a salvo back asked for too much (RAccess17, 2026-12-22)
			-- Further than a blow brings anyone back, wind-up, lunge and reach (RAccess17, 2026-12-24; it was 20).
			push = table.freeze({ distance = 34, time = 0.5 }),
			recoil = table.freeze({ distance = 10, time = 0.35 }),
			immunity = 3, -- docs: no control effect chains
		}),
	},
	-- docs/combate-controles.md: up to 6 s, 28 % of the Heavy's Integrity, 7 s from its end. It covers
	-- the whole front but the feet; the flanks stay open.
	tac_energy_shield = {
		cooldown = 7,
		charge = 0,
		hold = 6,
		guard = table.freeze({
			share = 0.28, -- 1624 of the Heavy, as when it had 5400
			least = 0.25,
			-- Wider than the Heavy's shoulders since 2026-12-22 (RAccess17); it was 19 by 17.
			up = 3.9,
			ahead = 12,
			half = table.freeze({ x = 13, y = 10.5, z = 1.3 }),
		}),
	},
	-- docs/combate-controles.md. Its arm stays down: the pilot keeps the weapon in hand.
	tac_cloak = {
		cooldown = 12,
		charge = 0,
		hold = 0,
		cloak = table.freeze({ rise = 0.5, time = 4 }),
	},
	-- 720 damage if all six land: 18 % of a Medium. Two destroy a swarm drone. Unguided since 2026-12-24
	-- (RAccess17; the guided numbers are kept in Data/Guided): they scatter and weave, so up close nearly all
	-- of them land and from afar whoever moves gets away.
	sh_microrockets = {
		cooldown = 10,
		charge = 0.35, -- it swings up from the back: a rival has to see it coming (RAccess17, 2026-12-24; it was 0.2)
		hold = 0.55, -- the salvo's 0.35 s and a moment to see it end
		salvo = table.freeze({
			count = 6,
			interval = 0.07,
			fan = 0,
			projectile = table.freeze({
				damage = 120,
				range = 300,
				turn = nil :: number?,
				turnMax = nil :: number?,
				shake = nil :: Weapons.Shake?,
				arc = nil :: Weapons.Arc?,
				pool = nil :: Weapons.Pool?,
				fuse = 6.5, -- a drone is 5 across, and they weave 3 (RAccess17, 2026-12-24)
				wander = table.freeze({
					spread = 3.2,
					sway = 3.2,
					wave = 80,
					settle = 25,
					gather = 45,
					boost = table.freeze({ from = 35, full = 55, speed = 400 }),
				}),
				rocket = table.freeze({ speed = 130, radius = 6, edge = 0.4, self = 0.25, arm = nil :: Weapons.Arm? }),
			}),
			lock = nil :: Lock?,
			bolt = false,
			kick = 0.4,
			width = 0.4,
			length = 1.4,
		}),
	},
	-- Denies a place: three shells high over any cover, about two seconds in the air, with where they come
	-- down marked for everyone. Each goes where the pilot aims as it leaves, half a second apart: held on
	-- a spot they hit it in turn, swept they cover a line (RAccess17, 2026-12-22, asked for more room
	-- between shells, more damage and a steeper arc). Each leaves a pool of thermite where it lands. All three on a
	-- Medium that then walks out: over half of it.
	sh_mortar = {
		cooldown = 12,
		charge = 0.35,
		hold = 1.2,
		salvo = table.freeze({
			count = 3,
			interval = 0.45,
			fan = 0,
			projectile = table.freeze({
				damage = 550, -- 700 before its thermite
				range = 1200, -- of path: its reach is the arc's
				turn = nil :: number?,
				turnMax = nil :: number?,
				shake = nil :: Weapons.Shake?,
				wander = nil :: Weapons.Wander?,
				fuse = nil :: number?,
				arc = table.freeze({ gravity = 150, time = 1.9, perStud = 0.004, reach = 240 }),
				pool = table.freeze({ radius = 16, height = 2.5, life = 7, damage = 160, burn = 3 }),
				rocket = table.freeze({ speed = 130, radius = 15, edge = 0.4, self = 0.25, arm = nil :: Weapons.Arm? }),
			}),
			lock = nil :: Lock?,
			bolt = false,
			kick = 1,
			width = 1,
			length = 2.4,
		}),
	},
	-- 30 % of a Medium, announced by its charge.
	sh_pulse_cannon = {
		cooldown = 11,
		charge = 0.8,
		hold = 0.35,
		salvo = table.freeze({
			count = 1,
			interval = 0.25, -- between the shots a Module adds
			fan = 0,
			projectile = table.freeze({
				damage = 1200,
				range = 400,
				turn = nil :: number?,
				turnMax = nil :: number?,
				shake = nil :: Weapons.Shake?,
				wander = nil :: Weapons.Wander?,
				fuse = nil :: number?,
				arc = nil :: Weapons.Arc?,
				pool = nil :: Weapons.Pool?,
				rocket = table.freeze({ speed = 260, radius = 8, edge = 0.4, self = 0.25, arm = nil :: Weapons.Arm? }),
			}),
			lock = nil :: Lock?,
			bolt = true,
			kick = 1.8,
			width = 1.1,
			length = 4,
		}),
	},
}

for _, ability in Abilities do
	table.freeze(ability)
end

return table.freeze(Abilities)
