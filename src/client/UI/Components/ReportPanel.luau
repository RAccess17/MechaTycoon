--!strict
-- What the reports of a mission and of an arena match share (docs/ui-ux.md, "Informe de misión"), in the
-- cockpit's theme: a panel on the left that leaves the arena in view, with how it went, what it paid, the
-- level, and the two ways on: again, without passing through the base, or back. Every number is the server's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(script.Parent.Button)
local Crafting = require(ReplicatedStorage.Shared.Logic.Crafting)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local LevelMeter = require(script.Parent.LevelMeter)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local React = require(ReplicatedStorage.Packages.React)
local Screen = require(script.Parent.Screen)
local Shortcut = require(script.Parent.Shortcut)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local space = Tokens.space

export type Line = { tags: string, text: string, value: string? } -- `value` goes at the right end

-- What the activity paid, alike for both.
export type Pay = {
	participated: boolean,
	credits: number,
	bonus: number, -- the first activity's top up
	isotopes: number, -- in all
	leveled: number, -- of them, from levels with no blueprint to give
	xp: number,
	totalXp: number,
	blueprints: { string }, -- part ids, opened by the levels passed
}

export type Props = {
	header: string,
	title: string,
	pay: Pay,
	body: { Line }, -- how it went
	extra: { Line }, -- more of what it paid
	why: string, -- how to be paid, for whoever was not
	again: string,
	waiting: string, -- instead of `again`, once chosen
	chosen: boolean,
	onChoose: (again: boolean) -> (),
	input: Enum.PreferredInput?, -- stories force one
}

local WIDTH = 400

local function shortcut(key: string, pad: Enum.KeyCode, input: Enum.PreferredInput?)
	return e("Frame", {
		[React.Tag] = "Clear",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -space.s16, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
	}, { Key = e(Shortcut, { keyboard = key, pad = pad, input = input }) })
end

local function ReportPanel(props: Props)
	local pay = props.pay
	local children: { [string]: any } = {
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, space.s16),
			PaddingBottom = UDim.new(0, space.s16),
			PaddingLeft = UDim.new(0, space.s24),
			PaddingRight = UDim.new(0, space.s24),
		}),
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, space.s8),
		}),
	}
	local order = 0
	local function add(element: any, properties: { [any]: any }, inside: any?)
		order += 1
		properties[if type(element) == "string" then "LayoutOrder" else "order"] = order
		if inside then
			properties.children = inside -- a nil given to createElement would clear a Button's own
		end
		children["Row" .. order] = e(element, properties)
	end
	local function line(tags: string, text: string, value: string?)
		add("TextLabel", {
			[React.Tag] = tags,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			Text = text,
		}, value and {
			Value = e("TextLabel", {
				[React.Tag] = tags,
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Right,
				Text = value,
			}),
		})
	end
	local function rule()
		add("Frame", { [React.Tag] = "Line", Size = UDim2.new(1, 0, 0, 1) })
	end

	line("Tag", props.header)
	line("Title", props.title)
	rule()
	for _, each in props.body do
		line(each.tags, each.text, each.value)
	end
	if #props.body > 0 then
		rule()
	end
	if pay.participated then
		line("BigNumber", `+{Format.thousands(pay.credits)} CRÉD.`)
		if pay.bonus > 0 then
			line("Tag", `+{Format.thousands(pay.bonus)} CRÉD. · BONO DE PRIMER DESPLIEGUE`)
		end
		for _, each in props.extra do
			line(each.tags, each.text, each.value)
		end
		if pay.leveled > 0 then
			line("Tag", `+{pay.leveled} ISÓTOPOS · SUBIDA DE NIVEL`)
		end
		line("Number", `+{Format.thousands(pay.xp)} EXP.`)
		add(LevelMeter, { xp = pay.totalXp, gained = pay.xp })
		for _, id in pay.blueprints do
			local part = MechaParts[id]
			if part then
				line("Body Good", `PLANO REGISTRADO: {Format.upper(part.displayName)}`)
				line("Tag", `FABRÍCALO EN EL HANGAR · {Format.thousands(Crafting.cost(part))} CRÉD.`)
			end
		end
	else
		line("Body Alarm", "PARTICIPACIÓN INSUFICIENTE · SIN BOTÍN")
		line("Tag", props.why)
	end
	add(Button, {
		theme = "Cockpit",
		text = if props.chosen then props.waiting else props.again,
		primary = true,
		disabled = props.chosen,
		focus = true,
		onAction = function()
			props.onChoose(true)
		end,
		children = if props.chosen then nil else shortcut("INTRO", Enum.KeyCode.ButtonY, props.input),
	})
	add(Button, {
		theme = "Cockpit",
		text = "VOLVER A LA BASE",
		onAction = function()
			props.onChoose(false)
		end,
		children = shortcut("RETROCESO", Enum.KeyCode.ButtonB, props.input),
	})

	return e(Screen, {
		theme = "Cockpit" :: "Cockpit",
		render = function(_: Vector2, top: number)
			return e("Frame", {
				[React.Tag] = "Panel",
				Position = UDim2.fromOffset(space.s48, top + space.s16),
				Size = UDim2.fromOffset(WIDTH, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, children)
		end,
	})
end

return ReportPanel
