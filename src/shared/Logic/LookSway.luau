--!strict
-- The weight of the arms and weapon when the pilot turns (asked by RAccess17 on 2026-12-21: the
-- weapon should move with the camera to feel heavy). Turning, they trail behind the view and come
-- back when the turn stops; turning sideways they also bank a little. Numbers in
-- Data/GameFeel.LOOK_SWAY.
-- The turn rate comes from the camera's own yaw and pitch, which the client sets every frame from
-- the mouse, stick or finger, eased so uneven mouse deltas do not shake the weapon; never from the
-- Frame's measured rotation, which arrives in physics steps.
-- Pure functions, tested with Lune (tests/LookSway.spec.luau).

local LookSway = {}

export type Params = {
	read lag: number, -- radians of trail per radian/s of turn
	read max: number, -- at most this many radians, each axis
	read rateEase: number, -- 1/s: how fast the measured turn rate is followed
	read ease: number, -- 1/s: how fast the weapon reaches its trail and comes back
	read roll: number, -- share of the sideways trail turned into bank
	read snap: number, -- a jump bigger than this (radians in one frame) is a reset, not a turn
}

export type State = {
	lastYaw: number?,
	lastPitch: number?,
	yawRate: number,
	pitchRate: number,
	yaw: number, -- current trail, radians
	pitch: number,
}

function LookSway.new(): State
	return { lastYaw = nil, lastPitch = nil, yawRate = 0, pitchRate = 0, yaw = 0, pitch = 0 }
end

local function approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

-- Advances the trail with the view at (yaw, pitch) this frame. Returns the weapon's yaw and pitch
-- offsets and its roll, radians, in the eye's space: opposite to the turn.
function LookSway.step(state: State, yaw: number, pitch: number, dt: number, params: Params): (number, number, number)
	local lastYaw, lastPitch = state.lastYaw, state.lastPitch
	state.lastYaw, state.lastPitch = yaw, pitch
	if dt <= 0 or lastYaw == nil or lastPitch == nil then
		return state.yaw, state.pitch, state.yaw * params.roll
	end
	local dYaw, dPitch = yaw - lastYaw, pitch - lastPitch
	if math.abs(dYaw) > params.snap or math.abs(dPitch) > params.snap then
		dYaw, dPitch = 0, 0 -- the view was set, not turned (a respawn)
	end
	state.yawRate = approach(state.yawRate, dYaw / dt, params.rateEase, dt)
	state.pitchRate = approach(state.pitchRate, dPitch / dt, params.rateEase, dt)
	local wantYaw = math.clamp(-state.yawRate * params.lag, -params.max, params.max)
	local wantPitch = math.clamp(-state.pitchRate * params.lag, -params.max, params.max)
	state.yaw = approach(state.yaw, wantYaw, params.ease, dt)
	state.pitch = approach(state.pitch, wantPitch, params.ease, dt)
	return state.yaw, state.pitch, state.yaw * params.roll
end

return LookSway
