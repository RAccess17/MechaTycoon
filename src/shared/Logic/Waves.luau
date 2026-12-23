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

export type Count = { read drones: number, read turrets: number, read frames: number }

-- What a wave sends in for `players` at a threat that multiplies the numbers by `scale`. The caps
-- are what the arena and the devices can hold.
function Waves.roster(
	wave: Count,
	players: number,
	extra: number,
	scale: number,
	maxTurrets: number,
	maxFrames: number
): Count
	local function of(base: number): number
		return Waves.count(base * scale, players, extra)
	end
	return {
		drones = of(wave.drones),
		turrets = math.min(of(wave.turrets), maxTurrets),
		frames = math.min(of(wave.frames), maxFrames),
	}
end

return Waves
