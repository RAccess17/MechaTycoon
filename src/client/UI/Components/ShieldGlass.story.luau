--!strict
-- UI Labs story: the shield breaking, over a grey view, again every two seconds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local ShieldGlass = require(script.Parent.ShieldGlass)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local function Story()
	local began, again = React.useState(os.clock())
	React.useEffect(function()
		local thread = task.delay(2, function()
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
		Glass = React.createElement(ShieldGlass, { key = tostring(began), clock = useClock(), at = began }),
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(Story)
	end,
}
