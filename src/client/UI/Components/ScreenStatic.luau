--!strict
-- Interference on the main screen after a heavy blow (docs/direccion-arte.md, "Daño en la cabina"): a few
-- torn bands that jump for a moment, away from the crosshair, and fade with the blow. Never a flash of
-- the whole view: it must not hide the fight nor hurt whoever is sensitive to light.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CockpitShock = require(ReplicatedStorage.Shared.Logic.CockpitShock)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local usePainter = require(script.Parent.Parent.Hooks.usePainter)

local e = React.createElement
local color = Tokens.color

export type Props = {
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
	local fine = props.fine
	local names: { string } = {}
	for index = 1, props.bands do
		names[index] = "Band" .. index
	end
	local ref = usePainter(function(set, now)
		local level = CockpitShock.level(props.shock, now)
		-- Nothing to draw, nor to work out, all the time between two heavy blows.
		set("Bands", "Visible", level > 0.02)
		if level <= 0.02 then
			return
		end
		for index, name in names do
			local step = math.floor(now / STEP + index * 0.37)
			local shown = noise(index, step, 5) <= 0.35 + level
			set(name, "Visible", shown)
			if not shown then
				continue
			end
			local y = noise(index, step, 1)
			if not fine then
				-- Above or below the middle, never on it.
				y = if y < 0.5 then y * 2 * CLEAR_FROM else CLEAR_TO + (y - 0.5) * 2 * (1 - CLEAR_TO)
			end
			local thick = if fine then 2 + noise(index, step, 3) * 9 else 1 + noise(index, step, 3) * 5
			set(name, "Position", UDim2.fromScale(noise(index, step, 2) * 0.7 - 0.1, y))
			set(name, "Size", UDim2.new(0.15 + noise(index, step, 4) * 0.6, 0, 0, thick))
			set(name, "BackgroundTransparency", 1 - (if fine then 0.75 else 0.32) * math.min(level * 1.6, 1))
		end
	end)
	local children: { [string]: any } = {}
	for index, name in names do
		children[name] = e("Frame", {
			ref = ref(name),
			BorderSizePixel = 0,
			BackgroundColor3 = if index % 3 == 0 then color.cristalSombra else color.hudDanoReciente,
			Visible = false,
		})
	end
	return e("Frame", {
		ref = ref("Bands"),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = false,
		ZIndex = if fine then 4 else 0,
	}, children)
end

-- It moves by itself: the HUD redrawing around it does not touch it.
return React.memo(ScreenStatic :: any) :: any
