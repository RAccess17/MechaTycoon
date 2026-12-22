--!strict
-- The menu screens (docs/ui-ux.md, "Pantallas de la base"): the mission report and the Workshop.
-- Keeps the player's profile (UI/State/ProfileState) and which menu is open (UI/State/MenuState)
-- from what the server sends, mounts one ScreenGui per theme, and sends what the player asks for.
-- While a menu is open its input context sinks the game's keys (InputController).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local InputController = require(script.Parent.InputController)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MenuState = require(script.Parent.Parent.UI.State.MenuState)
local MissionReport = require(script.Parent.Parent.UI.Screens.MissionReport)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local ProfileState = require(script.Parent.Parent.UI.State.ProfileState)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Workshop = require(script.Parent.Parent.UI.Screens.Workshop)
local useAtom = require(script.Parent.Parent.UI.Hooks.useAtom)

local MenuController = {}

local player = Players.LocalPlayer
local e = React.createElement

local function open(menu: MenuState.Menu?)
	MenuState.open(menu)
	MenuState.pending(false)
	InputController.setMenuOpen(menu ~= nil)
	if menu == nil then
		GuiService.SelectedObject = nil
	end
end

local function close(menu: MenuState.Menu)
	if MenuState.open() == menu then
		open(nil)
	end
end

local function set(list: { string }): { [string]: true }
	local result: { [string]: true } = {}
	for _, key in list do
		result[key] = true
	end
	return result
end

local function choose(redeploy: boolean)
	if MenuState.open() ~= "Report" or (redeploy and MenuState.redeploying()) then
		return
	end
	Net.ReportChoice.Fire(redeploy)
	if redeploy then
		MenuState.redeploying(true)
	else
		open(nil)
	end
end

local function ask(send: (string) -> ()): (string) -> ()
	return function(partId: string)
		if not MenuState.pending() then
			MenuState.pending(true)
			send(partId)
		end
	end
end
local craft, mount = ask(Net.CraftPart.Fire), ask(Net.MountPart.Fire)

local function ReportMenu()
	local menu = useAtom(MenuState.open)
	local report = useAtom(MenuState.report)
	local redeploying = useAtom(MenuState.redeploying)
	if menu ~= "Report" or report == nil then
		return nil
	end
	return e(MissionReport, { report = report, redeploying = redeploying, onChoose = choose })
end

local function WorkshopMenu()
	local menu = useAtom(MenuState.open)
	local profile = useAtom(ProfileState.profile)
	local pending = useAtom(MenuState.pending)
	if menu ~= "Workshop" then
		return nil
	end
	return e(Workshop, {
		profile = profile,
		pending = pending,
		onCraft = craft,
		onMount = mount,
		onClose = function()
			open(nil)
		end,
	})
end

local function mountGui(name: string, component: any)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1 -- over the HUD
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	ReactRoblox.createRoot(gui):render(e(component))
end

local function onResult(value: { Part: string, Mounted: boolean, Ok: boolean })
	MenuState.pending(false)
	local part = MechaParts[value.Part]
	local name = if part then Format.upper(part.displayName) else value.Part
	if not value.Ok then
		CombatFeedback.addLine("ALERTA", `OPERACIÓN RECHAZADA: {name}`, true)
	elseif value.Mounted then
		CombatFeedback.addLine("FAB", `PIEZA MONTADA: {name}`, false)
	else
		CombatFeedback.addLine("FAB", `PIEZA FABRICADA: {name}`, false)
	end
end

-- The report closes when the mission it belongs to is over: the next one started, or this player
-- left the squad for the base.
local function watchMission()
	local mission = ReplicatedStorage:WaitForChild("Mission")
	mission:GetAttributeChangedSignal("State"):Connect(function()
		if mission:GetAttribute("State") ~= "Ended" then
			close("Report")
		end
	end)
	player:GetAttributeChangedSignal("InSquad"):Connect(function()
		if player:GetAttribute("InSquad") ~= true then
			close("Report")
		end
	end)
end

function MenuController.Init() end

function MenuController.Start()
	mountGui("CockpitMenus", ReportMenu)
	mountGui("BaseMenus", WorkshopMenu)
	Net.ProfileState.On(function(value)
		ProfileState.profile({
			credits = value.Credits,
			isotopes = value.Isotopes,
			blueprints = set(value.Blueprints),
			parts = set(value.Parts),
			slots = value.Slots,
		})
	end)
	Net.MissionReport.On(function(value)
		MenuState.report({
			held = value.Held,
			cleared = value.Cleared,
			waves = value.Waves,
			participated = value.Participated,
			credits = value.Credits,
			bonus = value.Bonus,
			isotopes = value.Isotopes,
			blueprint = value.Blueprint,
			pityLeft = value.PityLeft,
		})
		MenuState.redeploying(false)
		open("Report")
	end)
	Net.WorkshopResult.On(onResult)
	InputController.MenuAction:Connect(function(name: string)
		if MenuState.open() == "Report" then
			choose(name == "Confirm")
		elseif name == "Back" then
			open(nil)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == Base.WORKSHOP_PROMPT then
			open("Workshop")
		end
	end)
	-- Deployed or moved away with the panel open.
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		if prompt.Name == Base.WORKSHOP_PROMPT then
			close("Workshop")
		end
	end)
	player.CharacterAdded:Connect(function()
		close("Workshop")
	end)
	watchMission()
end

return MenuController
