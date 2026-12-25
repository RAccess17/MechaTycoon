--!strict
-- What the published game tells its creator dashboard besides the economy (docs/economia.md, "Ritmo";
-- docs/fases.md, exit criteria of Phase 1): how far new Operators get, how each mission ends and how
-- long the base keeps people between missions. Roblox only records it in the published game. Nothing
-- here may ever stop the game: every call is protected.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local DataService = require(script.Parent.DataService)

local TelemetryService = {}

-- The first steps, in order. Roblox counts each once for each player.
local FUNNEL = { "Base", "FirstDeploy", "FirstReport", "FirstCraft", "SecondDeploy" }

local inBaseSince: { [Player]: number } = {}

local function safely(call: () -> ())
	local ok, problem = pcall(call)
	if not ok then
		warn(`[TelemetryService] {problem}`)
	end
end

local function step(player: Player, name: string)
	local index = table.find(FUNNEL, name)
	if index then
		safely(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, index, name)
		end)
	end
end

-- `player` stands in the base.
function TelemetryService.enteredBase(player: Player)
	inBaseSince[player] = time()
	step(player, "Base")
end

-- `player` drops into a mission.
function TelemetryService.deployed(player: Player)
	local since = inBaseSince[player]
	inBaseSince[player] = nil
	if since then
		safely(function()
			AnalyticsService:LogCustomEvent(player, "BaseSeconds", math.floor(time() - since))
		end)
	end
	local profile = DataService.read(player)
	if profile and profile.missions <= 1 then
		step(player, if profile.missions == 0 then "FirstDeploy" else "SecondDeploy")
	end
end

-- The mission `player` was in ended: "Held", "Fell" or "Wiped", with `cleared` waves at `threat`.
function TelemetryService.missionEnded(player: Player, result: string, cleared: number, threat: number)
	step(player, "FirstReport")
	safely(function()
		AnalyticsService:LogCustomEvent(player, "MissionEnd", cleared, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = result,
			[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = `Threat{threat}`,
		})
	end)
end

-- The arena match `player` was in ended, with `kills` of theirs and `operators` who fought in it.
function TelemetryService.matchEnded(player: Player, kills: number, operators: number)
	step(player, "FirstReport")
	safely(function()
		AnalyticsService:LogCustomEvent(player, "MatchEnd", kills, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = `Operators{operators}`,
		})
	end)
end

function TelemetryService.Init() end

function TelemetryService.Start()
	DataService.Changed:Connect(function(player: Player, reason: string)
		if string.match(reason, "^craft:") then
			step(player, "FirstCraft")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		inBaseSince[player] = nil
	end)
end

return TelemetryService
