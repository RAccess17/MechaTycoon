--!strict
-- Who is on whose side (docs/combate-controles.md, "Daño": friendly fire is off). In PvE the
-- squad of a mission are allies (MissionService marks each member with the InSquad attribute);
-- outside a mission, as in the PvP test arena, everyone is an enemy. Phase 2 teams come here.
-- Read the same way by the server (damage) and the client (hit reports, markers, tints).

local Pilots = require("./Pilots")

local Teams = {}

Teams.SQUAD = "InSquad" -- on the Player, written by MissionService

-- On the Player, written by ZoneService: in the development room, where only bots are rivals.
Teams.DEV_ROOM = "InDevRoom"

-- Whether `a` and `b` are different pilots on the same side: nothing they do hurts the other. Bots
-- (Shared/Pilots) stand together against every player.
function Teams.allies(a: Instance, b: Instance): boolean
	if a == b then
		return false
	end
	local botA, botB = Pilots.isBot(a), Pilots.isBot(b)
	if botA or botB then
		return botA and botB
	end
	return (a:GetAttribute(Teams.SQUAD) == true and b:GetAttribute(Teams.SQUAD) == true)
		or (a:GetAttribute(Teams.DEV_ROOM) == true and b:GetAttribute(Teams.DEV_ROOM) == true)
end

return Teams
