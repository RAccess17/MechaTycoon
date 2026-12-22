--!strict
-- Where the pilot is outside the missions and the key of that zone's panel, top center of the
-- cockpit HUD. With touch the whole tag is the button.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Shortcut = require(script.Parent.Shortcut)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local ZoneState = require(script.Parent.Parent.State.ZoneState)
local usePreferredInput = require(script.Parent.Parent.Hooks.usePreferredInput)

local e = React.createElement
local space = Tokens.space

export type Props = {
	title: string,
	practice: ZoneState.Practice?, -- on the range
	onOpen: () -> (),
	input: Enum.PreferredInput?, -- stories force one
}

local WIDTH = 176 -- clear of the touch buttons on a small phone
local HEIGHT = 60 -- 48 real pixels at the smallest scale

local function ZoneTag(props: Props)
	local current = usePreferredInput()
	local touch = (props.input or current) == Enum.PreferredInput.Touch
	return e("TextButton", {
		-- With touch it is a button, so it looks like one.
		[React.Tag] = if touch then "Button" else "Clear",
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		AutoButtonColor = false,
		Text = "",
		Selectable = false,
		[React.Event.Activated] = props.onOpen,
	}, {
		Theme = e("StyleLink", { StyleSheet = Themes.sheet("Cockpit") }),
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, space.s4),
		}),
		Title = e("TextLabel", {
			[React.Tag] = "Title",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, space.s24),
			Text = props.title,
		}),
		Panel = e("Frame", {
			[React.Tag] = "Clear",
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, space.s24),
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, space.s4),
			}),
			Key = e(Shortcut, { order = 1, keyboard = "G", pad = Enum.KeyCode.DPadDown, input = props.input }),
			Text = e("TextLabel", {
				[React.Tag] = "Tag",
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.XY,
				Text = "ABRIR PANEL",
			}),
		}),
		Practice = if props.practice
			then e("TextLabel", {
				[React.Tag] = "Number",
				LayoutOrder = 3,
				AutomaticSize = Enum.AutomaticSize.XY,
				Text = `DPS {props.practice.dps} · ÚLTIMO {props.practice.last}`,
			})
			else nil,
	})
end

return ZoneTag
