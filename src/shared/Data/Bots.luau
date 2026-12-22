--!strict
-- Bots: Frames driven by the server (Shared/Pilots, BotService). First used in the development room
-- (RAccess17, 2026-12-21); the hostile Frames of the waves will drive the same way. Their reaction
-- is the enemies' (Data/Enemies.FAIR). Starting values for playtests.

local Bots = {}

Bots.MAX = 7 -- with the player, the 8 Frames every device was measured with
Bots.RESPAWN = 3 -- seconds a destroyed bot takes to stand up again where it started

Bots.THINK = 0.1 -- seconds between two decisions
Bots.TURN = math.rad(200) -- radians per second its aim can turn
Bots.SIGHT = 420 -- studs
Bots.LOOK_AHEAD = 22 -- studs: it goes around what is closer than this in its way

-- The share of its instant shots that go where it aims (docs/pve-pvp.md, "Juego limpio"): it grows
-- while it follows the same rival and halves against a dash. The others leave `miss` degrees off.
Bots.HIT = table.freeze({ from = 0.3, to = 0.7, time = 2, dashing = 0.5, miss = table.freeze({ min = 2.5, max = 6 }) })

-- Strafe: seconds to each side.
Bots.STRAFE_TIME = 1.4

-- Fight.
Bots.FIGHT = table.freeze({
	near = 70, -- studs: backs off closer than this
	far = 120, -- closes in farther than this
	closeNear = 15, -- the same two with a weapon that only works up close
	closeFar = 35,
	closeReach = 150, -- a weapon's range under which that is
	aimed = math.rad(4), -- fires with the rival this close to its aim
	turnMin = 0.7, -- seconds it keeps strafing to one side
	turnMax = 1.8,
	dashMin = 2.5, -- seconds between two dashes
	dashMax = 5,
	runFrom = 160, -- runs to close in from beyond this
	repulse = 24, -- studs: pushes a rival this close away
	guard = 2, -- seconds it keeps its energy shield up against a projectile
})

return table.freeze(Bots)
