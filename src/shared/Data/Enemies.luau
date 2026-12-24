--!strict
-- Hostile units (docs/pve-pvp.md, "Enemigos"). The swarm drone: fast and fragile, it circles a
-- Frame and shoots plasma at it. The turret: fixed on high ground, it announces each shot with a laser.
-- The hostile Frame, the elite: a Light driven by a bot (Data/Bots). Starting values for playtests;
-- the threat level scales health, damage and number (Data/Missions.THREATS).
-- The fairness rules (FAIR) are applied outside each enemy's brain (Logic/EnemyBrain), so they
-- hold whatever decides.

local Enemies = {}

-- Never more than this many enemies alive at once (docs/pve-pvp.md), to look after mobile.
Enemies.MAX_ACTIVE = 30

export type Drone = {
	health: number,
	box: number, -- side of its one hitbox, studs
	speed: number, -- cruising, studs/s
	hover: number, -- studs above the ground: about a Frame's chest
	climb: number, -- each flies up to this much higher, so a swarm does not stack up
	orbit: number, -- studs from its target
	keep: number, -- studs: it never comes closer to the Frame it sees, whatever it is doing
	orbitTurn: number, -- radians/s it circles at
	range: number, -- studs: it shoots from this close
	charge: number, -- seconds it stops and glows before each shot: the warning, and the easy target
	cooldown: number, -- seconds from a shot to the next charge
	turnTime: number, -- seconds after a shot it still holds its attack turn: what spaces the shots
	relayOrbit: number, -- studs from the Relay's center
}

-- It keeps its distance and shoots plasma (Plasma). It dived into Frames and blew up on them until
-- RAccess17 changed it on 2026-12-23: alone, a pilot could not bring them all down in time and took
-- the damage for free. A later enemy may take the dive.
Enemies.DRONE = table.freeze({
	health = 200, -- 300 until RAccess17's 2PT of 2026-12-21: rockets did not one-shot it
	box = 5,
	speed = 40,
	hover = 16,
	climb = 10,
	orbit = 70,
	keep = 32,
	orbitTurn = 0.35,
	range = 120,
	charge = 0.55,
	cooldown = 2.4,
	turnTime = 1.4,
	relayOrbit = 60,
} :: Drone)

export type Plasma = {
	speed: number, -- studs/s: it can be seen, dodged and turned back
	range: number,
	damage: number, -- to a Frame
	relayDamage: number,
	spread: number, -- radians
	lead: { number }, -- by threat: how much of the target's motion it aims ahead of, 0 to 1
	returned: number, -- damage to enemies once a Repulsor turns it back: a drone at threat I falls
	burst: { read radius: number, read edge: number }, -- of one turned back, so it need not be exact
}

Enemies.PLASMA = table.freeze({
	speed = 120,
	range = 260,
	damage = 110,
	relayDamage = 20,
	spread = math.rad(1.2),
	lead = table.freeze({ 0.3, 0.5, 0.7, 0.9 }),
	returned = 260,
	burst = table.freeze({ radius = 9, edge = 0.8 }),
}) :: Plasma

export type Turret = {
	health: number,
	headShare: number, -- times the damage of a hit on its head
	range: number, -- studs
	turn: number, -- radians per second its head turns
	aim: number, -- seconds its laser shows before each shot
	cooldown: number, -- seconds between a shot and the next laser
	damage: number, -- to a Frame
	relayDamage: number,
	dropHeight: number, -- studs it falls from when it arrives
	dropTime: number, -- seconds
}

Enemies.TURRET = table.freeze({
	health = 900, -- 15 shots of the Rifle, 10 on its head
	headShare = 1.5,
	range = 280,
	turn = math.rad(110),
	aim = 0.5,
	cooldown = 2,
	damage = 260,
	relayDamage = 25,
	dropHeight = 120,
	dropTime = 0.8,
} :: Turret)

-- The hostile Frame: its build, and what it does to the Relay with a shot that would take 1 from a
-- Frame. Up close its shotgun would bring the Relay down in seconds.
Enemies.ELITE = table.freeze({
	slots = table.freeze({
		Chassis = "chassis_light_kestrel",
		Weapon = "shotgun_double_kestrel",
		Tactical = "tac_cloak",
		Shoulder = "sh_microrockets",
	}) :: { [string]: string },
	relayShare = 0.05,
	health = 0.85, -- times its chassis's: half of it is a shield that comes back
	-- How often, and for how long, it goes for the Relay with a rival in sight.
	relayChance = 0.35,
	moodTime = 7, -- seconds
	wreck = 3, -- seconds until its wreck is taken away
})

-- Fair play (docs/pve-pvp.md, "Juego limpio", asked by RAccess17 on 2026-12-21), by threat
-- level I to IV.
Enemies.FAIR = table.freeze({
	reaction = table.freeze({ 0.7, 0.55, 0.4, 0.35 }), -- seconds from first seeing a Frame to attacking
	outOfView = 0.5, -- more, when it is behind the pilot
	viewAngle = math.rad(50), -- half the pilot's view cone, for "behind"
	droneTurns = table.freeze({ 2, 3, 3, 4 }), -- drones that may shoot at one player at once
	relayTurns = table.freeze({ 2, 3, 4, 4 }), -- and at the Relay
	rangedTurns = table.freeze({ 2, 2, 3, 3 }), -- shooters that may fire at one player at once
})

return table.freeze(Enemies)
