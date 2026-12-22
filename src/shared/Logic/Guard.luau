--!strict
-- The Energy Shield's rules (Data/Abilities.Guard): how much it takes and what crosses it. Pure
-- functions, tested with Lune (tests/Guard.spec.luau).

local Guard = {}

-- Damage a guard takes before it breaks, for a chassis of `integrity`.
function Guard.capacity(integrity: number, share: number): number
	return math.floor(integrity * share + 0.5)
end

-- What is left of it after `damage`. The hit that breaks it is stopped whole.
function Guard.absorb(left: number, damage: number): number
	return math.max(0, left - math.max(0, damage))
end

-- The part of the way, from `near` to `far` studs along, that stays between -h and h on one axis.
local function within(o: number, d: number, h: number, near: number, far: number): (number, number)
	if math.abs(d) < 1e-9 then
		if math.abs(o) > h then
			return math.huge, -math.huge
		end
		return near, far
	end
	local a, b = (-h - o) / d, (h - o) / d
	return math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
end

-- How far along a segment of `length` studs from `o` toward the unit `d` it meets the box of half
-- size `h` around the origin: 0 from inside it, nil if it never does.
function Guard.crossing(
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	length: number,
	hx: number,
	hy: number,
	hz: number
): number?
	local near, far = within(ox, dx, hx, 0, length)
	near, far = within(oy, dy, hy, near, far)
	near, far = within(oz, dz, hz, near, far)
	return if near <= far then near else nil
end

return Guard
