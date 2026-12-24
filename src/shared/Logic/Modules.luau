--!strict
-- What a Frame's mission Modules add up to, and which three a pilot is offered (docs/pve-pvp.md,
-- "Módulos de misión"). They travel as one letter each, "aad", on the Frame's Root (Roblox
-- keeps 50 characters at most of a text there), so the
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
	-- How many of each it has (Data/Modules).
	read chain: number,
	read warhead: number,
	read service: number,
	read feed: number,
	read pressure: number,
	read ram: number,
	read inertia: number,
	read discharge: number,
}

local MIN_SHIELD_DELAY = 1 -- seconds, however many are taken off

local BY_CODE: { [string]: string } = {}
for id, module in ModuleData.LIST do
	BY_CODE[module.code] = id
end

function Modules.parse(text: any): { string }
	local ids: { string } = {}
	if type(text) == "string" then
		for code in string.gmatch(text, ".") do
			local id = BY_CODE[code]
			if id and #ids < ModuleData.MAX then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

function Modules.encode(ids: { string }): string
	local codes = {}
	for index, id in ids do
		codes[index] = ModuleData.LIST[id].code
	end
	return table.concat(codes)
end

-- A System's effects with these Modules on top. Bonuses of the same kind add up; reductions multiply,
-- so none ever reaches zero.
function Modules.effects(system: Systems.Effects, ids: { string }): Effects
	local charges, hull, salvo, killRepair, magazine, sooner, weakSpot = 0, 1, 0, 0, 1, 0, 1
	local tactical, relay, reload = 1, 1, 1
	local counts = { chain = 0, warhead = 0, service = 0, feed = 0, pressure = 0, ram = 0, inertia = 0, discharge = 0 }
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
		for name, count in counts do
			counts[name] = count + ((module :: any)[name] or 0)
		end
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
		chain = counts.chain,
		warhead = counts.warhead,
		service = counts.service,
		feed = counts.feed,
		pressure = counts.pressure,
		ram = counts.ram,
		inertia = counts.inertia,
		discharge = counts.discharge,
	})
end

-- Seconds without damage before the shield regenerates.
function Modules.shieldDelay(base: number, effects: Effects): number
	return math.max(base * effects.shieldDelay - effects.shieldSooner, MIN_SHIELD_DELAY)
end

-- Whether one is offered when `wave` is over at `threat`.
function Modules.offeredAfter(threat: number, wave: number): boolean
	local waves = ModuleData.WAVES
	return table.find(waves[math.clamp(threat, 1, #waves)], wave) ~= nil
end

-- How many a mission at `threat` offers, the one on dropping in included.
function Modules.most(threat: number): number
	local waves = ModuleData.WAVES
	return #waves[math.clamp(threat, 1, #waves)] + 1
end

-- What `hits` in a row add to a weapon's damage, with `count` of Sobrepresión.
function Modules.pressure(hits: number, count: number): number
	local data = ModuleData.PRESSURE
	return 1 + math.min(hits * data.step, data.most) * count
end

-- What a dash begun `age` seconds ago adds to all of a Frame's damage, with `count` of Inercia.
function Modules.inertia(age: number, count: number): number
	return if age <= ModuleData.INERTIA.time then 1 + ModuleData.INERTIA.share * count else 1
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
