--!strict
-- The paint every Operator has for free (docs/direccion-arte.md, "Zonas de pintura"): 12 flat
-- industrial colors, chosen by RAccess17 on 2026-12-21. A loadout saves a color's index per zone,
-- never a color, and a zone without one keeps the model's factory color. The order is part of the
-- saved data: add colors at the end, never move or remove one. The hostile faction's red (#B8322A)
-- is not here and never will be.

local Paint = {}

export type Color = { name: string, color: Color3 }

-- The PaintZone attribute of the models' parts, in the order the Hangar lists them.
Paint.ZONES = table.freeze({ "Primario", "Secundario", "Acento", "Luz" })

Paint.COLORS = table.freeze({
	{ name = "BLANCO HUESO", color = Color3.fromHex("D8D2C4") },
	{ name = "GRIS NIEBLA", color = Color3.fromHex("8A9096") },
	{ name = "CARBÓN", color = Color3.fromHex("2B2F33") },
	{ name = "AMARILLO OBRA", color = Color3.fromHex("D9A43A") },
	{ name = "NARANJA SEGURIDAD", color = Color3.fromHex("C8642B") },
	{ name = "ÓXIDO", color = Color3.fromHex("7A4A2E") },
	{ name = "ARENA", color = Color3.fromHex("B59A6E") },
	{ name = "VERDE OLIVA", color = Color3.fromHex("5E6640") },
	{ name = "VERDE TALLER", color = Color3.fromHex("3F6B5C") },
	{ name = "AZUL GRÚA", color = Color3.fromHex("3E5F7E") },
	{ name = "AZUL NOCHE", color = Color3.fromHex("27364A") },
	{ name = "VINO", color = Color3.fromHex("5C2E38") },
}) :: { Color }

return table.freeze(Paint)
