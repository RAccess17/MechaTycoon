--!strict
local HitZones = require("../src/shared/Data/HitZones")
local TestKit = require("./TestKit")
local WeaponPose = require("../src/shared/Logic/WeaponPose")
local WeaponPoses = require("../src/shared/Data/WeaponPoses")

local test, equal = TestKit.test, TestKit.equal

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-6 then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

test("a fresh Frame rests, and the first shot count seen is not a shot", function()
	local state = WeaponPose.new()
	equal(WeaponPose.step(state, 40, 0), WeaponPose.REST)
	equal(WeaponPose.step(state, 40, 1), WeaponPose.REST)
end)

test("a shot raises the weapon to Fire in RAISE_TIME with a Quad Out ease", function()
	local state = WeaponPose.new()
	WeaponPose.step(state, 0, 0)
	WeaponPose.step(state, 1, 1)
	near(WeaponPose.step(state, 1, 1 + WeaponPoses.RAISE_TIME / 2), 0.75, "halfway (Quad Out)")
	equal(WeaponPose.step(state, 1, 1 + WeaponPoses.RAISE_TIME), WeaponPose.FIRE)
end)

test("the weapon stays up while shooting and drops HOLD after the last shot", function()
	local state = WeaponPose.new()
	WeaponPose.step(state, 0, 0)
	WeaponPose.step(state, 1, 1)
	WeaponPose.step(state, 2, 1.5)
	equal(WeaponPose.step(state, 2, 1.5 + WeaponPoses.HOLD - 0.01), WeaponPose.FIRE, "still in Fire")
	local lowerAt = 1.5 + WeaponPoses.HOLD
	equal(WeaponPose.step(state, 2, lowerAt), WeaponPose.FIRE, "starts lowering")
	equal(WeaponPose.step(state, 2, lowerAt + WeaponPoses.LOWER_TIME), WeaponPose.REST, "back in Rest")
end)

test("a shot during the lowering turns back from where the weapon is", function()
	local state = WeaponPose.new()
	WeaponPose.step(state, 0, 0)
	WeaponPose.step(state, 1, 1)
	WeaponPose.step(state, 1, 1 + WeaponPoses.RAISE_TIME)
	local lowerAt = 1 + WeaponPoses.HOLD
	WeaponPose.step(state, 1, lowerAt)
	local mid = WeaponPose.step(state, 1, lowerAt + WeaponPoses.LOWER_TIME / 2)
	equal(mid > 0 and mid < 1, true, "partway down")
	local again = WeaponPose.step(state, 2, lowerAt + WeaponPoses.LOWER_TIME / 2)
	near(again, mid, "no jump")
	-- Takes only the time the remaining distance needs.
	local up = lowerAt + WeaponPoses.LOWER_TIME / 2 + WeaponPoses.RAISE_TIME * (1 - mid)
	equal(WeaponPose.step(state, 2, up), WeaponPose.FIRE)
end)

test("a correction that takes shots back is not a shot", function()
	local state = WeaponPose.new()
	WeaponPose.step(state, 5, 0)
	equal(WeaponPose.step(state, 3, 1), WeaponPose.REST)
	equal(WeaponPose.step(state, 3, 2), WeaponPose.REST)
end)

test("timings stay inside the 90 to 240 ms motion range", function()
	for _, seconds in { WeaponPoses.RAISE_TIME, WeaponPoses.LOWER_TIME } do
		equal(seconds >= 0.09 and seconds <= 0.24, true, `{seconds} s`)
	end
end)

test("a small vertical aim is all chassis tilt", function()
	local chassis, weapon = WeaponPose.splitPitch(math.rad(6))
	near(chassis, math.rad(6), "chassis")
	near(weapon, 0, "weapon")
end)

test("beyond the chassis limit the weapon takes the rest, up and down", function()
	local up = math.rad(WeaponPoses.AIM_CHASSIS_PITCH + 20)
	local chassis, weapon = WeaponPose.splitPitch(up)
	near(chassis, math.rad(WeaponPoses.AIM_CHASSIS_PITCH), "chassis up")
	near(weapon, math.rad(20), "weapon up")
	chassis, weapon = WeaponPose.splitPitch(-up)
	near(chassis, -math.rad(WeaponPoses.AIM_CHASSIS_PITCH), "chassis down")
	near(weapon, -math.rad(20), "weapon down")
end)

test("the weapon stops at its own limit", function()
	local _, weapon = WeaponPose.splitPitch(math.rad(85))
	near(weapon, math.rad(WeaponPoses.AIM_WEAPON_PITCH), "weapon")
end)

test("only the legs box stays with the legs", function()
	equal(HitZones.ON_LEGS.Legs, true)
	equal(HitZones.ON_LEGS.Cockpit, nil)
end)

test("both arm boxes ride on a bone", function()
	equal(HitZones.ARM_BONE.Superior, "UpperArm")
	equal(HitZones.ARM_BONE.Inferior, "Forearm")
	equal(HitZones.ARM_BONE.Hombro, "Clavicle")
	equal(HitZones.zoneOf("ArmL_Hombro"), "ArmL")
	equal(HitZones.zoneOf("ArmR_Inferior"), "ArmR")
end)

test("cockpit: the weapon stays up, drops while lowered and rises over READY_TIME", function()
	local state = WeaponPose.new()
	WeaponPose.stepCockpit(state, false, 0)
	equal(WeaponPose.stepCockpit(state, false, 1), WeaponPose.FIRE)
	WeaponPose.stepCockpit(state, true, 2)
	equal(WeaponPose.stepCockpit(state, true, 2 + WeaponPoses.LOWER_TIME), WeaponPose.REST)
	WeaponPose.stepCockpit(state, false, 3)
	assert(WeaponPose.stepCockpit(state, false, 3 + WeaponPoses.READY_TIME * 0.9) < WeaponPose.FIRE, "still rising")
	equal(WeaponPose.stepCockpit(state, false, 3 + WeaponPoses.READY_TIME), WeaponPose.FIRE)
end)

test("lowered: other clients see the weapon drop at once, even right after a shot", function()
	local state = WeaponPose.new()
	WeaponPose.step(state, 0, 0)
	WeaponPose.step(state, 1, 1)
	equal(WeaponPose.step(state, 1, 1 + WeaponPoses.RAISE_TIME), WeaponPose.FIRE)
	WeaponPose.step(state, 1, 1.2, true)
	equal(WeaponPose.step(state, 1, 1.2 + WeaponPoses.LOWER_TIME, true), WeaponPose.REST)
end)

TestKit.finish()
