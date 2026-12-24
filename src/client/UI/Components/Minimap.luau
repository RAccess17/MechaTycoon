--!strict
-- The map around the Frame (docs/ui-ux.md, "AUX-1"), top left: north up, the pilot in the middle with
-- the cone they look through (on the cockpit's first monitor, or flat on the view), the Relay, the repair stations, the squad and the enemies detected. It
-- reads UI/State/SensorState on every frame (Hooks/usePainter).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SensorState = require(script.Parent.Parent.State.SensorState)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local usePainter = require(script.Parent.Parent.Hooks.usePainter)

local e = React.createElement
local color = Tokens.color

export type Props = {
	bare: boolean?, -- on a monitor's glass: no ground nor border of its own
}

local SIZE = 176
local CONE = 46 -- how far each side of the cone reaches
local CONE_HALF = 40 -- degrees

local LOOKS: { [string]: { tone: Color3, size: number, turned: boolean } } = {
	Enemy = { tone = color.alarma, size = 5, turned = false },
	Elite = { tone = color.alarma, size = 9, turned = true },
	Ally = { tone = color.hudEscudo, size = 8, turned = false },
	Relay = { tone = color.luzCabina, size = 12, turned = true },
	Station = { tone = color.estable, size = 8, turned = false },
}

-- Written on the dots and the cone themselves as the sensors see.
local DOTS: { string } = {}
for index = 1, SensorState.MAX_DOTS do
	DOTS[index] = "Dot" .. index
end

local function paint(set: usePainter.Set)
	for index, name in DOTS do
		local it = SensorState.dots[index]
		set(name, "Visible", it ~= nil)
		if it then
			local look = LOOKS[it.kind]
			set(name, "Position", UDim2.fromScale(0.5 + it.x / 2, 0.5 + it.y / 2))
			set(name, "Size", UDim2.fromOffset(look.size, look.size))
			set(name, "Rotation", if look.turned then 45 else 0)
			set(name, "BackgroundColor3", look.tone)
		end
	end
	-- In half degrees: finer than its thin lines show.
	local heading = math.round(math.deg(SensorState.heading) * 2) / 2
	set("ConeLeft", "Rotation", heading - CONE_HALF)
	set("ConeRight", "Rotation", heading + CONE_HALF)
end

local function Minimap(props: Props)
	local ref = usePainter(paint)
	local children: { [string]: any } = {
		Stroke = if props.bare then nil else e("UIStroke", { Color = color.luzCabinaTenue, Thickness = 1 }),
		North = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(2, 8),
			BackgroundColor3 = color.luzCabina,
			BorderSizePixel = 0,
		}),
		Own = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(6, 6),
			BackgroundColor3 = color.hudDanoReciente,
			BorderSizePixel = 0,
		}),
	}
	for _, name in { "ConeLeft", "ConeRight" } do
		-- Each side turns around the middle: a holder twice as long, with its upper half drawn.
		children[name] = e("Frame", {
			ref = ref(name),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1, CONE * 2),
			BackgroundTransparency = 1,
		}, {
			Line = e("Frame", {
				Size = UDim2.fromScale(1, 0.5),
				BackgroundColor3 = color.luzCabina,
				BorderSizePixel = 0,
			}),
		})
	end
	for _, name in DOTS do
		children[name] = e("Frame", {
			ref = ref(name),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			Visible = false,
		})
	end
	return e("Frame", {
		Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundColor3 = color.acero900,
		BackgroundTransparency = if props.bare then 1 else 0.35,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, children)
end

-- It moves by itself: the HUD redrawing around it does not touch it.
return React.memo(Minimap :: any) :: any
