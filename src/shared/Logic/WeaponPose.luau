--!strict
-- When a Frame holds its weapon in Rest or Fire (docs/direccion-arte.md, "Armas a dos manos"),
-- as a blend from 0 (Rest) to 1 (Fire). It only depends on the Frame's shot count, so the
-- server (hitboxes in the rewind) and every client (the drawn arms) get the same pose.

local WeaponPoses = require("../Data/WeaponPoses")

local WeaponPose = {}

WeaponPose.REST = 0
WeaponPose.FIRE = 1

export type State = {
	shots: number?, -- last shot count seen; nil until the first step
	lastShotAt: number,
	from: number,
	to: number,
	startedAt: number,
	duration: number,
	alpha: number,
}

function WeaponPose.new(): State
	return {
		shots = nil,
		lastShotAt = -math.huge,
		from = WeaponPose.REST,
		to = WeaponPose.REST,
		startedAt = 0,
		duration = 0,
		alpha = WeaponPose.REST,
	}
end

-- Quad Out: fast start, soft landing.
function WeaponPose.ease(progress: number): number
	local p = math.clamp(progress, 0, 1)
	return 1 - (1 - p) * (1 - p)
end

-- Advances `state` to `now` with the Frame's current shot count and returns the blend.
-- A rising count is a new shot; a falling one is a correction taking back predicted shots,
-- which is followed without counting as a shot. The first count seen is not a shot either.
local function countShots(state: State, shots: number, now: number)
	if state.shots ~= nil and shots > (state.shots :: number) then
		state.lastShotAt = now
	end
	state.shots = shots
end

local function toward(state: State, target: number, now: number, raiseTime: number): number
	if target ~= state.to then
		-- An interrupted move takes only the time its remaining distance needs.
		local full = if target == WeaponPose.FIRE then raiseTime else WeaponPoses.LOWER_TIME
		state.from = state.alpha
		state.to = target
		state.startedAt = now
		state.duration = full * math.abs(target - state.alpha)
	end

	local progress = if state.duration > 0 then (now - state.startedAt) / state.duration else 1
	state.alpha = state.from + (state.to - state.from) * WeaponPose.ease(progress)
	return state.alpha
end

-- `lowered` (Weapon.lowered: running, a run-dash or its stabilization) drops the weapon to Rest
-- at once, even within HOLD of a shot: it cannot fire then anyway.
function WeaponPose.step(state: State, shots: number, now: number, lowered: boolean?): number
	countShots(state, shots, now)
	local firing = now - state.lastShotAt < WeaponPoses.HOLD and not lowered
	return toward(state, if firing then WeaponPose.FIRE else WeaponPose.REST, now, WeaponPoses.RAISE_TIME)
end

-- The own Frame seen from its cockpit (decided by RAccess17 on 2026-12-14): the weapon stays
-- up, toward the crosshair, and drops to Rest only while it is lowered (running, a run-dash or
-- its stabilization), where it cannot fire. It rises again over READY_TIME, the time the
-- simulation takes to let it fire, so it is ready exactly when it looks ready.
function WeaponPose.stepCockpit(state: State, lowered: boolean, now: number): number
	return toward(state, if lowered then WeaponPose.REST else WeaponPose.FIRE, now, WeaponPoses.READY_TIME)
end

-- Splits the pilot's vertical aim (radians, up is positive) between the chassis, which tilts
-- at the hip, and the weapon, which turns around the shoulders. Each part has its limit.
function WeaponPose.splitPitch(pitch: number): (number, number)
	local chassisMax = math.rad(WeaponPoses.AIM_CHASSIS_PITCH)
	local weaponMax = math.rad(WeaponPoses.AIM_WEAPON_PITCH)
	local chassis = math.clamp(pitch, -chassisMax, chassisMax)
	return chassis, math.clamp(pitch - chassis, -weaponMax, weaponMax)
end

return WeaponPose
