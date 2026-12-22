--!strict
-- UI Labs story: the menu button in both themes. Controls: text, primary, disabled and hold.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(script.Parent.Button)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Themes = require(script.Parent.Parent.Styles.Themes)

local e = React.createElement

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { text = "FABRICAR · 3.000 CRÉD.", primary = true, disabled = false, hold = true },
	story = function(props: { controls: { text: string, primary: boolean, disabled: boolean, hold: boolean } })
		local controls = props.controls
		local function themed(theme: Themes.Name, x: number)
			return e("Frame", {
				[React.Tag] = "Panel",
				Position = UDim2.fromOffset(x, 24),
				Size = UDim2.fromOffset(320, 60),
			}, {
				Theme = e("StyleLink", { StyleSheet = Themes.sheet(theme) }),
				Button = e(Button, {
					theme = theme,
					text = controls.text,
					primary = controls.primary,
					disabled = controls.disabled,
					hold = if controls.hold then 0.6 else nil,
					onAction = function() end,
				}),
			})
		end
		return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
			Base = themed("Base", 24),
			Cockpit = themed("Cockpit", 368),
		})
	end,
}
