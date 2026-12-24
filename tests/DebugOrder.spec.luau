--!strict
local BotBrain = require("../src/shared/Logic/BotBrain")
local DebugOrder = require("../src/shared/Logic/DebugOrder")
local MechaParts = require("../src/shared/Data/MechaParts")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function read(text: string): DebugOrder.Order
	local order, problem = DebugOrder.parse(text)
	return assert(order, problem)
end

test("the command alone goes in", function()
	equal(read("/debug").verb, "Enter")
	equal(read("").verb, "Enter")
end)

test("words come in any order and numbers by their place", function()
	local order = read("/debug dron 4 60 ataca")
	equal(order.verb, "Drone")
	equal(order.numbers[1], 4)
	equal(order.numbers[2], 60)
	equal(order.manner, "Attack")
	order = read("dron ataca 4 60")
	equal(order.numbers[2], 60)
	order = read("BOT Pesado 2 combate")
	equal(order.chassis, "chassis_heavy_vardek")
	equal(order.mode, "Fight")
	equal(order.numbers[1], 2)
end)

test("the same word means what its order needs", function()
	equal(read("dron quieto").manner, "Idle")
	equal(read("dron quieto").mode, nil)
	equal(read("modo quieto").mode, "Still")
end)

test("yes, no and whom", function()
	equal(read("invulnerable").on, true)
	equal(read("invulnerable no bots").on, false)
	equal(read("invulnerable no bots").what, "Bots")
	equal(read("limpiar").what, "All")
	equal(read("limpiar enemigos").what, "Enemies")
	equal(read("ir -200 150.5").numbers[1], -200)
end)

test("what it does not understand it says", function()
	for _, text in { "baile", "dron ataca mucho", "ir 5", "vida", "modo", "equipo", "vida nan" } do
		local order, problem = DebugOrder.parse(text)
		equal(order, nil, text)
		equal(type(problem), "string", text)
	end
end)

test("every part and mode it names is a real one", function()
	for _, name in { "ligero", "medio", "pesado" } do
		equal(MechaParts[read(`equipo {name}`).chassis :: string] ~= nil, true, name)
	end
	for _, name in { "rifle", "escopeta", "minigun", "lanzacohetes", "micro", "pulso", "mortero" } do
		for slot, id in read(`equipo {name}`).parts do
			equal(MechaParts[id] ~= nil and MechaParts[id].slot == slot, true, name)
		end
	end
	for _, name in { "quieto", "lado", "dispara", "guardia", "golpea", "combate" } do
		equal(table.find(BotBrain.MODES, read(`modo {name}`).mode :: any) ~= nil, true, name)
	end
end)

test("a line is centered on whoever asks", function()
	equal(DebugOrder.across(1, 1), 0)
	equal(DebugOrder.across(1, 4) + DebugOrder.across(4, 4), 0)
end)

TestKit.finish()
