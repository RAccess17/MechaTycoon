--!strict
local Economy = require("../src/shared/Data/Economy")
local LevelData = require("../src/shared/Data/Levels")
local Levels = require("../src/shared/Logic/Levels")
local Loot = require("../src/shared/Logic/Loot")
local Matches = require("../src/shared/Data/Matches")
local MechaParts = require("../src/shared/Data/MechaParts")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local TestKit = require("./TestKit")
local Transaction = require("../src/shared/Logic/Transaction")

local test, equal = TestKit.test, TestKit.equal

local FIRST = LevelData.LIST[2].blueprint

local function mission(over: { [string]: any }?): Loot.Mission
	local base: any = { held = true, cleared = 10, waves = 10, threat = 1, participated = true }
	for key, value in over or {} do
		base[key] = value
	end
	return base
end

local function match(over: { [string]: any }?): Loot.Match
	local base: any = { share = 1, damage = 9000, place = 1, operators = 4 }
	for key, value in over or {} do
		base[key] = value
	end
	return base
end

-- One who has done their first activity, with the level it gave them.
local function veteran(): ProfileSchema.Profile
	local profile = ProfileSchema.new()
	profile.missions = 1
	profile.rank.xp = Levels.needs(2)
	profile.blueprints[FIRST] = true
	return profile
end

test("winning pays the base and every wave", function()
	equal(Loot.credits(mission()), 4000)
	equal(Loot.credits(mission({ cleared = 5, waves = 5 })), 2750)
	equal(Loot.missionXp(mission()), 1000)
	equal(Loot.missionXp(mission({ threat = 4 })), 1500, "threat IV gives half as much again")
end)

test("losing pays 30 % of the Credits the cleared waves earned and all their experience", function()
	equal(Loot.credits(mission({ held = false, cleared = 0 })), 0)
	equal(Loot.credits(mission({ held = false, cleared = 5 })), 600)
	equal(Loot.missionXp(mission({ held = false, cleared = 0 })), 0)
	equal(Loot.missionXp(mission({ held = false, cleared = 5 })), 300)
end)

test("a latecomer is paid the waves they fought", function()
	equal(Loot.credits(mission({ missed = 4 })), 2400)
	equal(Loot.credits(mission({ held = false, cleared = 6, missed = 4 })), 240)
	equal(Loot.credits(mission({ held = false, cleared = 3, missed = 4 })), 0)
	equal(Loot.missionXp(mission({ missed = 4 })), 600)
end)

test("a win opens the next threat for a latecomer only with half the waves fought", function()
	local change, report = Loot.mission(mission({ missed = 6 }), veteran(), {}, MechaParts)
	equal(change and change.threat, 1)
	equal(report.threat, nil)
	change, report = Loot.mission(mission({ missed = 5 }), veteran(), {}, MechaParts)
	equal(report.threat, 2)
end)

test("winning the highest unlocked threat opens the next, up to IV", function()
	local profile = veteran()
	profile.threat = 3
	local change = Loot.mission(mission({ threat = 3 }), profile, {}, MechaParts)
	equal(change and change.threat, 4)
	profile.threat = 4
	change = Loot.mission(mission({ threat = 4 }), profile, {}, MechaParts)
	equal(change and change.threat, 4)
	equal(change and change.credits, 6000, "threat IV pays half as much again")
	change = Loot.mission(mission(), profile, {}, MechaParts)
	equal(change and change.threat, 4, "a lower threat keeps it")
end)

test("each hostile Frame rolls its Isotopes, won or lost", function()
	local rolls = { 0.1, 0.5, 0.19 }
	local change, report =
		Loot.mission(mission({ held = false, cleared = 5, elites = 3 }), veteran(), rolls, MechaParts)
	equal(report.elite, 2 * Economy.ELITE_ISOTOPES)
	equal(report.isotopes, 2 * Economy.ELITE_ISOTOPES)
	equal(change and change.isotopes, 2 * Economy.ELITE_ISOTOPES)
end)

