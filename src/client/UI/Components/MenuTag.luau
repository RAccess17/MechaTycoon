--!strict
-- The way into the global menu, top right: its key on foot, and a button with touch, also in the
-- cockpit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Shortcut = require(script.Parent.Shortcut)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement

export type Props = {
	theme: Themes.Name,
	touch: boolean,
	onOpen: () -> (),
}

local SIZE = Vector2.new(112, 60) -- 48 real pixels at the smallest scale

local function MenuTag(props: Props)
	return e("TextButton", {
		[React.Tag] = if props.touch then "Button" else "Clear",
		Size = UDim2.fromOffset(SIZE.X, SIZE.Y),
		AutoButtonColor = false,
		Text = "",
		Selectable = false,
		[React.Event.Activated] = props.onOpen,
	}, {
		Theme = e("StyleLink", { StyleSheet = Themes.sheet(props.theme) }),
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Tokens.space.s4),
		}),
		Key = if props.touch
			then nil
			else e(Shortcut, { order = 1, keyboard = "TAB", pad = Enum.KeyCode.ButtonSelect }),
		Text = e("TextLabel", {
			[React.Tag] = "Tag",
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.XY,
			Text = "MENÚ",
		}),
	})
end

return MenuTag
