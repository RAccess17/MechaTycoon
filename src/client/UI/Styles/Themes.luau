--!strict
-- The native StyleSheets of the menu screens (docs/ui-ux.md, "Estructura de hojas de estilo"): one
-- sheet per theme, Base (on foot) and Cockpit (in the Frame), built once from Tokens. A screen
-- links one with a StyleLink and its elements only carry tags: which colors, fonts and states a
-- tag means is written here and nowhere else.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tokens = require(script.Parent.Tokens)

local Themes = {}

export type Name = "Base" | "Cockpit"

local color, font, text = Tokens.color, Tokens.font, Tokens.text

-- What each theme gives the roles.
local ROLES = {
	Base = {
		Background = color.acero900,
		Raised = color.acero700,
		Border = color.acero500,
		Text = color.acero200,
		Accent = color.amarilloObra,
		OnAccent = color.acero900,
		Empty = color.acero500,
	},
	Cockpit = {
		Background = color.acero900,
		Raised = color.hudVacio,
		Border = color.luzCabinaTenue,
		Text = color.luzCabina,
		Accent = color.luzCabina,
		OnAccent = color.acero900,
		Empty = color.hudVacio,
	},
}

local PRESS = TweenInfo.new(Tokens.motion.mRapido, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Rule = { selector: string, properties: { [string]: any }, animated: boolean? }

local function textRule(tag: string, face: Font, size: number, role: string): Rule
	return {
		selector = `.{tag}`,
		properties = {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = face,
			TextSize = size,
			TextColor3 = role,
		},
	}
end

-- Later rules win over earlier ones on the same property.
local RULES: { Rule } = {
	{ selector = ".Panel", properties = { BackgroundColor3 = "$Background", BorderSizePixel = 0 } },
	{ selector = ".Panel::UIStroke", properties = { Color = "$Border", Thickness = 1 } },
	{ selector = ".Line", properties = { BackgroundColor3 = "$Border", BorderSizePixel = 0 } },
	{ selector = ".Meter", properties = { BackgroundColor3 = "$Accent", BorderSizePixel = 0 } },
	{ selector = ".MeterNew", properties = { BackgroundColor3 = "$Text", BorderSizePixel = 0 } },
	{ selector = ".MeterEmpty", properties = { BackgroundColor3 = "$Empty", BorderSizePixel = 0 } },
	{ selector = ".MeterAlarm", properties = { BackgroundColor3 = color.alarma, BorderSizePixel = 0 } },
	{ selector = ".HoldTrack", properties = { BackgroundColor3 = "$Background", BorderSizePixel = 0 } },
	{ selector = ".Callout", properties = { BackgroundColor3 = "$Accent", BorderSizePixel = 0 } },
	{ selector = ".Clear", properties = { BackgroundTransparency = 1, BorderSizePixel = 0 } },
	{
		selector = "ScrollingFrame",
		properties = {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 4,
			VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, -- never over the text
			ScrollBarImageColor3 = "$Border",
		},
	},
	textRule("Title", font.titulo, text.tTitulo, "$Text"),
	textRule("Body", font.cuerpo, text.tCuerpo, "$Text"),
	textRule("Tag", font.etiqueta, text.tEtiqueta, "$Text"),
	textRule("Number", font.mono, text.tNumero, "$Text"),
	textRule("BigNumber", font.mono, text.tNumeroGrande, "$Text"),
	{ selector = ".Alarm", properties = { TextColor3 = color.alarma } },
	{ selector = ".Good", properties = { TextColor3 = color.estable } },
	{
		selector = ".Button",
		properties = {
			AutoButtonColor = false,
			BackgroundColor3 = "$Raised",
			BorderSizePixel = 0,
			FontFace = font.titulo,
			TextSize = text.tCuerpo,
			TextColor3 = "$Text",
		},
		animated = true,
	},
	{
		selector = ".Button::UIStroke",
		properties = {
			Color = "$Border",
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		},
	},
	{ selector = ".Button:Hover", properties = { BackgroundColor3 = "$Border" }, animated = true },
	{ selector = ".Button:Press", properties = { BackgroundColor3 = "$Background" }, animated = true },
	{ selector = ".Primary", properties = { BackgroundColor3 = "$Accent", TextColor3 = "$OnAccent" }, animated = true },
	{ selector = ".Primary:Hover", properties = { BackgroundColor3 = "$Text" }, animated = true },
	{
		selector = ".Primary:Press",
		properties = { BackgroundColor3 = "$Border", TextColor3 = "$Text" },
		animated = true,
	},
	{ selector = ".Icon", properties = { TextSize = text.tDisplay } },
	{ selector = ".Primary >> .Tag", properties = { TextColor3 = "$OnAccent" } },
	{ selector = ".Disabled", properties = { BackgroundColor3 = "$Background", TextColor3 = "$Text" } },
	{ selector = ".Row", properties = { BackgroundColor3 = "$Background" }, animated = true },
	{ selector = ".Row:Hover", properties = { BackgroundColor3 = "$Raised" }, animated = true },
	{ selector = ".Chosen", properties = { BackgroundColor3 = "$Raised" } },
	{
		selector = ".Chosen::UIStroke",
		properties = {
			Color = "$Accent",
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		},
	},
	-- A button already has a thin border, so the one in use needs a thicker one.
	{ selector = ".Button.Chosen::UIStroke", properties = { Thickness = 3 } },
	-- A color to choose: its own color comes from Data/Paint.
	{ selector = ".Swatch", properties = { BorderSizePixel = 0, AutoButtonColor = false } },
	{
		selector = ".Swatch::UIStroke",
		properties = { Color = "$Border", ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
	},
	{ selector = ".SwatchChosen::UIStroke", properties = { Color = "$Text", Thickness = 3 } },
	-- Bigger text for whoever asked Roblox for it (docs/ui-ux.md, "Accesibilidad").
	{
		selector = ".Tag@PreferredTextSizeLarger, .Tag@PreferredTextSizeLargest",
		properties = { TextSize = text.tCuerpo },
	},
	{
		selector = ".Body@PreferredTextSizeLarger, .Body@PreferredTextSizeLargest",
		properties = { TextSize = text.tNumero },
	},
}

local function build(name: Name): StyleSheet
	local sheet = Instance.new("StyleSheet")
	sheet.Name = `{name}Theme`
	for role, value in ROLES[name] do
		sheet:SetAttribute(role, value)
	end
	for index, entry in RULES do
		local rule = Instance.new("StyleRule")
		rule.Name = entry.selector
		rule.Selector = entry.selector
		rule.Priority = index
		rule:SetProperties(entry.properties)
		if entry.animated then
			rule:SetPropertyTransition("BackgroundColor3", PRESS)
		end
		rule.Parent = sheet
	end
	sheet.Parent = ReplicatedStorage
	return sheet
end

local sheets: { [Name]: StyleSheet } = {}

function Themes.sheet(name: Name): StyleSheet
	local sheet = sheets[name]
	if sheet == nil then
		sheet = build(name)
		sheets[name] = sheet
	end
	return sheet
end

-- What marks the button a gamepad has selected, in place of Roblox's blue ring: a 2 px outline in
-- the theme's accent. Buttons pass it as their SelectionImageObject.
local selections: { [Name]: Frame } = {}
function Themes.selection(name: Name): Frame
	local mark = selections[name]
	if mark == nil then
		mark = Instance.new("Frame")
		mark.Size = UDim2.fromScale(1, 1)
		mark.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Color = ROLES[name].Text
		stroke.Thickness = 2
		stroke.Parent = mark
		selections[name] = mark
	end
	return mark
end

return Themes
