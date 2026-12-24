--!strict
-- The blow with the left fist (docs/combate-controles.md, "Cuerpo a cuerpo"; asked by RAccess17 on
-- 2026-12-23), by chassis class: the whole weight of the Frame behind one arm. It winds up in plain
-- sight, so a rival can dash away or push it back, sweeps all it meets while the fist is out, and leaves
-- the Frame open while it recovers.
-- It has no cooldown: from the press to the end its pilot can do nothing else, and that is the wait
-- between two blows. Every chassis has it: it takes no slot and no Reactor Capacity. Starting values
-- for playtests.

local Locomotion = require("./Locomotion")

export type Blow = {
	read damage: number, -- to a Frame, an enemy or, less, an energy shield in the way
	read windup: number, -- seconds the arm draws back: what the rival sees coming
	read swing: number, -- seconds more until it hits
	read recover: number, -- seconds more before the pilot has the Frame back
	read lunge: number, -- studs the Frame throws itself ahead with the swing
	read push: number, -- studs the struck one goes back
}

local Melee = {}

-- Slower since 2026-12-24 (RAccess17), the Light's most of all: it left no time to answer from on top.
Melee.BLOWS = table.freeze({
	Light = table.freeze({ damage = 480, windup = 0.34, swing = 0.13, recover = 0.48, lunge = 20, push = 18 }),
	Medium = table.freeze({ damage = 620, windup = 0.42, swing = 0.14, recover = 0.54, lunge = 18, push = 24 }),
	Heavy = table.freeze({ damage = 820, windup = 0.56, swing = 0.17, recover = 0.69, lunge = 16, push = 32 }),
}) :: { [Locomotion.ChassisClass]: Blow }

-- Meanwhile: the share of its pace it keeps, and radians per second it can still turn.
Melee.WINDUP = table.freeze({ pace = 0.7, turn = math.rad(110) })
Melee.AFTER = table.freeze({ pace = 0.3, turn = math.rad(40) }) -- swinging and recovering

-- The fist strikes whatever it meets while it is out, each thing once: from this share of the swing on,
-- and as long as it stays stretched, this share of the recovery.
Melee.OPENS = 0.35
Melee.HOLD = 0.45

-- The lock (MeleeController): as a blow begins, whatever is nearest the aim, this close and in sight, draws
-- its pilot's view, never faster than the Frame may turn. A dash or a camouflage breaks it.
Melee.LOCK = table.freeze({ range = 48, angle = math.rad(32), keep = 60, turn = math.rad(110) })

-- What its pilot saw it strike counts if the server had it there at most CombatService's rewind ago; such
-- a report may come this many seconds after the fist was out, and be this many studs off.
Melee.REPORT = table.freeze({ grace = 0.2, slack = 3 })

Melee.LUNGE_TIME = 0.28 -- seconds
Melee.PUSH_TIME = 0.4
-- The room the fist sweeps, from the Frame's middle to the other's.
Melee.REACH = 25 -- studs ahead: two Frames stop 18 apart
Melee.WIDTH = 10 -- to each side
Melee.HEIGHT = 16 -- studs up or down
Melee.GUARDED_PUSH = 0.5 -- of it, through an energy shield

return table.freeze(Melee)
