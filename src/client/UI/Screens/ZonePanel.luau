--!strict
-- The panel of a zone outside the missions (ZoneService), in the cockpit's theme on the left, so the
-- fight stays in view: the way back to the base and, in the development room, its bots and
-- debugging aids. The server decides everything but the two aids drawn on this screen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotBrain = require(ReplicatedStorage.Shared.Logic.BotBrain)
local Bots = require(ReplicatedStorage.Shared.Data.Bots)
local Button = require(script.Parent.Parent.Components.Button)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local React = require(ReplicatedStorage.Packages.React)
local Screen = require(script.Parent.Parent.Components.Screen)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local ZoneState = require(script.Parent.Parent.State.ZoneState)

local e = React.createElement
local space = Tokens.space

export type Aid = "invulnerable" | "noCooldown" | "botsInvulnerable" | "boxes" | "log"

export type Props = {
	title: string,
	-- The development room's; nil in a zone without bots.
	room: ZoneState.Room?,
	chassis: string,
	weapon: string,
	shoulder: string,
	system: string, -- empty for none
	boxes: boolean,
	log: boolean,
	onChassis: (partId: string) -> (),
	onWeapon: (partId: string) -> (),
	onShoulder: (partId: string) -> (),
	onSystem: (partId: string) -> (),
	onAddBot: () -> (),
	onClearBots: () -> (),
	onMode: (mode: BotBrain.Mode) -> (),
	onEquip: () -> (),
	onAid: (aid: Aid, on: boolean) -> (),
	onLeave: () -> (),
	onClose: () -> (),
}

local WIDTH = 420
local ROW = 60 -- 48 real pixels at the smallest scale
local MODES: { [string]: string } = {
	Still = "QUIETO",
	Strafe = "LADO A LADO",
	Shoot = "QUIETO Y DISPARA",
	Guard = "USA EL TÁCTICO",
	Brawl = "GOLPEA",
	Fight = "COMBATE",
}

local function heading(order: number, text: string)
	return e("TextLabel", {
		[React.Tag] = "Tag",
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, space.s24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Text = text,
	})
end

type Choice = { id: string, text: string, chosen: boolean, onAction: () -> (), primary: boolean?, disabled: boolean? }

