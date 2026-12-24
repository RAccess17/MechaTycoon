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

test("the weapon is up from the start and stays up", function()
	local state = WeaponPose.new()
	equal(WeaponPose.step(state, false, 0), WeaponPose.FIRE)
	equal(WeaponPose.step(state, false, 100), WeaponPose.FIRE)
end)

test("it drops while lowered and rises over READY_TIME with a Quad Out ease", function()
	local state = WeaponPose.new()
	WeaponPose.step(state, true, 2)
	equal(WeaponPose.step(state, true, 2 + WeaponPoses.LOWER_TIME), WeaponPose.REST)
	WeaponPose.step(state, false, 3)
	near(WeaponPose.step(state, false, 3 + WeaponPoses.READY_TIME / 2), 0.75, "halfway (Quad Out)")
	equal(WeaponPose.step(state, false, 3 + WeaponPoses.READY_TIME), WeaponPose.FIRE)
end)

test("raised halfway down, it turns back from where the weapon is", function()
	local state = WeaponPose.new()
	WeaponPose.step(state, true, 1)
	local mid = WeaponPose.step(state, true, 1 + WeaponPoses.LOWER_TIME / 2)
	equal(mid > 0 and mid < 1, true, "partway down")
	near(WeaponPose.step(state, false, 1 + WeaponPoses.LOWER_TIME / 2), mid, "no jump")
	-- Takes only the time the remaining distance needs.
	local up = 1 + WeaponPoses.LOWER_TIME / 2 + WeaponPoses.READY_TIME * (1 - mid)
	equal(WeaponPose.step(state, false, up), WeaponPose.FIRE)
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

TestKit.finish()
