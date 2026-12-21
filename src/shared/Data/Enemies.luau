--!strict
-- Hostile units (docs/pve-pvp.md, "Enemigos"). Phase 1, milestone 2 has the swarm drone only:
-- fast and fragile, it dives into a Frame and blows up on it. Starting values for playtests.
-- The fairness rules (FAIR) are applied outside each enemy's brain (Logic/EnemyBrain), so they
-- hold whatever decides.

local Enemies = {}

-- Never more than this many enemies alive at once (docs/pve-pvp.md), to look after mobile.
Enemies.MAX_ACTIVE = 30

export type Drone = {
	health: number,
	box: number, -- side of its one hitbox, studs
	speed: number, -- cruising, studs/s
	diveSpeed: number,
	hover: number, -- studs above the ground while cruising: about a Frame's chest
	orbit: number, -- studs from its target while it waits for its turn
	diveRange: number, -- starts a dive from this close
	diveTurn: number, -- radians/s it can still turn while diving: a dash dodges it
	diveTime: number, -- seconds before a dive that missed gives up
	recover: number, -- seconds before it may dive again after a miss
	hitRadius: number, -- blows up within this many studs of its target's Root
	damage: number, -- to the Frame it hits
	relayDamage: number, -- to the Relay
}

Enemies.DRONE = table.freeze({
	health = 200, -- 300 until RAccess17's 2PT of 2026-12-21: rockets did not one-shot it
	box = 5,
	speed = 40,
	diveSpeed = 70,
	hover = 16,
	orbit = 55,
	diveRange = 90,
	diveTurn = math.rad(100),
	diveTime = 2.5,
	recover = 2,
	hitRadius = 8,
	damage = 350,
	relayDamage = 250,
} :: Drone)

-- Fair play (docs/pve-pvp.md, "Juego limpio", asked by RAccess17 on 2026-12-21), by threat
-- level I, II, III.
Enemies.FAIR = table.freeze({
	reaction = table.freeze({ 0.7, 0.55, 0.4 }), -- seconds from first seeing a Frame to attacking
	outOfView = 0.5, -- more, when it is behind the pilot
	viewAngle = math.rad(50), -- half the pilot's view cone, for "behind"
	droneTurns = table.freeze({ 3, 3, 4 }), -- drones that may dive at one player at once
	rangedTurns = table.freeze({ 2, 2, 3 }), -- shooters that may fire at one player at once
})

return table.freeze(Enemies)
