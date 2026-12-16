--!strict
-- UI Labs story: dash charges full (3 of 3), one left with the next recharging, and empty with
-- two (the Biped legs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DashCharges = require(script.Parent.DashCharges)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local e = React.createElement

local function row(y: number, child: any)
	return e("Frame", {
		Position = UDim2.new(0, 24, y, 24),
		Size = UDim2.new(1, -24, 0, 24),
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
			Full = row(0, e(DashCharges, { charges = 3, max = 3, recharge = 0, rechargeTime = 4 })),
			Recharging = row(0.33, e(DashCharges, { charges = 1, max = 3, recharge = 2.6, rechargeTime = 4 })),
			Empty = row(0.66, e(DashCharges, { charges = 0, max = 2, recharge = 1, rechargeTime = 4 })),
		})
	end,
}
