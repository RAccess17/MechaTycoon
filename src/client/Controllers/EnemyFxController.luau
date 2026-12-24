--!strict
-- What the turrets show (EnemyService): the laser that announces each shot, from the barrel to whom it
-- follows, thicker as the shot nears, and the shot itself. And the drones': the glow that warns of a
-- shot, and their plasma, red while it is theirs and orange once a Repulsor turns it back
-- (PlasmaService flies them; here they are only drawn). Local parts only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)

local EnemyFxController = {}

local LASER = Color3.fromHex("E5484D")
local SHOT = Color3.fromHex("FFE3CF")
local THIN, THICK = 0.12, 0.4 -- studs
local SHOT_WIDTH = 0.5
local SHOT_TIME = 0.08
local BELOW_EYE = 3 -- studs: a laser on this player ends under the camera, where it can be seen coming

local PLASMA = Color3.fromHex("FF4A3D")
local PLASMA_OWN = Color3.fromHex("FF8A3D")
local PLASMA_SIZE = Vector3.new(1.7, 1.7, 4.2)
local GLOW = 3.2 -- studs across when the shot leaves
local GLOW_AHEAD = 3.5 -- studs from the drone's center
local SPARK, SPARK_TIME = 5, 0.12 -- studs across, seconds
local OWN_HIT = 16 -- studs: a spark this near the camera is a hit on the own cockpit, and would cover the view

type Bolt = { part: Part, at: Vector3, direction: Vector3, left: number }
local bolts: { [number]: Bolt } = {}
type Glow = { part: Part, began: number, seconds: number }
local glows: { [number]: Glow } = {}

type Laser = { part: Part, target: Instance?, began: number, seconds: number }
local lasers: { [number]: Laser } = {}

