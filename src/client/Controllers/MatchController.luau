--!strict
-- The client side of the arena matches (MatchService): copies this player's match into UI/State/MatchStatus.
-- Its lines come through MissionController and its report through MenuController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FrameBudget = require(script.Parent.Parent.FrameBudget)
local MatchStatus = require(script.Parent.Parent.UI.State.MatchStatus)
local Teams = require(ReplicatedStorage.Shared.Teams)

local MatchController = {}

local player = Players.LocalPlayer

local function number(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function read(): MatchStatus.Status?
	local folder = ReplicatedStorage:FindFirstChild("Match")
	local state = folder and folder:GetAttribute("State")
	if folder == nil or type(state) ~= "string" or state == "Idle" or player:GetAttribute(Teams.MATCH) ~= true then
		return nil
	end
	return {
		state = state,
		deadline = number(folder, "Deadline"),
		operators = number(folder, "Operators"),
		kills = number(player, "MatchKills"),
		bots = number(player, "MatchBots"),
		place = math.max(number(player, "MatchPlace"), 1),
		best = number(folder, "Best"),
	}
end

function MatchController.Init() end

function MatchController.Start()
	RunService.Heartbeat:Connect(FrameBudget.wrap("Match", function()
		MatchStatus.set(read())
	end))
end

return MatchController
