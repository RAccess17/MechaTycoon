--!strict
-- Mounts the HUD (UI/Hud) in its own ScreenGui: the cockpit HUD in a Frame, the base HUD on
-- foot (UI/State/BaseStatus, copied here every frame from the Player). The HUD only reads state
-- (UI/State/CombatFeedback, filled from the server's events by WeaponController, and
-- UI/State/FrameStatus, copied here every frame from the player's Frame) and reports the touch
-- controls to InputController and CameraController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local BaseStatus = require(script.Parent.Parent.UI.State.BaseStatus)
local CameraController = require(script.Parent.CameraController)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local FrameStatus = require(script.Parent.Parent.UI.State.FrameStatus)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Hud = require(script.Parent.Parent.UI.Hud)
local InputController = require(script.Parent.InputController)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MenuController = require(script.Parent.MenuController)
local ProfileState = require(script.Parent.Parent.UI.State.ProfileState)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Shield = require(ReplicatedStorage.Shared.Logic.Shield)
local ShieldData = require(ReplicatedStorage.Shared.Data.Shield)
local StationPromptController = require(script.Parent.StationPromptController)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local Attr = FrameSimulation.Attr
local INTEGRITY = "Integrity" -- on the Player, written by CombatService

local HudController = {}

local function number(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function text(instance: Instance, name: string): string
	local value = instance:GetAttribute(name)
	return if type(value) == "string" then value else ""
end

-- How ready the ability in a slot is, in FrameStatus.READY_STEPS steps: 1 only once it really is.
local function ready(root: BasePart, slot: string, cooldown: string): number
	local ability = Abilities[text(root, slot)]
	if ability == nil then
		return 1
	end
	local share = Ability.readiness(number(root, cooldown), ability)
	return math.floor(share * FrameStatus.READY_STEPS) / FrameStatus.READY_STEPS
end

-- The player's own Frame as the HUD shows it, or nil without one (at the base, or before the
-- server built it).
local function read(): FrameStatus.Status?
	local player = Players.LocalPlayer
	local character = Frames.of(player)
	local root = character and character.PrimaryPart
	if root == nil then
		return nil
	end
	local weaponId = root:GetAttribute(Attr.Weapon)
	local chassisId = root:GetAttribute(Attr.Chassis)
	local weapon = if type(weaponId) == "string" then Weapons[weaponId] else nil
	local weaponPart = if type(weaponId) == "string" then MechaParts[weaponId] else nil
	local chassis = if type(chassisId) == "string" then MechaParts[chassisId] else nil
	local stats = FrameSimulation.statsFor(root)
	if weapon == nil or weaponPart == nil or chassis == nil or stats == nil then
		return nil
	end
	local shieldMax, hullMax = Shield.split(chassis.integrity or 0, ShieldData.SHARE)
	return {
		integrity = number(player, INTEGRITY),
		integrityMax = hullMax,
		shield = number(player, "Shield"), -- CombatService
		shieldMax = shieldMax,
		weaponName = weaponPart.displayName,
		ammo = number(root, Attr.Ammo),
		magazine = weapon.magazine,
		reload = number(root, Attr.Reload),
		reloadTime = weapon.reloadTime,
		charges = number(root, Attr.Charges),
		chargesMax = stats.dashCharges,
		recharge = number(root, Attr.Recharge),
		rechargeTime = stats.dashRecharge,
		tacticalId = text(root, Attr.Tactical),
		tacticalReady = ready(root, Attr.Tactical, Attr.TacCd),
		tacticalBlocked = number(root, Attr.Stabilize) > 0,
		shoulderId = text(root, Attr.Shoulder),
		shoulderReady = ready(root, Attr.Shoulder, Attr.ShoCd),
		shoulderCharging = number(root, Attr.ShoCharge) > 0,
	}
end

function HudController.Init() end

function HudController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CockpitHud"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	RunService:BindToRenderStep(
		"HudStatus",
		Enum.RenderPriority.Last.Value,
		FrameBudget.wrap("Hud", function()
			FrameStatus.set(read())
			local player = Players.LocalPlayer
			local onFoot = player.Character ~= nil and Frames.of(player) == nil
			if BaseStatus.onFoot() ~= onFoot then
				BaseStatus.onFoot(onFoot)
			end
			local bay = player:GetAttribute("Bay") -- BayService
			local profile = ProfileState.profile()
			BaseStatus.setWallet({
				bay = if type(bay) == "number" then bay else nil,
				credits = profile.credits,
				isotopes = profile.isotopes,
			})
		end)
	)
	ReactRoblox.createRoot(gui):render(React.createElement(Hud, {
		bindButton = InputController.setButton,
		onStick = InputController.setStick,
		onLook = CameraController.addTouchLook,
		onPromptPress = StationPromptController.press,
		onPromptRelease = StationPromptController.release,
		onZonePanel = MenuController.toggleZonePanel,
	}))
end

return HudController
