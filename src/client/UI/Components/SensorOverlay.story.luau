--!strict
-- UI Labs story: the sensors' overlay and the map with made-up contacts. The state is shared with the
-- game's, which does not run here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Minimap = require(script.Parent.Minimap)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local SensorOverlay = require(script.Parent.SensorOverlay)
local SensorState = require(script.Parent.Parent.State.SensorState)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement

local function Story(props: { reduced: boolean })
	local clock = useClock()
	SensorState.boxes = {
		{
			x = 420,
			y = 260,
			half = Vector2.new(60, 90),
			hull = 0.6,
			shield = 0.3,
			aimed = true,
			name = "HOSTIL-03",
			track = "TRK-003 · 142 ST",
		},
		{
			x = 640,
			y = 220,
			half = Vector2.new(20, 16),
			hull = 1,
			shield = nil,
			aimed = false,
			name = "DRON",
			track = "",
		},
	}
	SensorState.allies = { { x = 240, y = 200, name = "OPERADOR" } }
	SensorState.smudges = { { x = 0, y = 300, turn = math.pi / 2, strength = 0.8 } }
	SensorState.dots = {
		{ x = 0.3, y = -0.4, kind = "Enemy" },
		{ x = -0.5, y = 0.2, kind = "Elite" },
		{ x = 0.1, y = 0.5, kind = "Relay" },
		{ x = 0.6, y = 0.3, kind = "Station" },
		{ x = -0.2, y = -0.2, kind = "Ally" },
	}
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		Overlay = e(SensorOverlay, { clock = clock, scale = 1, reduced = props.reduced }),
		Map = e(Minimap, { clock = clock }),
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { reduced = false },
	story = function(props: { controls: { reduced: boolean } })
		return e(Story, props.controls)
	end,
}
