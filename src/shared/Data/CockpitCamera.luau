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
	-- The client moves the Root in 1/240 s physics steps, and a frame holds none, one or two of
	-- them, so following the Root exactly made the view judder when running, at any frame rate
	-- (RAccess17's 2PT, 2026-12-17). The eye moves with the Root's measured velocity every
	-- frame (its steps averaged at EYE_VELOCITY_EASE, 1/s) and closes the gap to the Root at
	-- EYE_FOLLOW (1/s); past EYE_SNAP studs (a respawn, a teleport) it jumps there at once.
	-- Measured, not AssemblyLinearVelocity nor the planned velocity (still full against a wall):
	-- on the client under prediction AssemblyLinearVelocity reads a 60 Hz sawtooth (32, 29.6,
	-- 27.3, 24.9, 22.5, 32 ... running) while the Root itself moves evenly.
	EYE_FOLLOW = 30,
	EYE_VELOCITY_EASE = 20,
	EYE_SNAP = 4,
	-- The step sway and the weapon's run sway pace on the simulation's planned speed, smooth at
	-- top speed, but never above this many times the eye's measured speed, so they stop against
	-- a wall. Reading AssemblyLinearVelocity (the sawtooth above) shook the weapon at 240 FPS.
	STEP_SPEED_SLACK = 1.5,
}

return table.freeze(CockpitCamera)
