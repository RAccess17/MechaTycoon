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

export type Ability = {
	read cooldown: number, -- seconds, from the moment it acts
	read charge: number, -- seconds between the press and that moment
	read hold: number, -- seconds after it that the arm or the shoulder stays up, the weapon away
	read repulse: Repulse?,
	read salvo: Salvo?,
}

local Abilities: { [string]: Ability } = {
	tac_repulsor = {
		cooldown = 12,
		charge = 0,
		hold = 0.7, -- its window
		repulse = table.freeze({
			range = 25,
			angle = math.rad(50),
			window = 0.7, -- 0.5 at first: turning a salvo back asked for too much (RAccess17, 2026-12-22)
			push = table.freeze({ distance = 20, time = 0.4 }),
			recoil = table.freeze({ distance = 10, time = 0.35 }),
			immunity = 3, -- docs: no control effect chains
		}),
	},
	-- 720 damage if all six land: 18 % of a Medium. Two destroy a swarm drone.
	sh_microrockets = {
		cooldown = 18,
		charge = 0.2, -- the pod comes into view first
		hold = 0.55, -- the salvo's 0.35 s and a moment to see it end
		salvo = table.freeze({
			count = 6,
			interval = 0.07,
			fan = 5,
			projectile = table.freeze({
				damage = 120,
				range = 300,
				turn = math.rad(150),
				turnMax = math.rad(270),
				-- A dash just before the impact gets out of their way; an early one does not (RAccess17,
				-- 2026-12-22).
				shake = table.freeze({ window = 0.35, turn = math.rad(60) }),
				rocket = table.freeze({ speed = 130, radius = 6, edge = 0.4, self = 0.25 }),
			}),
			lock = table.freeze({
				time = 0.8,
				decay = 0.3,
				-- Enough for a quick flick: the salvo leaves along the aim and curves back. It was 1.5, which
				-- let a pilot take cover first (RAccess17, 2026-12-22).
				keep = 0.3,
				range = 250,
				angle = math.rad(6),
				hold = math.rad(11),
			}),
			bolt = false,
			kick = 0.4,
			width = 0.4,
			length = 1.4,
		}),
	},
	-- 30 % of a Medium, announced by its charge.
	sh_pulse_cannon = {
		cooldown = 20,
		charge = 0.8,
		hold = 0.35,
		salvo = table.freeze({
			count = 1,
			interval = 0,
			fan = 0,
			projectile = table.freeze({
				damage = 1200,
				range = 400,
				turn = nil :: number?,
				turnMax = nil :: number?,
				shake = nil :: Weapons.Shake?,
				rocket = table.freeze({ speed = 260, radius = 8, edge = 0.4, self = 0.25 }),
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
