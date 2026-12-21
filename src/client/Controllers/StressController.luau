--!strict
-- The tester's side of the development stress test (StressService): each DevStats report
-- from the server becomes one SYS line in the chat with the server's rate and this client's
-- own frame rate over the same period, and a second line with what each Controller cost per
-- frame (FrameBudget). Both are also printed, for the developer console on a device. Only accounts allowed by Data/DevAccess get reports,
-- so for everyone else this never does anything.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local StressTest = require(ReplicatedStorage.Shared.Logic.StressTest)

local StressController = {}

local DUMMY_TAG = "FrameDummy" -- StressService.DUMMY_TAG

local frameTimes: { number } = {}
local measuring = false

local function countFrames(): number
	local count = #CollectionService:GetTagged(DUMMY_TAG)
	for _, player in Players:GetPlayers() do
		local frame = Frames.of(player)
		if frame and frame.PrimaryPart then
			count += 1
		end
	end
	return count
end

local function onStats(value: { ServerHz: number, ServerWorstMs: number })
	if not measuring then
		measuring = true -- the first report starts the clock; the next one prints
		RunService.RenderStepped:Connect(function()
			table.insert(frameTimes, os.clock())
			FrameBudget.tick()
		end)
		FrameBudget.take()
		return
	end
	local client = StressTest.summarize(frameTimes)
	table.clear(frameTimes)
	table.insert(frameTimes, os.clock())
	local line = StressTest.line(countFrames(), { rate = value.ServerHz, worstMs = value.ServerWorstMs }, client)
	local budget = StressTest.budgetLine(FrameBudget.take())
	print(line)
	print(budget)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general and general:IsA("TextChannel") then
		general:DisplaySystemMessage(line)
		general:DisplaySystemMessage(budget)
	end
end

function StressController.Init() end

function StressController.Start()
	Net.DevStats.On(onStats)
end

return StressController
