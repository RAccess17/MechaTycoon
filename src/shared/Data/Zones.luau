--!strict
-- Places to fight outside the missions, entered from the base (RAccess17, 2026-12-21: two entrances,
-- two zones). ZoneService runs them.

local Zones = {}

export type Name = "Arena" | "Range" | "DevRoom"

export type Zone = {
	read folder: string, -- in the Workspace, with a SpawnLocation at each landing point
	read title: string,
	read asset: string?, -- under Assets, cloned at the start; nil for one that lives in the place
	read dev: boolean, -- for the accounts of Data/DevAccess only, and only where it lets commands run
}

Zones.ZONES = table.freeze({
	-- Every player against every player, on the Phase 0 test arena. Phase 2 gives PvP its own place.
	Arena = table.freeze({ folder = "ArenaPrueba", title = "ARENA PVP", asset = nil :: string?, dev = false }),
	-- The firing range, open to everyone (RAccess17, 2026-12-22): standing Frames that take every hit and
	-- are never hurt, to try a build before a mission. Nobody there hurts anybody.
	Range = table.freeze({ folder = "SalaPruebas", title = "CAMPO DE TIRO", asset = "Base/DevRoom", dev = false }),
	-- For the accounts of Data/DevAccess, never in the live game: open ground on every side, ruled by the
	-- /debug command and the panel (RAccess17, 2026-12-24; DebugService builds it).
	DevRoom = table.freeze({ folder = "AreaDebug", title = "ÁREA DE DEBUG", asset = nil :: string?, dev = true }),
}) :: { [string]: Zone }

-- On the Player: the zone they are in.
Zones.ATTRIBUTE = "Zone"

-- The arena's terminal: a model of ours next to the deploy pad, and where it stands. Its prompt goes
-- on its Attachment GATE_SPOT.
Zones.GATE_ASSET = "Base/ArenaGate"
Zones.GATE_AT = table.freeze({ x = 27, z = 380, yaw = 90 })
Zones.GATE_SPOT = "Aviso"
Zones.GATE_CODE = "ARN-01"

-- The range's entrance, its sign in the map; for a development account it leads to the DevRoom.
Zones.RANGE_SIGN = "CampoTiroCartel"
Zones.RANGE_CODE = "CDT-01"
Zones.PROMPT_HEIGHT = 4
Zones.REACH = 14 -- studs

-- The practice Frames: what each wears, how far ahead of the landing point it stands, how far aside and
-- what it does.
Zones.TARGETS = table.freeze({
	table.freeze({ chassis = "chassis_medium_osric", ahead = 70, aside = -28, mode = "Still" }),
	table.freeze({ chassis = "chassis_light_kestrel", ahead = 110, aside = 6, mode = "Strafe" }),
	table.freeze({ chassis = "chassis_heavy_vardek", ahead = 150, aside = 40, mode = "Still" }),
})

-- And its drones, that go around a point `radius` studs away, and a turret; none of them shoots. One
-- shot down comes back ENEMY_RESPAWN seconds later.
Zones.TARGET_ENEMIES = table.freeze({
	table.freeze({ kind = "Drone", ahead = 60, aside = 45, radius = 0 }),
	table.freeze({ kind = "Drone", ahead = 100, aside = -55, radius = 18 }),
	table.freeze({ kind = "Drone", ahead = 190, aside = 0, radius = 32 }),
	table.freeze({ kind = "Turret", ahead = 210, aside = -60, radius = 0 }),
})
Zones.ENEMY_RESPAWN = 3

-- The debug area: a square of open ground, its middle and its side in studs, far enough from the rest for
-- neither to be drawn from the other. A line every GRID studs, and the distance written every MARK.
Zones.DEBUG = table.freeze({ x = -2400, z = 0, side = 1200, grid = 50, mark = 100 })

-- New bots stand this far ahead of the pilot, this far apart.
Zones.BOT_AHEAD = 60
Zones.BOT_APART = 26

return table.freeze(Zones)
