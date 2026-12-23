--!strict
local Economy = require("../src/shared/Data/Economy")
local Loot = require("../src/shared/Logic/Loot")
local MechaParts = require("../src/shared/Data/MechaParts")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local TestKit = require("./TestKit")
local Transaction = require("../src/shared/Logic/Transaction")

local test, equal = TestKit.test, TestKit.equal

local FIRST = Economy.FIRST_BLUEPRINT
local NO_DROP = { drop = 0.99, pick = 0 }
local DROP = { drop = 0, pick = 0 }

local function mission(over: { [string]: any }?): Loot.Mission
	local base: any = { held = true, cleared = 10, waves = 10, threat = 1, participated = true }
	for key, value in over or {} do
		base[key] = value
	end
	return base
end

local function veteran(): ProfileSchema.Profile
	local profile = ProfileSchema.new()
	profile.missions = 1
	return profile
end

local function part(slot: string, rarity: string, allowed: any?): MechaParts.Part
	return {
		slot = slot :: any,
		displayName = slot,
		trait = "",
		rarity = rarity :: any,
		cr = 0,
		weight = 0,
		model = "",
		allowed = allowed,
	}
end

test("winning pays the base and every wave", function()
	equal(Loot.credits(mission()), 4000)
	equal(Loot.credits(mission({ cleared = 5, waves = 5 })), 2750)
end)

test("losing pays 30 % of what the cleared waves earned, nothing at once", function()
	equal(Loot.credits(mission({ held = false, cleared = 0 })), 0)
	equal(Loot.credits(mission({ held = false, cleared = 5 })), 600)
end)

test("a latecomer is paid the waves they fought", function()
	equal(Loot.credits(mission({ missed = 4 })), 2400)
	equal(Loot.credits(mission({ held = false, cleared = 6, missed = 4 })), 240)
	equal(Loot.credits(mission({ held = false, cleared = 3, missed = 4 })), 0)
end)

test("a win counts for a latecomer only with half the waves fought", function()
	local change, report = Loot.roll(mission({ missed = 6 }), veteran(), DROP, MechaParts)
	equal(report.blueprint, nil)
	equal(change and change.threat, 1)
	equal(change and change.pity, 0)
	change, report = Loot.roll(mission({ missed = 5 }), veteran(), DROP, MechaParts)
	equal(report.blueprint, FIRST)
	equal(report.threat, 2)
end)

test("each hostile Frame rolls its Isotope, won or lost", function()
	local rolls = { drop = 0.99, pick = 0, elites = { 0.1, 0.5, 0.19 } }
	local change, report = Loot.roll(mission({ held = false, cleared = 5, elites = 3 }), veteran(), rolls, MechaParts)
	equal(report.elite, 2 * Economy.ELITE_ISOTOPES)
	equal(report.isotopes, 2 * Economy.ELITE_ISOTOPES)
	equal(change and change.isotopes, 2 * Economy.ELITE_ISOTOPES)
	_, report = Loot.roll(mission({ elites = 1 }), veteran(), rolls, MechaParts)
	equal(report.elite, Economy.ELITE_ISOTOPES)
end)

test("no part in it: no payment, and the mission does not count", function()
	local change, report = Loot.roll(mission({ participated = false }), ProfileSchema.new(), DROP, MechaParts)
	equal(change, nil)
	equal(report.credits, 0)
	equal(report.blueprint, nil)
end)

test("the first mission, even lost at once, pays for the first blueprint", function()
	local profile = ProfileSchema.new()
	local lost = mission({ held = false, cleared = 0, waves = 5 })
	local change, report = Loot.roll(lost, profile, NO_DROP, MechaParts)
	assert(change)
	equal(report.blueprint, FIRST)
	equal(report.bonus, 3000)
	equal((Transaction.apply(profile, change)), true)
	equal(profile.credits, 3000)
	equal(profile.missions, 1)
	equal(profile.threat, 1, "a lost mission unlocks nothing")
	equal((Transaction.apply(profile, { credits = -3000, parts = { FIRST } })), true, "can fabricate it")
end)

