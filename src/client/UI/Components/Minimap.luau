--!strict
-- The map around the Frame (docs/ui-ux.md, "AUX-1"), top left: north up, the pilot in the middle with
-- the cone they look through (on the cockpit's first monitor, or flat on the view), the Relay, the repair stations, the squad and the enemies detected. It
-- reads UI/State/SensorState through the clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SensorState = require(script.Parent.Parent.State.SensorState)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	clock: any, -- binding of os.clock()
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

local function dot(clock: any, index: number)
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BorderSizePixel = 0,
		Visible = clock:map(function()
			return SensorState.dots[index] ~= nil
		end),
		Position = clock:map(function()
			local it = SensorState.dots[index]
			return if it then UDim2.fromScale(0.5 + it.x / 2, 0.5 + it.y / 2) else UDim2.new()
		end),
		Size = clock:map(function()
			local it = SensorState.dots[index]
			local size = if it then LOOKS[it.kind].size else 0
			return UDim2.fromOffset(size, size)
		end),
		Rotation = clock:map(function()
			local it = SensorState.dots[index]
			return if it and LOOKS[it.kind].turned then 45 else 0
		end),
		BackgroundColor3 = clock:map(function()
			local it = SensorState.dots[index]
			return if it then LOOKS[it.kind].tone else color.luzCabina
		end),
	})
end

local function Minimap(props: Props)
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
	for name, side in { Left = -1, Right = 1 } :: { [string]: number } do
		-- Each side turns around the middle: a holder twice as long, with its upper half drawn.
		children["Cone" .. name] = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1, CONE * 2),
			BackgroundTransparency = 1,
			Rotation = props.clock:map(function()
				return math.deg(SensorState.heading) + side * CONE_HALF
			end),
		}, {
			Line = e("Frame", {
				Size = UDim2.fromScale(1, 0.5),
				BackgroundColor3 = color.luzCabina,
				BorderSizePixel = 0,
			}),
		})
	end
	for index = 1, SensorState.MAX_DOTS do
		children["Dot" .. index] = dot(props.clock, index)
	end
	return e("Frame", {
		Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundColor3 = color.acero900,
		BackgroundTransparency = if props.bare then 1 else 0.35,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, children)
end

return Minimap
