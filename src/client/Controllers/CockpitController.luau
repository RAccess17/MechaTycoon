--!strict
-- The cockpit's inside around the view (docs/direccion-arte.md, "Cabina en primera persona";
-- Assets/Cockpits, one for each chassis; approved by RAccess17 on 2026-12-23): a local copy right before
-- the camera, nearer than the arms and the weapon, which are seen through its screen. Its pieces hold
-- to the edges and the corners of the screen, each at its own depth, so it fits any shape of it. Its
-- three monitors are lit: the HUD draws the map, the mission and the Modules on their glass
-- (UI/State/CockpitScreens). It sways a little with the weapon. With the hull critical its lamps, its
-- frame's light and its monitors beat in red, and so does the big screen behind it (CriticalGlass).
-- A heavy blow (Logic/CockpitShock) makes it jump, throws sparks, lights the lamps and fills the monitors
-- with static; small hits do not. The camera shake setting tones it down. The player may reduce or hide it (Data/Settings); a small screen reduces it by itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraController = require(script.Parent.CameraController)
local CockpitScreens = require(script.Parent.Parent.UI.State.CockpitScreens)
local CockpitShock = require(ReplicatedStorage.Shared.Logic.CockpitShock)
local CockpitZoom = require(ReplicatedStorage.Shared.Logic.CockpitZoom)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local SettingsState = require(script.Parent.Parent.UI.State.SettingsState)
local Tokens = require(script.Parent.Parent.UI.Styles.Tokens)

local CockpitController = {}

local player = Players.LocalPlayer

local DEPTH = 0.3 -- studs before the camera: past its near plane, nearer than the weapon
local VIEW_DEPTH = 0.45 -- of the big screen: just past the farthest of the cockpit
local AUTHORED = 10 -- studs that are half the screen's height in the models
local REDUCED_OUT = 0.45 -- how far the reduced one draws back, in shares of a post's width
local POST = 1.7 -- studs, as authored
local SWAY = 0.012 -- of the weapon's sway
local SMALL_SCREEN = 500 -- pixels of height
local SPARK_COLOR = Color3.fromHex("FFC27A")
local SPARK_LIFE = 0.55 -- seconds
local SPARK_FALL = 26 -- in the models' units, a second squared
local LAMP_ON = Color3.fromHex("E5484D")
local LAMP_OFF = Color3.fromHex("4A2A2C")

local SCREEN_LIGHT = 1.5 -- the glass's brightness
local MOST_GROWN = 1.5 -- how many times bigger the monitors get on a small screen
local COLD = "chassis_light_kestrel" -- whose light is blue

type Shown = {
	model: Model,
	chassis: string,
	full: boolean,
	aspect: number,
	grow: number,
	parts: { BasePart },
	offsets: { CFrame }, -- of each, from the point DEPTH ahead of the camera
	lamps: { BasePart },
	lights: { { part: BasePart, color: Color3 } }, -- the light along the screen's frame, and its own color
	lit: boolean,
	red: boolean, -- the frame's light is not its own color now
}

local shown: Shown? = nil

-- A spark, in the models' units from the point DEPTH ahead of the camera.
type Spark = { part: Part, at: Vector3, speed: Vector3, born: number }
local sparks: { Spark } = {}

-- Which edge of the screen each piece holds to: -1, 0 or 1 across and up.
local EDGES: { [string]: Vector2 } = {
	Left = Vector2.new(-1, 0),
	Right = Vector2.new(1, 0),
	Top = Vector2.new(0, 1),
	TopLeft = Vector2.new(-1, 1),
	TopRight = Vector2.new(1, 1),
	TopScreen = Vector2.new(0, 1),
}
-- The ones with a monitor, and how much of the growth that keeps text readable on a small screen each
-- takes: the map has no text.
local GROWS: { [string]: number } = { TopLeft = 0.35, TopRight = 1, TopScreen = 1 }

local guis: { SurfaceGui } = {}

-- The monitors' SurfaceGuis live in PlayerGui for good; each cockpit built puts them on its glass.
local function light(model: Model?, chassis: string)
	local glass: { BasePart } = {}
	for index in CockpitScreens.CANVAS do
		local found = model and model:FindFirstChild(`Screen{index}`, true)
		if found and found:IsA("BasePart") then
			glass[index] = found
		end
	end
	local on = #glass == #CockpitScreens.CANVAS
	for index, gui in guis do
		gui.Adornee = glass[index]
		gui.Enabled = on
	end
	CockpitScreens.shown(
		if on then { map = guis[1], mission = guis[2], modules = guis[3], cold = chassis == COLD } else nil
	)
end

-- The big screen: a clear part behind the cockpit and before the arms, as big as the view at any zoom.
local viewPart: Part? = nil
local viewGui: SurfaceGui? = nil

