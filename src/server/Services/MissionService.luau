--!strict
-- Relay Defense (docs/pve-pvp.md, "Misiones de la Fase 1: Defensa"; numbers in Data/Missions).
-- One mission at a time per server, at threat I. A squad where everyone is on their first mission
-- plays a shorter one (Missions.FIRST_WAVES).
--   Gathering: the first Operator to hold DESPLEGAR at the deploy pad opens a squad; others who
--              hold it within SQUAD_WINDOW seconds join, up to SQUAD_SIZE.
--   Running:   the squad drops into the arena (DeployService), the waves come (EnemyService), the
--              Relay must survive. Each Operator has RESPAWNS; after them they watch.
--   Ended:     the Relay held after the last wave, or it fell, or nobody is left standing. Everyone is
--              paid at once (LootService) and chooses on their report: deploy again, straight
--              from the arena once the whole squad has chosen, or back to the base on foot.
--              Whoever held DESPLEGAR during the mission joins that next squad.
--              After END_DELAY, whoever has not chosen goes back.
-- The state everyone's HUD shows is a Folder in ReplicatedStorage with attributes (MISSION_*).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local DeployService = require(script.Parent.DeployService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyService = require(script.Parent.EnemyService)
local Frames = require(ReplicatedStorage.Shared.Frames)
local LootService = require(script.Parent.LootService)
local MissionRules = require(ReplicatedStorage.Shared.Logic.MissionRules)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Teams = require(ReplicatedStorage.Shared.Teams)
local Throttle = require(script.Parent.Parent.Throttle)
local Waves = require(ReplicatedStorage.Shared.Logic.Waves)

local MissionService = {}

-- Attributes on ReplicatedStorage.Mission.
MissionService.STATE = "State" -- "Idle" | "Gathering" | "Running" | "Ended"
MissionService.WAVE = "Wave" -- the wave being fought or next, 1-based
MissionService.WAVES = "Waves"
MissionService.DEADLINE = "Deadline" -- Workspace:GetServerTimeNow() when the countdown ends
MissionService.RELAY = "Relay"
MissionService.RELAY_MAX = "RelayMax"
MissionService.RESULT = "Result" -- "Held" | "Fell" | "Wiped" once Ended
-- On each squad member's Player.
MissionService.SQUAD = Teams.SQUAD
MissionService.RESPAWNS = "Respawns"
MissionService.OUT = "OutOfRespawns" -- true once destroyed with none left

type State = "Idle" | "Gathering" | "Running" | "Ended"

local status: Folder
local state: State = "Idle"
local squad: { Player } = {}
local relayIntegrity = 0
local waveIndex = 0
local toSpawn = 0 -- enemies of this wave still to spawn
local spawnTimer = 0
local entries: { BasePart } = {}
local nextEntry = 1
local pausedUntil: number? = nil -- time() the next wave starts, while pausing
local token = 0 -- bumped when a mission starts or ends, so stale timers do nothing
local respawning: { [Player]: boolean } = {} -- down, but dropping in again
local dealt: { [Player]: number } = {} -- health each member took off the enemies
local enemyHealth = 0 -- of every enemy sent in so far
local squadSize = 0 -- members when the mission started
local waves = #Missions.WAVES -- in this mission
local cleared = 0 -- waves
local again: { [Player]: boolean } = {} -- chose to deploy again on their report
local queue: { Player } = {} -- held DESPLEGAR during a mission: first in the next squad
local devWaves: number? = nil -- /mision N: the next mission has this many
local mayChoose = Throttle.new(2, 2)

local function setStatus(name: string, value: any)
	status:SetAttribute(name, value)
end

local function line(prefix: string, text: string, alarm: boolean)
	local members: { Player } = {}
	for _, player in squad do
		if player.Parent then
			table.insert(members, player)
		end
	end
	if #members > 0 then
		Net.MissionLine.FireList(members, { Prefix = prefix, Text = text, Alarm = alarm })
	end
end

local function inSquad(player: Player): boolean
	return table.find(squad, player) ~= nil
end

local function arena(): Instance?
	return Workspace:FindFirstChild(Missions.ARENA)
end

local function relayRoot(): BasePart?
	local zone = arena()
	local relay = zone and zone:FindFirstChild(Missions.RELAY)
	local root = relay and relay:FindFirstChild("Root")
	return if root and root:IsA("BasePart") then root else nil
end

local function setState(next: State)
	state = next
	setStatus(MissionService.STATE, next)
end

