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
	-- The same room for the accounts of Data/DevAccess, with bots and debugging, never in the live game.
	DevRoom = table.freeze({ folder = "SalaPruebas", title = "SALA DE PRUEBAS", asset = "Base/DevRoom", dev = true }),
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

-- New bots stand this far ahead of the pilot, this far apart.
Zones.BOT_AHEAD = 60
Zones.BOT_APART = 26

return table.freeze(Zones)
