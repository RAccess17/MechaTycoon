--!strict
-- The menu screens (docs/ui-ux.md, "Pantallas de la base"): the reports, the Hangar
-- and the mission cards at the deploy pad.
-- Keeps the player's profile (UI/State/ProfileState) and which menu is open (UI/State/MenuState)
-- from what the server sends, mounts one ScreenGui per theme, and sends what the player asks for.
-- The Hangar also takes the camera (HangarView). While a menu is open its input context sinks the game's keys (InputController).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local BaseStatus = require(script.Parent.Parent.UI.State.BaseStatus)
local CameraController = require(script.Parent.CameraController)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Deploy = require(script.Parent.Parent.UI.Screens.Deploy)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local GlobalMenu = require(script.Parent.Parent.UI.Screens.GlobalMenu)
local Hangar = require(script.Parent.Parent.UI.Screens.Hangar)
local HangarView = require(script.Parent.Parent.HangarView)
local InputController = require(script.Parent.InputController)
local MatchReport = require(script.Parent.Parent.UI.Screens.MatchReport)
local MatchStatus = require(script.Parent.Parent.UI.State.MatchStatus)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MenuState = require(script.Parent.Parent.UI.State.MenuState)
local MissionReport = require(script.Parent.Parent.UI.Screens.MissionReport)
local MissionStatus = require(script.Parent.Parent.UI.State.MissionStatus)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local ProfileState = require(script.Parent.Parent.UI.State.ProfileState)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local ReportPanel = require(script.Parent.Parent.UI.Components.ReportPanel)
local SettingsPanel = require(script.Parent.Parent.UI.Screens.SettingsPanel)
local SettingsState = require(script.Parent.Parent.UI.State.SettingsState)
local StationPromptController = require(script.Parent.StationPromptController)
local Teams = require(ReplicatedStorage.Shared.Teams)
local ZoneController = require(script.Parent.ZoneController)
local ZonePanel = require(script.Parent.Parent.UI.Screens.ZonePanel)
local ZoneState = require(script.Parent.Parent.UI.State.ZoneState)
local Zones = require(ReplicatedStorage.Shared.Data.Zones)
local useAtom = require(script.Parent.Parent.UI.Hooks.useAtom)

local MenuController = {}

local player = Players.LocalPlayer
local e = React.createElement

-- The avatar stands still behind the Hangar's screen, and Roblox's touch stick leaves it.
local function setWalking(on: boolean)
	local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
	if module == nil then
		return
	end
	local controls = (require(module) :: any):GetControls()
	if on then
		controls:Enable()
	else
		controls:Disable()
	end
end

-- Open on foot, the avatar stands still behind them.
local FOOT_MENUS: { [string]: boolean } = { Deploy = true, Global = true, Settings = true }

local function open(menu: MenuState.Menu?)
	local before = MenuState.open()
	if menu == "Hangar" and before ~= "Hangar" then
		if not HangarView.open() then
			return
		end
		setWalking(false)
	elseif before == "Hangar" and menu ~= "Hangar" then
		HangarView.close()
		setWalking(true)
		CameraController.resumeOnFoot()
	elseif menu and FOOT_MENUS[menu] and BaseStatus.onFoot() then
		if menu == "Deploy" then
			-- The highest one they have, unless they have moved it.
			MenuState.threat(ProfileState.profile().threat)
		end
		setWalking(false)
	elseif before and FOOT_MENUS[before] and BaseStatus.onFoot() then
		setWalking(true)
	end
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
	local menu = MenuState.open()
	if (menu ~= "Report" and menu ~= "Match") or (redeploy and MenuState.redeploying()) then
		return
	end
	if menu == "Match" then
		Net.MatchChoice.Fire(redeploy)
	else
		Net.ReportChoice.Fire(redeploy)
	end
	if redeploy then
		MenuState.redeploying(true)
	else
		open(nil)
	end
end

