--!strict
-- Cockpit camera feel, pure (docs/combate-controles.md, "Mareo"; docs/direccion-arte.md,
-- "Reglas de peso"): step sway, shake and the screen direction of damage taken. Plain numbers,
-- so Lune can test it; the camera turns them into CFrames.

local CameraFeel = {}

export type Steps = { travelled: number }

function CameraFeel.newSteps(): Steps
	return { travelled = 0 }
end

-- Advances the steps by `distance` studs on the ground. Returns the vertical sway (0 at each
-- foot strike, down to -bob mid-step: the cusp is the weight landing) and whether a foot struck.
-- `pace` is 0 to 1, the share of full run speed, and scales the sway.
function CameraFeel.step(steps: Steps, distance: number, stride: number, bob: number, pace: number): (number, boolean)
	local before = math.floor(steps.travelled / stride)
	steps.travelled += distance
	local phase = steps.travelled / stride
	local struck = math.floor(phase) > before
	return -bob * math.clamp(pace, 0, 1) * math.abs(math.sin(math.pi * phase)), struck
end

-- The weapon's sway while running, at the current step: side goes from -1 (left) to 1 (right)
-- and swaps side every stride, out at mid-step and centered on each foot strike; dip goes from 0
-- to 1 with the same cusp as the camera's sway.
function CameraFeel.runSway(steps: Steps, stride: number): (number, number)
	local s = math.sin(math.pi * steps.travelled / stride)
	return s, math.abs(s)
end

-- Moves `current` toward `target` by an exponential ease at `rate` per second.
function CameraFeel.ease(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

export type Shake = { trauma: number, time: number }

function CameraFeel.newShake(): Shake
	return { trauma = 0, time = 0 }
end

function CameraFeel.addTrauma(shake: Shake, amount: number)
	shake.trauma = math.clamp(shake.trauma + amount, 0, 1)
end

-- Decays the shake by `dt` and returns its offset: right and up (in units of the full offset,
-- -1 to 1) and roll (-1 to 1). The offset grows with trauma squared, so small shakes stay small.
-- Sums of sines at unrelated rates: smooth, not periodic to the eye, and the same on every run.
function CameraFeel.shake(shake: Shake, dt: number, decay: number): (number, number, number)
	shake.time += dt
	shake.trauma = math.max(0, shake.trauma - decay * dt)
	local k = shake.trauma * shake.trauma
	local t = shake.time
	local x = (math.sin(t * 37.1) + math.sin(t * 61.7 + 1.3)) / 2
	local y = (math.sin(t * 43.3 + 2.1) + math.sin(t * 71.9 + 0.4)) / 2
	local r = (math.sin(t * 29.3 + 0.7) + math.sin(t * 53.1 + 2.9)) / 2
	return x * k, y * k, r * k
end

-- Trauma from landing at `fallSpeed` studs/s: nothing below `min`, `full` at `fullSpeed` and above.
function CameraFeel.landing(fallSpeed: number, min: number, fullSpeed: number, full: number): number
	return full * math.clamp((fallSpeed - min) / (fullSpeed - min), 0, 1)
end

-- Screen angle of a direction on the ground, clockwise from the top of the screen: 0 ahead,
-- pi/2 to the right, pi behind. (fx, fz) is the camera's forward and (dx, dz) the direction to
-- the source, both on the ground plane, in world X and Z.
function CameraFeel.screenAngle(fx: number, fz: number, dx: number, dz: number): number
	-- Right of forward (fx, fz) on the ground is (-fz, fx) in Roblox's right-handed world, Y up.
	local right = -fz * dx + fx * dz
	local ahead = fx * dx + fz * dz
	return math.atan2(right, ahead)
end

-- Where a ray from the center at screen angle `angle` leaves a box of half size (hw, hh), as an
-- offset from the center (x right, y down).
function CameraFeel.edgePoint(angle: number, hw: number, hh: number): (number, number)
	local sx, sy = math.sin(angle), -math.cos(angle)
	local scale = math.min(
		if math.abs(sx) > 1e-9 then hw / math.abs(sx) else math.huge,
		if math.abs(sy) > 1e-9 then hh / math.abs(sy) else math.huge
	)
	return sx * scale, sy * scale
end

return CameraFeel
