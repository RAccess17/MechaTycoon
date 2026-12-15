--!strict
local CameraFeel = require("../src/shared/Logic/CameraFeel")
local GameFeel = require("../src/shared/Data/GameFeel")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-6 then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

test("steps: sway stays within the spec's 0.3 studs and a foot strikes once per stride", function()
	local steps = CameraFeel.newSteps()
	local strikes, lowest = 0, 0
	for _ = 1, 600 do
		local sway, struck = CameraFeel.step(steps, 0.2, 12, GameFeel.STEP_BOB, 1)
		lowest = math.min(lowest, sway)
		assert(sway <= 0, "sway only goes down")
		if struck then
			strikes += 1
		end
	end
	equal(strikes, 10, "120 studs at 12 per step")
	assert(lowest >= -0.3 - 1e-9 and lowest < -0.29, `full sway at full pace, got {lowest}`)
end)

test("steps: the sway scales with pace and is 0 standing still", function()
	local steps = CameraFeel.newSteps()
	local sway = CameraFeel.step(steps, 6, 12, 0.3, 0.5)
	near(sway, -0.15, "half pace mid-step")
	local still = CameraFeel.step(CameraFeel.newSteps(), 6, 12, 0.3, 0)
	near(still, 0, "no pace")
end)

test("shake: grows with trauma squared, decays to rest and stays within -1..1", function()
	local shake = CameraFeel.newShake()
	local x, y, r = CameraFeel.shake(shake, 1 / 60, 2.5)
	equal(x + y + r, 0, "no trauma, no shake")
	CameraFeel.addTrauma(shake, 5)
	equal(shake.trauma, 1, "trauma is capped at 1")
	for _ = 1, 600 do
		x, y, r = CameraFeel.shake(shake, 1 / 60, 2.5)
		assert(math.abs(x) <= 1 and math.abs(y) <= 1 and math.abs(r) <= 1, "within range")
	end
	equal(shake.trauma, 0, "decayed")
end)

test("landing: no trauma on small drops, full at high fall speed", function()
	equal(CameraFeel.landing(10, 18, 60, 0.7), 0)
	near(CameraFeel.landing(39, 18, 60, 0.7), 0.35, "halfway")
	equal(CameraFeel.landing(200, 18, 60, 0.7), 0.7)
end)

test("screen angle: ahead 0, right +90, behind 180, left -90, for any facing", function()
	-- Facing -Z (Roblox default), sources ahead, right (+X), behind, left.
	near(CameraFeel.screenAngle(0, -1, 0, -1), 0, "ahead")
	near(CameraFeel.screenAngle(0, -1, 1, 0), math.pi / 2, "right")
	near(math.abs(CameraFeel.screenAngle(0, -1, 0, 1)), math.pi, "behind")
	near(CameraFeel.screenAngle(0, -1, -1, 0), -math.pi / 2, "left")
	-- Facing +X: right is +Z.
	near(CameraFeel.screenAngle(1, 0, 0, 1), math.pi / 2, "right when facing +X")
end)

test("edge point: lands on the box edge in the direction of the angle", function()
	local x, y = CameraFeel.edgePoint(0, 960, 540)
	near(x, 0, "top x")
	near(y, -540, "top y")
	x, y = CameraFeel.edgePoint(math.pi / 2, 960, 540)
	near(x, 960, "right x")
	near(y, 0, "right y")
	x, y = CameraFeel.edgePoint(math.pi / 4, 960, 540)
	near(x, 540, "corner-ish x")
	near(y, -540, "corner-ish y")
end)

test("run sway: out to one side mid-step, centered on each strike, the other side next step", function()
	local steps = CameraFeel.newSteps()
	CameraFeel.step(steps, 6, 12, 0.3, 1)
	local side, dip = CameraFeel.runSway(steps, 12)
	near(side, 1, "first step: right")
	near(dip, 1, "dip mid-step")
	CameraFeel.step(steps, 6, 12, 0.3, 1)
	side, dip = CameraFeel.runSway(steps, 12)
	near(side, 0, "centered on the strike")
	near(dip, 0, "no dip on the strike")
	CameraFeel.step(steps, 6, 12, 0.3, 1)
	side = CameraFeel.runSway(steps, 12)
	near(side, -1, "second step: left")
end)

test("steps hold their place when the Frame does not walk (a dash adds no distance)", function()
	local steps = CameraFeel.newSteps()
	CameraFeel.step(steps, 3, 12, 0.3, 1)
	local _, struck = CameraFeel.step(steps, 0, 12, 0.3, 1)
	equal(struck, false, "no strike")
	equal(steps.travelled, 3, "no distance")
end)

test("ease: moves toward the target and never past it", function()
	local value = CameraFeel.ease(0, 1, 12, 1 / 60)
	assert(value > 0 and value < 1, "partway")
	near(CameraFeel.ease(0, 1, 12, 10), 1, "arrives")
end)

TestKit.finish()
