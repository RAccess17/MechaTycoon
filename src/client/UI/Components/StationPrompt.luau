--!strict
-- The prompt of a base station (docs/ui-ux.md, "Avisos de interacción"): a ProximityPrompt with
-- Style = Custom drawn as an inventory tag. The station code and name on top ("DSP-01 ·
-- DESPLIEGUE"), then the key and the action ("[E] DESPLEGAR"), and, if it takes
-- holding the key, a bar that fills meanwhile. With touch the whole tag is the button. The action
-- is the screen's primary action, so it carries the base's one accent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	objectText: string,
	actionText: string,
	keyLabel: string?, -- nil with touch: the tag is the button
	progress: any?, -- binding or number, 0 to 1: how much of the hold is done; nil if one press is enough
	onPress: (() -> ())?,
	onRelease: (() -> ())?,
}

local WIDTH = 256
local KEY_SIZE = Tokens.space.s24
local BAR_HEIGHT = Tokens.space.s8 -- like a Button's hold bar

local function StationPrompt(props: Props)
	local progress = props.progress
	local touch = props.keyLabel == nil
	return e(if touch then "TextButton" else "Frame", {
		Size = UDim2.fromOffset(WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = color.acero900,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Text = if touch then "" else nil,
		AutoButtonColor = if touch then false else nil,
		[React.Event.MouseButton1Down] = if touch then props.onPress else nil,
		[React.Event.MouseButton1Up] = if touch then props.onRelease else nil,
		[React.Event.MouseLeave] = if touch then props.onRelease else nil,
	}, {
		Stroke = e("UIStroke", {
			Color = color.acero500,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, Tokens.space.s8),
			PaddingBottom = UDim.new(0, Tokens.space.s12),
			PaddingLeft = UDim.new(0, Tokens.space.s12),
			PaddingRight = UDim.new(0, Tokens.space.s12),
		}),
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Tokens.space.s8),
		}),
		Code = e("TextLabel", {
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, Tokens.text.tEtiqueta),
			BackgroundTransparency = 1,
			FontFace = Tokens.font.etiqueta,
			TextSize = Tokens.text.tEtiqueta,
			TextColor3 = color.acero200,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = props.objectText,
		}),
		Action = e("Frame", {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, KEY_SIZE),
			BackgroundTransparency = 1,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Tokens.space.s8),
			}),
			Key = if touch
				then nil
				else e("TextLabel", {
					LayoutOrder = 1,
					Size = UDim2.fromOffset(KEY_SIZE, KEY_SIZE),
					BackgroundTransparency = 1,
					FontFace = Tokens.font.mono,
					TextSize = Tokens.text.tEtiqueta,
					TextColor3 = color.amarilloObra,
					Text = props.keyLabel,
				}, {
					Stroke = e("UIStroke", {
						Color = color.amarilloObra,
						Thickness = 1,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					}),
				}),
			Text = e("TextLabel", {
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, KEY_SIZE),
				BackgroundTransparency = 1,
				FontFace = Tokens.font.titulo,
				TextSize = Tokens.text.tNumero,
				TextColor3 = color.amarilloObra,
				Text = props.actionText,
			}),
		}),
		Hold = if progress == nil
			then nil
			else e("Frame", {
				LayoutOrder = 3,
				Size = UDim2.new(1, 0, 0, BAR_HEIGHT),
				BackgroundColor3 = color.acero700,
				BorderSizePixel = 0,
			}, {
				Fill = e("Frame", {
					Size = if type(progress) == "number"
						then UDim2.fromScale(math.clamp(progress, 0, 1), 1)
						else progress:map(function(value: number)
							return UDim2.fromScale(math.clamp(value, 0, 1), 1)
						end),
					BackgroundColor3 = color.amarilloObra,
					BorderSizePixel = 0,
				}),
			}),
	})
end

return StationPrompt
