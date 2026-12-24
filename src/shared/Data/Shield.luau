--!strict
-- Shield and hull (docs/combate-controles.md, "Daño"): a chassis's Integrity is split into a
-- shield that absorbs first and regenerates, and a hull that does not regenerate in a fight.
-- RAccess17 chose a 30/70 split on 2026-12-21 (milestone 2 of Phase 1), and on 2026-12-23 a larger shield for
-- the Light and a smaller one for the Heavy (MechaParts.shieldShare). Logic/Shield applies it.

local Shield = {}

Shield.SHARE = 0.3 -- of the chassis's Integrity, unless it says its own
-- Both faster since 2026-12-24 (RAccess17); they were 5 and 4, then 2.2.
Shield.DELAY = 4.5 -- seconds without damage before it regenerates
Shield.REGEN_TIME = 1 -- seconds from empty to full once it regenerates

return table.freeze(Shield)
