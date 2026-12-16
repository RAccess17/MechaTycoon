--!strict
local Gait = require("../src/shared/Logic/Gait")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local PARAMS: Gait.Params = {
	stride = 12,
	stance = 0.6,
	refSpeed = 24,
	runStride = 15,
	runSpeed = 32,
	settle = 1,
	swingMin = 0.15,
	swingMax = 0.45,
	lift = 1.4,
	liftPeak = 0.35,
	liftTime = 0.3,
}

local function homesAt(z: number): { { number } }
	return { { -4, z }, { 4, z } }
end

-- Walks straight along -Z at `speed` for `seconds`; returns the body travel at each strike and
-- the foot that struck, and the largest distance any planted foot got from its home after the
-- first second (starting at full speed from a standstill stretches the first steps).
local function walk(speed: number, seconds: number): ({ { number } }, number)
	local dt = 1 / 240
	local z = 0
	local state = Gait.new(homesAt(z))
	local strikes = {}
	local farthest = 0
	for frame = 1, math.floor(seconds / dt) do
		z -= speed * dt
		local homes = homesAt(z)
		local struck = Gait.step(state, homes, 0, -speed, dt, PARAMS)
		if struck then
			table.insert(strikes, { -z, struck })
		end
		for i, foot in state.feet do
			if foot.swing == nil and frame * dt > 1 then
				farthest = math.max(farthest, math.abs(foot.z - homes[i][2]))
			end
		end
	end
	return strikes, farthest
end

test("standing still, nothing steps", function()
	local state = Gait.new(homesAt(0))
	for _ = 1, 100 do
		equal(Gait.step(state, homesAt(0), 0, 0, 1 / 60, PARAMS), nil, "strike")
	end
	equal(state.feet[1].swing, nil, "foot 1 planted")
	equal(state.feet[2].swing, nil, "foot 2 planted")
end)

test("walking, the feet alternate and settle into one strike per stride", function()
	local strikes = walk(24, 6)
	assert(#strikes >= 8, `expected steady steps, got {#strikes}`)
	for k = 2, #strikes do
		assert(strikes[k][2] ~= strikes[k - 1][2], `strike {k}: the same foot struck twice`)
	end
	-- After the start-up steps, the gaps between strikes are even and one stride long.
	for k = #strikes - 3, #strikes do
		local gap = strikes[k][1] - strikes[k - 1][1]
		assert(math.abs(gap - PARAMS.stride) < 0.5, `strike {k}: gap {gap}, expected {PARAMS.stride}`)
	end
end)

test("walking, a foot still ahead of its hip never steps again: no stomping in place", function()
	-- In a curve the front foot drifts out past reach sideways while the back foot is close.
	local state = Gait.new(homesAt(0))
	state.feet[1].x, state.feet[1].z = -9, -6 -- 7.8 studs from home, but ahead
	state.feet[2].z = 3
	Gait.step(state, homesAt(0), 0, -24, 1 / 60, PARAMS)
	equal(state.feet[1].swing, nil, "the front foot stays planted")
end)

test("a planted foot stays within reach of its hip", function()
	local _, farthest = walk(24, 6)
	-- The swing starts the frame after the foot passes its reach.
	assert(farthest < PARAMS.stride * PARAMS.stance + 0.3, `a foot strayed {farthest} studs from home`)
end)

test("running takes longer steps: the run stride at run speed", function()
	local strikes = walk(32, 6)
	assert(#strikes >= 8, `expected steady steps, got {#strikes}`)
	for k = #strikes - 3, #strikes do
		local gap = strikes[k][1] - strikes[k - 1][1]
		assert(math.abs(gap - PARAMS.runStride) < 0.5, `strike {k}: gap {gap}, expected {PARAMS.runStride}`)
		assert(strikes[k][2] ~= strikes[k - 1][2], `strike {k}: the same foot struck twice`)
	end
end)

test("the stride grows from walk to run speed and stops there", function()
	equal(Gait.strideAt(PARAMS, 10), PARAMS.stride, "slow")
	equal(Gait.strideAt(PARAMS, 24), PARAMS.stride, "walk")
	equal(Gait.strideAt(PARAMS, 28), (PARAMS.stride + PARAMS.runStride) / 2, "halfway")
	equal(Gait.strideAt(PARAMS, 40), PARAMS.runStride, "past run speed")
end)

test("slow steps are shorter, never below settle", function()
	equal(Gait.reach(PARAMS, 24), 12 * 0.6, "full speed")
	equal(Gait.reach(PARAMS, 12), 12 * 0.6 / 2, "half speed")
	equal(Gait.reach(PARAMS, 0), PARAMS.settle, "standing")
end)

test("after stopping, a foot left behind steps back under its hip", function()
	local state = Gait.new(homesAt(0))
	state.feet[1].z = 5 -- left behind by a turn or a stop
	local struck: number? = nil
	for _ = 1, 120 do
		struck = struck or Gait.step(state, homesAt(0), 0, 0, 1 / 60, PARAMS)
	end
	equal(struck, 1, "foot 1 struck")
	assert(math.abs(state.feet[1].z) < 1e-6, "foot 1 back home")
end)

test("during a dash no foot lifts off", function()
	local state = Gait.new(homesAt(0))
	for frame = 1, 60 do
		local z = -frame
		equal(Gait.step(state, homesAt(z), 0, -60, 1 / 60, PARAMS, false), nil, "strike")
	end
	equal(state.feet[1].swing, nil, "foot 1 planted")
	equal(state.feet[2].swing, nil, "foot 2 planted")
end)

test("height: a heavy step, not a hop", function()
	local foot: Gait.Foot = { x = 0, z = 0, swing = nil, fromX = 0, fromZ = 0, duration = 0.3 }
	local function at(s: number): number
		foot.swing = s
		return Gait.height(foot, PARAMS)
	end
	foot.swing = nil
	equal(Gait.height(foot, PARAMS), 0, "planted")
	equal(at(0), 0, "lift-off")
	equal(at(1), 0, "landing")
	equal(at(PARAMS.liftPeak), PARAMS.lift, "top of the swing")
	-- It peels off with no upward speed and lands moving down fast.
	local h = 1e-4
	assert(at(h) / h < 0.01 * PARAMS.lift, "lift-off is gentle")
	assert((at(1 - h) - at(1)) / h > PARAMS.lift, "landing comes down fast")
	-- Never above the top, never below the ground.
	for k = 0, 100 do
		local y = at(k / 100)
		assert(y >= 0 and y <= PARAMS.lift + 1e-9, `height {y} at {k / 100}`)
	end
	-- A swing half as long lifts half as high.
	foot.duration = PARAMS.liftTime / 2
	equal(at(PARAMS.liftPeak), PARAMS.lift / 2, "a quick swing lifts less")
end)

TestKit.finish()
