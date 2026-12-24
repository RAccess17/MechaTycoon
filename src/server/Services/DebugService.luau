--!strict
-- The debug area (Data/Zones, DevRoom): a wide open square for the accounts of Data/DevAccess, only in Studio
-- or on a test place, where "/debug ..." puts bots, drones and turrets, dresses the pilot and counts what
-- happens (Logic/DebugOrder has the orders; "/debug ayuda" lists them). Asked by RAccess17 on 2026-12-24, so
-- that Claude can run tests in it too: in Studio, ServerStorage.DebugConsole is a BindableFunction that takes
-- the same text, `Invoke("dron 4 60 ataca")`, waits for it to be done and returns what it answers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local BotBrain = require(ReplicatedStorage.Shared.Logic.BotBrain)
local BotService = require(script.Parent.BotService)
local CombatService = require(script.Parent.CombatService)
local DebugOrder = require(ReplicatedStorage.Shared.Logic.DebugOrder)
local DeployService = require(script.Parent.DeployService)
local DevAccess = require(ReplicatedStorage.Shared.Data.DevAccess)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyService = require(script.Parent.EnemyService)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local StressTest = require(ReplicatedStorage.Shared.Logic.StressTest)
local ZoneService = require(script.Parent.ZoneService)
local Zones = require(ReplicatedStorage.Shared.Data.Zones)

local DebugService = {}

local AREA = Zones.DEBUG
local FLOOR_COLOR = Color3.fromHex("33373C")
local LINE_COLOR = Color3.fromHex("4A4F55")
local MARK_COLOR = Color3.fromHex("D9A43A")
local SIGN_COLOR = Color3.fromHex("1E2124")
local THICK = 4 -- studs of floor
local METERS = 0.28 -- a stud
local AHEAD = 80 -- studs, where what is asked for without a distance stands
local APART = 26
local PATROL = 20 -- studs around its place a patrolling drone goes
local LAND_WAIT = 12 -- seconds for a Frame to come down
local EDGE = 20 -- studs from the edge, no closer
local RESPAWN = 3

type Tally = {
	since: number,
	hits: number,
	dealt: number,
	enemyHits: number,
	enemyDealt: number,
	kills: number,
	blows: number, -- times it was hurt
	taken: number,
}
type Placed = { kind: "Drone" | "Turret", at: Vector3, manner: DebugOrder.Manner }

local inside: { Player } = {} -- whom the enemies here hunt
local tallies: { [Player]: Tally } = {}
local placed: { [number]: Placed } = {}
local comesBack = false

