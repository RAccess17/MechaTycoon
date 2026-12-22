--!strict
-- UI Labs story: a shortcut with the keyboard and with a gamepad; with touch it draws nothing.
-- Control: the key's name.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Shortcut = require(script.Parent.Shortcut)
local Themes = require(script.Parent.Parent.Styles.Themes)

local e = React.createElement

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { key = "INTRO" },
	story = function(props: { controls: { key: string } })
		local children: { [string]: any } = {
			Theme = e("StyleLink", { StyleSheet = Themes.sheet("Base") }),
			Layout = e("UIListLayout", { Padding = UDim.new(0, 8) }),
		}
		for _, input in Enum.PreferredInput:GetEnumItems() do
			children[input.Name] =
				e(Shortcut, { keyboard = props.controls.key, pad = Enum.KeyCode.ButtonY, input = input :: any })
		end
		return e("Frame", { [React.Tag] = "Panel", Size = UDim2.fromOffset(160, 96) }, children)
	end,
}
