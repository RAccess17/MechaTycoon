--!strict
-- What the sensors draw over the view (docs/ui-ux.md, "Elementos y qué dato representan"): corners
-- around each enemy in sight with a thin bar of its hull, the name, the track and both bars on the one
-- aimed at, a chevron over each ally, and a glow at the edge toward what is close out of view. All of
-- it reads UI/State/SensorState through the clock; nothing here is decided.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SensorState = require(script.Parent.Parent.State.SensorState)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color, space = Tokens.color, Tokens.space

export type Props = {
	clock: any, -- binding of os.clock()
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

local function bar(position: UDim2, height: number, tone: Color3, visible: any, amount: any)
	return e("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = position,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = color.hudVacio,
		BorderSizePixel = 0,
		Visible = visible,
	}, {
		Left = e("Frame", { Size = amount, BackgroundColor3 = tone, BorderSizePixel = 0 }),
	})
end

local function box(props: Props, index: number)
	local clock, scale = props.clock, props.scale
	local function read<T>(of: (SensorState.Box) -> T, none: T): any
		return clock:map(function()
			local found = SensorState.boxes[index]
			return if found then of(found) else none
		end)
	end
	local parts = corners(color.luzCabina)
	parts.Hull = bar(
		UDim2.fromOffset(0, -space.s4),
		BAR,
		color.luzCabina,
		true,
		read(function(it): UDim2
			return UDim2.fromScale(it.hull, 1)
		end, UDim2.fromScale(0, 1))
	)
	parts.Shield = bar(
		UDim2.fromOffset(0, -space.s4 - BAR - 1),
		BAR,
		color.hudEscudo,
		read(function(it): boolean
			return it.aimed and it.shield ~= nil
		end, false),
		read(function(it): UDim2
			return UDim2.fromScale(it.shield or 0, 1)
		end, UDim2.fromScale(0, 1))
	)
	local size = math.max(Tokens.text.etiquetaHud, Tokens.MIN_TEXT_REAL / scale)
	parts.Label = e("TextLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(0, -space.s12 - BAR),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = color.luzCabina,
		BorderSizePixel = 0,
		FontFace = Tokens.font.etiqueta,
		TextSize = size,
		TextColor3 = color.acero900,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = read(function(it): boolean
			return it.aimed
		end, false),
		Text = read(function(it): string
			return if props.reduced then it.name else `{it.name}\n{it.track}`
		end, ""),
	}, {
		Padding = e("UIPadding", { PaddingLeft = UDim.new(0, space.s4), PaddingRight = UDim.new(0, space.s4) }),
	})
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = read(function(): boolean
			return true
		end, false),
		Position = read(function(it): UDim2
			return UDim2.fromOffset(it.x / scale, it.y / scale)
		end, UDim2.new()),
		Size = read(function(it): UDim2
			return UDim2.fromOffset(it.half.X * 2 / scale, it.half.Y * 2 / scale)
		end, UDim2.new()),
	}, parts)
end

local function ally(props: Props, index: number)
	local clock, scale = props.clock, props.scale
	return e("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = Tokens.font.etiqueta,
		TextSize = math.max(Tokens.text.tEtiqueta, Tokens.MIN_TEXT_REAL / scale),
		TextColor3 = color.hudEscudo,
		TextStrokeColor3 = color.acero900,
		TextStrokeTransparency = 0.4,
		Visible = clock:map(function()
			return SensorState.allies[index] ~= nil
		end),
		Position = clock:map(function()
			local it = SensorState.allies[index]
			return if it then UDim2.fromOffset(it.x / scale, it.y / scale) else UDim2.new()
		end),
		Text = clock:map(function()
			local it = SensorState.allies[index]
			return if it then `{it.name}\n▼` else ""
		end),
	})
end

local function smudge(props: Props, index: number)
	local clock, scale = props.clock, props.scale
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color.luzCabina,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(SMUDGE.X, SMUDGE.Y),
		Visible = clock:map(function()
			return SensorState.smudges[index] ~= nil
		end),
		BackgroundTransparency = clock:map(function()
			local it = SensorState.smudges[index]
			return if it then 1 - it.strength * 0.7 else 1
		end),
		Position = clock:map(function()
			local it = SensorState.smudges[index]
			return if it then UDim2.fromOffset(it.x / scale, it.y / scale) else UDim2.new()
		end),
		Rotation = clock:map(function()
			local it = SensorState.smudges[index]
			return if it then math.deg(it.turn) else 0
		end),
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
	local children: { [string]: any } = {}
	for index = 1, SensorState.MAX_BOXES do
		children["Box" .. index] = box(props, index)
	end
	for index = 1, SensorState.MAX_ALLIES do
		children["Ally" .. index] = ally(props, index)
	end
	for index = 1, SensorState.MAX_SMUDGES do
		children["Smudge" .. index] = smudge(props, index)
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

return SensorOverlay
