--!strict
local StressTest = require("../src/shared/Logic/StressTest")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local LIVE = 129289141766714
local TEST_PLACE = 1001
local access = { testPlaces = { TEST_PLACE }, users = { 42 } }

test("the commands exist only in Studio or on a listed test place", function()
	equal(StressTest.enabled(access, LIVE, false), false)
	equal(StressTest.enabled(access, TEST_PLACE, false), true)
	equal(StressTest.enabled(access, LIVE, true), true)
end)

test("on a test place only listed accounts may run them; in Studio anyone", function()
	equal(StressTest.allowed(access, 42, false), true)
	equal(StressTest.allowed(access, 7, false), false)
	equal(StressTest.allowed(access, -1, true), true)
end)

test("the command reads one count, clamped to 0..MAX_DUMMIES", function()
	equal(StressTest.parseCount("/prueba 7"), 7)
	equal(StressTest.parseCount("/prueba 0"), 0)
	equal(StressTest.parseCount("/prueba 40"), StressTest.MAX_DUMMIES)
	equal(StressTest.parseCount("  /prueba   3  "), 3)
	equal(StressTest.parseCount("/prueba"), nil)
	equal(StressTest.parseCount("/prueba siete"), nil)
	equal(StressTest.parseCount("/prueba -2"), nil)
end)

test("dummies stay on the circle and travel along its tangent", function()
	for _, t in { 0, 0.1, 1.7, 12.3 } do
		local point = StressTest.route(2, 7, t)
		local radius = math.sqrt(point.x ^ 2 + point.z ^ 2)
		if math.abs(radius - StressTest.RADIUS) > 1e-6 then
			error(`off the circle at t={t}: {radius}`)
		end
		if math.abs(point.x * point.headingX + point.z * point.headingZ) > 1e-6 then
			error(`heading is not tangent at t={t}`)
		end
	end
end)

test("a dummy dashes DASH_TIME of every DASH_PERIOD, faster than it walks", function()
	local function travelled(t0: number, t1: number): number
		local a, b = StressTest.route(1, 1, t0), StressTest.route(1, 1, t1)
		local cos = (a.x * b.x + a.z * b.z) / StressTest.RADIUS ^ 2
		local angle = math.acos(math.clamp(cos, -1, 1))
		return angle * StressTest.RADIUS
	end
	equal(StressTest.route(1, 1, 0.1).dashing, true)
	equal(StressTest.route(1, 1, 1).dashing, false)
	local dash = travelled(0.05, 0.15) / 0.1
	local walk = travelled(1, 1.1) / 0.1
	if math.abs(dash - StressTest.DASH_SPEED) > 0.5 or math.abs(walk - StressTest.WALK_SPEED) > 0.5 then
		error(`speeds: dash {dash}, walk {walk}`)
	end
end)

test("shots climb in bursts and stop between them", function()
	local perBurst = math.floor(StressTest.FIRE_TIME * StressTest.FIRE_RATE)
	equal(StressTest.route(1, 1, 0).shots, 0)
	equal(StressTest.route(1, 1, StressTest.FIRE_TIME).shots, perBurst)
	equal(StressTest.route(1, 1, StressTest.FIRE_PERIOD - 0.01).shots, perBurst)
	equal(StressTest.route(1, 1, StressTest.FIRE_PERIOD + StressTest.FIRE_TIME).shots, 2 * perBurst)
end)

test("dummies are spread out in time, so their dashes do not line up", function()
	local dashing = 0
	for index = 1, 7 do
		if StressTest.route(index, 7, 0.1).dashing then
			dashing += 1
		end
	end
	if dashing >= 7 then
		error("every dummy dashes at once")
	end
end)

test("summarize gives the rate and the worst gap", function()
	local summary = StressTest.summarize({ 0, 0.5, 1, 2 })
	equal(summary.rate, 1.5)
	equal(summary.worstMs, 1000)
	equal(StressTest.summarize({ 3 }).rate, 0)
end)

test("the SYS line rounds every number", function()
	local line = StressTest.line(8, { rate = 59.6, worstMs = 18.2 }, { rate = 47.4, worstMs = 31.5 })
	equal(line, "SYS PRUEBA 8 ARM · SRV 60 Hz 18 ms · CLI 47 FPS 32 ms")
end)

test("the CPU line lists the costliest Controllers first and skips the idle ones", function()
	local line = StressTest.budgetLine({ Legs = 4.12, Hud = 0.3, MechaFx = 6.05, Input = 0.01 })
	equal(line, "SYS CPU 10.5 ms · MechaFx 6.0 · Legs 4.1 · Hud 0.3")
end)

TestKit.finish()
