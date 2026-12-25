--!strict
-- The global menu (Tab; docs/ui-ux.md, "Pantallas de la base"): on foot, the ways to the mission cards and the arena,
-- the options and the shop, still shut; in a mission or a match, the options and the way out of it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(script.Parent.Parent.Components.Button)
local React = require(ReplicatedStorage.Packages.React)
local Screen = require(script.Parent.Parent.Components.Screen)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local space = Tokens.space

export type Props = {
	onFoot: boolean,
	inMission: boolean, -- deployed with the squad: leaving gives up its loot
	inMatch: boolean, -- the same, in an arena match
	onDeploy: () -> (),
	onArena: () -> (),
	onSettings: () -> (),
	onAbandon: () -> (),
	onClose: () -> (),
}

local WIDTH = 340
local HOLD = 1 -- seconds: giving up a mission cannot be undone

local function GlobalMenu(props: Props)
	local theme: Themes.Name = if props.onFoot then "Base" else "Cockpit"
	local rows: { [string]: any } = {
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, space.s16),
			PaddingBottom = UDim.new(0, space.s16),
			PaddingLeft = UDim.new(0, space.s16),
			PaddingRight = UDim.new(0, space.s16),
		}),
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, space.s8) }),
		Title = e("TextLabel", {
			[React.Tag] = "Title",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, space.s32),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "MENÚ",
		}),
		Deploy = if props.onFoot
			then e(Button, {
				theme = theme,
				order = 2,
				text = "MISIÓN PVE",
				primary = true,
				focus = true,
				onAction = props.onDeploy,
			})
			else nil,
		Arena = if props.onFoot
			then e(Button, { theme = theme, order = 3, text = "ARENA PVP", onAction = props.onArena })
			else nil,
		Settings = e(Button, {
			theme = theme,
			order = 4,
			text = "AJUSTES",
			focus = not props.onFoot,
			onAction = props.onSettings,
		}),
		Shop = if props.onFoot
			then e(
				Button,
				{ theme = theme, order = 5, text = "TIENDA · CERRADA", disabled = true, onAction = function() end }
			)
			else nil,
		Abandon = if props.inMission or props.inMatch
			then e(Button, {
				theme = theme,
				order = 6,
				text = if props.inMatch then "ABANDONAR PARTIDA · SIN PAGO" else "ABANDONAR MISIÓN · SIN BOTÍN",
				hold = HOLD,
				onAction = props.onAbandon,
			})
			else nil,
		Close = e(Button, { theme = theme, order = 7, text = "CERRAR", onAction = props.onClose }),
	}
	return e(Screen, {
		theme = theme,
		render = function(_: Vector2, top: number)
			return e("Frame", {
				[React.Tag] = "Panel",
				Position = UDim2.fromOffset(space.s48, top + space.s16),
				Size = UDim2.fromOffset(WIDTH, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, rows)
		end,
	})
end

return GlobalMenu
