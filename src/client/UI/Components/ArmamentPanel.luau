--!strict
-- Armament panel, bottom right of the cockpit HUD (docs/ui-ux.md, "Disposición del monitor";
-- docs/mockups/hud-cabina.html). Floating over the view: the weapon's name, a magazine meter
-- with one segment per round that empties from right to left (its last segment, the last round,
-- is a tall block at the start), and the rounds in the magazine in large type, with no reserve.
-- While reloading the meter refills in the dim tone and the count dims. The weapon's small
-- vertical silhouette from the mock-up needs an image asset and is left out for now.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	scale: number, -- the HUD's UIScale: real pixels per HUD pixel
	name: string,
	ammo: number,
	magazine: number,
	reload: number, -- seconds left; 0 when not reloading
	reloadTime: number,
}

local METER_WIDTH = 320
local LAST_WIDTH = Tokens.space.s8
local LAST_HEIGHT = 26
local SEGMENT_HEIGHT = 18
local GAP = 2 -- as in the mock-up: up to 40 rounds must fit in the meter
local MAX_SEGMENTS = 40 -- a bigger magazine shows several rounds in each segment
local COUNT_WIDTH = 64
local DIGIT_WIDTH = 27 -- of the count's type: three digits need more room
local NAME_HEIGHT = Tokens.space.s16

local function shadow()
	return e("UIStroke", { Color = color.acero900, Transparency = 0.5, Thickness = 1 })
end

local function ArmamentPanel(props: Props)
	local magazine = math.max(props.magazine, 1)
	local reloading = props.reload > 0
	-- Rounds lit: the real ones, or while reloading how far the reload has come.
	local lit = if reloading and props.reloadTime > 0
		then math.floor(magazine * (1 - props.reload / props.reloadTime))
		else props.ammo
	local tone = if reloading then color.luzCabinaTenue else color.luzCabina

	local meter: { [string]: any } = {
		Last = e("Frame", {
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(LAST_WIDTH, LAST_HEIGHT),
			BackgroundColor3 = if lit >= 1 then tone else color.hudVacio,
			BorderSizePixel = 0,
		}, { Shadow = shadow() }),
	}
	local perSegment = math.max(1, magazine / MAX_SEGMENTS)
	local rest = math.ceil(magazine / perSegment - 1e-6) - 1
	local countWidth = math.max(COUNT_WIDTH, #tostring(magazine) * DIGIT_WIDTH)
	if rest > 0 then
		local width = (METER_WIDTH - LAST_WIDTH - rest * GAP) / rest
		for i = 1, rest do
			meter["Round" .. i] = e("Frame", {
				Position = UDim2.fromOffset(LAST_WIDTH + GAP + (i - 1) * (width + GAP), LAST_HEIGHT - SEGMENT_HEIGHT),
				Size = UDim2.fromOffset(width, SEGMENT_HEIGHT),
				BackgroundColor3 = if lit > i * perSegment then tone else color.hudVacio,
				BorderSizePixel = 0,
			}, { Shadow = shadow() })
		end
	end

	local nameSize = math.max(Tokens.text.tEtiqueta, Tokens.MIN_TEXT_REAL / props.scale)
	local height = NAME_HEIGHT + Tokens.space.s12 + LAST_HEIGHT
	return e("Frame", {
		Size = UDim2.fromOffset(METER_WIDTH + Tokens.space.s16 + countWidth, height),
		BackgroundTransparency = 1,
	}, {
		Name = e("TextLabel", {
			Size = UDim2.fromOffset(METER_WIDTH, NAME_HEIGHT),
			BackgroundTransparency = 1,
			FontFace = Tokens.font.etiqueta,
			TextSize = nameSize,
			TextColor3 = color.luzCabina,
			TextStrokeColor3 = color.acero900,
			TextStrokeTransparency = 0.5,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = Format.upper(props.name),
		}),
		Meter = e("Frame", {
			Position = UDim2.fromOffset(0, height - LAST_HEIGHT),
			Size = UDim2.fromOffset(METER_WIDTH, LAST_HEIGHT),
			BackgroundTransparency = 1,
		}, meter),
		Count = e("TextLabel", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 6),
			Size = UDim2.fromOffset(countWidth, Tokens.text.tNumeroHud),
			BackgroundTransparency = 1,
			FontFace = Tokens.font.mono,
			TextSize = Tokens.text.tNumeroHud,
			TextColor3 = tone,
			TextStrokeColor3 = color.acero900,
			TextStrokeTransparency = 0.5,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			Text = tostring(props.ammo),
		}),
	})
end

return ArmamentPanel
