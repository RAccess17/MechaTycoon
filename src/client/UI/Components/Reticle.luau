--!strict
-- Cockpit reticle with the hit marker (docs/combate-controles.md, "Sensación": "Marcador de
-- acierto ... distinto para el punto débil"; docs/mockups/hud-cabina.html). A center dot, four
-- ticks, and when the server confirms a hit, four diagonal marks that fade in
-- GameFeel.HIT_MARKER_TIME: longer and in `alarma` on a weak spot (Cabina or Núcleo).
-- The ticks stand at the real spread of the next shot: they open as the weapon fires and close as it rests
-- (Weapons.Bloom; RAccess17, 2026-12-24), painted on each frame (Hooks/usePainter). A shotgun draws its whole cone,
-- four arcs, and after a
-- shot a mark for each pellet where it went: lit if it struck, `alarma` on a weak spot, dim if not
-- (asked by RAccess17 on 2026-12-22).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local usePainter = require(script.Parent.Parent.Hooks.usePainter)

local e = React.createElement
local color = Tokens.color

export type Pellet = { x: number, y: number, hit: boolean, weakSpot: boolean } -- radians off the center
export type Pellets = { at: number, list: { Pellet } }
export type HitConfirm = { at: number, weakSpot: boolean }

export type Props = {
	clock: any, -- binding of os.clock() (Hooks/useClock)
	hit: HitConfirm?,
	kill: number?, -- os.clock() of the last kill the server confirmed
	cone: boolean, -- a shotgun: draws all of it
	pellets: Pellets?, -- where the last shot's went
	-- HUD pixels from the center to `degrees` off it at this zoom; without them, to the edge of the cone now.
	radius: (degrees: number?) -> number,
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
local ARC_STEP = ARC_SPAN / ARC_PIECES
local GLIDE = 30 -- 1/s: how fast the ticks follow the cone
local TICKS: { [string]: Vector2 } = {
	Up = Vector2.new(0, -1),
	Down = Vector2.new(0, 1),
	Left = Vector2.new(-1, 0),
	Right = Vector2.new(1, 0),
}
local ARCS: { [string]: number } = {} -- each bar of the cone's arcs, and its angle
for quarter = 0, 3 do
	for index = 1, ARC_PIECES do
		ARCS[`Arc{quarter}_{index}`] = math.rad(45 + 90 * quarter) + (index - (ARC_PIECES + 1) / 2) * ARC_STEP
	end
end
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
	local eased = React.useRef({ radius = -1, at = 0 }).current :: any
	local ref = usePainter(function(set, now)
		-- The simulation opens it a step at a time: it glides between them.
		local want = props.radius()
		local radius = if eased.radius < 0
			then want
			else eased.radius + (want - eased.radius) * (1 - math.exp(-GLIDE * (now - eased.at)))
		eased.radius, eased.at = radius, now
		local gap = math.round(math.max(TICK_GAP, radius) * 2) / 2 + TICK_LENGTH / 2
		for name, way in TICKS do
			set(name, "Position", UDim2.new(0.5, way.X * gap, 0.5, way.Y * gap))
		end
		if props.cone then
			local shown = math.round(radius * 2) / 2
			local length = 2 * shown * math.tan(ARC_STEP / 2) + 1
			for name, angle in ARCS do
				set(name, "Position", UDim2.new(0.5, math.cos(angle) * shown, 0.5, math.sin(angle) * shown))
				set(name, "Size", UDim2.fromOffset(length, 2))
			end
		end
	end)
	local children: { [string]: any } = { Center = bar(0, 0, 3, 3) }
	for name, way in TICKS do
		local across = way.X ~= 0
		children[name] =
			bar(0, 0, if across then TICK_LENGTH else 2, if across then 2 else TICK_LENGTH, { ref = ref(name) })
	end
	if props.cone then
		for name, angle in ARCS do
			children[name] = bar(0, 0, 0, 2, { Rotation = math.deg(angle) + 90, ref = ref(name) })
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
				bar(props.radius(math.deg(pellet.x)), -props.radius(math.deg(pellet.y)), size, size, {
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
