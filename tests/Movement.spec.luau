--!strict
local Locomotion = require("../src/shared/Data/Locomotion")
local Movement = require("../src/shared/Logic/Movement")
local Systems = require("../src/shared/Data/Systems")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local function near(actual: number, expected: number, label: string?)
	if math.abs(actual - expected) > 1e-3 then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end

local medium = Locomotion.Chassis.Medium
local DT = 1 / 60

-- Integrates stepVelocity along +z until the speed reaches `target`; returns seconds taken.
local function timeToReach(stats: Movement.Stats, fromSpeed: number, target: number): number
	local vz, t = fromSpeed, 0
	while math.abs(vz - target) > 1e-6 and t < 5 do
		local _, nz = Movement.stepVelocity(0, vz, 0, target, stats, DT)
		vz = nz
		t += DT
	end
	return t
end

test("starter build under Carga keeps base speed (69 / 70)", function()
	local stats = Movement.stats(medium, 69, Systems.NONE)
	equal(stats.walkSpeed, 24, "walk")
	equal(stats.runSpeed, 32, "run")
	equal(stats.overweightPenalty, 0, "penalty")
	equal(stats.dashRecharge, 4, "recharge")
end)

test("a light build 2 over its Carga is 2 % slower (61 / 59)", function()
	local stats = Movement.stats(Locomotion.Chassis.Light, 61, Systems.NONE)
	near(stats.overweightPenalty, 0.02, "penalty")
	near(stats.walkSpeed, 29 * 0.98, "walk")
	near(stats.dashRecharge, 3 * 1.02, "recharge")
end)

test("overweight penalty caps at 30 %", function()
	local stats = Movement.stats(medium, 500, Systems.NONE)
	near(stats.overweightPenalty, 0.3, "penalty")
	near(stats.walkSpeed, 24 * 0.7, "walk")
end)

test("heavy chassis is slower and turns slower", function()
	local stats = Movement.stats(Locomotion.Chassis.Heavy, 0, Systems.NONE)
	near(stats.walkSpeed, 20, "walk")
	equal(stats.turnRate, 270, "turn")
end)

test("the Turbo adds a charge without adding dashes over time for long", function()
	local base = Movement.stats(medium, 0, Systems.NONE)
	local turbo = Movement.stats(medium, 0, Systems.of("sys_turbo"))
	equal(turbo.dashCharges, base.dashCharges + 1, "charges")
	equal(turbo.dashRecharge > base.dashRecharge, true, "each one takes longer")
	-- Ahead after a burst, behind once the fight goes on.
	local function dashes(stats: Movement.Stats, seconds: number): number
		return stats.dashCharges + math.floor(seconds / stats.dashRecharge)
	end
	equal(dashes(turbo, 1) > dashes(base, 1), true, "burst")
	equal(dashes(turbo, 40) < dashes(base, 40), true, "long fight")
end)

test("reaches walk speed in 0.35 s", function()
	local stats = Movement.stats(medium, 0, Systems.NONE)
	near(timeToReach(stats, 0, stats.walkSpeed), 0.35, "seconds")
end)

test("goes from walk to run in 1 s", function()
	local stats = Movement.stats(medium, 0, Systems.NONE)
	local seconds = timeToReach(stats, stats.walkSpeed, stats.runSpeed)
	assert(math.abs(seconds - 1) <= 2 * DT, `seconds: {seconds}`)
end)

test("the run ramp starts slow, pushes in the middle and settles", function()
	local stats = Movement.stats(medium, 0, Systems.NONE)
	local function push(speed: number): number
		local _, nz = Movement.stepVelocity(0, speed, 0, stats.runSpeed, stats, DT)
		return nz - speed
	end
	local span = stats.runSpeed - stats.walkSpeed
	local start, middle, finish = push(stats.walkSpeed), push(stats.walkSpeed + span / 2), push(stats.runSpeed - 0.3)
	assert(middle > 2 * start, `middle {middle} vs start {start}`)
	assert(middle > 2 * finish, `middle {middle} vs end {finish}`)
end)

test("brakes from walk speed in 0.25 s", function()
	local stats = Movement.stats(medium, 0, Systems.NONE)
	near(timeToReach(stats, stats.walkSpeed, 0), 0.25, "seconds")
end)

test("turning keeps inertia: velocity does not snap to the new direction", function()
	local stats = Movement.stats(medium, 0, Systems.NONE)
	local vx, vz = Movement.stepVelocity(0, 24, 24, 0, stats, DT)
	equal(vx > 0 and vx < 24, true, "vx partway")
	equal(vz > 0 and vz < 24, true, "vz partway")
end)

test("dash charges recharge one at a time", function()
	local stats = Movement.stats(medium, 0, Systems.NONE)
	local charges, progress = Movement.rechargeDash(0, 0, stats, 3.9)
	equal(charges, 0, "before 4 s")
	charges, progress = Movement.rechargeDash(charges, progress, stats, 0.2)
	equal(charges, 1, "after 4.1 s")
	near(progress, 0.1, "carry over")
	charges, progress = Movement.rechargeDash(charges, progress, stats, 10)
	equal(charges, 2, "full")
	equal(progress, 0, "progress resets when full")
end)

test("run time counts only at full run speed", function()
	local stats = Movement.stats(medium, 0, Systems.NONE)
	equal(Movement.updateRunTime(0.4, 32, stats, 0.1), 0.5, "running")
	equal(Movement.updateRunTime(0.4, 24, stats, 0.1), 0, "walking resets")
end)

test("run-dash needs 0.5 s of running and a forward or diagonal input", function()
	equal(Movement.isRunDash(0.5, 0, 1), true, "forward")
	equal(Movement.isRunDash(0.5, 0.7071, 0.7071), true, "diagonal")
	equal(Movement.isRunDash(0.5, 1, 0), false, "sideways")
	equal(Movement.isRunDash(0.5, 0, -1), false, "back")
	equal(Movement.isRunDash(0.4, 0, 1), false, "not run long enough")
end)

test("dash covers 24 studs in 0.3 s; run-dash 40.8 studs in 0.45 s", function()
	local stats = Movement.stats(medium, 0, Systems.NONE)
	local speed, duration = Movement.dashMotion(stats, false)
	near(speed * duration, 24, "dash distance")
	near(duration, 0.3, "dash duration")
	speed, duration = Movement.dashMotion(stats, true)
	near(speed * duration, 40.8, "run-dash distance")
	near(duration, 0.45, "run-dash duration")
end)

test("running: the run button while moving, cut by the trigger", function()
	equal(Movement.runs(true, false, 1), true, "running")
	equal(Movement.runs(true, true, 1), false, "the trigger cuts the run")
	equal(Movement.runs(true, false, 0), false, "standing still")
	equal(Movement.runs(false, false, 1), false, "walking")
end)

test("jumping: only standing on the ground, never falling onto it", function()
	equal(Movement.canJump(true, false, 0, 0), true, "standing")
	equal(Movement.canJump(true, false, -2, 0.3), true, "walking down a slope")
	equal(Movement.canJump(true, false, -40, 3), false, "falling, the sensor already sees the floor")
	equal(Movement.canJump(true, false, 40, 3), false, "still rising off a jump")
	equal(Movement.canJump(true, false, 0, 7.8), false, "at the apex of a jump")
	equal(Movement.canJump(false, false, 0, math.huge), false, "in the air")
	equal(Movement.canJump(true, true, 0, 0), false, "dashing")
end)

TestKit.finish()
