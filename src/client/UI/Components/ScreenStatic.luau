--!strict
-- Interference on the main screen after a heavy blow (docs/direccion-arte.md, "Daño en la cabina"): a few
-- torn bands that jump for a moment, away from the crosshair, and fade with the blow. Never a flash of
-- the whole view: it must not hide the fight nor hurt whoever is sensitive to light.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CockpitShock = require(ReplicatedStorage.Shared.Logic.CockpitShock)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	clock: any, -- binding of os.clock()
	shock: CockpitShock.State,
	bands: number,
	fine: boolean?, -- on a monitor's glass: thicker to its size, and over all of it
}

local STEP = 0.07 -- seconds each band stays in a place
local CLEAR_FROM, CLEAR_TO = 0.38, 0.62 -- of the height, kept clear around the crosshair

-- The same number for a band and a step, from 0 to 1.
local function noise(index: number, step: number, salt: number): number
	local value = math.sin(index * 127.1 + step * 311.7 + salt * 74.7) * 43758.5453
	return value - math.floor(value)
end

local function ScreenStatic(props: Props)
	local children: { [string]: any } = {}
	for index = 1, props.bands do
		local function at(now: number): number
			return math.floor(now / STEP + index * 0.37)
		end
		children["Band" .. index] = e("Frame", {
			BorderSizePixel = 0,
			BackgroundColor3 = if index % 3 == 0 then color.cristalSombra else color.hudDanoReciente,
			Position = props.clock:map(function(now: number)
				local step = at(now)
				local y = noise(index, step, 1)
				if not props.fine then
					-- Above or below the middle, never on it.
					y = if y < 0.5 then y * 2 * CLEAR_FROM else CLEAR_TO + (y - 0.5) * 2 * (1 - CLEAR_TO)
				end
				return UDim2.fromScale(noise(index, step, 2) * 0.7 - 0.1, y)
			end),
			Size = props.clock:map(function(now: number)
				local step = at(now)
				local thick = if props.fine then 2 + noise(index, step, 3) * 9 else 1 + noise(index, step, 3) * 5
				return UDim2.new(0.15 + noise(index, step, 4) * 0.6, 0, 0, thick)
			end),
			BackgroundTransparency = props.clock:map(function(now: number)
				local level = CockpitShock.level(props.shock, now)
				if level <= 0.02 or noise(index, at(now), 5) > 0.35 + level then
					return 1
				end
				return 1 - (if props.fine then 0.75 else 0.32) * math.min(level * 1.6, 1)
			end),
		})
	end
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = if props.fine then 4 else 0,
	}, children)
end

return ScreenStatic
