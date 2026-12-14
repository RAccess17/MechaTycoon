--!strict
-- Gives each player the combat inputs and deploys their active loadout as their Frame
-- (the Character). The build is validated here, on the server, before it spawns.
-- Phase 0: deploys as soon as the profile loads; the Hangar and Deploy flow come in Phase 1.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Build = require(ReplicatedStorage.Shared.Logic.Build)
local CombatInputs = require(ReplicatedStorage.Shared.Simulation.CombatInputs)
local CombatService = require(script.Parent.CombatService)
local DataService = require(script.Parent.DataService)
local FrameBuilder = require(script.Parent.Parent.Frame.FrameBuilder)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)

local FrameService = {}

local function giveInputs(player: Player)
	if player:FindFirstChild(CombatInputs.CONTEXT_NAME) == nil then
		CombatInputs.create().Parent = player
	end
end

local function spawnPoint(): CFrame
	local spawn = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn and spawn:IsA("BasePart") then
		return CFrame.new(spawn.Position + Vector3.new(0, spawn.Size.Y / 2, 0))
	end
	return CFrame.new(0, 0, 0)
end

-- Builds and spawns the player's active loadout. Returns why it could not, if it failed.
function FrameService.deploy(player: Player): string?
	local profile = DataService.read(player)
	if profile == nil then
		return "profile not loaded"
	end
	local loadout = profile.loadouts[profile.activeLoadout]
	if loadout == nil then
		return "no active loadout"
	end
	local problem = Build.validate(loadout.slots, profile.parts, MechaParts)
	if problem then
		return problem
	end

	local old = player.Character
	local model = FrameBuilder.build({
		slots = loadout.slots,
		weight = Build.totals(loadout.slots, MechaParts).weight,
		at = spawnPoint(),
	})
	model.Name = player.Name
	CombatService.resetIntegrity(player, loadout.slots.Chassis)
	model.Parent = Workspace
	player.Character = model
	if old and old ~= model then
		old:Destroy()
	end
	return nil
end

local function onProfileLoaded(player: Player)
	giveInputs(player)
	local problem = FrameService.deploy(player)
	if problem then
		warn(`[FrameService] {player.Name} could not deploy: {problem}`)
	end
end

function FrameService.Init()
	Players.CharacterAutoLoads = false
end

function FrameService.Start()
	FrameSimulation.start()
	Players.PlayerAdded:Connect(giveInputs)
	DataService.ProfileLoaded:Connect(onProfileLoaded)
	for _, player in Players:GetPlayers() do
		giveInputs(player)
		if DataService.isLoaded(player) and player.Character == nil then
			onProfileLoaded(player)
		end
	end
end

return FrameService