local function reset()
	token += 1
	EnemyService.clear()
	for _, player in squad do
		player:SetAttribute(MissionService.SQUAD, nil)
		player:SetAttribute(MissionService.RESPAWNS, nil)
		player:SetAttribute(MissionService.OUT, nil)
	end
	table.clear(squad)
	table.clear(respawning)
	table.clear(dealt)
	table.clear(again)
	cleared = 0
	enemyHealth = 0
	squadSize = 0
	waveIndex = 0
	toSpawn = 0
	pausedUntil = nil
	setStatus(MissionService.WAVE, 0)
	setStatus(MissionService.DEADLINE, 0)
	setStatus(MissionService.RESULT, nil)
	setState("Idle")
end

-- Whether `player` did enough in this mission to be paid (docs/economia.md).
local function participated(player: Player): boolean
	return MissionRules.participated(dealt[player] or 0, enemyHealth, squadSize, Missions.PARTICIPATION_SHARE)
end

local begin: () -> ()

-- Everyone waiting at the pad joins the squad while there is room.
local function takeQueue()
	while #squad < Missions.SQUAD_SIZE and #queue > 0 do
		local player = table.remove(queue, 1) :: Player
		if player.Parent and Frames.of(player) == nil and not inSquad(player) then
			table.insert(squad, player)
			player:SetAttribute(MissionService.SQUAD, true)
		end
	end
end

-- The mission is over: whoever chose to deploy again and whoever waited at the pad are the next
-- squad, the rest go back to the base.
local function conclude()
	local returning: { Player } = {}
	local staying: { Player } = {}
	for _, player in squad do
		table.insert(if again[player] then staying else returning, player)
	end
	reset()
	for _, player in returning do
		if player.Parent then
			task.spawn(DeployService.toBase, player)
		end
	end
	for _, player in staying do
		table.insert(squad, player)
		player:SetAttribute(MissionService.SQUAD, true)
	end
	takeQueue()
	if #squad > 0 then
		begin()
	end
end

-- Nobody left to wait for: do not run the clock down.
local function concludeIfAllChose()
	if state ~= "Ended" then
		return
	end
	for _, player in squad do
		if not again[player] then
			return
		end
	end
	conclude()
end

local function onChoice(player: Player, redeploy: boolean)
	local index = table.find(squad, player)
	if state ~= "Ended" or index == nil or not mayChoose(player) then
		return
	end
	if redeploy then
		again[player] = true
	else
		table.remove(squad, index)
		again[player] = nil
		player:SetAttribute(MissionService.SQUAD, nil)
		player:SetAttribute(MissionService.RESPAWNS, nil)
		player:SetAttribute(MissionService.OUT, nil)
		task.spawn(DeployService.toBase, player)
	end
	concludeIfAllChose()
end

local function finish(result: "Held" | "Fell" | "Wiped")
	if state ~= "Running" then
		return
	end
	setState("Ended")
	setStatus(MissionService.RESULT, result)
	setStatus(MissionService.DEADLINE, Workspace:GetServerTimeNow() + Missions.END_DELAY)
	EnemyService.clear()
	if result == "Held" then
		line("SYS", "RELÉ ASEGURADO · MISIÓN CUMPLIDA", false)
	elseif result == "Fell" then
		line("ALERTA", "RELÉ PERDIDO · MISIÓN FALLIDA", true)
	else
		line("ALERTA", "ESCUADRÓN FUERA DE COMBATE · MISIÓN FALLIDA", true)
	end
	for _, player in squad do
		if player.Parent then
			LootService.pay(player, {
				held = result == "Held",
				cleared = cleared,
				waves = waves,
				threat = Missions.THREAT,
				participated = participated(player),
			})
		end
	end
	local mine = token
	task.delay(Missions.END_DELAY, function()
		if token == mine then
			conclude()
		end
	end)
end

