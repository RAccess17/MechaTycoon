--!strict
-- First-person cockpit camera (docs/combate-controles.md, "Cámara"). Runs only on render:
-- the camera is local, and the simulation reads where it points through
-- Player:GetCameraState(), which travels with the inputs. The own Frame is hidden with
-- LocalTransparencyModifier (the arms will stay visible once they exist as models).
--
-- Mouse look reads UserInputService:GetMouseDelta(): the exact movement since the last
-- frame, consumed on read. This is camera input, not simulation input (the rule in
-- CLAUDE.md); the simulation sees the result through GetCameraState(). An InputAction
-- bound to MouseDelta is not documented to report per-frame deltas, and reading it every
-- render frame doubled or dropped movement. The stick is a level, so its action is fine.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CombatInputs = require(ReplicatedStorage.Shared.Simulation.CombatInputs)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)

local CameraController = {}

local FIELD_OF_VIEW = 80
local MOUSE_SENSITIVITY = 0.002 -- radians per pixel, before the player's Roblox mouse setting
local STICK_RATE = math.rad(220) -- radians per second at full stick
local PITCH_LIMIT = math.rad(80)
local STABILIZE_FACTOR = 0.5 -- camera turn rate during stabilization (C7)
-- The Frame moves in fixed 60 Hz simulation steps, out of phase with rendering, so some
-- frames see no step and the next sees two. The eye is pushed ahead by the time since the
-- last step (capped at two steps) so it advances evenly without adding latency.
local MAX_EXTRAPOLATION = 2 / 60

local player = Players.LocalPlayer
local yaw, pitch = 0, 0
local lastStepAt = os.clock()

-- Own Frame parts, hidden every frame: the default camera's TransparencyController rewrites
-- LocalTransparencyModifier on the character each frame, and this step runs after it.
local ownParts: { BasePart } = {}
local partsConnection: RBXScriptConnection? = nil

local function trackOwnFrame(character: Model)
	local root = character.PrimaryPart
	if root then
		local _, y, _ = root.CFrame:ToOrientation()
		yaw, pitch = y, 0
	end
	table.clear(ownParts)
	-- Parts can replicate after CharacterAdded fires, so late ones are added as they arrive.
	local function track(descendant: Instance)
		if descendant:IsA("BasePart") then
			table.insert(ownParts, descendant)
		end
	end
	for _, descendant in character:GetDescendants() do
		track(descendant)
	end
	if partsConnection then
		partsConnection:Disconnect()
	end
	partsConnection = character.DescendantAdded:Connect(track)
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = character and character.PrimaryPart
	local context = player:FindFirstChild(CombatInputs.CONTEXT_NAME)
	if camera == nil or root == nil or context == nil then
		return
	end

	for _, part in ownParts do
		part.LocalTransparencyModifier = 1
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FIELD_OF_VIEW
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = false

	local stabilize = root:GetAttribute(FrameSimulation.Attr.Stabilize)
	local factor = if type(stabilize) == "number" and stabilize > 0 then STABILIZE_FACTOR else 1
	local mouse = UserInputService:GetMouseDelta()
	local stick = CombatInputs.direction(context, "LookStick")
	yaw -= (mouse.X * MOUSE_SENSITIVITY + stick.X * STICK_RATE * dt) * factor
	pitch -= (mouse.Y * MOUSE_SENSITIVITY - stick.Y * STICK_RATE * dt) * factor
	pitch = math.clamp(pitch, -PITCH_LIMIT, PITCH_LIMIT)

	local vista = root:FindFirstChild("Vista")
	local eye = if vista and vista:IsA("Attachment") then vista.WorldPosition else root.Position
	local ahead = math.clamp(os.clock() - lastStepAt, 0, MAX_EXTRAPOLATION)
	eye += root.AssemblyLinearVelocity * ahead
	camera.CFrame = CFrame.new(eye) * CFrame.fromOrientation(pitch, yaw, 0)
end

function CameraController.Init()
	-- Nothing to prepare; everything waits for the Frame in Start().
end

function CameraController.Start()
	player.CharacterAdded:Connect(trackOwnFrame)
	if player.Character then
		trackOwnFrame(player.Character)
	end
	RunService.PostSimulation:Connect(function()
		lastStepAt = os.clock()
	end)
	RunService:BindToRenderStep("CockpitCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController
