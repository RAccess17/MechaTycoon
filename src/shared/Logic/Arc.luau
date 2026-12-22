--!strict
-- The flight of a lobbed shell (Weapons.Arc): it reaches a chosen point in a time that grows with the
-- distance, under a gravity of its own, so it always comes down steeply over cover. The server flies
-- it and every client draws the same. Pure functions, tested with Lune (tests/Arc.spec.luau).

local Weapons = require("../Data/Weapons")

local Arc = {}

-- Seconds a shell takes to a point `distance` studs away on the ground.
function Arc.time(arc: Weapons.Arc, distance: number): number
	return arc.time + arc.perStud * math.max(distance, 0)
end

-- The velocity that takes it (dx, dy, dz) studs from where it leaves, and the seconds it takes.
function Arc.launch(arc: Weapons.Arc, dx: number, dy: number, dz: number): (number, number, number, number)
	local t = Arc.time(arc, math.sqrt(dx * dx + dz * dz))
	return dx / t, dy / t + arc.gravity * t / 2, dz / t, t
end

return Arc
