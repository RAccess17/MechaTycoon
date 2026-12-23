--!strict
-- The mission cards at the deploy pad (docs/ui-ux.md, "Despliegue"), in the base's theme: a strip
-- along the bottom that leaves the pad in view. One card for each threat level: what comes, what it
-- pays and which blueprints it can drop. With a squad open or a mission running, theirs is the one
-- to join. The server decides (MissionService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(script.Parent.Parent.Components.Button)
local Economy = require(ReplicatedStorage.Shared.Data.Economy)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MissionStatus = require(script.Parent.Parent.State.MissionStatus)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)
local React = require(ReplicatedStorage.Packages.React)
local Screen = require(script.Parent.Parent.Components.Screen)
local Shortcut = require(script.Parent.Parent.Components.Shortcut)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local space = Tokens.space

export type Props = {
	unlocked: number, -- the highest threat this Operator may open
	selected: number,
	first: boolean, -- their first mission: the short one
	blueprints: { [string]: true }, -- already theirs
	current: MissionStatus.Current, -- the server's one mission
	onSelect: (threat: number) -> (),
	onDeploy: () -> (),
	onClose: () -> (),
	input: Enum.PreferredInput?, -- stories force one
}

local CARD = 236
local MAX_LINES = 4

local ENEMIES: { string } = {
	"DRONES · TORRETAS · ARMAZÓN HOSTIL",
	"MÁS NUMEROSOS · MÁS BLINDAJE",
	"REACCIÓN MÍNIMA · MÁS DAÑO",
	"ENJAMBRES · BLINDAJE EXTREMO",
}

local function text(order: number, tags: string, content: string)
	return e("TextLabel", {
		[React.Tag] = tags,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = content,
	})
end

-- The names of the parts whose blueprints drop at `threat`, those still missing first.
type Drop = { name: string, mine: boolean }
local function drops(threat: number, owned: { [string]: true }): { Drop }
	local found: { Drop } = {}
	for partId, part in MechaParts do
		if Economy.THREAT[part.rarity] == threat then
			table.insert(found, { name = Format.upper(part.displayName), mine = owned[partId] == true })
		end
	end
	table.sort(found, function(a: Drop, b: Drop): boolean
		if a.mine ~= b.mine then
			return b.mine
		end
		return a.name < b.name
	end)
	return found
end

local function card(props: Props, threat: number, open: boolean)
	local locked = threat > props.unlocked and not open
	local waves = if props.first and threat == 1 and not open then Missions.FIRST_WAVES else #Missions.WAVES
	local pays = Economy.MISSION_BASE + Economy.MISSION_PER_WAVE * waves
	pays *= Economy.THREAT_PAY[threat]
	local rows: { [string]: any } = {
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, space.s12),
			PaddingBottom = UDim.new(0, space.s12),
			PaddingLeft = UDim.new(0, space.s16),
			PaddingRight = UDim.new(0, space.s16),
		}),
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, space.s4),
		}),
		Name = text(1, "Title", `AMENAZA {Format.roman(threat)}`),
		Enemies = text(2, "Tag", ENEMIES[threat]),
		Pays = text(3, "Number", `{Format.thousands(pays)} CRÉD.`),
		Waves = text(
			4,
			"Tag",
			if #drops(threat, props.blueprints) > 0
				then `{waves} OLEADAS · PLANOS POSIBLES`
				else `{waves} OLEADAS · CUALQUIER PLANO`
		),
	}
	if locked then
		rows.Locked = text(5, "Body Alarm", `BLOQUEADA · GANA EN LA {Format.roman(threat - 1)}`)
	end
	for index, drop in drops(threat, props.blueprints) do
		if index <= MAX_LINES then
			rows["Drop" .. index] = text(
				5 + index,
				if drop.mine then "Tag" else "Body",
				drop.name .. (if drop.mine then " · TUYO" else "")
			)
		end
	end
	local joining = props.current.state ~= "Idle"
	local chosen = if joining then open else threat == props.selected
	return e("TextButton", {
		[React.Tag] = if chosen then "Button Chosen" else "Button",
		LayoutOrder = threat,
		Size = UDim2.new(0, CARD, 1, 0),
		Text = "",
		Active = not (locked or joining),
		Selectable = not (locked or joining),
		[React.Event.Activated] = if locked or joining
			then nil
			else function()
				props.onSelect(threat)
			end,
	}, rows)
