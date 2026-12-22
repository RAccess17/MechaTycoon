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

test("starter build totals match the spec table (90 CR, weight 69)", function()
	local totals = Build.totals(starterSlots(), MechaParts)
	equal(totals.cr, 90, "cr")
	equal(totals.weight, 69, "weight")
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

test("the System slot may stay empty, but not hold anything else", function()
	local slots = starterSlots()
	slots.System = nil
	equal(Build.validate(slots, ownAll(), MechaParts), nil)
	slots.System = "tac_repulsor"
	equal(Build.validate(slots, ownAll(), MechaParts), "tac_repulsor does not fit slot System")
	local owned = ownAll()
	owned.sys_turbo = nil
	slots.System = "sys_turbo"
	equal(Build.validate(slots, owned, MechaParts), "part not fabricated: sys_turbo")
end)

test("the most expensive part of every slot goes over the Reactor", function()
	local slots: Build.Slots = {}
	for partId, part in MechaParts do
		local best = slots[part.slot]
		if best == nil or part.cr > MechaParts[best].cr then
			slots[part.slot] = partId
		end
	end
	equal(Build.totals(slots, MechaParts).cr > 100, true)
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

test("Weapon outside the chassis catalog is rejected", function()
	local parts = table.clone(MechaParts)
	parts.shotgun_test = {
		slot = "Weapon",
		displayName = "Prueba",
		cr = 14,
		weight = 12,
		model = "MechaParts/Weapon/shotgun_test",
	}
	local slots = starterSlots()
	slots.Weapon = "shotgun_test"
	local owned = ownAll()
	owned.shotgun_test = true
	equal(Build.validate(slots, owned, parts), "shotgun_test is not in the chassis_medium_osric catalog")
end)

-- The "Inválida" build of docs/mechas-y-partes.md.
test("Reactor Capacity over 100 is rejected", function()
	local slots = starterSlots()
	slots.Weapon = "launcher_rocket_shrike"
	slots.Shoulder = "sh_pulse_cannon"
	slots.System = "sys_turbo"
	equal(Build.validate(slots, ownAll(), MechaParts), "Reactor Capacity 104 over 100")
end)

test("every chassis deploys with its kit", function()
	for id, part in MechaParts do
		if part.slot == "Chassis" then
			local slots = Build.mount(starterSlots(), id, MechaParts)
			equal(Build.validate(slots, ownAll(), MechaParts), nil, id)
		end
	end
end)

test("mounting a chassis changes only what it cannot carry, and back", function()
	local heavy = Build.mount(starterSlots(), "chassis_heavy_vardek", MechaParts)
	equal(heavy.Weapon, "minigun_heavy_vardek")
	equal(heavy.Tactical, "tac_energy_shield")
	equal(heavy.Shoulder, "sh_pulse_cannon")
	equal(heavy.System, "sys_supercapacitors")
	local medium = Build.mount(heavy, "chassis_medium_osric", MechaParts)
	equal(medium.Weapon, "rifle_assault_kestrel")
	equal(medium.Shoulder, "sh_pulse_cannon", "it fits: kept")
end)

test("a chassis whose kit leaves no Reactor for the System drops it", function()
	local parts = table.clone(MechaParts)
	parts.sys_big_test = table.clone(MechaParts.sys_turbo)
	parts.sys_big_test.cr = 20
	local slots = starterSlots()
	slots.System = "sys_big_test"
	equal(Build.mount(slots, "chassis_heavy_vardek", parts).System, nil)
end)

TestKit.finish()
