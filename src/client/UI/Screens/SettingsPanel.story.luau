--!strict
-- UI Labs story: the options in both themes; the values change in the story itself.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Settings = require(ReplicatedStorage.Shared.Logic.Settings)
local SettingsPanel = require(script.Parent.SettingsPanel)

local function Story(props: { cockpit: boolean })
	local values, setValues = React.useState(Settings.defaults())
	return React.createElement(SettingsPanel, {
		theme = (if props.cockpit then "Cockpit" else "Base") :: any,
		values = values,
		onChange = function(key: string, value: number)
			local changed = table.clone(values)
			changed[key] = value
			setValues(changed)
		end,
		onClose = function() end,
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { cockpit = false },
	story = function(props: { controls: { cockpit: boolean } })
		return React.createElement(Story, props.controls)
	end,
}
