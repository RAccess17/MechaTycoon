--!strict
-- The mission arena's repair stations (docs/pve-pvp.md, "Despliegue"; numbers in Data/Missions.REPAIR):
-- the only way a damaged hull has back in PvE. A squad member's Frame standing on one, out of the
-- fight for a moment, is repaired bit by bit. The station's ring lights up while it works, and the
-- pilot's Player carries REPAIRING for their screen.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local CombatService = require(script.Parent.CombatService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local Teams = require(ReplicatedStorage.Shared.Teams)

local RepairService = {}

RepairService.REPAIRING = "Repairing"
RepairService.TAG = "RepairStation" -- on each station's model

local ASSET = "RepairStation"
local PERIOD = 0.25 -- seconds between two bits
local IDLE = Color3.fromHex("6B4A2E")
local WORKING = Color3.fromHex("FF8A3D")

type Station = { at: Vector3, ring: { BasePart }, busy: boolean }

local stations: { Station } = {}
local wait = 0

-- Stands them in the arena, around the Relay at `center` (its feet).
function RepairService.build(arena: Instance, center: Vector3)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Base")
	local source = folder and folder:FindFirstChild(ASSET)
	if not (source and source:IsA("Model")) then
		warn(`[RepairService] no Assets/Base/{ASSET}: nobody can repair`)
		return
	end
	for index, spot in Missions.REPAIR.spots do
		local model = source:Clone()
		local at = center + Vector3.new(spot.x, 0, spot.z)
		-- Its gantry stands on the far side from the Relay.
		model:PivotTo(CFrame.lookAt(at, center) * CFrame.Angles(0, math.pi / 2, 0))
		model.Name = `Reparacion_{index}`
		local ring: { BasePart } = {}
		local ringFolder = model:FindFirstChild("Ring")
		for _, part in if ringFolder then ringFolder:GetChildren() else {} do
			if part:IsA("BasePart") then
				part.Color = IDLE
				table.insert(ring, part)
			end
		end
		local sign = model:FindFirstChild("Sign", true)
		if sign and sign:IsA("BasePart") then
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Left
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.Parent = sign
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.FontFace = Base.STENCIL_FONT
			label.TextColor3 = Base.STENCIL_COLOR
			label.TextSize = 44
			label.Text = `REP-{string.format("%02d", index)}\nREPARACIÓN`
			label.Parent = gui
		end
		CollectionService:AddTag(model, RepairService.TAG)
		model.Parent = arena
		table.insert(stations, { at = at, ring = ring, busy = false })
	end
end

local function stationAt(root: BasePart): Station?
	for _, station in stations do
		local off = (root.Position - station.at) * Vector3.new(1, 0, 1)
		if off.Magnitude <= Missions.REPAIR.radius then
			return station
		end
	end
	return nil
end

local function step(dt: number)
	wait -= dt
	if wait > 0 then
		return
	end
	wait = PERIOD
	local busy: { [Station]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local working = false
		local frame = Frames.of(player)
		local root = frame and frame.PrimaryPart
		if
			root
			and player:GetAttribute(Teams.SQUAD) == true
			and player:GetAttribute(Destruction.DOWN) ~= true
			and root:GetAttribute(FrameSimulation.Attr.Arriving) ~= true
		then
			local station = stationAt(root)
			if station then
				local amount = CombatService.hullOf(root) * Missions.REPAIR.rate * PERIOD
				working = CombatService.repair(player, amount, Missions.REPAIR.calm) > 0
				busy[station] = busy[station] or working
			end
		end
		if (player:GetAttribute(RepairService.REPAIRING) == true) ~= working then
			player:SetAttribute(RepairService.REPAIRING, if working then true else nil)
		end
	end
	for _, station in stations do
		local on = busy[station] == true
		if station.busy ~= on then
			station.busy = on
			for _, part in station.ring do
				part.Color = if on then WORKING else IDLE
			end
		end
	end
end

function RepairService.Init() end

function RepairService.Start()
	RunService.Heartbeat:Connect(step)
end

return RepairService
