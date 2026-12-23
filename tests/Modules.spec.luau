--!strict
local ModuleData = require("../src/shared/Data/Modules")
local Modules = require("../src/shared/Logic/Modules")
local Systems = require("../src/shared/Data/Systems")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function round(value: number): number
	return math.floor(value * 1000 + 0.5) / 1000
end

test("without Modules a Frame is as its System leaves it", function()
	local effects = Modules.effects(Systems.of("sys_turbo"), {})
	equal(effects.dashCharges, 1)
	equal(effects.hull, 1)
	equal(effects.magazine, 1)
	equal(effects.weakSpot, 1)
end)

test("two of a kind stack: bonuses add, reductions multiply", function()
	local effects = Modules.effects(Systems.NONE, { "armor", "armor", "reload", "reload", "dash", "relay" })
	equal(round(effects.hull), 1.3)
	equal(round(effects.reload), 0.64)
	equal(effects.dashCharges, 1)
	equal(round(effects.relay), 0.7)
end)

test("the text is read back, without what does not exist nor more than the most", function()
	local ids = Modules.parse("armor,hack,dash")
	equal(Modules.encode(ids), "armor,dash")
	equal(#Modules.parse("dash,dash,dash,dash,dash,dash,dash"), ModuleData.MAX)
	equal(#Modules.parse(nil), 0)
	equal(#Modules.parse(""), 0)
end)

test("the shield never comes back at once", function()
	local many = Modules.effects(Systems.NONE, { "response", "response", "response" })
	equal(Modules.shieldDelay(5, many), 1)
	equal(Modules.shieldDelay(5, Modules.effects(Systems.NONE, { "response" })), 3)
end)

test("three different ones are offered, the salvo only to a Shoulder that launches something", function()
	local at = 0
	local function roll(): number
		at = (at + 0.37) % 1
		return at
	end
	for _ = 1, 200 do
		local options = Modules.offer(false, roll)
		equal(#options, 3)
		equal(options[1] ~= options[2] and options[2] ~= options[3] and options[1] ~= options[3], true)
		equal(table.find(options, "salvo"), nil)
	end
	local seen = false
	for _ = 1, 200 do
		seen = seen or table.find(Modules.offer(true, roll), "salvo") ~= nil
	end
	equal(seen, true)
end)

TestKit.finish()
