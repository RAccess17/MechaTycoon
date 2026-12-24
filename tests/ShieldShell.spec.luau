--!strict
local ShieldShell = require("../src/shared/Logic/ShieldShell")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal
local panels = ShieldShell.panels(12, 15, 11)

test("its panels lie on the shell, square to it", function()
	equal(#panels, ShieldShell.ROWS * ShieldShell.COLUMNS)
	for _, p in panels do
		local on = (p.x / 12) ^ 2 + (p.y / 15) ^ 2 + (p.z / 11) ^ 2
		equal(math.abs(on - 1) < 1e-9, true)
		equal(math.abs(p.bx * p.bx + p.by * p.by + p.bz * p.bz - 1) < 1e-9, true)
		-- Both sides are along the surface: square to its normal.
		local nx, ny, nz = p.x / 144, p.y / 225, p.z / 121
		equal(math.abs(p.ax * nx + p.az * nz) < 1e-9, true)
		equal(math.abs(p.bx * nx + p.by * ny + p.bz * nz) < 1e-9, true)
	end
end)

test("a hit from anywhere at its height lights some, and never the far side", function()
	for degrees = 0, 350, 10 do
		local x, z = math.sin(math.rad(degrees)), math.cos(math.rad(degrees))
		local lit = 0
		for _, panel in panels do
			local glow = ShieldShell.glow(panel, x, 0, z)
			lit += if glow > 0 then 1 else 0
			if panel.ux * x + panel.uz * z < 0 then
				equal(glow, 0)
			end
		end
		equal(lit >= 4 and lit <= 20, true, `{lit} at {degrees}`)
	end
end)

test("fresh it looks whole, and red before it goes", function()
	equal(ShieldShell.strain(1), 0)
	equal(ShieldShell.strain(0.7), 0)
	equal(math.abs(ShieldShell.strain(0.4) - 0.5) < 1e-9, true)
	equal(ShieldShell.strain(0.1), 1)
end)

TestKit.finish()
