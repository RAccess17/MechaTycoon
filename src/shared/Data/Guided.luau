--!strict
-- A guided salvo's numbers, for whatever part is guided next. They were the Micro-rockets' until
-- RAccess17 had them fly free (2026-12-24: with a 10 s recharge, six that never miss were too much) and asked
-- to keep the system. It all still works: a Shoulder part with this `lock` in its salvo and these fields in
-- its projectile locks on (AbilityService, LockMark on the HUD) and its rockets chase (RocketService,
-- RocketController, Logic/Ability). tests/Ability.spec.luau keeps it honest.

local Weapons = require("./Weapons")

local Guided = {}

Guided.LOCK = table.freeze({
	time = 0.8,
	decay = 0.3,
	-- Enough for a quick flick: the salvo leaves along the aim and curves back. It was 1.5, which
	-- let a pilot take cover first (RAccess17, 2026-12-22).
	keep = 0.3,
	range = 250,
	angle = math.rad(6),
	hold = math.rad(11),
})

Guided.CHARGE = 0.2 -- seconds from the press to the first one: `keep` has to outlast it
Guided.FAN = 5 -- degrees each one leaves off the aim, all around it, to come at the target from every side

Guided.PROJECTILE = table.freeze({
	damage = 120,
	range = 300,
	turn = math.rad(150),
	turnMax = math.rad(270),
	-- A dash just before the impact gets out of their way; an early one does not (RAccess17,
	-- 2026-12-22).
	shake = table.freeze({ window = 0.35, turn = math.rad(60) }),
	arc = nil :: Weapons.Arc?,
	wander = nil :: Weapons.Wander?,
	fuse = nil :: number?,
	pool = nil :: Weapons.Pool?,
	rocket = table.freeze({ speed = 130, radius = 6, edge = 0.4, self = 0.25, arm = nil :: Weapons.Arm? }),
})

return table.freeze(Guided)
