--!strict
-- When a Frame holds its weapon in Rest or Fire (docs/direccion-arte.md, "Armas a dos manos"), as a blend
-- from 0 (Rest) to 1 (Fire). It is up unless the Frame runs or its pilot stands at ease (RAccess17, 2026-12-24;
-- it used to go down after each burst). It only depends on the Frame's state, so the server (hitboxes in the
-- rewind) and every client (the drawn arms) get the same pose.

local WeaponPoses = require("../Data/WeaponPoses")

local WeaponPose = {}

WeaponPose.REST = 0
WeaponPose.FIRE = 1

export type State = {
	from: number,
	to: number,
	startedAt: number,
	duration: number,
	alpha: number,
}

function WeaponPose.new(): State
	return {
		from = WeaponPose.FIRE,
		to = WeaponPose.FIRE,
		startedAt = 0,
		duration = 0,
		alpha = WeaponPose.FIRE,
	}
end

-- Quad Out: fast start, soft landing.
function WeaponPose.ease(progress: number): number
	local p = math.clamp(progress, 0, 1)
	return 1 - (1 - p) * (1 - p)
end

-- Advances `state` to `now` and returns the blend. `lowered` (FrameSimulation.weaponCarried: running, a run-dash
-- or its stabilization, or at ease) drops the weapon to Rest, where it cannot fire. It rises again over
-- READY_TIME, the time the simulation takes to let it fire, so it is ready exactly when it looks ready.
function WeaponPose.step(state: State, lowered: boolean, now: number): number
	local target = if lowered then WeaponPose.REST else WeaponPose.FIRE
	if target ~= state.to then
		-- An interrupted move takes only the time its remaining distance needs.
		local full = if lowered then WeaponPoses.LOWER_TIME else WeaponPoses.READY_TIME
		state.from = state.alpha
		state.to = target
		state.startedAt = now
		state.duration = full * math.abs(target - state.alpha)
	end

	local progress = if state.duration > 0 then (now - state.startedAt) / state.duration else 1
	state.alpha = state.from + (state.to - state.from) * WeaponPose.ease(progress)
	return state.alpha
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
