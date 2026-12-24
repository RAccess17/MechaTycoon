--!strict
local Abilities = require("../src/shared/Data/Abilities")
local Ability = require("../src/shared/Logic/Ability")
local Fairness = require("../src/shared/Logic/Fairness")
local Guided = require("../src/shared/Data/Guided")
local MechaParts = require("../src/shared/Data/MechaParts")
local TestKit = require("./TestKit")
local WeaponPoses = require("../src/shared/Data/WeaponPoses")

local test, equal = TestKit.test, TestKit.equal

local DT = 1 / 60
local REPULSOR, PULSE = Abilities.tac_repulsor, Abilities.sh_pulse_cannon

local function near(actual: number, expected: number, margin: number, label: string)
	equal(math.abs(actual - expected) <= margin, true, `{label}: {actual} should be about {expected}`)
end

test("every Tactical and Shoulder part does something, and only those", function()
	for partId, part in MechaParts do
		local has = part.slot == "Tactical" or part.slot == "Shoulder"
		equal(Abilities[partId] ~= nil, has, partId)
	end
end)

test("an ability without charge acts on the press, then waits its cooldown", function()
	local state, acted = Ability.step({ cooldown = 0, charge = 0 }, REPULSOR, true, false, DT)
	equal(acted, true, "acts")
	local uses, seconds = 0, 0
	while uses == 0 do
		state, acted = Ability.step(state, REPULSOR, true, false, DT)
		seconds += DT
		uses += if acted then 1 else 0
	end
	near(seconds, REPULSOR.cooldown, 2 * DT, "seconds between two uses")
end)

test("a charged ability acts once, after its charge, without holding", function()
	local state, acted = Ability.step({ cooldown = 0, charge = 0 }, PULSE, true, false, DT)
	equal(acted, false, "not on the press")
	local seconds = 0
	while not acted do
		state, acted = Ability.step(state, PULSE, false, false, DT)
		seconds += DT
	end
	near(seconds, PULSE.charge, 2 * DT, "seconds of charge")
	equal(state.cooldown, PULSE.cooldown)
	equal(state.charge, 0)
end)

test("a Shoulder weapon is up before its charge ends and folds back after", function()
	for id, ability in Abilities do
		if string.sub(id, 1, 3) ~= "sh_" then
			continue
		end
		local out, seconds = 0, 0
		while out < 1 do
			out = Ability.unfold(out, true, ability, DT)
			seconds += DT
		end
		equal(seconds <= ability.charge, true, `{id} is still turning as it fires`)
		while out > 0 do
			out = Ability.unfold(out, false, ability, DT)
			seconds += DT
		end
		equal(seconds < ability.cooldown, true)
	end
end)

test("the Mortar's lights tell the shells left, then the recharge", function()
	local salvo = assert(Abilities.sh_mortar.salvo)
	local function lit(since: number, readiness: number): number
		return Ability.lamps(3, salvo.count, salvo.interval, since, readiness)
	end
	equal(lit(math.huge, 1), 3, "ready")
	equal(lit(0, 0), 2, "the first one leaves")
	equal(lit(salvo.interval, 0.04), 1)
	equal(lit(salvo.interval * 2, 0.08), 0)
	equal(lit(5, 0.4), 1)
	equal(lit(9, 0.7), 2)
end)

test("shutting down loses the charge", function()
	local state = Ability.step({ cooldown = 0, charge = 0 }, PULSE, true, false, DT)
	local acted
	state, acted = Ability.step(state, PULSE, false, true, DT)
	equal(acted, false)
	equal(state.charge, 0)
	state, acted = Ability.step(state, PULSE, false, false, 10)
	equal(acted, false, "nothing left to fire")
end)

