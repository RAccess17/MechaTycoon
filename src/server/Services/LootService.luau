--!strict
-- Pays each Operator for a finished mission (docs/economia.md, "Botín por actividad"). The rules
-- are Logic/Loot; the whole payment is one DataService transaction, made the moment the mission
-- ends, so leaving during the report loses nothing. The report itself only informs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Loot = require(ReplicatedStorage.Shared.Logic.Loot)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Net = require(ReplicatedStorage.Shared.Net.Server)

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
	local rolls: Loot.Rolls = { drop = random:NextNumber(), pick = random:NextNumber(), elites = elites }
	local change, report = Loot.roll(mission, profile, rolls, MechaParts)
	if change then
		local ok, problem = DataService.transact(player, `loot:defense_t{mission.threat}`, change)
		if not ok then
			warn(`[LootService] {player.Name} was not paid: {problem}`)
			return
		end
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
		Blueprint = report.blueprint,
		PityLeft = report.pityLeft,
	})
end

function LootService.Init() end

function LootService.Start() end

return LootService
