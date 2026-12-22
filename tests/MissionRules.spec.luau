--!strict
local MissionRules = require("../src/shared/Logic/MissionRules")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local STANDING = { inFrame = true, down = false, respawning = false }
local REDEPLOYING = { inFrame = true, down = true, respawning = true }
local OUT = { inFrame = true, down = true, respawning = false }
local ON_FOOT = { inFrame = false, down = false, respawning = false }

test("someone standing or about to drop in again keeps the mission going", function()
	equal(MissionRules.anyFighting({ OUT, STANDING }), true)
	equal(MissionRules.anyFighting({ OUT, REDEPLOYING }), true)
end)

test("only wrecks, players who never deployed, or nobody: lost", function()
	equal(MissionRules.anyFighting({ OUT, OUT }), false)
	equal(MissionRules.anyFighting({ OUT, ON_FOOT }), false)
	equal(MissionRules.anyFighting({}), false)
end)

test("an idle player never participated", function()
	equal(MissionRules.participated(0, 6000, 1, 0.1), false)
	equal(MissionRules.participated(0, 0, 1, 0.1), false)
end)

test("participation is a share of one member's part of the enemies", function()
	equal(MissionRules.participated(600, 6000, 1, 0.1), true)
	equal(MissionRules.participated(599, 6000, 1, 0.1), false)
	equal(MissionRules.participated(150, 6000, 4, 0.1), true)
end)

TestKit.finish()
