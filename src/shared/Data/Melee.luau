--!strict
-- The blow with the left fist (docs/combate-controles.md, "Cuerpo a cuerpo"; asked by RAccess17 on
-- 2026-12-23): a good deal of damage and a shove back, by chassis class. The Light's is quick, the
-- Heavy's slow and brutal. Every chassis has it: it takes no slot and no Reactor Capacity. Starting
-- values for playtests.

local Locomotion = require("./Locomotion")

export type Blow = {
	read damage: number, -- to a Frame, an enemy or, less, an energy shield in the way
	read windup: number, -- seconds from the press to the hit: what the rival sees coming
	read time: number, -- seconds in all with the weapon away
	read cooldown: number, -- seconds from one press to the next
	read lunge: number, -- studs the Frame throws itself ahead
	read push: number, -- studs the struck one goes back
}

local Melee = {}

Melee.BLOWS = table.freeze({
	Light = table.freeze({ damage = 380, windup = 0.14, time = 0.5, cooldown = 1.4, lunge = 14, push = 18 }),
	Medium = table.freeze({ damage = 480, windup = 0.18, time = 0.6, cooldown = 1.8, lunge = 11, push = 24 }),
	Heavy = table.freeze({ damage = 620, windup = 0.26, time = 0.8, cooldown = 2.4, lunge = 8, push = 32 }),
}) :: { [Locomotion.ChassisClass]: Blow }

Melee.LUNGE_TIME = 0.22 -- seconds
Melee.PUSH_TIME = 0.4
Melee.REACH = 30 -- studs between the two Frames' middles: two of them stop 18 apart
Melee.ANGLE = math.rad(50) -- half the cone, along the ground
Melee.HEIGHT = 16 -- studs up or down
Melee.GUARDED_PUSH = 0.5 -- of it, through an energy shield

return table.freeze(Melee)
