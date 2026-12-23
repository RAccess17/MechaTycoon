--!strict
local EnemyBrain = require("../src/shared/Logic/EnemyBrain")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function sense(over: { [string]: any }): EnemyBrain.DroneSense
	local base: { [string]: any } = {
		targetDistance = 60,
		ready = true,
		hasTurn = true,
		range = 120,
		orbit = 70,
		relayBias = 0,
	}
	for key, value in over do
		base[key] = value
	end
	return base :: any
end

test("with a turn, ready and in range, it shoots", function()
	equal(EnemyBrain.drone(sense({})), "Fire")
end)

test("without a turn it never shoots", function()
	equal(EnemyBrain.drone(sense({ hasTurn = false })), "Circle")
end)

test("still reacting, it does not shoot yet", function()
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

local function turret(over: { [string]: any }): EnemyBrain.TurretSense
	local base: { [string]: any } = { frame = true, ready = true, hasTurn = true, relay = true, relayBias = 0 }
	for key, value in over do
		base[key] = value
	end
	return base :: any
end

test("a turret shoots at a Frame it may attack, unless it prefers the Relay", function()
	equal(EnemyBrain.turret(turret({})), "Frame")
	equal(EnemyBrain.turret(turret({ relayBias = 1 })), "Relay")
	equal(EnemyBrain.turret(turret({ relayBias = 1, relay = false })), "Frame")
end)

test("without a turn, or still reacting, it shoots at the Relay or waits", function()
	equal(EnemyBrain.turret(turret({ hasTurn = false })), "Relay")
	equal(EnemyBrain.turret(turret({ ready = false })), "Relay")
	equal(EnemyBrain.turret(turret({ frame = false, relay = false })), "Wait")
	equal(EnemyBrain.turret(turret({ hasTurn = false, relay = false })), "Wait")
end)

TestKit.finish()
