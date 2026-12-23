--!strict
local BotBrain = require("../src/shared/Logic/BotBrain")
local Bots = require("../src/shared/Data/Bots")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function sense(over: { [string]: any }?): BotBrain.Sense
	local base: { [string]: any } = {
		clock = 0,
		distance = 100,
		visible = true,
		close = false,
		off = 0,
		reacted = true,
		tacticalReady = true,
		guard = false,
		guarding = false,
		cloak = false,
		cloaked = false,
		shoulderReady = true,
		shoulderLocks = true,
		lock = 1,
		incoming = false,
	}
	for key, value in over or {} do
		base[key] = value
	end
	return base :: any
end

local function half(): number
	return 0.5
end

local function idle(hands: BotBrain.Hands): boolean
	return hands.moveX == 0
		and hands.moveY == 0
		and not (hands.run or hands.dash or hands.fire or hands.tactical or hands.shoulder)
end

test("a still bot does nothing at all", function()
	equal(idle(BotBrain.think("Still", BotBrain.new(), sense(), 0.1, half)), true)
end)

test("a strafing bot walks as long to each side and does nothing else", function()
	local memory = BotBrain.new()
	local position, low, high = 0, 0, 0
	for i = 0, 1000 do
		local hands = BotBrain.think("Strafe", memory, sense({ clock = i * 0.01 }), 0.01, half)
		equal(hands.fire or hands.dash or hands.shoulder, false)
		position += hands.moveX * 0.01
		low, high = math.min(low, position), math.max(high, position)
	end
	equal(math.abs(high + low) < 0.05, true, `centered on its spot ({low} to {high})`)
	equal(math.abs(high - Bots.STRAFE_TIME / 2) < 0.05, true, "studs to a side")
end)

test("a shooting bot stands, and fires only at what it sees, aims at and has reacted to", function()
	local memory = BotBrain.new()
	local hands = BotBrain.think("Shoot", memory, sense(), 0.1, half)
	equal(hands.fire, true)
	equal(hands.moveX == 0 and hands.moveY == 0 and not hands.shoulder, true)
	for _, over in { { visible = false }, { reacted = false }, { off = 1 } } do
		equal(BotBrain.think("Shoot", memory, sense(over), 0.1, half).fire, false)
	end
	local none = sense()
	none.distance = nil
	equal(BotBrain.think("Shoot", memory, none, 0.1, half).fire, false, "no rival")
end)

test("a fighting bot keeps its distance", function()
	local function ahead(distance: number): number
		return BotBrain.think("Fight", BotBrain.new(), sense({ distance = distance }), 0.1, half).moveY
	end
	equal(ahead(Bots.FIGHT.near - 10), -1, "backs off")
	equal(ahead((Bots.FIGHT.near + Bots.FIGHT.far) / 2), 0, "strafes")
	equal(ahead(Bots.FIGHT.far + 10), 1, "closes in")
	local far = BotBrain.think("Fight", BotBrain.new(), sense({ distance = 300 }), 0.1, half)
	equal(far.run and not far.fire, true, "runs, and a running weapon is down")
end)

test("a fighting bot uses its abilities when they would work", function()
	local function hands(over: { [string]: any }): BotBrain.Hands
		return BotBrain.think("Fight", BotBrain.new(), sense(over), 0.1, half)
	end
	equal(hands({ lock = 0.9 }).shoulder, false, "waits for the full lock")
	equal(hands({ lock = 1 }).shoulder, true)
	equal(hands({ shoulderLocks = false, lock = 0 }).shoulder, true, "a cannon needs none")
	equal(hands({ distance = 100 }).tactical, false, "nobody close")
	equal(hands({ distance = 15 }).tactical, true)
	equal(hands({ incoming = true }).tactical, true, "a rocket to turn back")
	equal(hands({ incoming = true, reacted = false }).tactical, false, "not before its reaction")
end)

test("a fighting bot dashes now and then, never twice in a row", function()
	local memory = BotBrain.new()
	local dashes, last, shortest = 0, -math.huge, math.huge
	for i = 1, 600 do
		if BotBrain.think("Fight", memory, sense(), 0.1, half).dash then
			dashes += 1
			shortest = math.min(shortest, i * 0.1 - last)
			last = i * 0.1
		end
	end
	equal(dashes > 5, true, `{dashes} dashes in a minute`)
	equal(shortest >= Bots.FIGHT.dashMin - 0.01, true, `{shortest} s apart`)
end)

test("its aim settles on a rival and a dash shakes it off", function()
	equal(BotBrain.hitChance(0, false), Bots.HIT.from)
	equal(BotBrain.hitChance(10, false), Bots.HIT.to)
	equal(BotBrain.hitChance(10, true), Bots.HIT.to * Bots.HIT.dashing)
end)

test("a bot with an energy shield raises it at a projectile, keeps it a while and holds its fire", function()
	local memory = BotBrain.new()
	local hands = BotBrain.think("Fight", memory, sense({ guard = true }), 0.1, half)
	equal(hands.tactical, false, "nothing coming")
	hands = BotBrain.think("Fight", memory, sense({ guard = true, incoming = true }), 0.1, half)
	equal(hands.tactical and not hands.fire, true)
	local up = sense({ guard = true, guarding = true, tacticalReady = false })
	equal(BotBrain.think("Fight", memory, up, 0.1, half).tactical, true, "still up")
	equal(BotBrain.think("Fight", memory, up, Bots.FIGHT.guard, half).tactical, false, "down again")
end)

test("a guarding bot holds its Tactical whenever it can", function()
	local memory = BotBrain.new()
	equal(BotBrain.think("Guard", memory, sense(), 0.1, half).tactical, true)
	equal(BotBrain.think("Guard", memory, sense({ tacticalReady = false }), 0.1, half).tactical, false)
	equal(BotBrain.think("Guard", memory, sense({ tacticalReady = false, guarding = true }), 0.1, half).tactical, true)
end)

test("a bot camouflages itself at a distance, then circles without firing", function()
	local memory = BotBrain.new()
	local hands = BotBrain.think("Fight", memory, sense({ cloak = true, distance = 100 }), 0.1, half)
	equal(hands.tactical, true)
	hands = BotBrain.think("Fight", memory, sense({ cloak = true, cloaked = true, tacticalReady = false }), 0.1, half)
	equal(hands.run and hands.moveX ~= 0, true)
	equal(hands.fire or hands.shoulder, false)
end)

test("a bot with a shotgun closes in", function()
	local memory = BotBrain.new()
	equal(BotBrain.think("Fight", memory, sense({ distance = 80 }), 0.1, half).moveY, 0, "a rifle's distance")
	equal(BotBrain.think("Fight", memory, sense({ distance = 80, close = true }), 0.1, half).moveY, 1)
	equal(BotBrain.think("Fight", memory, sense({ distance = 10, close = true }), 0.1, half).moveY, -1)
end)

test("against the Relay a fighting bot keeps its abilities", function()
	local hands = BotBrain.think(
		"Fight",
		BotBrain.new(),
		sense({ object = true, tacticalReady = true, distance = 20 }),
		0.1,
		function()
			return 0.5
		end
	)
	equal(hands.fire, true)
	equal(hands.tactical, false)
	equal(hands.shoulder, false)
end)

TestKit.finish()
