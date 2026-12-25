--!strict
local Match = require("../src/shared/Logic/Match")
local Matches = require("../src/shared/Data/Matches")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("kills decide the place, damage breaks a tie", function()
	local mine = { kills = 2, damage = 900 }
	equal(Match.place(mine, {}), 1)
	equal(Match.place(mine, { { kills = 1, damage = 9000 } }), 1)
	equal(Match.place(mine, { { kills = 2, damage = 901 }, { kills = 3, damage = 0 } }), 3)
	equal(Match.place(mine, { { kills = 2, damage = 900 } }), 1, "a full tie shares the place")
end)

test("taking part takes damage, in proportion to the time there", function()
	equal(Match.participated(Matches.PARTICIPATION, 1), true)
	equal(Match.participated(Matches.PARTICIPATION - 1, 1), false)
	equal(Match.participated(Matches.PARTICIPATION / 2, 0.5), true)
	equal(Match.participated(0, 0), false)
end)

test("the pay goes by the time there, and a match over too soon pays less", function()
	equal(Match.share(360, 360), 1)
	equal(Match.share(90, 360), 0.25)
	equal(Match.share(90, 90), 0.5)
	equal(Match.share(0, 0), 0)
end)

test("bots fill the match up to its number, and never an empty one", function()
	equal(Match.bots(0), 0)
	equal(Match.bots(1), Matches.FILL - 1)
	equal(Match.bots(Matches.FILL + 2), 0)
end)

TestKit.finish()
