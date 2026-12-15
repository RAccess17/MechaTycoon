--!strict
-- UI Labs story: damage from the left, from behind and from ahead-right, re-arriving every 3 s
-- so the fade can be seen. The camera faces -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DamageDirection = require(script.Parent.DamageDirection)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement

local function forward(): (number, number)
	return 0, -1
end

local function Loop()
	local clock = useClock()
	local marks, setMarks = React.useState({} :: { DamageDirection.DamageMark })
	React.useEffect(function()
		local running = true
		task.spawn(function()
			while running do
				local now = os.clock()
				setMarks({
					{ source = 1, x = -1, z = 0, at = now },
					{ source = 2, x = 0, z = 1, at = now },
					{ source = 3, x = 0.7, z = -0.7, at = now },
				})
				task.wait(GameFeel.DAMAGE_TIME)
			end
		end)
		return function()
			running = false
		end
	end, {})
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("1B1F23"),
		BorderSizePixel = 0,
	}, {
		Marks = e(DamageDirection, { clock = clock, marks = marks, forward = forward }),
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e(Loop)
	end,
}
