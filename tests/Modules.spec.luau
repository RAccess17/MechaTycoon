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
	local seen, all = {}, {}
	for id, module in ModuleData.LIST do
		equal(#module.code, 1, id)
		equal(seen[module.code], nil, `{id} has a letter of its own`)
		seen[module.code] = id
		table.insert(all, id)
		equal(Modules.parse(Modules.encode({ id }))[1], id)
	end
	equal(table.concat(Modules.parse("a?d"), ","), "armor,dash")
	equal(#Modules.parse(string.rep("d", ModuleData.MAX + 3)), ModuleData.MAX)
	equal(#Modules.encode(all) <= 50, true, "fits an attribute")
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

test("each threat offers what its pilots can carry", function()
	local total = {}
	for threat = 1, #ModuleData.WAVES do
		local offers = 1 -- on dropping in
		for wave = 1, 9 do
			offers += if Modules.offeredAfter(threat, wave) then 1 else 0
		end
		total[threat] = offers
	end
	equal(table.concat(total, ","), "5,7,10,10")
	for threat, offers in total do
		equal(Modules.most(threat), offers)
	end
	equal(Modules.offeredAfter(9, 9), true, "above the last, as the last")
end)

test("the eight that feed one another count how many are on", function()
	local effects = Modules.effects(Systems.NONE, { "chain", "chain", "ram", "service" })
	equal(effects.chain, 2)
	equal(effects.ram, 1)
	equal(effects.service, 1)
	equal(effects.discharge, 0)
end)

test("hits in a row add damage up to a cap, times how many are on", function()
	equal(Modules.pressure(0, 1), 1)
	equal(round(Modules.pressure(10, 1)), 1.3)
	equal(round(Modules.pressure(500, 1)), 1.6)
	equal(round(Modules.pressure(500, 2)), 2.2)
	equal(Modules.pressure(500, 0), 1)
end)

test("a dash adds damage for a while, only with the Module", function()
	equal(Modules.inertia(1, 1), 1.4)
	equal(round(Modules.inertia(1, 2)), 1.8)
	equal(Modules.inertia(2.1, 1), 1)
	equal(Modules.inertia(1, 0), 1)
end)

TestKit.finish()
