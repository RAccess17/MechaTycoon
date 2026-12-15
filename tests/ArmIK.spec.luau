--!strict
local ArmIK = require("../src/shared/Logic/ArmIK")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal
local vec = ArmIK.vec

local function distance(a: ArmIK.Vec, b: ArmIK.Vec): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
end

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-3 then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

test("reachable target: wrist on it, both bones keep their length", function()
	local shoulder, target = vec(0, 0, 0), vec(6, -4, -5)
	local elbow, wrist, reached = ArmIK.solve(shoulder, target, vec(10, 0, 0), 5.6, 8.9)
	equal(reached, true, "reached")
	near(distance(wrist, target), 0, "wrist to target")
	near(distance(shoulder, elbow), 5.6, "upper arm")
	near(distance(elbow, wrist), 8.9, "forearm")
end)

test("the elbow bends toward the pole", function()
	local shoulder, target = vec(0, 0, 0), vec(0, -10, 0)
	local right = ArmIK.solve(shoulder, target, vec(5, -5, 0), 5.6, 8.9)
	local left = ArmIK.solve(shoulder, target, vec(-5, -5, 0), 5.6, 8.9)
	equal(right.x > 0, true, "pole to +X bends to +X")
	equal(left.x < 0, true, "pole to -X bends to -X")
	near(right.z, 0, "stays in the pole's plane")
end)

test("target out of reach: straight arm pointing at it, wrist short", function()
	local shoulder, target = vec(1, 2, 3), vec(1, 2, 3 - 20)
	local elbow, wrist, reached = ArmIK.solve(shoulder, target, vec(5, 0, 0), 5.6, 8.9)
	equal(reached, false, "reached")
	near(distance(shoulder, wrist), 14.5, "full reach")
	near(distance(shoulder, elbow) + distance(elbow, wrist), distance(shoulder, wrist), "straight")
	near(wrist.x, 1, "points at the target (x)")
	near(wrist.y, 2, "points at the target (y)")
end)

test("target inside the fold: arm folds, wrist stops at the minimum", function()
	local shoulder = vec(0, 0, 0)
	local _, wrist, reached = ArmIK.solve(shoulder, vec(0, -1, 0), vec(5, 0, 0), 5.6, 8.9)
	equal(reached, false, "reached")
	near(distance(shoulder, wrist), 3.3, "folded")
end)

test("pole on the shoulder-target line still gives a valid elbow", function()
	local shoulder, target = vec(0, 0, 0), vec(0, 0, -10)
	local elbow, wrist = ArmIK.solve(shoulder, target, vec(0, 0, -30), 5.6, 8.9)
	near(distance(shoulder, elbow), 5.6, "upper arm")
	near(distance(elbow, wrist), 8.9, "forearm")
end)

test("target on the shoulder does not divide by zero", function()
	local elbow = ArmIK.solve(vec(0, 0, 0), vec(0, 0, 0), vec(0, -5, 0), 5.6, 8.9)
	equal(elbow.x == elbow.x, true, "elbow is a number")
end)

test("the Medium Frame's right arm in Rest solves back to its modeled elbow", function()
	-- Chassis Root space, measured on the assembled Frame: shoulder, elbow and wrist in Rest.
	local shoulder, elbowModel, wrist = vec(7.40, -0.01, -0.16), vec(10.84, -4.43, 0.07), vec(4.52, -4.30, -6.20)
	local elbow, _, reached = ArmIK.solve(shoulder, wrist, elbowModel, 5.6, 8.9)
	equal(reached, true, "reached")
	near(math.floor(distance(elbow, elbowModel) * 10 + 0.5) / 10, 0, "elbow")
end)

test("bones must have a length", function()
	TestKit.throws(function()
		ArmIK.solve(vec(0, 0, 0), vec(1, 0, 0), vec(0, 1, 0), 0, 1)
	end, "positive length")
end)

TestKit.finish()
