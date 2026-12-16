--!strict
-- Cockpit camera numbers (docs/combate-controles.md, "Cámara y punto de mira").

local CockpitCamera = {
	FIELD_OF_VIEW = 80, -- degrees, vertical
	ZOOM_FIELD_OF_VIEW = 50,
	ZOOM_SENSITIVITY = 0.6, -- look sensitivity while zoomed, as a share of the normal one
	ZOOM_TIME = 0.15, -- seconds to zoom in or out (Quad, 90 to 240 ms: docs/ui-ux.md)
}

return table.freeze(CockpitCamera)
