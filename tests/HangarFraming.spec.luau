--!strict
local HangarFraming = require("../src/shared/Logic/HangarFraming")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local SIZE, FOV = 26, 40

-- Where a point `x` right and `y` up of the Frame's center lands on the screen, 0 to 1.
local function project(x: number, y: number, aspect: number, distance: number, right: number, up: number)
	local tall = 2 * distance * math.tan(math.rad(FOV) / 2)
	return 0.5 + (x - right) / (tall * aspect), 0.5 - (y - up) / tall
end

test("the whole Frame lands inside the free area, centered, on a monitor and on a phone", function()
	for _, case in
		{
			{ aspect = 16 / 9, free = { left = 0.15, right = 0.75, top = 0.05, bottom = 0.9 } },
			{ aspect = 705 / 338, free = { left = 0.25, right = 0.58, top = 0.15, bottom = 0.8 } },
			{ aspect = 4 / 3, free = { left = 0, right = 1, top = 0, bottom = 1 } },
		}
	do
		local free = case.free
		local distance, right, up = HangarFraming.place(free, case.aspect, FOV, SIZE, SIZE)
		local x, y = project(0, 0, case.aspect, distance, right, up)
		equal(math.abs(x - (free.left + free.right) / 2) < 1e-6, true, "centered across")
		equal(math.abs(y - (free.top + free.bottom) / 2) < 1e-6, true, "centered up and down")
		for _, corner in { { -1, -1 }, { 1, 1 } } do
			local cx, cy = project(corner[1] * SIZE / 2, corner[2] * SIZE / 2, case.aspect, distance, right, up)
			equal(cx >= free.left - 1e-6 and cx <= free.right + 1e-6, true, `x {cx}`)
			equal(cy >= free.top - 1e-6 and cy <= free.bottom + 1e-6, true, `y {cy}`)
		end
	end
end)

TestKit.finish()
