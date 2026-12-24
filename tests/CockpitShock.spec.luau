--!strict
local CockpitShock = require("../src/shared/Logic/CockpitShock")
local GameFeel = require("../src/shared/Data/GameFeel")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("small hits never shake the cockpit, however many come", function()
	local state = CockpitShock.new()
	for index = 1, 50 do
		-- A drone's plasma on a Medium, twice a second.
		equal(CockpitShock.hurt(state, 0.026, index * 0.5), nil)
	end
	equal(CockpitShock.level(state, 25), 0)
end)

test("a big one does, more the bigger it is", function()
	equal(CockpitShock.strength(GameFeel.SHOCK_FROM - 0.001), 0)
	equal(CockpitShock.strength(GameFeel.SHOCK_FROM), GameFeel.SHOCK_LEAST)
	equal(CockpitShock.strength(GameFeel.SHOCK_FULL), 1)
	equal(CockpitShock.strength(5), 1)
	equal(CockpitShock.strength(0.2) > CockpitShock.strength(0.12), true)
end)

test("what lands in one moment is one blow", function()
	local state = CockpitShock.new()
	equal(CockpitShock.hurt(state, 0.05, 1), nil)
	equal(CockpitShock.hurt(state, 0.05, 1 + GameFeel.SHOCK_WINDOW / 2) ~= nil, true)
	state = CockpitShock.new()
	equal(CockpitShock.hurt(state, 0.05, 1), nil)
	equal(CockpitShock.hurt(state, 0.05, 1 + GameFeel.SHOCK_WINDOW * 2), nil)
end)

test("it dies out, and a weaker blow does not restart a strong one", function()
	local state = CockpitShock.new()
	equal(CockpitShock.hurt(state, 1, 10), 1)
	equal(CockpitShock.level(state, 10), 1)
	equal(CockpitShock.hurt(state, 0, 10.01), nil)
	equal(CockpitShock.level(state, 10 + GameFeel.SHOCK_TIME), 0)
	equal(CockpitShock.hurt(state, 0.2, 10 + GameFeel.SHOCK_TIME) ~= nil, true)
end)

test("a shotgun shakes it with a couple of pellets", function()
	local pellets = 2 * 50 / 4000
	equal(CockpitShock.hurt(CockpitShock.new(), pellets, 1), nil, "from anything else it is a small hit")
	equal(CockpitShock.hurt(CockpitShock.new(), pellets, 1, true) ~= nil, true)
end)

test("the critical beat is a slow one, from nothing to full", function()
	local low, high = 1, 0
	for index = 0, 100 do
		local beat = GameFeel.criticalBeat(index / 100 * GameFeel.CRITICAL_PERIOD)
		low, high = math.min(low, beat), math.max(high, beat)
	end
	equal(low < 0.01 and high > 0.95 and high <= 1, true)
	equal(GameFeel.CRITICAL_PERIOD >= 0.5, true, "never fast enough to flash")
end)

TestKit.finish()
