--!strict
-- Frame movement rules (docs/combate-controles.md, "Movimiento del Armazón";
-- docs/mechas-y-partes.md, "Capacidad de Reactor y peso"). Pure functions on numbers so
-- the same code runs in BindToSimulation on client and server, and in Lune tests.
-- Horizontal vectors are passed as (x, z) pairs in studs and studs/s.

local Locomotion = require("../Data/Locomotion")

export type Stats = {
	walkSpeed: number,
	runSpeed: number,
	dashCharges: number,
	dashDistance: number,
	dashRecharge: number, -- seconds per charge
	jumpHeight: number,
	turnRate: number, -- degrees/s
	overweightPenalty: number, -- 0 to 0.3
}

local Movement = {}

-- The run ramp's push at progress p (0 walk speed, 1 run speed), relative to its peak.
local function rampPush(p: number): number
	local edge = Locomotion.RUN_RAMP_EDGE
	return edge + (1 - edge) * 4 * p * (1 - p)
end

-- The mean of 1 / rampPush over the ramp (Simpson's rule): scales the push so the whole ramp
-- takes exactly RUN_ACCELERATION_TIME.
local RAMP_SCALE = (function(): number
	local steps = 200
	local sum = 1 / rampPush(0) + 1 / rampPush(1)
	for i = 1, steps - 1 do
		sum += (if i % 2 == 1 then 4 else 2) / rampPush(i / steps)
	end
	return sum / (3 * steps)
end)()

-- Final stats for a Frame. Every point of weight over the legs' carry capacity takes 1 %
-- of speed (max 30 %) and lengthens the dash recharge by the same proportion. The chassis
-- multiplies speed and dash recharge rate. Dash distance and charges never change here.
function Movement.stats(legs: Locomotion.LegsLocomotion, chassis: Locomotion.ChassisLocomotion, weight: number): Stats
	local overweight = math.max(0, weight - legs.carryCapacity)
	local penalty = math.min(Locomotion.OVERWEIGHT_MAX_PENALTY, Locomotion.OVERWEIGHT_PENALTY_PER_POINT * overweight)
	local speedFactor = chassis.speedMultiplier * (1 - penalty)
	return {
		walkSpeed = legs.walkSpeed * speedFactor,
		runSpeed = legs.runSpeed * speedFactor,
		dashCharges = legs.dashCharges,
		dashDistance = legs.dashDistance,
		dashRecharge = legs.dashRecharge / chassis.speedMultiplier * (1 + penalty),
		jumpHeight = legs.jumpHeight,
		turnRate = chassis.turnRate,
		overweightPenalty = penalty,
	}
end

-- Moves the current horizontal velocity toward the target with the Frame's inertia:
-- 0 to walk speed in ACCELERATION_TIME, walk to run in RUN_ACCELERATION_TIME on the run ramp's
-- curve, and walk speed to a stop in BRAKE_TIME. A Frame never starts or stops dead.
function Movement.stepVelocity(
	vx: number,
	vz: number,
	targetX: number,
	targetZ: number,
	stats: Stats,
	dt: number
): (number, number)
	local currentSpeed = math.sqrt(vx * vx + vz * vz)
	local targetSpeed = math.sqrt(targetX * targetX + targetZ * targetZ)

	local rate
	if targetSpeed < currentSpeed then
		rate = stats.walkSpeed / Locomotion.BRAKE_TIME
	elseif currentSpeed >= stats.walkSpeed - 1e-6 then
		local span = stats.runSpeed - stats.walkSpeed
		local progress = if span > 1e-6 then math.clamp((currentSpeed - stats.walkSpeed) / span, 0, 1) else 1
		rate = span / Locomotion.RUN_ACCELERATION_TIME * RAMP_SCALE * rampPush(progress)
	else
		rate = stats.walkSpeed / Locomotion.ACCELERATION_TIME
	end

	local dx, dz = targetX - vx, targetZ - vz
	local distance = math.sqrt(dx * dx + dz * dz)
	local maxChange = rate * dt
	if distance <= maxChange or distance == 0 then
		return targetX, targetZ
	end
	local scale = maxChange / distance
	return vx + dx * scale, vz + dz * scale
end

-- Recharges dash charges one at a time. Returns the new charge count and the progress
-- (seconds) toward the next charge; progress resets when the charges are full.
function Movement.rechargeDash(charges: number, progress: number, stats: Stats, dt: number): (number, number)
	if charges >= stats.dashCharges then
		return stats.dashCharges, 0
	end
	progress += dt
	while progress >= stats.dashRecharge and charges < stats.dashCharges do
		progress -= stats.dashRecharge
		charges += 1
	end
	if charges >= stats.dashCharges then
		return stats.dashCharges, 0
	end
	return charges, progress
end

-- Time spent at full run speed, which a run-dash needs (RUN_DASH_MIN_RUN_TIME).
function Movement.updateRunTime(runTime: number, speed: number, stats: Stats, dt: number): number
	if speed >= stats.runSpeed * 0.98 then
		return runTime + dt
	end
	return 0
end

-- Whether the Frame runs this step (docs/combate-controles.md, "Correr": "Al soltar o disparar,
-- volver a apuntar tarda 0,3 s"). The run button held while moving, and the trigger not held:
-- pulling the trigger cuts the run, and letting it go with the button still held runs again.
-- `move` is the length of the move input, 0 to 1.
function Movement.runs(runHeld: boolean, triggerHeld: boolean, move: number): boolean
	return runHeld and not triggerHeld and move > 0.1
end

-- Whether a dash in this move input direction counts as a run-dash: the Frame has run long
-- enough and the input points forward or diagonally forward. `inputX` is right and
-- `inputY` is forward, as an InputAction Direction2D reports them.
function Movement.isRunDash(runTime: number, inputX: number, inputY: number): boolean
	if runTime < Locomotion.RUN_DASH_MIN_RUN_TIME or inputY <= 0 then
		return false
	end
	local angle = math.deg(math.atan2(math.abs(inputX), inputY))
	return angle <= Locomotion.RUN_DASH_MAX_ANGLE + 1e-6
end

-- Whether a jump press takes off: the ground sensor sees the floor, no dash is running, and the
-- Frame stands on it: at its standing height (`clearance` is how far above it the Frame is, in
-- studs) and neither falling nor rising. The sensor alone sees the floor through a whole jump,
-- so without the last checks a press in mid-air jumped again; the height catches the apex,
-- where the vertical speed passes through 0.
function Movement.canJump(sensesGround: boolean, dashing: boolean, verticalSpeed: number, clearance: number): boolean
	return sensesGround
		and not dashing
		and math.abs(verticalSpeed) <= Locomotion.JUMP_MAX_VERTICAL_SPEED
		and clearance <= Locomotion.JUMP_MAX_CLEARANCE
end

-- Speed (studs/s) and duration (s) of a dash.
function Movement.dashMotion(stats: Stats, runDash: boolean): (number, number)
	if runDash then
		local distance = stats.dashDistance * Locomotion.RUN_DASH_DISTANCE_MULTIPLIER
		return distance / Locomotion.RUN_DASH_DURATION, Locomotion.RUN_DASH_DURATION
	end
	return stats.dashDistance / Locomotion.DASH_DURATION, Locomotion.DASH_DURATION
end

return Movement
