--!strict
-- Which bay a player gets when they join the base (docs/economia.md, "La base": 6 bays, one per
-- Operator). Pure functions, tested with Lune (tests/Bays.spec.luau).

local Bays = {}

-- The lowest-numbered free bay of `count`, or nil when all are taken. `taken[index]` is true
-- for a bay that has an owner.
function Bays.firstFree(taken: { [number]: boolean }, count: number): number?
	for index = 1, count do
		if not taken[index] then
			return index
		end
	end
	return nil
end

return Bays
