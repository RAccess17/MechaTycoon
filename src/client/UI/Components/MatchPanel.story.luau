--!strict
-- UI Labs story: the match panel before the drop, in a fight between four, with the time running out alone with
-- the bots, and at the end.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchPanel = require(script.Parent.MatchPanel)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local e = React.createElement
local NOW = 1000

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		local clock = React.createBinding(0)
		local function panel(x: number, y: number, state: string, left: number, operators: number)
			return e("Frame", {
				Position = UDim2.new(x, 24, y, 24),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, {
				Panel = e(MatchPanel, {
					clock = clock,
					state = state,
					deadline = NOW + left,
					operators = operators,
					kills = 3,
					bots = 5,
					place = 2,
					best = 6,
					now = function()
						return NOW
					end,
				}),
			})
		end
		return e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("1B1F23"),
			BorderSizePixel = 0,
		}, {
			Gathering = panel(0, 0, "Gathering", 8, 2),
			Running = panel(0.5, 0, "Running", 214, 4),
			Alone = panel(0, 0.5, "Running", 21, 1),
			Ended = panel(0.5, 0.5, "Ended", 17, 4),
		})
	end,
}
