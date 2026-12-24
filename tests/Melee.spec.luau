--!strict
local Abilities = require("../src/shared/Data/Abilities")
local Locomotion = require("../src/shared/Data/Locomotion")
local Melee = require("../src/shared/Logic/Melee")
local MeleeData = require("../src/shared/Data/Melee")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal
local DT = 1 / 60

test("mashing the button gives one blow after another, each as long as the whole motion", function()
	for class, blow in MeleeData.BLOWS do
		local left = 0
		local at: { [string]: { number } } = { Begins = {}, Swings = {} }
		for index = 0, math.ceil(3 * Melee.length(blow) / DT) do
			local event
			left, event = Melee.step(left, blow, true, false, DT)
			if event then
				table.insert(at[event], index * DT)
			end
		end
		equal(#at.Swings >= 2, true, class)
		local function near(a: number, b: number, what: string)
			equal(math.abs(a - b) <= DT * 2, true, `{class} {what}: {a}, wanted {b}`)
		end
		near(at.Swings[1], blow.windup, "swings")
		near(at.Begins[2] - at.Begins[1], Melee.length(blow), "again")
	end
end)

test("a rival has time to see it coming, and whoever throws it stays open longer", function()
	for class, blow in MeleeData.BLOWS do
		equal(blow.windup >= 0.25, true, class)
		equal(blow.recover > blow.windup, true, class)
	end
end)

test("the fist strikes from the swing on and while it stays stretched, never in the wind-up", function()
	for class, blow in MeleeData.BLOWS do
		local length, out = Melee.length(blow), 0
		for index = 0, math.floor(length / DT) do
			local since = index * DT
			local active = Melee.active(length - since, blow)
			out += if active then DT else 0
			equal(active and since < blow.windup, false, class)
		end
		equal(out >= 0.24, true, `{class} is out {out} s`)
	end
end)

test("whoever dashed aside as it came is out of its reach when the dash ends", function()
	for class, blow in MeleeData.BLOWS do
		for _, ahead in { 24, 34 } do
			for _, early in { 0.02, 0.1 } do
				-- The shortest dash there is (Data/Locomotion), `early` seconds before the swing.
				-- Until then the fist passes them by (MeleeService); the lock is broken, only the hand follows.
				local aside, stays = 18, blow.swing + blow.recover * MeleeData.HOLD
				for part = 0.5, 1, 0.1 do
					local left = ahead - blow.lunge * part
					local turned = 0.5 * (MeleeData.WINDUP.turn * early + MeleeData.AFTER.turn * stays * part)
					local lx, lz = math.sin(turned), -math.cos(turned)
					equal(Melee.reaches(lx, lz, aside, 0, -left), false, `{class}, {ahead} ahead, {early} s before`)
				end
				equal(Melee.reaches(0, -1, 0, 0, blow.lunge - ahead), true, `{class}, {ahead}, standing still`)
			end
		end
	end
end)

test("the lock takes what is near the aim and close", function()
	equal(Melee.lockable(0, -1, 0, -40), 0)
	equal(Melee.lockable(0, -1, 0, -MeleeData.LOCK.range - 1), nil, "far")
	equal(Melee.lockable(0, -1, 30, -20), nil, "aside")
	local near, wide = Melee.lockable(0, -1, 2, -30), Melee.lockable(0, -1, 9, -30)
	equal(near ~= nil and wide ~= nil and near < wide, true)
end)

test("a Frame that shuts down never lands it", function()
	local blow = MeleeData.BLOWS.Medium
	local left = Melee.step(0, blow, true, false, DT)
	local after, event = Melee.step(left, blow, false, true, 1)
	equal(after, 0)
	equal(event, nil)
end)

test("a shove cuts it before it lands, and the recovery is still paid", function()
	local blow = MeleeData.BLOWS.Medium
	local cut = Melee.broken(Melee.length(blow) - 0.2, blow)
	equal(cut, blow.recover)
	local left = cut or 0
	while left > 0 do
		local event
		left, event = Melee.step(left, blow, false, false, DT)
		equal(event, nil)
	end
	equal(Melee.broken(blow.recover - 0.1, blow), nil, "already landed")
end)

test("it turns no faster than it may, the short way round", function()
	equal(Melee.turn(0, 1, 0.25), 0.25)
	equal(math.abs(Melee.turn(0, 0.1, 0.25) - 0.1) < 1e-9, true)
	equal(math.abs(Melee.turn(3, -3, 0.1) - 3.1) < 1e-9, true)
end)

test("it reaches what is close and ahead", function()
	equal(Melee.reaches(0, -1, 0, 0, -18), true)
	equal(Melee.reaches(0, -1, 0, 0, -MeleeData.REACH - 1), false, "far")
	equal(Melee.reaches(0, -1, 0, 0, 18), false, "behind")
	equal(Melee.reaches(0, -1, 18, 0, 0), false, "beside")
	equal(Melee.reaches(0, -1, 8, 0, -16), true, "a little aside")
	equal(Melee.reaches(0, -1, 12, 0, -10), false, "past its side")
	equal(Melee.reaches(0, -1, 12, 0, -10, 3), true, "and with slack")
	equal(Melee.reaches(0, -1, 0, MeleeData.HEIGHT + 1, -10), false, "overhead")
end)

test("the body winds up, is thrown past and comes home without a jump", function()
	for class, blow in MeleeData.BLOWS do
		local length = Melee.length(blow)
		local lastAway, lastOut, lastTurn = Melee.pose(length, blow, false)
		equal(math.abs(lastAway) + math.abs(lastOut) + math.abs(lastTurn) < 1e-6, true, class)
		local steps = 2000
		for index = 1, steps do
			local away, out, turn = Melee.pose(length * (1 - index / steps), blow, false)
			equal(math.abs(away - lastAway) < 0.05 and math.abs(turn - lastTurn) < 0.05, true, class)
			-- The arm only leaves its stretch once it is home.
			equal(math.abs(out - lastOut) < 0.05 or away < 1e-3, true, class)
			lastAway, lastOut, lastTurn = away, out, turn
		end
		local _, back, wound = Melee.pose(length - 0.76 * blow.windup, blow, false)
		equal(back == 0 and wound > 0.99, true, class)
		-- The torso is already on its way when the arm leaves.
		local _, still, unwinding = Melee.pose(blow.recover + blow.swing, blow, false)
		equal(still < 1e-6 and unwinding < 0.7, true, class)
		local away, out, thrown = Melee.pose(blow.recover - 1e-6, blow, false)
		equal(away > 0.999 and out == 1 and thrown < -0.999, true, class)
	end
end)

test("a blow alone does not bring back whom a Repulsor sent away", function()
	local wave = assert(Abilities.tac_repulsor.repulse)
	local touching = 18 -- studs between two Frames that meet
	local apart = touching + wave.push.distance + wave.recoil.distance
	for class, blow in MeleeData.BLOWS do
		local walks = Locomotion.Chassis[class].walkSpeed * MeleeData.WINDUP.pace * blow.windup
		local back = walks + blow.lunge + MeleeData.REACH + MeleeData.REPORT.slack
		equal(apart - back >= 5, true, `{class}: {apart} apart, {back} back`)
	end
end)

test("the lighter the quicker, the heavier the harder", function()
	local light, medium, heavy = MeleeData.BLOWS.Light, MeleeData.BLOWS.Medium, MeleeData.BLOWS.Heavy
	equal(light.damage < medium.damage and medium.damage < heavy.damage, true)
	equal(light.push < medium.push and medium.push < heavy.push, true)
	equal(Melee.length(light) < Melee.length(medium) and Melee.length(medium) < Melee.length(heavy), true)
end)

TestKit.finish()
