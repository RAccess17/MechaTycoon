--!strict
-- The zones outside the missions (Data/Zones): the PvP arena, the firing range and the development room. Their prompts
-- in the base deploy the player's Frame there, and the panel in the cockpit (UI/Screens/ZonePanel)
-- takes them back. In the development room the same panel puts bots (BotService) and debugging aids
-- in the server's hands: every request is checked against Data/DevAccess and against where the
-- player is, so none of it exists in the live game.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local BotBrain = require(ReplicatedStorage.Shared.Logic.BotBrain)
local BotService = require(script.Parent.BotService)
local Build = require(ReplicatedStorage.Shared.Logic.Build)
local BuildRules = require(ReplicatedStorage.Shared.Data.BuildRules)
local CombatService = require(script.Parent.CombatService)
local DeployService = require(script.Parent.DeployService)
local DevAccess = require(ReplicatedStorage.Shared.Data.DevAccess)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyService = require(script.Parent.EnemyService)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MissionService = require(script.Parent.MissionService)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local ProfileSchema = require(ReplicatedStorage.Shared.Logic.ProfileSchema)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local StressTest = require(ReplicatedStorage.Shared.Logic.StressTest)
local Teams = require(ReplicatedStorage.Shared.Teams)
local Throttle = require(script.Parent.Parent.Throttle)
local Zones = require(ReplicatedStorage.Shared.Data.Zones)

local ZoneService = {}

local PROMPT = "ZonePrompt"
local FLAGS = { CombatService.INVULNERABLE, FrameSimulation.NO_COOLDOWN }

local mayAsk = Throttle.new(8, 8)

-- The range's drones and turret: theirs alone, apart from any mission's (EnemyService).
local rangeEnemies: { [number]: number } = {} -- which of Zones.TARGET_ENEMIES each id is
local comeBack: (id: number) -> ()
local rangeEncounter: EnemyService.Encounter = {
	players = {},
	relay = nil,
	threat = 1,
	damage = 0,
	engaging = function()
		return 0
	end,
	onRelayHit = function() end,
	onKill = function() end,
	onDamaged = function() end,
	onKilled = function(id: number)
		comeBack(id)
	end,
}
local devEmptied: { () -> () } = {}

local function devAllowed(player: Player): boolean
	return StressTest.enabled(DevAccess, game.PlaceId, RunService:IsStudio())
		and StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio())
end

local function forget(player: Player)
	player:SetAttribute(Zones.ATTRIBUTE, nil)
	player:SetAttribute(Teams.DEV_ROOM, nil)
	for _, flag in FLAGS do
		player:SetAttribute(flag, nil)
	end
	-- The last one out takes the practice Frames away, and the last developer the bots.
	local range, dev = false, false
	for _, other in Players:GetPlayers() do
		local zone = other ~= player and other:GetAttribute(Zones.ATTRIBUTE)
		range = range or zone == "Range"
		dev = dev or zone == "DevRoom"
	end
	if not range then
		BotService.clearTargets()
		table.clear(rangeEnemies)
		EnemyService.dismiss(rangeEncounter)
	end
	if dev then
		return
	end
	BotService.clear()
	BotService.setInvulnerable(false)
	BotService.setMode("Still")
	for _, handler in devEmptied do
		handler()
	end
end

-- Told when the last developer leaves the debug area (DebugService).
function ZoneService.onDevEmptied(handler: () -> ())
	table.insert(devEmptied, handler)
end

-- Which of them stand now.
local function standing(): { number }
	local found = {}
	for _, index in rangeEnemies do
		table.insert(found, index)
	end
	return found
end

local function rangeSpawn(): SpawnLocation?
	local folder = Workspace:FindFirstChild(Zones.ZONES.Range.folder)
	return folder and folder:FindFirstChildWhichIsA("SpawnLocation", true)
end

local function addEnemy(index: number)
	local spawn, target = rangeSpawn(), Zones.TARGET_ENEMIES[index]
	if spawn == nil then
		return
	end
	local ahead = spawn.CFrame.LookVector * Vector3.new(1, 0, 1)
	local at = spawn.Position + ahead * target.ahead + ahead:Cross(Vector3.yAxis) * target.aside
	local patrol = { center = at, radius = target.radius }
	local id = if target.kind == "Turret"
		then EnemyService.spawnTurret(at, Enemies.TURRET.health, rangeEncounter, patrol)
		else EnemyService.spawnDrone(
			at + Vector3.new(0, Enemies.DRONE.hover, 0),
			Enemies.DRONE.health,
			rangeEncounter,
			patrol
		)
	if id then
		rangeEnemies[id] = index
	end
