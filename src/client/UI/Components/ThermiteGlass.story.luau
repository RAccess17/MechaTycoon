--!strict
-- UI Labs story: thermite on the screen, burning for five seconds and cooling, over a grey view, again every 8 seconds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local ThermiteGlass = require(script.Parent.ThermiteGlass)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local function Story()
	local began, again = React.useState(os.clock())
	React.useEffect(function()
		local thread = task.delay(8, function()
			again(os.clock())
		end)
		return function()
			task.cancel(thread)
		end
	end, { began })
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("5C666E"),
		BorderSizePixel = 0,
	}, {
		Glass = React.createElement(
			ThermiteGlass,
			{ key = tostring(began), clock = useClock(), at = began, cooledAt = began + 5 }
		),
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(Story)
	end,
}
