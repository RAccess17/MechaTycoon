--!strict
-- UI Labs story: the deploy pad's prompt with keyboard (not held), gamepad (half held) and touch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local StationPrompt = require(script.Parent.StationPrompt)

local e = React.createElement

local function place(x: number, child: any)
	return e("Frame", {
		Position = UDim2.new(x, 24, 0, 24),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, { Content = child })
end

local OBJECT = "DSP-01 · DESPLIEGUE"
local ACTION = "DESPLEGAR"

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("5A5F64"),
			BorderSizePixel = 0,
		}, {
			Keyboard = place(
				0,
				e(StationPrompt, { objectText = OBJECT, actionText = ACTION, keyLabel = "E", progress = 0 })
			),
			Gamepad = place(
				0.33,
				e(StationPrompt, { objectText = OBJECT, actionText = ACTION, keyLabel = "X", progress = 0.5 })
			),
			Touch = place(0.66, e(StationPrompt, { objectText = OBJECT, actionText = ACTION, progress = 0 })),
		})
	end,
}
