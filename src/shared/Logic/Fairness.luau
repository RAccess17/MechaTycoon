--!strict
-- Fair play for enemies (docs/pve-pvp.md, "Juego limpio"): reaction time, attack turns per
-- player and how a diving drone can be dodged. Applied outside the brains. Pure functions,
-- tested with Lune (tests/Fairness.spec.luau).

local Fairness = {}

-- Whether a point at (dx, dz) from the pilot is inside their view, `look` being where the Frame
-- faces (flat) and `half` half the view cone in radians.
function Fairness.inView(lookX: number, lookZ: number, dx: number, dz: number, half: number): boolean
	local length = math.sqrt(dx * dx + dz * dz)
	local lookLength = math.sqrt(lookX * lookX + lookZ * lookZ)
	if length < 1e-3 or lookLength < 1e-3 then
		return true
	end
	return (lookX * dx + lookZ * dz) / (length * lookLength) >= math.cos(half)
end

-- Seconds from first seeing a Frame to attacking it.
function Fairness.reaction(byThreat: { number }, threat: number, inView: boolean, outOfView: number): number
	local base = byThreat[math.clamp(threat, 1, #byThreat)]
	return if inView then base else base + outOfView
end

-- Whether one more attacker may take a turn on a player who already has `taken` of `cap`.
function Fairness.mayTakeTurn(taken: number, cap: number): boolean
	return taken < cap
end

-- A diving drone turns from heading (cx, cy, cz) toward (wx, wy, wz) at most `maxTurn` radians
-- this step: a dash takes the Frame out of its path faster than it can follow. Both are unit
-- vectors; returns the new unit heading. Plain numbers, so it runs the same in Roblox and Lune.
function Fairness.steer(
	cx: number,
	cy: number,
	cz: number,
	wx: number,
	wy: number,
	wz: number,
	maxTurn: number
): (number, number, number)
	local angle = math.acos(math.clamp(cx * wx + cy * wy + cz * wz, -1, 1))
	if angle <= maxTurn or angle < 1e-4 then
		return wx, wy, wz
	end
	local t = maxTurn / angle
	local x, y, z = cx * (1 - t) + wx * t, cy * (1 - t) + wy * t, cz * (1 - t) + wz * t
	local length = math.sqrt(x * x + y * y + z * z)
	if length < 1e-4 then
		return cx, cy, cz
	end
	return x / length, y / length, z / length
end

return Fairness
