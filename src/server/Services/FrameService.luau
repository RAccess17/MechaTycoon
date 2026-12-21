--!strict
-- Gives each player the combat inputs and deploys their active loadout as their Frame
-- (the Character). The build is validated here, on the server, before it spawns.
-- Phase 0: deploys as soon as the profile loads; the Hangar and Deploy flow come in Phase 1.
-- A Frame at 0 Integrity is destroyed here (Data/Destruction): it explodes at once, its pieces
-- stop colliding and being hit, and it deploys again RESPAWN_TIME after the destruction. The Roblox Reset button
-- asks for the same (SelfDestruct), and so does falling off the map.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Build = require(ReplicatedStorage.Shared.Logic.Build)
local CombatInputs = require(ReplicatedStorage.Shared.Simulation.CombatInputs)
local CombatService = require(script.Parent.CombatService)
local DataService = require(script.Parent.DataService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBuilder = require(script.Parent.Parent.Frame.FrameBuilder)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local ModelValidator = require(script.Parent.Parent.Frame.ModelValidator)
local Net = require(ReplicatedStorage.Shared.Net.Server)

local FrameService = {}

-- The development parts each player deployed with last (DevService), kept for the respawn.
local devParts: { [Player]: { [string]: string } } = {}

local function giveInputs(player: Player)
	if player:FindFirstChild(CombatInputs.CONTEXT_NAME) == nil then
		CombatInputs.create().Parent = player
	end
end

-- Where `player`'s Frame appears: of every SpawnLocation in the Workspace, the one farthest
-- from the other players' Frames, so two players never land on each other (the PvP test arena
-- has one at each end). The Frame faces where the SpawnLocation faces, flattened.
local function spawnPoint(player: Player): CFrame
	local others: { Vector3 } = {}
	for _, other in Players:GetPlayers() do
		local character = other ~= player and other.Character
		local root = character and character.PrimaryPart
		if root then
			table.insert(others, root.Position)
		end
	end
	local best: SpawnLocation?, bestDistance = nil, -math.huge
	for _, item in Workspace:GetDescendants() do
		if item:IsA("SpawnLocation") then
			local nearest = math.huge
			for _, at in others do
				nearest = math.min(nearest, (at - item.Position).Magnitude)
			end
			if nearest > bestDistance then
				best, bestDistance = item, nearest
			end
		end
	end
	if best == nil then
		return CFrame.new(0, 0, 0)
	end
	local look = best.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local at = best.Position + Vector3.new(0, best.Size.Y / 2, 0)
	return if flat.Magnitude > 1e-3 then CFrame.lookAt(at, at + flat) else CFrame.new(at)
end

-- Builds and spawns the player's active loadout. Returns why it could not, if it failed.
-- `devSlots` (development commands only, DevService) swaps parts in for this deploy without
-- saving them or requiring them to be fabricated.
function FrameService.deploy(player: Player, devSlots: { [string]: string }?): string?
	local profile = DataService.read(player)
	if profile == nil then
		return "profile not loaded"
	end
	local loadout = profile.loadouts[profile.activeLoadout]
	if loadout == nil then
		return "no active loadout"
	end
	devSlots = devSlots or devParts[player]
	local slots, owned = loadout.slots, profile.parts
	if devSlots then
		slots, owned = table.clone(slots), table.clone(owned)
		for slot, partId in devSlots do
			slots[slot] = partId
			owned[partId] = true
		end
	end
	local problem = Build.validate(slots, owned, MechaParts)
	if problem then
		return problem
	end

	local old = player.Character
	local model, buildProblem = FrameBuilder.build({
		slots = slots,
		weight = Build.totals(slots, MechaParts).weight,
		at = spawnPoint(player),
	})
	if model == nil then
		return buildProblem or "the Frame could not be built"
	end
	model.Name = player.Name
	CombatService.registerFrame(player, model, slots.Chassis)
	devParts[player] = devSlots
	player:SetAttribute(Destruction.DOWN, nil)
	model.Parent = Workspace
	player.Character = model
	if old and old ~= model then
		old:Destroy()
	end
	return nil
end

-- The Frame reached 0: shut it down, blow it up, deploy again. Nothing happens if the player
-- has been deployed again or left in the meantime.
local function onDestroyed(player: Player, by: Player)
	local frame = player.Character
	if frame == nil or player:GetAttribute(Destruction.DOWN) == true then
		return
	end
	player:SetAttribute(Destruction.DOWN, true)
	Net.FrameDestroyed.FireAll({ Victim = player, By = by })
	local chassis = frame:FindFirstChild("Chassis")
	local center = if chassis and chassis:IsA("Model") then chassis:GetPivot().Position else nil
	-- Fell off the map: nobody down there to hurt, nothing to see.
	if center and center.Y >= Workspace.FallenPartsDestroyHeight + Destruction.FALL_MARGIN then
		CombatService.blast(player, center, Destruction.BLAST_DAMAGE, Destruction.BLAST, 0)
		Net.FrameExploded.FireAll({ Player = player, At = center, Radius = Destruction.BLAST.radius })
	end
	-- What is left is drawn as flying pieces on each client (DestructionFxController): the hidden
	-- Frame holds still and stops colliding and taking shots, so it leaves no invisible wall.
	local root = frame.PrimaryPart
	if root then
		root.Anchored = true
	end
	for _, part in frame:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	task.delay(Destruction.RESPAWN_TIME, function()
		if player.Character ~= frame or player.Parent == nil then
			return
		end
		local problem = FrameService.deploy(player)
		if problem then
			warn(`[FrameService] {player.Name} could not deploy again: {problem}`)
		end
	end)
end

-- A Frame that fell off the map is destroyed like any other.
local function checkFalls()
	local limit = Workspace.FallenPartsDestroyHeight + Destruction.FALL_MARGIN
	for _, player in Players:GetPlayers() do
		local frame = player.Character
		if frame and player:GetAttribute(Destruction.DOWN) ~= true then
			local root = frame.PrimaryPart
			if root == nil or root.Position.Y < limit then
				CombatService.destroy(player)
			end
		end
	end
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

-- In Studio, every part model is checked against the art rules when the session starts.
local function validateAssets()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local mechaParts = assets and assets:FindFirstChild("MechaParts")
	if mechaParts == nil then
		warn("[FrameService] no Assets/MechaParts: Frames cannot be built")
		return
	end
	local problems = ModelValidator.validateAll(mechaParts)
	for _, problem in problems do
		warn(`[ModelValidator] {problem}`)
	end
end

function FrameService.Start()
	if RunService:IsStudio() then
		validateAssets()
	end
	FrameSimulation.start()
	CombatService.setDestroyedHandler(onDestroyed)
	RunService.Heartbeat:Connect(checkFalls)
	Net.SelfDestruct.On(function(player: Player)
		CombatService.destroy(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		devParts[player] = nil
	end)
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
