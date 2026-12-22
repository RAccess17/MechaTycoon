--!strict
-- A new weapon or launcher without its sound would be silent, and nobody would be told.
local Abilities = require("../src/shared/Data/Abilities")
local Sounds = require("../src/shared/Data/Sounds")
local TestKit = require("./TestKit")
local Weapons = require("../src/shared/Data/Weapons")

local test, equal = TestKit.test, TestKit.equal

test("every weapon and launcher has its sound", function()
	for id in Weapons do
		equal(Sounds.FIRE[id] ~= nil, true, id)
	end
	for id, ability in Abilities do
		equal(Sounds.LAUNCH[id] ~= nil, ability.salvo ~= nil, id)
	end
end)

test("camouflage is not heard beyond its reach", function()
	local cloak = assert(Abilities.tac_cloak.cloak)
	equal(Sounds.CLOAK_ROLL_OFF.max, cloak.reach)
end)

TestKit.finish()
