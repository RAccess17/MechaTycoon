--!strict
-- Cockpit reticle with the hit marker (docs/combate-controles.md, "Sensación": "Marcador de
-- acierto ... distinto para el punto débil"; docs/mockups/hud-cabina.html). A center dot, four
-- ticks, and when the server confirms a hit, four diagonal marks that fade in
-- GameFeel.HIT_MARKER_TIME: longer and in `alarma` on a weak spot (Cabina or Núcleo).
-- The ticks stand at the weapon's real spread. A shotgun draws its whole cone, four arcs, and after a
-- shot a mark for each pellet where it went: lit if it struck, `alarma` on a weak spot, dim if not
-- (asked by RAccess17 on 2026-12-22).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Pellet = { x: number, y: number, hit: boolean, weakSpot: boolean } -- radians off the center
export type Pellets = { at: number, list: { Pellet } }
export type HitConfirm = { at: number, weakSpot: boolean }

export type Props = {
	clock: any, -- binding of os.clock() (Hooks/useClock)
	hit: HitConfirm?,
	kill: number?, -- os.clock() of the last kill the server confirmed
	spread: number, -- degrees, radius of the weapon's cone
	cone: boolean, -- a shotgun: draws all of it
	pellets: Pellets?, -- where the last shot's went
	perTangent: number, -- HUD pixels from the center for a tangent of 1: the camera's zoom
}

local TICK_GAP = Tokens.space.s8 -- from the center to the first pixel of a tick
local TICK_LENGTH = Tokens.space.s8
local MARK_RADIUS = Tokens.space.s16
local MARK_LENGTH = 10
local MARK_LENGTH_WEAK = 14
local KILL_RADIUS = Tokens.space.s24
local KILL_LENGTH = Tokens.space.s24
local ARC_PIECES = 5 -- bars in each of the cone's four arcs
local ARC_SPAN = math.rad(56)
local PELLET_HIT = 6
local PELLET_MISS = 4
local MISS_FAINT = 0.35 -- transparency a miss starts from

local function bar(x: number, y: number, w: number, h: number, props: { [string]: any }?)
	local element = {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x, 0.5, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color.luzCabina,
		BorderSizePixel = 0,
	}
	for key, value in props or {} do
		element[key] = value
	end
	return e("Frame", element)
end

local function Reticle(props: Props)
	local hit = props.hit
	local radius = math.tan(math.rad(props.spread)) * props.perTangent
	local gap = math.max(TICK_GAP, radius)
	local children: { [string]: any } = {
		Center = bar(0, 0, 3, 3),
		Up = bar(0, -(gap + TICK_LENGTH / 2), 2, TICK_LENGTH),
		Down = bar(0, gap + TICK_LENGTH / 2, 2, TICK_LENGTH),
		Left = bar(-(gap + TICK_LENGTH / 2), 0, TICK_LENGTH, 2),
		Right = bar(gap + TICK_LENGTH / 2, 0, TICK_LENGTH, 2),
	}
	if props.cone then
		local step = ARC_SPAN / ARC_PIECES
		local length = 2 * radius * math.tan(step / 2) + 1
		for quarter = 0, 3 do
			for index = 1, ARC_PIECES do
				local angle = math.rad(45 + 90 * quarter) + (index - (ARC_PIECES + 1) / 2) * step
				children[`Arc{quarter}_{index}`] = bar(
					math.cos(angle) * radius,
					math.sin(angle) * radius,
					length,
					2,
					{ Rotation = math.deg(angle) + 90 }
				)
			end
		end
	end
	local pellets = props.pellets
	if pellets and props.cone then
		local fade = props.clock:map(function(now: number)
			return math.clamp((now - pellets.at) / GameFeel.PELLET_MARK_TIME, 0, 1) ^ 2
		end)
		local dim = fade:map(function(gone: number)
			return MISS_FAINT + (1 - MISS_FAINT) * gone
		end)
		for index, pellet in pellets.list do
			local size = if pellet.hit then PELLET_HIT else PELLET_MISS
			children[`Pellet{index}`] =
				bar(math.tan(pellet.x) * props.perTangent, -math.tan(pellet.y) * props.perTangent, size, size, {
					ZIndex = 2,
					BackgroundColor3 = if not pellet.hit
						then color.hudContorno
						elseif pellet.weakSpot then color.alarma
						else color.hudDanoReciente,
					BackgroundTransparency = if pellet.hit then fade else dim,
				})
		end
	end
	if hit then
		local fade = props.clock:map(function(now: number)
			return math.clamp((now - hit.at) / GameFeel.HIT_MARKER_TIME, 0, 1)
		end)
		local length = if hit.weakSpot then MARK_LENGTH_WEAK else MARK_LENGTH
		local d = (MARK_RADIUS + length / 2) / math.sqrt(2)
		for i, corner in { { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } } do
			children["Mark" .. i] = bar(corner[1] * d, corner[2] * d, 2, length, {
				Rotation = if corner[1] * corner[2] > 0 then -45 else 45,
				BackgroundColor3 = if hit.weakSpot then color.alarma else color.luzCabina,
				BackgroundTransparency = fade,
			})
		end
	end
	-- A kill: four long marks further out, in `alarma`, that fade over GameFeel.KILL_MARKER_TIME.
	local kill = props.kill
	if kill then
		local fade = props.clock:map(function(now: number)
			return math.clamp((now - kill) / GameFeel.KILL_MARKER_TIME, 0, 1)
		end)
		local d = (KILL_RADIUS + KILL_LENGTH / 2) / math.sqrt(2)
		for i, corner in { { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } } do
			children["Kill" .. i] = bar(corner[1] * d, corner[2] * d, 3, KILL_LENGTH, {
				Rotation = if corner[1] * corner[2] > 0 then -45 else 45,
				BackgroundColor3 = color.alarma,
				BackgroundTransparency = fade,
			})
		end
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Tokens.space.s48 * 2, Tokens.space.s48 * 2),
		BackgroundTransparency = 1,
	}, children)
end

return Reticle
