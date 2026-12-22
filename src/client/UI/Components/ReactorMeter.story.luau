--!strict
-- UI Labs story: the Reactor meter in both themes. Controls: used now and with the part on view.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local ReactorMeter = require(script.Parent.ReactorMeter)
local Themes = require(script.Parent.Parent.Styles.Themes)

local e = React.createElement

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { now = 88, new = 94 },
	story = function(props: { controls: { now: number, new: number } })
		local function themed(theme: Themes.Name, x: number)
			return e("Frame", {
				[React.Tag] = "Panel",
				Position = UDim2.fromOffset(x, 24),
				Size = UDim2.fromOffset(368, 32),
			}, {
				Theme = e("StyleLink", { StyleSheet = Themes.sheet(theme) }),
				Meter = e(ReactorMeter, { now = props.controls.now, new = props.controls.new, max = 100 }),
			})
		end
		return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
			Base = themed("Base", 24),
			Cockpit = themed("Cockpit", 416),
		})
	end,
}
