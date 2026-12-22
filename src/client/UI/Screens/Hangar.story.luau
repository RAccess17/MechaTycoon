--!strict
-- UI Labs story: the Hangar's panels, without the Frame behind (the line points at the middle of the
-- screen). Controls: the Rocket Launcher's state, the section, how many loadouts, the forced input
-- and waiting for the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Hangar = require(script.Parent.Hangar)
local ProfileSchema = require(ReplicatedStorage.Shared.Logic.ProfileSchema)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local LAUNCHER = "launcher_rocket_shrike"
local STATES = { Locked = 0, Expensive = 1, Craftable = 2, Owned = 3, Mounted = 4 }

local function profileAt(state: string, count: number)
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
	local loadouts = {}
	for index = 1, count do
		loadouts[index] = { slots = slots, paint = { Primario = 8 } }
	end
	return {
		credits = if step == 1 then 1200 else 3000,
		isotopes = 0,
		blueprints = new.blueprints,
		parts = new.parts,
		loadouts = loadouts,
		active = 1,
		loadoutSlots = math.max(new.loadoutSlots, count),
	}
end

type Controls = { state: string, section: string, loadouts: number, input: string, pending: boolean }

local function nothing() end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { state = "Craftable", section = "Weapon", loadouts = 1, input = "KeyboardAndMouse", pending = false },
	story = function(props: { controls: Controls })
		local controls = props.controls
		return React.createElement(Hangar, {
			key = controls.section,
			profile = profileAt(controls.state, controls.loadouts),
			pending = controls.pending,
			section = controls.section,
			input = (Enum.PreferredInput :: any)[controls.input],
			onCraft = nothing,
			onMount = nothing,
			onUnmount = nothing,
			onSelect = nothing,
			onBuySlot = nothing,
			onPaint = nothing,
			onClose = nothing,
			onView = nothing,
			onMark = nothing,
			onFree = nothing,
			onDrag = nothing,
			slotAt = function()
				return nil
			end,
			pointOf = function()
				local camera = Workspace.CurrentCamera
				return camera and camera.ViewportSize / 2
			end,
		})
	end,
}
