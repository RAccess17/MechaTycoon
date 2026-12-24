--!strict
-- The lit glass of a cockpit monitor (docs/ui-ux.md, "Interior de la cabina y marcador"): its glow,
-- brighter in the middle, the scan lines and, between them, what it shows. Drawn in a SurfaceGui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CockpitShock = require(ReplicatedStorage.Shared.Logic.CockpitShock)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local ScreenStatic = require(script.Parent.ScreenStatic)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	cold: boolean, -- blue light, Kestrel's
	height: number, -- of the canvas, for the scan lines
	clock: any?, -- binding of os.clock(), for the static of a heavy blow
	shock: CockpitShock.State?,
	critical: boolean?, -- the hull is: the glass beats in red
	children: any?,
}

local LINE_STEP = 4
local LINE_CLEAR = 0.8
local BANDS = 9 -- of static
local SLIP = 14 -- pixels the picture slips aside at the strongest blow

-- The scan lines, which never change: drawn once, whatever the monitor shows.
local Lines: any = React.memo(function(props: { height: number }): any
	local lines: { [string]: any } = {}
	for index = 0, math.floor(props.height / LINE_STEP) do
		lines["Line" .. index] = e("Frame", {
			Position = UDim2.fromOffset(0, index * LINE_STEP),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = color.cristalSombra,
			BackgroundTransparency = LINE_CLEAR,
			BorderSizePixel = 0,
		})
	end
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, lines)
end :: any)

local function ScreenGlass(props: Props)
	local shock = props.shock
	local ground = if props.cold then color.cristalFrio else color.cristalCalido
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = if props.clock and props.critical
			then props.clock:map(function(now: number)
				return ground:Lerp(color.cristalAlarma, GameFeel.criticalBeat(now))
			end)
			else ground,
		BorderSizePixel = 0,
	}, {
		Shade = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = color.cristalSombra,
			BorderSizePixel = 0,
		}, {
			Fade = e("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(0.5, 0.7),
					NumberSequenceKeypoint.new(1, 0.35),
				}),
			}),
		}),
		Content = e("Frame", {
			Position = if props.clock and shock
				then props.clock:map(function(now: number)
					local level = CockpitShock.level(shock, now)
					return UDim2.fromOffset(math.sin(now * 90) * SLIP * level, 0)
				end)
				else nil,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, props.children),
		Lines = e(Lines, { height = props.height }),
		Static = if props.clock and shock then e(ScreenStatic, { shock = shock, bands = BANDS, fine = true }) else nil,
	})
end

return ScreenGlass
