--!strict
-- What a Frame's mission Modules add up to, and which three a pilot is offered (docs/pve-pvp.md,
-- "Módulos de misión"). They travel as one text, "armor,armor,dash", on the Frame's Root, so the
-- simulation, the server and every screen read the same. Pure functions, tested with Lune
-- (tests/Modules.spec.luau).

local ModuleData = require("../Data/Modules")
local Systems = require("../Data/Systems")

local Modules = {}

-- Everything that changes a Frame besides its parts: its System's effects and its Modules'.
export type Effects = {
	read dashCharges: number,
	read dashRecharge: number,
	read shield: number,
	read shieldDelay: number,
	read cooldown: number,
	read tactical: number, -- times the Tactical's recharge, on top of `cooldown`
	read shieldSooner: number,
	read hull: number, -- times the chassis's Integrity
	read salvo: number,
	read killRepair: number,
	read relay: number,
	read magazine: number,
	read reload: number,
	read weakSpot: number,
}

local MIN_SHIELD_DELAY = 1 -- seconds, however many are taken off

function Modules.parse(text: any): { string }
	local ids: { string } = {}
	if type(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			if ModuleData.LIST[id] and #ids < ModuleData.MAX then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

function Modules.encode(ids: { string }): string
	return table.concat(ids, ",")
end

-- A System's effects with these Modules on top. Bonuses of the same kind add up; reductions multiply,
-- so none ever reaches zero.
function Modules.effects(system: Systems.Effects, ids: { string }): Effects
	local charges, hull, salvo, killRepair, magazine, sooner, weakSpot = 0, 1, 0, 0, 1, 0, 1
	local tactical, relay, reload = 1, 1, 1
	for _, id in ids do
		local module = ModuleData.LIST[id]
		charges += module.dashCharges or 0
		hull += module.hull or 0
		salvo += module.salvo or 0
		killRepair += module.killRepair or 0
		magazine += module.magazine or 0
		sooner += module.shieldSooner or 0
		weakSpot += module.weakSpot or 0
		tactical *= module.tactical or 1
		relay *= module.relay or 1
		reload *= module.reload or 1
	end
	return table.freeze({
		dashCharges = system.dashCharges + charges,
		dashRecharge = system.dashRecharge,
		shield = system.shield,
		shieldDelay = system.shieldDelay,
		cooldown = system.cooldown,
		tactical = tactical,
		shieldSooner = sooner,
		hull = hull,
		salvo = salvo,
		killRepair = killRepair,
		relay = relay,
		magazine = magazine,
		reload = reload,
		weakSpot = weakSpot,
	})
end

-- Seconds without damage before the shield regenerates.
function Modules.shieldDelay(base: number, effects: Effects): number
	return math.max(base * effects.shieldDelay - effects.shieldSooner, MIN_SHIELD_DELAY)
end

-- Up to OPTIONS different Modules that do something for this build. `roll` returns a number from 0 to
-- 1. `hasSalvo`: its Shoulder launches something, be it a single shot: broken builds are the point, and
-- the higher threats answer for them (RAccess17, 2026-12-23).
function Modules.offer(hasSalvo: boolean, roll: () -> number): { string }
	local pool: { string } = {}
	for id, module in ModuleData.LIST do
		if module.salvo == nil or hasSalvo then
			table.insert(pool, id)
		end
	end
	table.sort(pool)
	local options: { string } = {}
	while #options < ModuleData.OPTIONS and #pool > 0 do
		table.insert(options, table.remove(pool, math.min(math.floor(roll() * #pool) + 1, #pool)) :: string)
	end
	return options
end

return Modules
