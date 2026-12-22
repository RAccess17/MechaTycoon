--!strict
local Hitscan = require("../src/shared/Logic/Hitscan")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("ray straight at a box hits its near face", function()
	equal(Hitscan.rayBox(0, 0, -10, 0, 0, 1, 1, 1, 1), 9)
end)

test("ray passing beside a box misses", function()
	equal(Hitscan.rayBox(2, 0, -10, 0, 0, 1, 1, 1, 1), nil)
end)

test("ray pointing away misses", function()
	equal(Hitscan.rayBox(0, 0, -10, 0, 0, -1, 1, 1, 1), nil)
end)

test("ray starting inside returns 0", function()
	equal(Hitscan.rayBox(0, 0, 0, 1, 0, 0, 1, 1, 1), 0)
end)

test("diagonal ray grazing a corner hits", function()
	local d = 1 / math.sqrt(2)
	local t = Hitscan.rayBox(-5, -4.9, 0, d, d, 0, 1, 1, 1)
	equal(t ~= nil, true)
end)

test("closest point on a segment", function()
	local t, distance = Hitscan.closestOnSegment(0, 0, 0, 10, 0, 0, 4, 3, 0)
	equal(t, 0.4)
	equal(distance, 3)
	t, distance = Hitscan.closestOnSegment(0, 0, 0, 10, 0, 0, -5, 0, 0)
	equal(t, 0)
	equal(distance, 5)
end)

test("NaN and infinity are not finite", function()
	equal(Hitscan.finite(0, -3.5, 1e6), true)
	equal(Hitscan.finite(0, 0 / 0, 1), false)
	equal(Hitscan.finite(math.huge), false)
	equal(Hitscan.finite(1, -math.huge), false)
end)

TestKit.finish()
