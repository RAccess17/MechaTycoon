--!strict
-- Squad scaling of a wave (docs/pve-pvp.md: +60 % health and +40 % enemies per extra player).
-- Pure functions, tested with Lune (tests/Waves.spec.luau).

local Waves = {}

function Waves.count(base: number, players: number, extra: number): number
	return math.floor(base * (1 + extra * math.max(players - 1, 0)) + 0.5)
end

function Waves.health(base: number, players: number, extra: number): number
	return math.floor(base * (1 + extra * math.max(players - 1, 0)) + 0.5)
end

return Waves
