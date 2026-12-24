--!strict
local Sensors = require("../src/shared/Logic/Sensors")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function contact(distance: number, visible: boolean, frame: boolean?, rival: boolean?): Sensors.Contact
	return { distance = distance, visible = visible, frame = frame == true, rival = rival == true }
end

test("a rival player is never sensed through a wall, however close", function()
	equal(Sensors.throughWalls(contact(10, false, true, true), true), false)
	equal(Sensors.throughWalls(contact(10, false, true), false), true)
	equal(Sensors.throughWalls(contact(101, false), false), false)
	equal(Sensors.throughWalls(contact(300, false), true), true, "one of the last")
end)

test("only what is in sight gets a box: Frames first, then the nearest", function()
	local list = {
		contact(50, true),
		contact(20, false),
		contact(200, true, true),
		contact(10, true),
		contact(90, true, true),
	}
	equal(table.concat(Sensors.boxed(list, 8), ","), "5,3,4,1")
	equal(table.concat(Sensors.boxed(list, 2), ","), "5,3")
end)

test("the last few are counted without the rival players", function()
	local rival = contact(10, true, true, true)
	equal(Sensors.few({ contact(1, true), contact(2, true), contact(3, true), rival }), true)
	equal(Sensors.few({ contact(1, true), contact(2, true), contact(3, true), contact(4, true) }), false)
end)

test("a lock on its way blinks, one that is on stays lit", function()
	local low, high = 1, 0
	for index = 0, 50 do
		local lit = Sensors.blink(index / 50, false)
		low, high = math.min(low, lit), math.max(high, lit)
		equal(Sensors.blink(index / 50, true), 1)
	end
	equal(low < high, true)
end)

test("a point out of view lands on the edge it is toward", function()
	local x, y, turn = Sensors.edge(5, 0, 1000, 500)
	equal(x, 1000)
	equal(y, 250)
	equal(turn, math.pi / 2)
	x, y, turn = Sensors.edge(0, -3, 1000, 500)
	equal(x, 500)
	equal(y, 0)
	equal(turn, 0)
end)

test("the map keeps north up and drops what is beyond it", function()
	local x, y = Sensors.onMap(90, -90)
	equal(x, 0.5)
	equal(y, -0.5)
	equal((Sensors.onMap(500, 0)), nil)
	equal((Sensors.onMap(500, 0, true)), 0.96, "held at the edge")
end)

TestKit.finish()
