--!strict
-- Costs and rewards (docs/economia.md). Starting values for playtests. The rules that use them are
-- Logic/Loot, Logic/Crafting and Logic/Loadouts; only the server applies them (LootService,
-- HangarService).

export type Rarity = "Standard" | "Special" | "Chassis" | "Prototype"

local Economy = {}

-- Credits to fabricate a part, once and forever. Standard parts come with the first Frame.
Economy.CRAFT_COST = table.freeze({
	Standard = 0,
	Special = 3000,
	Chassis = 15000,
	Prototype = 20000,
}) :: { [Rarity]: number }

-- The threat level whose missions drop each rarity's blueprints. Standard ones never drop.
Economy.THREAT = table.freeze({
	Special = 1,
	Chassis = 2,
	Prototype = 3,
}) :: { [Rarity]: number }
Economy.MAX_THREAT = 4
-- Times the Credits of a mission. IV drops no blueprint of its own, so it pays more.
Economy.THREAT_PAY = table.freeze({ 1, 1, 1, 1.5 }) :: { number }

-- Credits for room for one more loadout, by its number. The first 3 are free; never sold for Robux.
Economy.LOADOUT_SLOT_COST = table.freeze({ [4] = 10000, [5] = 30000, [6] = 80000 }) :: { [number]: number }

-- A PvE mission. Winning pays BASE plus PER_WAVE for each wave. Losing pays LOSS_SHARE of what the
-- cleared waves had earned: their PER_WAVE and their part of BASE, so losing at once pays nothing.
Economy.MISSION_BASE = 1500
Economy.MISSION_PER_WAVE = 250
Economy.LOSS_SHARE = 0.3

-- A won mission drops a blueprint this often. After PITY_AFTER wins in a row without one, the next
-- win always does. With the threat's group complete, the drop is DUPLICATE_ISOTOPES instead.
Economy.BLUEPRINT_CHANCE = 0.3
Economy.PITY_AFTER = 4
Economy.DUPLICATE_ISOTOPES = 5

-- Each hostile Frame the squad brings down gives everyone who took part this chance of Isotopes, won
-- or lost.
Economy.ELITE_CHANCE = 0.2
Economy.ELITE_ISOTOPES = 3 -- RAccess17, 2026-12-23

-- An Operator's first mission (RAccess17, 2026-12-21): won or lost, taking part in it gives this
-- blueprint and tops the Credits up to what it costs, so the first part is made by minute 10.
Economy.FIRST_BLUEPRINT = "launcher_rocket_shrike"

return table.freeze(Economy)
