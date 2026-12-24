--!strict
-- The shell a Frame's shield shows when it is hit (ShieldFxController): panels all around it, on an ellipsoid. Pure
-- functions, tested with Lune (tests/ShieldShell.spec.luau).

local ShieldShell = {}

ShieldShell.ROWS = 8
ShieldShell.COLUMNS = 20
ShieldShell.FLICKER = 0.25 -- share left under which it flickers

local TOP = math.rad(62) -- how far up and down the panels go
local REACH = math.rad(38) -- from where it is hit, the panels that light up
local GAP = 0.9 -- of its cell, a panel's side

export type Panel = {
	-- Its middle's direction on the unit sphere, and its place on the shell, in studs.
	ux: number,
	uy: number,
	uz: number,
	x: number,
	y: number,
	z: number,
	-- Its sides along the shell, unit vectors, and how long each is.
	ax: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	wide: number,
	tall: number,
}

-- The panels of a shell `rx`, `ry`, `rz` studs in radius.
function ShieldShell.panels(rx: number, ry: number, rz: number): { Panel }
	local list: { Panel } = {}
	local across, up = 2 * math.pi / ShieldShell.COLUMNS, 2 * TOP / ShieldShell.ROWS
	for row = 1, ShieldShell.ROWS do
		local v = -TOP + up * (row - 0.5)
		for column = 1, ShieldShell.COLUMNS do
			-- Every other row half a panel aside, as bricks.
			local u = across * (column + (row % 2) * 0.5)
			local cu, su, cv, sv = math.cos(u), math.sin(u), math.cos(v), math.sin(v)
			local ax, az = rx * cv * cu, -rz * cv * su
			local wide = math.sqrt(ax * ax + az * az)
			local bx, by, bz = -rx * sv * su, ry * cv, -rz * sv * cu
			local tall = math.sqrt(bx * bx + by * by + bz * bz)
			table.insert(list, {
				ux = cv * su,
				uy = sv,
				uz = cv * cu,
				x = rx * cv * su,
				y = ry * sv,
				z = rz * cv * cu,
				ax = ax / wide,
				az = az / wide,
				bx = bx / tall,
				by = by / tall,
				bz = bz / tall,
				wide = wide * across * GAP,
				tall = tall * up * GAP,
			})
		end
	end
	return list
end

-- How much a hit from the unit direction (x, y, z) lights a panel, 0 to 1. `reach`: how far from it, radians, if not
-- the usual.
function ShieldShell.glow(panel: Panel, x: number, y: number, z: number, reach: number?): number
	local off = math.acos(math.clamp(panel.ux * x + panel.uy * y + panel.uz * z, -1, 1))
	return math.max(1 - off / (reach or REACH), 0)
end

-- The row, from 1 at its foot, of the panel at `index`.
function ShieldShell.rowOf(index: number): number
	return (index - 1) // ShieldShell.COLUMNS + 1
end

-- How close to breaking it looks with `share` left: 0 above FRESH, 1 from SPENT down. Halfway it is amber.
local FRESH, SPENT = 0.65, 0.15
function ShieldShell.strain(share: number): number
	return math.clamp((FRESH - share) / (FRESH - SPENT), 0, 1)
end

return ShieldShell
