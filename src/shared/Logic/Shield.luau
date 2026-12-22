--!strict
-- Shield and hull arithmetic (Data/Shield). Pure functions, tested with Lune
-- (tests/Shield.spec.luau).

local Shield = {}

-- The shield and hull maxima of a chassis with `integrity`, whole numbers. `boost` (its System,
-- Data/Systems) multiplies the shield alone.
function Shield.split(integrity: number, share: number, boost: number?): (number, number)
	local shield = math.floor(integrity * share + 0.5)
	return math.floor(shield * (boost or 1) + 0.5), integrity - shield
end

-- `damage` taken: the shield absorbs what it can, the rest goes to the hull.
function Shield.absorb(shield: number, hull: number, damage: number): (number, number)
	local absorbed = math.min(shield, damage)
	return shield - absorbed, math.max(0, hull - (damage - absorbed))
end

-- The shield after `dt` seconds, `since` seconds after the last damage: it waits `delay`, then
-- fills from empty to `max` in `regenTime`.
function Shield.regen(shield: number, max: number, since: number, dt: number, delay: number, regenTime: number): number
	if since < delay or shield >= max then
		return math.min(shield, max)
	end
	return math.min(max, shield + max / regenTime * dt)
end

return Shield
