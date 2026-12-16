--!strict
-- The run's stance (docs/combate-controles.md, "Correr"): running, the Frame drops into a
-- soldier's run, the torso leaning forward over the hips and the whole body lower, so the legs
-- reach further. It eases in and out over `blendTime` from the Running attribute alone, so the
-- server can tilt the chassis and arm hitboxes exactly as every screen draws them
-- (CombatService keeps the blend in its rewind history; LegsController and MechaFxController
-- draw it). The torso's twist with the steps is drawn only (Logic/BodySway).

export type Params = {
	blendTime: number, -- seconds to ease fully into or out of the run
	lean: number, -- radians the torso leans forward, about the hip
	drop: number, -- studs the body sinks
}

local RunPose = {}

-- Moves the blend toward 1 while running and toward 0 otherwise, at a constant rate, so every
-- machine reaches the same value whatever its frame rate.
function RunPose.blend(current: number, running: boolean, dt: number, params: Params): number
	local rate = if params.blendTime > 0 then dt / params.blendTime else math.huge
	if running then
		return math.min(1, current + rate)
	end
	return math.max(0, current - rate)
end

-- How far into the stance `blend` is, 0 to 1, eased at both ends so the torso settles into
-- the run instead of snapping.
function RunPose.ease(blend: number): number
	local t = math.clamp(blend, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The stance at `blend`: (lean in radians, positive forward; drop in studs).
function RunPose.shape(blend: number, params: Params): (number, number)
	local s = RunPose.ease(blend)
	return params.lean * s, params.drop * s
end

return RunPose
