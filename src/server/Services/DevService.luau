--!strict
-- Development commands that are not a stress test. "/arma lanzacohetes" (or "rifle") rebuilds
-- the caller's Frame with that weapon, to try weapons before the Hangar exists (decided by
-- RAccess17 on 2026-12-15). Nothing is saved: the profile and its parts stay as they are.
-- "/base" takes the caller back to their bay on foot, until missions end on their own and send
-- them back (Phase 1, milestone 2).
-- Like /prueba, the command only exists in Studio or on a test place from Data/DevAccess.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local DeployService = require(script.Parent.DeployService)
local DevAccess = require(ReplicatedStorage.Shared.Data.DevAccess)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local StressTest = require(ReplicatedStorage.Shared.Logic.StressTest)

local DevService = {}

local WEAPON_ALIASES: { [string]: string } = {
	rifle = "rifle_assault_kestrel",
	lanzacohetes = "launcher_rocket_shrike",
	cohetes = "launcher_rocket_shrike",
}

local function onWeaponCommand(source: TextSource, text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player == nil or not StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		return
	end
	local name = string.lower(string.match(text, "^%S+%s+(%S+)") or "")
	local weaponId = WEAPON_ALIASES[name] or name
	local part = MechaParts[weaponId]
	if part == nil or part.slot ~= "Weapon" then
		warn(`[DevService] /arma {name}: unknown weapon (try rifle or lanzacohetes)`)
		return
	end
	local problem = DeployService.deploy(player, { Weapon = weaponId })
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
end

return DevService
