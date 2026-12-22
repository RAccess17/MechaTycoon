--!strict
-- Draws the base stations' prompts (ProximityPrompt with Style = Custom, docs/ui-ux.md "Avisos
-- de interacción"): keeps the one shown in UI/State/BaseStatus.prompt and, with touch, holds it
-- while the player presses the tag (UI/Components/StationPrompt). The server decides what a
-- triggered prompt does.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseStatus = require(script.Parent.Parent.UI.State.BaseStatus)
local DevAccess = require(ReplicatedStorage.Shared.Data.DevAccess)
local StressTest = require(ReplicatedStorage.Shared.Logic.StressTest)

local StationPromptController = {}

-- Gamepad buttons named as the pad prints them.
local PAD_LABELS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonA] = "A",
	[Enum.KeyCode.ButtonB] = "B",
	[Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonY] = "Y",
}

local function keyLabel(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string?
	if inputType == Enum.ProximityPromptInputType.Touch then
		return nil
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return PAD_LABELS[prompt.GamepadKeyCode] or prompt.GamepadKeyCode.Name
	end
	return prompt.KeyboardKeyCode.Name
end

local function update(prompt: ProximityPrompt, holdStartedAt: number?)
	local current = BaseStatus.prompt()
	if current and current.prompt == prompt then
		local changed = table.clone(current)
		changed.holdStartedAt = holdStartedAt
		BaseStatus.prompt(changed)
	end
end

-- The touch tag was pressed or released.
function StationPromptController.press()
	local current = BaseStatus.prompt()
	if current then
		current.prompt:InputHoldBegin()
	end
end

function StationPromptController.release()
	local current = BaseStatus.prompt()
	if current then
		current.prompt:InputHoldEnd()
	end
end

-- A console in another Operator's bay is not this player's to use.
function StationPromptController.isOwn(prompt: ProximityPrompt): boolean
	local bay = prompt:GetAttribute("Bay") -- HangarService
	if prompt:GetAttribute("Zone") == "DevRoom" then -- ZoneService: only the accounts that may enter
		return StressTest.allowed(DevAccess, Players.LocalPlayer.UserId, RunService:IsStudio())
	end
	return bay == nil or bay == Players.LocalPlayer:GetAttribute("Bay")
end

function StationPromptController.Init() end

function StationPromptController.Start()
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom or not StationPromptController.isOwn(prompt) then
			return
		end
		BaseStatus.prompt({
			prompt = prompt,
			objectText = prompt.ObjectText,
			actionText = prompt.ActionText,
			keyLabel = keyLabel(prompt, inputType),
			holdDuration = prompt.HoldDuration,
			holdStartedAt = nil,
		})
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local current = BaseStatus.prompt()
		if current and current.prompt == prompt then
			BaseStatus.prompt(nil)
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
		update(prompt, os.clock())
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
		update(prompt, nil)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		update(prompt, nil)
	end)
end

return StationPromptController
