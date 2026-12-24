--!strict
-- Pure rules for projectiles and explosions (docs/combate-controles.md, "Proyectiles" and
-- "Zonas de impacto": explosions ignore the zones). The server flies each rocket with these and
-- decides the blast; clients draw the same flight.

local Weapons = require("../Data/Weapons")

local Blast = {}

-- What any explosion needs: rockets (Weapons.Rocket) and a destroyed Frame (Data/Destruction).
export type Shape = {
	read radius: number, -- studs
	read edge: number, -- damage multiplier at the edge of the radius
}

-- Seconds a rocket flies before it falls apart without hitting anything.
function Blast.lifetime(projectile: Weapons.Projectile): number
	return projectile.range / projectile.rocket.speed
end

-- Damage multiplier at `distance` studs from the center: 1 at the center, `edge` at the radius,
-- 0 beyond it.
function Blast.falloff(shape: Shape, distance: number): number
	if distance > shape.radius then
		return 0
	end
	local t = math.max(0, distance) / shape.radius
	return 1 - (1 - shape.edge) * t
end

-- Whole damage a blast of `damage` at its center deals at `distance`, with `multiplier` for the
-- owner's own Frame or a dash guard. Rounded like instant hits.
function Blast.damageAt(damage: number, shape: Shape, distance: number, multiplier: number): number
	return math.floor(damage * Blast.falloff(shape, distance) * multiplier + 0.5)
end

-- What share of its damage a warhead does after flying `flown` studs (Weapons.Arm).
function Blast.armed(arm: Weapons.Arm?, flown: number): number
	if arm == nil then
		return 1
	end
	local t = math.clamp((flown - arm.from) / (arm.full - arm.from), 0, 1)
	return arm.share + (1 - arm.share) * t
end

-- Closest point of a box centered on the origin with half sizes (hx, hy, hz) to the point
-- (px, py, pz), in the box's own space, and the distance to it (0 inside the box).
function Blast.closestOnBox(
	px: number,
	py: number,
	pz: number,
	hx: number,
	hy: number,
	hz: number
): (number, number, number, number)
	local cx = math.clamp(px, -hx, hx)
	local cy = math.clamp(py, -hy, hy)
	local cz = math.clamp(pz, -hz, hz)
	local dx, dy, dz = px - cx, py - cy, pz - cz
	return cx, cy, cz, math.sqrt(dx * dx + dy * dy + dz * dz)
end

return Blast
