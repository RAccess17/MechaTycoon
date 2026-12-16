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

-- Player attribute set while the Frame is destroyed: the simulation ignores its inputs.
Destruction.DOWN = "Down"

return table.freeze(Destruction)
