--!strict
-- Rules of a mission that depend only on who did what (docs/pve-pvp.md, "Misiones de la Fase 1";
-- docs/economia.md, minimum participation). MissionService applies them. Pure functions, tested
-- with Lune (tests/MissionRules.spec.luau).

local MissionRules = {}

export type Member = {
	inFrame: boolean,
	down: boolean, -- their Frame is destroyed
	respawning: boolean, -- destroyed, but about to drop in again
}

-- Whether anyone of the squad can still fight. Without one the mission is lost at once, however
-- many enemies are left.
function MissionRules.anyFighting(members: { Member }): boolean
	for _, member in members do
		if member.inFrame and (not member.down or member.respawning) then
			return true
		end
	end
	return false
end

-- Whether a squad member did enough to be paid: `dealt` damage of at least `share` of their part
-- (1 / squadSize) of all the health the mission sent in. Time alive does not count: a Frame
-- standing still survives long enough (measured on 2026-12-21).
function MissionRules.participated(dealt: number, enemyHealth: number, squadSize: number, share: number): boolean
	return dealt > 0 and dealt >= enemyHealth / math.max(squadSize, 1) * share
end

return MissionRules
