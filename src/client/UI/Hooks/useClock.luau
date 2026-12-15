--!strict
-- A binding with os.clock(), updated every rendered frame. Components animate through
-- binding:map() so the frame-by-frame fades never re-render the tree.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)

local function useClock(): any
	local clock, setClock = React.useBinding(os.clock())
	React.useEffect(function()
		local connection = RunService.RenderStepped:Connect(function()
			setClock(os.clock())
		end)
		return function()
			connection:Disconnect()
		end
	end, {})
	return clock
end

return useClock
