--!strict
-- Starts client prediction of the local Frame (the rules live in the shared simulation) and
-- switches the client between the Frame and the avatar on foot in the base (Phase 1):
-- - In a Frame: the combat contexts, our own touch controls, and the Roblox Reset button asks
--   the server to destroy the Frame (SelfDestruct) instead of killing the Humanoid, which only
--   emptied its health and left the Frame working.
-- - On foot: the base context, Roblox's own touch thumbstick and jump button, and the default
--   Reset button for the avatar.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local InputController = require(script.Parent.InputController)
local Net = require(ReplicatedStorage.Shared.Net.Client)

-- SetCore fails until the core scripts have registered it; retry for a while.
local RESET_RETRIES = 20
local RESET_RETRY_WAIT = 0.5

local FrameController = {}

local player = Players.LocalPlayer
local selfDestruct = Instance.new("BindableEvent")
selfDestruct.Event:Connect(function()
	Net.SelfDestruct.Fire(0)
end)

-- The Reset button: the BindableEvent in a Frame, Roblox's own (true) on foot.
local function setResetButton(callback: BindableEvent | boolean)
	for _ = 1, RESET_RETRIES do
		if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", callback) then
			return
		end
		task.wait(RESET_RETRY_WAIT)
	end
	warn("[FrameController] could not set the Reset button")
end

local function onCharacter(character: Model?)
	local inFrame = Frames.isFrame(character)
	InputController.setOnFoot(not inFrame)
	-- Roblox's own touch controls drive the avatar; in a Frame TouchControls draws ours (its
	-- jump button sat over ours on RAccess17's tablet, 2026-12-21).
	GuiService.TouchControlsEnabled = not inFrame
	task.spawn(setResetButton, if inFrame then selfDestruct else true)
end

function FrameController.Init()
	-- Nothing to prepare; everything waits for the Character in Start().
end

function FrameController.Start()
	FrameSimulation.start()
	player.CharacterAdded:Connect(onCharacter)
	onCharacter(player.Character)
end

return FrameController
