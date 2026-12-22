--!strict
local Steering = require("../src/shared/Logic/Steering")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

-- Everything closer than `degrees` to the wanted way is closed.
local function wall(degrees: number): (number) -> boolean
	return function(angle: number)
		return math.abs(math.deg(angle)) > degrees
	end
end

local function around(side: number, clear: (number) -> boolean): (number, number)
	local angle, way = Steering.around(side, clear)
	return math.floor(math.deg(angle) + 0.5), way
end

test("with the way open it goes straight", function()
	local angle, side = around(1, function()
		return true
	end)
	equal(angle, 0)
	equal(side, 1)
end)

test("before a wall it takes the smallest turn, on the side it was going", function()
	equal((around(1, wall(40))), 60)
	equal((around(-1, wall(40))), -60)
end)

test("it changes sides only when its own is closed as far", function()
	local angle, side = around(1, function(at: number)
		return math.deg(at) < -50
	end)
	equal(angle, -60)
	equal(side, -1)
end)

test("closed in, it keeps its way", function()
	equal((around(1, wall(360))), 0)
end)

TestKit.finish()
