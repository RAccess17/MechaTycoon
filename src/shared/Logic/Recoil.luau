--!strict
-- Recoil envelope, pure (docs/direccion-arte.md, "Reglas de peso": "el arma vuelve a su sitio
-- en unos 0.15 s"). Each shot is a kick that rises to 1 in `rise` seconds, swings a little past
-- rest (about 11 %, the servo settling: Bungie's boxing analogy) and is exactly 0 after `recover`
-- seconds. Overlapping kicks during sustained fire add up, capped at `cap`.
--
-- Each kick may also carry a side (-1 to 1): Recoil.side sums the kicks weighted by it, so a
-- body that turns with it shudders a different way each shot, even once the sum of the kicks
-- sits at its cap during sustained fire.

local Recoil = {}

export type State = { kicks: { number }, sides: { number } }

function Recoil.new(): State
	return { kicks = {}, sides = {} }
end

-- One kick's amount `t` seconds after it fired.
function Recoil.envelope(t: number, rise: number, recover: number): number
	if t < 0 or t >= recover then
		return 0
	end
	if t < rise then
		return t / rise
	end
	local d = (t - rise) / (recover - rise)
	return (1 - d) ^ 2 * math.cos(d * math.pi * 1.25)
end

function Recoil.kick(state: State, now: number, side: number?)
	table.insert(state.kicks, now)
	table.insert(state.sides, math.clamp(side or 0, -1, 1))
end

-- A shot's side from its number: a fixed run through -1, 0.5, -0.5, 1, 0 that never repeats a
-- side twice in a row.
local SIDES = { -1, 0.5, -0.5, 1, 0 }
function Recoil.sideOf(shot: number): number
	return SIDES[shot % #SIDES + 1]
end

-- Sum of the live kicks at `now`, each weighted by its side, within -cap to cap.
function Recoil.side(state: State, now: number, rise: number, recover: number, cap: number): number
	local total = 0
	for i, at in state.kicks do
		total += Recoil.envelope(now - at, rise, recover) * state.sides[i]
	end
	return math.clamp(total, -cap, cap)
end

-- Sum of the live kicks at `now`; finished kicks are dropped.
function Recoil.amount(state: State, now: number, rise: number, recover: number, cap: number): number
	local total = 0
	local kicks = state.kicks
	for i = #kicks, 1, -1 do
		local t = now - kicks[i]
		if t >= recover then
			table.remove(kicks, i)
			table.remove(state.sides, i)
		else
			total += Recoil.envelope(t, rise, recover)
		end
	end
	return math.min(total, cap)
end

return Recoil