-- One request at a time: the next one waits for the server's answer.
local function ask<T>(send: (T) -> ()): (T) -> ()
	return function(value: T)
		if not MenuState.pending() then
			MenuState.pending(true)
			send(value)
		end
	end
end
local craft, mount = ask(Net.CraftPart.Fire), ask(Net.MountPart.Fire)
local unmount = ask(Net.UnmountSlot.Fire)
local selectLoadout, buySlot = ask(Net.SelectLoadout.Fire), ask(Net.BuyLoadoutSlot.Fire)
local paint = ask(Net.PaintZone.Fire)

local function selectNext(step: number)
	local profile = ProfileState.profile()
	local index = profile.active + step
	if profile.loadouts[index] then
		selectLoadout(index)
	end
end

local function ReportMenu()
	local menu = useAtom(MenuState.open)
	local report = useAtom(MenuState.report)
	local redeploying = useAtom(MenuState.redeploying)
	local match = useAtom(MenuState.match)
	if menu == "Match" and match then
		return e(MatchReport, { report = match, chosen = redeploying, onChoose = choose })
	elseif menu ~= "Report" or report == nil then
		return nil
	end
	return e(MissionReport, { report = report, redeploying = redeploying, onChoose = choose })
end

local function HangarMenu()
	local menu = useAtom(MenuState.open)
	local profile = useAtom(ProfileState.profile)
	local pending = useAtom(MenuState.pending)
	if menu ~= "Hangar" then
		return nil
	end
	return e(Hangar, {
		profile = profile,
		pending = pending,
		onCraft = craft,
		onMount = mount,
		onUnmount = unmount,
		onSelect = selectLoadout,
		onBuySlot = buySlot,
		onPaint = function(zone: string, color: number)
			paint({ Zone = zone, Color = color })
		end,
		onView = HangarView.wear,
		onMark = HangarView.mark,
		onFree = HangarView.setFree,
		onDrag = HangarView.drag,
		pointOf = HangarView.pointOf,
		slotAt = HangarView.slotAt,
		onClose = function()
			open(nil)
		end,
	})
end

local function deploy()
	if MenuState.open() == "Deploy" then
		Net.DeployMission.Fire(MenuState.threat())
		open(nil)
	end
end

local function selectThreat(threat: number)
	MenuState.threat(math.clamp(threat, 1, ProfileState.profile().threat))
end

local function DeployMenu()
	local menu = useAtom(MenuState.open)
	local profile = useAtom(ProfileState.profile)
	local current = useAtom(MissionStatus.current)
	local threat = useAtom(MenuState.threat)
	if menu ~= "Deploy" then
		return nil
	end
	return e(Deploy, {
		unlocked = profile.threat,
		selected = threat,
		first = profile.missions == 0,
		current = current,
		onSelect = selectThreat,
		onDeploy = deploy,
		onClose = function()
			open(nil)
		end,
	})
end

local function changeSetting(key: string, value: number)
	SettingsState.set(key, value)
	Net.SaveSetting.Fire({ Key = key, Value = SettingsState.values()[key] })
end

local function SettingsMenu()
	local menu = useAtom(MenuState.open)
	local values = useAtom(SettingsState.values)
	local onFoot = useAtom(BaseStatus.onFoot)
	if menu ~= "Settings" then
		return nil
	end
	return e(SettingsPanel, {
		theme = (if onFoot then "Base" else "Cockpit") :: any,
		values = values,
		onChange = changeSetting,
		onClose = function()
			open(nil)
		end,
	})
end

local function GlobalMenuRoot()
	local menu = useAtom(MenuState.open)
	local onFoot = useAtom(BaseStatus.onFoot)
	local mission = useAtom(MissionStatus.status)
	local match = useAtom(MatchStatus.status)
	if menu ~= "Global" then
		return nil
	end
	return e(GlobalMenu, {
		onFoot = onFoot,
		inMission = not onFoot and mission ~= nil and mission.state == "Running",
		inMatch = not onFoot and match ~= nil and match.state == "Running",
		onDeploy = function()
			open("Deploy")
		end,
		onArena = function()
			Net.JoinMatch.Fire(0)
			open(nil)
		end,
		onSettings = function()
			open("Settings")
		end,
		onAbandon = function()
			Net.LeaveZone.Fire(0)
			open(nil)
		end,
		onClose = function()
			open(nil)
		end,
	})
