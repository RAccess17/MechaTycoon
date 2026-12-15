--!strict
-- Design tokens (docs/ui-ux.md, "Sistema visual"): the only place colors, fonts, sizes and
-- timings are written. Components read them from here. Only the tokens the HUD uses so far;
-- the rest of the table in the spec is added with the screens that need it. The native
-- StyleSheet themes (Base and Cabina) come with the first menu screens; the HUD's few elements
-- take the tokens directly.

local Tokens = {}

Tokens.color = table.freeze({
	acero900 = Color3.fromHex("14171A"),
	acero500 = Color3.fromHex("4A4F55"),
	luzCabina = Color3.fromHex("FF8A3D"),
	luzCabinaTenue = Color3.fromHex("8A5530"),
	alarma = Color3.fromHex("E5484D"),
})

Tokens.font = table.freeze({
	mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold),
})

-- Type scale at the 1920 x 1080 reference; a root UIScale fits other screens.
Tokens.text = table.freeze({
	etiquetaHud = 11, -- HUD tags on the world view, as in docs/mockups/hud-cabina.html
})

Tokens.REFERENCE_HEIGHT = 1080

-- 4 px grid.
Tokens.space = table.freeze({
	s4 = 4,
	s8 = 8,
	s12 = 12,
	s16 = 16,
	s24 = 24,
	s32 = 32,
	s48 = 48,
})

return table.freeze(Tokens)
