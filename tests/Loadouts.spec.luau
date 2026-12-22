--!strict
local Loadouts = require("../src/shared/Logic/Loadouts")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local TestKit = require("./TestKit")
local Transaction = require("../src/shared/Logic/Transaction")

local test, equal = TestKit.test, TestKit.equal

local ZONES = { "Primario", "Luz" }

test("a new loadout is a copy of the active one that changes on its own", function()
	local profile = ProfileSchema.new()
	profile.loadouts[1].paint.Primario = 3
	equal(Loadouts.select(profile, 2), nil, "made")
	equal(profile.activeLoadout, 2)
	equal(profile.loadouts[2].slots.Weapon, "rifle_assault_kestrel")
	profile.loadouts[2].slots.Weapon = "launcher_rocket_shrike"
	Loadouts.paint(profile, "Primario", 5, ZONES, 12)
	equal(profile.loadouts[1].slots.Weapon, "rifle_assault_kestrel", "the first keeps its weapon")
	equal(profile.loadouts[1].paint.Primario, 3, "and its paint")
	equal(Loadouts.select(profile, 1), nil, "back")
	equal(profile.activeLoadout, 1)
	equal(#profile.loadouts, 2)
end)

test("only a loadout that exists, or the next with room, can be selected", function()
	local profile = ProfileSchema.new()
	for _, index in { 0, -1, 3, 1.5, 0 / 0, math.huge } do
		equal(Loadouts.select(profile, index) ~= nil, true, `index {index}`)
	end
	Loadouts.select(profile, 2)
	Loadouts.select(profile, 3)
	equal(Loadouts.select(profile, 4) ~= nil, true, "3 free slots only")
	equal(profile.activeLoadout, 3)
	equal(#profile.loadouts, 3)
end)

test("slots 4 to 6 are bought with Credits, one at a time", function()
	local profile = ProfileSchema.new()
	profile.credits = 45000
	local paid = {}
	while true do
		local cost = Loadouts.nextSlotCost(profile.loadoutSlots)
		if cost == nil then
			break
		end
		local ok = Transaction.apply(profile, { credits = -cost, loadoutSlots = profile.loadoutSlots + 1 })
		if not ok then
			break
		end
		table.insert(paid, cost)
	end
	equal(table.concat(paid, " "), "10000 30000")
	equal(profile.loadoutSlots, 5, "the 6th costs more than what is left")
	equal(profile.credits, 5000)
	equal(Loadouts.nextSlotCost(5), 80000)
	equal(Loadouts.nextSlotCost(6), nil)
	equal((Transaction.apply(profile, { loadoutSlots = 4 })), false, "slots never go away")
end)

test("paint takes a known zone and color; factory clears it", function()
	local profile = ProfileSchema.new()
	equal(Loadouts.paint(profile, "Luz", 12, ZONES, 12), nil)
	equal(profile.loadouts[1].paint.Luz, 12)
	for _, index in { 13, -1, 2.5, 0 / 0 } do
		equal(Loadouts.paint(profile, "Luz", index, ZONES, 12) ~= nil, true, `color {index}`)
	end
	equal(Loadouts.paint(profile, "Cristal", 1, ZONES, 12) ~= nil, true, "unknown zone")
	equal(profile.loadouts[1].paint.Luz, 12, "untouched")
	equal(Loadouts.paint(profile, "Luz", Loadouts.FACTORY, ZONES, 12), nil)
	equal(profile.loadouts[1].paint.Luz, nil)
end)

TestKit.finish()
