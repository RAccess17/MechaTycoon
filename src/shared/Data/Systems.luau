--!strict
-- What the parts of the System slot change (docs/mechas-y-partes.md, "Sistemas"; RAccess17,
-- 2026-12-22: they replace the choice of legs). Each gives one thing and takes another, so none is
-- plainly better in the arena. Starting values for playtests.

export type Effects = {
	read dashCharges: number, -- added
	read dashRecharge: number, -- times the seconds each charge takes
	read shield: number, -- times the shield; the hull never changes
	read shieldDelay: number, -- times the seconds without damage before it regenerates
	read cooldown: number, -- times the Tactical's and the Shoulder's
}

local Systems = {}

local NONE: Effects = table.freeze({ dashCharges = 0, dashRecharge = 1, shield = 1, shieldDelay = 1, cooldown = 1 })
Systems.NONE = NONE

local EFFECTS: { [string]: Effects } = {
	sys_turbo = table.freeze({ dashCharges = 1, dashRecharge = 1.35, shield = 1, shieldDelay = 1, cooldown = 1 }),
	sys_supercapacitors = table.freeze({
		dashCharges = 0,
		dashRecharge = 1,
		shield = 1.25,
		shieldDelay = 1.4, -- 4.5 s to 6.3 s
		cooldown = 1,
	}),
	sys_cooling = table.freeze({ dashCharges = 0, dashRecharge = 1, shield = 0.9, shieldDelay = 1, cooldown = 0.85 }),
}

-- The effects of a part id, or none: the slot may be empty.
function Systems.of(partId: any): Effects
	return if type(partId) == "string" then EFFECTS[partId] or NONE else NONE
end

return table.freeze(Systems)
