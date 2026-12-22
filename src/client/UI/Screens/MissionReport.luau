--!strict
-- What the finished mission paid (docs/ui-ux.md, "Informe de misión"), in the cockpit's theme: a
-- panel on the left that leaves the arena in view. The primary action deploys again without
-- passing through the base; the time left to choose is the mission panel's countdown. Every number
-- is the server's (LootService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(script.Parent.Parent.Components.Button)
local Crafting = require(ReplicatedStorage.Shared.Logic.Crafting)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MenuState = require(script.Parent.Parent.State.MenuState)
local React = require(ReplicatedStorage.Packages.React)
local Screen = require(script.Parent.Parent.Components.Screen)
local Shortcut = require(script.Parent.Parent.Components.Shortcut)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local space = Tokens.space

export type Props = {
	report: MenuState.Report,
	redeploying: boolean, -- already chosen: waiting for the rest of the squad
	onChoose: (redeploy: boolean) -> (),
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

local function MissionReport(props: Props)
	local report = props.report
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
	local function add(name: string, element: string, properties: { [any]: any })
		order += 1
		properties.LayoutOrder = order
		children[name] = e(element, properties)
	end
	local function line(name: string, tags: string, text: string)
		add(name, "TextLabel", {
			[React.Tag] = tags,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			Text = text,
		})
	end

	line(
		"Header",
		"Tag",
		`INFORME · AMENAZA {string.rep("I", report.threat)} · OLEADAS {report.cleared}/{report.waves}`
	)
	line("Result", "Title", if report.held then "RELÉ ASEGURADO" else "MISIÓN FALLIDA")
	add("Rule", "Frame", { [React.Tag] = "Line", Size = UDim2.new(1, 0, 0, 1) })
	if report.participated then
		line("Credits", "BigNumber", `+{Format.thousands(report.credits)} CRÉD.`)
		if report.bonus > 0 then
			line("Bonus", "Tag", `+{Format.thousands(report.bonus)} CRÉD. · BONO DE PRIMERA MISIÓN`)
		end
		if report.missed > 0 then
			line("Missed", "Tag", `ENTRASTE EN LA OLEADA {report.missed + 1} · SE PAGAN LAS QUE PELEASTE`)
		end
		if report.elite > 0 then
			line("Elite", "Tag", `+{report.elite} ISÓTOPOS · ARMAZÓN HOSTIL`)
		end
		if report.isotopes > report.elite then
			line("Isotopes", "Tag", `+{report.isotopes - report.elite} ISÓTOPOS · PLANO REPETIDO`)
		end
		if report.unlocked then
			line("Unlocked", "Body Good", `AMENAZA {string.rep("I", report.unlocked)} DESBLOQUEADA`)
		end
		local part = if report.blueprint then MechaParts[report.blueprint] else nil
		if part then
			line("Blueprint", "Body Good", `PLANO REGISTRADO: {Format.upper(part.displayName)}`)
			line("Craft", "Tag", `FABRÍCALO EN EL HANGAR · {Format.thousands(Crafting.cost(part))} CRÉD.`)
		elseif report.pityLeft == 1 then
			line("Pity", "Tag", "PLANO GARANTIZADO EN LA PRÓXIMA VICTORIA")
		else
			line("Pity", "Tag", `PLANO GARANTIZADO EN {report.pityLeft} VICTORIAS`)
		end
	else
		line("Absent", "Body Alarm", "PARTICIPACIÓN INSUFICIENTE · SIN BOTÍN")
		line("Why", "Tag", "SOLO COBRA QUIEN DAÑA A LOS ENEMIGOS")
	end
	order += 1
	children.Redeploy = e(Button, {
		theme = "Cockpit" :: "Cockpit",
		order = order,
		text = if props.redeploying then "ESPERANDO AL ESCUADRÓN" else "REDESPLEGAR",
		primary = true,
		disabled = props.redeploying,
		focus = true,
		onAction = function()
			props.onChoose(true)
		end,
		children = if props.redeploying then nil else shortcut("INTRO", Enum.KeyCode.ButtonY, props.input),
	})
	order += 1
	children.Base = e(Button, {
		theme = "Cockpit" :: "Cockpit",
		order = order,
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

return MissionReport
