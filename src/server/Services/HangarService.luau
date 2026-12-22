--!strict
-- The Hangar's console, one in every bay in front of its Frame (docs/ui-ux.md, "Hangar"): there an
-- Operator fabricates parts (docs/economia.md, "Fabricación") and changes their loadouts and paint
-- (LoadoutService). RAccess17 joined the Workshop and the Hangar in it on 2026-12-21. The client
-- only names what it wants. An Operator must be on foot at the console of their own bay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local BayService = require(script.Parent.BayService)
local Crafting = require(ReplicatedStorage.Shared.Logic.Crafting)
local DataService = require(script.Parent.DataService)
local LoadoutService = require(script.Parent.LoadoutService)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Throttle = require(script.Parent.Parent.Throttle)

local HangarService = {}

-- A little over the prompt's reach, for an avatar that drifted while the screen was open.
local REACH_MARGIN = 8

local mayAsk = Throttle.new(5, 5)

-- Fabricates `partId`. Returns why it could not; then nothing was charged.
local function craft(player: Player, partId: string): string?
	local part = MechaParts[partId]
	local profile = DataService.read(player)
	if part == nil or profile == nil then
		return "unknown part or no profile"
	end
	local status = Crafting.status(partId, part, profile)
	if status ~= "Craftable" then
		return status
	end
	local parts, blueprints = Crafting.grants(partId, part, profile)
	local ok, problem = DataService.transact(
		player,
		`craft:{partId}`,
		{ credits = -Crafting.cost(part), parts = parts, blueprints = blueprints }
	)
	return if ok then nil else problem
end

type Action = "Craft" | "Mount" | "Unmount" | "Select" | "BuySlot" | "Paint"

-- Runs a request if the player may make it now, and tells them how it went.
local function answer(player: Player, name: Action, partId: string?, action: () -> string?)
	if not mayAsk(player) then
		-- Answered all the same: the screen waits for it.
		Net.HangarResult.Fire(player, { Action = name, Part = partId, Ok = false })
		return
	end
	local here = BayService.atConsole(player, Base.HANGAR_REACH + REACH_MARGIN)
	local problem = if here then action() else "not at their console"
	if problem then
		warn(`[HangarService] {player.Name}, {name} {partId or ""}: {problem}`)
	end
	Net.HangarResult.Fire(player, { Action = name, Part = partId, Ok = problem == nil })
end

-- Each console's prompt. Drawn by its bay's owner only (StationPromptController), whose client
-- opens the screen when it fires.
local function makePrompts()
	for index, spot in BayService.consoles() do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = Base.HANGAR_PROMPT
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.ObjectText = `{Base.hangarCode(index)} · {Base.HANGAR_NAME}`
		prompt.ActionText = Base.HANGAR_ACTION
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.MaxActivationDistance = Base.HANGAR_REACH
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute(BayService.ATTRIBUTE, index)
		prompt.Parent = spot
	end
end

function HangarService.Init() end

function HangarService.Start()
	makePrompts()
	Net.CraftPart.On(function(player: Player, partId: string)
		answer(player, "Craft", partId, function()
			return craft(player, partId)
		end)
	end)
	Net.MountPart.On(function(player: Player, partId: string)
		answer(player, "Mount", partId, function()
			return LoadoutService.mount(player, partId)
		end)
	end)
	Net.UnmountSlot.On(function(player: Player, slot: string)
		answer(player, "Unmount", nil, function()
			return LoadoutService.unmount(player, slot)
		end)
	end)
	Net.SelectLoadout.On(function(player: Player, index: number)
		answer(player, "Select", nil, function()
			return LoadoutService.select(player, index)
		end)
	end)
	Net.BuyLoadoutSlot.On(function(player: Player, index: number)
		answer(player, "BuySlot", nil, function()
			return LoadoutService.buySlot(player, index)
		end)
	end)
	Net.PaintZone.On(function(player: Player, value: { Zone: string, Color: number })
		answer(player, "Paint", nil, function()
			return LoadoutService.paint(player, value.Zone, value.Color)
		end)
	end)
end

return HangarService
