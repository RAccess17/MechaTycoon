--!strict
local HitZones = require("../src/shared/Data/HitZones")
local MechaParts = require("../src/shared/Data/MechaParts")
local TestKit = require("./TestKit")
local Weapon = require("../src/shared/Logic/Weapon")
local Weapons = require("../src/shared/Data/Weapons")

local test, equal = TestKit.test, TestKit.equal

local rifle = Weapons.rifle_assault_kestrel
local DT = 1 / 60

local function full(): Weapon.State
	return { ammo = rifle.magazine, cooldown = 0, reload = 0 }
end

-- Holds the trigger for `seconds` of 60 Hz steps; returns the shot count and final state.
local function hold(state: Weapon.State, seconds: number): (number, Weapon.State)
	local shots = 0
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		local fired
		state, fired = Weapon.step(state, rifle, true, false, DT)
		if fired then
			shots += 1
		end
	end
	return shots, state
end

test("every weapon part has stats", function()
	for id, part in MechaParts do
		if part.slot == "Weapon" then
			equal(Weapons[id] ~= nil, true, id)
		end
	end
end)

test("Rifle fires exactly 10 shots per second at 60 Hz", function()
	local shots = hold(full(), 1)
	equal(shots, 10)
	shots = hold(full(), 3)
	equal(shots, 30)
end)

test("empty magazine reloads on its own in 2 s", function()
	local shots, state = hold(full(), 4)
	equal(shots, 40)
	equal(state.ammo, 0)
	equal(state.reload > 0, true)
	-- The 40th shot left at 3.9 s, so the reload runs until 5.9 s.
	local more
	more, state = hold(state, 1.85)
	equal(more, 0, "no shots while reloading")
	more = hold(state, 0.1)
	equal(more, 1, "fires again once the reload ends")
end)

test("reload key reloads a partial magazine, not a full one", function()
	local _, state = hold(full(), 0.5)
	local after = Weapon.step(state, rifle, false, true, DT)
	equal(after.reload, rifle.reloadTime)
	local fullAfter = Weapon.step(full(), rifle, false, true, DT)
	equal(fullAfter.reload, 0)
end)

test("releasing the trigger does not let the next shot come early", function()
	local state = full()
	local fired
	state, fired = Weapon.step(state, rifle, true, false, DT)
	equal(fired, true)
	local early = 0
	for _ = 1, 5 do
		state, fired = Weapon.step(state, rifle, true, false, DT)
		if fired then
			early += 1
		end
	end
	equal(early, 0)
end)

test("damage falls off from 120 to 300 studs, nothing past 300", function()
	equal(Weapon.damageAt(rifle, 50, 1), 60)
	equal(Weapon.damageAt(rifle, 120, 1), 60)
	equal(Weapon.damageAt(rifle, 210, 1), 48)
	equal(Weapon.damageAt(rifle, 300, 1), 36)
	equal(Weapon.damageAt(rifle, 301, 1), 0)
end)

test("zone multipliers apply", function()
	equal(Weapon.damageAt(rifle, 10, HitZones.MULTIPLIER.Cockpit), 75)
	equal(Weapon.damageAt(rifle, 10, HitZones.MULTIPLIER.Core), 90)
	equal(Weapon.damageAt(rifle, 10, HitZones.MULTIPLIER.Legs), 48)
end)

test("PvP TTK against a Medium's front torso is between 7 and 9 s", function()
	local integrity = MechaParts.chassis_medium_osric.integrity :: number
	local ttk = Weapon.timeToDestroy(rifle, integrity, HitZones.MULTIPLIER.Front)
	equal(ttk >= 7 and ttk <= 9, true, `TTK {ttk}`)
end)

test("spread is deterministic and stays inside the cone", function()
	local limit = math.rad(rifle.spread) + 1e-9
	for shot = 0, 500 do
		local yaw, pitch = Weapon.spreadOffset(shot, rifle.spread)
		local yaw2, pitch2 = Weapon.spreadOffset(shot, rifle.spread)
		equal(yaw, yaw2)
		equal(pitch, pitch2)
		equal(math.sqrt(yaw * yaw + pitch * pitch) <= limit, true, `shot {shot}`)
	end
end)

test("every chassis layout has the six zones once", function()
	for class, boxes in HitZones.LAYOUT do
		local seen = {}
		for _, box in boxes do
			equal(seen[box.zone], nil, `{class} {box.zone} twice`)
			seen[box.zone] = true
		end
		for _, zone in HitZones.ZONES do
			equal(seen[zone], true, `{class} missing {zone}`)
		end
	end
end)

TestKit.finish()
