--!strict
-- Bots: Frames driven by the server (Shared/Pilots, BotService). First used in the development room
-- (RAccess17, 2026-12-21); the hostile Frames of the waves will drive the same way. Their reaction
-- is the enemies' (Data/Enemies.FAIR). Starting values for playtests.

local Bots = {}

Bots.MAX = 7 -- with the player, the 8 Frames every device was measured with
Bots.RESPAWN = 3 -- seconds a destroyed bot takes to stand up again where it started

Bots.THINK = 0.1 -- seconds between two decisions
Bots.SIGHT = 420 -- studs
Bots.LOOK_AHEAD = 22 -- studs: it goes around what is closer than this in its way

-- How good a pilot it is, by level: a hostile Frame's is its mission's threat, the test bots' the first.
-- They all fought as the last one does until RAccess17 found them too good and a bit unfair (2026-12-23).
export type Skill = {
	read from: number, -- share of its instant shots that go where it aims, as it finds its rival...
	read to: number, -- ...and once it has followed it for HIT.time (docs/pve-pvp.md, "Juego limpio")
	read turn: number, -- radians per second its aim can turn
	read notices: number, -- share of the projectiles coming at it that it does something about
	read burst: number, -- seconds it fires before a rest
	read rest: number,
	read blow: number, -- seconds, about, between two melee blows at a rival who stays in its reach
	read calm: number, -- times the seconds between its dashes and between its Shoulder's uses
}
Bots.SKILL = table.freeze({
	table.freeze({
		from = 0.15,
		to = 0.45,
		turn = math.rad(120),
		notices = 0.35,
		burst = 1.1,
		rest = 0.9,
		blow = 7,
		calm = 1.6,
	}),
	table.freeze({
		from = 0.2,
		to = 0.52,
		turn = math.rad(140),
		notices = 0.5,
		burst = 1.4,
		rest = 0.75,
		blow = 5.5,
		calm = 1.3,
	}),
	table.freeze({
		from = 0.25,
		to = 0.6,
		turn = math.rad(165),
		notices = 0.65,
		burst = 1.8,
		rest = 0.6,
		blow = 4.5,
		calm = 1.1,
	}),
	table.freeze({
		from = 0.3,
		to = 0.7,
		turn = math.rad(200),
		notices = 0.8,
		burst = 2.4,
		rest = 0.4,
		blow = 3.5,
		calm = 1,
	}),
}) :: { Skill }

-- A dash cuts its share of hits. The shots that miss pass `miss` degrees beside the rival, past its `width`
-- and the weapon's own cone. Until 2026-12-23 they left 2.5 to 6 degrees off its middle, which from close
-- still struck its body: nearly every shot landed.
Bots.HIT = table.freeze({ time = 2.5, dashing = 0.4, miss = table.freeze({ min = 1, max = 4 }), width = 11 })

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
	shoulderFirst = 3, -- seconds into a fight before its Shoulder
	-- Seconds more between two of its uses, once ready. They were 5 and 9: the recharges came down 8 s for
	-- everyone (2026-12-24) and the bots are not to fire theirs any more often.
	shoulderMin = 13,
	shoulderMax = 17,
	-- The melee blow (Data/Melee), at a rival this close, in studs, and this near its aim. Its throw ahead
	-- covers the rest. The seconds between two vary by `blowVary` of them.
	blowReach = 34,
	blowAimed = math.rad(15),
	blowFirst = 1.5, -- seconds into a fight before the first
	blowVary = 0.3,
	guard = 2, -- seconds it keeps its energy shield up against a projectile
})

return table.freeze(Bots)
