--!strict
-- Relay Defense (docs/pve-pvp.md, "Misiones de la Fase 1: Defensa"; numbers in Data/Missions).
-- One mission at a time per server. A squad where everyone is on their first mission plays a shorter
-- one (Missions.FIRST_WAVES).
--   Gathering: the first Operator to deploy from the pad opens a squad at a threat they have
--              unlocked; others who deploy within SQUAD_WINDOW seconds join it, up to SQUAD_SIZE,
--              whatever they have unlocked (RAccess17, 2026-12-22).
--   Running:   the squad drops into the arena (DeployService), the waves come (EnemyService), the
--              Relay must survive. Each Operator has RESPAWNS; after them they watch. Whoever
--              deploys now, with room in the squad, drops in between waves.
--   Ended:     the Relay held after the last wave, or it fell, or nobody is left standing. Everyone is
--              paid at once (LootService) and chooses on their report: deploy again, straight
--              from the arena once the whole squad has chosen, or back to the base on foot.
--              Whoever waited at the pad, with no room, joins that next squad.
-- Whoever loses the connection keeps their place (RAccess17, 2026-12-23): deploying again takes them
-- straight back with the respawns, Modules, armor and waves they had, and nothing more. If nobody else
-- can fight, the mission holds for them Missions.REJOIN_TIME seconds and the wave starts over.
--              After END_DELAY, whoever has not chosen goes back.
-- The state everyone's HUD shows is a Folder in ReplicatedStorage with attributes (MISSION_*).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local BotService = require(script.Parent.BotService)
local CombatService = require(script.Parent.CombatService)
local DeployService = require(script.Parent.DeployService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyService = require(script.Parent.EnemyService)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Frames = require(ReplicatedStorage.Shared.Frames)
local LootService = require(script.Parent.LootService)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MissionRules = require(ReplicatedStorage.Shared.Logic.MissionRules)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local ModuleService = require(script.Parent.ModuleService)
local Modules = require(ReplicatedStorage.Shared.Logic.Modules)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local RepairService = require(script.Parent.RepairService)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)
local TelemetryService = require(script.Parent.TelemetryService)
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
MissionService.THREAT = "Threat"
MissionService.MEMBERS = "Members" -- in the squad now
MissionService.RESULT = "Result" -- "Held" | "Fell" | "Wiped" once Ended
MissionService.LINK_LOST = "LinkLost" -- true while it holds for whoever lost the connection
-- On each squad member's Player.
MissionService.SQUAD = Teams.SQUAD
MissionService.RESPAWNS = "Respawns"
MissionService.OUT = "OutOfRespawns" -- true once destroyed with none left
MissionService.WAITING = "MissionQueue" -- true while on foot, waiting to drop into the running one

type State = "Idle" | "Gathering" | "Running" | "Ended"

local status: Folder
local state: State = "Idle"
local squad: { Player } = {}
local relayIntegrity = 0
local waveIndex = 0
type Kind = "Drone" | "Turret" | "Frame"
local toSpawn: { Kind } = {} -- enemies of this wave still to spawn, in order
local threat = 1
local spots: { Vector3 } = {} -- where turrets stand
local taken: { [number]: number } = {} -- by turret id, its spot
local spawnTimer = 0
local entries: { BasePart } = {}
local nextEntry = 1
local pausedUntil: number? = nil -- time() the next wave starts, while pausing
local token = 0 -- bumped when a mission starts or ends, so stale timers do nothing
local respawning: { [Player]: boolean } = {} -- down, but dropping in again
local dealt: { [Player]: number } = {} -- health each member took off the enemies
local enemyHealth = 0 -- of every enemy sent in so far
local elites = 0 -- hostile Frames brought down
-- What had happened when each member joined: a latecomer answers only for what came after.
type Since = { waves: number, health: number, elites: number }
local since: { [Player]: Since } = {}
local gone: { [number]: boolean } = {} -- UserIds that gave this mission up: they do not drop in again
-- What each member who lost the connection had, by UserId.
type Place = {
	respawns: number,
	dealt: number,
	since: Since?,
	modules: ModuleService.Held,
	hull: number, -- share of it left, 0 to 1
	untilTime: number, -- time() until when nobody else takes their room, and the mission holds
}
local places: { [number]: Place } = {}
local heldUntil: number? = nil -- time() the mission stops holding for them
local waveStart = { health = 0, elites = 0 } -- what had happened when this wave began
local joining: { Player } = {} -- on foot, dropping in when this wave ends
local squadSize = 0 -- the most members it has had
local waves = #Missions.WAVES -- in this mission
local cleared = 0 -- waves
local again: { [Player]: boolean } = {} -- chose to deploy again on their report
local queue: { Player } = {} -- held DESPLEGAR during a mission: first in the next squad
local devWaves: number? = nil -- /mision N: the next mission has this many
local random = Random.new()
local PAD_REACH = 24 -- studs
local mayChoose = Throttle.new(2, 2)

