--!strict
local BodySway = require("../src/shared/Logic/BodySway")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local PARAMS: BodySway.Params = {
	sink = 0.25,
	swayShare = 0.35,
	roll = math.rad(2),
	yaw = math.rad(8),
	thump = 8,
	pelvisFrequency = 10,
	pelvisDamping = 1,
	liftFrequency = 2.5,
	torsoFrequency = 3,
	torsoDamping = 0.45,
	torsoFollow = 0.8,
	lean = math.rad(0.12),
	leanMax = math.rad(4),
	turnLag = math.rad(2.5),
	turnLagMax = math.rad(6),
	runTwist = math.rad(6),
}

local function input(): BodySway.Input
	return {
		swingSide = nil,
		swing = 0,
		pace = 0,
		struck = false,
		accelForward = 0,
		turnRate = 0,
		stagger = 0,
		support = nil,
		phase = 0,
		stepTime = 0.5,
		omega = math.sqrt(196.2 / 14.6), -- a Biped's pelvis under Roblox gravity
		velocityX = 0,
		velocityZ = 0,
		run = 0,
		drop = 0,
	}
end

-- One step of a straight walk forward (-z) at 24 studs/s on the foot `support` studs out.
local function stepping(support: number, phase: number): BodySway.Input
	local i = input()
	i.pace, i.support, i.phase, i.velocityZ = 1, support, phase, -24
	return i
end

local function run(state: BodySway.State, i: BodySway.Input, seconds: number): BodySway.Pose
	local pose = BodySway.step(state, i, 0, PARAMS)
	for _ = 1, math.floor(seconds * 60) do
		pose = BodySway.step(state, i, 1 / 60, PARAMS)
	end
	return pose
end

local function near(actual: number, expected: number, label: string, tolerance: number?)
	if math.abs(actual - expected) > (tolerance or 1e-3) then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

test("standing still, the body rests", function()
	local pose = run(BodySway.new(), input(), 2)
	for key, value in pose :: any do
		near(value, 0, key)
	end
end)

test("walking, the pelvis holds one sunk height through the steps", function()
	local i = input()
	i.pace = 1
	near(select(2, BodySway.pelvisTarget(i, PARAMS)), -PARAMS.sink, "both feet down")
	i.swingSide = 1
	for _, s in { 0, 0.25, 0.5, 0.75, 1 } do
		i.swing = s
		near(select(2, BodySway.pelvisTarget(i, PARAMS)), -PARAMS.sink, `swing {s}`)
	end
end)

