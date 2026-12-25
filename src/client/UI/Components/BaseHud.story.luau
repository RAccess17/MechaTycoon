--!strict
-- UI Labs story: the base HUD for a new Operator in bay 3, one with a big wallet in bay 6, and
-- the moment before a bay is assigned.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseHud = require(script.Parent.BaseHud)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local e = React.createElement

local function place(x: number, child: any)
	return e("Frame", {
		Position = UDim2.new(x, 24, 0, 24),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, { Content = child })
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("5A5F64"),
			BorderSizePixel = 0,
		}, {
			New = place(0, e(BaseHud, { bay = 3, credits = 0, isotopes = 0, xp = 0 })),
			Rich = place(0.33, e(BaseHud, { bay = 6, credits = 1284500, isotopes = 45, xp = 33000 })),
			NoBay = place(0.66, e(BaseHud, { bay = nil, credits = 3000, isotopes = 5, xp = 1700 })),
		})
	end,
}
