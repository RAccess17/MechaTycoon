--!strict
-- Integrity panel, bottom left of the cockpit HUD (docs/ui-ux.md, "HUD del Armazón";
-- docs/mockups/hud-cabina.html). Floating over the view, with no box, title or numbers: the
-- Frame's silhouette, which empties from the bottom up with Integrity and flashes red where the
-- last hit struck, and to its right the hull bar in segments with a recent-damage mark that
-- drains late. Phase 0 has no shield yet (docs/fases.md), so its bar and contour are left out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type ZoneHit = { zone: HitZones.Zone, at: number }

export type Props = {
	clock: any, -- binding of os.clock() (Hooks/useClock)
	integrity: number,
	max: number,
	hit: ZoneHit?,
}

local SEGMENTS = 20
local SEGMENT_WIDTH = 12
local SEGMENT_HEIGHT = 24
local GAP = Tokens.space.s4
local BAR_WIDTH = SEGMENTS * SEGMENT_WIDTH + (SEGMENTS - 1) * GAP
local SILHOUETTE_WIDTH, SILHOUETTE_HEIGHT = 72, 104

-- The silhouette, seen from behind like the player's own Frame (its left arm on the left): one
-- block per piece, and the zones that light it. Front and Core share the torso.
type Piece = { name: string, zones: { HitZones.Zone }, x: number, y: number, w: number, h: number }
local PIECES: { Piece } = {
	{ name = "Cockpit", zones = { "Cockpit" }, x = 24, y = 4, w = 24, h = 16 },
	{ name = "Torso", zones = { "Front", "Core" }, x = 16, y = 22, w = 40, h = 40 },
	{ name = "ArmL", zones = { "ArmL" }, x = 2, y = 24, w = 12, h = 36 },
	{ name = "ArmR", zones = { "ArmR" }, x = 58, y = 24, w = 12, h = 36 },
	{ name = "LegL", zones = { "Legs" }, x = 18, y = 64, w = 14, h = 40 },
	{ name = "LegR", zones = { "Legs" }, x = 40, y = 64, w = 14, h = 40 },
}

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

-- A soft dark edge so the floating meters read over any background.
local function shadow()
	return e("UIStroke", { Color = color.acero900, Transparency = 0.5, Thickness = 1 })
end

local function IntegrityPanel(props: Props)
	local integrity, max = props.integrity, props.max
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

	local bar: { [string]: any } = {}
	for i = 1, SEGMENTS do
		bar["Segment" .. i] = e("Frame", {
			Position = UDim2.fromOffset((i - 1) * (SEGMENT_WIDTH + GAP), 0),
			Size = UDim2.fromOffset(SEGMENT_WIDTH, SEGMENT_HEIGHT),
			BorderSizePixel = 0,
			BackgroundColor3 = props.clock:map(function(now: number)
				if i <= filled then
					return color.luzCabina
				end
				local mark = if max > 0 then trailValue(trail, now) / max else 0
				return if i <= math.ceil(mark * SEGMENTS - 1e-6) then color.hudDanoReciente else color.hudVacio
			end),
		}, { Shadow = shadow() })
	end

	local hit = props.hit
	local silhouette: { [string]: any } = {}
	local fill: { [string]: any } = {}
	for _, piece in PIECES do
		local struck = hit ~= nil and table.find(piece.zones, hit.zone) ~= nil
		silhouette[piece.name] = e("Frame", {
			Position = UDim2.fromOffset(piece.x, piece.y),
			Size = UDim2.fromOffset(piece.w, piece.h),
			BackgroundColor3 = color.hudVacio,
			BorderSizePixel = 0,
		}, {
			Outline = e("UIStroke", { Color = color.hudContorno, Thickness = 1 }),
		})
		-- Placed from the bottom, so they stay put while the clipping frame shrinks.
		fill[piece.name] = e("Frame", {
			Position = UDim2.new(0, piece.x, 1, piece.y - SILHOUETTE_HEIGHT),
			Size = UDim2.fromOffset(piece.w, piece.h),
			BackgroundColor3 = color.luzCabina,
			BorderSizePixel = 0,
		})
		if struck and hit then
			silhouette[piece.name .. "Hit"] = e("Frame", {
				Position = UDim2.fromOffset(piece.x, piece.y),
				Size = UDim2.fromOffset(piece.w, piece.h),
				BackgroundColor3 = color.alarma,
				BorderSizePixel = 0,
				ZIndex = 3,
				BackgroundTransparency = props.clock:map(function(now: number)
					return 0.3 + 0.7 * math.clamp((now - hit.at) / GameFeel.ZONE_FLASH_TIME, 0, 1)
				end),
			}, {
				Outline = e("UIStroke", {
					Color = color.alarma,
					Thickness = 2,
					Transparency = props.clock:map(function(now: number)
						return math.clamp((now - hit.at) / GameFeel.ZONE_FLASH_TIME, 0, 1)
					end),
				}),
			})
		end
	end
	local fillHeight = math.floor(SILHOUETTE_HEIGHT * fraction + 0.5)
	silhouette.Fill = e("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(SILHOUETTE_WIDTH, fillHeight),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 2,
	}, fill)
	if fraction > 0 and fraction < 1 then
		silhouette.Level = e("Frame", {
			Position = UDim2.fromOffset(0, SILHOUETTE_HEIGHT - fillHeight - 2),
			Size = UDim2.fromOffset(SILHOUETTE_WIDTH, 2),
			BackgroundColor3 = color.hudDanoReciente,
			BorderSizePixel = 0,
			ZIndex = 2,
		})
	end

	return e("Frame", {
		Size = UDim2.fromOffset(SILHOUETTE_WIDTH + Tokens.space.s8 + BAR_WIDTH, SILHOUETTE_HEIGHT),
		BackgroundTransparency = 1,
	}, {
		Silhouette = e("Frame", {
			Size = UDim2.fromOffset(SILHOUETTE_WIDTH, SILHOUETTE_HEIGHT),
			BackgroundTransparency = 1,
		}, silhouette),
		Hull = e("Frame", {
			Position = UDim2.fromOffset(SILHOUETTE_WIDTH + Tokens.space.s8, SILHOUETTE_HEIGHT - SEGMENT_HEIGHT),
			Size = UDim2.fromOffset(BAR_WIDTH, SEGMENT_HEIGHT),
			BackgroundTransparency = 1,
		}, bar),
	})
end

return IntegrityPanel
