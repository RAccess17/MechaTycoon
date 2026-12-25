--!strict
-- What a finished activity pays one Operator (docs/economia.md, "Botín por actividad"): a PvE mission or an
-- arena match. Both give experience for the levels (Logic/Levels), and those the blueprints. Returns the whole
-- payment as one Transaction.Change, so it is applied in a single atomic step, and the report their screen
-- shows. The random numbers come in from outside. Pure functions, tested with Lune (tests/Loot.spec.luau).

local Crafting = require("./Crafting")
local Economy = require("../Data/Economy")
local LevelData = require("../Data/Levels")
local Levels = require("./Levels")
local Match = require("./Match")
local Matches = require("../Data/Matches")
local MechaParts = require("../Data/MechaParts")
local Missions = require("../Data/Missions")
local Transaction = require("./Transaction")

local Loot = {}

type Parts = { [string]: MechaParts.Part }

export type Mission = {
	held: boolean, -- won
	cleared: number, -- waves
	waves: number, -- waves the mission had
	threat: number,
	participated: boolean, -- Logic/MissionRules
	missed: number?, -- waves already over when they joined
	elites: number?, -- hostile Frames the squad brought down since then
}

export type Match = {
	share: number, -- of the match they were there for, 0 to 1
	damage: number,
	place: number,
	operators: number, -- who fought it, this one too; never the bots
}

-- The parts of the profile the loot depends on.
export type Operator = {
	read credits: number,
	read blueprints: { [string]: true },
	read missions: number,
	read threat: number,
	read rank: { read xp: number },
}

export type Report = {
	participated: boolean,
	credits: number, -- earned by the activity
	bonus: number, -- the first activity's top up
	xp: number,
	totalXp: number, -- with it
	isotopes: number, -- in all
	elite: number, -- of them, from the hostile Frames
	leveled: number, -- of them, from levels with no blueprint left to give
	threat: number?, -- the threat level this mission opened
	blueprints: { string }, -- newly unlocked
}

local function round(value: number): number
	return math.floor(value + 0.5)
end

-- The waves of the mission this Operator was there for.
local function fought(mission: Mission): number
	return math.max((if mission.held then mission.waves else mission.cleared) - (mission.missed or 0), 0)
end

-- Credits the mission itself earned: only the waves this Operator was there for.
function Loot.credits(mission: Mission): number
	local waves = fought(mission)
	local share = if mission.waves > 0 then waves / mission.waves else 0
	local earned = Economy.MISSION_BASE * share + Economy.MISSION_PER_WAVE * waves
	return round(earned * (Economy.THREAT_PAY[mission.threat] or 1) * (if mission.held then 1 else Economy.LOSS_SHARE))
end

function Loot.missionXp(mission: Mission): number
	local waves = fought(mission)
	local share = if mission.held and mission.waves > 0 then waves / mission.waves else 0
	return round(
		(LevelData.MISSION_HOLD * share + LevelData.MISSION_PER_WAVE * waves) * (LevelData.THREAT[mission.threat] or 1)
	)
end

-- Whether a won mission counts as this Operator's win: a latecomer must have fought enough of it.
function Loot.won(mission: Mission): boolean
	return mission.held and mission.waves - (mission.missed or 0) >= mission.waves * Missions.WIN_SHARE
end

local function nothing(operator: Operator): Report
	return {
		participated = false,
		credits = 0,
		bonus = 0,
		xp = 0,
		totalXp = operator.rank.xp,
		isotopes = 0,
		elite = 0,
		leveled = 0,
		threat = nil,
		blueprints = {},
	}
end

-- The payment both kinds share. An Operator's first activity, won or lost, takes them to level 2 and to the
-- Credits its part costs (RAccess17, 2026-12-21): the first part is made by minute 10.
local function pay(
	operator: Operator,
	parts: Parts,
	credits: number,
	xp: number,
	isotopes: number
): (Transaction.Change, Report)
	local before = operator.rank.xp
	local bonus = 0
	if operator.missions == 0 then
		xp = math.max(xp, Levels.needs(2) - before)
	end
	local blueprints, leveled = Levels.rewards(before, before + xp, operator.blueprints)
	if operator.missions == 0 and blueprints[1] and parts[blueprints[1]] then
		bonus = math.max(Crafting.cost(parts[blueprints[1]]) - operator.credits - credits, 0)
	end
	return {
		credits = credits + bonus,
		isotopes = isotopes + leveled,
		blueprints = if #blueprints > 0 then blueprints else nil,
		missions = 1,
		xp = xp,
	}, {
		participated = true,
		credits = credits,
		bonus = bonus,
		xp = xp,
		totalXp = before + xp,
		isotopes = isotopes + leveled,
		elite = 0,
		leveled = leveled,
		threat = nil,
		blueprints = blueprints,
	}
end

-- A mission's payment, or nil for someone who did not take part: no loot, and the mission does not count.
-- `elites` is a number from 0 (included) to 1 (not included) for each hostile Frame.
function Loot.mission(
	mission: Mission,
	operator: Operator,
	elites: { number },
	parts: Parts
): (Transaction.Change?, Report)
	if not mission.participated then
		return nil, nothing(operator)
	end
	local elite = 0
	for index = 1, mission.elites or 0 do
		local roll = elites[index]
		if roll and roll < Economy.ELITE_CHANCE then
			elite += Economy.ELITE_ISOTOPES
		end
	end
	local change, report = pay(operator, parts, Loot.credits(mission), Loot.missionXp(mission), elite)
	report.elite = elite
	change.threat = operator.threat
	if Loot.won(mission) and mission.threat >= operator.threat then
		change.threat = math.min(mission.threat + 1, Economy.MAX_THREAT)
		report.threat = if change.threat ~= operator.threat then change.threat else nil
	end
	return change, report
end

-- An arena match's payment, or nil for someone who did not take part. The place pays only whoever finished
-- ahead of another Operator.
function Loot.match(match: Match, operator: Operator, parts: Parts): (Transaction.Change?, Report)
	local share = math.clamp(match.share, 0, 1)
	if not Match.participated(match.damage, share) then
		return nil, nothing(operator)
	end
	local ranked = match.place < match.operators
	local credits = Matches.CREDITS + (if ranked and match.place == 1 then Matches.WIN_CREDITS else 0)
	local xp = Matches.XP + (if ranked then Matches.PLACE_XP[match.place] or 0 else 0)
	local isotopes = if match.operators < 2 then 0 elseif ranked then Matches.PLACE_ISOTOPES[match.place] or 1 else 1
	return pay(operator, parts, round(credits * share), round(xp * share), isotopes)
end

return Loot