local function part(
	name: string,
	size: Vector3,
	at: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local new = Instance.new("Part")
	new.Name = name
	new.Anchored = true
	new.Size = size
	new.Position = at
	new.Color = color
	new.Material = material
	new.TopSurface = Enum.SurfaceType.Smooth
	new.CastShadow = false
	new.Parent = parent
	return new
end

-- A distance on the ground, to be read from the middle.
local function mark(distance: number, way: Vector3, parent: Instance)
	local at = Vector3.new(AREA.x, 0.05, AREA.z) + way * distance
	local plate =
		part(`Marca_{distance}`, Vector3.new(30, 0.1, 10), at, SIGN_COLOR, Enum.Material.SmoothPlastic, parent)
	plate.CFrame = CFrame.lookAlong(at, way)
	plate.CanCollide = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = plate
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromName("RobotoMono", Enum.FontWeight.Bold)
	label.TextSize = 96
	label.TextColor3 = MARK_COLOR
	label.Text = string.format("%d · %d m", distance, math.floor(distance * METERS + 0.5))
	label.Parent = gui
end

local function build()
	local folder = Instance.new("Folder")
	folder.Name = Zones.ZONES.DevRoom.folder
	local center, side = Vector3.new(AREA.x, 0, AREA.z), AREA.side
	part(
		"Suelo",
		Vector3.new(side, THICK, side),
		center - Vector3.new(0, THICK / 2, 0),
		FLOOR_COLOR,
		Enum.Material.Concrete,
		folder
	)
	local half = side / 2
	for offset = -half, half, AREA.grid do
		local main = offset == 0 or math.abs(offset) == half
		local color, wide = if main then MARK_COLOR else LINE_COLOR, if main then 1 else 0.4
		for _, way in { Vector3.xAxis, Vector3.zAxis } do
			local across = Vector3.new(way.Z, 0, way.X)
			local size = Vector3.new(wide, 0.06, wide) + across * (side - wide)
			local line = part(
				"Linea",
				size,
				center + way * offset + Vector3.new(0, 0.03, 0),
				color,
				Enum.Material.SmoothPlastic,
				folder
			)
			line.CanCollide = false
			line.CanQuery = false
		end
	end
	for distance = AREA.mark, half - AREA.mark, AREA.mark do
		for _, way in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			mark(distance, way, folder)
		end
	end
	for _, aside in { 0, -40, 40 } do
		local spot = Instance.new("SpawnLocation")
		spot.Name = "Llegada"
		spot.Anchored = true
		spot.Enabled = false -- only DeployService lands here
		spot.Size = Vector3.new(12, 0.2, 12)
		spot.CFrame = CFrame.new(center + Vector3.new(aside, 0.1, 0))
		spot.Color = SIGN_COLOR
		spot.Material = Enum.Material.Metal
		spot.TopSurface = Enum.SurfaceType.Smooth
		spot.Parent = folder
	end
	folder.Parent = Workspace
end

-- What the enemies here do and tell.
local respawn: (id: number) -> ()
local encounter: EnemyService.Encounter = {
	players = inside,
	relay = nil,
	threat = 1,
	damage = 1,
	engaging = function()
		return 0
	end,
	onRelayHit = function() end,
	onKilled = function(id: number)
		respawn(id)
	end,
	onKill = function(by: Instance)
		local tally = tallies[by :: Player]
		if tally then
			tally.kills += 1
		end
	end,
	onDamaged = function(by: Instance, amount: number)
		local tally = tallies[by :: Player]
		if tally then
			tally.enemyHits += 1
			tally.enemyDealt += amount
		end
	end,
}

local function put(what: Placed): boolean
	local patrol = if what.manner == "Attack"
		then nil
		else { center = what.at, radius = if what.manner == "Patrol" then PATROL else 0 }
	local id = if what.kind == "Turret"
		then EnemyService.spawnTurret(what.at, Enemies.TURRET.health, encounter, patrol)
		else EnemyService.spawnDrone(
			what.at + Vector3.new(0, Enemies.DRONE.hover, 0),
			Enemies.DRONE.health,
			encounter,
			patrol
		)
	if id then
		placed[id] = what
	end
	return id ~= nil
end

function respawn(id: number)
	local what = placed[id]
	placed[id] = nil
	if what and comesBack then
		task.delay(RESPAWN, function()
			if comesBack and #inside > 0 then
				put(what)
			end
		end)
	end
end

local function clearEnemies()
	table.clear(placed)
	EnemyService.dismiss(encounter)
end

local function allowed(player: Player): boolean
	return StressTest.enabled(DevAccess, game.PlaceId, RunService:IsStudio())
		and StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio())
end

local function isInside(player: Player): boolean
	return player:GetAttribute(Zones.ATTRIBUTE) == "DevRoom"
end

local function rootOf(player: Player): BasePart?
	local frame = Frames.of(player)
	return frame and frame.PrimaryPart
end

-- Its Frame once it is on the ground, or nil if it does not get there.
local function landed(player: Player): BasePart?
	local since = os.clock()
	while os.clock() - since < LAND_WAIT do
		local root = rootOf(player)
		if root and root:GetAttribute(FrameSimulation.Attr.Arriving) ~= true then
			return root
		end
		task.wait(0.1)
	end
	return nil
end

-- `count` places in a line across the pilot's view, `distance` studs ahead, kept on the ground there is.
local function places(root: BasePart, count: number, distance: number): { Vector3 }
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 1e-3 then look.Unit else -Vector3.zAxis
	local right = look:Cross(Vector3.yAxis)
	local most = AREA.side / 2 - EDGE
	local found: { Vector3 } = {}
	for index = 1, count do
		local at = root.Position + look * distance + right * (DebugOrder.across(index, count) * APART)
		local x = math.clamp(at.X - AREA.x, -most, most)
		local z = math.clamp(at.Z - AREA.z, -most, most)
		table.insert(found, Vector3.new(AREA.x + x, 0, AREA.z + z))
	end
	return found
end

local function kitOf(chassis: string, parts: { [string]: string }): { [string]: string }
	local slots: { [string]: string } = { Chassis = chassis }
	for slot, partId in MechaParts[chassis].kit or {} do
		slots[slot] = partId
	end
	for slot, partId in parts do
		slots[slot] = partId
	end
	return slots
