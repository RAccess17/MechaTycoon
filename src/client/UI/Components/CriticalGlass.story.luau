--!strict
-- UI Labs story: the critical hull on the cockpit's screen, over a grey view.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CriticalGlass = require(script.Parent.CriticalGlass)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local function Story()
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("5C666E"),
		BorderSizePixel = 0,
	}, { Edge = React.createElement(CriticalGlass, { clock = useClock(), height = 1080 }) })
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(Story)
	end,
}
