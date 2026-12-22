--!strict
-- The Reactor Capacity a build uses (docs/ui-ux.md, "BarraSegmentada"): one segment every
-- STEP points up to the limit, what the build uses now and what it would use with the part on
-- view. Over the limit it says so in words, not only in color.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local space = Tokens.space

export type Props = {
	order: number?,
	now: number,
	new: number, -- the same as `now` when nothing would change
	max: number,
}

local STEP = 5
local GAP = 2

local function ReactorMeter(props: Props)
	local over = props.new > props.max
	local count = math.ceil(props.max / STEP)
	local segments: { [string]: any } = {}
	for index = 1, count do
		local floor = (index - 1) * STEP
		-- Lit for what stays, bright for what the part adds, dim for what it would free.
		local tag = "HoldTrack"
		if floor < math.min(props.now, props.new) then
			tag = if over then "MeterAlarm" else "Meter"
		elseif floor < props.new then
			tag = if over then "MeterAlarm" else "MeterNew"
		elseif floor < props.now then
			tag = "Line"
		end
		segments["Segment" .. index] = e("Frame", {
			[React.Tag] = tag,
			Position = UDim2.fromScale((index - 1) / count, 0),
			Size = UDim2.new(1 / count, -GAP, 1, 0),
		})
	end
	return e("Frame", {
		[React.Tag] = "Clear",
		LayoutOrder = props.order,
		Size = UDim2.new(1, 0, 0, space.s32),
	}, {
		Name = e("TextLabel", {
			[React.Tag] = "Tag",
			Size = UDim2.new(0.6, 0, 0, space.s16),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = if over then "REACTOR · EXCEDE EL LÍMITE" else "REACTOR",
		}),
		Value = e("TextLabel", {
			[React.Tag] = if over then "Number Alarm" else "Number",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.4, 0, 0, space.s16),
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = `{props.new}/{props.max}`,
		}),
		Bar = e("Frame", {
			[React.Tag] = "Clear",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, space.s8),
		}, segments),
	})
end

return ReactorMeter