end

local function newTally(): Tally
	return {
		since = os.clock(),
		hits = 0,
		dealt = 0,
		enemyHits = 0,
		enemyDealt = 0,
		kills = 0,
		blows = 0,
		taken = 0,
	}
end

local function report(tally: Tally): string
	return string.format(
		"%.1f S · A ARMAZONES %d IMPACTOS, %d DE DAÑO · A ENEMIGOS %d, %d, %d DERRIBOS · RECIBIDO %d GOLPES, %d",
		os.clock() - tally.since,
		tally.hits,
		math.floor(tally.dealt + 0.5),
		tally.enemyHits,
		math.floor(tally.enemyDealt + 0.5),
		tally.kills,
		tally.blows,
		math.floor(tally.taken + 0.5)
	)
end

type Run = (player: Player, order: DebugOrder.Order, root: BasePart) -> string

local function placeEnemies(kind: "Drone" | "Turret"): Run
	return function(_player, order, root)
		local count = math.clamp(math.floor(order.numbers[1] or 1), 1, Enemies.MAX_ACTIVE)
		local manner: DebugOrder.Manner = order.manner or "Idle"
		local done = 0
		for _, at in places(root, count, order.numbers[2] or AHEAD) do
			done += if put({ kind = kind, at = at, manner = manner }) then 1 else 0
		end
		return `{done} DE {count} {if kind == "Drone" then "DRONES" else "TORRETAS"} EN EL ÁREA`
	end
end

local RUN: { [DebugOrder.Verb]: Run } = {
	Enter = function()
		return "ÁREA DE DEBUG LISTA · /debug ayuda"
	end,
	Bot = function(_player, order, root)
		local chassis = order.chassis or "chassis_medium_osric"
		local count = math.clamp(math.floor(order.numbers[1] or 1), 1, 7)
		if order.mode then
			BotService.setMode(order.mode :: BotBrain.Mode)
		end
		local done, why = 0, ""
		for _, at in places(root, count, order.numbers[2] or AHEAD) do
			local toward = (root.Position - at) * Vector3.new(1, 0, 1)
			local home = CFrame.lookAlong(at, if toward.Magnitude > 1e-3 then toward.Unit else Vector3.zAxis)
			local refused = BotService.add(kitOf(chassis, order.parts), home)
			if refused then
				why = " · " .. string.upper(refused)
			else
				done += 1
			end
		end
		return `{done} DE {count} BOTS EN EL ÁREA{why}`
	end,
	Mode = function(_player, order)
		BotService.setMode(order.mode :: BotBrain.Mode)
		return `BOTS EN MODO {string.upper(order.mode :: string)}`
	end,
	Drone = placeEnemies("Drone"),
	Turret = placeEnemies("Turret"),
	Clear = function(_player, order)
		if order.what ~= "Enemies" then
			BotService.clear()
		end
		if order.what ~= "Bots" then
			clearEnemies()
		end
		return "ÁREA LIMPIA"
	end,
	Equip = function(player, order, root)
		local worn = root:GetAttribute(FrameSimulation.Attr.Chassis) :: string
		local chassis: string = order.chassis or worn
		local slots = kitOf(chassis, order.parts)
		slots.System = "" -- none
		local problem = DeployService.deploy(player, slots)
		if problem then
			return `NO SE PUDO EQUIPAR: {string.upper(problem)}`
		end
		return if landed(player) then "EQUIPO LISTO" else "EL ARMAZÓN NO ATERRIZÓ"
	end,
	Go = function(_player, order, root)
		local most = AREA.side / 2 - EDGE
		local x, z = math.clamp(order.numbers[1], -most, most), math.clamp(order.numbers[2], -most, most)
		root.CFrame = root.CFrame.Rotation + Vector3.new(AREA.x + x, root.Position.Y, AREA.z + z)
		return string.format("EN %d, %d", x, z)
	end,
	Hull = function(player, order)
		CombatService.wound(player, math.clamp(order.numbers[1], 1, 100) / 100)
		return `BLINDAJE AL {math.clamp(order.numbers[1], 1, 100)} %`
	end,
	Invulnerable = function(player, order)
		if order.what == "Bots" then
			BotService.setInvulnerable(order.on)
		else
			player:SetAttribute(CombatService.INVULNERABLE, order.on)
		end
		return `INVULNERABLE: {if order.on then "SÍ" else "NO"}`
	end,
	Recharge = function(player, order)
		player:SetAttribute(FrameSimulation.NO_COOLDOWN, not order.on)
		return `RECARGAS: {if order.on then "SÍ" else "NO"}`
	end,
	Return = function(_player, order)
		comesBack = order.on
		return `REPONER ENEMIGOS: {if order.on then "SÍ" else "NO"}`
	end,
	Measure = function(player)
		tallies[player] = newTally()
		return "MIDIENDO · /debug cuenta"
	end,
	Report = function(player)
		local tally = tallies[player]
		return if tally then report(tally) else "NADA MEDIDO · /debug medir"
	end,
}

