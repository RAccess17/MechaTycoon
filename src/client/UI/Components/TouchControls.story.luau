--!strict
-- UI Labs story: the touch controls at rest, with the stick half pushed and two buttons held,
-- and with the stick at the run edge (lit ring), at the 1080 reference and on a phone-sized
-- scale where the buttons grow to the 48 px minimum.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local TouchControls = require(script.Parent.TouchControls)

local e = React.createElement

local function noop() end

local function cell(y: number, scale: number, preview: any)
	return e("Frame", {
		Position = UDim2.fromScale(0, y),
		Size = UDim2.fromScale(1, 1 / 3),
		BackgroundColor3 = Color3.fromHex("1B1F23"),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, {
		Controls = e(TouchControls, {
			scale = scale,
			bindButton = noop,
			onStick = noop,
			onLook = noop,
			ready = { Tactical = 0.4, Shoulder = 1 },
			preview = preview,
		}),
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
			Rest = cell(0, 1, nil),
			Held = cell(1 / 3, 1, { stick = Vector2.new(0.35, 0.4), pressed = { Fire = true, Dash = true } }),
			Run = cell(2 / 3, 0.36, { stick = Vector2.new(0, 1) }),
		})
	end,
}
