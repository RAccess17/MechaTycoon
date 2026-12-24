--!strict
-- One block of a floating meter (Integrity, shield, magazine) with the soft dark edge that keeps it readable
-- over any background. The edge is a frame one pixel bigger behind it, not a UIStroke: a stroke is a draw
-- call of its own, and the meters have eighty blocks (2026-12-24).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement

export type Props = {
	x: number,
	y: number,
	w: number,
	h: number,
	tone: Color3?, -- nil when it is painted (Hooks/usePainter)
	paint: any?, -- the painter's ref for the block
	z: number?,
}

local EDGE = 1

local function Segment(props: Props)
	return e("Frame", {
		Position = UDim2.fromOffset(props.x - EDGE, props.y - EDGE),
		Size = UDim2.fromOffset(props.w + EDGE * 2, props.h + EDGE * 2),
		BackgroundColor3 = Tokens.color.acero900,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		ZIndex = props.z,
	}, {
		Block = e("Frame", {
			ref = props.paint,
			Position = UDim2.fromOffset(EDGE, EDGE),
			Size = UDim2.fromOffset(props.w, props.h),
			BackgroundColor3 = props.tone,
			BorderSizePixel = 0,
		}),
	})
end

return Segment
