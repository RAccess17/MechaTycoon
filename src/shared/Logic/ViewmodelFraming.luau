--!strict
-- Where the cockpit viewmodel holds its weapon, from the shooters' composition rules
-- (docs/direccion-arte.md, "Disparo en cabina"):
--   - the middle of the screen is the combat corridor: the aiming zone around the crosshair
--     stays clear, so the muzzle sits at its edge, low and to the right;
--   - the weapon fills the lower-right safe zone;
--   - its lines lead to the crosshair: the bore, carried on past the muzzle, passes through it.
-- A line meets the crosshair on screen exactly when, in 3D, it meets the view axis (the ray
-- straight ahead from the eye), so the bore aims at a point `converge` studs ahead on that axis,
-- or runs parallel to it (meeting it at the horizon) when `converge` is nil. Turning the weapon
-- about its own bore (the cant) keeps it on that line.
-- Everything is in the eye's space: x to the right, y up, -z ahead, studs and degrees. Plain
-- numbers, so Lune can test it.

local ArmIK = require("./ArmIK")

export type Vec = ArmIK.Vec

export type Framing = {
	read right: number, -- degrees: the muzzle to the right of the crosshair
	read down: number, -- degrees: the muzzle below the crosshair
	read depth: number, -- studs: how far ahead of the eye the muzzle is
	read converge: number?, -- studs ahead on the view axis where the bore meets it; nil: parallel
	read cant: number, -- degrees: turn about the bore, top toward the right positive
}

local ViewmodelFraming = {}

local vec = ArmIK.vec

-- The muzzle's position and the bore's direction (unit, out of the muzzle) for `framing`.
function ViewmodelFraming.muzzle(framing: Framing): (Vec, Vec)
	local depth = framing.depth
	local muzzle = vec(depth * math.tan(math.rad(framing.right)), -depth * math.tan(math.rad(framing.down)), -depth)
	local converge = framing.converge
	if converge == nil or converge <= depth then
		return muzzle, vec(0, 0, -1)
	end
	local dx, dy, dz = -muzzle.x, -muzzle.y, -converge + depth
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	return muzzle, vec(dx / length, dy / length, dz / length)
end

-- Where `point` shows on screen for a vertical field of view of `fov` degrees, in units of half
-- the screen's height from the crosshair (x right, y down): the same on any aspect ratio.
function ViewmodelFraming.project(point: Vec, fov: number): (number, number)
	local scale = math.tan(math.rad(fov) / 2) * -point.z
	return point.x / scale, -point.y / scale
end

-- How far the muzzle sits from the crosshair, in degrees: at least the aiming zone's radius
-- keeps that zone clear.
function ViewmodelFraming.offAxis(framing: Framing): number
	local muzzle = ViewmodelFraming.muzzle(framing)
	return math.deg(math.atan2(math.sqrt(muzzle.x * muzzle.x + muzzle.y * muzzle.y), -muzzle.z))
end

return ViewmodelFraming
