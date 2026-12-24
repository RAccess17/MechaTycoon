--!strict
-- Direction of damage taken (docs/ui-ux.md, "Daño recibido: blob de dirección en el borde, 3 s";
-- docs/mockups/hud-cabina.html). Each mark is a direction frozen when the hit arrived: a glow on
-- the screen edge and a short arc around the reticle, both pointing at it, turning as the camera
-- turns and fading over GameFeel.DAMAGE_TIME. No distance and no silhouette, so it works the
-- same in PvP.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CameraFeel = require(ReplicatedStorage.Shared.Logic.CameraFeel)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local usePainter = require(script.Parent.Parent.Hooks.usePainter)

local e = React.createElement
local color = Tokens.color

export type DamageMark = { source: number, x: number, z: number, at: number }

export type Props = {
	marks: () -> { DamageMark }, -- asked on every frame
	forward: () -> (number, number), -- the camera's forward on the ground (X, Z), unit length
	clear: number?, -- HUD pixels the glow keeps from the top in the middle, where a monitor hangs
}

local GLOW_LENGTH = 220
local GLOW_DEPTH = 70
local MONITOR_HALF, MONITOR_EASE = 280, 120 -- HUD pixels: how far from the middle it keeps clear, and fades
local ARC_RADIUS = 84
local ARC_LENGTH = 52
local ARC_INNER_RADIUS = 76
local ARC_INNER_LENGTH = 36
local ARROW_RADIUS = 92

local PARTS: { [string]: { radius: number, size: UDim2, turn: number, clear: number } } = {
	Arc = { radius = ARC_RADIUS, size = UDim2.fromOffset(ARC_LENGTH, 5), turn = 0, clear = 0 },
	ArcInner = { radius = ARC_INNER_RADIUS, size = UDim2.fromOffset(ARC_INNER_LENGTH, 2), turn = 0, clear = 0.45 },
	Arrow = { radius = ARROW_RADIUS, size = UDim2.fromOffset(7, 7), turn = 45, clear = 0 },
}

-- A fixed set of marks painted each frame (Hooks/usePainter): made anew for each hit, they cost more than
-- the rest of the HUD while several rivals shoot at once (2026-12-24).
local function DamageDirection(props: Props)
	local ref = usePainter(function(set, now)
		local marks = props.marks()
		local fx, fz = props.forward()
		local camera = Workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
		local halfH = Tokens.REFERENCE_HEIGHT / 2
		local halfW = halfH * viewport.X / math.max(viewport.Y, 1)
		for index = 1, GameFeel.DAMAGE_MARKS do
			local mark = marks[index]
			local fade = if mark then math.clamp((now - mark.at) / GameFeel.DAMAGE_TIME, 0, 1) else 1
			local name = "Mark" .. index
			set(name, "Visible", fade < 1)
			if mark == nil or fade >= 1 then
				continue
			end
			local angle = CameraFeel.screenAngle(fx, fz, mark.x, mark.z)
			local ex, ey = CameraFeel.edgePoint(angle, halfW, halfH)
			if ey <= -halfH + 1 then
				ey += (props.clear or 0) * math.clamp((MONITOR_HALF + MONITOR_EASE - math.abs(ex)) / MONITOR_EASE, 0, 1)
			end
			local sin, cos, turn = math.sin(angle), math.cos(angle), math.deg(angle)
			local inward = GLOW_DEPTH / 2
			local glow = name .. "Glow"
			set(glow, "Position", UDim2.new(0.5, ex - sin * inward, 0.5, ey + cos * inward))
			set(glow, "Rotation", turn)
			set(glow, "BackgroundTransparency", fade)
			for part, look in PARTS do
				local piece = name .. part
				set(piece, "Position", UDim2.new(0.5, sin * look.radius, 0.5, -cos * look.radius))
				set(piece, "Rotation", turn + look.turn)
				set(piece, "BackgroundTransparency", 1 - (1 - look.clear) * (1 - fade))
			end
		end
	end)
	local children: { [string]: any } = {}
	for index = 1, GameFeel.DAMAGE_MARKS do
		local name = "Mark" .. index
		local pieces: { [string]: any } = {
			Glow = e("Frame", {
				ref = ref(name .. "Glow"),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(GLOW_LENGTH, GLOW_DEPTH),
				BackgroundColor3 = color.alarma,
				BorderSizePixel = 0,
			}, {
				-- Solid on the screen edge, clear toward the center.
				Fade = e("UIGradient", {
					Rotation = 90,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.25),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}),
			}),
		}
		for part, look in PARTS do
			pieces[part] = e("Frame", {
				ref = ref(name .. part),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = look.size,
				BackgroundColor3 = color.alarma,
				BorderSizePixel = 0,
			})
		end
		children[name] = e("Frame", {
			ref = ref(name),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
		}, pieces)
	end
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, children)
end

return DamageDirection
