--!strict
-- Arena matches: every Operator for themselves (docs/pve-pvp.md, "Todos contra todos"). A short first version
-- on the base's own server, asked for by RAccess17 on 2026-12-24 so PvP gives progress too; ranked play and its
-- own place come in Phase 2. Starting values for playtests. Rules: Logic/Match; it runs in MatchService.

local Matches = {}

Matches.FOLDER = "ArenaPrueba" -- in the Workspace, with SpawnLocations
Matches.TITLE = "ARENA PVP"

Matches.WINDOW = 10 -- seconds the pad waits for others before the first drop
Matches.TIME = 360 -- seconds a match lasts at most
Matches.KILLS = 10 -- Operators brought down that end it; bots never count
Matches.FILL = 4 -- bots come in until this many are fighting
Matches.END_DELAY = 20 -- seconds on the report before whoever has not chosen goes back to the base
Matches.BOT_LEVEL = 2 -- how good a pilot each bot is (Data/Bots.SKILL)
Matches.BOT_CHASSIS = table.freeze({
	"chassis_medium_osric",
	"chassis_light_kestrel",
	"chassis_heavy_vardek",
}) :: { string }

Matches.FULL_PAY = 180 -- seconds: a match over sooner pays in proportion, so quick kills by turns pay nothing extra
-- To be paid: damage dealt over a whole match, less in proportion for a latecomer. Under one Frame.
Matches.PARTICIPATION = 2500

-- What a whole match pays; a latecomer, the share they were there for. PLACE_* go by place and only to whoever
-- finished ahead of another Operator, so there is nothing to win from the bots alone. A mission takes about as
-- long and pays 1000 and 4000 when won.
Matches.XP = 600
Matches.PLACE_XP = table.freeze({ 250, 170, 90 }) :: { number }
Matches.CREDITS = 2500
Matches.WIN_CREDITS = 500 -- to the first
Matches.PLACE_ISOTOPES = table.freeze({ 3, 2, 2 }) :: { number }

-- Landing points the server adds to the arena's two, around its center, for a match of eight.
Matches.LANDINGS = table.freeze({
	table.freeze({ x = -152, z = 158 }),
	table.freeze({ x = 152, z = 158 }),
	table.freeze({ x = -152, z = -158 }),
	table.freeze({ x = 152, z = -158 }),
	table.freeze({ x = 40, z = 40 }),
	table.freeze({ x = -40, z = -40 }),
}) :: { { read x: number, read z: number } }
Matches.CENTER = table.freeze({ x = 0, z = -420 })

-- The pad in the yard: a model of ours, its floor's middle at PAD_AT, beside the missions'. The boards are the
-- signs over both pads.
Matches.PAD_ASSET = "Base/ArenaPad"
Matches.PAD_AT = table.freeze({ x = 0, z = 440 })
Matches.PAD = "Pad" -- the part the prompt stands on
Matches.PAD_REACH = 22 -- studs
Matches.CODE = "ARN-01"
Matches.ACTION = "ENTRAR AL COMBATE"

return table.freeze(Matches)