end

-- The key, or the HUD's tag: opens the global menu, or closes whatever it led to.
function MenuController.toggleGlobalMenu()
	local menu = MenuState.open()
	if menu == nil then
		open("Global")
	elseif FOOT_MENUS[menu] then
		open(nil)
	end
end

local function ZoneMenu()
	local menu = useAtom(MenuState.open)
	local name = useAtom(ZoneState.zone)
	local room = useAtom(ZoneState.room)
	local weapon, shoulder = useAtom(ZoneState.weapon), useAtom(ZoneState.shoulder)
	local system, chassis = useAtom(ZoneState.system), useAtom(ZoneState.chassis)
	local boxes, log = useAtom(ZoneState.boxes), useAtom(ZoneState.log)
	local zone = name and Zones.ZONES[name]
	if menu ~= "Zone" or zone == nil then
		return nil
	end
	return e(ZonePanel, {
		title = zone.title,
		room = if zone.dev then room else nil,
		chassis = chassis,
		weapon = weapon,
		shoulder = shoulder,
		system = system,
		boxes = boxes,
		log = log,
		onChassis = ZoneState.chassis,
		onWeapon = ZoneState.weapon,
		onShoulder = ZoneState.shoulder,
		onSystem = ZoneState.system,
		onAddBot = function()
			ZoneController.ask("AddBot")
		end,
		onClearBots = function()
			ZoneController.ask("ClearBots")
		end,
		onMode = function(mode: string)
			ZoneController.ask("Mode", mode)
		end,
		onEquip = function()
			ZoneController.ask("Equip")
		end,
		onAid = function(aid: string, on: boolean)
			if aid == "boxes" then
				ZoneState.boxes(on)
			elseif aid == "log" then
				ZoneState.log(on)
			elseif aid == "invulnerable" then
				ZoneController.ask("Invulnerable", nil, on)
			elseif aid == "noCooldown" then
				ZoneController.ask("NoCooldown", nil, on)
			else
				ZoneController.ask("BotsInvulnerable", nil, on)
			end
		end,
		onLeave = function()
			ZoneController.leave()
			open(nil)
		end,
		onClose = function()
			open(nil)
		end,
	})
end

-- The key or the HUD's tag: opens the zone's panel, or closes it.
function MenuController.toggleZonePanel()
	if MenuState.open() == "Zone" then
		open(nil)
	elseif MenuState.open() == nil and ZoneState.zone() ~= nil then
		open("Zone")
	end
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

local function onResult(value: {
	Action: "Craft" | "Mount" | "Unmount" | "Select" | "BuySlot" | "Paint",
	Part: string?,
	Ok: boolean,
})
	MenuState.pending(false)
	local part = value.Part and MechaParts[value.Part]
	local name = if part then `: {Format.upper(part.displayName)}` else ""
	if not value.Ok then
		CombatFeedback.addLine("ALERTA", `OPERACIÓN RECHAZADA{name}`, true)
	elseif value.Action == "Mount" then
		CombatFeedback.addLine("FAB", `PIEZA MONTADA{name}`, false)
	elseif value.Action == "Craft" then
		CombatFeedback.addLine("FAB", `PIEZA FABRICADA{name}`, false)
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
	local match = ReplicatedStorage:WaitForChild("Match")
	match:GetAttributeChangedSignal("State"):Connect(function()
		if match:GetAttribute("State") ~= "Ended" then
			close("Match")
		end
	end)
	player:GetAttributeChangedSignal(Teams.MATCH):Connect(function()
		if player:GetAttribute(Teams.MATCH) ~= true then
			close("Match")
		end
	end)
end

