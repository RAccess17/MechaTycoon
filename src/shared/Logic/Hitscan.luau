--!strict
--!native
-- Pure geometry for hit validation. Works in a box's local space so it needs no Roblox
-- types: the caller turns the ray into the box's space with CFrame:PointToObjectSpace and
-- CFrame:VectorToObjectSpace.

local Hitscan = {}

-- Distance along a ray (origin o, unit direction d) to an axis-aligned box centered at the
-- origin with half sizes h, or nil if it misses. A ray starting inside the box returns 0.
function Hitscan.rayBox(
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	hx: number,
	hy: number,
	hz: number
): number?
	-- One axis after another, written out: this runs for every box of every Frame a shot passes near.
	local near = -math.huge
	local far = math.huge
	if math.abs(dx) >= 1e-9 then
		local t1: number, t2: number = (-hx - ox) / dx, (hx - ox) / dx
		near, far = math.max(near :: number, math.min(t1, t2)), math.min(far :: number, math.max(t1, t2))
	elseif ox < -hx or ox > hx then
		return nil
	end
	if math.abs(dy) >= 1e-9 then
		local t1: number, t2: number = (-hy - oy) / dy, (hy - oy) / dy
		near, far = math.max(near :: number, math.min(t1, t2)), math.min(far :: number, math.max(t1, t2))
	elseif oy < -hy or oy > hy then
		return nil
	end
	if math.abs(dz) >= 1e-9 then
		local t1: number, t2: number = (-hz - oz) / dz, (hz - oz) / dz
		near, far = math.max(near :: number, math.min(t1, t2)), math.min(far :: number, math.max(t1, t2))
	elseif oz < -hz or oz > hz then
		return nil
	end
	if (near :: number) > (far :: number) then
		return nil
	end
	if (far :: number) < 0 then
		return nil
	end
	return math.max(near :: number, 0)
end

-- Whether every number is finite. NaN makes any comparison false, so a client's numbers must pass
-- this before checks of the form "too far, reject", which NaN would slip through.
function Hitscan.finite(...: number): boolean
	for _, value in { ... } do
		if value ~= value or math.abs(value) == math.huge then
			return false
		end
	end
	return true
end

-- Closest point to p on the segment a-b, as the fraction t in [0, 1] and the distance.
function Hitscan.closestOnSegment(
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	px: number,
	py: number,
	pz: number
): (number, number)
	local sx, sy, sz = bx - ax, by - ay, bz - az
	local lengthSq = sx * sx + sy * sy + sz * sz
	local t = 0
	if lengthSq > 1e-12 then
		t = math.clamp(((px - ax) * sx + (py - ay) * sy + (pz - az) * sz) / lengthSq, 0, 1)
	end
	local cx, cy, cz = ax + sx * t - px, ay + sy * t - py, az + sz * t - pz
	return t, math.sqrt(cx * cx + cy * cy + cz * cz)
end

return Hitscan
