--!strict
-- The Micro-rockets' lock on the HUD (docs/ui-ux.md, "Confianza" and "Caja delimitadora"): corner
-- brackets around the target that close in as the lock fills, and the real progress from 0,00 to
-- 1,00 under them. Locked, they turn solid and brighter: a salvo now is guided. With the aim off the
-- target, a full lock closes around the crosshair instead, with the seconds it has left: it never
-- shows where a rival behind cover is (docs/pve-pvp.md).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color
local space = Tokens.space

export type Props = {
	clock: any, -- binding of os.clock() (Hooks/useClock)
	scale: number, -- the HUD's UIScale: real pixels per HUD pixel
	progress: number, -- 0 to 1
	kept: number, -- seconds left with the aim off the target; 0 while it is on it
	-- Where the target is on the HUD and half the side of its box, in HUD pixels; nil out of view.
	at: () -> (Vector2?, number),
}

local CORNER = space.s12
local LINE = 2
local OPEN = 1.6 -- times the box, with the lock just started
local MIN_HALF = space.s16

local function LockMark(props: Props)
	local locked = props.progress >= 1
	local tone = if locked then color.hudDanoReciente else color.luzCabina
	local line = if locked then LINE + 1 else LINE
	local spread = OPEN + (1 - OPEN) * props.progress
	local corners: { [string]: any } = {}
	local strokes: { [string]: UDim2 } =
		{ Across = UDim2.fromOffset(CORNER, line), Down = UDim2.fromOffset(line, CORNER) }
	for index, corner in { Vector2.zero, Vector2.xAxis, Vector2.yAxis, Vector2.one } do
		for name, size in strokes do
			corners[name .. index] = e("Frame", {
				AnchorPoint = corner,
				Position = UDim2.fromScale(corner.X, corner.Y),
				Size = size,
				BackgroundColor3 = tone,
				BorderSizePixel = 0,
			})
		end
	end
	local textSize = math.max(Tokens.text.tEtiqueta, Tokens.MIN_TEXT_REAL / props.scale)
	corners.Progress = e("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, space.s4),
		Size = UDim2.fromOffset(space.s48, textSize),
		BackgroundTransparency = 1,
		FontFace = Tokens.font.mono,
		TextSize = textSize,
		TextColor3 = tone,
		TextStrokeColor3 = color.acero900,
		TextStrokeTransparency = 0.4,
		-- Spanish decimal comma.
		Text = if props.kept > 0
			then (string.gsub(string.format("%.1f S", props.kept), "%.", ","))
			else (string.gsub(string.format("%.2f", props.progress), "%.", ",")),
	})
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = props.clock:map(function()
			local at = props.at()
			return if at then UDim2.fromOffset(at.X, at.Y) else UDim2.fromScale(-1, -1)
		end),
		Size = props.clock:map(function()
			local _, half = props.at()
			local side = math.max(half, MIN_HALF) * 2 * spread
			return UDim2.fromOffset(side, side)
		end),
	}, corners)
end

return LockMark
