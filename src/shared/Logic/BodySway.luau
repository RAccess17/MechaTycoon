--!strict
-- The body's weight while walking (docs/direccion-arte.md, "Reglas de peso": the torso lags in
-- turns; every heavy step lands). The pelvis follows the steps from Logic/Gait: it walks a
-- little sunk, each foot strike drops it and it comes back up slowly, never past its height
-- (a pelvis that rose between steps or rebounded after a strike read as a skip).
--
-- Its sway on the ground comes from the linear inverted pendulum (LIPM) that walking robots
-- use for their center of mass: a mass at height h over the foot that carries it, pushed away
-- from that foot by gravity, x'' = omega^2 (x - p) with omega = sqrt(g / h). A steady walk is
-- the pendulum's periodic orbit, evaluated in closed form rather than integrated (integrated,
-- the pendulum falls over unless the feet are placed to catch it): each step the body swings
-- out over the foot that landed, slows above it and falls back toward the middle, sideways
--     x(tau) = p (1 - cosh(omega tau) / cosh(omega T / 2))
-- with tau the time from mid-step and T the step's length, and forward it is slowest over the
-- foot and fastest between feet. Wider feet or slower steps sway more, as on a real walker;
-- only `swayShare` of it is drawn. The swinging side drops a little and the hips turn with
-- the feet, the hip of the leading foot forward, at once (no spring).
--
-- Running (Logic/RunPose) the pelvis sinks with the body and the torso twists against the
-- hips at every step, the shoulder of the trailing leg forward, as a soldier runs; at once, so
-- the weapon swings with the steps.
--
-- The torso rides on the pelvis's sway and height but not its turn, tilts against its roll,
-- leans into acceleration and back when braking, and stays behind when the Frame turns; those
-- overshoot a little, which reads as inertia. Plain numbers, so Lune can test it; the client
-- turns them into the Pelvis and Waist joints. The lean and the turn lag (BodySway.inertia, from
-- BodySway.track) are the largest of those moves, so the server runs them too, from its own
-- history of the Root, and tilts the hitboxes with them (CombatService); the rest is within
-- GameFeel.BODY_HIT_MARGIN.
--
-- Axes are the legs Root's: x right, y up, z back; pitch about x (negative leans forward),
-- yaw about y, roll about z.

export type Params = {
	sink: number, -- studs the pelvis walks below its standing height at full pace
	swayShare: number, -- share of the pendulum's sway drawn, 0 to 1
	roll: number, -- radians the swinging side drops mid-swing
	yaw: number, -- radians it turns with one foot a full step ahead of the other
	thump: number, -- studs/s of downward speed each foot strike adds to the pelvis
	pelvisFrequency: number, -- Hz of the springs that smooth the pelvis's sway and roll
	pelvisDamping: number, -- their damping ratio, 1 is critical
	liftFrequency: number, -- Hz of the pelvis and torso height: how fast a strike's drop recovers
	torsoFrequency: number,
	torsoDamping: number, -- damping ratio of the torso's lean, turn lag and roll
	torsoFollow: number, -- share of the pelvis offset the torso follows
	lean: number, -- radians of pitch per studs/s² of forward acceleration
	leanMax: number,
	turnLag: number, -- radians of yaw per radian/s of turn rate
	turnLagMax: number,
	runTwist: number, -- radians the torso twists against the hips running, a full stride's split
}

export type Spring = { x: number, v: number }

export type State = {
	pelvisX: Spring,
	pelvisY: Spring,
	pelvisZ: Spring,
	pelvisRoll: Spring,
	torsoX: Spring,
	torsoY: Spring,
	torsoZ: Spring,
	torsoRoll: Spring,
	torsoPitch: Spring,
	torsoYaw: Spring,
}

export type Input = {
	swingSide: number?, -- side of the foot in the air (-1 left, 1 right), nil with both down
	swing: number, -- its swing progress, 0 to 1
	pace: number, -- 0 standing to 1 at walk speed and faster
	struck: boolean, -- a foot planted this frame
	accelForward: number, -- studs/s², positive speeding up forward
	turnRate: number, -- radians/s about y, positive turning left
	stagger: number, -- -1 to 1: how far the right foot is ahead of the left; 1 is a full stride's split
	support: number?, -- studs right of the middle of the foot that carries this step, nil before any
	phase: number, -- 0 at the strike that began this step, 1 at the next
	stepTime: number, -- seconds from strike to strike
	omega: number, -- the pendulum's rate, sqrt(gravity / pelvis height), 1/s
	velocityX: number, -- the body's velocity, studs/s
	velocityZ: number,
	run: number, -- 0 to 1: how far into the run's stance (Logic/RunPose.shape)
	drop: number, -- studs the run's stance sinks the body
}

