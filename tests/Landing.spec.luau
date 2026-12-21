--!strict
local Landing = require("../src/shared/Logic/Landing")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local FEET = vector.create(0, 0, 0) :: any
local RADIUS, HEIGHT = 12, 30

local function at(x: number, y: number, z: number): Vector3
	return vector.create(x, y, z) :: any
end

test("a Frame standing right under the landing is crushed", function()
	equal(Landing.crushes(FEET, at(0, 13, 0), RADIUS, HEIGHT), true)
end)

test("a Frame at the edge of the footprint is crushed", function()
	equal(Landing.crushes(FEET, at(8, 13, 8), RADIUS, HEIGHT), true)
end)

test("a Frame just beside it only takes the blast", function()
	equal(Landing.crushes(FEET, at(14, 13, 0), RADIUS, HEIGHT), false)
end)

test("a Frame on a platform far above is not crushed", function()
	equal(Landing.crushes(FEET, at(0, 60, 0), RADIUS, HEIGHT), false)
end)

TestKit.finish()
