--!strict
-- The own shield just broke (docs/ui-ux.md, "Avisos críticos": a border of its color and a sound): the edges of the
-- big screen light up in the shield's blue and go out. Drawn on the glass behind the cockpit
-- (CockpitScreens.view). The shield itself is around the Frame, in the world (ShieldFxController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement

export type Props = {
	clock: any, -- binding of os.clock()
	at: number, -- when it broke
}

local STRONG = 0.45 -- transparency at the very edge as it breaks
local SIDES: { [string]: { at: UDim2, size: UDim2, turn: number } } = {
	Left = { at = UDim2.new(), size = UDim2.fromScale(0.2, 1), turn = 0 },
	Right = { at = UDim2.fromScale(0.8, 0), size = UDim2.fromScale(0.2, 1), turn = 180 },
	Top = { at = UDim2.new(), size = UDim2.fromScale(1, 0.2), turn = 90 },
	Bottom = { at = UDim2.fromScale(0, 0.82), size = UDim2.fromScale(1, 0.18), turn = 270 },
}

local function ShieldGlass(props: Props)
	local children: { [string]: any } = {}
	for name, side in SIDES do
		children[name] = e("Frame", {
			Position = side.at,
			Size = side.size,
			BackgroundColor3 = Tokens.color.hudEscudo,
			BackgroundTransparency = props.clock:map(function(now: number)
				local t = math.clamp((now - props.at) / GameFeel.SHIELD_BREAK_TIME, 0, 1)
				return 1 - (1 - STRONG) * (1 - t) ^ 2
			end),
			BorderSizePixel = 0,
		}, {
			Fade = e("UIGradient", { Rotation = side.turn, Transparency = NumberSequence.new(0, 1) }),
		})
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

return ShieldGlass
