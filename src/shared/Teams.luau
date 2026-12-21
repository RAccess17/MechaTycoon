--!strict
-- Who is on whose side (docs/combate-controles.md, "Daño": friendly fire is off). In PvE the
-- squad of a mission are allies (MissionService marks each member with the InSquad attribute);
-- outside a mission, as in the PvP test arena, everyone is an enemy. Phase 2 teams come here.
-- Read the same way by the server (damage) and the client (hit reports, markers, tints).

local Teams = {}

Teams.SQUAD = "InSquad" -- on the Player, written by MissionService

-- Whether `a` and `b` are different players on the same side: nothing they do hurts the other.
function Teams.allies(a: Player, b: Player): boolean
	return a ~= b and a:GetAttribute(Teams.SQUAD) == true and b:GetAttribute(Teams.SQUAD) == true
end

return Teams
