--!strict
-- Integrity panel, bottom left of the cockpit HUD (docs/ui-ux.md, "HUD del Armazón";
-- docs/mockups/hud-cabina.html). Floating over the view, with no box, title or numbers: the
-- Frame's silhouette, which empties from the bottom up with Integrity and flashes red where the
-- last hit struck, and to its right the hull bar in segments with a recent-damage mark that
-- drains late. Above it, the shield's thinner bar (Data/Shield), whose last segment is a tall
-- block at the end of both bars that lights only with the shield full. Around the
-- silhouette, the blue contour is the shield too: it goes down as it is hit and up as it recharges.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local React = require(ReplicatedStorage.Packages.React)
local Segment = require(script.Parent.Segment)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local usePainter = require(script.Parent.Parent.Hooks.usePainter)

local e = React.createElement
local color = Tokens.color

export type ZoneHit = { zone: HitZones.Zone, at: number }

export type Props = {
	integrity: number, -- the hull
	max: number,
	shield: number?,
	shieldMax: number?,
	hit: (() -> ZoneHit?)?, -- the last one; asked on every frame, so a hit draws nothing again but its flash
	critical: boolean?, -- the hull is: what is left of it beats in red
}

local SEGMENTS = 20
local SEGMENT_WIDTH = 12
local SEGMENT_HEIGHT = 24
local GAP = Tokens.space.s4
local BAR_WIDTH = SEGMENTS * SEGMENT_WIDTH + (SEGMENTS - 1) * GAP
local SILHOUETTE_WIDTH, SILHOUETTE_HEIGHT = 80, 104
local SHIELD_SEGMENTS = 19
local SHIELD_HEIGHT = 12
local SHIELD_BLOCK = 14 -- the tall last block, lit only with the shield full
local SHIELD_SEGMENT_WIDTH = (BAR_WIDTH - SHIELD_BLOCK - SHIELD_SEGMENTS * GAP) / SHIELD_SEGMENTS

-- The silhouette, seen from behind like the player's own Frame (its left arm on the left): one
-- block per piece, and the zones that light it. Drawn from RAccess17's sketch (2026-12-17):
-- no head, the Cockpit as a window inside the chest (Front and Core share the chest), a waist
-- band, the pelvis, and each limb in segments 3 px apart (the 1 px outlines never close the
-- gap), so a flash reads which piece it is. Shoulder, upper arm, forearm and hand are arm;
-- pelvis to foot are legs.
-- Phase 0 has one chassis; one silhouette per chassis comes later.
type Piece = { name: string, zones: { HitZones.Zone }, x: number, y: number, w: number, h: number }
local PIECES: { Piece } = {
	{ name = "Chest", zones = { "Front", "Core" }, x = 22, y = 2, w = 36, h = 29 },
	{ name = "Cockpit", zones = { "Cockpit" }, x = 28, y = 6, w = 24, h = 19 },
	{ name = "Waist", zones = { "Front", "Core" }, x = 27, y = 34, w = 26, h = 6 },
	{ name = "Pelvis", zones = { "Legs" }, x = 32, y = 43, w = 16, h = 10 },
	{ name = "ShoulderL", zones = { "ArmL" }, x = 1, y = 2, w = 16, h = 14 },
	{ name = "ShoulderR", zones = { "ArmR" }, x = 63, y = 2, w = 16, h = 14 },
	{ name = "UpperArmL", zones = { "ArmL" }, x = 3, y = 19, w = 12, h = 11 },
	{ name = "UpperArmR", zones = { "ArmR" }, x = 65, y = 19, w = 12, h = 11 },
	{ name = "ForearmL", zones = { "ArmL" }, x = 3, y = 33, w = 12, h = 12 },
	{ name = "ForearmR", zones = { "ArmR" }, x = 65, y = 33, w = 12, h = 12 },
	{ name = "HandL", zones = { "ArmL" }, x = 6, y = 48, w = 10, h = 7 },
	{ name = "HandR", zones = { "ArmR" }, x = 64, y = 48, w = 10, h = 7 },
	{ name = "ThighL", zones = { "Legs" }, x = 19, y = 44, w = 10, h = 27 },
	{ name = "ThighR", zones = { "Legs" }, x = 51, y = 44, w = 10, h = 27 },
	{ name = "KneeL", zones = { "Legs" }, x = 20, y = 74, w = 8, h = 5 },
	{ name = "KneeR", zones = { "Legs" }, x = 52, y = 74, w = 8, h = 5 },
	{ name = "ShinL", zones = { "Legs" }, x = 20, y = 82, w = 8, h = 14 },
	{ name = "ShinR", zones = { "Legs" }, x = 52, y = 82, w = 8, h = 14 },
	{ name = "FootL", zones = { "Legs" }, x = 18, y = 99, w = 12, h = 5 },
	{ name = "FootR", zones = { "Legs" }, x = 50, y = 99, w = 12, h = 5 },
}
-- The shield's contour, once around the silhouette from its top left corner: only straight sides, a few
-- pixels off the pieces, and around both legs as one.
local CONTOUR_THICKNESS = 3
local CONTOUR_MARGIN = Tokens.space.s8 -- what it takes on every side
local CONTOUR: { { x: number, y: number } } = {
	{ x = -6, y = -5 },
	{ x = 86, y = -5 },
	{ x = 86, y = 61 },
	{ x = 68, y = 61 },
	{ x = 68, y = 110 },
	{ x = 12, y = 110 },
	{ x = 12, y = 61 },
	{ x = -6, y = 61 },
	{ x = -6, y = -5 },
}
local CONTOUR_LEFT, CONTOUR_RIGHT = -6 - CONTOUR_THICKNESS / 2, 86 + CONTOUR_THICKNESS / 2
local CONTOUR_TOP, CONTOUR_BOTTOM = -5 - CONTOUR_THICKNESS / 2, 110 + CONTOUR_THICKNESS / 2