export type Pose = {
	pelvisX: number,
	pelvisY: number,
	pelvisZ: number,
	pelvisRoll: number,
	pelvisYaw: number,
	torsoX: number,
	torsoY: number,
	torsoZ: number,
	torsoRoll: number,
	torsoPitch: number,
	torsoYaw: number,
}

-- How the Frame moves, eased from its position and heading frame to frame (BodySway.track).
export type Motion = {
	lastX: number?, -- position last frame
	lastZ: number,
	vx: number, -- eased velocity, studs/s
	vz: number,
	forward: number, -- forward speed last frame, studs/s
	accel: number, -- eased forward acceleration, studs/s²
	yaw: number?, -- heading last frame, radians
	turn: number, -- eased turn rate, radians/s, positive turning left
}

local BodySway = {}

function BodySway.newMotion(): Motion
	return { lastX = nil, lastZ = 0, vx = 0, vz = 0, forward = 0, accel = 0, yaw = nil, turn = 0 }
end

-- Feeds one frame: the body's horizontal position (`x`, `z`) and its facing (`lookX`, `lookZ`, a unit
-- vector). The velocity eases at `speedEase` and the acceleration and turn rate at `inputEase`
-- (1/s), so a frame's jitter never jolts the body.
function BodySway.track(
	motion: Motion,
	x: number,
	z: number,
	lookX: number,
	lookZ: number,
	dt: number,
	speedEase: number,
	inputEase: number
)
	local lastX = motion.lastX
	if lastX and dt > 0 then
		local k = 1 - math.exp(-speedEase * dt)
		motion.vx += ((x - lastX) / dt - motion.vx) * k
		motion.vz += ((z - motion.lastZ) / dt - motion.vz) * k
	end
	motion.lastX, motion.lastZ = x, z
	local forward = motion.vx * lookX + motion.vz * lookZ
	local yaw = math.atan2(-lookX, -lookZ)
	if dt > 0 then
		local k = 1 - math.exp(-inputEase * dt)
		motion.accel += ((forward - motion.forward) / dt - motion.accel) * k
		if motion.yaw then
			local delta = (yaw - motion.yaw + math.pi) % (2 * math.pi) - math.pi
			motion.turn += (delta / dt - motion.turn) * k
		end
	end
	motion.forward = forward
	motion.yaw = yaw
end

local function spring(): Spring
	return { x = 0, v = 0 }
end

function BodySway.new(): State
	return {
		pelvisX = spring(),
		pelvisY = spring(),
		pelvisZ = spring(),
		pelvisRoll = spring(),
		torsoX = spring(),
		torsoY = spring(),
		torsoZ = spring(),
		torsoRoll = spring(),
		torsoPitch = spring(),
		torsoYaw = spring(),
	}
end

-- Largest omega * h of one integration step. Semi-implicit Euler is stable only while
-- (omega h)^2 + 4 damping (omega h) < 4: the 5 Hz pelvis broke that at 30 fps (a frame of
-- 1/30 s gives 4.03) and its sway grew without end, a little more every step.
local MAX_STEP = 0.5

-- A damped spring pulled toward `target` (semi-implicit Euler in sub-steps short enough to
-- stay stable at any frame rate). A spring that still went non-finite starts over at rest.
function BodySway.pull(s: Spring, target: number, frequency: number, damping: number, dt: number)
	local omega = 2 * math.pi * frequency
	local steps = math.max(1, math.ceil(omega * dt / MAX_STEP))
	local h = dt / steps
	for _ = 1, steps do
		s.v += (omega * omega * (target - s.x) - 2 * damping * omega * s.v) * h
		s.x += s.v * h
	end
	if s.x ~= s.x or s.v ~= s.v or math.abs(s.x) == math.huge or math.abs(s.v) == math.huge then
		s.x, s.v = target, 0
	end
end

