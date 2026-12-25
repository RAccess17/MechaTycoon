--!strict
-- The rules of an arena match (Data/Matches; docs/pve-pvp.md, "Todos contra todos"): places, who took part and
-- when it ends. MatchService applies them. Pure functions, tested with Lune (tests/Match.spec.luau).

local Matches = require("../Data/Matches")

local Match = {}

export type Score = {
	kills: number, -- Operators brought down
	damage: number, -- dealt to anyone, bots too
}

-- Whether `a` is ahead of `b`: more kills, and with as many, more damage.
function Match.ahead(a: Score, b: Score): boolean
	if a.kills ~= b.kills then
		return a.kills > b.kills
	end
	return a.damage > b.damage
end

-- The place of `mine` among `others`, 1 for the first. A tie shares the better place.
function Match.place(mine: Score, others: { Score }): number
	local place = 1
	for _, other in others do
		if Match.ahead(other, mine) then
			place += 1
		end
	end
	return place
end

-- The share of a whole match's payment for someone there `present` of the `elapsed` seconds it lasted.
function Match.share(present: number, elapsed: number): number
	if elapsed <= 0 then
		return 0
	end
	return math.clamp(present / elapsed, 0, 1) * math.min(elapsed / Matches.FULL_PAY, 1)
end

-- Whether whoever was there for `share` of the match did enough to be paid.
function Match.participated(damage: number, share: number): boolean
	return damage > 0 and damage >= Matches.PARTICIPATION * share
end

-- Bots to have in with `operators` fighting.
function Match.bots(operators: number): number
	return if operators <= 0 then 0 else math.max(Matches.FILL - operators, 0)
end

return Match
