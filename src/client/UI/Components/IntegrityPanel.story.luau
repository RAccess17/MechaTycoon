--!strict
-- UI Labs story: the Integrity panel full, taking a hit every 1.5 s on a rotating zone (the
-- recent-damage mark and the zone flash loop), nearly destroyed, and at 0.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local IntegrityPanel = require(script.Parent.IntegrityPanel)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement
local MAX = 4000

local function Hits()
	local clock = useClock()
	local integrity, setIntegrity = React.useState(MAX)
	local hit, setHit = React.useState(nil :: IntegrityPanel.ZoneHit?)
	React.useEffect(function()
		local running = true
		task.spawn(function()
			local value, i = MAX, 0
			while running do
				task.wait(1.5)
				i += 1
				value = if value <= 800 then MAX else value - 600
				setIntegrity(value)
				setHit({ zone = HitZones.ZONES[(i - 1) % #HitZones.ZONES + 1], at = os.clock() })
			end
		end)
		return function()
			running = false
		end
	end, {})
	return e(IntegrityPanel, { clock = clock, integrity = integrity, max = MAX, hit = hit })
end

local function Still(props: { integrity: number })
	local clock = useClock()
	return e(IntegrityPanel, {
		clock = clock,
		integrity = props.integrity,
		max = MAX,
		shield = if props.integrity >= MAX then 1200 else 500,
		shieldMax = 1200,
	})
end

local function row(y: number, child: any)
	return e("Frame", {
		Position = UDim2.new(0, 24, y, 0),
		Size = UDim2.new(1, -24, 0.25, 0),
		BackgroundTransparency = 1,
	}, { Content = child })
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("1B1F23"),
			BorderSizePixel = 0,
		}, {
			Full = row(0, e(Still, { integrity = MAX })),
			Hits = row(0.25, e(Hits)),
			Low = row(0.5, e(Still, { integrity = 350 })),
			Destroyed = row(0.75, e(Still, { integrity = 0 })),
		})
	end,
}
