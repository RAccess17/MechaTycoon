--!strict
-- The main screen's picture darkening toward its left, right and top edges, under the rest of the HUD:
-- with the cockpit's thin frame, what makes the view read as a screen (docs/direccion-arte.md, "Cabina
-- en primera persona"). The bottom stays clear: there the screen goes on.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement

local CLEAREST = 0.5 -- at the very edge
local SIDES: { [string]: { at: UDim2, size: UDim2, turn: number } } = {
	Left = { at = UDim2.new(), size = UDim2.fromScale(0.12, 1), turn = 0 },
	Right = { at = UDim2.fromScale(0.88, 0), size = UDim2.fromScale(0.12, 1), turn = 180 },
	Top = { at = UDim2.new(), size = UDim2.fromScale(1, 0.18), turn = 90 },
}

local function ScreenShade()
	local children: { [string]: any } = {}
	for name, side in SIDES do
		children[name] = e("Frame", {
			Position = side.at,
			Size = side.size,
			BackgroundColor3 = Tokens.color.cristalSombra,
			BorderSizePixel = 0,
		}, {
			Fade = e("UIGradient", { Rotation = side.turn, Transparency = NumberSequence.new(CLEAREST, 1) }),
		})
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 0 }, children)
end

-- It moves by the clock alone: the HUD redrawing around it does not touch it.
return React.memo(ScreenShade :: any) :: any
