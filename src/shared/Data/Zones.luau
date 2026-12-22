--!strict
-- Places to fight outside the missions, entered from the base (RAccess17, 2026-12-21: two entrances,
-- two zones). ZoneService runs them.

local Zones = {}

export type Name = "Arena" | "DevRoom"

export type Zone = {
	read folder: string, -- in the Workspace, with a SpawnLocation at each landing point
	read title: string,
	read asset: string?, -- under Assets, cloned at the start; nil for one that lives in the place
	read dev: boolean, -- for the accounts of Data/DevAccess only, and only where it lets commands run
}

Zones.ZONES = table.freeze({
	-- Every player against every player, on the Phase 0 test arena. Phase 2 gives PvP its own place.
	Arena = table.freeze({ folder = "ArenaPrueba", title = "ARENA PVP", asset = nil :: string?, dev = false }),
	-- Bots and debugging, never in the live game. Players there do not hurt each other.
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

-- The development room's entrance: the firing range's sign in the map.
Zones.RANGE_SIGN = "CampoTiroCartel"
Zones.RANGE_CODE = "CDT-01"
Zones.PROMPT_HEIGHT = 4
Zones.REACH = 14 -- studs

-- New bots stand this far ahead of the pilot, this far apart.
Zones.BOT_AHEAD = 60
Zones.BOT_APART = 26

return table.freeze(Zones)
