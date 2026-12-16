--!strict
-- Starts client prediction of the local Frame. The rules live in the shared simulation.
-- The Roblox Reset button asks the server to destroy the Frame (SelfDestruct) instead of killing
-- the Humanoid, which only emptied its health and left the Frame working.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Net = require(ReplicatedStorage.Shared.Net.Client)

-- SetCore fails until the core scripts have registered it; retry for a while.
local RESET_RETRIES = 20
local RESET_RETRY_WAIT = 0.5

local FrameController = {}

function FrameController.Init()
	-- Nothing to prepare; everything waits for the Frame in Start().
end

local function takeResetButton()
	local reset = Instance.new("BindableEvent")
	reset.Event:Connect(function()
		Net.SelfDestruct.Fire(0)
	end)
	for _ = 1, RESET_RETRIES do
		if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", reset) then
			return
		end
		task.wait(RESET_RETRY_WAIT)
	end
	warn("[FrameController] could not take over the Reset button")
end

function FrameController.Start()
	FrameSimulation.start()
	task.spawn(takeResetButton)
end

return FrameController
