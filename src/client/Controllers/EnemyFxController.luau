--!strict
-- What the turrets show (EnemyService): the laser that announces each shot, from the barrel to whom it
-- follows, thicker as the shot nears, and the shot itself. Local parts only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)

local EnemyFxController = {}

local LASER = Color3.fromHex("E5484D")
local SHOT = Color3.fromHex("FFE3CF")
local THIN, THICK = 0.12, 0.4 -- studs
local SHOT_WIDTH = 0.5
local SHOT_TIME = 0.08
local BELOW_EYE = 3 -- studs: a laser on this player ends under the camera, where it can be seen coming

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

local function update()
	local now = os.clock()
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
	RunService:BindToRenderStep("EnemyFx", Enum.RenderPriority.Camera.Value + 4, FrameBudget.wrap("EnemyFx", update))
end

return EnemyFxController
