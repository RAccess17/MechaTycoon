--!strict
-- UI Labs story: the mission panel while the squad gathers, mid wave with the Relay hurt, in the
-- pause before a wave with the Relay under a quarter, on hold for a lost link, and at the end.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MissionPanel = require(script.Parent.MissionPanel)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local e = React.createElement
local NOW = 1000

local function now(): number
	return NOW
end

local function place(x: number, y: number, child: any)
	return e("Frame", {
		Position = UDim2.new(x, 24, y, 24),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, { Content = child })
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		local clock = React.createBinding(0)
		local base = { clock = clock, waves = 3, relayMax = 6000, now = now }
		local function with(over: { [string]: any }): any
			local props = table.clone(base) :: { [string]: any }
			for key, value in over do
				props[key] = value
			end
			return e(MissionPanel, props :: any)
		end
		return e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("1B1F23"),
			BorderSizePixel = 0,
		}, {
			Gathering = place(0, 0, with({ state = "Gathering", wave = 0, relay = 6000, deadline = NOW + 14 })),
			Wave = place(0.5, 0, with({ state = "Running", wave = 2, relay = 4100, deadline = 0, respawns = 2 })),
			Pause = place(
				0,
				0.5,
				with({ state = "Running", wave = 3, relay = 1200, deadline = NOW + 12, respawns = 0 })
			),
			LinkLost = place(
				0.25,
				0.75,
				with({
					state = "Running",
					wave = 3,
					relay = 4100,
					deadline = NOW + 140,
					respawns = 0,
					linkLost = true,
				})
			),
			Ended = place(
				0.5,
				0.5,
				with({ state = "Ended", wave = 3, relay = 900, deadline = NOW + 6, respawns = 1, result = "Held" })
			),
		})
	end,
}
