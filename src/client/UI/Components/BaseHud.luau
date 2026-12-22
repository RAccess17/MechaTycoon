--!strict
-- The HUD on foot in the base (docs/ui-ux.md, "HUD de base"), top left: the player's bay
-- stenciled ("BAHÍA 03"), then Credits and Isotopes. The combat streak and the next blueprint
-- come with the milestones that give them data. Base theme: steel panel, light text, 1 px
-- borders; the yellow accent is kept for the primary action of each screen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	bay: number?,
	credits: number,
	isotopes: number,
}

-- 12500 -> "12.500" (Spanish thousands separator).
local function thousands(value: number): string
	local digits = tostring(math.floor(math.max(value, 0)))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1.")))
	return (string.gsub(formatted, "^%.", ""))
end

local function readout(order: number, tag: string, value: string)
	return e("Frame", {
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Tokens.space.s8),
		}),
		Tag = e("TextLabel", {
			LayoutOrder = 1,
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			FontFace = Tokens.font.etiqueta,
			TextSize = Tokens.text.tEtiqueta,
			TextColor3 = color.acero200,
			Text = tag,
		}),
		Value = e("TextLabel", {
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			FontFace = Tokens.font.mono,
			TextSize = Tokens.text.tNumeroGrande,
			TextColor3 = color.acero200,
			Text = value,
		}),
	})
end

local function BaseHud(props: Props)
	return e("Frame", {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = color.acero900,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, {
		Stroke = e("UIStroke", { Color = color.acero500, Thickness = 1 }),
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, Tokens.space.s12),
			PaddingBottom = UDim.new(0, Tokens.space.s12),
			PaddingLeft = UDim.new(0, Tokens.space.s16),
			PaddingRight = UDim.new(0, Tokens.space.s16),
		}),
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Tokens.space.s4),
		}),
		Bay = e("TextLabel", {
			LayoutOrder = 1,
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			FontFace = Tokens.font.titulo,
			TextSize = Tokens.text.tDisplay,
			TextColor3 = color.acero200,
			Text = if props.bay then string.format("BAHÍA %02d", props.bay) else "SIN BAHÍA",
		}),
		Credits = readout(2, "CRÉD.", thousands(props.credits)),
		Isotopes = readout(3, "ISÓTOPOS", thousands(props.isotopes)),
	})
end

return BaseHud
