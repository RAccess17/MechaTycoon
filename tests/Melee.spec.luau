--!strict
local Melee = require("../src/shared/Logic/Melee")
local MeleeData = require("../src/shared/Data/Melee")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal
local DT = 1 / 60

test("one press lands one blow, after its windup, and waits for the next", function()
	for class, blow in MeleeData.BLOWS do
		local state: Melee.State = { left = 0, cooldown = 0 }
		local began, landed, landedAt = 0, 0, 0
		for index = 0, math.floor(blow.cooldown / DT) - 2 do
			local begins, lands
			state, begins, lands = Melee.step(state, blow, true, false, DT)
			began += if begins then 1 else 0
			if lands then
				landed += 1
				landedAt = index * DT
			end
		end
		equal(began, 1, class)
		equal(landed, 1, class)
		equal(math.abs(landedAt - blow.windup) <= DT * 1.5, true, `{class} lands at {landedAt}`)
	end
end)

test("a Frame that shuts down never lands it", function()
	local blow = MeleeData.BLOWS.Medium
	local state = Melee.step({ left = 0, cooldown = 0 }, blow, true, false, DT)
	local after, _, lands = Melee.step(state, blow, false, true, 1)
	equal(after.left, 0)
	equal(lands, false)
end)

test("it reaches what is close and ahead", function()
	equal(Melee.reaches(0, -1, 0, 0, -18), true)
	equal(Melee.reaches(0, -1, 0, 0, -MeleeData.REACH - 1), false, "far")
	equal(Melee.reaches(0, -1, 0, 0, 18), false, "behind")
	equal(Melee.reaches(0, -1, 18, 0, 0), false, "beside")
	equal(Melee.reaches(0, -1, 0, MeleeData.HEIGHT + 1, -10), false, "overhead")
end)

test("the arm starts and ends at rest and is stretched just after the hit", function()
	for class, blow in MeleeData.BLOWS do
		equal((Melee.arm(0, blow)), 0, class)
		equal((Melee.arm(blow.time, blow)), 0, class)
		local away, out = Melee.arm(blow.time - blow.windup - 0.15 * (blow.time - blow.windup) - 1e-6, blow)
		equal(away, 1, class)
		equal(out > 0.99, true, class)
	end
end)

test("the lighter the quicker, the heavier the harder", function()
	local light, medium, heavy = MeleeData.BLOWS.Light, MeleeData.BLOWS.Medium, MeleeData.BLOWS.Heavy
	equal(light.damage < medium.damage and medium.damage < heavy.damage, true)
	equal(light.push < medium.push and medium.push < heavy.push, true)
	equal(light.cooldown < medium.cooldown and medium.cooldown < heavy.cooldown, true)
end)

TestKit.finish()