test("the first mission's top up only fills what is missing", function()
	local profile = ProfileSchema.new()
	local won = mission({ cleared = 5, waves = 5 })
	local _, report = Loot.roll(won, profile, NO_DROP, MechaParts)
	equal(report.credits, 2750)
	equal(report.bonus, 250)
	profile.credits = 1000
	_, report = Loot.roll(won, profile, NO_DROP, MechaParts)
	equal(report.bonus, 0)
end)

test("the drop chance decides, and a miss counts toward the pity", function()
	local profile = veteran()
	local change, report = Loot.roll(mission(), profile, NO_DROP, MechaParts)
	assert(change)
	equal(report.blueprint, nil)
	equal(change.pity, 1)
	equal(report.pityLeft, 4)
	change, report = Loot.roll(mission(), profile, DROP, MechaParts)
	assert(change)
	equal(report.blueprint, FIRST)
	equal(change.pity, 0)
end)

test("after 4 wins without a blueprint the 5th always drops one", function()
	local profile = veteran()
	for win = 1, 5 do
		local change, report = Loot.roll(mission(), profile, NO_DROP, MechaParts)
		assert(change)
		equal(report.blueprint ~= nil, win == 5, `win {win}`)
		equal((Transaction.apply(profile, change)), true)
	end
	equal(profile.pity, 0)
end)

test("a lost mission neither drops nor counts toward the pity", function()
	local profile = veteran()
	profile.pity = 4
	local change, report = Loot.roll(mission({ held = false, cleared = 9 }), profile, DROP, MechaParts)
	assert(change)
	equal(report.blueprint, nil)
	equal(change.pity, 4)
	equal(report.pityLeft, 1)
end)

test("with the group complete the drop is Isotopes", function()
	local profile = veteran()
	for partId in MechaParts do
		profile.blueprints[partId] = true
	end
	local _, report = Loot.roll(mission(), profile, DROP, MechaParts)
	equal(report.blueprint, nil)
	equal(report.isotopes, 5)
end)

test("the pool holds this threat and below, first what the owned chassis can carry", function()
	local parts: { [string]: MechaParts.Part } = {
		mine = part("Chassis", "Standard", { Tactical = { "tac_mine" } }),
		turbo = part("System", "Special"),
		heavy = part("Chassis", "Chassis"),
		tac_mine = part("Tactical", "Prototype"),
		tac_other = part("Tactical", "Prototype"),
	}
	local profile = veteran()
	profile.parts = { mine = true }
	profile.blueprints = { mine = true }
	equal(table.concat(Loot.pool(1, profile, parts), ","), "turbo")
	equal(table.concat(Loot.pool(2, profile, parts), ","), "heavy,turbo")
	equal(table.concat(Loot.pool(3, profile, parts), ","), "heavy,tac_mine,turbo")
	profile.blueprints = { mine = true, turbo = true, heavy = true, tac_mine = true }
	equal(table.concat(Loot.pool(3, profile, parts), ","), "tac_other")
end)

test("winning the highest unlocked threat opens the next, up to IV", function()
	local profile = veteran()
	local change = Loot.roll(mission(), profile, NO_DROP, MechaParts)
	equal(change and change.threat, 2)
	profile.threat = 3
	change = Loot.roll(mission({ threat = 3 }), profile, NO_DROP, MechaParts)
	equal(change and change.threat, 4)
	profile.threat = 4
	change = Loot.roll(mission({ threat = 4 }), profile, NO_DROP, MechaParts)
	equal(change and change.threat, 4)
	equal(change and change.credits, 6000, "threat IV pays half as much again")
	change = Loot.roll(mission(), profile, NO_DROP, MechaParts)
	equal(change and change.threat, 4, "a lower threat keeps it")
end)

TestKit.finish()
