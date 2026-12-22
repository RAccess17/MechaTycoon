--!strict
-- The options an Operator can change (docs/ui-ux.md, "Ajustes"), in the order the screen lists them.
-- Every value is a number: a range with steps, or the place of a choice in its list. They travel and
-- are saved like that (ProfileSchema.settings), and Logic/Settings keeps them valid.

export type Key = "sensitivity" | "stick" | "touch" | "volume" | "shake" | "cockpit" | "hudDensity"

export type Option = {
	read key: Key,
	read group: string,
	read label: string,
	read default: number,
	-- A range...
	read min: number?,
	read max: number?,
	read step: number?,
	read percent: boolean?, -- shown as a percentage
	-- ...or a choice.
	read choices: { string }?,
}

local Settings = {}

Settings.LIST = table.freeze({
	table.freeze({
		key = "sensitivity",
		group = "CONTROLES",
		label = "SENSIBILIDAD DEL RATÓN",
		default = 1,
		min = 0.2,
		max = 3,
		step = 0.1,
	}),
	table.freeze({
		key = "stick",
		group = "CONTROLES",
		label = "SENSIBILIDAD DEL MANDO",
		default = 1,
		min = 0.2,
		max = 3,
		step = 0.1,
	}),
	table.freeze({
		key = "touch",
		group = "CONTROLES",
		label = "SENSIBILIDAD TÁCTIL",
		default = 1,
		min = 0.2,
		max = 3,
		step = 0.1,
	}),
	table.freeze({
		key = "volume",
		group = "SONIDO",
		label = "VOLUMEN DE EFECTOS",
		default = 1,
		min = 0,
		max = 1,
		step = 0.1,
		percent = true,
	}),
	table.freeze({
		key = "shake",
		group = "PANTALLA",
		label = "SACUDIDA DE CÁMARA",
		default = 1,
		min = 0,
		max = 1,
		step = 0.1,
		percent = true,
	}),
	table.freeze({
		key = "cockpit",
		group = "PANTALLA",
		label = "CABINA",
		default = 1,
		choices = table.freeze({ "COMPLETA", "REDUCIDA", "OCULTA" }),
	}),
	table.freeze({
		key = "hudDensity",
		group = "PANTALLA",
		label = "DENSIDAD DEL HUD",
		default = 1,
		choices = table.freeze({ "COMPLETA", "REDUCIDA" }),
	}),
}) :: { Option }

return table.freeze(Settings)
