--!strict
local LevelData = require("../src/shared/Data/Levels")
local Levels = require("../src/shared/Logic/Levels")
local MechaParts = require("../src/shared/Data/MechaParts")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("each level takes more than the one before", function()
	for level = 2, LevelData.LAST + 3 do
		equal(Levels.needs(level) > Levels.needs(level - 1), true, `level {level}`)
		equal(Levels.at(Levels.needs(level)), level, "exactly enough")
		equal(Levels.at(Levels.needs(level) - 1), level - 1, "one short")
	end
	equal(Levels.at(0), 1)
end)

test("the levels open every part that is not given, once", function()
	local owned: { [string]: true } = {}
	for _, id in ProfileSchema.STARTER_SLOTS do
		owned[id] = true
	end
	for level = 2, LevelData.LAST do
		local id = LevelData.LIST[level].blueprint
		local part = MechaParts[id]
		assert(part, id)
		equal(owned[id], nil, `{id} is still to win at level {level}`)
		owned[id] = true
		for _, kit in part.kit or {} do
			owned[kit] = true
		end
	end
	for id in MechaParts do
		equal(owned[id], true, id)
	end
end)

test("progress counts from the level's start", function()
	local now = Levels.progress(1500)
	equal(now.level, 2)
	equal(now.into, 1000)
	equal(now.span, 4000)
end)

test("levels passed give their blueprints, and Isotopes for the ones already owned", function()
	local blueprints, isotopes = Levels.rewards(0, 5000, {})
	equal(table.concat(blueprints, " "), "launcher_rocket_shrike chassis_light_kestrel")
	equal(isotopes, 0)
	blueprints, isotopes = Levels.rewards(0, 5000, { chassis_light_kestrel = true })
	equal(table.concat(blueprints, " "), "launcher_rocket_shrike")
	equal(isotopes, LevelData.ISOTOPES)
	blueprints, isotopes = Levels.rewards(500, 600, {})
	equal(#blueprints + isotopes, 0, "no level passed")
end)

test("past the last level each one gives Isotopes", function()
	local last = Levels.needs(LevelData.LAST)
	local blueprints, isotopes = Levels.rewards(last, last + 2 * LevelData.EXTRA, {})
	equal(#blueprints, 0)
	equal(isotopes, 2 * LevelData.ISOTOPES)
end)

test("a part knows its level", function()
	equal(Levels.opens("sh_mortar"), 8)
	equal(Levels.opens("rifle_assault_kestrel"), nil)
end)

TestKit.finish()