test("no part in it: no payment, and it does not count", function()
	local change, report = Loot.mission(mission({ participated = false }), ProfileSchema.new(), {}, MechaParts)
	equal(change, nil)
	equal(report.credits + report.xp, 0)
	change, report = Loot.match(match({ damage = 10 }), ProfileSchema.new(), MechaParts)
	equal(change, nil)
	equal(report.participated, false)
end)

test("the first activity, even a mission lost at once, pays for the first part", function()
	local profile = ProfileSchema.new()
	local lost = mission({ held = false, cleared = 0, waves = 5 })
	local change, report = Loot.mission(lost, profile, {}, MechaParts)
	assert(change)
	equal(report.blueprints[1], FIRST)
	equal(report.bonus, 3000)
	equal((Transaction.apply(profile, change)), true)
	equal(profile.credits, 3000)
	equal(profile.missions, 1)
	equal(Levels.at(profile.rank.xp), 2)
	equal(profile.threat, 1, "a lost mission unlocks nothing")
	equal((Transaction.apply(profile, { credits = -3000, parts = { FIRST } })), true, "can fabricate it")
end)

test("the first activity may be a match", function()
	local _, report = Loot.match(match({ place = 4 }), ProfileSchema.new(), MechaParts)
	equal(report.blueprints[1], FIRST)
	equal(report.credits, 2500)
	equal(report.bonus, 500, "only what is missing")
end)

test("a match pays by place, with another Operator behind", function()
	local function paid(over: { [string]: any }): Loot.Report
		local _, report = Loot.match(match(over), veteran(), MechaParts)
		return report
	end
	equal(paid({}).xp, 850)
	equal(paid({}).credits, 3000)
	equal(paid({}).isotopes, 3)
	equal(paid({ place = 2 }).xp, 770)
	equal(paid({ place = 2 }).credits, 2500)
	equal(paid({ place = 4 }).xp, 600)
	equal(paid({ place = 4 }).isotopes, 1)
	equal(paid({ place = 2, operators = 2 }).xp, 600, "the last of two gets no place")
	equal(paid({ operators = 1 }).xp, 600, "nothing to win from the bots")
	equal(paid({ operators = 1 }).isotopes, 0)
end)

test("a latecomer to a match is paid their share", function()
	local _, report = Loot.match(match({ share = 0.5, damage = Matches.PARTICIPATION / 2 }), veteran(), MechaParts)
	equal(report.xp, 425)
	equal(report.credits, 1500)
end)

test("missions and matches add up to the same levels", function()
	local profile = veteran()
	local opened: { string } = {}
	for turn = 1, 40 do
		local change, report
		if turn % 2 == 0 then
			change, report = Loot.mission(mission(), profile, {}, MechaParts)
		else
			change, report = Loot.match(match(), profile, MechaParts)
		end
		assert(change)
		equal((Transaction.apply(profile, change)), true, `turn {turn}`)
		equal(profile.rank.xp, report.totalXp)
		for _, id in report.blueprints do
			table.insert(opened, id)
		end
	end
	equal(#opened, LevelData.LAST - 2)
	equal(profile.blueprints.sh_mortar, true)
end)

test("the Credits are there when a level opens its part", function()
	for name, play in
		{
			missions = function(profile: ProfileSchema.Profile)
				return (Loot.mission(mission(), profile, {}, MechaParts))
			end,
			matches = function(profile: ProfileSchema.Profile)
				return (Loot.match(match({ place = 2 }), profile, MechaParts))
			end,
		}
	do
		local profile = ProfileSchema.new()
		local waited = 0
		for _ = 1, 45 do
			local change = play(profile)
			assert(change)
			Transaction.apply(profile, change)
			for id in profile.blueprints do
				local cost = Economy.CRAFT_COST[MechaParts[id].rarity]
				if not profile.parts[id] and profile.credits >= cost then
					Transaction.apply(profile, { credits = -cost, parts = { id } })
				elseif not profile.parts[id] then
					waited += 1
				end
			end
		end
		equal(waited <= 3, true, `{name}: {waited} activities short of Credits`)
		equal(profile.parts.sh_mortar, true, name)
	end
end)

TestKit.finish()