local function startWave(index: number)
	local wave = Missions.WAVES[index]
	waveIndex = index
	pausedUntil = nil
	toSpawn = Waves.count(wave.drones, #squad, Missions.EXTRA_COUNT)
	spawnTimer = 0
	setStatus(MissionService.WAVE, index)
	setStatus(MissionService.DEADLINE, 0)
	line("ALERTA", `OLEADA {index}/{waves} · CONTACTOS ENTRANDO`, true)
end

local function waveCleared()
	cleared = waveIndex
	if waveIndex >= waves then
		finish("Held")
		return
	end
	pausedUntil = time() + Missions.PAUSE
	setStatus(MissionService.WAVE, waveIndex + 1)
	setStatus(MissionService.DEADLINE, Workspace:GetServerTimeNow() + Missions.PAUSE)
	line("SYS", `OLEADA {waveIndex} DESPEJADA · SIGUIENTE EN {Missions.PAUSE} s`, false)
end

local function onRelayHit(damage: number)
	if state ~= "Running" then
		return
	end
	relayIntegrity = math.max(0, relayIntegrity - damage)
	setStatus(MissionService.RELAY, relayIntegrity)
	if relayIntegrity <= 0 then
		finish("Fell")
	end
end

-- Lost if nobody of the squad can fight any more: the last one standing was destroyed for good,
-- left the game, or nobody could deploy.
local function checkWiped()
	if state ~= "Running" then
		return
	end
	local members: { MissionRules.Member } = {}
	for _, player in squad do
		if player.Parent then
			table.insert(members, {
				inFrame = Frames.of(player) ~= nil,
				down = player:GetAttribute(Destruction.DOWN) == true,
				respawning = respawning[player] == true,
			})
		end
	end
	if not MissionRules.anyFighting(members) then
		finish("Wiped")
	end
end

-- Sends one drone in through `entry`. False at the cap of enemies alive.
local function spawnDrone(entry: BasePart): boolean
	local health = Waves.health(Enemies.DRONE.health, #squad, Missions.EXTRA_HEALTH)
	if EnemyService.spawnDrone(entry.Position + Vector3.new(0, Enemies.DRONE.hover, 0), health) == nil then
		return false
	end
	enemyHealth += health
	return true
end

-- A squad member's Frame was destroyed: spend a respawn, or watch until the end.
local function mayRespawn(player: Player): boolean
	if state ~= "Running" or not inSquad(player) then
		return true -- outside the mission (the arenas) always, whatever the squad is doing
	end
	local respawns = player:GetAttribute(MissionService.RESPAWNS)
	local left = if type(respawns) == "number" then respawns else 0
	if left > 0 then
		respawning[player] = true
		player:SetAttribute(MissionService.RESPAWNS, left - 1)
		line("SYS", `{string.upper(player.DisplayName)} · REAPARICIONES: {left - 1}`, false)
		return true
	end
	respawning[player] = nil
	player:SetAttribute(MissionService.OUT, true)
	line("ALERTA", `{string.upper(player.DisplayName)} FUERA DE COMBATE`, true)
	task.defer(checkWiped)
	return false
end

-- How many waves this squad plays: the short version only if it is everyone's first mission.
local function wavesForSquad(): number
	for _, player in squad do
		if not LootService.isFirstMission(player) then
			return #Missions.WAVES
		end
	end
	return Missions.FIRST_WAVES
end

function begin()
	if #squad == 0 then
		reset()
		return
	end
	local relay = relayRoot()
	entries = {}
	local zone = arena()
	for _, item in if zone then zone:GetDescendants() else {} do
		if item:IsA("BasePart") and string.match(item.Name, "^Entrada") then
			table.insert(entries, item)
		end
	end
	if relay == nil or #entries == 0 then
		warn(`[MissionService] Workspace.{Missions.ARENA} needs {Missions.RELAY}/Root and Entrada_* parts`)
		line("ALERTA", "ARENA NO DISPONIBLE", true)
		reset()
		return
	end
	setState("Running")
	squadSize = #squad
	waves = devWaves or wavesForSquad()
	devWaves = nil
	relayIntegrity = Missions.RELAY_INTEGRITY
	setStatus(MissionService.RELAY, relayIntegrity)
	setStatus(MissionService.RELAY_MAX, Missions.RELAY_INTEGRITY)
	setStatus(MissionService.WAVES, waves)
	setStatus(MissionService.WAVE, 1)
	setStatus(MissionService.DEADLINE, Workspace:GetServerTimeNow() + Missions.START_DELAY)
	EnemyService.begin({
		players = squad,
		relay = relay,
		threat = Missions.THREAT,
		onRelayHit = onRelayHit,
		onKilled = function() end,
		onDamaged = function(by: Instance, amount: number)
			if by:IsA("Player") and inSquad(by) then
				dealt[by] = (dealt[by] or 0) + amount
			end
		end,
	})
	for _, player in squad do
		player:SetAttribute(MissionService.RESPAWNS, Missions.RESPAWNS)
		local problem = DeployService.deploy(player, nil, Missions.ARENA)
		if problem then
			warn(`[MissionService] {player.Name} could not deploy: {problem}`)
		end
	end
	line("SYS", "DESPLIEGUE · DEFENSA DEL RELÉ · AMENAZA I", false)
	pausedUntil = time() + Missions.START_DELAY
	waveIndex = 0
	checkWiped()
end

-- Holding DESPLEGAR at the pad: open a squad or join the one gathering.
function MissionService.join(player: Player)
	if Frames.of(player) ~= nil or inSquad(player) then
		return
	end
	if state == "Running" or state == "Ended" then
		if not table.find(queue, player) then
			table.insert(queue, player)
		end
		Net.MissionLine.Fire(
			player,
			{ Prefix = "SYS", Text = "MISIÓN EN CURSO · EN COLA PARA LA SIGUIENTE", Alarm = false }
		)
		return
	end
	if #squad >= Missions.SQUAD_SIZE then
		Net.MissionLine.Fire(player, { Prefix = "SYS", Text = "ESCUADRÓN COMPLETO", Alarm = false })
		return
	end
	table.insert(squad, player)
	player:SetAttribute(MissionService.SQUAD, true)
	if state == "Idle" then
		setState("Gathering")
		token += 1
		local mine = token
		setStatus(MissionService.DEADLINE, Workspace:GetServerTimeNow() + Missions.SQUAD_WINDOW)
		task.delay(Missions.SQUAD_WINDOW, function()
			if token == mine and state == "Gathering" then
				begin()
			end
		end)
	end
	line("SYS", `ESCUADRÓN {#squad}/{Missions.SQUAD_SIZE} · DESPLIEGUE EN CURSO`, false)
end

-- Takes a player out of the squad and the queue: they left the game, or went to another zone.
function MissionService.leave(player: Player)
	local waiting = table.find(queue, player)
	if waiting then
		table.remove(queue, waiting)
	end
	local index = table.find(squad, player)
	if index == nil then
		return
	end
	table.remove(squad, index)
	respawning[player] = nil
	dealt[player] = nil
	again[player] = nil
	player:SetAttribute(MissionService.SQUAD, nil)
	if #squad == 0 then
		conclude()
	else
		checkWiped()
		concludeIfAllChose()
	end
end

-- Development: `count` more drones into the running wave, up to Enemies.MAX_ACTIVE alive (DevService
-- /oleada), to measure a full swarm on a phone. Returns how many came in.
function MissionService.swarm(count: number): number
	if state ~= "Running" then
		return 0
	end
	local spawned = 0
	for i = 1, count do
		local entry = entries[(i - 1) % #entries + 1]
		if not spawnDrone(entry) then
			break
		end
		spawned += 1
	end
	return spawned
end

-- Development: start the gathering squad now instead of waiting, with `count` waves if given
-- (DevService /mision).
function MissionService.startNow(player: Player, count: number?)
	if state == "Idle" or state == "Gathering" then
		devWaves = count and math.clamp(count, 1, #Missions.WAVES)
	end
	if state == "Idle" then
		MissionService.join(player)
	end
	if state == "Gathering" then
		begin()
	end
end

local function update(dt: number)
	if state ~= "Running" then
		return
	end
	if pausedUntil then
		if time() >= pausedUntil then
			startWave(waveIndex + 1)
		end
		return
	end
	if toSpawn > 0 then
		spawnTimer -= dt
		if spawnTimer <= 0 and #entries > 0 then
			local entry = entries[nextEntry]
			nextEntry = nextEntry % #entries + 1
			if spawnDrone(entry) then
				toSpawn -= 1
			end
			spawnTimer = Missions.SPAWN_INTERVAL
		end
	elseif EnemyService.alive() == 0 then
		waveCleared()
	end
end

-- The deploy pad's prompt. Drawn by the client (Style Custom, StationPromptController).
local function makeDeployPrompt()
	local base = Workspace:FindFirstChild(Base.FOLDER)
	local pad = base and base:FindFirstChild(Base.DEPLOY_PAD)
	if not (pad and pad:IsA("BasePart")) then
		warn(`[MissionService] no Workspace.{Base.FOLDER}.{Base.DEPLOY_PAD}: nobody can deploy`)
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DeployPrompt"
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ObjectText = `{Base.DEPLOY_CODE} · {Base.DEPLOY_NAME}`
	prompt.ActionText = Base.DEPLOY_ACTION
	prompt.HoldDuration = Base.DEPLOY_HOLD
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = 24 -- from anywhere on the 36-stud pad
	prompt.RequiresLineOfSight = false
	prompt.Parent = pad
end

function MissionService.Init()
	local folder = Instance.new("Folder")
	folder.Name = "Mission"
	folder.Parent = ReplicatedStorage
	status = folder
	setState("Idle")
end

function MissionService.Start()
	makeDeployPrompt()
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if prompt.Name == "DeployPrompt" then
			MissionService.join(player)
		end
	end)
	DeployService.setRespawnPolicy(mayRespawn)
	Net.ReportChoice.On(onChoice)
	RunService.Heartbeat:Connect(update)
	Players.PlayerRemoving:Connect(MissionService.leave)
end

return MissionService
