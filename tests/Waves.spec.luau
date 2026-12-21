--!strict
local TestKit = require("./TestKit")
local Waves = require("../src/shared/Logic/Waves")

local test, equal = TestKit.test, TestKit.equal

test("one player gets the wave as written", function()
	equal(Waves.count(10, 1, 0.4), 10)
	equal(Waves.health(300, 1, 0.6), 300)
end)

test("a squad of four: +120 % enemies and +180 % health", function()
	equal(Waves.count(10, 4, 0.4), 22)
	equal(Waves.health(300, 4, 0.6), 840)
end)

TestKit.finish()
