--!strict
-- Development commands that are not a stress test. "/arma lanzacohetes" (or "rifle", "pulso", "micro") rebuilds
-- the caller's Frame with that part, to try it without fabricating it (decided by
-- RAccess17 on 2026-12-15). Nothing is saved: the profile and its parts stay as they are.
-- "/base" takes the caller back to their bay on foot. "/mision" starts the Relay Defense now
-- instead of waiting SQUAD_WINDOW seconds for others to join; "/mision 3" with that many waves,
-- "/mision 10 2 5" at threat II from wave 5 on. "/oleada 30" adds that many drones
-- to the running mission (up to the 30 alive cap), to measure a full swarm on a phone.
-- "/modulo chain" puts a mission Module on (ids in Data/Modules; several at once, separated by spaces).
-- "/caida" leaves the running mission as if the connection had dropped; deploying again goes back.
-- "/partida" enters the arena; "/partida 20" leaves the running match 20 seconds.
-- Like /prueba, the command only exists in Studio or on a test place from Data/DevAccess.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local DeployService = require(script.Parent.DeployService)
local DevAccess = require(ReplicatedStorage.Shared.Data.DevAccess)
local MatchService = require(script.Parent.MatchService)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MissionService = require(script.Parent.MissionService)
local ModuleService = require(script.Parent.ModuleService)
local StressTest = require(ReplicatedStorage.Shared.Logic.StressTest)
local ZoneService = require(script.Parent.ZoneService)

local DevService = {}

local WEAPON_ALIASES: { [string]: string } = {
	rifle = "rifle_assault_kestrel",
	lanzacohetes = "launcher_rocket_shrike",
	cohetes = "launcher_rocket_shrike",
	minigun = "minigun_heavy_vardek",
	escopeta = "shotgun_double_kestrel",
	pulso = "sh_pulse_cannon",
	micro = "sh_microrockets",
}

local function onWeaponCommand(source: TextSource, text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player == nil or not StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		return
	end
	local name = string.lower(string.match(text, "^%S+%s+(%S+)") or "")
	local weaponId = WEAPON_ALIASES[name] or name
	local part = MechaParts[weaponId]
	if part == nil then
		warn(`[DevService] /arma {name}: unknown part (try rifle, lanzacohetes, pulso or micro)`)
		return
	end
	local problem = DeployService.deploy(player, { [part.slot :: string] = weaponId })
	if problem then
		warn(`[DevService] /arma {name}: {problem}`)
	end
end

local function onBaseCommand(source: TextSource, _text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player == nil or not StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		return
	end
	DeployService.toBase(player)
end

local function onMissionCommand(source: TextSource, text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player == nil or not StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		return
	end
	local count, level, from = string.match(text, "^%S+%s+(%d+)%s*(%d*)%s*(%d*)")
	MissionService.startNow(player, tonumber(count), tonumber(level or ""), tonumber(from or ""))
end

local function onSwarmCommand(source: TextSource, text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player == nil or not StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		return
	end
	local count = tonumber(string.match(text, "^%S+%s+(%d+)")) or 30
	local spawned = MissionService.swarm(math.clamp(count, 1, 30))
	if spawned == 0 then
		warn("[DevService] /oleada: no mission running (start one with /mision), or 30 enemies already alive")
	end
end

-- "/campo" enters the firing range as any player does: a development account's sign leads to the
-- development room instead.
local function onRangeCommand(source: TextSource, _text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player and StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		ZoneService.enter(player, "Range")
	end
end

local function onModuleCommand(source: TextSource, text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player == nil or not StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		return
	end
	local ids = string.match(text, "^%S+%s+(.+)") or ""
	for id in string.gmatch(ids, "%S+") do
		if not ModuleService.give(player, id) then
			warn(`[DevService] /modulo {id}: unknown, or no room for more`)
		end
	end
end

local function onLossCommand(source: TextSource, _text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player and StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		MissionService.simulateLoss(player)
	end
end

local function onMatchCommand(source: TextSource, text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player and StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		MatchService.join(player)
		MatchService.hurry(tonumber(string.match(text, "^%S+%s+(%d+)")))
	end
end

function DevService.Init() end

function DevService.Start()
	if not StressTest.enabled(DevAccess, game.PlaceId, RunService:IsStudio()) then
		return -- the live game: the commands are never created
	end
	local command = Instance.new("TextChatCommand")
	command.Name = "WeaponCommand"
	command.PrimaryAlias = "/arma"
	command.Triggered:Connect(onWeaponCommand)
	command.Parent = TextChatService
	local baseCommand = Instance.new("TextChatCommand")
	baseCommand.Name = "BaseCommand"
	baseCommand.PrimaryAlias = "/base"
	baseCommand.Triggered:Connect(onBaseCommand)
	baseCommand.Parent = TextChatService
	local missionCommand = Instance.new("TextChatCommand")
	missionCommand.Name = "MissionCommand"
	missionCommand.PrimaryAlias = "/mision"
	missionCommand.Triggered:Connect(onMissionCommand)
	missionCommand.Parent = TextChatService
	local swarmCommand = Instance.new("TextChatCommand")
	swarmCommand.Name = "SwarmCommand"
	swarmCommand.PrimaryAlias = "/oleada"
	swarmCommand.Triggered:Connect(onSwarmCommand)
	swarmCommand.Parent = TextChatService
	local rangeCommand = Instance.new("TextChatCommand")
	rangeCommand.Name = "RangeCommand"
	rangeCommand.PrimaryAlias = "/campo"
	rangeCommand.Triggered:Connect(onRangeCommand)
	rangeCommand.Parent = TextChatService
	local moduleCommand = Instance.new("TextChatCommand")
	moduleCommand.Name = "ModuleCommand"
	moduleCommand.PrimaryAlias = "/modulo"
	moduleCommand.Triggered:Connect(onModuleCommand)
	moduleCommand.Parent = TextChatService
	local matchCommand = Instance.new("TextChatCommand")
	matchCommand.Name = "MatchCommand"
	matchCommand.PrimaryAlias = "/partida"
	matchCommand.Triggered:Connect(onMatchCommand)
	matchCommand.Parent = TextChatService
	local lossCommand = Instance.new("TextChatCommand")
	lossCommand.Name = "LossCommand"
	lossCommand.PrimaryAlias = "/caida"
	lossCommand.Triggered:Connect(onLossCommand)
	lossCommand.Parent = TextChatService
end

return DevService
