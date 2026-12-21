--!strict
local EnemyBrain = require("../src/shared/Logic/EnemyBrain")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function sense(over: { [string]: any }): EnemyBrain.DroneSense
	local base: { [string]: any } = {
		targetDistance = 60,
		ready = true,
		hasTurn = true,
		diveRange = 90,
		orbit = 55,
		relayBias = 0,
	}
	for key, value in over do
		base[key] = value
	end
	return base :: any
end

test("with a turn, ready and in range, it dives", function()
	equal(EnemyBrain.drone(sense({})), "Dive")
end)

test("without a turn it never dives", function()
	equal(EnemyBrain.drone(sense({ hasTurn = false })), "Circle")
end)

test("still reacting, it does not dive yet", function()
	equal(EnemyBrain.drone(sense({ ready = false })), "Circle")
end)

test("far from its target, it closes in", function()
	equal(EnemyBrain.drone(sense({ targetDistance = 200, hasTurn = false })), "Approach")
end)

test("a drone that prefers the Relay goes for it while it waits", function()
	equal(EnemyBrain.drone(sense({ hasTurn = false, relayBias = 1 })), "Relay")
end)

test("with no Frame in sight it goes for the Relay", function()
	local alone = sense({})
	alone.targetDistance = nil -- a nil cannot travel in the override table
	equal(EnemyBrain.drone(alone), "Relay")
end)

TestKit.finish()
