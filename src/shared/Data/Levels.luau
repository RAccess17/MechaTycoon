--!strict
-- The Operator's levels (docs/economia.md, "Niveles"; RAccess17, 2026-12-24: progress must not be locked to
-- PvE). Experience comes from missions and from arena matches alike, and each level opens one blueprint, always
-- the same one. The part is then fabricated with Credits. A level gives no power: every part fits in the same
-- 100 of Reactor Capacity. The rules are Logic/Levels.

local Levels = {}

export type Level = {
	read xp: number, -- total experience it takes
	read blueprint: string, -- part id
}

-- By level, from the second: everyone starts at 1. About 25 activities to the last, some 4 hours. The Pulse
-- Cannon comes before the Heavy, whose kit brings it: after it, its level would open nothing.
Levels.LIST = table.freeze({
	[2] = table.freeze({ xp = 500, blueprint = "launcher_rocket_shrike" }),
	[3] = table.freeze({ xp = 4500, blueprint = "chassis_light_kestrel" }),
	[4] = table.freeze({ xp = 7500, blueprint = "sh_pulse_cannon" }),
	[5] = table.freeze({ xp = 12000, blueprint = "chassis_heavy_vardek" }),
	[6] = table.freeze({ xp = 15500, blueprint = "sys_turbo" }),
	[7] = table.freeze({ xp = 19500, blueprint = "sys_cooling" }),
	[8] = table.freeze({ xp = 24500, blueprint = "sh_mortar" }),
}) :: { [number]: Level }
Levels.LAST = 8

-- After the last one the levels go on, EXTRA experience each, and give Isotopes. So does a level whose
-- blueprint the Operator already has.
Levels.EXTRA = 4000
Levels.ISOTOPES = 5

-- A mission's experience: HOLD for winning it and PER_WAVE for each wave, times its threat's. Losing keeps
-- all of the waves' and no HOLD.
Levels.MISSION_HOLD = 400
Levels.MISSION_PER_WAVE = 60
Levels.THREAT = table.freeze({ 1, 1.15, 1.3, 1.5 }) :: { number }

return table.freeze(Levels)
