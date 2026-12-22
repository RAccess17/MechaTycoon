--!strict
-- What a finished PvE mission pays one Operator (docs/economia.md, "Botín por actividad"). Returns
-- the whole payment as one Transaction.Change, so it is applied in a single atomic step, and the
-- report their screen shows. The random numbers come in from outside.
-- Pure functions, tested with Lune (tests/Loot.spec.luau).

local BuildRules = require("../Data/BuildRules")
local Crafting = require("./Crafting")
local Economy = require("../Data/Economy")
local MechaParts = require("../Data/MechaParts")
local Transaction = require("./Transaction")

local Loot = {}

type Parts = { [string]: MechaParts.Part }

export type Mission = {
	held: boolean, -- won
	cleared: number, -- waves
	waves: number, -- waves the mission had
	threat: number,
	participated: boolean, -- Logic/MissionRules
}

-- The parts of the profile the loot depends on.
export type Operator = {
	read credits: number,
	read blueprints: { [string]: true },
	read parts: { [string]: true },
	read pity: number,
	read missions: number,
	read threat: number,
}

-- Both from 0 (included) to 1 (not included).
export type Rolls = { drop: number, pick: number }

export type Report = {
	credits: number, -- earned by the mission
	bonus: number, -- the first mission's top up
	isotopes: number,
	blueprint: string?, -- newly unlocked
	pityLeft: number, -- wins until a blueprint is certain, this one already counted
}

-- Credits the mission itself earned.
function Loot.credits(mission: Mission): number
	if mission.held then
		return Economy.MISSION_BASE + Economy.MISSION_PER_WAVE * mission.waves
	end
	local share = if mission.waves > 0 then mission.cleared / mission.waves else 0
	local earned = Economy.MISSION_BASE * share + Economy.MISSION_PER_WAVE * mission.cleared
	return math.floor(earned * Economy.LOSS_SHARE + 0.5)
end

-- Whether a chassis the Operator owns can carry the part. Chassis, legs and weapons always can.
local function usable(partId: string, part: MechaParts.Part, owned: { [string]: true }, parts: Parts): boolean
	if not table.find(BuildRules.CHASSIS_FILTERED_SLOTS, part.slot) then
		return true
	end
	for ownedId in owned do
		local chassis = parts[ownedId]
		local allowed = chassis and chassis.allowed
		if allowed and table.find(allowed[part.slot] or {}, partId) then
			return true
		end
	end
	return false
end

-- Blueprints a mission of `threat` can still drop, sorted: those of its level and below that the
-- Operator lacks. If any fits a chassis they own, only those.
function Loot.pool(threat: number, operator: Operator, parts: Parts): { string }
	local fitting: { string }, all: { string } = {}, {}
	for partId, part in parts do
		local level = Economy.THREAT[part.rarity]
		if level == nil or level > threat or operator.blueprints[partId] then
			continue
		end
		table.insert(all, partId)
		if usable(partId, part, operator.parts, parts) then
			table.insert(fitting, partId)
		end
	end
	local pool = if #fitting > 0 then fitting else all
	table.sort(pool)
	return pool
end

local function pick(pool: { string }, roll: number): string?
	return pool[math.min(math.floor(roll * #pool) + 1, #pool)]
end

-- The payment, or nil for someone who did not take part: no loot, and the mission does not count.
function Loot.roll(mission: Mission, operator: Operator, rolls: Rolls, parts: Parts): (Transaction.Change?, Report)
	if not mission.participated then
		return nil,
			{
				credits = 0,
				bonus = 0,
				isotopes = 0,
				blueprint = nil,
				pityLeft = math.max(Economy.PITY_AFTER - operator.pity + 1, 1),
			}
	end
	local credits = Loot.credits(mission)
	local pool = Loot.pool(mission.threat, operator, parts)
	local bonus, isotopes, pity = 0, 0, operator.pity
	local blueprint: string? = nil

	if operator.missions == 0 then
		local first = Economy.FIRST_BLUEPRINT
		blueprint = if parts[first] and not operator.blueprints[first] then first else pick(pool, rolls.pick)
		pity = 0
		if blueprint then
			bonus = math.max(Crafting.cost(parts[blueprint]) - operator.credits - credits, 0)
		end
	elseif mission.held then
		if pity >= Economy.PITY_AFTER or rolls.drop < Economy.BLUEPRINT_CHANCE then
			blueprint = pick(pool, rolls.pick)
			isotopes = if blueprint then 0 else Economy.DUPLICATE_ISOTOPES
			pity = 0
		else
			pity += 1
		end
	end

	local threat = operator.threat
	if mission.held and mission.threat >= threat then
		threat = math.min(mission.threat + 1, Economy.MAX_THREAT)
	end
	return {
		credits = credits + bonus,
		isotopes = isotopes,
		blueprints = if blueprint then { blueprint } else nil,
		missions = 1,
		pity = pity,
		threat = threat,
	}, {
		credits = credits,
		bonus = bonus,
		isotopes = isotopes,
		blueprint = blueprint,
		pityLeft = Economy.PITY_AFTER - pity + 1,
	}
end

return Loot