local dropLatecomers: () -> ()
local joinHandlers: { (Player) -> () } = {}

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

-- Puts the arena in the world. The place may still hold the grey one of milestone 2.
local function buildArena()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local maps = assets and assets:FindFirstChild("Maps")
	local source = maps and maps:FindFirstChild(Missions.ARENA_ASSET)
	if source == nil then
		warn(`[MissionService] no Assets/Maps/{Missions.ARENA_ASSET}`)
		return
	end
	local old = arena()
	if old then
		old:Destroy()
	end
	local new = source:Clone()
	new.Name = Missions.ARENA
	new.Parent = Workspace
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
	BotService.clearHunt()
	ModuleService.clear()
	for _, player in squad do
		player:SetAttribute(MissionService.SQUAD, nil)
		player:SetAttribute(MissionService.RESPAWNS, nil)
		player:SetAttribute(MissionService.OUT, nil)
	end
	table.clear(squad)
	table.clear(respawning)
	table.clear(dealt)
	table.clear(again)
	table.clear(since)
	table.clear(gone)
	table.clear(places)
	heldUntil = nil
	setStatus(MissionService.LINK_LOST, nil)
	table.clear(taken)
	table.clear(toSpawn)
	cleared = 0
	enemyHealth = 0
	elites = 0
	squadSize = 0
	waveIndex = 0
	pausedUntil = nil
	setStatus(MissionService.WAVE, 0)
	setStatus(MissionService.DEADLINE, 0)
	setStatus(MissionService.RESULT, nil)
	setStatus(MissionService.MEMBERS, 0)
	setState("Idle")
end

-- Whether `player` did enough in this mission to be paid (docs/economia.md).
local function participated(player: Player): boolean
	local before = since[player]
	local health = enemyHealth - (if before then before.health else 0)
	return MissionRules.participated(dealt[player] or 0, health, squadSize, Missions.PARTICIPATION_SHARE)
end

local begin: () -> ()

