--!strict
-- The Frame's sensors (docs/ui-ux.md, "Lenguaje del HUD: visión de máquina"): each frame works out
-- which enemies are in sight and where they fall on the screen, who aims at this pilot, the squad and the map
-- around, for the HUD to draw (UI/State/SensorState). It only uses what the server already
-- sent; Logic/Sensors keeps to what may be shown, and a camouflaged Frame shows nowhere.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local SensorState = require(script.Parent.Parent.UI.State.SensorState)
local Sensors = require(ReplicatedStorage.Shared.Logic.Sensors)
local SettingsState = require(script.Parent.Parent.UI.State.SettingsState)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)
local WarningState = require(script.Parent.Parent.UI.State.WarningState)

local SensorController = {}

local player = Players.LocalPlayer

local RANGE = 420 -- studs
local LOOK_PERIOD = 0.1 -- seconds between two looks at the same enemy
local FRAME_HALF = Vector2.new(9, 13) -- studs, a little more than a body
local ENEMY_HALF: { [string]: Vector2 } = { Drone = Vector2.new(3, 2.5), Turret = Vector2.new(4.5, 5.5) }
local NAMES: { [string]: string } = { Drone = "DRON", Turret = "TORRETA" }
local MIN_HALF = 7 -- pixels
local REDUCED_BOXES = 4 -- with the HUD's density reduced, or on a small screen
local SMALL_SCREEN = 500 -- pixels of height
local GLINT = 0.09 -- of the screen's height: a glint is as plain from any distance

type Track = {
	contact: Sensors.Contact,
	at: Vector3,
	middle: Vector3, -- of its box; `at` is what the sensors look at
	half: Vector2,
	hull: number,
	shield: number?,
	name: string,
	id: number,
	pilot: Pilots.Pilot?, -- of a Frame
	lookIn: number, -- seconds until its line of sight is checked again
}

local tracks: { [Instance]: Track } = {}
local sight = ShotGroups.params(ShotGroups.SIGHT)

local function track(
	source: Instance,
	at: Vector3,
	eye: Vector3,
	dt: number,
	frame: boolean,
	rival: boolean,
	half: Vector2,
	name: string,
	id: number
): Track
	local entry: Track = tracks[source]
		or {
			contact = { distance = 0, visible = false, frame = frame, rival = rival },
			at = at,
			middle = at,
			half = half,
			hull = 1,
			shield = nil,
			name = name,
			id = id,
			lookIn = math.random() * LOOK_PERIOD,
		}
	tracks[source] = entry
	entry.at = at
	entry.middle = at
	entry.contact.distance = (at - eye).Magnitude
	entry.lookIn -= dt
	if entry.lookIn <= 0 then
		entry.lookIn = LOOK_PERIOD
		entry.contact.visible = entry.contact.distance <= RANGE and Workspace:Raycast(eye, at - eye, sight) == nil
	end
	return entry
end

local function clearAll()
	table.clear(tracks)
	table.clear(SensorState.boxes)
	table.clear(SensorState.allies)
	table.clear(SensorState.threats)
	table.clear(SensorState.glints)
	table.clear(SensorState.dots)
end

local function share(value: any, max: number): number
	return if type(value) == "number" and max > 0 then math.clamp(value / max, 0, 1) else 0
end

local function addDot(at: Vector3, from: Vector3, kind: any, hold: boolean?)
	local x, y = Sensors.onMap(at.X - from.X, at.Z - from.Z, hold)
	if x and y and #SensorState.dots < SensorState.MAX_DOTS then
		table.insert(SensorState.dots, { x = x, y = y, kind = kind })
	end
end

