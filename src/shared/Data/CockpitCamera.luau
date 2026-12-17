--!strict
-- Cockpit camera numbers (docs/combate-controles.md, "Cámara y punto de mira").

local CockpitCamera = {
	FIELD_OF_VIEW = 80, -- degrees, vertical
	ZOOM_FIELD_OF_VIEW = 50,
	ZOOM_SENSITIVITY = 0.6, -- look sensitivity while zoomed, as a share of the normal one
	ZOOM_TIME = 0.15, -- seconds to zoom in or out (Quad, 90 to 240 ms: docs/ui-ux.md)
	-- The cockpit eye sits ahead of the Frame's solid Root, so against a wall it would be
	-- inside it and see and shoot through (found by RAccess17 in the 2-player test, 2026-12-17).
	-- It stops this many studs short of any wall between the Root and it instead.
	EYE_CLEARANCE = 1,
}

return table.freeze(CockpitCamera)
