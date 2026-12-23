--!strict
-- The options (docs/ui-ux.md, "Ajustes"): a panel on the left, in the theme of where the player is,
-- so a change to the camera or the HUD shows at once beside it. Each line has its value between two
-- buttons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(script.Parent.Parent.Components.Button)
local React = require(ReplicatedStorage.Packages.React)
local Screen = require(script.Parent.Parent.Components.Screen)
local Settings = require(ReplicatedStorage.Shared.Logic.Settings)
local SettingsData = require(ReplicatedStorage.Shared.Data.Settings)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local space = Tokens.space

export type Props = {
	theme: Themes.Name,
	values: { [string]: number },
	onChange: (key: string, value: number) -> (),
	onClose: () -> (),
}

local WIDTH = 460
local ROW = 60 -- 48 real pixels at the smallest scale
local VALUE = 120

local function line(props: Props, order: number, option: SettingsData.Option)
	local value = props.values[option.key]
	local function arrow(at: number, way: number, text: string)
		return e(Button, {
			theme = props.theme,
			order = at,
			text = text,
			icon = true,
			focus = order == 2 and way < 0,
			size = UDim2.fromOffset(ROW, ROW),
			onAction = function()
				props.onChange(option.key, Settings.step(option, value, way))
			end,
		})
	end
	return e("Frame", {
		[React.Tag] = "Clear",
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, ROW),
	}, {
		Label = e("TextLabel", {
			[React.Tag] = "Body",
			Size = UDim2.new(1, -ROW * 2 - VALUE, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			Text = option.label,
		}),
		Controls = e("Frame", {
			[React.Tag] = "Clear",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, ROW * 2 + VALUE, 1, 0),
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Less = arrow(1, -1, "‹"),
			Value = e("TextLabel", {
				[React.Tag] = if option.choices then "Tag" else "Number",
				LayoutOrder = 2,
				Size = UDim2.new(0, VALUE, 1, 0),
				Text = Settings.text(option, value),
			}),
			More = arrow(3, 1, "›"),
		}),
	})
end

local function SettingsPanel(props: Props)
	local rows: { [string]: any } = {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, space.s4) }),
		Edge = e("UIPadding", {
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 2),
			PaddingLeft = UDim.new(0, 2),
			PaddingRight = UDim.new(0, space.s12),
		}),
	}
	local order, group = 0, ""
	for _, option in SettingsData.LIST do
		if option.group ~= group then
			group = option.group
			order += 1
			rows["Group" .. order] = e("TextLabel", {
				[React.Tag] = "Tag",
				LayoutOrder = order,
				Size = UDim2.new(1, 0, 0, space.s24),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Bottom,
				Text = group,
			})
		end
		order += 1
		rows[option.key] = line(props, order, option)
	end
	local wanted = (ROW + space.s4) * #SettingsData.LIST + (space.s24 + space.s4) * 3 + space.s48 + ROW + space.s16 * 4
	return e(Screen, {
		theme = props.theme,
		render = function(size: Vector2, top: number)
			return e("Frame", {
				[React.Tag] = "Panel",
				Position = UDim2.fromOffset(space.s48, top + space.s16),
				Size = UDim2.fromOffset(
					math.min(WIDTH, size.X - space.s48 * 2),
					math.min(wanted, size.Y - top - space.s16 * 2)
				),
			}, {
				Padding = e("UIPadding", {
					PaddingTop = UDim.new(0, space.s16),
					PaddingBottom = UDim.new(0, space.s16),
					PaddingLeft = UDim.new(0, space.s16),
					PaddingRight = UDim.new(0, space.s16),
				}),
				Title = e("TextLabel", {
					[React.Tag] = "Title",
					Size = UDim2.new(1, 0, 0, space.s32),
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = "AJUSTES",
				}),
				Body = e("ScrollingFrame", {
					Position = UDim2.fromOffset(0, space.s48),
					Size = UDim2.new(1, 0, 1, -space.s48 - ROW - space.s12),
					CanvasSize = UDim2.new(),
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollingDirection = Enum.ScrollingDirection.Y,
					Selectable = false,
				}, rows),
				Close = e("Frame", {
					[React.Tag] = "Clear",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, ROW),
				}, {
					Button = e(Button, { theme = props.theme, text = "CERRAR", onAction = props.onClose }),
				}),
			})
		end,
	})
end

return SettingsPanel
