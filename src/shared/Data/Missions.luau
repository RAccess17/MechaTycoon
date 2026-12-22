--!strict
-- Relay Defense (docs/pve-pvp.md, "Misiones de la Fase 1: Defensa"). Phase 1, milestone 2: a
-- short version with three waves of drones at threat I, to play the whole mission once before
-- growing it to ten waves (milestone 5). Starting values for playtests.

local Missions = {}

-- In the place: Workspace.ARENA holds the arena, the Relay model RELAY (its Root is what the
-- drones dive into), the squad's landing points (SpawnLocations named Llegada_*) and the
-- enemies' spawn points (anchored parts named Entrada_*).
Missions.ARENA = "ArenaRele"
Missions.RELAY = "Rele"

Missions.SQUAD_SIZE = 4
Missions.SQUAD_WINDOW = 20 -- seconds the pad stays open for others to join (docs/pve-pvp.md)
Missions.RESPAWNS = 2 -- per player per mission; then they watch
Missions.START_DELAY = 6 -- seconds from the drop to the first wave
Missions.PAUSE = 20 -- seconds between waves
Missions.END_DELAY = 8 -- seconds on the result before going back to the base
Missions.SPAWN_INTERVAL = 0.5 -- seconds between two enemies of a wave

Missions.RELAY_INTEGRITY = 6000

-- To be paid, a squad member must deal this share of their part of the enemies' health
-- (Logic/MissionRules): alone at threat I, 600 of 6000, three drones.
Missions.PARTICIPATION_SHARE = 0.1

-- Each extra squad member: +60 % enemy health and +40 % enemies.
Missions.EXTRA_HEALTH = 0.6
Missions.EXTRA_COUNT = 0.4

export type Wave = { drones: number }
Missions.WAVES = table.freeze({
	table.freeze({ drones = 6 }),
	table.freeze({ drones = 10 }),
	table.freeze({ drones = 14 }),
} :: { Wave })

Missions.THREAT = 1 -- milestone 2 plays threat I only

return table.freeze(Missions)
