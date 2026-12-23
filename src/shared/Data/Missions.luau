--!strict
-- Relay Defense (docs/pve-pvp.md, "Misiones de la Fase 1: Defensa"). Starting values for playtests.

local Missions = {}

-- The arena is a model of ours (Assets/ARENA_ASSET) the server puts in the world when it starts
-- (RAccess17, 2026-12-22), in place of any older one. Workspace.ARENA then holds the map, the Relay model RELAY (its Root is what the
-- drones dive into), the squad's landing points (SpawnLocations named Llegada_*) and the
-- enemies' spawn points (anchored parts named Entrada_*).
Missions.ARENA = "ArenaRele"
Missions.ARENA_ASSET = "RelayArena" -- in Assets/Maps
Missions.RELAY = "Rele"

Missions.SQUAD_SIZE = 4
Missions.SQUAD_WINDOW = 20 -- seconds the pad stays open for others to join (docs/pve-pvp.md)
Missions.RESPAWNS = 2 -- per player per mission; then they watch
Missions.START_DELAY = 6 -- seconds from the drop to the first wave
Missions.PAUSE = 20 -- seconds between waves
Missions.END_DELAY = 20 -- seconds on the report before whoever has not chosen goes back to the base
Missions.SPAWN_INTERVAL = 0.5 -- seconds between two enemies of a wave

-- 6000 while only drones came: with turrets and hostile Frames a perfect aim still lost it at wave 10.
Missions.RELAY_INTEGRITY = 8000

-- To be paid, a squad member must deal this share of their part of the enemies' health
-- (Logic/MissionRules): alone at threat I, 600 of 6000, three drones.
Missions.PARTICIPATION_SHARE = 0.1

-- Each extra squad member: +60 % enemy health and +40 % enemies.
Missions.EXTRA_HEALTH = 0.6
Missions.EXTRA_COUNT = 0.4

-- What each wave sends in: drones, turrets (on TURRET_SPOTS) and hostile Frames, the elites. The first
-- and last seconds of the mission stay simple: the turrets come in with wave 3. About a quarter
-- fewer drones since they no longer blow themselves up: every one must be shot down.
export type Wave = { read drones: number, read turrets: number, read frames: number }
local function wave(drones: number, turrets: number, frames: number): Wave
	return table.freeze({ drones = drones, turrets = turrets, frames = frames })
end
Missions.WAVES = table.freeze({
	wave(5, 0, 0),
	wave(7, 0, 0),
	wave(6, 2, 0),
	wave(9, 2, 0),
	wave(5, 2, 1),
	wave(12, 2, 0),
	wave(10, 4, 0),
	wave(15, 3, 0),
	wave(13, 5, 0),
	wave(10, 4, 2),
} :: { Wave })
-- A squad where everyone is on their first mission plays only this many (RAccess17, 2026-12-21).
Missions.FIRST_WAVES = 5

-- Threat I to IV (docs/pve-pvp.md): each raises the enemies' health, damage and number. The
-- fairness rules get sharper too (Data/Enemies.FAIR). IV is there to be met with a broken build (RAccess17,
-- 2026-12-23): ten Modules that feed one another (Data/Modules).
export type Threat = { health: number, damage: number, count: number }
Missions.THREATS = table.freeze({
	table.freeze({ health = 1, damage = 0.8, count = 1 }),
	table.freeze({ health = 1.35, damage = 1.1, count = 1.2 }),
	table.freeze({ health = 1.7, damage = 1.4, count = 1.4 }),
	table.freeze({ health = 2.4, damage = 1.8, count = 1.8 }),
} :: { Threat })

-- However big the squad: more turrets than spots cannot stand, and each hostile Frame costs the
-- server and every screen as much as a player's.
Missions.MAX_TURRETS = 7
Missions.MAX_FRAMES = 4

export type Spot = { read x: number, read z: number } -- studs from the Relay
-- On top of the arena's covers.
Missions.TURRET_SPOTS = table.freeze({
	table.freeze({ x = 90, z = 40 }),
	table.freeze({ x = -90, z = -40 }),
	table.freeze({ x = 40, z = -100 }),
	table.freeze({ x = -40, z = 100 }),
	table.freeze({ x = 150, z = -140 }),
	table.freeze({ x = -150, z = 140 }),
	table.freeze({ x = 160, z = 120 }),
	table.freeze({ x = -160, z = -120 }),
} :: { Spot })

-- The repair stations: standing on one, `calm` seconds after the last damage, gives back `rate` of
-- the hull each second. The hull has no other way back (docs/combate-controles.md, "Blindaje").
Missions.REPAIR = table.freeze({
	spots = table.freeze({ table.freeze({ x = 110, z = -50 }), table.freeze({ x = -110, z = 50 }) } :: { Spot }),
	radius = 13, -- studs
	calm = 3,
	rate = 0.08,
})

-- Whoever loses the connection keeps their place this long, and the mission holds for them if nobody
-- else can fight (RAccess17, 2026-12-23).
Missions.REJOIN_TIME = 180 -- seconds

-- Whoever joins a mission already running drops in between waves (RAccess17, 2026-12-22). Winning it
-- counts as a win, with its blueprint and its threat, for those who fought this share of the waves.
Missions.WIN_SHARE = 0.5

return table.freeze(Missions)
