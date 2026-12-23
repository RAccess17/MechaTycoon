--!strict
-- How a bot walks around what stands in its way: straight if it can, otherwise the smallest turn that
-- is clear, first on the side it was already going around, so it does not dither before a wall.
-- Pure, with the look ahead passed in; tested with Lune (tests/Steering.spec.luau).

local Steering = {}

local STEPS = table.freeze({ 30, 60, 90, 120 }) -- degrees

-- Radians to turn from the wanted way (positive to the left) and the side it went around by, -1 or 1.
-- With every way closed it keeps the wanted one. `clear(angle)`: nothing in the way there.
function Steering.around(side: number, clear: (angle: number) -> boolean): (number, number)
	if clear(0) then
		return 0, side
	end
	for _, degrees in STEPS do
		for _, way in { side, -side } do
			local angle = math.rad(degrees) * way
			if clear(angle) then
				return angle, way
			end
		end
	end
	return 0, side
end

return Steering
