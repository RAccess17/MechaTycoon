--!strict
-- Who is on foot and who is in a Frame (docs/fases.md, Phase 1; docs/pve-pvp.md, "Despliegue").
-- A player joins on foot, as their own Roblox avatar, in their bay (BayService). When they deploy
-- (a mission, MissionService, or the /arma dev command) their active loadout is validated and
-- built here, on the server, becomes their Character and drops from the sky into a zone
-- (Data/Deploy, the Arriving state of Simulation/FrameSimulation). A destroyed Frame drops into
-- the same zone again RESPAWN_TIME later, unless the respawn policy (the mission's) says no.
-- Going back to the base gives them their avatar again in their bay.
-- The combat inputs are on only while the player is in a Frame, so on foot Roblox's own controls
-- and camera drive the avatar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BayService = require(script.Parent.BayService)
local Build = require(ReplicatedStorage.Shared.Logic.Build)
local CombatInputs = require(ReplicatedStorage.Shared.Simulation.CombatInputs)
local CombatService = require(script.Parent.CombatService)
local DataService = require(script.Parent.DataService)
local Deploy = require(ReplicatedStorage.Shared.Data.Deploy)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBuilder = require(ReplicatedStorage.Shared.FrameBuilder)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local ModelValidator = require(script.Parent.Parent.Frame.ModelValidator)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local TelemetryService = require(script.Parent.TelemetryService)

local DeployService = {}

-- The development parts each player deployed with last (DevService), kept for the respawn.
local devParts: { [Player]: { [string]: string } } = {}
-- Landings reported by the simulation, applied after the step (their blast).
local landings: { { player: Instance, at: Vector3 } } = {}
-- Players whose avatar is being loaded, so two requests never load two.
local loading: { [Player]: boolean } = {}
-- The zone each player deployed into last, where a respawn drops them again.
local zones: { [Player]: string } = {}
-- Whether a destroyed Frame drops in again (MissionService counts the respawns). Yes by default.
export type RespawnPolicy = (player: Player) -> boolean
local function noModules(_: Player): string?
	return nil
end
local moduleSource: (Player) -> string? = noModules
local respawnPolicy: RespawnPolicy = function(_player: Player): boolean
	return true
end

local function combatContext(player: Player): InputContext?
	local found = player:FindFirstChild(CombatInputs.CONTEXT_NAME)
	return if found and found:IsA("InputContext") then found else nil
end

local function giveInputs(player: Player)
	if combatContext(player) == nil then
		local context = CombatInputs.create()
		context.Enabled = Frames.of(player) ~= nil
		context.Parent = player
	end
end

local function setCombatInputs(player: Player, on: boolean)
	local context = combatContext(player)
	if context then
		context.Enabled = on
	end
end

-- Where `player`'s Frame (or a match's bot) lands: of the deploy zone's SpawnLocations, the one farthest from
-- the other Frames, so two never land on each other. The Frame faces where the SpawnLocation faces, flattened.
function DeployService.landingPoint(player: Pilots.Pilot, zoneName: string): CFrame?
	local zone = Workspace:FindFirstChild(zoneName)
	if zone == nil then
		return nil
	end
	local others: { Vector3 } = {}
	for _, other in Pilots.all() do
		local frame = other ~= player and Frames.of(other)
		local root = frame and frame.PrimaryPart
		if root then
			table.insert(others, root.Position)
		end
	end
	local best: SpawnLocation?, bestDistance = nil, -math.huge
	for _, item in zone:GetDescendants() do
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
		return nil
	end
	local look = best.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local at = best.Position + Vector3.new(0, best.Size.Y / 2, 0)
	return if flat.Magnitude > 1e-3 then CFrame.lookAt(at, at + flat) else CFrame.new(at)
end

-- Builds the player's active loadout and drops it into `zoneName` (a Workspace folder with
-- SpawnLocations; by default the zone they deployed into last, or Data/Deploy.ZONE). Returns why
-- it could not, if it failed. `devSlots` (development commands only, DevService) swaps parts in
-- for this deploy without saving them or requiring them to be fabricated.
function DeployService.deploy(player: Player, devSlots: { [string]: string }?, zoneName: string?): string?
	if loading[player] then
		return "their avatar is loading"
	end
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
			slots[slot] = if partId ~= "" then partId else nil -- an empty id empties the slot
			owned[partId] = true
		end
	end
	-- Checked again here, not only in the Hangar: a modified build never deploys.
	local problem = Build.validate(slots, owned, MechaParts)
	if problem then
		return problem
	end
	local zone = zoneName or zones[player] or Deploy.ZONE
	local landing = DeployService.landingPoint(player, zone)
	if landing == nil then
		return `no SpawnLocation in Workspace.{zone}`
	end
	zones[player] = zone

	local old = player.Character
	local model, buildProblem = FrameBuilder.build({
		slots = slots,
		weight = Build.totals(slots, MechaParts).weight,
		paint = loadout.paint,
		at = landing + Vector3.new(0, Deploy.ARRIVE_HEIGHT, 0),
		arriving = true,
	})
	if model == nil then
		return buildProblem or "the Frame could not be built"
	end
	model.Name = player.Name
	-- What they chose in this mission stays on (ModuleService).
	local modules = moduleSource(player)
	local root = model.PrimaryPart
	if root and modules then
		root:SetAttribute(FrameSimulation.Attr.Modules, modules)
		local weapon = FrameSimulation.weaponOf(root)
		root:SetAttribute(FrameSimulation.Attr.Ammo, if weapon then weapon.magazine else 0)
	end
	CombatService.registerFrame(player, model, slots.Chassis)
	devParts[player] = devSlots
	player:SetAttribute(Destruction.DOWN, nil)
	model.Parent = Workspace
	player.Character = model
	if old and old ~= model then
		old:Destroy()
	end
	setCombatInputs(player, true)
	return nil
