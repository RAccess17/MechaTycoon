--!strict
-- UI Labs story: the mission cards for a new Operator, with everything unlocked, and joining a squad
-- or a running mission. Controls: the unlocked and chosen threat, the server's mission, the input.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Deploy = require(script.Parent.Deploy)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local function nothing() end

type Controls = { unlocked: number, selected: number, first: boolean, state: string, members: number, input: string }

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = {
		unlocked = 2,
		selected = 2,
		first = false,
		state = "Idle",
		members = 1,
		input = "KeyboardAndMouse",
	},
	story = function(props: { controls: Controls })
		local c = props.controls
		return React.createElement(Deploy, {
			unlocked = c.unlocked,
			selected = c.selected,
			first = c.first,
			blueprints = { launcher_rocket_shrike = true :: true },
			current = { state = c.state, threat = 2, members = c.members, wave = 4, waves = 10 },
			onSelect = nothing,
			onDeploy = nothing,
			onClose = nothing,
			input = (Enum.PreferredInput :: any)[c.input],
		})
	end,
}