local function beam(color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Parent = Workspace
	return part
end

local function stretch(part: Part, from: Vector3, to: Vector3, width: number)
	local length = (to - from).Magnitude
	if length > 1e-3 then
		part.Size = Vector3.new(width, width, length)
		part.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	end
end

local function muzzle(id: number): Vector3?
	local folder = Workspace:FindFirstChild("Enemies")
	local model = folder and folder:FindFirstChild(`Enemy{id}`)
	local boca = model and model:FindFirstChild("Boca", true)
	return if boca and boca:IsA("Attachment") then boca.WorldPosition else nil
end

local function pointOf(target: Instance?): Vector3?
	if target then
		local frame = Frames.of(target)
		local root = frame and frame.PrimaryPart
		if root == nil then
			return nil
		end
		return Frames.chest(root)
			- (if target == Players.LocalPlayer then Vector3.new(0, BELOW_EYE, 0) else Vector3.zero)
	end
	local arena = Workspace:FindFirstChild(Missions.ARENA)
	local relay = arena and arena:FindFirstChild(Missions.RELAY)
	local root = relay and relay:FindFirstChild("Root")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function remove(id: number)
	local laser = lasers[id]
	if laser then
		laser.part:Destroy()
		lasers[id] = nil
	end
end

local function endBolt(id: number, at: Vector3?)
	local bolt = bolts[id]
	if bolt == nil then
		return
	end
	bolts[id] = nil
	if at == nil or (at - Workspace.CurrentCamera.CFrame.Position).Magnitude < OWN_HIT then
		bolt.part:Destroy()
		return
	end
	-- The bolt itself is the spark.
	bolt.part.Shape = Enum.PartType.Ball
	bolt.part.Size = Vector3.one * SPARK
	bolt.part.Position = at
	bolt.part.Transparency = 0.3
	task.delay(SPARK_TIME, bolt.part.Destroy, bolt.part)
end

local function endGlow(id: number)
	local glow = glows[id]
	if glow then
		glow.part:Destroy()
		glows[id] = nil
	end
end

local function updatePlasma(now: number, dt: number)
	local folder = Workspace:FindFirstChild("Enemies")
	for id, glow in glows do
		local model = folder and folder:FindFirstChild(`Enemy{id}`)
		local share = (now - glow.began) / glow.seconds
		if model == nil or not model:IsA("Model") or share > 1.2 then
			endGlow(id)
		else
			glow.part.Size = Vector3.one * GLOW * math.clamp(share, 0.15, 1)
			glow.part.CFrame = model:GetPivot() * CFrame.new(0, 0, -GLOW_AHEAD)
		end
	end
	local params = ShotGroups.params(ShotGroups.SIGHT)
	for id, bolt in bolts do
		local length = Enemies.PLASMA.speed * dt
		-- The server says where it ends; a wall stops it here at once, so it never shows behind one.
		local wall = Workspace:Raycast(bolt.at, bolt.direction * length, params)
		bolt.left -= length
		if wall or bolt.left <= 0 then
			endBolt(id, wall and wall.Position)
			continue
		end
		bolt.at += bolt.direction * length
		bolt.part.CFrame = CFrame.lookAlong(bolt.at, bolt.direction)
	end
end

local function update(dt: number)
	local now = os.clock()
	updatePlasma(now, dt)
	for id, laser in lasers do
		local from, to = muzzle(id), pointOf(laser.target)
		local share = (now - laser.began) / laser.seconds
		-- A little longer than announced, in case the shot is still on its way.
		if from == nil or to == nil or share > 1.4 then
			remove(id)
		else
			stretch(laser.part, from, to, THIN + (THICK - THIN) * math.min(share, 1))
		end
	end
end

function EnemyFxController.Init() end

function EnemyFxController.Start()
	Net.EnemyAim.On(function(value: { Enemy: number, Target: Instance?, Seconds: number })
		remove(value.Enemy)
		if value.Seconds <= 0 then
			return
		end
		lasers[value.Enemy] = { part = beam(LASER), target = value.Target, began = os.clock(), seconds = value.Seconds }
		local from = muzzle(value.Enemy)
		if from then
			-- On this player it is a warning: it plays in their ears.
			if value.Target == Players.LocalPlayer then
				SoundController.play(Sounds.TURRET_AIM)
			else
				SoundController.playAt(Sounds.TURRET_AIM, from, Sounds.NEAR)
			end
		end
	end)
	Net.EnemyShot.On(function(value: { Enemy: number, From: Vector3, To: Vector3 })
		remove(value.Enemy)
		local from = muzzle(value.Enemy) or value.From
		local part = beam(SHOT)
		stretch(part, from, value.To, SHOT_WIDTH)
		task.delay(SHOT_TIME, part.Destroy, part)
		SoundController.playAt(Sounds.TURRET_FIRE, from, Sounds.FAR)
	end)
	Net.EnemyCharge.On(function(value: { Enemy: number, Seconds: number })
		endGlow(value.Enemy)
		if value.Seconds > 0 then
			local part = beam(PLASMA)
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.one * 0.1
			glows[value.Enemy] = { part = part, began = os.clock(), seconds = value.Seconds }
		end
	end)
	Net.PlasmaFired.On(function(value: { Id: number, Owner: Instance?, At: Vector3, Direction: Vector3 })
		endBolt(value.Id)
		local part = beam(if value.Owner then PLASMA_OWN else PLASMA)
		part.Size = PLASMA_SIZE
		part.CFrame = CFrame.lookAlong(value.At, value.Direction)
		bolts[value.Id] = {
			part = part,
			at = value.At,
			direction = value.Direction,
			left = Enemies.PLASMA.range,
		}
		SoundController.playAt(Sounds.PLASMA, value.At, Sounds.NEAR)
	end)
	Net.PlasmaEnded.On(function(value: { Id: number, At: Vector3 })
		endBolt(value.Id, value.At)
	end)
	RunService:BindToRenderStep("EnemyFx", Enum.RenderPriority.Camera.Value + 4, FrameBudget.wrap("EnemyFx", update))
end

return EnemyFxController