local function hideView()
	if viewPart then
		viewPart:Destroy()
		viewPart = nil
	end
	if viewGui then
		viewGui.Enabled = false
	end
end

local function newView(camera: Camera): Part
	local part = Instance.new("Part")
	part.Name = "CockpitView"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = camera
	viewPart = part
	if viewGui then
		viewGui.Adornee = part
		viewGui.Enabled = true
	end
	return part
end

local function moveView(camera: Camera, aspect: number)
	local found = viewPart
	if found and found.Parent ~= camera then
		hideView()
		found = nil
	end
	local part = found or newView(camera)
	local high = 2 * VIEW_DEPTH * math.tan(math.rad(camera.FieldOfView) / 2)
	local size = Vector3.new(high * aspect, high, 0.05)
	if not part.Size:FuzzyEq(size, 1e-3) then
		part.Size = size
		if viewGui then
			viewGui.CanvasSize = Vector2.new(CockpitScreens.VIEW_HEIGHT * aspect, CockpitScreens.VIEW_HEIGHT)
		end
	end
	part.CFrame = camera.CFrame * CFrame.new(0, 0, -VIEW_DEPTH - 0.025)
end

local function remove()
	if shown then
		light(nil, "")
		shown.model:Destroy()
		shown = nil
	end
end

local function build(chassis: string, full: boolean, unit: number, aspect: number, grow: number): Shown?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Cockpits")
	local source = folder and folder:FindFirstChild(chassis)
	if not (source and source:IsA("Model")) then
		return nil
	end
	local model = source:Clone()
	model.Name = "Cockpit"
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local out = if full then 0 else REDUCED_OUT * POST / AUTHORED * unit
	local lamps: { BasePart } = {}
	local lights: { { part: BasePart, color: Color3 } } = {}
	local scale = unit / AUTHORED
	for name, edge in EDGES do
		local group = model:FindFirstChild(name)
		local size = scale * (1 + (grow - 1) * (GROWS[name] or 0))
		for _, part in if group then group:GetChildren() else {} do
			if not part:IsA("BasePart") then
				continue
			end
			if part:GetAttribute("Extra") == true and not full then
				part:Destroy()
				continue
			end
			local at = part.CFrame
			part.Size *= size
			-- One that spans the view ends this far inside each of its edges.
			local span = part:GetAttribute("Span")
			if type(span) == "number" then
				local reach = (DEPTH - at.Position.Z * scale) / DEPTH
				part.Size = Vector3.new(2 * (aspect * unit * reach - span * scale), part.Size.Y, part.Size.Z)
			end
			-- The view's edge is nearer the middle the nearer a piece is.
			local offset = at.Rotation + at.Position * size
			local near = (DEPTH - offset.Z) / DEPTH
			local x, y = edge.X * (aspect * unit * near + out), edge.Y * (unit * near + out)
			table.insert(parts, part)
			table.insert(offsets, offset + Vector3.new(x, y, 0))
			if part:GetAttribute("Lamp") == true then
				table.insert(lamps, part)
			elseif part.Material == Enum.Material.Neon and part:GetAttribute("Extra") ~= true then
				table.insert(lights, { part = part, color = part.Color })
			end
		end
	end
	model.Parent = Workspace.CurrentCamera
	light(model, chassis)
	return {
		model = model,
		chassis = chassis,
		full = full,
		aspect = aspect,
		grow = grow,
		parts = parts,
		offsets = offsets,
		lamps = lamps,
		lights = lights,
		lit = false,
		red = false,
	}
end

local function lowHull(root: BasePart): boolean
	local hull = player:GetAttribute("Integrity") -- CombatService
	local _, max = FrameSimulation.integrityOf(root)
	return type(hull) == "number" and hull <= max * GameFeel.CRITICAL_SHARE
end

local function throwSparks(strength: number, aspect: number)
	local side = if math.random() < 0.5 then -1 else 1
	for _ = 1, math.floor(GameFeel.SHOCK_SPARKS * strength + 0.5) do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = SPARK_COLOR
		part.Parent = Workspace.CurrentCamera
		table.insert(sparks, {
			part = part,
			-- From under one of the corner monitors, inward and up.
			at = Vector3.new(side * (aspect * AUTHORED - 3), 4.6, 0.8),
			speed = Vector3.new(-side * (2 + math.random() * 9), math.random() * 7 - 1, 0),
			born = os.clock(),
		})
	end
end

local function moveSparks(base: CFrame, scale: number, dt: number)
	local now = os.clock()
	for index = #sparks, 1, -1 do
		local spark = sparks[index]
		local age = (now - spark.born) / SPARK_LIFE
		if age >= 1 then
			spark.part:Destroy()
			table.remove(sparks, index)
			continue
		end
		spark.speed -= Vector3.new(0, SPARK_FALL * dt, 0)
		spark.at += spark.speed * dt
		local thick = 0.12 * (1 - age) * scale
		spark.part.Size = Vector3.new(thick, thick, math.max(spark.speed.Magnitude * 0.045 * scale, thick))
		local at = spark.at * scale
		spark.part.CFrame = base * CFrame.lookAt(at, at + spark.speed)
	end