end

function comeBack(id: number)
	local index = rangeEnemies[id]
	rangeEnemies[id] = nil
	if index then
		task.delay(Zones.ENEMY_RESPAWN, function()
			-- Unless everyone has gone meanwhile.
			if BotService.hasTargets() and not table.find(standing(), index) then
				addEnemy(index)
			end
		end)
	end
end

-- The range's practice Frames, if they are not standing yet.
local function addTargets()
	if BotService.hasTargets() then
		return
	end
	local spawn = rangeSpawn()
	if spawn == nil then
		return
	end
	for index in Zones.TARGET_ENEMIES do
		addEnemy(index)
	end
	local ahead = spawn.CFrame.LookVector * Vector3.new(1, 0, 1)
	local right = ahead:Cross(Vector3.yAxis)
	for _, target in Zones.TARGETS do
		local at = spawn.Position + ahead * target.ahead + right * target.aside
		local ground =
			Workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), ShotGroups.params(ShotGroups.SIGHT))
		if ground then
			local slots: { [string]: string } = { Chassis = target.chassis }
			for slot, partId in MechaParts[target.chassis].kit or ProfileSchema.STARTER_SLOTS do
				slots[slot] = if slot == "Chassis" then target.chassis else partId
			end
			local problem =
				BotService.addTarget(slots, CFrame.lookAlong(ground.Position, -ahead), target.mode :: BotBrain.Mode)
			if problem then
				warn(`[ZoneService] no practice Frame: {problem}`)
			end
		end
	end
end

-- Deploys the player's Frame into a zone from the base.
function ZoneService.enter(player: Player, name: string)
	local zone = Zones.ZONES[name]
	if zone == nil or (zone.dev and not devAllowed(player)) or Frames.of(player) ~= nil then
		return
	end
	MissionService.leave(player)
	player:SetAttribute(Zones.ATTRIBUTE, name)
	player:SetAttribute(Teams.DEV_ROOM, if name ~= "Arena" then true else nil)
	local problem = DeployService.deploy(player, nil, zone.folder)
	if problem then
		warn(`[ZoneService] {player.Name} could not deploy to {name}: {problem}`)
		forget(player)
	elseif name == "Range" then
		addTargets()
	end
end

type DevRequest = {
	Action: "AddBot" | "ClearBots" | "Mode" | "Equip" | "Invulnerable" | "NoCooldown" | "BotsInvulnerable",
	Mode: string,
	Chassis: string,
	Weapon: string,
	Shoulder: string,
	System: string,
	On: boolean,
}

-- The build a request names, or nil if its parts do not fit in the slots they say. A Tactical or a
-- Shoulder the chassis cannot carry becomes the first one it can.
local function dress(value: DevRequest): { [string]: string }?
	local chassis = MechaParts[value.Chassis]
	local allowed = chassis and chassis.allowed
	if allowed == nil then
		return nil
	end
	local dressed = {
		Chassis = value.Chassis,
		Weapon = value.Weapon,
		Tactical = ProfileSchema.STARTER_SLOTS.Tactical,
		Shoulder = value.Shoulder,
		System = if value.System ~= "" then value.System else nil,
	} :: { [string]: string }
	for _, slot in BuildRules.CHASSIS_FILTERED_SLOTS do
		local catalog = allowed[slot] or {}
		if not table.find(catalog, dressed[slot]) then
			dressed[slot] = catalog[1]
		end
	end
	local owned: { [string]: true } = {}
	for _, partId in dressed do
		owned[partId] = true
	end
	return if Build.validate(dressed, owned, MechaParts) == nil then dressed else nil
end

-- A bot in front of the player, beside the ones already there, on the ground and facing them.
local function addBot(player: Player, value: DevRequest)
	local slots = dress(value)
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	if slots == nil or root == nil then
		return
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else -Vector3.zAxis
	local right = look:Cross(Vector3.yAxis)
	-- 0, then one to each side, and so on outward.
	local index = BotService.count()
	local column = math.ceil(index / 2) * (if index % 2 == 0 then -1 else 1)
	local at = root.Position + look * Zones.BOT_AHEAD + right * (column * Zones.BOT_APART)
	local ground =
		Workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -200, 0), ShotGroups.params(ShotGroups.SIGHT))
	local folder = Workspace:FindFirstChild(Zones.ZONES.DevRoom.folder)
	if ground == nil or folder == nil or not ground.Instance:IsDescendantOf(folder) then
		Net.MissionLine.Fire(player, { Prefix = "SYS", Text = "SIN ESPACIO AHÍ · APUNTA A OTRO LADO", Alarm = true })
		return
	end
	local problem = BotService.add(slots, CFrame.lookAlong(ground.Position, -look))
	if problem then
		warn(`[ZoneService] no bot: {problem}`)
		Net.MissionLine.Fire(player, { Prefix = "SYS", Text = "LÍMITE DE BOTS ALCANZADO", Alarm = true })
	end
