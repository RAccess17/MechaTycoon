--!strict
-- A Frame at 0 Integrity (docs/combate-controles.md, "Despliegue y destrucción"): it shuts down,
-- sparks for SHUTDOWN_TIME seconds and explodes with a small blast, then the player deploys
-- again RESPAWN_TIME seconds after the destruction. Phase 0 version, decided by RAccess17 on
-- 2026-12-15: the respawn is at the spawn point; the drop from the sky (Llegada) and the
-- third-person camera come in Phase 1.

local Destruction = {}

Destruction.SHUTDOWN_TIME = 1.5
Destruction.RESPAWN_TIME = 6

-- The blast of the destroyed Frame: like a rocket's falloff, smaller. It never hurts the Frame
-- that explodes (already at 0).
Destruction.BLAST_DAMAGE = 400
Destruction.BLAST = table.freeze({
	radius = 10,
	edge = 0.3,
})

-- A Frame below Workspace.FallenPartsDestroyHeight + FALL_MARGIN, or whose Root is gone (the
-- engine deletes fallen parts), fell off the map: it is destroyed with no blast.
Destruction.FALL_MARGIN = 50

-- The destroyed player's camera (asked by RAccess17 on 2026-12-17: make a death read for the
-- victim): it leaves the cockpit and pulls back over PULL_TIME to CAMERA_DISTANCE behind and
-- CAMERA_HEIGHT above the wreck, looking at it, until the Frame deploys again. The mouse still
-- turns it around the wreck; it stops short of walls like the cockpit eye.
Destruction.CAMERA_DISTANCE = 44
Destruction.CAMERA_HEIGHT = 18
Destruction.CAMERA_PULL_TIME = 0.6

-- Player attribute set while the Frame is destroyed: the simulation ignores its inputs.
Destruction.DOWN = "Down"

return table.freeze(Destruction)