test("the arm or launcher is up before it acts late, and away before the weapon is ready", function()
	for partId, ability in Abilities do
		if ability.cloak then
			continue -- its arm never rises
		end
		if ability.charge > 0 then
			equal(ability.charge >= Ability.RAISE_TIME, true, `{partId} acts once it is out`)
		end
		equal(ability.hold > 0, true, partId)
		local salvo = ability.salvo
		if salvo then
			equal(ability.hold >= (salvo.count - 1) * salvo.interval, true, `{partId} stays out for its salvo`)
		end
		local repulse = ability.repulse
		if repulse then
			equal(ability.hold, repulse.window, partId)
		end
	end
	equal(Ability.LOWER_TIME <= WeaponPoses.READY_TIME, true, "away in time")
	local reach = 0
	for _ = 1, 60 do
		reach = Ability.reach(reach, true, DT)
	end
	equal(reach, 1)
	equal(Ability.reach(1, false, Ability.LOWER_TIME), 0)
end)

test("a shove covers its distance", function()
	for _, shove in { { 20, 0.4 }, { 10, 0.35 } } do
		local distance, time = shove[1], shove[2]
		local left, moved = time, 0
		while left > 0 do
			moved += Ability.shoveSpeed(distance, time, left) * DT
			left -= DT
		end
		near(moved, distance, distance * 0.06, "studs")
	end
	equal(Ability.shoveSpeed(20, 0.4, 0), 0)
	equal(Ability.shoveSpeed(20, 0, 1), 0)
end)

test("the angle off the aim", function()
	near(Ability.angleOff(0, 0, -1, 0, 0, -10), 0, 1e-6, "ahead")
	near(Ability.angleOff(0, 0, -1, 5, 0, -5), math.rad(45), 1e-6, "45 degrees")
	near(Ability.angleOff(0, 0, -1, 0, 0, 3), math.pi, 1e-6, "behind")
end)

test("a salvo fans out evenly and a single shot goes straight", function()
	local yaw, pitch = Ability.fan(1, 1, 5)
	equal(yaw, 0)
	equal(pitch, 0)
	local sumYaw, sumPitch = 0, 0
	for index = 1, 6 do
		yaw, pitch = Ability.fan(index, 6, 5)
		near(math.sqrt(yaw * yaw + pitch * pitch), math.rad(5), 1e-9, "off the aim")
		sumYaw += yaw
		sumPitch += pitch
	end
	near(sumYaw, 0, 1e-9, "yaw balance")
	near(sumPitch, 0, 1e-9, "pitch balance")
end)

test("a lock fills in its time and falls faster than it filled", function()
	local lock = Guided.LOCK
	local progress, seconds = 0, 0
	while progress < 1 do
		progress = Ability.lockStep(progress, 0, true, lock, DT)
		seconds += DT
	end
	near(seconds, lock.time, 2 * DT, "seconds to lock")
	near(Ability.lockStep(0.9, 0, false, lock, lock.decay / 2), 0.4, 1e-9, "a partial one empties")
	equal(lock.decay < lock.time, true)
end)

test("a full lock stays on for a while with the aim off the target, then is lost at once", function()
	local lock = Guided.LOCK
	local progress, kept = Ability.lockStep(0.999, 0, true, lock, DT)
	equal(progress, 1)
	equal(kept, lock.keep)
	local seconds = 0
	while progress >= 1 do
		progress, kept = Ability.lockStep(progress, kept, false, lock, DT)
		seconds += DT
	end
	near(seconds, lock.keep, 2 * DT, "seconds kept")
	equal(progress, 0)
	equal(kept, 0)
	-- A flick right after the press still guides the salvo, which leaves a charge later.
	equal(lock.keep > Guided.CHARGE, true)
	local _, again = Ability.lockStep(1, 0.2, true, lock, DT)
	equal(again, lock.keep, "looking back renews it")
end)

