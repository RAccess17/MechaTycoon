--!strict
-- UI Labs story: the Workshop with the Rocket Launcher locked, too expensive, ready to fabricate,
-- fabricated and mounted. Controls: the state, the forced input and waiting for the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileSchema = require(ReplicatedStorage.Shared.Logic.ProfileSchema)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Workshop = require(script.Parent.Workshop)

local LAUNCHER = "launcher_rocket_shrike"
local STATES = { Locked = 0, Expensive = 1, Craftable = 2, Owned = 3, Mounted = 4 }

local function profileAt(state: string)
	local step = STATES[state] or 0
	local new = ProfileSchema.new()
	local slots = table.clone(new.loadouts[1].slots)
	if step >= 1 then
		new.blueprints[LAUNCHER] = true
	end
	if step >= 3 then
		new.parts[LAUNCHER] = true
	end
	if step >= 4 then
		slots.Weapon = LAUNCHER
	end
	return {
		credits = if step == 1 then 1200 else 3000,
		isotopes = 0,
		blueprints = new.blueprints,
		parts = new.parts,
		slots = slots,
	}
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { state = "Craftable", input = "KeyboardAndMouse", pending = false },
	story = function(props: { controls: { state: string, input: string, pending: boolean } })
		return React.createElement(Workshop, {
			profile = profileAt(props.controls.state),
			pending = props.controls.pending,
			input = (Enum.PreferredInput :: any)[props.controls.input],
			onCraft = function() end,
			onMount = function() end,
			onClose = function() end,
		})
	end,
}
