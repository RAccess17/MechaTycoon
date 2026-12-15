--!strict
-- Mounts the cockpit HUD (UI/Hud) in its own ScreenGui. The HUD only reads state
-- (UI/State/CombatFeedback, filled from the server's events by WeaponController).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script.Parent.Parent.UI.Hud)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local HudController = {}

function HudController.Init() end

function HudController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CockpitHud"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ReactRoblox.createRoot(gui):render(React.createElement(Hud))
end

return HudController
