--!strict
-- Watches an Operator on their first mission and shows the hint they need (Logic/Tutorial). On foot it
-- also draws the way to the deploy pad on the floor, arrows from where they stand. It ends by itself
-- once their first part is fabricated; nothing of it is saved: the profile's missions say it all.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local Crafting = require(ReplicatedStorage.Shared.Logic.Crafting)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local MatchStatus = require(script.Parent.Parent.UI.State.MatchStatus)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local ProfileState = require(script.Parent.Parent.UI.State.ProfileState)
local SensorState = require(script.Parent.Parent.UI.State.SensorState)
local Tutorial = require(ReplicatedStorage.Shared.Logic.Tutorial)
local TutorialState = require(script.Parent.Parent.UI.State.TutorialState)

local TutorialController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer

local PERIOD = 0.2 -- seconds between two looks
local ARROW = Color3.fromHex("D9A43A")
local ARROW_EVERY = 7 -- studs
local ARROW_SIZE = Vector3.new(0.5, 0.1, 2.2)
local REDRAW = 3 -- seconds between two paths
local ARRIVED = 14 -- studs from the pad: no more arrows

local finished: { [string]: boolean } = {}
local wait = 0
local moved, lastAt = 0, nil :: Vector3?
local dashing, dashes = false, 0
local arrows: { BasePart } = {}
local drawIn = 0
local drawing = false

local function number(root: BasePart, name: string): number
	local value = root:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function clearArrows()
	for _, part in arrows do
		part:Destroy()
	end
	table.clear(arrows)
end

-- A chevron on the floor at `at`, pointing to `way`.
local function arrow(at: Vector3, way: Vector3)
	for _, side in { -1, 1 } do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = ARROW
		part.Size = ARROW_SIZE
		part.CFrame = CFrame.lookAlong(at + Vector3.new(0, 0.12, 0), way)
			* CFrame.Angles(0, math.rad(45) * side, 0)
			* CFrame.new(0, 0, ARROW_SIZE.Z / 2)
		part.Parent = Workspace
		table.insert(arrows, part)
	end
end

local function drawWay(from: Vector3, pad: BasePart)
	drawing = true
	local path = PathfindingService:CreatePath({ AgentRadius = 3, AgentCanJump = false })
	local ok = pcall(path.ComputeAsync, path, from, pad.Position + Vector3.new(0, pad.Size.Y / 2, 0))
	drawing = false
	if TutorialState.hint() ~= "pad" then
		return clearArrows()
	end
	local points: { Vector3 } = { from }
	if ok and path.Status == Enum.PathStatus.Success then
		for _, waypoint in path:GetWaypoints() do
			table.insert(points, waypoint.Position)
		end
	else
		table.insert(points, pad.Position)
	end
	clearArrows()
	local left = ARROW_EVERY
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local flat = (b - a) * Vector3.new(1, 0, 1)
		local length = flat.Magnitude
		if length < 1e-3 then
			continue
		end
		local at = left
		while at <= length do
			local spot = a:Lerp(b, at / length)
			local ground = Workspace:Raycast(spot + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0))
			if ground then
				arrow(ground.Position, flat.Unit)
			end
			at += ARROW_EVERY
		end
		left = at - length
	end
end

local function craftable(): boolean
	local profile = ProfileState.profile()
	for partId in profile.blueprints do
		local part = MechaParts[partId]
		if part and not profile.parts[partId] and profile.credits >= Crafting.cost(part) then
			return true
		end
	end
	return false
end

local function read(): Tutorial.State?
	local profile = ProfileState.profile()
	if #profile.loadouts == 0 or player.Character == nil then
		return nil -- not loaded yet
	end
	local mission = ReplicatedStorage:FindFirstChild("Mission")
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local match = MatchStatus.status()
	local inMission = (
		mission ~= nil
		and mission:GetAttribute("State") == "Running"
		and player:GetAttribute("InSquad") == true
	) or (match ~= nil and match.state == "Running")
	local standing = root ~= nil
		and root:GetAttribute(Attr.Arriving) ~= true
		and player:GetAttribute(Destruction.DOWN) ~= true
	local hull, seen, near = 1, #SensorState.boxes > 0, false
	if root then
		local at = root.Position
		if lastAt then
			moved += math.min(((at - lastAt) * Vector3.new(1, 0, 1)).Magnitude, 20)
		end
		lastAt = at
		local isDashing = FrameSimulation.dashing(root)
		if isDashing and not dashing then
			dashes += 1
		end
		dashing = isDashing
		local _, max = FrameSimulation.integrityOf(root)
		local value = player:GetAttribute("Integrity")
		hull = if type(value) == "number" then value / math.max(max, 1) else 1
		for _, dot in SensorState.dots do
			if (dot.kind == "Enemy" or dot.kind == "Elite") and math.sqrt(dot.x * dot.x + dot.y * dot.y) < 0.2 then
				near = true
			end
		end
	else
		moved, lastAt = 0, nil
	end
	local deadline = mission and mission:GetAttribute("Deadline")
	return {
		onFoot = frame == nil,
		paid = profile.missions,
		craftable = craftable(),
		running = inMission and standing,
		moved = moved,
		shots = if root then number(root, Attr.Shots) else 0,
		dashes = dashes,
		tacticals = if root then number(root, Attr.TacUses) else 0,
		shoulders = if root then number(root, Attr.ShoUses) else 0,
		melees = if root then number(root, Attr.MeleeUses) else 0,
		seen = seen,
		near = near,
		hull = hull,
		paused = match == nil and type(deadline) == "number" and deadline > 0,
		repairing = player:GetAttribute("Repairing") == true,
	}
end

local function update(dt: number)
	wait -= dt
	if wait > 0 then
		return
	end
	wait = PERIOD
	local state = read()
	local hint = state and Tutorial.step(state, finished)
	if TutorialState.hint() ~= hint then
		TutorialState.hint(hint)
	end
	if hint ~= "pad" then
		if #arrows > 0 then
			clearArrows()
		end
		return
	end
	drawIn -= PERIOD
	local base = Workspace:FindFirstChild(Base.FOLDER)
	local pad = base and base:FindFirstChild(Base.DEPLOY_PAD)
	local character = player.Character
	local root = character and character.PrimaryPart
	if pad and pad:IsA("BasePart") and root then
		if (root.Position - pad.Position).Magnitude < ARRIVED then
			clearArrows()
		elseif drawIn <= 0 and not drawing then
			drawIn = REDRAW
			task.spawn(drawWay, root.Position, pad)
		end
	end
end

function TutorialController.Init() end

function TutorialController.Start()
	RunService.Heartbeat:Connect(FrameBudget.wrap("Tutorial", update))
end

return TutorialController
