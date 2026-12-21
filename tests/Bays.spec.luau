--!strict
local Bays = require("../src/shared/Logic/Bays")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("an empty base gives bay 1", function()
	equal(Bays.firstFree({}, 6), 1)
end)

test("the lowest free bay is reused after someone leaves", function()
	equal(Bays.firstFree({ [1] = true, [2] = false, [3] = true }, 6), 2)
end)

test("a full base gives no bay", function()
	local taken = {}
	for index = 1, 6 do
		taken[index] = true
	end
	equal(Bays.firstFree(taken, 6), nil)
end)

TestKit.finish()
