--!strict
-- Draws Frame destruction (Data/Destruction): sparks over a shut-down Frame for SHUTDOWN_TIME,
-- then its blast when the server says it exploded (FrameExploded). Phase 0 placeholders: the
-- third-person camera and the Llegada come in Phase 1.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local RocketController = require(script.Parent.RocketController)

local DestructionFxController = {}

local SPARK_COLOR = Color3.fromHex("D9A43A")
local SPARK_EVERY = 0.07 -- seconds between sparks on one Frame
local SPARK_TIME = 0.08
local SPARK_SIZE = 0.6

-- Frames shutting down: when they went down and when the last spark was drawn.
local sparking: { [Player]: { since: number, last: number } } = {}

local function spark(frame: Model)
	local chassis = frame:FindFirstChild("Chassis")
	local target = if chassis and chassis:IsA("Model") then chassis else frame
	local cframe, size = target:GetBoundingBox()
	local offset =
		Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.5) * size.Y, (math.random() - 0.5) * size.Z)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = SPARK_COLOR
	part.Size = Vector3.one * SPARK_SIZE
	part.CFrame = cframe * CFrame.new(offset)
	part.Parent = Workspace
	task.delay(SPARK_TIME, part.Destroy, part)
end

local function watch(player: Player)
	player:GetAttributeChangedSignal(Destruction.DOWN):Connect(function()
		if player:GetAttribute(Destruction.DOWN) == true then
			sparking[player] = { since = os.clock(), last = 0 }
		else
			sparking[player] = nil
		end
	end)
end

local function update()
	local now = os.clock()
	for player, state in sparking do
		local frame = player.Character
		if frame == nil or now - state.since > Destruction.SHUTDOWN_TIME then
			sparking[player] = nil
		elseif now - state.last >= SPARK_EVERY then
			state.last = now
			spark(frame)
		end
	end
end

function DestructionFxController.Init() end

function DestructionFxController.Start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		sparking[player] = nil
	end)
	Net.FrameExploded.On(function(value: { Player: Player, At: Vector3, Radius: number })
		RocketController.blast(value.At, value.Radius)
	end)
	RunService.Heartbeat:Connect(update)
end

return DestructionFxController
