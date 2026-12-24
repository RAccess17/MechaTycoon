--!strict
-- The Frame about to fall, as its cockpit's screen tells it (docs/ui-ux.md, "Integridad crítica";
-- RAccess17, 2026-12-23: the machine warns, the pilot's eyes do not go red). Drawn on the glass behind
-- the cockpit (CockpitScreens.view), so the posts and the monitors stay clean in front of it. Its edges
-- beat in alarm red with scan lines across them: slow, once a second, and never over the middle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	clock: any, -- binding of os.clock()
	height: number, -- of the canvas, for the scan lines
}

local FAINT, STRONG = 0.75, 0.2 -- transparency at the very edge, at rest and at the beat
local SIDES: { [string]: { at: UDim2, size: UDim2, turn: number } } = {
	Left = { at = UDim2.new(), size = UDim2.fromScale(0.19, 1), turn = 0 },
	Right = { at = UDim2.fromScale(0.81, 0), size = UDim2.fromScale(0.19, 1), turn = 180 },
	Top = { at = UDim2.new(), size = UDim2.fromScale(1, 0.26), turn = 90 },
	Bottom = { at = UDim2.fromScale(0, 0.8), size = UDim2.fromScale(1, 0.2), turn = 270 },
}
local LINE_STEP = 9
local LINE_THICK = 3
local LINE_CLEAR = 0.45

local function CriticalGlass(props: Props)
	local children: { [string]: any } = {}
	for name, side in SIDES do
		children[name] = e("Frame", {
			Position = side.at,
			Size = side.size,
			BackgroundColor3 = color.alarma,
			BackgroundTransparency = props.clock:map(function(now: number)
				return FAINT + (STRONG - FAINT) * GameFeel.criticalBeat(now)
			end),
			BorderSizePixel = 0,
		}, {
			Fade = e("UIGradient", { Rotation = side.turn, Transparency = NumberSequence.new(0, 1) }),
		})
	end
	for index = 0, math.floor(props.height / LINE_STEP) do
		children["Line" .. index] = e("Frame", {
			Position = UDim2.fromOffset(0, index * LINE_STEP),
			Size = UDim2.new(1, 0, 0, LINE_THICK),
			BackgroundColor3 = color.cristalAlarma,
			BackgroundTransparency = LINE_CLEAR,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			Fade = e("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.2, 1),
					NumberSequenceKeypoint.new(0.8, 1),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

return CriticalGlass
