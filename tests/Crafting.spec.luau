--!strict
local Crafting = require("../src/shared/Logic/Crafting")
local MechaParts = require("../src/shared/Data/MechaParts")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local ID = "launcher_rocket_shrike"

test("a part goes from locked to expensive to craftable to owned", function()
	local profile = ProfileSchema.new()
	local part = MechaParts[ID]
	equal(Crafting.cost(part), 3000)
	profile.credits = 5000
	equal(Crafting.status(ID, part, profile), "Locked")
	profile.blueprints[ID] = true
	profile.credits = 2999
	equal(Crafting.status(ID, part, profile), "Expensive")
	profile.credits = 3000
	equal(Crafting.status(ID, part, profile), "Craftable")
	profile.parts[ID] = true
	equal(Crafting.status(ID, part, profile), "Owned")
end)

test("every starter part is owned and free", function()
	local profile = ProfileSchema.new()
	for _, partId in ProfileSchema.STARTER_SLOTS do
		equal(Crafting.status(partId, MechaParts[partId], profile), "Owned", partId)
		equal(Crafting.cost(MechaParts[partId]), 0, partId)
	end
end)

test("a chassis brings the parts of its kit the Operator lacks", function()
	local profile = ProfileSchema.new()
	local id = "chassis_heavy_vardek"
	local parts, blueprints = Crafting.grants(id, MechaParts[id], profile)
	table.sort(parts)
	table.sort(blueprints)
	equal(table.concat(parts, " "), "chassis_heavy_vardek minigun_heavy_vardek sh_pulse_cannon tac_energy_shield")
	equal(table.concat(blueprints, " "), "minigun_heavy_vardek sh_pulse_cannon tac_energy_shield")
	parts = Crafting.grants(ID, MechaParts[ID], profile)
	equal(table.concat(parts, " "), ID, "any other part comes alone")
end)

TestKit.finish()
