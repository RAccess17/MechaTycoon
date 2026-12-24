--!strict
-- Molten thermite splashed on the big screen while the own Frame burns (docs/ui-ux.md; RAccess17, 2026-12-24):
-- stains around the edges, never over the middle, that run down it slowly and cool to nothing when it is
-- over. Drawn on the glass behind the cockpit (CockpitScreens.view), so the posts and monitors stay clean
-- and the arms are seen through it. They are drops, so these are the HUD's only round shapes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	clock: any, -- binding of os.clock()
	at: number, -- when it began
	cooledAt: number?, -- when it stopped burning
}

-- Where each one is, shares of the glass, and how wide, pixels of its canvas. Off the meters at the bottom.
local SPOTS = {
	{ x = 0.09, y = 0.44, size = 120 },
	{ x = 0.1, y = 0.7, size = 170 },
	{ x = 0.17, y = 0.83, size = 70 },
	{ x = 0.91, y = 0.66, size = 165 },
	{ x = 0.92, y = 0.4, size = 105 },
	{ x = 0.84, y = 0.8, size = 80 },
	{ x = 0.72, y = 0.09, size = 95 },
	{ x = 0.28, y = 0.1, size = 80 },
}
-- From the edge in: each layer is the same drops, this many pixels narrower, so the small ones have no heart and
-- the big ones share one.
local LAYERS = {
	{ tone = color.termitaBorde, inset = 0 },
	{ tone = color.termita, inset = 9 },
	{ tone = color.termitaBrillo, inset = 30 },
	{ tone = color.termitaNucleo, inset = 52 },
}
local LOBES = 13 -- drops run together into each stain
local SPLASH = 7 -- loose ones around it
local RUNS = 2 -- that run down from each
local RUN = 150 -- pixels the longest one goes
local RUN_TIME = 7 -- seconds
local STEPS = 10 -- a second: the glass is drawn again at each one, not on every frame
local COME = 0.12 -- seconds it takes to splash
local CLEAR = 0.08 -- transparency while it burns
local SEED = 7

type Drop = { x: number, y: number, wide: number, runs: number }

-- The drops of a stain `size` pixels wide, from its middle: a lumpy mass that sags, and splashes around it.
local function stain(random: Random, size: number): { Drop }
	local drops: { Drop } = {}
	for _ = 1, LOBES do
		local way, out = random:NextNumber(0, 2 * math.pi), size * 0.42 * math.sqrt(random:NextNumber())
		local near = 1 - out / size
		table.insert(drops, {
			x = math.cos(way) * out,
			y = math.sin(way) * out * 1.25 + size * 0.08,
			wide = size * near * random:NextNumber(0.3, 0.72),
			runs = 0,
		})
	end
	for _ = 1, SPLASH do
		local way, out = random:NextNumber(0, 2 * math.pi), size * random:NextNumber(0.6, 1.25)
		table.insert(drops, {
			x = math.cos(way) * out,
			y = math.sin(way) * out,
			wide = random:NextNumber(5, 8 + size * 0.09),
			runs = 0,
		})
	end
	for _ = 1, RUNS do
		table.insert(drops, {
			x = size * random:NextNumber(-0.36, 0.36),
			y = size * 0.15,
			wide = math.max(size * random:NextNumber(0.09, 0.15), 11),
			runs = RUN * random:NextNumber(0.35, 1),
		})
	end
	return drops
end

local function ThermiteGlass(props: Props)
	local drops = React.useMemo(function()
		local random = Random.new(SEED)
		local children: { [string]: any } = {}
		for index, spot in SPOTS do
			for number, each in stain(random, spot.size) do
				for order, layer in LAYERS do
					-- A run is thin: its heart is nearer its edge.
					local wide = if each.runs > 0 then each.wide - layer.inset * 0.45 else each.wide - layer.inset
					if wide < 3 then
						break
					end
					children[`Drop{index}_{number}_{order}`] = e("Frame", {
						AnchorPoint = Vector2.new(0.5, if each.runs > 0 then 0 else 0.5),
						Position = UDim2.new(spot.x, each.x, spot.y, each.y),
						Size = if each.runs > 0
							then props.clock:map(function(now: number)
								local t = math.floor((now - props.at) * STEPS) / STEPS / RUN_TIME
								local ran = 1 - (1 - math.clamp(t, 0, 1)) ^ 2
								return UDim2.fromOffset(
									wide,
									spot.size * 0.35 + each.runs * ran - (each.wide - wide) / 2
								)
							end)
							else UDim2.fromOffset(wide, wide),
						BackgroundColor3 = layer.tone,
						BorderSizePixel = 0,
						ZIndex = order,
					}, { Round = e("UICorner", { CornerRadius = UDim.new(1, 0) }) })
				end
			end
		end
		return children
	end, { props.at })

	local cooledAt = props.cooledAt
	local function cold(now: number): number
		return if cooledAt then math.clamp((now - cooledAt) / GameFeel.THERMITE_COOL, 0, 1) else 0
	end
	return e("CanvasGroup", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		-- It darkens first, and only then lets go.
		GroupColor3 = props.clock:map(function(now: number)
			return Color3.new(1, 1, 1):Lerp(color.acero500, math.min(cold(now) * 2, 1))
		end),
		GroupTransparency = props.clock:map(function(now: number)
			local come = math.clamp((now - props.at) / COME, 0, 1)
			return 1 - (1 - CLEAR) * come * (1 - cold(now) ^ 2)
		end),
	}, drops)
end

return ThermiteGlass
