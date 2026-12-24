--!strict
-- What a Frame's sensors may show their pilot (docs/ui-ux.md, "Lenguaje del HUD: visión de máquina";
-- docs/pve-pvp.md, "Qué muestra el HUD a través de paredes"). Pure functions, tested with Lune
-- (tests/Sensors.spec.luau).

local Sensors = {}

Sensors.NEAR = 100 -- studs: PvE enemies this close are sensed through walls
Sensors.BLINK = 5 -- a second
Sensors.LAST = 3 -- PvE enemies left, or fewer: all are sensed, so nobody looks for a hidden turret
Sensors.MAP_RANGE = 180 -- studs from the center of the map to its edge

export type Contact = { distance: number, visible: boolean, frame: boolean, rival: boolean }

-- Whether an enemy may appear as a dot on the map without being in sight: never a rival player. `last`: it is one of the few left.
function Sensors.throughWalls(contact: Contact, last: boolean): boolean
	return not contact.rival and (last or contact.distance <= Sensors.NEAR)
end

-- Whether the PvE enemies in `contacts` are few enough to show them all.
function Sensors.few(contacts: { Contact }): boolean
	local left = 0
	for _, contact in contacts do
		if not contact.rival then
			left += 1
		end
	end
	return left <= Sensors.LAST
end

-- Which contacts get a box: those in sight, Frames first and then the nearest, up to `limit`. Returns
-- their places in `contacts`.
function Sensors.boxed(contacts: { Contact }, limit: number): { number }
	local seen: { number } = {}
	for index, contact in contacts do
		if contact.visible then
			table.insert(seen, index)
		end
	end
	table.sort(seen, function(a: number, b: number): boolean
		local first, second = contacts[a], contacts[b]
		if first.frame ~= second.frame then
			return first.frame
		elseif first.distance ~= second.distance then
			return first.distance < second.distance
		end
		return a < b
	end)
	while #seen > limit do
		table.remove(seen)
	end
	return seen
end

-- How lit the warning of someone aiming at the pilot is, 0 to 1, `age` seconds in: it blinks while they are still
-- locking on and stays once they have.
function Sensors.blink(age: number, locked: boolean): number
	if locked then
		return 1
	end
	return if age * Sensors.BLINK % 1 < 0.6 then 0.8 else 0.15
end

-- Where a point out of the view goes on the edge of a screen `width` by `height`: from its center
-- toward (x, y), y down. Returns the point and the radians the edge there is turned.
function Sensors.edge(x: number, y: number, width: number, height: number): (number, number, number)
	local length = math.sqrt(x * x + y * y)
	if length < 1e-6 then
		x, y, length = 0, 1, 1
	end
	local dx, dy = x / length, y / length
	local reach = math.min(
		if math.abs(dx) > 1e-6 then width / 2 / math.abs(dx) else math.huge,
		if math.abs(dy) > 1e-6 then height / 2 / math.abs(dy) else math.huge
	)
	local px, py = dx * reach, dy * reach
	local onSide = math.abs(math.abs(px) - width / 2) < 1e-3
	return width / 2 + px, height / 2 + py, if onSide then math.pi / 2 else 0
end

-- A point (dx, dz) away from the pilot on a map with north up, from -1 to 1. Beyond its edge, nil, or
-- the place on the edge toward it with `hold`.
function Sensors.onMap(dx: number, dz: number, hold: boolean?): (number?, number?)
	local x, y = dx / Sensors.MAP_RANGE, dz / Sensors.MAP_RANGE
	local far = math.max(math.abs(x), math.abs(y))
	if far > 1 then
		if not hold then
			return nil, nil
		end
		return x / far * 0.96, y / far * 0.96
	end
	return x, y
end

return Sensors
