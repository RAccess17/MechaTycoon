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

local e = React.createElement
local color = Tokens.color

export type DamageMark = { source: number, x: number, z: number, at: number }

export type Props = {
	clock: any, -- binding of os.clock() (Hooks/useClock)
	marks: { DamageMark },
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

-- A mark's state this frame: its screen angle, where it meets the screen edge and its fade.
type Placement = { angle: number, ex: number, ey: number, fade: number }

local function Mark(props: { clock: any, mark: DamageMark, forward: () -> (number, number), clear: number? })
	local mark = props.mark
	-- One map gives everything the mark needs this frame: its angle, edge point and fade.
	local frame = props.clock:map(function(now: number): Placement
		local fx, fz = props.forward()
		local angle = CameraFeel.screenAngle(fx, fz, mark.x, mark.z)
		local camera = Workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
		local halfH = Tokens.REFERENCE_HEIGHT / 2
		local halfW = halfH * viewport.X / math.max(viewport.Y, 1)
		local ex, ey = CameraFeel.edgePoint(angle, halfW, halfH)
		if ey <= -halfH + 1 then
			ey += (props.clear or 0) * math.clamp((MONITOR_HALF + MONITOR_EASE - math.abs(ex)) / MONITOR_EASE, 0, 1)
		end
		local fade = math.clamp((now - mark.at) / GameFeel.DAMAGE_TIME, 0, 1)
		return { angle = angle, ex = ex, ey = ey, fade = fade }
	end)
	local function along(radius: number)
		return frame:map(function(f: Placement)
			return UDim2.new(0.5, math.sin(f.angle) * radius, 0.5, -math.cos(f.angle) * radius)
		end)
	end
	local rotation = frame:map(function(f: Placement)
		return math.deg(f.angle)
	end)
	local function fadeFrom(base: number)
		return frame:map(function(f: Placement)
			return 1 - (1 - base) * (1 - f.fade)
		end)
	end
	return e(React.Fragment, nil, {
		Glow = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = frame:map(function(f: Placement)
				local inward = GLOW_DEPTH / 2
				return UDim2.new(0.5, f.ex - math.sin(f.angle) * inward, 0.5, f.ey + math.cos(f.angle) * inward)
			end),
			Size = UDim2.fromOffset(GLOW_LENGTH, GLOW_DEPTH),
			Rotation = rotation,
			BackgroundColor3 = color.alarma,
			BackgroundTransparency = fadeFrom(0),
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
		Arc = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = along(ARC_RADIUS),
			Size = UDim2.fromOffset(ARC_LENGTH, 5),
			Rotation = rotation,
			BackgroundColor3 = color.alarma,
			BackgroundTransparency = fadeFrom(0),
			BorderSizePixel = 0,
		}),
		ArcInner = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = along(ARC_INNER_RADIUS),
			Size = UDim2.fromOffset(ARC_INNER_LENGTH, 2),
			Rotation = rotation,
			BackgroundColor3 = color.alarma,
			BackgroundTransparency = fadeFrom(0.45),
			BorderSizePixel = 0,
		}),
		Arrow = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = along(ARROW_RADIUS),
			Size = UDim2.fromOffset(7, 7),
			Rotation = frame:map(function(f: Placement)
				return math.deg(f.angle) + 45
			end),
			BackgroundColor3 = color.alarma,
			BackgroundTransparency = fadeFrom(0),
			BorderSizePixel = 0,
		}),
	})
end

local function DamageDirection(props: Props)
	local children: { [string]: any } = {}
	for _, mark in props.marks do
		children[`Mark{mark.source}_{mark.at}`] =
			e(Mark, { clock = props.clock, mark = mark, forward = props.forward, clear = props.clear })
	end
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, children)
end

return DamageDirection