end

local function header(current: MissionStatus.Current): string
	local squad = `ESCUADRÓN {current.members}/{Missions.SQUAD_SIZE}`
	if current.state == "Gathering" then
		return `{squad} · SALE EN SEGUNDOS`
	elseif current.state == "Running" then
		return `MISIÓN EN CURSO · {squad} · OLEADA {current.wave}/{current.waves}`
	elseif current.state == "Ended" then
		return "MISIÓN TERMINANDO"
	end
	return "ELIGE LA AMENAZA · HASTA 4 OPERADORES"
end

local function action(current: MissionStatus.Current): string
	if current.state == "Idle" then
		return "DESPLEGAR"
	elseif current.state == "Gathering" and current.members < Missions.SQUAD_SIZE then
		return "UNIRSE"
	elseif current.state == "Running" and current.members < Missions.SQUAD_SIZE and current.wave < current.waves then
		return "UNIRSE ENTRE OLEADAS"
	end
	return "ESPERAR LA SIGUIENTE"
end

local function Deploy(props: Props)
	local current = props.current
	local cards: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, space.s12),
		}),
	}
	for threat = 1, Economy.MAX_THREAT do
		cards["Threat" .. threat] = card(props, threat, current.state ~= "Idle" and current.threat == threat)
	end
	local width = CARD * Economy.MAX_THREAT + space.s12 * (Economy.MAX_THREAT - 1)
	return e(Screen, {
		theme = "Base" :: "Base",
		render = function()
			return e("Frame", {
				[React.Tag] = "Panel",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -space.s24),
				Size = UDim2.fromOffset(width + space.s16 * 2, 356),
			}, {
				Padding = e("UIPadding", {
					PaddingTop = UDim.new(0, space.s12),
					PaddingBottom = UDim.new(0, space.s16),
					PaddingLeft = UDim.new(0, space.s16),
					PaddingRight = UDim.new(0, space.s16),
				}),
				Title = e("TextLabel", {
					[React.Tag] = "Title",
					Size = UDim2.new(0.5, 0, 0, space.s24),
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = "DEFENSA DEL RELÉ",
				}),
				Status = e("TextLabel", {
					[React.Tag] = "Tag",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.new(0.5, 0, 0, space.s24),
					TextXAlignment = Enum.TextXAlignment.Right,
					Text = header(current),
				}),
				Cards = e("Frame", {
					[React.Tag] = "Clear",
					Position = UDim2.fromOffset(0, space.s32),
					Size = UDim2.new(1, 0, 1, -space.s32 - space.s48 - space.s24),
				}, cards),
				Actions = e("Frame", {
					[React.Tag] = "Clear",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, space.s48 + space.s12),
				}, {
					Layout = e("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, space.s12),
					}),
					Go = e(Button, {
						theme = "Base" :: "Base",
						order = 1,
						text = action(current),
						primary = true,
						focus = true,
						size = UDim2.new(0, CARD * 3 + space.s12 * 2, 1, 0),
						onAction = props.onDeploy,
						children = e("Frame", {
							[React.Tag] = "Clear",
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -space.s16, 0.5, 0),
							AutomaticSize = Enum.AutomaticSize.XY,
						}, {
							Key = e(Shortcut, { keyboard = "INTRO", pad = Enum.KeyCode.ButtonY, input = props.input }),
						}),
					}),
					Close = e(Button, {
						theme = "Base" :: "Base",
						order = 2,
						text = "CERRAR",
						size = UDim2.new(0, CARD, 1, 0),
						onAction = props.onClose,
					}),
				}),
			})
		end,
	})
end

return Deploy
