--!strict
-- UI Labs story: the reticle at rest, on a hit and on a weak-spot hit (the marker loops every
-- second so its fade can be seen), and a shotgun's cone with its pellets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Reticle = require(script.Parent.Reticle)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement

local PELLETS: { Reticle.Pellet } = {
	{ x = 0.01, y = 0.015, hit = true, weakSpot = true },
	{ x = -0.03, y = 0.01, hit = true, weakSpot = false },
	{ x = 0.02, y = -0.04, hit = true, weakSpot = false },
	{ x = 0.06, y = 0.03, hit = false, weakSpot = false },
	{ x = -0.05, y = -0.05, hit = false, weakSpot = false },
	{ x = -0.02, y = 0.07, hit = false, weakSpot = false },
}

local function Loop(props: { weakSpot: boolean?, rest: boolean?, shotgun: boolean? })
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
	return e(Reticle, {
		clock = clock,
		hit = hit,
		cone = props.shotgun == true,
		pellets = if props.shotgun and hit then { at = hit.at, list = PELLETS } else nil,
		-- Opens as in a burst and closes again.
		radius = function(degrees: number?): number
			local burst = if props.rest then 0 else 1.2 * math.max(1 - os.clock() % 1 / 0.6, 0)
			return math.tan(math.rad(degrees or (if props.shotgun then 5 else 0.6) + burst)) * 640
		end,
	})
end

local function cell(x: number, child: any)
	return e("Frame", {
		Position = UDim2.fromScale(x, 0),
		Size = UDim2.fromScale(1 / 4, 1),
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
			Hit = cell(1 / 4, e(Loop, {})),
			WeakSpot = cell(2 / 4, e(Loop, { weakSpot = true })),
			Shotgun = cell(3 / 4, e(Loop, { shotgun = true })),
		})
	end,
}