local function addMember(player: Player)
	table.insert(squad, player)
	player:SetAttribute(MissionService.SQUAD, true)
	setStatus(MissionService.MEMBERS, #squad)
end

local function stopWaiting(player: Player)
	for _, list in { queue, joining } do
		local index = table.find(list, player)
		if index then
			table.remove(list, index)
		end
	end
	player:SetAttribute(MissionService.WAITING, nil)
end

-- The highest threat any of the squad has unlocked, up to the one it was playing.
local function squadThreat(): number
	local highest = 1
	for _, player in squad do
		highest = math.max(highest, LootService.threatOf(player))
	end
	return math.min(threat, highest)
end

-- Everyone waiting at the pad joins the squad while there is room.
local function takeQueue()
	while #squad < Missions.SQUAD_SIZE and #queue > 0 do
		local player = table.remove(queue, 1) :: Player
		if player.Parent and Frames.of(player) == nil and not inSquad(player) then
			player:SetAttribute(MissionService.WAITING, nil)
			addMember(player)
		end
	end
end

-- The mission is over: whoever chose to deploy again and whoever waited at the pad are the next
-- squad, the rest go back to the base.
local function conclude()
	-- Whoever was about to drop in is first in the next squad.
	for index = #joining, 1, -1 do
		table.insert(queue, 1, table.remove(joining, index) :: Player)
	end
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
		addMember(player)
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
		setStatus(MissionService.MEMBERS, #squad)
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
	BotService.clearHunt()
	if result == "Held" then
		line("SYS", "RELÉ ASEGURADO · MISIÓN CUMPLIDA", false)
	elseif result == "Fell" then
		line("ALERTA", "RELÉ PERDIDO · MISIÓN FALLIDA", true)
	else
		line("ALERTA", "ESCUADRÓN FUERA DE COMBATE · MISIÓN FALLIDA", true)
	end
	for _, player in squad do
		if player.Parent then
			TelemetryService.missionEnded(player, result, cleared, threat)
			local before = since[player]
			LootService.pay(player, {
				held = result == "Held",
				cleared = cleared,
				waves = waves,
				threat = threat,
				participated = participated(player),
				missed = if before then before.waves else 0,
				elites = elites - (if before then before.elites else 0),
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
	waveStart = { health = enemyHealth, elites = elites }
	local scale = Missions.THREATS[threat].count
	local roster = Waves.roster(wave, #squad, Missions.EXTRA_COUNT, scale, Missions.MAX_TURRETS, Missions.MAX_FRAMES)
	table.clear(toSpawn)
	-- The hostile Frames first, then the turrets: the wave announces itself.
	for _ = 1, roster.frames do
		table.insert(toSpawn, "Frame" :: Kind)
	end
	for _ = 1, roster.turrets do
		table.insert(toSpawn, "Turret" :: Kind)
	end
	for _ = 1, roster.drones do
		table.insert(toSpawn, "Drone" :: Kind)
	end
	spawnTimer = 0
	setStatus(MissionService.WAVE, index)
	setStatus(MissionService.DEADLINE, 0)
	line("ALERTA", `OLEADA {index}/{waves} · CONTACTOS ENTRANDO`, true)
	if roster.frames > 0 then
		line(
			"ALERTA",
			if roster.frames == 1 then "ARMAZÓN HOSTIL EN CAÍDA" else `{roster.frames} ARMAZONES HOSTILES EN CAÍDA`,
			true
		)
	end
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
	if Modules.offeredAfter(threat, waveIndex) then
		for _, player in squad do
			ModuleService.offer(player)
		end
	end
	dropLatecomers()
end

local function onRelayHit(damage: number)
	if state ~= "Running" then
		return
	end
	damage *= ModuleService.relayShare(squad)
	relayIntegrity = math.max(0, math.floor(relayIntegrity - damage + 0.5))
	setStatus(MissionService.RELAY, relayIntegrity)
	if relayIntegrity <= 0 then
		finish("Fell")
	end
end

-- Nobody can fight, but someone who could lost the connection: the arena empties and waits for them.
-- The wave they were in starts over; what it did to the Relay stays.
local function hold(untilTime: number)
	heldUntil = untilTime
	EnemyService.clear()
	BotService.clearHunt()
	table.clear(toSpawn)
	table.clear(taken)
	if pausedUntil == nil then
		waveIndex -= 1
		enemyHealth, elites = waveStart.health, waveStart.elites
	end
	pausedUntil = nil
	local seconds = math.max(0, math.ceil(untilTime - time()))
	setStatus(MissionService.LINK_LOST, true)
	setStatus(MissionService.DEADLINE, Workspace:GetServerTimeNow() + seconds)
	line("ALERTA", `ENLACE PERDIDO · EN ESPERA {seconds} s`, true)
end

-- Lost if nobody of the squad can fight any more: the last one standing was destroyed for good,
-- left, or nobody could deploy. Unless someone who lost the connection may still come back.
local function checkWiped()
	if state ~= "Running" or heldUntil then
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
	if MissionRules.anyFighting(members) then
		return
	end
	local last = 0
	for _, place in places do
		last = math.max(last, place.untilTime)
	end
	if last > time() then
		hold(last)
	elseif #squad == 0 then
		conclude()
	else
		finish("Wiped")
	end
end

-- An enemy's health for this squad and threat.
local function healthOf(base: number): number
	return Waves.health(base * Missions.THREATS[threat].health, #squad, Missions.EXTRA_HEALTH)
end

-- Sends one drone in through `entry`. False at the cap of enemies alive.
local function spawnDrone(entry: BasePart): boolean
	local health = healthOf(Enemies.DRONE.health)
	if EnemyService.spawnDrone(entry.Position + Vector3.new(0, Enemies.DRONE.hover, 0), health) == nil then
		return false
	end
	enemyHealth += health
	return true
end

-- Drops a turret on a free spot. With none free, it does not come: true all the same.
local function spawnTurret(): boolean
	local free: { number } = {}
	local used: { [number]: boolean } = {}
	for _, spot in taken do
		used[spot] = true
	end
	for index in spots do
		if not used[index] then
			table.insert(free, index)
		end
	end
	if #free == 0 then
		return true
	end
	local spot = free[random:NextInteger(1, #free)]
	local health = healthOf(Enemies.TURRET.health)
	local id = EnemyService.spawnTurret(spots[spot], health)
	if id == nil then
		return false
	end
	taken[id] = spot
	enemyHealth += health
	return true
end

-- The entry farthest from every member: a hostile Frame never drops on someone.
local function farEntry(): BasePart
	local best, bestDistance = entries[1], -math.huge
	for _, entry in entries do
		local nearest = random:NextNumber() -- breaks ties
		local closest = math.huge
		for _, player in squad do
			local frame = Frames.of(player)
			local root = frame and frame.PrimaryPart
			if root then
				closest = math.min(closest, (root.Position - entry.Position).Magnitude)
			end
		end
		nearest += if closest == math.huge then 0 else closest
		if nearest > bestDistance then
			best, bestDistance = entry, nearest
		end
	end
	return best
end

local function spawnFrame(relay: BasePart): boolean
	local entry = farEntry()
	local toward = (relay.Position - entry.Position) * Vector3.new(1, 0, 1)
	-- A little inside the wall, and beside whoever dropped here before.
	local aside = toward.Unit:Cross(Vector3.yAxis) * random:NextNumber(-40, 40)
	local feet = Vector3.new(entry.Position.X, entry.Position.Y - entry.Size.Y / 2, entry.Position.Z) + toward.Unit * 15
	local chassis = MechaParts[Enemies.ELITE.slots.Chassis]
	local toughness = Enemies.ELITE.health * healthOf(chassis.integrity or 0) / (chassis.integrity or 1)
	local problem = BotService.hunt(CFrame.lookAlong(feet + aside, toward.Unit), {
		players = squad,
		relay = relay,
		threat = threat,
		toughness = toughness,
		power = Missions.THREATS[threat].damage,
		onRelayHit = onRelayHit,
		onDestroyed = function()
			elites += 1
			line("SYS", "ARMAZÓN HOSTIL DESTRUIDO", false)
		end,
	})
	if problem then
		warn(`[MissionService] no hostile Frame: {problem}`)
		return true -- the mission goes on without it
	end
	enemyHealth += (chassis.integrity or 0) * toughness
	return true
end

local function spawnNext(): boolean
	local kind = toSpawn[1]
	local relay = relayRoot()
	if kind == "Turret" then
		return spawnTurret()
	elseif kind == "Frame" and relay then
		return spawnFrame(relay)
	end
	local entry = entries[nextEntry]
	nextEntry = nextEntry % #entries + 1
	return spawnDrone(entry)
end

-- Where turrets can stand: on top of what there is at each of the arena's spots.
local function findSpots(relay: BasePart): { Vector3 }
	local found: { Vector3 } = {}
	local params = ShotGroups.params(ShotGroups.SIGHT)
	for _, spot in Missions.TURRET_SPOTS do
		local above = Vector3.new(relay.Position.X + spot.x, relay.Position.Y + 150, relay.Position.Z + spot.z)
		local hit = Workspace:Raycast(above, Vector3.new(0, -300, 0), params)
		if hit then
			table.insert(found, hit.Position)
		end
	end
	return found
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

-- Drops a member into the arena, by default with all their respawns.
local function drop(player: Player, respawns: number?)
	player:SetAttribute(MissionService.RESPAWNS, respawns or Missions.RESPAWNS)
	TelemetryService.deployed(player)
	local problem = DeployService.deploy(player, nil, Missions.ARENA)
	if problem then
		warn(`[MissionService] {player.Name} could not deploy: {problem}`)
	end
end

-- Members of the squad, on their way in, or with their place kept after losing the connection.
local function roomTaken(): number
	local kept = 0
	for _, place in places do
		if place.untilTime > time() then
			kept += 1
		end
	end
	return #squad + #joining + kept
end

local function openEncounter(relay: BasePart)
	EnemyService.begin({
		players = squad,
		relay = relay,
		threat = threat,
		damage = Missions.THREATS[threat].damage,
		engaging = BotService.engaging,
		onRelayHit = onRelayHit,
		onKilled = function(id: number)
			taken[id] = nil
		end,
		onKill = function(by: Instance, at: Vector3)
			if by:IsA("Player") and inSquad(by) then
				ModuleService.onKill(by, at)
			end
		end,
		onDamaged = function(by: Instance, amount: number)
			if by:IsA("Player") and inSquad(by) then
				dealt[by] = (dealt[by] or 0) + amount
			end
		end,
	})
end

-- Someone dropped into a mission on hold: it goes on.
local function resume()
	local relay = relayRoot()
	if heldUntil == nil or relay == nil then
		return
	end
	heldUntil = nil
	openEncounter(relay)
	pausedUntil = time() + Missions.START_DELAY
	setStatus(MissionService.LINK_LOST, nil)
	setStatus(MissionService.WAVE, waveIndex + 1)
	setStatus(MissionService.DEADLINE, Workspace:GetServerTimeNow() + Missions.START_DELAY)
end

-- Back after losing the connection: straight into the arena, as they were.
local function comeBack(player: Player, place: Place)
	places[player.UserId] = nil
	stopWaiting(player)
	since[player] = place.since
	dealt[player] = place.dealt
	addMember(player)
	ModuleService.restore(player, place.modules)
	drop(player, place.respawns)
	CombatService.wound(player, place.hull)
	if place.modules.choosing then
		ModuleService.offer(player) -- the offer they left open, as a new one
	end
	resume()
	line("SYS", `{string.upper(player.DisplayName)} RECUPERA EL ENLACE`, false)
end

-- Whoever deployed from the pad during the wave drops in now, while there is room.
function dropLatecomers()
	for index = #joining, 1, -1 do
		local player = joining[index]
		if player.Parent == nil or Frames.of(player) ~= nil then
			stopWaiting(player)
		end
	end
	while #joining > 0 and #squad < Missions.SQUAD_SIZE do
		local player = joining[1]
		local place = places[player.UserId]
		if place then
			comeBack(player, place)
			continue
		end
		stopWaiting(player)
		since[player] = { waves = cleared, health = enemyHealth, elites = elites }
		addMember(player)
		squadSize = math.max(squadSize, #squad)
		drop(player)
		resume()
		ModuleService.offer(player)
		line("SYS", `{string.upper(player.DisplayName)} SE UNE · ESCUADRÓN {#squad}/{Missions.SQUAD_SIZE}`, false)
	end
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
	threat = squadThreat()
	spots = findSpots(relay)
	setStatus(MissionService.THREAT, threat)
	setStatus(MissionService.MEMBERS, #squad)
	relayIntegrity = Missions.RELAY_INTEGRITY
	setStatus(MissionService.RELAY, relayIntegrity)
	setStatus(MissionService.RELAY_MAX, Missions.RELAY_INTEGRITY)
	setStatus(MissionService.WAVES, waves)
	setStatus(MissionService.WAVE, 1)
	setStatus(MissionService.DEADLINE, Workspace:GetServerTimeNow() + Missions.START_DELAY)
	openEncounter(relay)
	for _, player in squad do
		drop(player)
		-- Whoever is on their first mission has enough to look at.
		if not LootService.isFirstMission(player) then
			ModuleService.offer(player)
		end
	end
	line("SYS", `DESPLIEGUE · DEFENSA DEL RELÉ · AMENAZA {Format.roman(threat)}`, false)
	pausedUntil = time() + Missions.START_DELAY
	waveIndex = 0
	checkWiped()
end

local function waitFor(player: Player, list: { Player }, text: string)
	stopWaiting(player)
	table.insert(list, player)
	player:SetAttribute(MissionService.WAITING, true)
	Net.MissionLine.Fire(player, { Prefix = "SYS", Text = text, Alarm = false })
end

-- Told when an Operator asks for the mission, on foot: they give up whatever else they waited for (MatchService).
function MissionService.addJoinHandler(handler: (Player) -> ())
	table.insert(joinHandlers, handler)
end

-- Deploying from the pad: open a squad at `wanted` threat, join the one gathering, or drop into the
-- mission already running.
function MissionService.join(player: Player, wanted: number)
	if Frames.of(player) ~= nil or inSquad(player) then
		return
	end
	for _, handler in joinHandlers do
		handler(player)
	end
	if state == "Running" or state == "Ended" then
		local place = places[player.UserId]
		if place and state == "Running" and #squad < Missions.SQUAD_SIZE then
			return comeBack(player, place)
		end
		local room = roomTaken() < Missions.SQUAD_SIZE or table.find(joining, player) ~= nil
		local late = state == "Ended" or waveIndex >= waves or gone[player.UserId] == true
		if late or not room then
			return waitFor(player, queue, "MISIÓN EN CURSO · EN COLA PARA LA SIGUIENTE")
		end
		waitFor(player, joining, "MISIÓN EN CURSO · CAES AL TERMINAR LA OLEADA")
		if pausedUntil or heldUntil then
			dropLatecomers() -- no wave to wait for
		end
		return
	end
	if #squad >= Missions.SQUAD_SIZE then
		Net.MissionLine.Fire(player, { Prefix = "SYS", Text = "ESCUADRÓN COMPLETO", Alarm = false })
		return
	end
	addMember(player)
	if state == "Idle" then
		threat = math.clamp(wanted, 1, LootService.threatOf(player))
		setStatus(MissionService.THREAT, threat)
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

-- What `player` keeps if they lose the connection now. Nothing once they are out of respawns: coming
-- back would give them another life.
local function placeOf(player: Player): Place?
	if state ~= "Running" or player:GetAttribute(MissionService.OUT) == true then
		return nil
	end
	local respawns = player:GetAttribute(MissionService.RESPAWNS)
	return {
		respawns = if type(respawns) == "number" then respawns else 0,
		dealt = dealt[player] or 0,
		since = since[player],
		modules = ModuleService.held(player),
		hull = CombatService.hullShare(player),
		untilTime = time() + Missions.REJOIN_TIME,
	}
end

-- Takes a player out of the squad and the queue: they gave the mission up, went to another zone or,
-- with `lost`, lost the connection and may come back.
function MissionService.leave(player: Player, lost: boolean?)
	stopWaiting(player)
	local index = table.find(squad, player)
	if index == nil then
		return
	end
	local place = if lost then placeOf(player) else nil
	table.remove(squad, index)
	setStatus(MissionService.MEMBERS, #squad)
	places[player.UserId] = place
	gone[player.UserId] = place == nil
	ModuleService.clear(player)
	since[player] = nil
	respawning[player] = nil
	dealt[player] = nil
	again[player] = nil
	player:SetAttribute(MissionService.SQUAD, nil)
	if state == "Running" then
		checkWiped()
	elseif #squad == 0 then
		conclude()
	else
		concludeIfAllChose()
	end
end

-- Development: `player` as if their connection had dropped, on foot in their bay (DevService /caida).
function MissionService.simulateLoss(player: Player)
	if inSquad(player) and state == "Running" then
		MissionService.leave(player, true)
		player:SetAttribute(MissionService.RESPAWNS, nil)
		task.spawn(DeployService.toBase, player)
	end
end

-- `player` gives up the running mission: back to the base, unpaid. False if they are in none.
function MissionService.abandon(player: Player): boolean
	if not inSquad(player) or state ~= "Running" then
		return false
	end
	MissionService.leave(player)
	player:SetAttribute(MissionService.RESPAWNS, nil)
	player:SetAttribute(MissionService.OUT, nil)
	task.spawn(DeployService.toBase, player)
	return true
end

-- Development: `count` more drones into the running wave, up to Enemies.MAX_ACTIVE alive (DevService
-- /oleada), to measure a full swarm on a phone. Returns how many came in.
function MissionService.swarm(count: number): number
	if state ~= "Running" or heldUntil then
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

-- Development: start the gathering squad now instead of waiting, with `count` waves if given, at
-- threat `level` even if it is locked, from the wave `from` on (DevService /mision).
function MissionService.startNow(player: Player, count: number?, level: number?, from: number?)
	if state == "Idle" or state == "Gathering" then
		devWaves = count and math.clamp(count, 1, #Missions.WAVES)
	end
	if state == "Idle" then
		MissionService.join(player, 1)
	end
	if state == "Gathering" then
		begin()
		if level and squad[1] ~= nil then
			threat = math.clamp(level, 1, #Missions.THREATS)
			setStatus(MissionService.THREAT, threat)
			EnemyService.setThreat(threat, Missions.THREATS[threat].damage)
		end
		if from then
			waveIndex = math.clamp(from, 1, waves) - 1
			setStatus(MissionService.WAVE, waveIndex + 1)
		end
	end
end

local function update(dt: number)
	if state ~= "Running" then
		return
	end
	if heldUntil then
		if time() >= heldUntil then
			heldUntil = nil
			setStatus(MissionService.LINK_LOST, nil)
			if #squad == 0 then
				conclude()
			else
				finish("Wiped")
			end
		end
		return
	end
	if pausedUntil then
		if time() >= pausedUntil then
			startWave(waveIndex + 1)
		end
		return
	end
	if #toSpawn > 0 then
		spawnTimer -= dt
		if spawnTimer <= 0 and #entries > 0 then
			if spawnNext() then
				table.remove(toSpawn, 1)
			end
			spawnTimer = Missions.SPAWN_INTERVAL
		end
	elseif EnemyService.alive() == 0 and BotService.hunting() == 0 then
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
	prompt.MaxActivationDistance = PAD_REACH -- from anywhere on the 36-stud pad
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
	buildArena()
	makeDeployPrompt()
	-- The cards open at the pad or from the global menu (MenuController): anywhere on foot will do.
	Net.DeployMission.On(function(player: Player, wanted: number)
		if mayChoose(player) then
			MissionService.join(player, wanted)
		end
	end)
	-- What a member takes off a hostile Frame counts for their part like any other enemy's health.
	CombatService.addDamagedHandler(function(shooter: Instance, target: Instance, damage: number)
		if state == "Running" and shooter:IsA("Player") and BotService.isHunting(target) and inSquad(shooter) then
			dealt[shooter] = (dealt[shooter] or 0) + damage
		end
	end)
	CombatService.addDestroyedHandler(function(pilot: Instance, by: Instance)
		if state == "Running" and by:IsA("Player") and BotService.isHunting(pilot) and inSquad(by) then
			local frame = Frames.of(pilot)
			local root = frame and frame.PrimaryPart
			if root then
				ModuleService.onKill(by, Frames.chest(root))
			end
		end
	end)
	local zone, relay = arena(), relayRoot()
	if zone and relay then
		RepairService.build(zone, relay.Position - Vector3.new(0, relay.Size.Y / 2, 0))
	end
	DeployService.setRespawnPolicy(mayRespawn)
	Net.ReportChoice.On(onChoice)
	RunService.Heartbeat:Connect(update)
	Players.PlayerRemoving:Connect(function(player: Player)
		MissionService.leave(player, true)
	end)
	-- Back in the server with a place kept: tell them where to go.
	Players.PlayerAdded:Connect(function(player: Player)
		if places[player.UserId] == nil then
			return
		end
		if player.Character == nil then
			player.CharacterAdded:Wait()
		end
		if places[player.UserId] and state == "Running" then
			Net.MissionLine.Fire(
				player,
				{ Prefix = "SYS", Text = "MISIÓN EN CURSO · DESPLIEGA PARA VOLVER", Alarm = true }
			)
		end
	end)
end

return MissionService
