--!strict
local ArmIK = require("../src/shared/Logic/ArmIK")
local LegIK = require("../src/shared/Logic/LegIK")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal
local vec = ArmIK.vec

local LIMITS: LegIK.Limits = {
	upper = 8,
	lower = 7.6,
	reach = 0.97,
	kneeMax = math.rad(130),
	footGap = 2.6,
	lateral = 2.5,
}
local HIP = vec(-4, 0, 0)

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-3 then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

local function distance(a: ArmIK.Vec, b: ArmIK.Vec): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
end

test("a foot within the limits stays where it is", function()
	local foot = vec(-4, -12.8, -3)
	local limited, moved = LegIK.limitFoot(HIP, foot, -1, LIMITS)
	equal(moved, false, "moved")
	near(distance(limited, foot), 0, "distance")
end)

test("too far: the foot keeps its height and slides in to the reach", function()
	local limited, moved = LegIK.limitFoot(HIP, vec(-4, -12.8, 14), -1, LIMITS)
	equal(moved, true, "moved")
	near(limited.y, -12.8, "height")
	near(distance(limited, HIP), (8 + 7.6) * 0.97, "at the reach")
	assert(limited.z > 0, "still behind the hip")
end)

test("far below: the leg points at the foot at full reach", function()
	local limited = LegIK.limitFoot(HIP, vec(-4, -40, 0), -1, LIMITS)
	near(distance(limited, HIP), (8 + 7.6) * 0.97, "at the reach")
	near(limited.x, -4, "below the hip")
end)

test("too close: the knee stops at its fold and the foot is pushed away", function()
	local _, shortest = LegIK.range(LIMITS)
	local limited, moved = LegIK.limitFoot(HIP, vec(-4, -2, 0), -1, LIMITS)
	equal(moved, true, "moved")
	near(distance(limited, HIP), shortest, "at the fold")
end)

test("the feet never cross toward each other or splay out", function()
	local left = LegIK.limitFoot(HIP, vec(1, -12.8, 0), -1, LIMITS)
	near(left.x, -2.6, "left foot stops at the gap")
	local right = LegIK.limitFoot(vec(4, 0, 0), vec(-3, -12.8, 0), 1, LIMITS)
	near(right.x, 2.6, "right foot stops at the gap")
	local splayed = LegIK.limitFoot(HIP, vec(-12, -12.8, 0), -1, LIMITS)
	near(splayed.x, -6.5, "left foot stops 2.5 out")
end)

test("the knee keeps both bone lengths and bends toward the pole", function()
	local foot = vec(-4, -12.8, 3)
	local knee = LegIK.knee(HIP, foot, vec(-4, -6, -20), LIMITS)
	near(distance(HIP, knee), 8, "thigh")
	near(distance(knee, foot), 7.6, "shin")
	assert(knee.z < 0, "the knee bends forward (-z)")
end)

TestKit.finish()