-- Whoever aims at this pilot (WarningState): on the edge if out of the view, and a sniper's glint if in it.
local function warn(camera: Camera, view: Vector2)
	local now = os.clock()
	for key, warning in WarningState.list do
		local frame = Frames.of(warning.source :: any)
		local body = frame and frame.PrimaryPart
		if body == nil or warning.source.Parent == nil or warning.source:GetAttribute(Destruction.DOWN) == true then
			WarningState.list[key] = nil
			continue
		end
		local at = Frames.chest(body)
		local point, onScreen = camera:WorldToViewportPoint(at)
		if not onScreen then
			if #SensorState.threats < SensorState.MAX_THREATS then
				local toward = camera.CFrame:PointToObjectSpace(at)
				-- Straight behind there is no side: it goes to the bottom.
				local x, y, turn = Sensors.edge(toward.X, -toward.Y + math.max(toward.Z, 0) * 0.3, view.X, view.Y)
				table.insert(SensorState.threats, {
					x = x,
					y = y,
					turn = turn,
					lit = Sensors.blink(now - warning.since, warning.locked),
				})
			end
		elseif warning.kind == "Scope" and #SensorState.glints < SensorState.MAX_GLINTS then
			local flicker = 0.85 + 0.15 * math.sin(now * 23)
			table.insert(SensorState.glints, { x = point.X, y = point.Y, size = view.Y * GLINT * flicker })
		end
	end
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local own = Frames.of(player)
	local root = own and own.PrimaryPart
	if camera == nil or root == nil or player:GetAttribute(Destruction.DOWN) == true then
		if next(tracks) ~= nil or #SensorState.dots > 0 then
			clearAll()
		end
		return
	end
	table.clear(SensorState.boxes)
	table.clear(SensorState.allies)
	table.clear(SensorState.threats)
	table.clear(SensorState.glints)
	table.clear(SensorState.dots)
	local eye = camera.CFrame.Position
	local view = camera.ViewportSize
	local perStud = view.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	local seen: { [Instance]: boolean } = {}

	for _, pilot in Pilots.all() do
		local frame = Frames.of(pilot)
		local body = frame and frame.PrimaryPart
		if pilot == player or body == nil or pilot:GetAttribute(Destruction.DOWN) == true then
			continue
		end
		local chest = Frames.chest(body)
		if Teams.allies(player, pilot) then
			addDot(body.Position, root.Position, "Ally")
			local point = camera:WorldToViewportPoint(chest + Vector3.new(0, FRAME_HALF.Y + 4, 0))
			if point.Z > 0 and #SensorState.allies < SensorState.MAX_ALLIES then
				local name = if pilot:IsA("Player") then pilot.DisplayName else pilot.Name
				table.insert(SensorState.allies, { x = point.X, y = point.Y, name = Format.upper(name) })
			end
			continue
		end
		if FrameSimulation.hides(body, eye) then
			continue
		end
		seen[pilot] = true
		local isPlayer = pilot:IsA("Player")
		local name = Format.upper(if isPlayer then (pilot :: Player).DisplayName else pilot.Name)
		local entry = track(pilot, chest, eye, dt, true, isPlayer, FRAME_HALF, name, math.abs(Pilots.id(pilot)) % 1000)
		local shieldMax, hullMax = FrameSimulation.integrityOf(body)
		entry.middle = body.Position
		entry.pilot = pilot
		entry.hull = share(pilot:GetAttribute("Integrity"), hullMax)
		entry.shield = share(pilot:GetAttribute("Shield"), shieldMax)
	end
	local enemies = Workspace:FindFirstChild("Enemies") -- EnemyService
	for _, model in if enemies then enemies:GetChildren() else {} do
		if not model:IsA("Model") then
			continue
		end
		local kind = model:GetAttribute("Kind")
		local key = if type(kind) == "string" then kind else "Drone"
		local at = model:GetPivot().Position + (if key == "Turret" then Vector3.new(0, 5, 0) else Vector3.zero)
		seen[model] = true
		local id = tonumber(string.match(model.Name, "%d+$")) or 0
		local entry = track(model, at, eye, dt, false, false, ENEMY_HALF[key], NAMES[key], id % 1000)
		local health = model:GetAttribute("Health")
		entry.hull = if type(health) == "number" then health else 1
	end

	local contacts: { Sensors.Contact } = {}
	local list: { Track } = {}
	for source, entry in tracks do
		if not seen[source] then
			tracks[source] = nil
			continue
		end
		table.insert(list, entry)
		table.insert(contacts, entry.contact)
	end

	local reduced = SettingsState.get("hudDensity") == 2
	local limit = if reduced or view.Y < SMALL_SCREEN then REDUCED_BOXES else SensorState.MAX_BOXES
	local aimed: SensorState.Box?, aimedOff = nil, math.huge
	for _, index in Sensors.boxed(contacts, limit) do
		local entry = list[index]
		local point = camera:WorldToViewportPoint(entry.middle)
		if point.Z <= 0 then
			continue
		end
		local size = perStud / point.Z
		local half = Vector2.new(math.max(entry.half.X * size, MIN_HALF), math.max(entry.half.Y * size, MIN_HALF))
		local box: SensorState.Box = {
			x = point.X,
			y = point.Y,
			half = half,
			hull = entry.hull,
			shield = entry.shield,
			aimed = false,
			hostile = entry.pilot ~= nil and WarningState.list[`Lock{Pilots.id(entry.pilot)}`] ~= nil,
			name = entry.name,
			track = string.format("TRK-%03d · %.0f m", entry.id, Format.meters(entry.contact.distance)),
		}
		table.insert(SensorState.boxes, box)
		-- Aimed at: the crosshair inside the box, or as near as makes no difference to a small one.
		local dx, dy = math.abs(point.X - view.X / 2), math.abs(point.Y - view.Y / 2)
		local off = dx + dy
		if dx <= math.max(half.X, 24) and dy <= math.max(half.Y, 24) and off < aimedOff then
			aimed, aimedOff = box, off
		end
	end
	if aimed then
		aimed.aimed = true
	end

	local few = Sensors.few(contacts)
	for _, entry in list do
		local through = Sensors.throughWalls(entry.contact, few)
		if entry.contact.visible or through then
			addDot(entry.at, root.Position, if entry.contact.frame then "Elite" else "Enemy", few)
		end
	end
	warn(camera, view)

	local arena = Workspace:FindFirstChild(Missions.ARENA)
	local relay = arena and arena:FindFirstChild(Missions.RELAY)
	if relay and relay:IsA("Model") then
		addDot(relay:GetPivot().Position, root.Position, "Relay", true)
	end
	for _, station in CollectionService:GetTagged("RepairStation") do -- RepairService
		if station:IsA("Model") then
			addDot(station:GetPivot().Position, root.Position, "Station")
		end
	end
	local look = camera.CFrame.LookVector
	SensorState.heading = math.atan2(look.X, -look.Z)
end

function SensorController.Init() end

function SensorController.Start()
	Net.Warning.On(function(value: { Source: Instance?, Kind: "Lock" | "Scope", Level: "None" | "Locking" | "Locked" })
		local source = value.Source
		if source == nil then
			return
		end
		local key = `{value.Kind}{Pilots.id(source :: any)}`
		local last = WarningState.list[key]
		WarningState.list[key] = if value.Level == "None"
			then nil
			else {
				source = source,
				kind = value.Kind,
				locked = value.Level == "Locked",
				since = if last then last.since else os.clock(),
			}
	end)
	RunService:BindToRenderStep("Sensors", Enum.RenderPriority.Camera.Value + 7, FrameBudget.wrap("Sensors", update))
end

return SensorController
