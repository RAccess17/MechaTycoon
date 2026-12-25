--!strict
-- The arena match, top center, where the mission's panel goes (docs/pve-pvp.md, "Todos contra todos"): the time
-- left, this pilot's kills against the leader's, and their place. Bots count for neither, so theirs are apart.
-- Every number is MatchService's; no box, like the rest of the cockpit HUD.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Matches = require(ReplicatedStorage.Shared.Data.Matches)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	clock: any, -- binding of os.clock(): re-reads the server time each frame for the countdown
	state: string,
	deadline: number, -- Workspace:GetServerTimeNow() it ends
	operators: number,
	kills: number,
	bots: number,
	place: number,
	best: number,
	now: (() -> number)?, -- the server time; stories pass a fixed one
}

local HURRY = 30 -- seconds left from which the time turns `alarma`

local function label(order: number, text: any, tone: any, font: Font, size: number)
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

local function MatchPanel(props: Props)
	local now = props.now or function()
		return Workspace:GetServerTimeNow()
	end
	local running = props.state == "Running"
	local left = props.clock:map(function(): number
		return math.max(0, math.ceil(props.deadline - now()))
	end)
	local time = left:map(function(seconds: number): string
		if props.state == "Gathering" then
			return `DESPLIEGUE EN {seconds} s`
		elseif props.state == "Ended" then
			return `FIN · BASE EN {seconds} s`
		end
		return string.format("%d:%02d", seconds // 60, seconds % 60)
	end)
	local tone = left:map(function(seconds: number): Color3
		return if running and seconds <= HURRY then color.alarma else color.luzCabina
	end)
	local alone = props.operators < 2
	local score = if alone then `BOTS {props.bots}` else `TÚ {props.kills} · LÍDER {props.best}`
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
			if alone and running
				then `{Matches.TITLE} · SIN OTROS OPERADORES`
				else `{Matches.TITLE} · A {Matches.KILLS} DERRIBOS`,
			color.luzCabina,
			Tokens.font.etiqueta,
			Tokens.text.tEtiqueta
		),
		Time = label(2, time, tone, Tokens.font.mono, Tokens.text.tNumeroGrande),
		Score = if props.state == "Gathering"
			then nil
			else label(3, score, color.luzCabina, Tokens.font.mono, Tokens.text.tNumero),
		Place = if props.state == "Gathering" or alone
			then nil
			else label(
				4,
				`{props.place}.º DE {props.operators}`,
				color.luzCabina,
				Tokens.font.etiqueta,
				Tokens.text.tEtiqueta
			),
	})
end

return MatchPanel
