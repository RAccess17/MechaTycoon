--!strict
-- Deploying a Frame and its arrival (docs/combate-controles.md, "Despliegue y destrucción";
-- docs/pve-pvp.md, "Despliegue"). Phase 1, milestone 1: the Frame drops from the sky into the
-- deploy zone and lands with a blast; every redeploy after a destruction drops the same way.
-- Starting values for playtests.

local Deploy = {}

-- Where Frames deploy until the Relay Defense arena exists (milestone 2): the Phase 0 test
-- arena, a Folder in the Workspace with a SpawnLocation at each end. The Frame lands on the
-- one farthest from the other Frames.
Deploy.ZONE = "ArenaPrueba"

-- The drop: the Frame appears ARRIVE_HEIGHT studs above its landing point and falls straight
-- down at ARRIVE_SPEED studs/s (about 1.6 s) with no input until it touches the ground.
Deploy.ARRIVE_HEIGHT = 240
Deploy.ARRIVE_SPEED = 150

-- A Frame landed on is destroyed at once (RAccess17, 2026-12-21): any Frame whose Root is
-- within LAND_CRUSH_RADIUS studs of the landing point, measured flat, and LAND_CRUSH_HEIGHT
-- above or below it (Logic/Landing). The kill counts for the one who landed.
Deploy.LAND_CRUSH_RADIUS = 12
Deploy.LAND_CRUSH_HEIGHT = 30
-- Nothing else is hurt: no blast around the landing (RAccess17, 2026-12-21).

-- How each client draws it (ArrivalFxController): a streak while it falls, then a ring of
-- dust blocks that spreads LAND_DUST_RADIUS studs and fades over LAND_DUST_TIME seconds, and a
-- shake for the pilot and anyone near.
Deploy.LAND_DUST_RADIUS = 28
Deploy.LAND_DUST_TIME = 1.2
Deploy.LAND_DUST_BLOCKS = 10
Deploy.LAND_TRAUMA = 0.9 -- for the pilot; others get less with distance
Deploy.LAND_TRAUMA_RANGE = 90

-- On foot in the base: an avatar that dies (falls off, Reset) stands up again in its bay after
-- AVATAR_RESPAWN seconds.
Deploy.AVATAR_RESPAWN = 2

return table.freeze(Deploy)
