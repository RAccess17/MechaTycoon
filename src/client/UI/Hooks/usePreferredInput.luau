--!strict
-- The input the player uses now (UserInputService.PreferredInput), re-rendering when it changes.
-- The UI adapts to this, never to the platform (docs/ui-ux.md, "Multiplataforma").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)

local function usePreferredInput(): Enum.PreferredInput
	local value, setValue = React.useState(UserInputService.PreferredInput)
	React.useEffect(function()
		local connection = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			setValue(UserInputService.PreferredInput)
		end)
		return function()
			connection:Disconnect()
		end
	end, {})
	return value
end

return usePreferredInput