test("no hop: strikes drop the body and it never rises past its walking height", function()
	local state = BodySway.new()
	local i = input()
	i.pace = 1
	run(state, i, 2) -- settled at the walking height
	local highestPelvis, highestTorso, lowest = -math.huge, -math.huge, 0
	for frame = 1, 60 * 4 do
		i.struck = frame % 30 == 0 -- a foot strike every 0.5 s
		i.swingSide = if (frame // 30) % 2 == 0 then 1 else -1
		i.swing = (frame % 30) / 30
		local pose = BodySway.step(state, i, 1 / 60, PARAMS)
		highestPelvis = math.max(highestPelvis, pose.pelvisY)
		highestTorso = math.max(highestTorso, pose.torsoY)
		lowest = math.min(lowest, pose.pelvisY)
	end
	assert(highestPelvis <= -PARAMS.sink + 1e-3, `the pelvis rose to {highestPelvis}`)
	assert(highestTorso <= -PARAMS.sink * PARAMS.torsoFollow + 1e-3, `the torso rose to {highestTorso}`)
	assert(lowest < -PARAMS.sink - 0.05, `each strike drops the pelvis (lowest {lowest})`)
end)

test("the pendulum: the body swings out over the support foot and back by each strike", function()
	local i = stepping(-4, 0) -- the left foot carries this step
	near((BodySway.pendulum(i)), 0, "in the middle at the strike")
	i.phase = 1
	near((BodySway.pendulum(i)), 0, "back in the middle at the next strike")
	i.phase = 0.5
	local half = i.omega * i.stepTime / 2
	near((BodySway.pendulum(i)), -4 * (1 - 1 / math.cosh(half)), "furthest out over the foot at mid-step")
	-- It lingers over the foot and crosses the middle fast, unlike a sine.
	local quarter = BodySway.pendulum(stepping(-4, 0.25))
	local peak = BodySway.pendulum(i)
	assert(quarter / peak > math.sin(math.pi / 4), `at a quarter step it is {quarter / peak} of the way out`)
	local x = BodySway.pelvisTarget(i, PARAMS)
	near(x, PARAMS.swayShare * peak, "only swayShare of it is drawn")
end)

test("the pendulum hands over smoothly from one foot to the other", function()
	local h = 1e-4
	local endSlope = ((BodySway.pendulum(stepping(-4, 1))) - (BodySway.pendulum(stepping(-4, 1 - h)))) / h
	local startSlope = ((BodySway.pendulum(stepping(4, h))) - (BodySway.pendulum(stepping(4, 0)))) / h
	near(endSlope, startSlope, "same sideways speed across the strike", 1e-2)
end)

test("wider feet and slower steps sway more", function()
	local base = BodySway.pendulum(stepping(-4, 0.5))
	assert(BodySway.pendulum(stepping(-5, 0.5)) < base, "wider")
	local slow = stepping(-4, 0.5)
	slow.stepTime = 0.8
	assert(BodySway.pendulum(slow) < base, "slower")
end)

test("along the travel the body runs ahead before mid-step and behind after", function()
	local function along(phase: number): number
		local _, z = BodySway.pendulum(stepping(-4, phase))
		return -z -- forward is -z
	end
	near(along(0), 0, "at the strike")
	near(along(0.5), 0, "over the foot")
	near(along(1), 0, "at the next strike")
	assert(along(0.25) > 0, "ahead early in the step")
	assert(along(0.75) < 0, "behind late in the step")
	assert(math.abs(along(0.25)) < 0.5, `a small surge, {along(0.25)} studs`)
end)

test("standing still or before any step, nothing sways", function()
	local i = stepping(-4, 0.5)
	i.pace = 0
	local x, _, z = BodySway.pelvisTarget(i, PARAMS)
	near(x, 0, "standing x")
	near(z, 0, "standing z")
	i.pace, i.support = 1, nil
	local x2, _, z2 = BodySway.pelvisTarget(i, PARAMS)
	near(x2, 0, "no support x")
	near(z2, 0, "no support z")
end)

test("the swinging side drops", function()
	local i = input()
	i.pace, i.swingSide, i.swing = 1, 1, 0.5
	assert(select(4, BodySway.pelvisTarget(i, PARAMS)) < 0, "the right side drops")
	i.swingSide = -1
	assert(select(4, BodySway.pelvisTarget(i, PARAMS)) > 0, "the left side drops")
end)

test("the hips turn with the feet at once; the torso does not turn with them", function()
	local state = BodySway.new()
	local i = input()
	i.pace, i.stagger = 1, 0.5 -- right foot half a step ahead
	local pose = BodySway.step(state, i, 1 / 60, PARAMS)
	near(pose.pelvisYaw, PARAMS.yaw * 0.5, "right hip forward, no lag")
	near(pose.torsoYaw, 0, "the torso holds its heading")
	i.stagger = -3
	near(BodySway.step(state, i, 1 / 60, PARAMS).pelvisYaw, -PARAMS.yaw, "capped")
end)

test("running, the torso twists against the hips at once and the body sinks", function()
	local state = BodySway.new()
	local i = input()
	i.pace, i.stagger, i.run, i.drop = 1, 0.5, 1, 1.4 -- right foot half a stride ahead
	local pose = BodySway.step(state, i, 1 / 60, PARAMS)
	assert(pose.pelvisYaw > 0, "the right hip leads")
	near(pose.torsoYaw, -PARAMS.runTwist * 0.5, "the left shoulder leads, no lag", 1e-3)
	assert(pose.pelvisY < -1.3, `the pelvis sinks with the stance ({pose.pelvisY})`)
	i.run, i.drop = 0, 0
	near(BodySway.step(BodySway.new(), i, 1 / 60, PARAMS).torsoYaw, 0, "walking, no twist")
end)

test("the torso tilts against the pelvis's roll", function()
	local state = BodySway.new()
	local i = input()
	i.pace, i.swingSide, i.swing = 1, 1, 0.5
	local pose = run(state, i, 1)
	assert(pose.pelvisRoll < 0 and pose.torsoRoll > 0, `pelvis {pose.pelvisRoll}, torso {pose.torsoRoll}`)
end)

test("a foot strike thumps the pelvis down", function()
	local state = BodySway.new()
	local i = input()
	i.pace, i.struck = 1, true
	local pose = BodySway.step(state, i, 1 / 60, PARAMS)
	assert(state.pelvisY.v < 0, "moving down")
	assert(pose.pelvisY < 0, "below rest")
end)

test("the torso's height lags the pelvis; its lean arrives late and overshoots", function()
	local state = BodySway.new()
	local i = input()
	i.pace = 1
	local first = BodySway.step(state, i, 1 / 60, PARAMS)
	assert(first.torsoY > first.pelvisY, "the torso lags the pelvis")
	local leaned = BodySway.new()
	local j = input()
	j.accelForward = 10
	local target = -PARAMS.lean * 10
	local most = 0
	for _ = 1, 180 do
		most = math.min(most, BodySway.step(leaned, j, 1 / 60, PARAMS).torsoPitch)
	end
	assert(most < target - 1e-4, `the lean overshoots past {target}, most {most}`)
	near(leaned.torsoPitch.x, target, "settles", 1e-3)
end)

test("the torso leans into acceleration and back when braking", function()
	local i = input()
	i.accelForward = 20
	assert(run(BodySway.new(), i, 1).torsoPitch < 0, "leans forward")
	i.accelForward = -20
	assert(run(BodySway.new(), i, 1).torsoPitch > 0, "leans back")
	i.accelForward = 1000
	near(run(BodySway.new(), i, 3).torsoPitch, -PARAMS.leanMax, "capped", 0.002)
end)

test("in a turn the torso stays behind", function()
	local i = input()
	i.turnRate = 1 -- turning left
	local yaw = run(BodySway.new(), i, 2).torsoYaw
	assert(yaw < 0, "turned right of the legs: behind the turn")
	i.turnRate = 100
	near(run(BodySway.new(), i, 3).torsoYaw, -PARAMS.turnLagMax, "capped", 0.002)
end)

test("at a low frame rate the sway stays put: no slow build-up", function()
	-- 30 fps (a phone, or a Studio window in the background) and slower, which the step clamps
	-- to 1/30 s: the 5 Hz pelvis spring grew without end there.
	for _, dt in { 1 / 30, 1 / 20, 1 / 10 } do
		local state = BodySway.new()
		local i = input()
		i.pace = 1
		local biggest = 0
		local steps = math.floor(120 / dt)
		for frame = 1, steps do
			local t = frame * dt
			local stepIndex = math.floor(t / 0.45)
			i.swingSide = if stepIndex % 2 == 0 then 1 else -1
			i.swing = (t % 0.45) / 0.45
			i.struck = math.floor((t - dt) / 0.45) ~= stepIndex
			i.stagger = math.sin(t * math.pi / 0.45)
			i.support = if stepIndex % 2 == 0 then -4 else 4
			i.phase, i.stepTime, i.velocityZ = (t % 0.45) / 0.45, 0.45, -24
			local pose = BodySway.step(state, i, dt, PARAMS)
			if frame > steps / 2 then
				for _, value in pose :: any do
					biggest = math.max(biggest, math.abs(value))
				end
			end
		end
		assert(biggest < 1, `dt {dt}: the sway reached {biggest}`)
	end
end)

test("a long hitch does not launch the body", function()
	local state = BodySway.new()
	local i = input()
	i.pace, i.accelForward = 1, 50
	local pose = BodySway.step(state, i, 2, PARAMS)
	assert(math.abs(pose.torsoPitch) <= PARAMS.leanMax, "pitch stays sane")
	equal(math.abs(pose.pelvisY) < 1, true, "pelvis stays near")
end)

test("tracking: speeding up forward reads as forward acceleration, turning left as a positive turn", function()
	local motion = BodySway.newMotion()
	local dt = 1 / 60
	local z, speed = 0, 0
	for _ = 1, 30 do -- half a second into a 30 studs/s² start
		speed = math.min(speed + 30 * dt, 20)
		z -= speed * dt -- forward is -Z
		BodySway.track(motion, 0, z, 0, -1, dt, 10, 8)
	end
	assert(motion.accel > 10, `accel {motion.accel}`)
	assert(motion.forward > 8, `forward {motion.forward}`)
	local heading = 0
	for _ = 1, 60 do
		heading += 1 * dt -- 1 rad/s to the left
		BodySway.track(motion, 0, z, -math.sin(heading), -math.cos(heading), dt, 10, 8)
	end
	assert(math.abs(motion.turn - 1) < 0.05, `turn {motion.turn}`)
end)

test("inertia leans the torso the way step does, at any frame rate", function()
	local a, b = BodySway.new(), BodySway.new()
	local pitchA, yawA, pitchB, yawB = 0, 0, 0, 0
	for _ = 1, 60 do
		pitchA, yawA = BodySway.inertia(a, 20, 1, 1 / 60, PARAMS)
	end
	for _ = 1, 30 do
		pitchB, yawB = BodySway.inertia(b, 20, 1, 1 / 30, PARAMS)
	end
	assert(pitchA < 0 and yawA < 0, "leans forward and lags right behind a left turn")
	assert(math.abs(pitchA - pitchB) < math.rad(0.3), `pitch {math.deg(pitchA)} vs {math.deg(pitchB)}`)
	assert(math.abs(yawA - yawB) < math.rad(0.3), `yaw {math.deg(yawA)} vs {math.deg(yawB)}`)
	local state, i = BodySway.new(), input()
	i.accelForward, i.turnRate = 20, 1
	local pose
	for _ = 1, 60 do
		pose = BodySway.step(state, i, 1 / 60, PARAMS)
	end
	equal(pose.torsoPitch, pitchA, "same pitch as step")
	equal(pose.torsoYaw, yawA, "same yaw as step")
end)

TestKit.finish()
