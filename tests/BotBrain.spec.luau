--!strict
local BotBrain = require("../src/shared/Logic/BotBrain")
local Bots = require("../src/shared/Data/Bots")
local MeleeData = require("../src/shared/Data/Melee")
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

local BEST = #Bots.SKILL

local function half(): number
	return 0.5
end

local function idle(hands: BotBrain.Hands): boolean
	return hands.moveX == 0
		and hands.moveY == 0
		and not (hands.run or hands.dash or hands.fire or hands.tactical or hands.shoulder or hands.melee)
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
		local memory = BotBrain.new()
		memory.shoulderIn = 0
		return BotBrain.think("Fight", memory, sense(over), 0.1, half, BEST)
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
	for level, skill in Bots.SKILL do
		equal(BotBrain.hitChance(0, false, level), skill.from)
		equal(math.abs(BotBrain.hitChance(10, false, level) - skill.to) < 1e-9, true)
		equal(math.abs(BotBrain.hitChance(10, true, level) - skill.to * Bots.HIT.dashing) < 1e-9, true)
	end
	equal(BotBrain.hitChance(10, false), BotBrain.hitChance(10, false, 1), "a test bot is the easiest")
end)

test("a bot with an energy shield raises it at a projectile, keeps it a while and holds its fire", function()
	local memory = BotBrain.new()
	local hands = BotBrain.think("Fight", memory, sense({ guard = true }), 0.1, half)
	equal(hands.tactical, false, "nothing coming")
	hands = BotBrain.think("Fight", memory, sense({ guard = true, incoming = true }), 0.1, half, BEST)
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

test("a shot that misses passes beside its rival from any distance", function()
	for _, distance in { 15, 30, 70, 120, 300 } do
		for _, spread in { 0, 0.6, 5 } do
			local off = BotBrain.missAngle(distance, spread, 0)
			-- Even the pellet nearest to it clears half a Frame's width.
			local aside = distance * math.tan(math.min(off - math.rad(spread), 1.4))
			equal(aside > 10, true, `{aside} studs aside at {distance}`)
		end
	end
end)

test("a fighting bot fires in bursts, longer the better it is", function()
	local function share(level: number): number
		local memory, fired = BotBrain.new(), 0
		for _ = 1, 600 do
			fired += if BotBrain.think("Fight", memory, sense(), 0.1, half, level).fire then 1 else 0
		end
		return fired / 600
	end
	local last = 0
	for level = 1, BEST do
		local now = share(level)
		equal(now > last and now < 1, true, `level {level} fires {now} of the time`)
		last = now
	end
end)

test("it misses some of what comes at it, and decides once for each", function()
	local memory = BotBrain.new()
	local function late(): number
		return 0.99
	end
	for _ = 1, 5 do
		equal(BotBrain.think("Fight", memory, sense({ incoming = true }), 0.1, late, 1).tactical, false)
	end
	BotBrain.think("Fight", memory, sense(), 0.1, late, 1)
	equal(
		BotBrain.think("Fight", memory, sense({ incoming = true }), 0.1, function()
			return 0
		end, 1).tactical,
		true
	)
end)

test("its Shoulder waits at first and between uses", function()
	local memory, uses = BotBrain.new(), 0
	for index = 1, 600 do
		if BotBrain.think("Fight", memory, sense(), 0.1, half, 1).shoulder then
			uses += 1
			equal(index * 0.1 >= Bots.FIGHT.shoulderFirst - 0.11, true, "not at once")
		end
	end
	equal(uses >= 3 and uses <= 8, true, `{uses} in a minute`)
end)

-- Blows in a minute at a rival `distance` studs away.
local function blows(mode: BotBrain.Mode, level: number, over: { [string]: any }): (number, number)
	local memory = BotBrain.new()
	local count, last, shortest = 0, -math.huge, math.huge
	for index = 1, 600 do
		if BotBrain.think(mode, memory, sense(over), 0.1, half, level).melee then
			count += 1
			shortest = math.min(shortest, index * 0.1 - last)
			last = index * 0.1
		end
	end
	return count, shortest
end

test("a fighting bot strikes whoever stays close, more the better it is, and never without a rest", function()
	local close = { distance = 28, tacticalReady = false, shoulderReady = false }
	local last = 0
	for level, skill in Bots.SKILL do
		local count, shortest = blows("Fight", level, close)
		equal(count > last, true, `level {level}: {count} a minute`)
		equal(shortest >= skill.blow * (1 - Bots.FIGHT.blowVary), true, `level {level}: {shortest} s apart`)
		last = count
	end
end)

test("it strikes nobody out of its reach, off its aim, unseen or before its reaction, nor the Relay", function()
	for name, over in
		{
			far = { distance = Bots.FIGHT.blowReach + 1 },
			aside = { off = math.rad(40) },
			unseen = { visible = false },
			early = { reacted = false },
			relay = { object = true },
			cloaked = { cloaked = true },
		} :: { [string]: { [string]: any } }
	do
		local all: { [string]: any } = { distance = 28, tacticalReady = false, shoulderReady = false }
		for key, value in over do
			all[key] = value
		end
		equal((blows("Fight", BEST, all)), 0, name)
	end
end)

test("its reach is one the blow of every chassis covers", function()
	for class, blow in MeleeData.BLOWS do
		equal(Bots.FIGHT.blowReach <= blow.lunge + MeleeData.REACH, true, class)
	end
end)

test("a brawling bot walks up and strikes, and does nothing else", function()
	local hands = BotBrain.think("Brawl", BotBrain.new(), sense({ distance = 90 }), 0.1, half)
	equal(hands.moveY, 1)
	equal(hands.fire or hands.dash or hands.tactical or hands.shoulder or hands.melee, false)
	equal((blows("Brawl", 1, { distance = 20 })) >= 10, true)
end)

TestKit.finish()
