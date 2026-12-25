--!strict
-- Pays each Operator for a finished mission or arena match (docs/economia.md, "Botín por actividad"). The rules
-- are Logic/Loot; the whole payment is one DataService transaction, made the moment it
-- ends, so leaving during the report loses nothing. The report itself only informs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Loot = require(ReplicatedStorage.Shared.Logic.Loot)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Transaction = require(ReplicatedStorage.Shared.Logic.Transaction)

local LootService = {}

local random = Random.new()

-- Whether the next mission `player` is paid for is their first.
function LootService.isFirstMission(player: Player): boolean
	local profile = DataService.read(player)
	return profile ~= nil and profile.missions == 0
end

-- The highest threat `player` may open a mission at.
function LootService.threatOf(player: Player): number
	local profile = DataService.read(player)
	return if profile then profile.threat else 1
end

-- Applies the payment. False if it could not be made: then there is nothing to report.
local function give(player: Player, reason: string, change: Transaction.Change?): boolean
	if change == nil then
		return true
	end
	local ok, problem = DataService.transact(player, reason, change)
	if not ok then
		warn(`[LootService] {player.Name} was not paid: {problem}`)
	end
	return ok
end

function LootService.pay(player: Player, mission: Loot.Mission)
	local profile = DataService.read(player)
	if profile == nil then
		warn(`[LootService] {player.Name} has no profile: not paid`)
		return
	end
	local elites: { number } = {}
	for index = 1, mission.elites or 0 do
		elites[index] = random:NextNumber()
	end
	local change, report = Loot.mission(mission, profile, elites, MechaParts)
	if not give(player, `loot:defense_t{mission.threat}`, change) then
		return
	end
	Net.MissionReport.Fire(player, {
		Held = mission.held,
		Cleared = mission.cleared,
		Waves = mission.waves,
		Participated = mission.participated,
		Credits = report.credits,
		Bonus = report.bonus,
		Isotopes = report.isotopes,
		Elite = report.elite,
		Threat = mission.threat,
		Missed = mission.missed or 0,
		Unlocked = report.threat,
		Xp = report.xp,
		TotalXp = report.totalXp,
		Leveled = report.leveled,
		Blueprints = report.blueprints,
	})
end

export type Standing = { player: Player, kills: number, deaths: number }

-- Pays an arena match (MatchService). `standings` are everyone in it, the first one first; `bots`, those this
-- Operator brought down.
function LootService.payMatch(player: Player, match: Loot.Match, bots: number, standings: { Standing })
	local profile = DataService.read(player)
	if profile == nil then
		warn(`[LootService] {player.Name} has no profile: not paid`)
		return
	end
	local change, report = Loot.match(match, profile, MechaParts)
	if not give(player, "loot:match_ffa", change) then
		return
	end
	local rows = {}
	for index, standing in standings do
		rows[index] = {
			Name = standing.player.DisplayName,
			Kills = math.min(standing.kills, 255),
			Deaths = math.min(standing.deaths, 255),
			Own = standing.player == player,
		}
	end
	Net.MatchReport.Fire(player, {
		Participated = report.participated,
		Place = match.place,
		Credits = report.credits,
		Bonus = report.bonus,
		Isotopes = report.isotopes,
		Leveled = report.leveled,
		Xp = report.xp,
		TotalXp = report.totalXp,
		Blueprints = report.blueprints,
		Bots = math.min(bots, 255),
		Standings = rows,
	})
end

function LootService.Init() end

function LootService.Start() end

return LootService
