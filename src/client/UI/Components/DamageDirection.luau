--!strict
-- Direction of damage taken (docs/ui-ux.md, "Daño recibido"; asked for by RAccess17 on 2026-12-24, from a sketch
-- of theirs): a single ring around the crosshair, cut in quadrants, for everything that hits. The ways damage
-- comes from light it, a longer and thicker arc the more it hurt, with a triangle over each one; two close ones
-- make one arc. It turns with the camera and fades over GameFeel.DAMAGE_TIME. Only a direction, so it works
-- the same in PvP.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DamageRing = require(ReplicatedStorage.Shared.Logic.DamageRing)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local usePainter = require(script.Parent.Parent.Hooks.usePainter)

local e = React.createElement
local color = Tokens.color

export type Props = {
	ways: () -> { DamageRing.Way }, -- asked on every frame
}

local RADIUS = 150
local PIECES = 48 -- of the whole ring; the one on each quadrant's border is left out
local PER_QUADRANT = PIECES / 4
local THIN, THICK = 4, 13
local LONG = 2 * RADIUS * math.tan(math.pi / PIECES) - 2
local HEAD_LEAST, HEAD_MOST = 28, 48 -- how tall the triangles are
local HEAD_WIDE = 0.8 -- and how wide, of that
local HEAD_GAP = 2

-- A quadrant's border falls on a piece: ahead, right, behind and left each run from one 45 degree line to the next.
local ANGLES: { number } = {}
for index = 0, PIECES - 1 do
	if index % PER_QUADRANT ~= PER_QUADRANT / 2 then
		table.insert(ANGLES, index * 2 * math.pi / PIECES)
	end
end

-- Half of a triangle, cut along its diagonal by a gradient: a taller one than wide, so it reads at any turn.
local CUT = math.deg(math.atan(HEAD_WIDE / 2))
local function Half(props: { paint: any, left: boolean })
	return e("Frame", {
		ref = props.paint,
		Position = UDim2.fromScale(if props.left then 0 else 0.5, 0),
		Size = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = color.alarma,
		BorderSizePixel = 0,
	}, {
		Cut = e("UIGradient", {
			Rotation = if props.left then CUT else 180 - CUT,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.49, 1),
				NumberSequenceKeypoint.new(0.51, 0),
				NumberSequenceKeypoint.new(1, 0),
			}),
		}),
	})
end

local function DamageDirection(props: Props)
	local ref = usePainter(function(set, now)
		local ways = props.ways()
		set("All", "Visible", #ways > 0)
		if #ways == 0 then
			return
		end
		for index, angle in ANGLES do
			local name = "Arc" .. index
			local lit, thick = DamageRing.lit(ways, angle)
			set(name, "Visible", lit > 0)
			if lit > 0 then
				set(name, "BackgroundTransparency", 1 - lit)
				set(name, "Size", UDim2.fromOffset(LONG, math.round(THIN + (THICK - THIN) * thick)))
			end
		end
		for index = 1, GameFeel.DAMAGE_WAYS do
			local name = "Head" .. index
			local way = ways[index]
			set(name, "Visible", way ~= nil)
			if way then
				-- It jumps out as each hit lands.
				local fresh = math.max(1 - (now - way.at) / 0.18, 0)
				local size = HEAD_LEAST + (HEAD_MOST - HEAD_LEAST) * way.size
				local out = RADIUS + THICK + HEAD_GAP + size * 0.35 + fresh * 6
				set(name, "Position", UDim2.new(0.5, math.sin(way.angle) * out, 0.5, -math.cos(way.angle) * out))
				set(name, "Rotation", math.deg(way.angle))
				set(name, "Size", UDim2.fromOffset(math.round(size * HEAD_WIDE), math.round(size)))
				set(name .. "Left", "BackgroundTransparency", 1 - way.alpha)
				set(name .. "Right", "BackgroundTransparency", 1 - way.alpha)
			end
		end
	end)
	local children: { [string]: any } = {}
	for index, angle in ANGLES do
		local name = "Arc" .. index
		children[name] = e("Frame", {
			ref = ref(name),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.sin(angle) * RADIUS, 0.5, -math.cos(angle) * RADIUS),
			Rotation = math.deg(angle),
			Size = UDim2.fromOffset(LONG, THIN),
			BackgroundColor3 = color.alarma,
			BorderSizePixel = 0,
			Visible = false,
		})
	end
	for index = 1, GameFeel.DAMAGE_WAYS do
		local name = "Head" .. index
		children[name] = e("Frame", {
			ref = ref(name),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = false,
		}, {
			Left = e(Half, { paint = ref(name .. "Left"), left = true }),
			Right = e(Half, { paint = ref(name .. "Right"), left = false }),
		})
	end
	return e("Frame", {
		ref = ref("All"),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, children)
end

return DamageDirection
