--!strict
-- System lines of the cockpit HUD (docs/ui-ux.md, "Señales de UI genérica prohibidas":
-- notifications are one system-log line with a prefix and one color by gravity; RegistroSistema
-- in the catalog). Floating just below the reticle, where the eyes are in a fight: up to
-- GameFeel.SYSTEM_LINES lines that fade out after GameFeel.SYSTEM_LINE_TIME, SYS in the cockpit
-- light and ALERTA in `alarma`. While the player's Frame is destroyed, a last line counts down
-- to the next deploy, or says there is none left. Texts arrive already in upper case:
-- string.upper leaves accented letters (Ó) lower case.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type SystemLine = { id: number, prefix: string, text: string, alarm: boolean, at: number }
export type Down = { by: string?, at: number, respawnAt: number }

export type Props = {
	clock: any, -- binding of os.clock() (Hooks/useClock)
	scale: number, -- the HUD's UIScale: real pixels per HUD pixel
	lines: { SystemLine },
	down: Down?,
	out: boolean?, -- no respawns left in this mission
}

local LINE_HEIGHT = Tokens.space.s24

local function label(order: number, text: any, tone: Color3, size: number, transparency: any)
	return e("TextLabel", {
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, LINE_HEIGHT),
		BackgroundTransparency = 1,
		FontFace = Tokens.font.etiqueta,
		TextSize = size,
		TextColor3 = tone,
		TextTransparency = transparency,
		TextStrokeColor3 = color.acero900,
		TextStrokeTransparency = 0.4,
		Text = text,
	})
end

local function SystemLog(props: Props)
	local size = math.max(Tokens.text.tCuerpo, Tokens.MIN_TEXT_REAL / props.scale)
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, Tokens.space.s4),
		}),
	}
	for _, line in props.lines do
		children["Line" .. line.id] = label(
			line.id,
			`{line.prefix} · {line.text}`,
			if line.alarm then color.alarma else color.luzCabina,
			size,
			props.clock:map(function(now: number)
				local left = GameFeel.SYSTEM_LINE_TIME - (now - line.at)
				return 1 - math.clamp(left / GameFeel.SYSTEM_LINE_FADE, 0, 1)
			end)
		)
	end
	local down = props.down
	if down then
		children.Respawn = label(
			1e6, -- always last
			if props.out
				then "SYS · SIN REAPARICIONES · ESPERA AL ESCUADRÓN"
				else props.clock:map(function(now: number)
					return `SYS · REDESPLIEGUE EN {math.max(0, math.ceil(down.respawnAt - now))}`
				end),
			color.luzCabina,
			size,
			0
		)
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, Tokens.space.s48 * 2),
		Size = UDim2.fromOffset(Tokens.space.s48 * 16, LINE_HEIGHT * (GameFeel.SYSTEM_LINES + 1)),
		BackgroundTransparency = 1,
	}, children)
end

return SystemLog