-- The pendulum's sway now, before `swayShare` and pace: (x, z) off the middle of the body.
-- Sideways it swings out over the support foot and back to the middle at each strike; along
-- the travel it runs ahead before mid-step and behind after, by as much as constant speed
-- would put it. Both vanish at the strikes, where one step's orbit hands over to the next.
function BodySway.pendulum(input: Input): (number, number)
	local support, period, omega = input.support, input.stepTime, input.omega
	if support == nil or period <= 0 or omega <= 0 then
		return 0, 0
	end
	local tau = (math.clamp(input.phase, 0, 1) - 0.5) * period
	local half = omega * period / 2
	local x = support * (1 - math.cosh(omega * tau) / math.cosh(half))
	local z = 0
	local speed = math.sqrt(input.velocityX ^ 2 + input.velocityZ ^ 2)
	if speed > 1e-6 then
		-- Slowest over the foot (vMin) and covering one step's travel, speed * period.
		local vMin = speed * period * omega / (2 * math.sinh(half))
		local ahead = vMin / omega * math.sinh(omega * tau) - speed * tau
		x += ahead * input.velocityX / speed
		z = ahead * input.velocityZ / speed
	end
	return x, z
end

-- The torso's lean into `accelForward` and its lag behind `turnRate`, advanced by `dt`
-- (clamped like BodySway.step): (pitch, yaw).
function BodySway.inertia(
	state: State,
	accelForward: number,
	turnRate: number,
	dt: number,
	params: Params
): (number, number)
	dt = math.min(dt, 1 / 30)
	local tf, td = params.torsoFrequency, params.torsoDamping
	local pitch = math.clamp(-params.lean * accelForward, -params.leanMax, params.leanMax)
	BodySway.pull(state.torsoPitch, pitch, tf, td, dt)
	local yaw = math.clamp(-params.turnLag * turnRate, -params.turnLagMax, params.turnLagMax)
	BodySway.pull(state.torsoYaw, yaw, tf, td, dt)
	return state.torsoPitch.x, state.torsoYaw.x
end

-- Where the steps put the pelvis now: (x, y, z, roll).
function BodySway.pelvisTarget(input: Input, params: Params): (number, number, number, number)
	local pace = math.clamp(input.pace, 0, 1)
	local y = -params.sink * pace
	local px, pz = BodySway.pendulum(input)
	local share = params.swayShare * pace
	local side = input.swingSide
	if side == nil then
		return px * share, y, pz * share, 0
	end
	-- Positive roll lifts the right side: the swinging side drops.
	local roll = -params.roll * pace * math.sin(math.pi * math.clamp(input.swing, 0, 1)) * side
	return px * share, y, pz * share, roll
end

-- Advances the body by `dt` seconds (clamped, so a hitch never launches it) and returns it.
function BodySway.step(state: State, input: Input, dt: number, params: Params): Pose
	dt = math.min(dt, 1 / 30)
	local px, py, pz, proll = BodySway.pelvisTarget(input, params)
	if input.struck then
		state.pelvisY.v -= params.thump * math.clamp(input.pace, 0, 1)
	end
	local pf, pd = params.pelvisFrequency, params.pelvisDamping
	BodySway.pull(state.pelvisX, px, pf, pd, dt)
	BodySway.pull(state.pelvisY, py, params.liftFrequency, 1, dt)
	BodySway.pull(state.pelvisZ, pz, pf, pd, dt)
	BodySway.pull(state.pelvisRoll, proll, pf, pd, dt)

	local tf, td, follow = params.torsoFrequency, params.torsoDamping, params.torsoFollow
	BodySway.pull(state.torsoX, state.pelvisX.x * follow, tf, td, dt)
	BodySway.pull(state.torsoY, state.pelvisY.x * follow, params.liftFrequency, 1, dt)
	BodySway.pull(state.torsoZ, state.pelvisZ.x * follow, tf, td, dt)
	BodySway.pull(state.torsoRoll, -state.pelvisRoll.x * follow, tf, td, dt)
	BodySway.inertia(state, input.accelForward, input.turnRate, dt, params)

	return {
		pelvisX = state.pelvisX.x,
		pelvisY = state.pelvisY.x - input.drop,
		pelvisZ = state.pelvisZ.x,
		pelvisRoll = state.pelvisRoll.x,
		-- Positive yaw brings the right hip forward.
		pelvisYaw = params.yaw * math.clamp(input.pace, 0, 1) * math.clamp(input.stagger, -1, 1),
		torsoX = state.torsoX.x,
		torsoY = state.torsoY.x,
		torsoZ = state.torsoZ.x,
		torsoRoll = state.torsoRoll.x,
		torsoPitch = state.torsoPitch.x,
		-- The torso's twist runs against the hips': positive stagger turns them right hip forward.
		torsoYaw = state.torsoYaw.x - params.runTwist * math.clamp(input.run, 0, 1) * math.clamp(input.stagger, -1, 1),
	}
end

return BodySway
