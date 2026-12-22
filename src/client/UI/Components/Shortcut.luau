--!strict
-- The key or gamepad button of an action (docs/ui-ux.md, "Componente de atajo"), by the input in
-- use: a key's name, the pad's own icon, or nothing with touch. No other component draws one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local usePreferredInput = require(script.Parent.Parent.Hooks.usePreferredInput)

local e = React.createElement

export type Props = {
	order: number?,
	keyboard: string, -- (not `key`, which React keeps for itself) what the keyboard key is called on screen
	pad: Enum.KeyCode,
	input: Enum.PreferredInput?, -- stories force one
}

local function Shortcut(props: Props)
	local current = usePreferredInput()
	local input = props.input or current
	if input == Enum.PreferredInput.Touch then
		return nil
	elseif input == Enum.PreferredInput.Gamepad then
		return e("ImageLabel", {
			LayoutOrder = props.order,
			Size = UDim2.fromOffset(Tokens.space.s24, Tokens.space.s24),
			BackgroundTransparency = 1,
			Image = UserInputService:GetImageForKeyCode(props.pad),
		})
	end
	return e("TextLabel", {
		[React.Tag] = "Tag",
		LayoutOrder = props.order,
		AutomaticSize = Enum.AutomaticSize.XY,
		Text = `[{props.keyboard}]`,
	})
end

return Shortcut