-- What either report says was paid.
type Paid = {
	Participated: boolean,
	Credits: number,
	Bonus: number,
	Isotopes: number,
	Leveled: number,
	Xp: number,
	TotalXp: number,
	Blueprints: { string },
}
local function payOf(value: Paid): ReportPanel.Pay
	return {
		participated = value.Participated,
		credits = value.Credits,
		bonus = value.Bonus,
		isotopes = value.Isotopes,
		leveled = value.Leveled,
		xp = value.Xp,
		totalXp = value.TotalXp,
		blueprints = value.Blueprints,
	}
end

local settingsLoaded = false

function MenuController.Init() end

function MenuController.Start()
	-- Roblox's player list takes Tab, which is the global menu's (docs/combate-controles.md).
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	mountGui("CockpitMenus", ReportMenu)
	mountGui("ZoneMenus", ZoneMenu)
	InputController.PanelKey:Connect(MenuController.toggleZonePanel)
	mountGui("BaseMenus", HangarMenu)
	mountGui("DeployMenus", DeployMenu)
	mountGui("GlobalMenus", GlobalMenuRoot)
	mountGui("SettingsMenus", SettingsMenu)
	InputController.GlobalKey:Connect(MenuController.toggleGlobalMenu)
	HangarView.setStick(InputController.menuTurn)
	Net.ProfileState.On(function(value)
		local loadouts: { ProfileState.Loadout } = {}
		for index, loadout in value.Loadouts do
			loadouts[index] = { slots = loadout.Slots, paint = loadout.Paint }
		end
		ProfileState.profile({
			credits = value.Credits,
			isotopes = value.Isotopes,
			missions = value.Missions,
			xp = value.Xp,
			threat = value.Threat,
			blueprints = set(value.Blueprints),
			parts = set(value.Parts),
			loadouts = loadouts,
			active = value.Active,
			loadoutSlots = value.LoadoutSlots,
		})
		if not settingsLoaded then
			settingsLoaded = true -- from here on this screen is ahead of the server
			for key, saved in value.Settings do
				SettingsState.set(key, saved)
			end
		end
	end)
	Net.MissionReport.On(function(value)
		MenuState.report({
			held = value.Held,
			cleared = value.Cleared,
			waves = value.Waves,
			pay = payOf(value :: any),
			elite = value.Elite,
			threat = value.Threat,
			missed = value.Missed,
			unlocked = value.Unlocked,
		})
		MenuState.redeploying(false)
		open("Report")
	end)
	Net.MatchReport.On(function(value)
		local standings = {}
		for index, row in value.Standings do
			standings[index] = { name = row.Name, kills = row.Kills, deaths = row.Deaths, own = row.Own }
		end
		MenuState.match({
			pay = payOf(value :: any),
			place = value.Place,
			bots = value.Bots,
			standings = standings,
		})
		MenuState.redeploying(false)
		open("Match")
	end)
	Net.HangarResult.On(onResult)
	InputController.MenuAction:Connect(function(name: string)
		if MenuState.open() == "Report" or MenuState.open() == "Match" then
			choose(name == "Confirm")
		elseif name == "Back" then
			open(nil)
		elseif MenuState.open() == "Deploy" then
			if name == "Confirm" then
				deploy()
			else
				selectThreat(MenuState.threat() + (if name == "Next" then 1 else -1))
			end
		elseif MenuState.open() == "Hangar" and name ~= "Confirm" then
			selectNext(if name == "Next" then 1 else -1)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local idle = MenuState.open() == nil
		if idle and prompt.Name == Base.HANGAR_PROMPT and StationPromptController.isOwn(prompt) then
			open("Hangar")
		elseif idle and prompt.Name == "DeployPrompt" then
			open("Deploy")
		end
	end)
	-- Deployed, or a new avatar, with it open. Not when the prompt hides: the Hangar's own camera
	-- leaves the console out of view, which hides it.
	player.CharacterAdded:Connect(function()
		close("Hangar")
		close("Deploy")
		close("Global")
		close("Settings")
		close("Zone")
	end)
	watchMission()
end

return MenuController
