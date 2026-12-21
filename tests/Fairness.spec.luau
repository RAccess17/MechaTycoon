--!strict
local Fairness = require("../src/shared/Logic/Fairness")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function close(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

test("a point straight ahead is in view, one behind is not", function()
	equal(Fairness.inView(0, 1, 0, 50, math.rad(50)), true)
	equal(Fairness.inView(0, 1, 0, -50, math.rad(50)), false)
end)

test("reaction time by threat, longer from behind", function()
	local byThreat = { 0.7, 0.55, 0.4 }
	equal(Fairness.reaction(byThreat, 1, true, 0.5), 0.7)
	equal(close(Fairness.reaction(byThreat, 3, false, 0.5), 0.9), true)
end)

test("turns stop at the cap", function()
	equal(Fairness.mayTakeTurn(2, 3), true)
	equal(Fairness.mayTakeTurn(3, 3), false)
end)

test("a small turn is taken whole", function()
	local length = math.sqrt(0.01 + 1)
	local x, y, z = Fairness.steer(0, 0, 1, 0.1 / length, 0, 1 / length, math.rad(30))
	equal(close(x, 0.1 / length) and close(y, 0) and close(z, 1 / length), true)
end)

test("a sharp turn is limited to maxTurn", function()
	local x, y, z = Fairness.steer(0, 0, 1, 1, 0, 0, math.rad(20))
	equal(math.acos(math.clamp(z, -1, 1)) < math.rad(90), true)
	equal(close(math.sqrt(x * x + y * y + z * z), 1), true)
end)

TestKit.finish()
