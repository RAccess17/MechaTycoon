--!strict
-- Starts client prediction of the local Frame. The rules live in the shared simulation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)

local FrameController = {}

function FrameController.Init()
	-- Nothing to prepare; everything waits for the Frame in Start().
end

function FrameController.Start()
	FrameSimulation.start()
end

return FrameController
