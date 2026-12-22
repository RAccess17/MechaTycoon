--!strict
-- Whether a part can be fabricated (docs/economia.md, "Fabricación"): instant, once, forever. The
-- server decides with this (HangarService) and the Hangar's screen shows the same answer.
-- Pure functions, tested with Lune (tests/Crafting.spec.luau).

local Economy = require("../Data/Economy")
local MechaParts = require("../Data/MechaParts")

local Crafting = {}

export type Status = "Owned" | "Locked" | "Expensive" | "Craftable"

export type Wallet = {
	read credits: number,
	read blueprints: { [string]: true },
	read parts: { [string]: true },
}

function Crafting.cost(part: MechaParts.Part): number
	return Economy.CRAFT_COST[part.rarity]
end

function Crafting.status(partId: string, part: MechaParts.Part, wallet: Wallet): Status
	if wallet.parts[partId] then
		return "Owned"
	elseif not wallet.blueprints[partId] then
		return "Locked"
	elseif wallet.credits < Crafting.cost(part) then
		return "Expensive"
	end
	return "Craftable"
end

-- What fabricating `partId` gives: the part, and with a chassis the parts of its kit. Only what the
-- Operator lacks; the kit's blueprints come too, so no mission drops them later.
function Crafting.grants(partId: string, part: MechaParts.Part, wallet: Wallet): ({ string }, { string })
	local parts, blueprints = { partId }, {}
	for _, id in part.kit or {} do
		if not wallet.parts[id] then
			table.insert(parts, id)
		end
		if not wallet.blueprints[id] then
			table.insert(blueprints, id)
		end
	end
	return parts, blueprints
end

return Crafting
