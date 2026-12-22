--!strict
-- UI Labs story: each tutorial hint, with each input, in both themes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HintPanel = require(script.Parent.HintPanel)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { hint = "shoulder", input = "KeyboardAndMouse", cockpit = true },
	story = function(props: { controls: { hint: string, input: string, cockpit: boolean } })
		return React.createElement(HintPanel, {
			hint = props.controls.hint :: any,
			theme = (if props.controls.cockpit then "Cockpit" else "Base") :: any,
			input = (Enum.PreferredInput :: any)[props.controls.input],
		})
	end,
}
