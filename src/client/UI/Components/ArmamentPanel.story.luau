--!strict
-- UI Labs story: the Armament panel with a full Rifle magazine, the last round, and the Rocket
-- Launcher reloading (its reload loops so the refill can be seen).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmamentPanel = require(script.Parent.ArmamentPanel)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local e = React.createElement

local function Reloading()
	local left, setLeft = React.useState(2)
	React.useEffect(function()
		local running = true
		task.spawn(function()
			while running do
				for t = 2, 0, -0.1 do
					setLeft(t)
					task.wait(0.1)
				end
				task.wait(0.5)
			end
		end)
		return function()
			running = false
		end
	end, {})
	return e(ArmamentPanel, {
		scale = 1,
		name = "Lanzacohetes",
		ammo = 0,
		magazine = 6,
		reload = math.max(left, 0),
		reloadTime = 2,
	})
end

local function row(y: number, child: any)
	return e("Frame", {
		Position = UDim2.new(0, 24, y, 24),
		Size = UDim2.new(1, -24, 0, 80),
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
			Full = row(
				0,
				e(
					ArmamentPanel,
					{ scale = 1, name = "Rifle de Asalto", ammo = 40, magazine = 40, reload = 0, reloadTime = 2 }
				)
			),
			LastRound = row(
				0.25,
				e(
					ArmamentPanel,
					{ scale = 1, name = "Rifle de Asalto", ammo = 1, magazine = 40, reload = 0, reloadTime = 2 }
				)
			),
			Reloading = row(0.5, e(Reloading)),
			Large = row(
				0.75,
				e(
					ArmamentPanel,
					{ scale = 1, name = "Minigun", ammo = 74, magazine = 120, reload = 0, reloadTime = 4.5 }
				)
			),
		})
	end,
}
