--!strict
local Build = require("../src/shared/Logic/Build")
local Levels = require("../src/shared/Logic/Levels")
local MechaParts = require("../src/shared/Data/MechaParts")
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("a new profile is at the current version", function()
	equal(ProfileSchema.new().version, ProfileSchema.CURRENT_VERSION, "version")
end)

test("a new profile owns and equips the starter build", function()
	local profile = ProfileSchema.new()
	local loadout = profile.loadouts[profile.activeLoadout]
	equal(loadout.name, "Inicial", "loadout name")
	for slot, partId in ProfileSchema.STARTER_SLOTS do
		equal(loadout.slots[slot], partId, `slot {slot}`)
		equal(profile.parts[partId], true, `part {partId} fabricated`)
		equal(profile.blueprints[partId], true, `blueprint {partId}`)
	end
end)

test("a new profile starts with no resources and 3 free loadout slots", function()
	local profile = ProfileSchema.new()
	equal(profile.credits, 0, "credits")
	equal(profile.isotopes, 0, "isotopes")
	equal(profile.rank.xp, 0, "experience")
	equal(profile.loadoutSlots, 3, "loadout slots")
end)

test("each call returns an independent copy", function()
	local a, b = ProfileSchema.new(), ProfileSchema.new()
	a.credits = 500
	a.loadouts[1].slots.Weapon = "something_else"
	equal(b.credits, 0, "credits leaked")
	equal(b.loadouts[1].slots.Weapon, "rifle_assault_kestrel", "slots leaked")
	equal(ProfileSchema.STARTER_SLOTS.Weapon, "rifle_assault_kestrel", "starter slots mutated")
end)

test("migrate accepts a current profile unchanged", function()
	local data: any = ProfileSchema.new()
	local ok, reason = ProfileSchema.migrate(data)
	equal(ok, true, `ok ({reason})`)
	equal(data.version, ProfileSchema.CURRENT_VERSION, "version")
end)

test("migrate brings a v1 profile to today: no paid missions, threat I", function()
	local data: any = ProfileSchema.new()
	data.version = 1
	data.missions = nil
	data.threat = nil
	data.credits = 700
	equal((ProfileSchema.migrate(data)), true, "ok")
	equal(data.version, ProfileSchema.CURRENT_VERSION, "version")
	equal(data.missions, 0, "missions")
	equal(data.threat, 1, "threat")
	equal(data.credits, 700, "credits kept")
end)

test("migrate turns the legs of a v2 profile into a System", function()
	local data: any = ProfileSchema.new()
	data.version = 2
	for _, owned in { data.parts, data.blueprints } do
		owned.sys_supercapacitors = nil
		owned.legs_biped_osric = true
		owned.launcher_rocket_shrike = true
	end
	local slots = data.loadouts[1].slots
	slots.System = nil
	slots.Legs = "legs_biped_osric"
	data.loadouts[2] = { name = "Build 2", slots = table.clone(slots) }
	equal((ProfileSchema.migrate(data)), true, "ok")
	for _, loadout in data.loadouts do
		equal(loadout.slots.Legs, nil, "no legs")
		equal(loadout.slots.System, "sys_supercapacitors", "a System")
		equal(Build.validate(loadout.slots, data.parts, MechaParts), nil, "still deploys")
	end
	equal(data.parts.legs_biped_osric, nil, "legs gone")
	equal(data.parts.launcher_rocket_shrike, true, "the rest kept")
end)

test("migrate gives a v3 profile its options, keeping the sensitivity", function()
	local data: any = ProfileSchema.new()
	data.version = 3
	data.settings = { sensitivity = 1.4, fieldOfView = 80, autoFirePvE = false, hudDensity = "Reduced", controls = {} }
	equal((ProfileSchema.migrate(data)), true, "ok")
	equal(data.settings.sensitivity, 1.4, "sensitivity")
	equal(data.settings.hudDensity, 2, "density")
	equal(data.settings.volume, 1, "volume")
end)

test("migrate gives a v4 profile the level its blueprints are worth", function()
	local data: any = ProfileSchema.new()
	data.version = 4
	data.pity = 3
	data.rank = { level = 1, xp = 0 }
	data.blueprints.launcher_rocket_shrike = true
	data.blueprints.chassis_light_kestrel = true
	data.blueprints.sys_turbo = true
	equal((ProfileSchema.migrate(data)), true, "ok")
	equal(data.pity, nil, "no pity")
	equal(Levels.at(data.rank.xp), 3, "up to the first one missing")
	equal(data.blueprints.sys_turbo, true, "the rest kept")
end)

test("migrate refuses a profile newer than the server", function()
	local ok, reason = ProfileSchema.migrate({ version = ProfileSchema.CURRENT_VERSION + 1 })
	equal(ok, false, "ok")
	equal(string.find(reason or "", "newer than this server", 1, true) ~= nil, true, "reason")
end)

test("migrate refuses missing or invalid versions", function()
	for _, bad in { {}, { version = 0 }, { version = 1.5 }, { version = "1" } } do
		local ok = ProfileSchema.migrate(bad :: any)
		equal(ok, false, `version {tostring(bad.version)}`)
	end
end)

TestKit.finish()