-- Pieces drawn over the others (the Cockpit inside the torso). Layers: pieces 1, insets 2, fill
-- and level 3, flash 4 (inset 5), inset edge 6; never 0, which a Global ScreenGui puts behind.
local INSET = table.freeze({ Cockpit = true } :: { [string]: boolean })

-- The recent-damage mark: where it started, when, and the value it drains to.
type Trail = { last: number, from: number, at: number }

local function trailValue(trail: Trail, now: number): number
	local age = now - trail.at - GameFeel.INTEGRITY_TRAIL_HOLD
	if age <= 0 then
		return trail.from
	end
	local t = math.clamp(age / GameFeel.INTEGRITY_TRAIL_DRAIN, 0, 1)
	return trail.from + (trail.last - trail.from) * t
end

-- The contour's sides, in a frame whose foot is at the contour's.
local function contour(tone: Color3): { [string]: any }
	local sides: { [string]: any } = {}
	local half = CONTOUR_THICKNESS / 2
	for index = 2, #CONTOUR do
		local a, b = CONTOUR[index - 1], CONTOUR[index]
		sides["Side" .. index] = e("Frame", {
			Position = UDim2.new(
				0,
				math.min(a.x, b.x) - half - CONTOUR_LEFT,
				1,
				math.min(a.y, b.y) - half - CONTOUR_BOTTOM
			),
			Size = UDim2.fromOffset(math.abs(b.x - a.x) + CONTOUR_THICKNESS, math.abs(b.y - a.y) + CONTOUR_THICKNESS),
			BackgroundColor3 = tone,
			BorderSizePixel = 0,
		})
	end
	return sides
end

-- What is left of the shield from the foot up, over the whole contour in its empty tone.
local function contourLevel(share: number): { [string]: any }
	local width, height = CONTOUR_RIGHT - CONTOUR_LEFT, CONTOUR_BOTTOM - CONTOUR_TOP
	return {
		Empty = e("Frame", {
			Position = UDim2.fromOffset(CONTOUR_LEFT, CONTOUR_TOP),
			Size = UDim2.fromOffset(width, height),
			BackgroundTransparency = 1,
		}, contour(color.hudEscudoVacio)),
		Left = e("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(CONTOUR_LEFT, CONTOUR_BOTTOM),
			Size = UDim2.fromOffset(width, math.floor(height * share + 0.5)),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 2,
		}, contour(color.hudEscudo)),
	}
