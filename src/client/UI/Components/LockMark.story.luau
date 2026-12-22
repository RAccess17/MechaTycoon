--!strict
-- UI Labs story: the lock mark starting, halfway, locked, and locked with the aim off the target.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LockMark = require(script.Parent.LockMark)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement

local function Marks()
	local clock = useClock()
	local marks: { [string]: any } = {}
	for index, progress in { 0.1, 0.55, 1, 1 } do
		marks["Mark" .. index] = e(LockMark, {
			clock = clock,
			scale = 1,
			progress = progress,
			kept = if index == 4 then 1.2 else 0,
			at = function()
				return Vector2.new(index * 160, 120), 32
			end,
		})
	end
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("1B1F23"),
		BorderSizePixel = 0,
	}, marks)
end

return {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return e(Marks)
	end,
}
