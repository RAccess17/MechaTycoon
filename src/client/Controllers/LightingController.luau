--!strict
-- Lights the world for where this player is (Data/LightingPresets): the base, a mission, or the PvP
-- arena and the range. Only on this screen. The place's own effects that the art guide does without in
-- a fight (depth of field, sun rays) stay off.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Frames = require(ReplicatedStorage.Shared.Frames)
local Presets = require(ReplicatedStorage.Shared.Data.LightingPresets)

local LightingController = {}

local player = Players.LocalPlayer
local current: Presets.Name? = nil

local function effect(class: string): Instance
	local found = Lighting:FindFirstChildOfClass(class)
	if found then
		return found
	end
	local new = Instance.new(class :: any) :: Instance
	new.Parent = Lighting
	return new
end

local function zoneOf(): Presets.Name
	if Frames.of(player) == nil then
		return "Base"
	end
	return if player:GetAttribute("InSquad") == true then "Mission" else "Arena"
end

local function apply()
	local name = zoneOf()
	if name == current then
		return
	end
	-- At once the first time; from then on it eases.
	local time = if current then Presets.TIME else 0
	current = name
	local preset = Presets.LIST[name]
	local info = TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local targets: { { target: Instance, goal: { [string]: any } } } = {
		{ target = Lighting, goal = preset.lighting },
		{ target = effect("Atmosphere"), goal = preset.atmosphere },
		{ target = effect("ColorCorrectionEffect"), goal = preset.color },
		{ target = effect("BloomEffect"), goal = preset.bloom },
	}
	for _, each in targets do
		if time > 0 then
			TweenService:Create(each.target, info, each.goal):Play()
		else
			for property, value in each.goal do
				(each.target :: any)[property] = value
			end
		end
	end
end

function LightingController.Init() end

function LightingController.Start()
	for _, class in { "DepthOfFieldEffect", "SunRaysEffect" } do
		local found = Lighting:FindFirstChildOfClass(class)
		if found and found:IsA("PostEffect") then
			found.Enabled = false
		end
	end
	apply()
	player.CharacterAdded:Connect(function()
		task.defer(apply)
	end)
	player:GetAttributeChangedSignal("InSquad"):Connect(apply)
end

return LightingController
