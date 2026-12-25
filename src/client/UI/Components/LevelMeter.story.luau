--!strict
-- UI Labs story: the level in both themes. Controls: the experience in all and what was gained just now.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelMeter = require(script.Parent.LevelMeter)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Themes = require(script.Parent.Parent.Styles.Themes)

local e = React.createElement

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { xp = 3200, gained = 1000, cockpit = false },
	story = function(props: { controls: { xp: number, gained: number, cockpit: boolean } })
		return e("Frame", {
			[React.Tag] = "Panel",
			Size = UDim2.fromOffset(400, 200),
		}, {
			Theme = e("StyleLink", { StyleSheet = Themes.sheet(if props.controls.cockpit then "Cockpit" else "Base") }),
			Meter = e(LevelMeter, { xp = props.controls.xp, gained = props.controls.gained }),
		})
	end,
}