end

local function clearSparks()
	for _, spark in sparks do
		spark.part:Destroy()
	end
	table.clear(sparks)
end

-- The own Frame was hit for `damage` (WeaponController, MissionController): it may be a heavy blow.
function CockpitController.strike(damage: number, shotgun: boolean)
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local camera = Workspace.CurrentCamera
	if root == nil or camera == nil then
		return
	end
	local shieldMax, hullMax = FrameSimulation.integrityOf(root)
	local whole = math.max(shieldMax + hullMax, 1)
	local strength = CockpitShock.hurt(CockpitScreens.shock, damage / whole, os.clock(), shotgun)
	if strength then
		CameraController.addTrauma(GameFeel.SHOCK_TRAUMA * strength)
		if shown then
			throwSparks(strength, camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1))
		end
	end
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local choice = SettingsState.get("cockpit")
	if
		camera == nil
		or root == nil
		or player:GetAttribute(Destruction.DOWN) == true
		or root:GetAttribute(FrameSimulation.Attr.Arriving) == true
	then
		clearSparks()
		hideView()
		return remove()
	end
	local aspect = camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	moveView(camera, aspect)
	if choice == 3 then
		clearSparks()
		return remove()
	end
	local chassis = root:GetAttribute(FrameSimulation.Attr.Chassis) :: string
	local full = choice == 1 and camera.ViewportSize.Y >= SMALL_SCREEN
	-- Its size is for the view without zoom: zoomed in, it leaves the view by its edges.
	local unit = DEPTH * math.tan(math.rad(CockpitZoom.fieldOfView(0)) / 2)
	local shrunk = camera.ViewportSize.Y / Tokens.REFERENCE_HEIGHT
	local grow = math.clamp(Tokens.MIN_PANEL_SCALE / shrunk, 1, MOST_GROWN)
	local current = shown
	if
		current == nil
		or current.chassis ~= chassis
		or current.full ~= full
		or math.abs(current.aspect - aspect) > 0.01
		or math.abs(current.grow - grow) > 0.01
		or current.model.Parent ~= camera
	then
		remove()
		current = build(chassis, full, unit, aspect, grow)
		shown = current
	end
	if current == nil then
		return
	end
	local sway = CameraController.weaponSway().Position * SWAY
	local now = os.clock()
	local shock = CockpitShock.level(CockpitScreens.shock, now)
	local shake = shock * SettingsState.get("shake")
	local jolt = GameFeel.SHOCK_JOLT * shake * unit / AUTHORED
	local base = camera.CFrame
		* CFrame.new(sway.X + math.sin(now * 61) * jolt, sway.Y + math.sin(now * 83 + 1) * jolt, -DEPTH)
		* CFrame.Angles(0, 0, math.sin(now * 47 + 2) * GameFeel.SHOCK_ROLL * shake)
	moveSparks(base, unit / AUTHORED, dt)
	local places: { CFrame } = {}
	for index, offset in current.offsets do
		places[index] = base * offset
	end
	Workspace:BulkMoveTo(current.parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	local critical = lowHull(root)
	local beat = if critical then GameFeel.criticalBeat(now) else 0
	local lit = shock > 0.1 or beat > 0.35
	if lit ~= current.lit then
		current.lit = lit
		for _, lamp in current.lamps do
			lamp.Color = if lit then LAMP_ON else LAMP_OFF
		end
	end
	if critical or current.red then
		current.red = critical
		for _, glow in current.lights do
			glow.part.Color = glow.color:Lerp(LAMP_ON, beat)
		end
	end
end

function CockpitController.Init() end

function CockpitController.Start()
	local holder = player:WaitForChild("PlayerGui")
	for index, canvas in CockpitScreens.CANVAS do
		local gui = Instance.new("SurfaceGui")
		gui.Name = `CockpitScreen{index}`
		gui.ResetOnSpawn = false
		gui.Enabled = false
		gui.Face = Enum.NormalId.Back -- the glass's side toward the pilot
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(canvas.x, canvas.y)
		gui.LightInfluence = 0
		gui.Brightness = SCREEN_LIGHT
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Parent = holder
		guis[index] = gui
	end
	local view = Instance.new("SurfaceGui")
	view.Name = "CockpitView"
	view.ResetOnSpawn = false
	view.Enabled = false
	view.Face = Enum.NormalId.Back
	view.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	view.LightInfluence = 0
	view.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	view.Parent = holder
	viewGui = view
	CockpitScreens.view(view)
	RunService:BindToRenderStep("Cockpit", Enum.RenderPriority.Camera.Value + 8, FrameBudget.wrap("Cockpit", update))
end

return CockpitController