end

local function IntegrityPanel(props: Props)
	local integrity, max = props.integrity, props.max
	local function hull(now: number): Color3
		return if props.critical
			then color.luzCabina:Lerp(color.alarma, 0.45 + 0.55 * GameFeel.criticalBeat(now))
			else color.luzCabina
	end
	local trailRef = React.useRef({ last = integrity, from = integrity, at = -math.huge } :: Trail)
	local trail = trailRef.current :: Trail
	if integrity < trail.last then
		-- Hits in a row add up: the mark starts from wherever it still stands.
		local now = os.clock()
		trail.from = math.max(trailValue(trail, now), trail.last)
		trail.at = now
	elseif integrity > trail.last then
		trail.from, trail.at = integrity, -math.huge -- repaired or rebuilt
	end
	trail.last = integrity

	local fraction = if max > 0 then math.clamp(integrity / max, 0, 1) else 0
	local filled = math.ceil(fraction * SEGMENTS - 1e-6)

	local ref = usePainter(function(set, now)
		local lit = hull(now)
		local mark = if max > 0 then trailValue(trail, now) / max else 0
		local marked = math.ceil(mark * SEGMENTS - 1e-6)
		for i = 1, SEGMENTS do
			local tone = if i <= filled then lit elseif i <= marked then color.hudDanoReciente else color.hudVacio
			set("Segment" .. i, "BackgroundColor3", tone)
		end
		local hit = if props.hit then props.hit() else nil
		local gone = if hit then math.clamp((now - hit.at) / GameFeel.ZONE_FLASH_TIME, 0, 1) else 1
		for _, piece in PIECES do
			set(piece.name, "BackgroundColor3", lit)
			local flash = hit ~= nil and gone < 1 and table.find(piece.zones, hit.zone) ~= nil
			set(piece.name .. "Hit", "Visible", flash)
			if flash then
				set(piece.name .. "Hit", "BackgroundTransparency", 0.3 + 0.7 * gone)
				set(piece.name .. "HitOutline", "Transparency", gone)
			end
		end
	end)
	local bar: { [string]: any } = {}
	for i = 1, SEGMENTS do
		bar["Segment" .. i] = e(Segment, {
			x = (i - 1) * (SEGMENT_WIDTH + GAP),
			y = 0,
			w = SEGMENT_WIDTH,
			h = SEGMENT_HEIGHT,
			paint = ref("Segment" .. i),
		})
	end

	local silhouette: { [string]: any } = {}
	local fill: { [string]: any } = {}
	for _, piece in PIECES do
		local inset = INSET[piece.name] == true
		silhouette[piece.name] = e("Frame", {
			Position = UDim2.fromOffset(piece.x, piece.y),
			Size = UDim2.fromOffset(piece.w, piece.h),
			BackgroundColor3 = color.hudVacio,
			BorderSizePixel = 0,
			ZIndex = if inset then 2 else 1,
		}, {
			Outline = e("UIStroke", { Color = color.hudContorno, Thickness = 1 }),
		})
		if inset then
			-- Its outline stays visible over the fill and the torso's flash.
			silhouette[piece.name .. "Edge"] = e("Frame", {
				Position = UDim2.fromOffset(piece.x, piece.y),
				Size = UDim2.fromOffset(piece.w, piece.h),
				BackgroundTransparency = 1,
				ZIndex = 6,
			}, {
				Outline = e("UIStroke", { Color = color.hudContorno, Thickness = 1 }),
			})
		end
		-- Placed from the bottom, so they stay put while the clipping frame shrinks.
		fill[piece.name] = e("Frame", {
			ref = ref(piece.name),
			Position = UDim2.new(0, piece.x, 1, piece.y - SILHOUETTE_HEIGHT),
			Size = UDim2.fromOffset(piece.w, piece.h),
			BorderSizePixel = 0,
			ZIndex = 3,
		})
		silhouette[piece.name .. "Hit"] = e("Frame", {
			ref = ref(piece.name .. "Hit"),
			Position = UDim2.fromOffset(piece.x, piece.y),
			Size = UDim2.fromOffset(piece.w, piece.h),
			BackgroundColor3 = color.alarma,
			BorderSizePixel = 0,
			ZIndex = if inset then 5 else 4,
			Visible = false,
		}, {
			Outline = e("UIStroke", { ref = ref(piece.name .. "HitOutline"), Color = color.alarma, Thickness = 2 }),
		})
	end
	local fillHeight = math.floor(SILHOUETTE_HEIGHT * fraction + 0.5)
	silhouette.Fill = e("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(SILHOUETTE_WIDTH, fillHeight),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 3,
	}, fill)
	if fraction > 0 and fraction < 1 then
		silhouette.Level = e("Frame", {
			Position = UDim2.fromOffset(0, SILHOUETTE_HEIGHT - fillHeight - 2),
			Size = UDim2.fromOffset(SILHOUETTE_WIDTH, 2),
			BackgroundColor3 = color.hudDanoReciente,
			BorderSizePixel = 0,
			ZIndex = 3,
		})
	end

	local shieldBar: { [string]: any }? = nil
	local shieldLine: { [string]: any }? = nil
	local shieldMax = props.shieldMax or 0
	if shieldMax > 0 then
		local shieldShare = math.clamp((props.shield or 0) / shieldMax, 0, 1)
		shieldLine = contourLevel(shieldShare)
		local shieldLit = math.ceil(shieldShare * SHIELD_SEGMENTS - 1e-6)
		local segments: { [string]: any } = {}
		for i = 1, SHIELD_SEGMENTS do
			segments["Segment" .. i] = e(Segment, {
				x = (i - 1) * (SHIELD_SEGMENT_WIDTH + GAP),
				y = 0,
				w = SHIELD_SEGMENT_WIDTH,
				h = SHIELD_HEIGHT,
				tone = if i <= shieldLit then color.hudEscudo else color.hudEscudoVacio,
			})
		end
		shieldBar = segments
	end
	local full = shieldMax > 0 and (props.shield or 0) >= shieldMax
	local left, top = CONTOUR_MARGIN, CONTOUR_MARGIN
	local barsLeft = left + SILHOUETTE_WIDTH + CONTOUR_MARGIN + Tokens.space.s8
	local bottom = top + SILHOUETTE_HEIGHT + CONTOUR_MARGIN
	local barsTop = bottom - SEGMENT_HEIGHT - GAP - SHIELD_HEIGHT

	return e("Frame", {
		Size = UDim2.fromOffset(barsLeft + BAR_WIDTH, bottom),
		BackgroundTransparency = 1,
	}, {
		Shield = shieldBar and e("Frame", {
			Position = UDim2.fromOffset(barsLeft, barsTop),
			Size = UDim2.fromOffset(BAR_WIDTH - SHIELD_BLOCK - GAP, SHIELD_HEIGHT),
			BackgroundTransparency = 1,
		}, shieldBar),
		ShieldFull = shieldBar and e(Segment, {
			x = barsLeft + BAR_WIDTH - SHIELD_BLOCK,
			y = barsTop,
			w = SHIELD_BLOCK,
			h = SHIELD_HEIGHT + GAP + SEGMENT_HEIGHT,
			tone = if full then color.hudEscudo else color.hudEscudoVacio,
			z = 2,
		}),
		Contour = shieldLine and e("Frame", {
			Position = UDim2.fromOffset(left, top),
			Size = UDim2.fromOffset(SILHOUETTE_WIDTH, SILHOUETTE_HEIGHT),
			BackgroundTransparency = 1,
		}, shieldLine),
		Silhouette = e("Frame", {
			Position = UDim2.fromOffset(left, top),
			Size = UDim2.fromOffset(SILHOUETTE_WIDTH, SILHOUETTE_HEIGHT),
			BackgroundTransparency = 1,
		}, silhouette),
		Hull = e("Frame", {
			Position = UDim2.fromOffset(barsLeft, bottom - SEGMENT_HEIGHT),
			Size = UDim2.fromOffset(BAR_WIDTH, SEGMENT_HEIGHT),
			BackgroundTransparency = 1,
		}, bar),
	})
end

return IntegrityPanel
