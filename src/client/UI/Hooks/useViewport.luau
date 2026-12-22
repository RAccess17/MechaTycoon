--!strict
-- The viewport's size in real pixels, re-rendering when it changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local React = require(ReplicatedStorage.Packages.React)

local function useViewport(): Vector2
	local camera = Workspace.CurrentCamera
	local size, setSize = React.useState(if camera then camera.ViewportSize else Vector2.new(1920, 1080))
	React.useEffect(function()
		local connection = camera
			and camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				setSize(camera.ViewportSize)
			end)
		return function()
			if connection then
				connection:Disconnect()
			end
		end
	end, { camera })
	return size
end

return useViewport
