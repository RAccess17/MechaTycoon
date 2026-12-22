--!strict
-- How a Frame's drop from the sky looks (docs/combate-controles.md, "Despliegue y destrucción";
-- numbers in Data/Deploy). Every client draws every Frame's arrival from its Root's Arriving
-- attribute (Simulation/FrameSimulation): a streak while it falls, then, once, a ring of dust
-- blocks that spread and shrink (opaque, like the wreck's smoke) and a camera shake for the
-- pilot and anyone near. Nothing here is simulated or replicated.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraController = require(script.Parent.CameraController)
local Deploy = require(ReplicatedStorage.Shared.Data.Deploy)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Pilots = require(ReplicatedStorage.Shared.Pilots)

local ArrivalFxController = {}

local Attr = FrameSimulation.Attr

local STREAK_COLOR = Color3.fromHex("FF8A3D") -- the cockpit light of the models
local DUST_COLOR = Color3.fromHex("6B6F73")
local DUST_SIZE = 5
local DUST_RISE = 6

type Watch = { streak: Trail?, landed: boolean }
type Dust = { part: Part, from: Vector3, to: Vector3, born: number }

local watched: { [BasePart]: Watch } = setmetatable({}, { __mode = "k" }) :: any
local dust: { Dust } = {}
local holder: Folder? = nil

local function folder(): Folder
	if holder == nil or holder.Parent == nil then
		local new = Instance.new("Folder")
		new.Name = "ArrivalFx"
		new.Parent = Workspace
		holder = new
	end
	return holder :: Folder
end

local function addStreak(root: BasePart): Trail
	local top = Instance.new("Attachment")
	top.Name = "StreakTop"
	top.Position = Vector3.new(0, root.Size.Y / 2, 0)
	top.Parent = root
	local bottom = Instance.new("Attachment")
	bottom.Name = "StreakBottom"
	bottom.Position = Vector3.new(0, -root.Size.Y / 2, 0)
	bottom.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(STREAK_COLOR)
	trail.LightEmission = 0.6
	trail.Lifetime = 0.35
	trail.FaceCamera = true
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = root
	return trail
end

local function removeStreak(watch: Watch)
	local trail = watch.streak
	if trail then
		for _, attachment in { trail.Attachment0, trail.Attachment1 } do
			if attachment then
				attachment:Destroy()
			end
		end
		trail:Destroy()
		watch.streak = nil
	end
end

local function landed(root: BasePart, own: boolean)
	local feet = root.Position - Vector3.new(0, root.Size.Y / 2 + 4, 0)
	local now = os.clock()
	for index = 1, Deploy.LAND_DUST_BLOCKS do
		local angle = (index / Deploy.LAND_DUST_BLOCKS) * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Concrete
		part.Color = DUST_COLOR
		part.Size = Vector3.one * DUST_SIZE
		part.CFrame = CFrame.new(feet + out * 4)
		part.Parent = folder()
		table.insert(dust, {
			part = part,
			from = feet + out * 4,
			to = feet + out * Deploy.LAND_DUST_RADIUS + Vector3.new(0, DUST_RISE, 0),
			born = now,
		})
	end
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - feet).Magnitude else math.huge
	local trauma = if own
		then Deploy.LAND_TRAUMA
		else Deploy.LAND_TRAUMA * math.clamp(1 - distance / Deploy.LAND_TRAUMA_RANGE, 0, 1)
	if trauma > 0 and Frames.of(Players.LocalPlayer) then
		CameraController.addTrauma(trauma)
	end
end

local function update()
	local own = Frames.of(Players.LocalPlayer)
	for _, player in Pilots.all() do
		local frame = Frames.of(player)
		local root = frame and frame.PrimaryPart
		if root == nil then
			continue
		end
		local watch = watched[root]
		local arriving = root:GetAttribute(Attr.Arriving) == true
		if watch == nil then
			-- A Frame first seen already down is not drawn landing.
			local fresh: Watch = { streak = nil, landed = not arriving }
			watched[root] = fresh
			watch = fresh
		end
		if arriving and not watch.landed and watch.streak == nil then
			watch.streak = addStreak(root)
		elseif not arriving and not watch.landed then
			watch.landed = true
			removeStreak(watch)
			landed(root, frame == own)
		end
	end
	local now = os.clock()
	for index = #dust, 1, -1 do
		local piece = dust[index]
		local t = (now - piece.born) / Deploy.LAND_DUST_TIME
		if t >= 1 then
			piece.part:Destroy()
			table.remove(dust, index)
			continue
		end
		local ease = 1 - (1 - t) * (1 - t) -- Quad out
		piece.part.Size = Vector3.one * math.max(DUST_SIZE * (1 - t), 0.05)
		piece.part.CFrame = CFrame.new(piece.from:Lerp(piece.to, ease))
	end
end

function ArrivalFxController.Init() end

function ArrivalFxController.Start()
	RunService.RenderStepped:Connect(FrameBudget.wrap("ArrivalFx", update))
end

return ArrivalFxController