end

-- The player's avatar, standing in their bay. Yields while Roblox loads it.
function DeployService.toBase(player: Player)
	if loading[player] or player.Parent ~= Players then
		return
	end
	loading[player] = true
	local frame = Frames.of(player)
	if frame then
		CombatService.unregisterFrame(player)
		devParts[player] = nil
	end
	zones[player] = nil
	setCombatInputs(player, false)
	local ok, problem = pcall(player.LoadCharacterAsync, player)
	loading[player] = nil
	if not ok then
		warn(`[DeployService] {player.Name}'s avatar did not load: {problem}`)
		return
	end
	if frame and frame.Parent then
		frame:Destroy()
	end
	local character = player.Character
	local spot = BayService.spawnCFrame(player)
	if character and spot then
		character:PivotTo(spot + Vector3.new(0, 3, 0))
	end
	TelemetryService.enteredBase(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Once(function()
			task.wait(Deploy.AVATAR_RESPAWN)
			if player.Character == character then
				DeployService.toBase(player)
			end
		end)
	end
end

-- Who knows a player's mission Modules (ModuleService).
function DeployService.setModuleSource(source: (Player) -> string?)
	moduleSource = source
end

-- Who decides whether a destroyed Frame drops in again (MissionService).
function DeployService.setRespawnPolicy(policy: RespawnPolicy)
	respawnPolicy = policy
end

-- The Frame was destroyed (CombatService): drop it in again later, unless the player has gone
-- back to the base or left in the meantime, or the respawn policy says no.
local function onDestroyed(player: Player, _by: Instance)
	local frame = Frames.of(player)
	if not respawnPolicy(player) then
		return -- out of respawns: they watch their wreck until the mission ends
	end
	task.delay(Destruction.RESPAWN_TIME, function()
		if frame == nil or player.Character ~= frame or player.Parent == nil then
			return
		end
		local problem = DeployService.deploy(player)
		if problem then
			warn(`[DeployService] {player.Name} could not deploy again: {problem}`)
		end
	end)
end

-- Each landing destroys any Frame right under it, outside the simulation step that reported it.
-- Nothing around it is hurt (RAccess17, 2026-12-21).
local function applyLandings()
	for _, landing in landings do
		if Frames.of(landing.player) then
			CombatService.crush(landing.player, landing.at, Deploy.LAND_CRUSH_RADIUS, Deploy.LAND_CRUSH_HEIGHT)
		end
	end
	table.clear(landings)
end

-- Gameplay starts once the player's device has loaded (Player.Presence) and their profile is in.
local function onProfileLoaded(player: Player)
	giveInputs(player)
	while player.Parent == Players and player.Presence ~= Enum.PlayerPresence.Connected do
		player:GetPropertyChangedSignal("Presence"):Wait()
	end
	if player.Character == nil then
		DeployService.toBase(player)
	end
end

function DeployService.Init()
	Players.CharacterAutoLoads = false
	-- SpawnLocations only mark landing points (the test arena, the mission arenas): Roblox must
	-- never stand an avatar on one. Avatars appear in their bay.
	for _, item in Workspace:GetDescendants() do
		if item:IsA("SpawnLocation") then
			item.Enabled = false
		end
	end
end

-- In Studio, every part model is checked against the art rules when the session starts.
local function validateAssets()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local mechaParts = assets and assets:FindFirstChild("MechaParts")
	if mechaParts == nil then
		warn("[DeployService] no Assets/MechaParts: Frames cannot be built")
		return
	end
	local problems = ModelValidator.validateAll(mechaParts)
	for _, problem in problems do
		warn(`[ModelValidator] {problem}`)
	end
end

function DeployService.Start()
	if RunService:IsStudio() then
		validateAssets()
	end
	FrameSimulation.start()
	FrameSimulation.setLandListener(function(player: Instance, at: Vector3)
		table.insert(landings, { player = player, at = at })
	end)
	RunService.PostSimulation:Connect(applyLandings)
	CombatService.addDestroyedHandler(function(pilot, by)
		if pilot:IsA("Player") then
			onDestroyed(pilot, by)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		devParts[player] = nil
		loading[player] = nil
		zones[player] = nil
	end)
	Players.PlayerAdded:Connect(giveInputs)
	DataService.ProfileLoaded:Connect(onProfileLoaded)
	for _, player in Players:GetPlayers() do
		giveInputs(player)
		if DataService.isLoaded(player) and player.Character == nil then
			task.spawn(onProfileLoaded, player)
		end
	end
end

return DeployService
