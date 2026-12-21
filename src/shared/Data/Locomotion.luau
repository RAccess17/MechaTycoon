--!strict
-- Movement numbers by leg type and chassis class (docs/combate-controles.md,
-- "Movimiento del Armazón"). Starting values to tune in Phase 0 playtests.

export type LegsType = "Biped" | "Digitigrade" | "Reinforced"
export type ChassisClass = "Light" | "Medium" | "Heavy"

export type LegsLocomotion = {
	walkSpeed: number, -- studs/s
	runSpeed: number, -- studs/s
	dashCharges: number,
	dashDistance: number, -- studs
	dashRecharge: number, -- seconds per charge
	jumpHeight: number, -- studs
	carryCapacity: number, -- "Carga": weight the legs carry before slowing down
}

export type ChassisLocomotion = {
	-- Multiplies the legs' speed and the dash recharge rate (higher = faster recharge).
	speedMultiplier: number,
	turnRate: number, -- degrees/s the legs follow the camera
}

local Locomotion = {}

Locomotion.Legs = table.freeze({
	Biped = table.freeze({
		walkSpeed = 24,
		runSpeed = 32,
		dashCharges = 2,
		dashDistance = 24,
		dashRecharge = 4,
		jumpHeight = 8,
		carryCapacity = 82,
	}),
	Digitigrade = table.freeze({
		walkSpeed = 29,
		runSpeed = 38,
		dashCharges = 3,
		dashDistance = 18,
		dashRecharge = 3,
		jumpHeight = 12,
		carryCapacity = 65,
	}),
	Reinforced = table.freeze({
		walkSpeed = 20,
		runSpeed = 26,
		dashCharges = 1,
		dashDistance = 24,
		dashRecharge = 5,
		jumpHeight = 5,
		carryCapacity = 120,
	}),
}) :: { [LegsType]: LegsLocomotion }

-- Turn rates: 360°/s, "menos en el chasis Pesado" (exact value not in the spec; 270 to tune).
Locomotion.Chassis = table.freeze({
	Light = table.freeze({ speedMultiplier = 1.15, turnRate = 360 }),
	Medium = table.freeze({ speedMultiplier = 1, turnRate = 360 }),
	Heavy = table.freeze({ speedMultiplier = 0.85, turnRate = 270 }),
}) :: { [ChassisClass]: ChassisLocomotion }

-- Shared rules for every Frame.
Locomotion.ACCELERATION_TIME = 0.35 -- 0 to walk speed
Locomotion.BRAKE_TIME = 0.25 -- walk speed to 0
-- Walk to run speed, on a curve (RAccess17's 2PT, 2026-12-21: "a ramp up to top speed", chosen
-- "1 s with a curve" for more weight). The push at each point of the ramp is RUN_RAMP_EDGE of its
-- peak at the start and the end and the full peak halfway: it starts slow, pushes in the middle
-- and settles into top speed, like a motor loading up. Was 0.5 s, linear.
Locomotion.RUN_ACCELERATION_TIME = 1
Locomotion.RUN_RAMP_EDGE = 0.35
Locomotion.DASH_DURATION = 0.3
Locomotion.DASH_DAMAGE_REDUCTION_WINDOW = 0.1 -- 50 % less damage during this part of a dash
Locomotion.RUN_DASH_MIN_RUN_TIME = 0.5 -- at full run speed before a run-dash is allowed
Locomotion.RUN_DASH_DISTANCE_MULTIPLIER = 1.7
Locomotion.RUN_DASH_DURATION = 0.45
Locomotion.RUN_DASH_MAX_ANGLE = 45 -- degrees from forward: forward or diagonal only
-- A jump needs the Frame standing on the floor. The ground sensor sees the floor through the
-- whole fall of a jump (measured in Studio from the 7.8-stud apex down), so a press in mid-air
-- jumped again (found by RAccess17 on 2026-12-17).
Locomotion.JUMP_MAX_VERTICAL_SPEED = 5 -- studs/s, up or down
Locomotion.JUMP_MAX_CLEARANCE = 1 -- studs above the standing height
Locomotion.STABILIZE_DURATION = 0.6 -- after a run-dash: no firing, no Tactical, camera at 50 %
Locomotion.INPUT_BUFFER = 0.15 -- a dash pressed this close to the end of another still fires
Locomotion.MAX_STEP_HEIGHT = 4 -- studs climbed without jumping
Locomotion.OVERWEIGHT_PENALTY_PER_POINT = 0.01
Locomotion.OVERWEIGHT_MAX_PENALTY = 0.3

return Locomotion