-- Buttons two to a row.
local function grid(order: number, choices: { Choice })
	local cells: { [string]: any } = {
		Layout = e("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			CellSize = UDim2.new(0.5, -space.s4, 0, ROW),
			CellPadding = UDim2.fromOffset(space.s8, space.s8),
		}),
	}
	for index, choice in choices do
		cells[choice.id] = e(Button, {
			theme = "Cockpit" :: "Cockpit",
			order = index,
			text = choice.text,
			chosen = choice.chosen,
			primary = choice.primary,
			disabled = choice.disabled,
			focus = order == 1 and index == 1,
			onAction = choice.onAction,
		})
	end
	return e("Frame", {
		[React.Tag] = "Clear",
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, cells)
end

-- The parts of a slot that have a model, to choose one.
local function parts(slot: string, chosen: string, choose: (string) -> ()): { Choice }
	local ids: { string } = {}
	for partId, part in MechaParts do
		if part.slot == slot then
			table.insert(ids, partId)
		end
	end
	table.sort(ids)
	local choices: { Choice } = {}
	for _, partId in ids do
		table.insert(choices, {
			id = partId,
			text = Format.upper(MechaParts[partId].displayName),
			chosen = partId == chosen,
			onAction = function()
				choose(partId)
			end,
		})
	end
	return choices
end

local function roomRows(props: Props, room: ZoneState.Room): { [string]: any }
	local modes: { Choice } = {}
	for _, mode in BotBrain.MODES do
		table.insert(modes, {
			id = mode,
			text = MODES[mode],
			chosen = room.mode == mode,
			onAction = function()
				props.onMode(mode)
			end,
		})
	end
	local function aid(id: Aid, text: string, on: boolean): Choice
		return {
			id = id,
			text = text,
			chosen = on,
			onAction = function()
				props.onAid(id, not on)
			end,
		}
	end
	return {
		BotsHeading = heading(2, `BOTS {room.bots}/{Bots.MAX}`),
		Bots = grid(3, {
			{
				id = "Add",
				text = "AÑADIR BOT",
				chosen = false,
				primary = true,
				disabled = room.bots >= Bots.MAX,
				onAction = props.onAddBot,
			},
			{
				id = "Clear",
				text = "QUITAR TODOS",
				chosen = false,
				disabled = room.bots == 0,
				onAction = props.onClearBots,
			},
		}),
		ModeHeading = heading(4, "QUÉ HACEN"),
		Mode = grid(5, modes),
		PartsHeading = heading(6, "ARMAZÓN"),
		Chassis = grid(7, parts("Chassis", props.chassis, props.onChassis)),
		Weapon = grid(8, parts("Weapon", props.weapon, props.onWeapon)),
		Shoulder = grid(9, parts("Shoulder", props.shoulder, props.onShoulder)),
		-- A second press on the chosen one leaves the slot empty.
		System = grid(
			10,
			parts("System", props.system, function(partId: string)
				props.onSystem(if partId == props.system then "" else partId)
			end)
		),
		Equip = e(Button, {
			theme = "Cockpit" :: "Cockpit",
			order = 11,
			text = "USARLO EN MI ARMAZÓN",
			onAction = props.onEquip,
		}),
		AidsHeading = heading(12, "DEPURACIÓN"),
		Aids = grid(13, {
			aid("invulnerable", "SOY INVULNERABLE", room.invulnerable),
			aid("botsInvulnerable", "BOTS INVULNERABLES", room.botsInvulnerable),
			aid("noCooldown", "SIN RECARGAS", room.noCooldown),
			aid("boxes", "VER CAJAS DE IMPACTO", props.boxes),
			aid("log", "REGISTRO DE DAÑO", props.log),
		}),
	}
end

local function ZonePanel(props: Props)
	return e(Screen, {
		theme = "Cockpit" :: "Cockpit",
		render = function(size: Vector2, top: number)
			local rows: { [string]: any } = if props.room then roomRows(props, props.room) else {}
			rows.Layout = e("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, space.s8),
			})
			rows.Edge = e("UIPadding", {
				-- Room for the outline of the chosen buttons.
				PaddingTop = UDim.new(0, 2),
				PaddingBottom = UDim.new(0, 2),
				PaddingLeft = UDim.new(0, 2),
				PaddingRight = UDim.new(0, space.s8),
			})
			rows.Exit = grid(1, {
				{ id = "Leave", text = "VOLVER A LA BASE", chosen = false, onAction = props.onLeave },
				{ id = "Close", text = "CERRAR", chosen = false, onAction = props.onClose },
			})
			local height = if props.room then size.Y - top - space.s16 * 2 else ROW * 2 + space.s16 * 3
			return e("Frame", {
				[React.Tag] = "Panel",
				Position = UDim2.fromOffset(space.s48, top + space.s16),
				Size = UDim2.fromOffset(math.min(WIDTH, size.X - space.s48 * 2), height),
			}, {
				Padding = e("UIPadding", {
					PaddingTop = UDim.new(0, space.s16),
					PaddingBottom = UDim.new(0, space.s16),
					PaddingLeft = UDim.new(0, space.s16),
					PaddingRight = UDim.new(0, space.s16),
				}),
				Title = e("TextLabel", {
					[React.Tag] = "Title",
					Size = UDim2.new(1, 0, 0, space.s32),
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = props.title,
				}),
				Body = e("ScrollingFrame", {
					Position = UDim2.fromOffset(0, space.s48),
					Size = UDim2.new(1, 0, 1, -space.s48),
					CanvasSize = UDim2.new(),
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollingDirection = Enum.ScrollingDirection.Y,
				}, rows),
			})
		end,
	})
end

return ZonePanel
