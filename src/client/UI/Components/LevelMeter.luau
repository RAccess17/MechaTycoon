--!strict
-- The Operator's level (Logic/Levels): the number, the experience into it as a segmented bar, the part gained
-- just now brighter, and what the next one opens. In the theme of whoever holds it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local LevelData = require(ReplicatedStorage.Shared.Data.Levels)
local Levels = require(ReplicatedStorage.Shared.Logic.Levels)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local space = Tokens.space

export type Props = {
	xp: number, -- in all
	gained: number?, -- of it, just now
	width: number?, -- by default, its parent's
	order: number?,
}

local SEGMENTS = 20
local GAP = 2

-- What level `level` gives.
local function opens(level: number): string
	local listed = LevelData.LIST[level]
	local part = listed and MechaParts[listed.blueprint]
	return if part then Format.upper(part.displayName) else `{LevelData.ISOTOPES} ISÓTOPOS`
end

local function LevelMeter(props: Props)
	local now = Levels.progress(props.xp)
	local lit = math.floor(now.into / now.span * SEGMENTS)
	local before = math.floor(math.max(now.into - (props.gained or 0), 0) / now.span * SEGMENTS)
	local segments: { [string]: any } = {}
	for index = 1, SEGMENTS do
		segments["Segment" .. index] = e("Frame", {
			[React.Tag] = if index <= before then "Meter" elseif index <= lit then "MeterNew" else "MeterEmpty",
			Position = UDim2.fromScale((index - 1) / SEGMENTS, 0),
			Size = UDim2.new(1 / SEGMENTS, -GAP, 1, 0),
		})
	end
	return e("Frame", {
		[React.Tag] = "Clear",
		LayoutOrder = props.order,
		Size = if props.width then UDim2.fromOffset(props.width, 0) else UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, space.s4) }),
		Head = e("Frame", {
			[React.Tag] = "Clear",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, space.s24),
		}, {
			Level = e("TextLabel", {
				[React.Tag] = "Number",
				Size = UDim2.fromScale(0.5, 1),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Bottom,
				Text = `NIVEL {now.level}`,
			}),
			Count = e("TextLabel", {
				[React.Tag] = "Tag",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.fromScale(0.5, 1),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextYAlignment = Enum.TextYAlignment.Bottom,
				Text = `{Format.thousands(now.into)}/{Format.thousands(now.span)} EXP.`,
			}),
		}),
		Bar = e("Frame", {
			[React.Tag] = "Clear",
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, space.s8),
		}, segments),
		Next = e("TextLabel", {
			[React.Tag] = "Tag",
			LayoutOrder = 3,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			Text = `NIVEL {now.level + 1}: {opens(now.level + 1)}`,
		}),
	})
end

return LevelMeter