-- Flies one guided rocket at a still target `distance` studs ahead, launched `degrees` to its side.
-- Returns how close it got, the angle it came in at and how far aside it went.
local function flyArc(distance: number, degrees: number): (number, number, number)
	local shot = Guided.PROJECTILE
	local speed, off = shot.rocket.speed, math.rad(degrees)
	local limit = Ability.arcLimit(off, distance, speed, shot.turn :: number, shot.turnMax :: number)
	local x, z, dx, dz = 0, 0, math.sin(off), math.cos(off)
	local closest, angle, aside, flown = math.huge, 0, 0, 0
	while flown < shot.range do
		local tx, tz = -x, distance - z
		local left = math.sqrt(tx * tx + tz * tz)
		if left < closest then
			closest, angle = left, math.deg(math.atan2(-dx, dz))
		end
		if left <= shot.rocket.radius / 2 then
			break
		end
		local now = Ability.angleOff(dx, 0, dz, tx, 0, tz)
		local turn = Ability.arcTurn(now, left, speed, limit) * DT
		dx, _, dz = Fairness.steer(dx, 0, dz, tx / left, 0, tz / left, turn)
		x += dx * speed * DT
		z += dz * speed * DT
		flown += speed * DT
		aside = math.max(aside, x)
	end
	return closest, angle, aside
end

test("a guided rocket arrives from the side it was launched to", function()
	local repulse = Abilities.tac_repulsor.repulse
	assert(repulse, "a wave")
	for _, distance in { 60, 100, 160 } do
		for _, degrees in { 0, 5, 30, 50, 70 } do
			local closest, angle = flyArc(distance, degrees)
			equal(closest <= Guided.PROJECTILE.rocket.radius, true, `{degrees} degrees at {distance} studs: {closest}`)
			equal(math.abs(angle - degrees) <= 12, true, `{degrees} degrees at {distance} studs came in at {angle}`)
		end
	end
	-- Around a Repulsor that faces the shooter, and over the 30-stud cover of the arenas.
	local _, angle, aside = flyArc(100, 70)
	equal(angle > math.deg(repulse.angle), true, "outside the wave's cone")
	equal(aside > 30, true, `{aside} studs aside`)
end)

local COUNT, INTERVAL = 6, 0.07
-- Rockets of a guided salvo that hit a Frame dashing across their way with the first one `lead` seconds off.
local function hitsAgainstDash(lead: number): number
	local shot = Guided.PROJECTILE
	local speed = shot.rocket.speed
	local hits = 0
	for index = 1, COUNT do
		local x, z, dx, dz = 0, -(index - 1) * INTERVAL * speed, 0, 1
		local tx, tz = 0, 100
		local limit = shot.turn :: number
		local moved = 0
		for _ = 1, 180 do
			-- The dash starts as the first rocket, not this one, gets `lead` seconds away.
			local first = z + (index - 1) * INTERVAL * speed
			local dashing = 100 - first <= lead * speed and moved < 24
			if dashing then
				tx += 90 * DT
				moved += 90 * DT
			end
			local ex, ez = tx - x, tz - z
			local left = math.sqrt(ex * ex + ez * ez)
			if left <= shot.rocket.radius then
				hits += 1
				break
			end
			if dashing then
				limit = Ability.shaken(limit, left, shot)
			end
			local off = Ability.angleOff(dx, 0, dz, ex, 0, ez)
			dx, _, dz =
				Fairness.steer(dx, 0, dz, ex / left, 0, ez / left, Ability.arcTurn(off, left, speed, limit) * DT)
			x += dx * speed * DT
			z += dz * speed * DT
		end
	end
	return hits
end

test("a dash just before the impact shakes the salvo off, an early one does not", function()
	equal(hitsAgainstDash(0.15) <= 1, true, `{hitsAgainstDash(0.15)} hits`)
	equal(hitsAgainstDash(0.7) >= 5, true, `{hitsAgainstDash(0.7)} hits`)
end)

test("no ability keeps its pilot waiting over 12 seconds", function()
	for partId, ability in Abilities :: { [string]: Abilities.Ability } do
		equal(ability.cooldown > 0 and ability.cooldown <= 12, true, partId)
	end
end)

test("the camouflage rises, lasts and is over before it can be used again", function()
	local ability = Abilities.tac_cloak
	local cloak = assert(ability.cloak)
	equal(cloak.rise + cloak.time < ability.cooldown, true)
	equal(ability.hold, 0, "the weapon stays in hand")
end)

TestKit.finish()
