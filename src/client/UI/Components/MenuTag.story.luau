--!strict
-- UI Labs story: the menu's tag with a keyboard and with touch, in both themes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuTag = require(script.Parent.MenuTag)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { cockpit = false, touch = false },
	story = function(props: { controls: { cockpit: boolean, touch: boolean } })
		return React.createElement(MenuTag, {
			theme = (if props.controls.cockpit then "Cockpit" else "Base") :: any,
			touch = props.controls.touch,
			onOpen = function() end,
		})
	end,
}
