--!strict
-- Reads a Charm atom in a React component and re-renders when it changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local React = require(ReplicatedStorage.Packages.React)

local function useAtom<T>(atom: () -> T): T
	local value, setValue = React.useState(atom())
	React.useEffect(function()
		setValue(atom())
		return Charm.subscribe(atom, function(state: T)
			setValue(state)
		end)
	end, { atom })
	return value
end

return useAtom
