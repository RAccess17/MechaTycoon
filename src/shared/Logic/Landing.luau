--!strict
-- Whether a dropping Frame landed on top of another (docs/combate-controles.md, "Llegada"):
-- one whose Root stands within `radius` studs of the landing point, measured flat, and no more
-- than `height` studs above it. RAccess17 decided on 2026-12-21 that a Frame landed on is
-- destroyed at once. Pure function, tested with Lune (tests/Landing.spec.luau).

local Landing = {}

-- `feet`: where the landing Frame touched the ground. `target`: the other Frame's Root.
function Landing.crushes(feet: Vector3, target: Vector3, radius: number, height: number): boolean
	local dx, dz = target.X - feet.X, target.Z - feet.Z
	local above = target.Y - feet.Y
	return dx * dx + dz * dz <= radius * radius and above >= -height and above <= height
end

return Landing
