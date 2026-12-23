--!strict
-- The squad's mission, top center (Relay Defense, docs/pve-pvp.md): the Relay's integrity as a
-- segmented bar, the wave, the countdown when there is one (to the drop, to the next wave, back to
-- the base) and this pilot's respawns left. Every number is a real one from MissionService; no
-- box, like the rest of the cockpit HUD. The bar turns `alarma` under a quarter.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	clock: any, -- binding of os.clock(): re-reads the server time each frame for the countdown
	state: string,
	threat: number,
	wave: number,
	waves: number,
	relay: number,
	relayMax: number,
	deadline: number, -- Workspace:GetServerTimeNow() it ends, 0 if none
	respawns: number?,
	linkLost: boolean?, -- on hold for whoever lost the connection
	result: string?,
	now: (() -> number)?, -- the server time; stories pass a fixed one
}

local SEGMENTS = 20
local SEGMENT_WIDTH = 10
local SEGMENT_HEIGHT = 8
local GAP = 2
local BAR_WIDTH = SEGMENTS * SEGMENT_WIDTH + (SEGMENTS - 1) * GAP
local ALARM_SHARE = 0.25

local RESULTS: { [string]: string } = {
	Held = "RELÉ ASEGURADO",
	Fell = "RELÉ PERDIDO",
	Wiped = "ESCUADRÓN FUERA DE COMBATE",
}

local function countdownText(props: Props, seconds: number): string
	if props.state == "Gathering" then
		return `DESPLIEGUE EN {seconds} s`
	elseif props.state == "Ended" then
		return `{RESULTS[props.result or ""] or "FIN"} · BASE EN {seconds} s`
	elseif props.linkLost then
		return `ENLACE PERDIDO · {seconds} s`
	elseif props.wave <= 1 and props.deadline > 0 then
		return `CONTACTO EN {seconds} s`
	end
	return `OLEADA {props.wave}/{props.waves} EN {seconds} s`
end

local function label(order: number, text: any, tone: Color3, font: Font, size: number)
	return e("TextLabel", {
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = tone,
		TextStrokeColor3 = color.acero900,
		TextStrokeTransparency = 0.4,
		Text = text,
	})
end

local function MissionPanel(props: Props)
	local now = props.now or function()
		return Workspace:GetServerTimeNow()
	end
	local share = if props.relayMax > 0 then math.clamp(props.relay / props.relayMax, 0, 1) else 0
	local lit = math.ceil(share * SEGMENTS - 1e-6)
	local tone = if share < ALARM_SHARE then color.alarma else color.luzCabina
	local segments: { [string]: any } = {}
	for i = 1, SEGMENTS do
		segments["S" .. i] = e("Frame", {
			Position = UDim2.fromOffset((i - 1) * (SEGMENT_WIDTH + GAP), 0),
			Size = UDim2.fromOffset(SEGMENT_WIDTH, SEGMENT_HEIGHT),
			BackgroundColor3 = if i <= lit then tone else color.hudVacio,
			BorderSizePixel = 0,
		})
	end
	local running = props.state == "Running" or props.state == "Ended"
	local status = props.clock:map(function()
		if props.deadline > 0 then
			return countdownText(props, math.max(0, math.ceil(props.deadline - now())))
		elseif props.state == "Running" then
			return `OLEADA {props.wave}/{props.waves}`
		end
		return ""
	end)
	return e("Frame", {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, Tokens.space.s4),
		}),
		Tag = label(
			1,
			if running
				then `RLY-01 · RELÉ · AMENAZA {Format.roman(props.threat)}`
				else `ESCUADRÓN · DEFENSA DEL RELÉ · AMENAZA {Format.roman(props.threat)}`,
			color.luzCabina,
			Tokens.font.etiqueta,
			Tokens.text.tEtiqueta
		),
		Bar = if running
			then e("Frame", {
				LayoutOrder = 2,
				Size = UDim2.fromOffset(BAR_WIDTH, SEGMENT_HEIGHT),
				BackgroundTransparency = 1,
			}, segments)
			else nil,
		Status = label(3, status, color.luzCabina, Tokens.font.mono, Tokens.text.tNumero),
		Respawns = if running and props.respawns
			then label(
				4,
				`REAPARICIONES {props.respawns}`,
				color.luzCabina,
				Tokens.font.etiqueta,
				Tokens.text.tEtiqueta
			)
			else nil,
	})
end

return MissionPanel
