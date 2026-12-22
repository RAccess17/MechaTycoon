--!strict
-- The cockpit's inside around the view (docs/direccion-arte.md, "Cabina en primera persona";
-- Assets/Cockpits, one for each chassis; RAccess17 chose a marked one on 2026-12-22): a local copy
-- right before the camera, nearer than the arms and the weapon, which are seen through its screen.
-- Its four pieces hold to the four edges of the screen, so it fits any shape of it, and its dark
-- screens fall behind the HUD's readouts. It sways a little with the weapon, and its lamps blink with
-- the hull low. The player may reduce or hide it (Data/Settings); a small screen reduces it by itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraController = require(script.Parent.CameraController)
local CockpitZoom = require(ReplicatedStorage.Shared.Logic.CockpitZoom)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local SettingsState = require(script.Parent.Parent.UI.State.SettingsState)

local CockpitController = {}

local player = Players.LocalPlayer

local DEPTH = 0.3 -- studs before the camera: past its near plane, nearer than the weapon
local AUTHORED = 10 -- studs that are half the screen's height in the models
local REDUCED_OUT = 0.45 -- how far the reduced one draws back, in shares of a post's width
local POST = 1.7 -- studs, as authored
local SWAY = 0.012 -- of the weapon's sway
local SMALL_SCREEN = 500 -- pixels of height
local LOW_HULL = 0.25
local BLINK = 2.5 -- times a second
local LAMP_ON = Color3.fromHex("E5484D")
local LAMP_OFF = Color3.fromHex("4A2A2C")

type Piece = { part: BasePart, offset: CFrame, edge: Vector2 }
type Shown = {
	model: Model,
	chassis: string,
	full: boolean,
	pieces: { Piece },
	lamps: { BasePart },
	lit: boolean,
}

local shown: Shown? = nil

-- Which edge of the screen each piece holds to: -1, 0 or 1 across and up.
local EDGES: { [string]: Vector2 } = {
	Left = Vector2.new(-1, 0),
	Right = Vector2.new(1, 0),
	Top = Vector2.new(0, 1),
	Bottom = Vector2.new(0, -1),
}

local function remove()
	if shown then
		shown.model:Destroy()
		shown = nil
	end
end

local function build(chassis: string, full: boolean, unit: number): Shown?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Cockpits")
	local source = folder and folder:FindFirstChild(chassis)
	if not (source and source:IsA("Model")) then
		return nil
	end
	local model = source:Clone()
	model.Name = "Cockpit"
	local pieces: { Piece } = {}
	local lamps: { BasePart } = {}
	local scale = unit / AUTHORED
	for name, edge in EDGES do
		local group = model:FindFirstChild(name)
		for _, part in if group then group:GetChildren() else {} do
			if not part:IsA("BasePart") then
				continue
			end
			if part.Name == "Root" or (part:GetAttribute("Extra") == true and not full) then
				part:Destroy()
				continue
			end
			local at = part.CFrame
			part.Size *= scale
			table.insert(pieces, { part = part, offset = at.Rotation + at.Position * scale, edge = edge })
			if part:GetAttribute("Lamp") == true then
				table.insert(lamps, part)
			end
		end
	end
	model.Parent = Workspace.CurrentCamera
	return { model = model, chassis = chassis, full = full, pieces = pieces, lamps = lamps, lit = false }
end

local function lowHull(root: BasePart): boolean
	local hull = player:GetAttribute("Integrity") -- CombatService
	local _, max = FrameSimulation.integrityOf(root)
	return type(hull) == "number" and hull < max * LOW_HULL
end

local function update()
	local camera = Workspace.CurrentCamera
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local choice = SettingsState.get("cockpit")
	if
		camera == nil
		or root == nil
		or choice == 3
		or player:GetAttribute(Destruction.DOWN) == true
		or root:GetAttribute(FrameSimulation.Attr.Arriving) == true
	then
		return remove()
	end
	local chassis = root:GetAttribute(FrameSimulation.Attr.Chassis) :: string
	local full = choice == 1 and camera.ViewportSize.Y >= SMALL_SCREEN
	-- Its size is for the view without zoom: zoomed in, it leaves the view by its edges.
	local unit = DEPTH * math.tan(math.rad(CockpitZoom.fieldOfView(0)) / 2)
	local current = shown
	if current == nil or current.chassis ~= chassis or current.full ~= full or current.model.Parent ~= camera then
		remove()
		current = build(chassis, full, unit)
		shown = current
	end
	if current == nil then
		return
	end
	local aspect = camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	local out = if full then 0 else REDUCED_OUT * POST / AUTHORED * unit
	local sway = CameraController.weaponSway().Position * SWAY
	local base = camera.CFrame * CFrame.new(sway.X, sway.Y, -DEPTH)
	local parts: { BasePart } = {}
	local places: { CFrame } = {}
	for index, piece in current.pieces do
		local edge = piece.edge
		parts[index] = piece.part
		places[index] = base * CFrame.new(edge.X * (aspect * unit + out), edge.Y * (unit + out), 0) * piece.offset
	end
	Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	local lit = lowHull(root) and math.floor(os.clock() * BLINK * 2) % 2 == 0
	if lit ~= current.lit then
		current.lit = lit
		for _, lamp in current.lamps do
			lamp.Color = if lit then LAMP_ON else LAMP_OFF
		end
	end
end

function CockpitController.Init() end

function CockpitController.Start()
	RunService:BindToRenderStep("Cockpit", Enum.RenderPriority.Camera.Value + 8, FrameBudget.wrap("Cockpit", update))
end

return CockpitController
