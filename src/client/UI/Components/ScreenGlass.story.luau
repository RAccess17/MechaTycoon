--!strict
-- UI Labs story: the cockpit's third monitor lit, warm and cold, with no Modules, a few, and a whole
-- broken build in two columns. Below, one hit by a heavy blow every two seconds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CockpitScreens = require(script.Parent.Parent.State.CockpitScreens)
local CockpitShock = require(ReplicatedStorage.Shared.Logic.CockpitShock)
local ModuleList = require(script.Parent.ModuleList)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local ScreenGlass = require(script.Parent.ScreenGlass)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement
local CANVAS = CockpitScreens.CANVAS[3]

local FULL = { "chain", "chain", "warhead", "service", "feed", "pressure", "ram", "inertia", "discharge", "armor" }
local CASES: { { ids: { string }, most: number? } } = {
	{ ids = {}, most = nil },
	{ ids = {}, most = 5 },
	{ ids = { "chain", "warhead", "service" }, most = 5 },
	{ ids = FULL, most = 10 },
}

local function Struck(props: { cold: boolean })
	local clock = useClock()
	local shock = React.useRef(CockpitShock.new()).current :: CockpitShock.State
	React.useEffect(function()
		local running = true
		task.spawn(function()
			while running do
				CockpitShock.hurt(shock, 0.3, os.clock())
				task.wait(2)
			end
		end)
		return function()
			running = false
		end
	end, {})
	return e(ScreenGlass, { cold = props.cold, height = CANVAS.y, clock = clock, shock = shock }, {
		List = e(ModuleList, { ids = { "chain", "warhead" }, most = 5 }),
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { cold = false },
	story = function(props: { controls: { cold: boolean } })
		local children: { [string]: any } = {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Wraps = true,
				Padding = UDim.new(0, 12),
			}),
		}
		for index, case in CASES do
			children["Case" .. index] = e("Frame", {
				LayoutOrder = index,
				Size = UDim2.fromOffset(CANVAS.x, CANVAS.y),
				BackgroundTransparency = 1,
			}, {
				Glass = e(ScreenGlass, { cold = props.controls.cold, height = CANVAS.y }, {
					List = e(ModuleList, { ids = case.ids, most = case.most }),
				}),
			})
		end
		children.Struck = e("Frame", {
			LayoutOrder = #CASES + 1,
			Size = UDim2.fromOffset(CANVAS.x, CANVAS.y),
			BackgroundTransparency = 1,
		}, { Glass = e(Struck, { cold = props.controls.cold }) })
		return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
	end,
}
