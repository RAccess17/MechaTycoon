--!strict
-- What the sensors draw over the view (docs/ui-ux.md, "Elementos y qué dato representan"): corners
-- around each enemy in sight with a thin bar of its hull, the name, the track and both bars on the one
-- aimed at, a chevron over each ally, and a glow at the edge toward what is close out of view. All of
-- it reads UI/State/SensorState on every frame (Hooks/usePainter); nothing here is decided.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SensorState = require(script.Parent.Parent.State.SensorState)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local usePainter = require(script.Parent.Parent.Hooks.usePainter)

local e = React.createElement
local color, space = Tokens.color, Tokens.space

export type Props = {
	scale: number, -- the HUD's UIScale: real pixels per HUD pixel
	reduced: boolean, -- no track line
}

local CORNER = 10
local LINE = 2
local BAR = 3
local SMUDGE = Vector2.new(220, 36)

local function corners(tone: Color3): { [string]: any }
	local parts: { [string]: any } = {}
	for index, corner in { Vector2.zero, Vector2.xAxis, Vector2.yAxis, Vector2.one } do
		for name, size in
			{ Across = UDim2.fromOffset(CORNER, LINE), Down = UDim2.fromOffset(LINE, CORNER) } :: { [string]: UDim2 }
		do
			parts[name .. index] = e("Frame", {
				AnchorPoint = corner,
				Position = UDim2.fromScale(corner.X, corner.Y),
				Size = size,
				BackgroundColor3 = tone,
				BorderSizePixel = 0,
			})
		end
	end
	return parts
end

local function bar(position: UDim2, height: number, tone: Color3, whole: any, left: any)
	return e("Frame", {
		ref = whole,
		AnchorPoint = Vector2.new(0, 1),
		Position = position,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = color.hudVacio,
		BorderSizePixel = 0,
	}, {
		Left = e("Frame", {
			ref = left,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = tone,
			BorderSizePixel = 0,
		}),
	})
end

local function names(prefix: string, count: number): { string }
	local list = {}
	for index = 1, count do
		list[index] = prefix .. index
	end
	return list
end
local BOXES = names("Box", SensorState.MAX_BOXES)
local ALLIES = names("Ally", SensorState.MAX_ALLIES)
local SMUDGES = names("Smudge", SensorState.MAX_SMUDGES)

local function paint(set: usePainter.Set, scale: number, reduced: boolean)
	-- Whole real pixels: finer moves are not seen, and each one lays the box out again.
	local function at(x: number, y: number): UDim2
		return UDim2.fromOffset(math.round(x) / scale, math.round(y) / scale)
	end
	for index, name in BOXES do
		local it = SensorState.boxes[index]
		set(name, "Visible", it ~= nil)
		if it then
			set(name, "Position", at(it.x, it.y))
			set(name, "Size", at(it.half.X * 2, it.half.Y * 2))
			set(name .. "Hull", "Size", UDim2.fromScale(it.hull, 1))
			set(name .. "Shield", "Visible", it.aimed and it.shield ~= nil)
			set(name .. "ShieldLeft", "Size", UDim2.fromScale(it.shield or 0, 1))
			set(name .. "Label", "Visible", it.aimed)
			if it.aimed then
				set(name .. "Label", "Text", if reduced then it.name else `{it.name}\n{it.track}`)
			end
		end
	end
	for index, name in ALLIES do
		local it = SensorState.allies[index]
		set(name, "Visible", it ~= nil)
		if it then
			set(name, "Position", at(it.x, it.y))
			set(name, "Text", `{it.name}\n▼`)
		end
	end
	for index, name in SMUDGES do
		local it = SensorState.smudges[index]
		set(name, "Visible", it ~= nil)
		if it then
			set(name, "BackgroundTransparency", 1 - it.strength * 0.7)
			set(name, "Position", at(it.x, it.y))
			set(name, "Rotation", math.deg(it.turn))
		end
	end
end

type Ref = (name: string) -> any

local function box(ref: Ref, name: string, scale: number)
	local parts = corners(color.luzCabina)
	parts.Hull = bar(UDim2.fromOffset(0, -space.s4), BAR, color.luzCabina, nil, ref(name .. "Hull"))
	parts.Shield = bar(
		UDim2.fromOffset(0, -space.s4 - BAR - 1),
		BAR,
		color.hudEscudo,
		ref(name .. "Shield"),
		ref(name .. "ShieldLeft")
	)
	parts.Label = e("TextLabel", {
		ref = ref(name .. "Label"),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(0, -space.s12 - BAR),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = color.luzCabina,
		BorderSizePixel = 0,
		FontFace = Tokens.font.etiqueta,
		TextSize = math.max(Tokens.text.etiquetaHud, Tokens.MIN_TEXT_REAL / scale),
		TextColor3 = color.acero900,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
		Text = "",
	}, {
		Padding = e("UIPadding", { PaddingLeft = UDim.new(0, space.s4), PaddingRight = UDim.new(0, space.s4) }),
	})
	return e("Frame", {
		ref = ref(name),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
	}, parts)
end

local function ally(ref: Ref, name: string, scale: number)
	return e("TextLabel", {
		ref = ref(name),
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = Tokens.font.etiqueta,
		TextSize = math.max(Tokens.text.tEtiqueta, Tokens.MIN_TEXT_REAL / scale),
		TextColor3 = color.hudEscudo,
		TextStrokeColor3 = color.acero900,
		TextStrokeTransparency = 0.4,
		Visible = false,
		Text = "",
	})
end

local function smudge(ref: Ref, name: string)
	return e("Frame", {
		ref = ref(name),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color.luzCabina,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(SMUDGE.X, SMUDGE.Y),
		Visible = false,
	}, {
		-- Fades out along the edge, both ways.
		Fade = e("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end

local function SensorOverlay(props: Props)
	local scale, reduced = props.scale, props.reduced
	local ref = usePainter(function(set)
		paint(set, scale, reduced)
	end)
	local children: { [string]: any } = {}
	for _, name in BOXES do
		children[name] = box(ref, name, scale)
	end
	for _, name in ALLIES do
		children[name] = ally(ref, name, scale)
	end
	for _, name in SMUDGES do
		children[name] = smudge(ref, name)
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

-- It moves by itself: the HUD redrawing around it does not touch it.
return React.memo(SensorOverlay :: any) :: any
