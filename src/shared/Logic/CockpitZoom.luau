--!strict
-- The cockpit zoom (docs/combate-controles.md, "Zoom"): held with the mouse, toggled on
-- gamepad and touch. Eases the field of view from 80 to 50 degrees and the look
-- sensitivity to 60 % over ZOOM_TIME with a Quad Out curve. Camera only: the simulation and
-- the shot never read it.

local CockpitCamera = require("../Data/CockpitCamera")

local CockpitZoom = {}

export type State = {
	zoomed: boolean,
	wasDown: boolean,
	progress: number, -- 0 (no zoom) to 1 (full zoom), linear in time
}

function CockpitZoom.new(): State
	return { zoomed = false, wasDown = false, progress = 0 }
end

-- Advances the zoom by `dt` with the Zoom button `down`. With `toggle`, each press flips it;
-- without, it lasts while the button is held. Returns the eased amount, 0 to 1.
function CockpitZoom.step(state: State, down: boolean, toggle: boolean, dt: number): number
	if toggle then
		if down and not state.wasDown then
			state.zoomed = not state.zoomed
		end
	else
		state.zoomed = down
	end
	state.wasDown = down
	local target = if state.zoomed then 1 else 0
	local delta = dt / CockpitCamera.ZOOM_TIME
	state.progress = if target > state.progress
		then math.min(target, state.progress + delta)
		else math.max(target, state.progress - delta)
	local p = state.progress
	return 1 - (1 - p) * (1 - p) -- Quad Out
end

function CockpitZoom.fieldOfView(amount: number): number
	return CockpitCamera.FIELD_OF_VIEW + (CockpitCamera.ZOOM_FIELD_OF_VIEW - CockpitCamera.FIELD_OF_VIEW) * amount
end

function CockpitZoom.sensitivity(amount: number): number
	return 1 + (CockpitCamera.ZOOM_SENSITIVITY - 1) * amount
end

-- Whether a part, by the name of the Frame child it belongs to, stays visible to its pilot.
function CockpitZoom.visibleFromCockpit(frameChild: string): boolean
	return table.find(CockpitCamera.VISIBLE_FROM_COCKPIT, frameChild) ~= nil
end

return table.freeze(CockpitZoom)
