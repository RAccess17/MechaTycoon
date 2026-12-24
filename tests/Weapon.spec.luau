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

test("a reload waits while its pilot strikes a blow, and goes on where it was", function()
	local state: Weapon.State = { ammo = 0, cooldown = 0, reload = 1 }
	for _ = 1, 60 do
		state = Weapon.step(state, rifle, false, false, DT, true)
	end
	equal(state.reload, 1)
	equal(state.ammo, 0)
	for _ = 1, 61 do
		state = Weapon.step(state, rifle, false, false, DT, false)
	end
	equal(state.reload, 0)
	equal(state.ammo, rifle.magazine)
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

test("hitbox Part names map to their zone", function()
	equal(HitZones.zoneOf("Core"), "Core")
	equal(HitZones.zoneOf("ArmR_Superior"), "ArmR")
	equal(HitZones.zoneOf("ArmL_Inferior"), "ArmL")
	equal(HitZones.zoneOf("Arm"), nil)
	equal(HitZones.zoneOf("Visual"), nil)
	equal(HitZones.zoneOf("ArmR_A_B"), nil)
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

test("lowered: running, a run-dash and stabilization lower the weapon; a normal dash does not", function()
	equal(Weapon.lowered(true, false, 0), true, "running")
	equal(Weapon.lowered(false, true, 0), true, "run-dash")
	equal(Weapon.lowered(false, false, 0.3), true, "stabilizing")
	equal(Weapon.lowered(false, false, 0, true), true, "an ability acting")
	equal(Weapon.lowered(false, false, 0), false, "walking or a normal dash")
end)

test("aim in: held while lowered, then counts down to 0 before the weapon can fire", function()
	local aim = Weapon.aimIn(0, true, 0.3, 1 / 60)
	equal(aim, 0.3, "held while lowered")
	for _ = 1, 17 do
		aim = Weapon.aimIn(aim, false, 0.3, 1 / 60)
	end
	assert(aim > 0, "not yet aimed after 17 frames")
	aim = Weapon.aimIn(aim, false, 0.3, 1 / 60)
	equal(aim, 0, "aimed after 0.3 s (18 frames at 60 Hz)")
end)

local minigun = Weapons.minigun_heavy_vardek

-- Steps the minigun for `seconds`; returns the shots and the state.
local function turn(state: Weapon.State, held: boolean, seconds: number): (number, Weapon.State)
	local shots = 0
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		local fired
		state, fired = Weapon.step(state, minigun, held, false, DT)
		shots += if fired then 1 else 0
	end
	return shots, state
end

test("the minigun fires only once its barrels are at speed", function()
	local shots, state = turn({ ammo = 120, cooldown = 0, reload = 0 }, true, 0.65)
	equal(shots, 0, "winding up")
	shots, state = turn(state, true, 1.05)
	equal(shots >= 15 and shots <= 16, true, `15 a second after it, got {shots}`)
	-- A short pause costs only part of the wait.
	shots, state = turn(state, false, 0.3)
	equal(shots, 0, "let go")
	shots = turn(state, true, 0.25)
	equal(shots > 0, true, "back at speed sooner")
end)

test("the minigun's barrels stop while it reloads", function()
	local _, state = turn({ ammo = 1, cooldown = 0, reload = 0, spin = 1 }, true, 1.5)
	equal(state.ammo, 0)
	equal(state.spin, 0)
end)

test("minigun TTK against a Medium's front torso is between 7 and 9 s, in one magazine", function()
	local integrity = MechaParts.chassis_medium_osric.integrity :: number
	local ttk = Weapon.timeToDestroy(minigun, integrity, HitZones.MULTIPLIER.Front)
	equal(ttk >= 7 and ttk <= 9, true, `TTK {ttk}`)
	equal(math.ceil(integrity / minigun.damage) <= minigun.magazine, true)
end)

local shotgun = Weapons.shotgun_double_kestrel

test("shotgun TTK against a Medium's front torso up close is between 7 and 9 s", function()
	local integrity = MechaParts.chassis_medium_osric.integrity :: number
	local ttk = Weapon.timeToDestroy(shotgun, integrity, HitZones.MULTIPLIER.Front)
	equal(ttk >= 7 and ttk <= 9, true, `TTK {ttk}`)
end)

test("its pellets are the same everywhere, inside the cone and spread over it", function()
	local count = shotgun.pellets :: number
	local limit = math.rad(shotgun.spread) + 1e-9
	equal(Weapon.aimSpread(shotgun, shotgun.spread), 0, "the shot itself goes straight")
	for shot = 1, 50 do
		local x, y = 0, 0
		for index = 1, count do
			local yaw, pitch = Weapon.pelletOffset(shot, index, count, shotgun.spread)
			local yaw2 = Weapon.pelletOffset(shot, index, count, shotgun.spread)
			equal(yaw, yaw2)
			equal(math.sqrt(yaw * yaw + pitch * pitch) <= limit, true)
			x, y = x + yaw / count, y + pitch / count
		end
		equal(math.sqrt(x * x + y * y) < limit * 0.25, true, "centered on the aim")
	end
end)

test("at ease: a long hold with a full magazine lowers the weapon once, and again raises it", function()
	local ease, held = false, 0
	local function hold(seconds: number, down: boolean, isFull: boolean, busy: boolean)
		for _ = 1, math.floor(seconds / DT + 0.5) do
			ease, held = Weapon.ease(ease, held, down, isFull, busy, 2, DT)
		end
	end
	hold(1.9, true, true, false)
	equal(ease, false, "a short hold is nothing")
	hold(3, true, true, false)
	equal(ease, true, "and it does not flicker while held")
	hold(1, false, true, false)
	equal(ease, true, "it stays")
	hold(2.1, true, true, false)
	equal(ease, false)
	hold(0.1, false, true, false)
	hold(5, true, false, false)
	equal(ease, false, "with rounds to put back it is a reload")
	hold(0.1, false, true, false)
	hold(2.1, true, true, false)
	hold(DT, false, true, true)
	equal(ease, false, "the trigger brings it up")
end)

test("firing opens the cone up to its most, and a pause closes it", function()
	local state = full()
	for _ = 1, 60 * 3 do
		state = Weapon.step(state, rifle, true, false, DT)
	end
	equal(math.abs((state.bloom or 0) - rifle.bloom.most) < 1e-6, true, `{state.bloom}`)
	for _ = 1, 60 do
		state = Weapon.step(state, rifle, false, false, DT)
	end
	equal(state.bloom, 0)
end)

test("a first shot is as good as the weapon gets, and shots with the full wait between them stay so", function()
	local state, fired = Weapon.step(full(), rifle, true, false, DT)
	equal(fired, true)
	equal(state.bloom, rifle.bloom.step, "the ones after it pay for it")
	for _ = 1, 60 do
		state = Weapon.step(state, rifle, false, false, DT)
	end
	equal(state.bloom, 0)
end)

TestKit.finish()
