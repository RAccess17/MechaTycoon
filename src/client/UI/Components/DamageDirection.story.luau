--!strict
-- UI Labs story: two rivals ahead and one out of the view to the right, as in RAccess17's sketch, striking harder
-- and harder; every other round, a single small hit from behind. The camera faces -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DamageDirection = require(script.Parent.DamageDirection)
local DamageRing = require(ReplicatedStorage.Shared.Logic.DamageRing)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local e = React.createElement

local function Loop()
	local ring = React.useRef(DamageRing.new()).current :: DamageRing.State
	React.useEffect(function()
		local running = true
		task.spawn(function()
			while running do
				for _ = 1, 8 do
					local now = os.clock()
					DamageRing.add(ring, -0.42, 0, -0.91, 0.02, now, false)
					DamageRing.add(ring, 0.42, 0, -0.91, 0.02, now, false)
					DamageRing.add(ring, 0.98, 0, 0.17, 0.05, now, true)
					task.wait(0.15)
				end
				task.wait(GameFeel.DAMAGE_TIME + 0.5)
				DamageRing.add(ring, 0, 0, 1, 0.01, os.clock(), true)
				task.wait(GameFeel.DAMAGE_TIME + 0.5)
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
		Ring = e(DamageDirection, {
			ways = function()
				return DamageRing.ways(ring, os.clock(), 0, -1, function(_x: number, _y: number, z: number): boolean
					return z < 0
				end)
			end,
		}),
	})
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e(Loop)
	end,
}
