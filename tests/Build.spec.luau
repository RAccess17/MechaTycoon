--!strict
local Build = require("../src/shared/Logic/Build")
local MechaParts = require("../src/shared/Data/MechaParts")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function starterSlots(): Build.Slots
	return table.clone(ProfileSchema.STARTER_SLOTS) :: Build.Slots
end

local function ownAll(): { [string]: true }
	local owned: { [string]: true } = {}
	for partId in MechaParts do
		owned[partId] = true
	end
	return owned
end

test("starter build totals match the spec table (88 CR, weight 81)", function()
	local totals = Build.totals(starterSlots(), MechaParts)
	equal(totals.cr, 88, "cr")
	equal(totals.weight, 81, "weight")
end)

test("starter build is legal with the starter profile", function()
	local profile = ProfileSchema.new()
	equal(Build.validate(starterSlots(), profile.parts, MechaParts), nil)
end)

test("empty slot is rejected", function()
	local slots = starterSlots()
	slots.Shoulder = nil
	equal(Build.validate(slots, ownAll(), MechaParts), "empty slot: Shoulder")
end)

test("unknown part is rejected", function()
	local slots = starterSlots()
	slots.Weapon = "rifle_fake"
	equal(Build.validate(slots, ownAll(), MechaParts), "unknown part: rifle_fake")
end)

test("part in the wrong slot is rejected", function()
	local slots = starterSlots()
	slots.Weapon = "tac_repulsor"
	equal(Build.validate(slots, ownAll(), MechaParts), "tac_repulsor does not fit slot Weapon")
end)

test("unfabricated part is rejected", function()
	local owned = ownAll()
	owned.sh_microrockets = nil
	equal(Build.validate(starterSlots(), owned, MechaParts), "part not fabricated: sh_microrockets")
end)

test("extra unknown slot is rejected", function()
	local slots = starterSlots()
	slots.Jetpack = "chassis_medium_osric"
	equal(Build.validate(slots, ownAll(), MechaParts), "unknown slot: Jetpack")
end)

test("Tactical outside the chassis catalog is rejected", function()
	local parts = table.clone(MechaParts)
	parts.tac_cloak = {
		slot = "Tactical",
		displayName = "Camuflaje óptico",
		cr = 10,
		weight = 6,
		model = "MechaParts/Tactical/tac_cloak",
	}
	local slots = starterSlots()
	slots.Tactical = "tac_cloak"
	local owned = ownAll()
	owned.tac_cloak = true
	equal(Build.validate(slots, owned, parts), "tac_cloak is not in the chassis_medium_osric catalog")
end)

test("Reactor Capacity over 100 is rejected", function()
	local parts = table.clone(MechaParts)
	parts.rifle_heavy_test = {
		slot = "Weapon",
		displayName = "Prueba",
		cr = 30, -- 88 - 14 + 30 = 104
		weight = 12,
		model = "MechaParts/Weapon/rifle_heavy_test",
	}
	local slots = starterSlots()
	slots.Weapon = "rifle_heavy_test"
	local owned = ownAll()
	owned.rifle_heavy_test = true
	equal(Build.validate(slots, owned, parts), "Reactor Capacity 104 over 100")
end)

TestKit.finish()
