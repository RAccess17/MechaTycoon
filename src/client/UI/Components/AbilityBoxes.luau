--!strict
-- The Tactical and Shoulder boxes, bottom center above the dash charges (docs/ui-ux.md,
-- "Disposición del monitor"; docs/mockups/hud-cabina.html): only the part's icon, filled from the
-- bottom as it recharges, with a light border when ready, and the key under it. While the Tactical
-- waits out the stabilization the box is hatched in red. A charging cannon's box is solid light.
-- The Core's box comes between them in Phase 3.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Shortcut = require(script.Parent.Shortcut)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color
local space = Tokens.space

export type Box = {
	partId: string,
	ready: number, -- 0 just used to 1 ready
	charging: boolean,
	blocked: boolean,
}

export type Props = {
	tactical: Box,
	shoulder: Box,
	input: Enum.PreferredInput?, -- stories force one
}

local SIZE = space.s48
local LINE = 2
local HATCHES = 6

local function bar(x: number, y: number, w: number, h: number, tone: Color3)
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = tone,
		BorderSizePixel = 0,
	})
end

local function outline(x: number, y: number, w: number, h: number, tone: Color3)
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = 1,
	}, {
		Line = e("UIStroke", {
			Color = tone,
			Thickness = LINE,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			LineJoinMode = Enum.LineJoinMode.Miter,
		}),
	})
end

-- Line icons on a 48 px box, drawn with Frames: an emitter and its growing wave, a pod of tubes, a
-- cannon and its bolt.
local ICONS: { [string]: (tone: Color3) -> { [string]: any } } = {
	tac_repulsor = function(tone)
		return {
			Emitter = bar(13, 24, 6, 10, tone),
			Wave1 = bar(21, 24, LINE, 10, tone),
			Wave2 = bar(28, 24, LINE, 18, tone),
			Wave3 = bar(35, 24, LINE, 26, tone),
		}
	end,
	sh_microrockets = function(tone)
		local icon: { [string]: any } = { Pod = outline(24, 24, 26, 18, tone) }
		for index = 1, 6 do
			local x = 16 + ((index - 1) % 3) * 8
			icon["Tube" .. index] = bar(x, if index <= 3 then 20 else 28, 4, 4, tone)
		end
		return icon
	end,
	sh_pulse_cannon = function(tone)
		return {
			Body = outline(15, 24, 10, 16, tone),
			Barrel = outline(27, 24, 10, 6, tone),
			Bolt = bar(39, 24, 6, 6, tone),
		}
	end,
}

local function box(order: number, props: Box, keyboard: string, pad: Enum.KeyCode, input: Enum.PreferredInput?)
	local ready = props.ready >= 1 and not props.blocked
	local lit = ready or props.charging
	local tone = if props.charging then color.acero900 elseif lit then color.hudDanoReciente else color.hudContorno
	local draw = ICONS[props.partId]
	local hatch: { [string]: any } = {}
	if props.blocked then
		for index = 1, HATCHES do
			hatch["Line" .. index] = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale((index - 0.5) / HATCHES * 1.6 - 0.3, 0.5),
				Size = UDim2.new(0, 3, 1.6, 0),
				Rotation = 45,
				BackgroundColor3 = color.alarma,
				BackgroundTransparency = 0.5,
				BorderSizePixel = 0,
			})
		end
	end
	return e("Frame", {
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromOffset(SIZE, 0),
		BackgroundTransparency = 1,
	}, {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, space.s4),
		}),
		Box = e("CanvasGroup", {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(SIZE, SIZE),
			BackgroundColor3 = if props.charging then color.hudDanoReciente else color.acero900,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
		}, {
			Border = e("UIStroke", {
				Color = if lit then color.luzCabina else color.acero500,
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			Fill = if props.charging
				then nil
				else e("Frame", {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.fromScale(1, math.clamp(props.ready, 0, 1)),
					BackgroundColor3 = color.luzCabina,
					BackgroundTransparency = Tokens.HUD_FILL_TRANSPARENCY,
					BorderSizePixel = 0,
				}),
			Hatch = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, hatch),
			Icon = e(
				"Frame",
				{ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 },
				if draw then draw(tone) else {}
			),
		}),
		Key = e(Shortcut, { order = 2, keyboard = keyboard, pad = pad, input = input }),
	})
end

local function AbilityBoxes(props: Props)
	return e("Frame", {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, {
		-- The key labels are the menus' Shortcut, which takes its look from the theme's sheet.
		Theme = e("StyleLink", { StyleSheet = Themes.sheet("Cockpit") }),
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, space.s12),
		}),
		Tactical = box(1, props.tactical, "Q", Enum.KeyCode.ButtonL2, props.input),
		Shoulder = box(2, props.shoulder, "F", Enum.KeyCode.ButtonL1, props.input),
	})
end

return AbilityBoxes
