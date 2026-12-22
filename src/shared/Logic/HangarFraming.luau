--!strict
-- Where the Hangar's camera stands so the whole Frame fits in the part of the screen its panels
-- leave free, whatever the screen's shape (docs/ui-ux.md, "Hangar").
-- Pure functions, tested with Lune (tests/HangarFraming.spec.luau).

export type Area = { left: number, right: number, top: number, bottom: number } -- shares of the screen, 0 to 1

local HangarFraming = {}

-- The camera looks straight at the Frame from `distance` studs, moved `right` and `up` in its own
-- axes so the Frame's center lands on the center of `free`. `width` and `height` are the Frame's,
-- in studs; `fieldOfView` is the camera's vertical one, in degrees; `aspect` is width over height.
function HangarFraming.place(
	free: Area,
	aspect: number,
	fieldOfView: number,
	width: number,
	height: number
): (number, number, number)
	local tan = math.tan(math.rad(fieldOfView) / 2)
	local shareX = math.max(free.right - free.left, 0.1)
	local shareY = math.max(free.bottom - free.top, 0.1)
	-- At distance d the screen spans 2 * d * tan studs from top to bottom.
	local distance = math.max(height / (2 * tan * shareY), width / (2 * tan * aspect * shareX))
	local tall = 2 * distance * tan
	local centerX, centerY = (free.left + free.right) / 2, (free.top + free.bottom) / 2
	return distance, (0.5 - centerX) * tall * aspect, (centerY - 0.5) * tall
end

return HangarFraming
