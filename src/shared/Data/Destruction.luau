--!strict
-- A Frame at 0 Integrity (docs/combate-controles.md, "Despliegue y destrucción"): it explodes at
-- once with a small blast and breaks into pieces, then the player deploys again RESPAWN_TIME
-- seconds after the destruction. Phase 0 version, decided by RAccess17 on 2026-12-15; the
-- explosion at once in pieces on 2026-12-21 (it used to shut down and collapse for 1.5 s first).
-- The respawn is at the spawn point; the drop from the sky (Llegada) comes in Phase 1.

local Destruction = {}

Destruction.RESPAWN_TIME = 6

-- The blast of the destroyed Frame is only seen, never felt: nobody is punished for being near
-- an enemy when it goes down (RAccess17, 2026-12-21; it used to deal 400 in 10 studs). RADIUS
-- sizes the flash every client draws.
Destruction.BLAST = table.freeze({
	radius = 10,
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

-- How a destroyed Frame reads from outside (asked by RAccess17 on 2026-12-17: standing intact
-- until it deployed again, a kill hardly showed in third person). Every client draws it; nothing
-- here is simulated or replicated. RAccess17 chose on 2026-12-21: it explodes at once in pieces.
-- The blast comes in two beats: the rocket-sized flash, then a wider one BLAST_SECOND_DELAY
-- later, BLAST_SECOND_SCALE times as wide, and DEBRIS blocks thrown out of it.
Destruction.BLAST_SECOND_DELAY = 0.12
Destruction.BLAST_SECOND_SCALE = 1.7
Destruction.DEBRIS = table.freeze({
	count = 8,
	size = { min = 0.8, max = 2 },
	speed = { min = 25, max = 50 }, -- studs/s, thrown up and out
	time = 1.4, -- seconds before they vanish
})
-- The Frame itself breaks into PIECES: each arm, the weapon, the shoulder pod, the chassis, and
-- the legs split at hips and knees (RAccess17's 2PT, 2026-12-21: they stayed joined at the crotch
-- and pieces only fell; now they are thrown up and out). A piece flies out at `speed` (studs/s; the chassis at `heavy` of
-- it, it is the heaviest), `up` of it upward, spinning up to `spin` turns a second, falls,
-- bounces `bounces` times keeping `keep` of its speed, and rests on the ground until the Frame
-- deploys again. Drawn as copies of the Frame's own parts; the Frame is hidden.
Destruction.PIECES = table.freeze({
	speed = { min = 40, max = 65 },
	up = 1.3,
	heavy = 0.55,
	spin = 1.6,
	bounces = 2,
	keep = 0.35,
})
-- Then the wreck: every visible part darkens toward WRECK_COLOR (by WRECK_SHADE) and Neon goes
-- dull, and blocks of smoke rise from it until the Frame deploys again. Smoke is opaque blocks
-- (art direction: transparency only 0 or 1) that rise and shrink.
Destruction.WRECK_COLOR = Color3.fromHex("1C1D1F")
Destruction.WRECK_SHADE = 0.8
Destruction.SMOKE = table.freeze({
	every = 0.18, -- seconds between blocks
	size = 2.4,
	rise = 12, -- studs over its life
	drift = 3, -- studs sideways at most, a random way per block
	time = 1.6,
	color = Color3.fromHex("3A3D41"),
})

-- Player attribute set while the Frame is destroyed: the simulation ignores its inputs.
Destruction.DOWN = "Down"

return table.freeze(Destruction)
