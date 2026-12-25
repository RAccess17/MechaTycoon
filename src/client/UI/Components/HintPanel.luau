--!strict
-- A tutorial hint (Logic/Tutorial): the key to press, big, what it does and why. Low in the middle, over
-- the dashboard, in the theme of where the player is. It asks for nothing and stops nothing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local Tutorial = require(ReplicatedStorage.Shared.Logic.Tutorial)

local e = React.createElement
local space = Tokens.space

export type Props = {
	hint: Tutorial.Id,
	theme: Themes.Name,
	input: Enum.PreferredInput,
	match: boolean?, -- in the arena: nothing there to defend
}

type Hint = { title: string, why: string, key: string?, pad: string?, touch: string? }

local HINTS: { [string]: Hint } = {
	pad = { title = "VE A LA PLATAFORMA DE DESPLIEGUE", why = "Sigue la línea amarilla del suelo" },
	move = {
		title = "MUEVE EL ARMAZÓN",
		why = "Defiende el Relé del centro de la arena",
		key = "W A S D",
		pad = "STICK IZQ.",
		touch = "PULGAR IZQ.",
	},
	fire = {
		title = "DISPARA",
		why = "Los drones se lanzan contra ti o contra el Relé",
		key = "CLIC",
		pad = "RT",
		touch = "ARMA",
	},
	dash = {
		title = "DASH",
		why = "Esquiva drones y el láser rojo de las torretas",
		key = "E",
		pad = "RB",
		touch = "DASH",
	},
	tactical = {
		title = "REPULSOR",
		why = "Aparta lo que tengas cerca y devuelve cohetes",
		key = "Q",
		pad = "LT",
		touch = "TÁCTICO",
	},
	melee = {
		title = "GOLPE",
		why = "Un puñetazo derriba un dron. No podrás hacer nada más hasta terminarlo",
		key = "C",
		pad = "B",
		touch = "GOLPE",
	},
	shoulder = {
		title = "MICROCOHETES",
		why = "Se dispersan: úsalos de cerca o apunta por delante de lo que se mueve",
		key = "F",
		pad = "LB",
		touch = "HOMBRO",
	},
	repair = { title = "REPARA EL BLINDAJE", why = "Quédate en una estación: los puntos verdes del mapa" },
	craft = { title = "FABRICA TU PRIMER PLANO", why = "En la consola de tu bahía, frente a tu Armazón" },
}

-- Why, in an arena match, where it is not the mission's.
local IN_MATCH: { [string]: string } = {
	move = "Cada rival va por su cuenta: usa las coberturas",
	fire = "Baja primero el escudo y luego el blindaje",
	dash = "Esquiva cohetes y rompe la puntería del rival",
	melee = "Un puñetazo de cerca pega fuerte. No podrás hacer nada más hasta terminarlo",
}

local function HintPanel(props: Props)
	local hint = HINTS[props.hint]
	local key = if props.input == Enum.PreferredInput.Touch
		then hint.touch
		elseif props.input == Enum.PreferredInput.Gamepad then hint.pad
		else hint.key
	return e("Frame", {
		[React.Tag] = "Panel",
		AutomaticSize = Enum.AutomaticSize.XY,
	}, {
		Theme = e("StyleLink", { StyleSheet = Themes.sheet(props.theme) }),
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, space.s12),
			PaddingBottom = UDim.new(0, space.s12),
			PaddingLeft = UDim.new(0, space.s16),
			PaddingRight = UDim.new(0, space.s16),
		}),
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, space.s16),
		}),
		Key = if key
			then e("TextLabel", {
				[React.Tag] = "BigNumber",
				LayoutOrder = 1,
				AutomaticSize = Enum.AutomaticSize.XY,
				Text = key,
			})
			else nil,
		Text = e("Frame", {
			[React.Tag] = "Clear",
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.XY,
		}, {
			Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, space.s4) }),
			Title = e("TextLabel", {
				[React.Tag] = "Title",
				LayoutOrder = 1,
				AutomaticSize = Enum.AutomaticSize.XY,
				Text = hint.title,
			}),
			Why = e("TextLabel", {
				[React.Tag] = "Body",
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.XY,
				Text = if props.match then IN_MATCH[props.hint] or hint.why else hint.why,
			}),
		}),
	})
end

return HintPanel
