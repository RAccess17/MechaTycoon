--!strict
-- Dash charges, bottom center of the cockpit HUD (docs/ui-ux.md, "Disposición del monitor"):
-- only the segments, 1 to 3 by the legs, with no box or text. A full charge is lit; an empty
-- one is an outline, and the next to come back fills from the left as it recharges.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	charges: number,
	max: number,
	recharge: number, -- seconds toward the next charge
	rechargeTime: number,
}

local SEGMENT_WIDTH = Tokens.space.s32
local SEGMENT_HEIGHT = Tokens.space.s12
local GAP = Tokens.space.s4

local function DashCharges(props: Props)
	local children: { [string]: any } = {}
	for i = 1, props.max do
		local full = i <= props.charges
		local inner: { [string]: any } = {}
		if not full then
			inner.Outline = e("UIStroke", {
				Color = color.luzCabinaTenue,
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			})
			if i == props.charges + 1 and props.rechargeTime > 0 then
				inner.Progress = e("Frame", {
					Size = UDim2.fromOffset(
						math.floor(SEGMENT_WIDTH * math.clamp(props.recharge / props.rechargeTime, 0, 1) + 0.5),
						SEGMENT_HEIGHT
					),
					BackgroundColor3 = color.luzCabinaTenue,
					BorderSizePixel = 0,
				})
			end
		else
			inner.Shadow = e("UIStroke", { Color = color.acero900, Transparency = 0.5, Thickness = 1 })
		end
		children["Charge" .. i] = e("Frame", {
			Position = UDim2.fromOffset((i - 1) * (SEGMENT_WIDTH + GAP), 0),
			Size = UDim2.fromOffset(SEGMENT_WIDTH, SEGMENT_HEIGHT),
			BackgroundColor3 = color.luzCabina,
			BackgroundTransparency = if full then 0 else 1,
			BorderSizePixel = 0,
		}, inner)
	end
	return e("Frame", {
		Size = UDim2.fromOffset(math.max(props.max, 1) * (SEGMENT_WIDTH + GAP) - GAP, SEGMENT_HEIGHT),
		BackgroundTransparency = 1,
	}, children)
end

return DashCharges