end

local function onDevRequest(player: Player, value: DevRequest)
	if not mayAsk(player) or not devAllowed(player) or player:GetAttribute(Zones.ATTRIBUTE) ~= "DevRoom" then
		return
	end
	local action = value.Action
	if action == "AddBot" then
		addBot(player, value)
	elseif action == "ClearBots" then
		BotService.clear()
	elseif action == "Mode" then
		if table.find(BotBrain.MODES, value.Mode :: any) then
			BotService.setMode(value.Mode :: BotBrain.Mode)
		end
	elseif action == "Equip" then
		local slots = dress(value)
		if slots then
			slots.System = value.System -- empty: none
			DeployService.deploy(player, slots)
		end
	elseif action == "Invulnerable" then
		player:SetAttribute(CombatService.INVULNERABLE, value.On)
	elseif action == "NoCooldown" then
		player:SetAttribute(FrameSimulation.NO_COOLDOWN, value.On)
	elseif action == "BotsInvulnerable" then
		BotService.setInvulnerable(value.On)
	end
end

local function find(path: string): Instance?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for name in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local function makePrompt(parent: Instance, zone: string, object: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ObjectText = object
	prompt.ActionText = Base.DEPLOY_ACTION
	prompt.HoldDuration = Base.DEPLOY_HOLD
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = Zones.REACH
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Zone", zone)
	prompt.Parent = parent
end

-- The arena's terminal in the yard.
local function buildGate(base: Instance)
	local source = find(Zones.GATE_ASSET)
	if source == nil then
		warn(`[ZoneService] no Assets/{Zones.GATE_ASSET}: nobody can enter the arena`)
		return
	end
	local gate = source:Clone() :: Model
	local root = gate:FindFirstChild("Root") :: BasePart
	gate.PrimaryPart = root
	local at = Zones.GATE_AT
	gate:PivotTo(CFrame.new(at.x, root.Size.Y / 2, at.z) * CFrame.Angles(0, math.rad(at.yaw), 0))
	gate.Parent = base
	local spot = gate:FindFirstChild(Zones.GATE_SPOT, true)
	if spot then
		makePrompt(spot, "Arena", `{Zones.GATE_CODE} · {Zones.ZONES.Arena.title}`)
	end
end

-- The firing range and its entrance.
local function buildRange(base: Instance)
	local zone = Zones.ZONES.Range
	local source = zone.asset and find(zone.asset)
	local sign = base:FindFirstChild(Zones.RANGE_SIGN, true)
	if source == nil or not (sign and sign:IsA("BasePart")) then
		warn(`[ZoneService] the range needs its asset and the sign {Zones.RANGE_SIGN}`)
		return
	end
	local room = source:Clone()
	room.Name = zone.folder
	room.Parent = Workspace
	local spot = Instance.new("Attachment")
	spot.Name = "Range"
	spot.Parent = sign
	spot.WorldPosition = Vector3.new(sign.Position.X, Zones.PROMPT_HEIGHT, sign.Position.Z)
	makePrompt(spot, "Range", `{Zones.RANGE_CODE} · {zone.title}`)
end

function ZoneService.Init() end

function ZoneService.Start()
	local base = Workspace:FindFirstChild(Base.FOLDER)
	if base then
		buildGate(base)
		buildRange(base)
	end
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local zone = prompt:GetAttribute("Zone")
		if prompt.Name == PROMPT and type(zone) == "string" then
			ZoneService.enter(player, if zone == "Range" and devAllowed(player) then "DevRoom" else zone)
		end
	end)
	Net.LeaveZone.On(function(player: Player)
		if not mayAsk(player) then
			return
		elseif MissionService.abandon(player) then
			return
		elseif player:GetAttribute(Zones.ATTRIBUTE) ~= nil then
			DeployService.toBase(player)
		end
	end)
	Net.DevRequest.On(onDevRequest)
	-- Back on foot, whatever took them there.
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			if not Frames.isFrame(character) and player:GetAttribute(Zones.ATTRIBUTE) ~= nil then
				forget(player)
			end
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		if player:GetAttribute(Zones.ATTRIBUTE) ~= nil then
			forget(player)
		end
	end)
end

return ZoneService
