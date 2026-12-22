--!strict
-- Choosing a mission Module (ModuleService): keeps the offer for the HUD (UI/State/ModuleState) and
-- sends the pilot's choice, by its key, its button on the pad or a tap on it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local InputController = require(script.Parent.InputController)
local ModuleData = require(ReplicatedStorage.Shared.Data.Modules)
local ModuleState = require(script.Parent.Parent.UI.State.ModuleState)
local Net = require(ReplicatedStorage.Shared.Net.Client)

local ModuleController = {}

function ModuleController.choose(index: number)
	local offer = ModuleState.offer()
	if offer and offer.options[index] then
		ModuleState.offer(nil)
		Net.ModuleChoice.Fire(index)
	end
end

function ModuleController.Init() end

function ModuleController.Start()
	Net.ModuleOffer.On(function(value: { Options: { string }, Seconds: number })
		ModuleState.offer({ options = value.Options, endsAt = os.clock() + value.Seconds })
	end)
	Net.ModuleTaken.On(function(id: string)
		ModuleState.offer(nil)
		local module = ModuleData.LIST[id]
		if module then
			CombatFeedback.addLine("SYS", `MÓDULO INSTALADO: {Format.upper(module.name)}`, false)
		end
	end)
	InputController.ModuleKey:Connect(ModuleController.choose)
	-- The mission ended with it open.
	local mission = ReplicatedStorage:WaitForChild("Mission")
	mission:GetAttributeChangedSignal("State"):Connect(function()
		if mission:GetAttribute("State") ~= "Running" then
			ModuleState.offer(nil)
		end
	end)
end

return ModuleController
