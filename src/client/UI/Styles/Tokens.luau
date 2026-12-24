--!strict
-- Design tokens (docs/ui-ux.md, "Sistema visual"): the only place colors, fonts, sizes and
-- timings are written. Components read them from here. Only the tokens the HUD uses so far;
-- the rest of the table in the spec is added with the screens that need it. The menu screens get
-- them through the native StyleSheets (Styles/Themes); the HUD's few elements take them directly.

local Tokens = {}

Tokens.color = table.freeze({
	acero900 = Color3.fromHex("14171A"),
	acero700 = Color3.fromHex("2A3036"),
	acero500 = Color3.fromHex("4A4F55"),
	acero200 = Color3.fromHex("C9CED2"), -- main text in the base
	amarilloObra = Color3.fromHex("D9A43A"), -- the base's one accent: the primary action
	luzCabina = Color3.fromHex("FF8A3D"),
	luzCabinaTenue = Color3.fromHex("8A5530"),
	alarma = Color3.fromHex("E5484D"),
	estable = Color3.fromHex("7FB069"), -- confirmations
	-- HUD meters, as in docs/mockups/hud-cabina.html: an empty segment, the recent-damage mark
	-- that drains late, and the outline of the Frame's silhouette.
	hudVacio = Color3.fromHex("2A2017"),
	hudDanoReciente = Color3.fromHex("FFE3CF"),
	hudContorno = Color3.fromHex("C98A5E"),
	-- The shield's bar, as in the mock-up: lit and empty.
	hudEscudo = Color3.fromHex("9FD3EE"),
	hudEscudoVacio = Color3.fromHex("1F3A47"),
	-- Thermite on the big screen, from its edge in.
	termitaBorde = Color3.fromHex("4A1608"),
	termita = Color3.fromHex("C8430F"),
	termitaBrillo = Color3.fromHex("FF9A3D"),
	termitaNucleo = Color3.fromHex("FFD9A0"),
	-- The cockpit monitors' lit glass, warm or Kestrel's cold, its shade and its text.
	cristalCalido = Color3.fromHex("5A3214"),
	cristalFrio = Color3.fromHex("1F4452"),
	cristalAlarma = Color3.fromHex("7E1A1E"), -- with the hull critical
	cristalSombra = Color3.fromHex("060505"),
	cristalTexto = Color3.fromHex("FFB98A"),
})

Tokens.font = table.freeze({
	cuerpo = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular),
	mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold),
	etiqueta = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium),
	titulo = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold),
})

-- Type scale at the 1920 x 1080 reference; a root UIScale fits other screens.
Tokens.text = table.freeze({
	etiquetaHud = 11, -- HUD tags on the world view, as in docs/mockups/hud-cabina.html
	tEtiqueta = 13, -- upper-case labels with wide spacing
	tCuerpo = 16, -- general text; the HUD's system lines
	tNumeroHud = 44, -- the magazine count in the Armament panel (docs/mockups/hud-cabina.html)
	tTitulo = 22, -- panel titles (Sarpanch)
	tDisplay = 32, -- screen titles, upper case and short (Sarpanch)
	tNumero = 18, -- prices, stats
	tNumeroGrande = 28, -- Credits, ammo, timers
})

Tokens.REFERENCE_HEIGHT = 1080
-- No text smaller than this many real pixels, however far the root UIScale shrinks.
Tokens.MIN_TEXT_REAL = 10
-- The panels of the base and the mission never shrink below this many real pixels per HUD pixel
-- (docs/ui-ux.md, "Escala y zonas seguras"): on a phone their 13 px labels stay over
-- MIN_TEXT_REAL and the station prompt over the 48 px of a touch target.
Tokens.MIN_PANEL_SCALE = 0.8
Tokens.MAX_PANEL_SCALE = 1.5 -- for menu screens on a TV

-- Motion, in seconds.
Tokens.motion = table.freeze({
	mRapido = 0.09, -- hover and press
	mBase = 0.15, -- short movements: a hold bar draining
})

-- Translucency of HUD controls drawn over the world view (touch buttons), so the view behind
-- them still reads.
Tokens.HUD_CONTROL_TRANSPARENCY = 0.45

-- The recharge that fills an ability's box or its touch button, under the icon or label.
Tokens.HUD_FILL_TRANSPARENCY = 0.68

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