-- Runs an order for `player`, whom it first takes to the area if they are on foot. Yields until it is done.
function DebugService.order(player: Player, text: string): string
	if not allowed(player) then
		return "SIN PERMISO"
	end
	local order, problem = DebugOrder.parse(text)
	if order == nil then
		return problem or "NO ENTIENDO"
	elseif order.verb == "Help" then
		return table.concat(DebugOrder.HELP, "\n")
	end
	if not isInside(player) then
		if Frames.of(player) then
			return "VUELVE ANTES A LA BASE: /base"
		end
		ZoneService.enter(player, "DevRoom")
	end
	local root = landed(player)
	if root == nil or not isInside(player) then
		return "EL ARMAZÓN NO LLEGÓ AL ÁREA"
	end
	if not table.find(inside, player) then
		table.insert(inside, player)
	end
	return RUN[order.verb](player, order, root)
end

-- Adds up what hurts a player: every way of being hurt ends in these two.
local function watchHurt(player: Player)
	local function whole(): number
		local shield, hull = player:GetAttribute("Shield"), player:GetAttribute("Integrity")
		return (if type(shield) == "number" then shield else 0) + (if type(hull) == "number" then hull else 0)
	end
	local last, waiting = whole(), false
	local function changed()
		if waiting then
			return
		end
		waiting = true -- a hit may write both: counted once
		task.defer(function()
			waiting = false
			local now = whole()
			local tally = tallies[player]
			if tally and now < last then
				tally.blows += 1
				tally.taken += last - now
			end
			last = now
		end)
	end
	player:GetAttributeChangedSignal("Shield"):Connect(changed)
	player:GetAttributeChangedSignal("Integrity"):Connect(changed)
	player:GetAttributeChangedSignal(Zones.ATTRIBUTE):Connect(function()
		local at = table.find(inside, player)
		if at and not isInside(player) then
			table.remove(inside, at)
		end
	end)
end

function DebugService.Init() end

function DebugService.Start()
	if not StressTest.enabled(DevAccess, game.PlaceId, RunService:IsStudio()) then
		return -- the live game: neither the area nor the command exist
	end
	build()
	ZoneService.onDevEmptied(function()
		comesBack = false
		clearEnemies()
	end)
	CombatService.addDamagedHandler(function(shooter: Pilots.Pilot, _target, damage: number)
		local tally = tallies[shooter :: Player]
		if tally then
			tally.hits += 1
			tally.dealt += damage
		end
	end)
	for _, player in Players:GetPlayers() do
		watchHurt(player)
	end
	Players.PlayerAdded:Connect(watchHurt)
	Players.PlayerRemoving:Connect(function(player)
		tallies[player] = nil
		local at = table.find(inside, player)
		if at then
			table.remove(inside, at)
		end
	end)
	local command = Instance.new("TextChatCommand")
	command.Name = "DebugCommand"
	command.PrimaryAlias = "/debug"
	command.Triggered:Connect(function(source: TextSource, text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player == nil or not allowed(player) then
			return
		end
		for _, line in string.split(DebugService.order(player, text), "\n") do
			Net.MissionLine.Fire(player, { Prefix = "SYS", Text = line, Alarm = false })
		end
	end)
	command.Parent = TextChatService
	if RunService:IsStudio() then
		local console = Instance.new("BindableFunction")
		console.Name = "DebugConsole"
		console.OnInvoke = function(text: string, who: Player?): string
			local player = who or Players:GetPlayers()[1]
			return if player then DebugService.order(player, text) else "NO HAY NADIE"
		end
		console.Parent = ServerStorage
	end
end

return DebugService
