--!strict
-- The cockpit's three monitors (docs/ui-ux.md, "Interior de la cabina y marcador"), as a Charm atom:
-- the SurfaceGuis CockpitController keeps on their glass. The HUD draws in them the map (1), the
-- mission (2) and the Modules (3). nil without them, with the cockpit reduced or hidden or on foot:
-- the HUD then draws the map and the mission flat on the view.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local CockpitShock = require(ReplicatedStorage.Shared.Logic.CockpitShock)

local CockpitScreens = {}

export type Screens = {
	read map: SurfaceGui,
	read mission: SurfaceGui,
	read modules: SurfaceGui,
	read cold: boolean, -- Kestrel's light is blue
}

-- Pixels of each glass, in the shape of its part (Assets/Cockpits, Screen1 to Screen3).
CockpitScreens.CANVAS = table.freeze({
	table.freeze({ x = 192, y = 192 }),
	table.freeze({ x = 264, y = 88 }),
	table.freeze({ x = 238, y = 170 }),
})

CockpitScreens.shown = Charm.atom(nil :: Screens?)

-- The big screen the pilot looks through: a clear glass behind the whole cockpit, in any setting.
CockpitScreens.VIEW_HEIGHT = 1080 -- pixels of its canvas; as wide as the view
CockpitScreens.view = Charm.atom(nil :: SurfaceGui?)

-- The last heavy blow the Frame took (CockpitController): read with the clock, never an atom.
CockpitScreens.shock = CockpitShock.new()

return CockpitScreens
