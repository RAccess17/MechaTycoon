--!strict
-- Burning thermite (Data/Weapons.Pool): who stands on a pool. Pure functions, tested with Lune
-- (tests/Thermite.spec.luau). The server decides with them (ThermiteService).

local Weapons = require("../Data/Weapons")

local Thermite = {}

local FOOT = 2 -- studs a Frame's feet reach out from its middle
local BELOW = 3 -- studs under the pool that still count: uneven ground

-- Whether feet (x, y, z) studs from the middle of a pool are on it: over its height, a jump, they are not.
function Thermite.under(x: number, y: number, z: number, pool: Weapons.Pool): boolean
	local reach = pool.radius + FOOT
	return y <= pool.height and y >= -BELOW and x * x + z * z <= reach * reach
end

return Thermite
