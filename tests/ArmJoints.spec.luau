--!strict
local ArmJoints = require("../src/shared/Logic/ArmJoints")
local ArmLimits = require("../src/shared/Data/ArmLimits")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal
local rad = math.rad

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-6 then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

test("shoulder: raised ahead or to the side all the way, back only to the extension limit", function()
	near(ArmJoints.maxElevation(rad(90)), rad(ArmLimits.SHOULDER.flexion), "ahead")
	near(ArmJoints.maxElevation(0), rad(ArmLimits.SHOULDER.abduction), "side")
	near(ArmJoints.maxElevation(rad(-90)), rad(ArmLimits.SHOULDER.extension), "back")
	equal(ArmJoints.shoulderExcess(rad(90), rad(120), 0), 0, "raised ahead")
	near(ArmJoints.shoulderExcess(rad(-90), rad(80), 0), rad(20), "raised back past the limit")
end)

test("shoulder: crosses the chest up to its limit, hangs freely in any plane", function()
	equal(ArmJoints.shoulderExcess(rad(90 + ArmLimits.SHOULDER.across), rad(90), 0), 0, "across at the limit")
	local past = rad(90 + ArmLimits.SHOULDER.across + 40)
	near(ArmJoints.maxElevation(past), rad(ArmLimits.SHOULDER.free), "far across the body")
	equal(ArmJoints.shoulderExcess(past, rad(ArmLimits.SHOULDER.free), 0), 0, "hanging across")
	equal(ArmJoints.shoulderExcess(rad(180), rad(10), 0), 0, "hanging in front of the body")
end)

test("shoulder: turns about the upper arm within internal and external rotation", function()
	equal(ArmJoints.shoulderExcess(0, 0, rad(60)), 0, "internal")
	near(ArmJoints.shoulderExcess(0, 0, rad(80)), rad(10), "internal past the limit")
	near(ArmJoints.shoulderExcess(0, 0, rad(-100)), rad(10), "external past the limit")
end)

test("elbow: the wrist comes no nearer than the fully bent elbow allows", function()
	local near_, far = ArmJoints.elbowReach(6, 4.7)
	near(far, 10.7, "straight")
	-- Law of cosines with the bones 180 - 145 = 35 degrees apart.
	near(near_, math.sqrt(36 + 4.7 ^ 2 - 2 * 6 * 4.7 * math.cos(rad(35))), "fully bent")
end)

test("wrist: inside its limits it is left alone", function()
	local p, f, r = ArmJoints.clampWrist(rad(40), rad(30), rad(-10))
	near(p, rad(40), "pronation")
	near(f, rad(30), "flexion")
	near(r, rad(-10), "deviation")
	equal(ArmJoints.wristExcess(rad(40), rad(30), rad(-10)), 0, "no excess")
end)

test("wrist: the collar stops and the bend is pulled back onto its ellipse", function()
	local p, f, r = ArmJoints.clampWrist(rad(120), rad(140), 0)
	near(p, rad(ArmLimits.WRIST.pronation), "collar stops")
	near(f, rad(ArmLimits.WRIST.flexion), "flexion stops")
	near(r, 0, "no deviation added")
	near(ArmJoints.wristExcess(rad(120), rad(140), 0), rad(40) + rad(70), "excess")
	-- On a diagonal the bend keeps its direction and lands on the ellipse.
	local _, f2, r2 = ArmJoints.clampWrist(0, rad(70), rad(20))
	near(f2 / r2, 70 / 20, "same direction")
	near((f2 / rad(70)) ^ 2 + (r2 / rad(20)) ^ 2, 1, "on the ellipse")
end)

TestKit.finish()

test("girdle: still while the arm hangs, lifts a third of the arm's raise, swings with a reach", function()
	local g = ArmLimits.GIRDLE
	local lift, swing = ArmJoints.girdle(rad(90), 0)
	equal(lift, 0, "hanging: no lift")
	equal(swing, 0, "hanging: no swing")
	lift = ArmJoints.girdle(0, rad(g.liftFrom + 30))
	near(lift, rad(30) * g.rhythm, "a third of the raise past liftFrom")
	lift = ArmJoints.girdle(0, rad(180))
	near(lift, rad(g.lift), "lift stops at its limit")
	local _, ahead = ArmJoints.girdle(rad(g.protractFrom), rad(90))
	equal(ahead, 0, "reaching ahead-out: no swing")
	local _, across = ArmJoints.girdle(rad(135), rad(90))
	near(across, math.min(rad(135 - g.protractFrom) * g.rhythm, rad(g.protraction)), "across: forward")
	local _, behind = ArmJoints.girdle(rad(-90), rad(90))
	near(behind, -rad(g.retraction), "behind: back to its limit")
	local _, low = ArmJoints.girdle(rad(135), rad(30))
	near(low, rad(135 - g.protractFrom) * g.rhythm * math.sin(rad(30)), "low reach: less swing")
end)
