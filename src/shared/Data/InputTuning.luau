--!strict
-- Input numbers outside the simulation (docs/combate-controles.md, "Controles en PC, mando y
-- táctil"; docs/ui-ux.md, "Táctil"): touch controls, the gamepad run toggle and the input
-- contexts' priorities. The bindings themselves live in Simulation/CombatInputs.

local InputTuning = {}

-- Touch joystick, at the 1920 x 1080 HUD reference.
InputTuning.STICK_RADIUS = 112 -- how far the knob travels from the center
InputTuning.STICK_DEADZONE = 0.12 -- fraction of the radius that still reads as zero
-- Pushing the stick past this fraction of its travel runs (the ring at the edge marks it), so
-- the weapon never lowers by accident.
InputTuning.RUN_THRESHOLD = 0.9

-- Gamepad: L3 toggles the run; letting the stick go below this cuts it.
InputTuning.RUN_TOGGLE_RELEASE = 0.2

-- Dragging a free finger, or the fire button, turns the camera: radians per HUD pixel at the
-- reference height (a phone's smaller screen turns the same angle for the same thumb travel).
InputTuning.TOUCH_LOOK_SENSITIVITY = 0.0045

-- No touch target smaller than this many real pixels (docs/ui-ux.md, "Táctil").
InputTuning.MIN_TOUCH_TARGET = 48

-- Context priorities. Combat (CombatInputs.PRIORITY = 2000) sits above the default PlayerScripts
-- contexts; the menu sits above combat and sinks its keys while a menu is open; the base on foot
-- is its own context, only on while out of the Frame.
InputTuning.MENU_PRIORITY = 3000
InputTuning.CLIENT_COMBAT_PRIORITY = 2100
InputTuning.BASE_PRIORITY = 1500

return table.freeze(InputTuning)
