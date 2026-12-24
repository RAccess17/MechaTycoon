--!strict
-- What the sensors draw over the view (docs/ui-ux.md, "Elementos y qué dato representan"): corners
-- around each enemy in sight with a thin bar of its hull, the name, the track and both bars on the one
-- aimed at and a chevron over each ally. Nothing gives away an enemy out of the view but one who aims at
-- this pilot (WarningService): a red mark on the edge toward them, blinking while they lock on; in the view, their
-- corners turn red, and a sniper's scope glints. All of it reads UI/State/SensorState on every frame (Hooks/usePainter); nothing here is decided.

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
local THREAT = Vector2.new(260, 14)
local GLINT_RAYS = { Across = UDim2.new(1, 0, 0, 3), Down = UDim2.new(0, 3, 1, 0) } :: { [string]: UDim2 }

local function corners(tone: Color3, ref: (part: string) -> any): { [string]: any }
	local parts: { [string]: any } = {}
	for index, corner in { Vector2.zero, Vector2.xAxis, Vector2.yAxis, Vector2.one } do
		for name, size in
			{ Across = UDim2.fromOffset(CORNER, LINE), Down = UDim2.fromOffset(LINE, CORNER) } :: { [string]: UDim2 }
		do
			parts[name .. index] = e("Frame", {
				ref = ref(name .. index),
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
local THREATS = names("Threat", SensorState.MAX_THREATS)
local GLINTS = names("Glint", SensorState.MAX_GLINTS)
local CORNERS = { "Across1", "Across2", "Across3", "Across4", "Down1", "Down2", "Down3", "Down4" }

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
			for _, corner in CORNERS do
				set(name .. corner, "BackgroundColor3", if it.hostile then color.alarma else color.luzCabina)
			end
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
	for index, name in THREATS do
		local it = SensorState.threats[index]
		set(name, "Visible", it ~= nil)
		if it then
			set(name, "BackgroundTransparency", 1 - it.lit)
			set(name, "Position", at(it.x, it.y))
			set(name, "Rotation", math.deg(it.turn))
		end
	end
	for index, name in GLINTS do
		local it = SensorState.glints[index]
		set(name, "Visible", it ~= nil)
		if it then
			set(name, "Position", at(it.x, it.y))
			set(name, "Size", at(it.size, it.size))
		end
	end
end

type Ref = (name: string) -> any

local function box(ref: Ref, name: string, scale: number)
	local parts = corners(color.luzCabina, function(part: string): any
		return ref(name .. part)
	end)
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

local function threat(ref: Ref, name: string)
	return e("Frame", {
		ref = ref(name),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color.alarma,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(THREAT.X, THREAT.Y * 2), -- half of it is off the screen
		Visible = false,
	}, {
		-- Fades out along the edge, both ways.
		Fade = e("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0),
				NumberSequenceKeypoint.new(0.75, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end

-- The glint of a scope: a small cross of light, brightest in the middle.
local function glint(ref: Ref, name: string)
	local rays: { [string]: any } = {}
	for part, size in GLINT_RAYS do
		rays[part] = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = size,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			Fade = e("UIGradient", {
				Rotation = if part == "Down" then 90 else 0,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	rays.Core = e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.16, 0.16),
		Rotation = 45,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	})
	return e("Frame", {
		ref = ref(name),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
	}, rays)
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
	for _, name in THREATS do
		children[name] = threat(ref, name)
	end
	for _, name in GLINTS do
		children[name] = glint(ref, name)
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

-- It moves by itself: the HUD redrawing around it does not touch it.
return React.memo(SensorOverlay :: any) :: any
