--!strict
-- UI Labs story: the reticle at rest, on a hit and on a weak-spot hit (the marker loops every
-- second so its fade can be seen).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Reticle = require(script.Parent.Reticle)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement

local function Loop(props: { weakSpot: boolean?, rest: boolean? })
	local clock = useClock()
	local hit, setHit = React.useState(nil :: Reticle.HitConfirm?)
	React.useEffect(function()
		local running = props.rest ~= true
		task.spawn(function()
			while running do
				setHit({ at = os.clock(), weakSpot = props.weakSpot == true })
				task.wait(1)
			end
		end)
		return function()
			running = false
		end
	end, {})
	return e(Reticle, { clock = clock, hit = hit })
end

local function cell(x: number, child: any)
	return e("Frame", {
		Position = UDim2.fromScale(x, 0),
		Size = UDim2.fromScale(1 / 3, 1),
		BackgroundColor3 = Color3.fromHex("1B1F23"),
		BorderSizePixel = 0,
	}, { Content = child })
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
			Rest = cell(0, e(Loop, { rest = true })),
			Hit = cell(1 / 3, e(Loop, {})),
			WeakSpot = cell(2 / 3, e(Loop, { weakSpot = true })),
		})
	end,
}
