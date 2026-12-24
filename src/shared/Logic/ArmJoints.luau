--!strict
--!native
-- The arm's joint limits as rules (Data/ArmLimits; docs/direccion-arte.md, "Armas a dos
-- manos"): how far past its limits a shoulder or a wrist is, where a wrist stops, and how near
-- or far the hinged elbow lets the wrist come to the shoulder. Plain numbers in radians, no
-- Roblox types, so Lune can test it; ArmPose measures the angles from the bones.
--
-- Signs, the same for both arms (ArmPose mirrors the left one): a shoulder `plane` of 0 is out
-- to the side, pi/2 straight ahead and -pi/2 straight back; `internal` turns the forearm toward
-- the body; `pronation` turns the palm down from the thigh; wrist `flexion` bends toward the
-- palm and `radial` toward the thumb.

local ArmLimits = require("../Data/ArmLimits")

local ArmJoints = {}

local SHOULDER = ArmLimits.SHOULDER
local WRIST = ArmLimits.WRIST
local RAD = math.pi / 180

-- Past `across` (or `behind`) the arm can only hang a little off the body: the most it may be
-- raised falls to `free` over this many degrees of plane, so the limit has no sudden edge.
local PLANE_FADE = 20

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

-- The highest the upper arm may be raised in `plane` (radians).
function ArmJoints.maxElevation(plane: number): number
	local p = plane / RAD
	local degrees: number
	if p >= 0 and p <= 90 then
		degrees = lerp(SHOULDER.abduction, SHOULDER.flexion, p / 90)
	elseif p > 90 then
		local edge = 90 + SHOULDER.across
		degrees = if p <= edge then SHOULDER.flexion else lerp(SHOULDER.flexion, SHOULDER.free, (p - edge) / PLANE_FADE)
	elseif p >= -90 then
		degrees = lerp(SHOULDER.abduction, SHOULDER.extension, -p / 90)
	else
		local edge = -90 - SHOULDER.behind
		degrees = if p >= edge
			then SHOULDER.extension
			else lerp(SHOULDER.extension, SHOULDER.free, (edge - p) / PLANE_FADE)
	end
	return math.max(degrees, SHOULDER.free) * RAD
end

-- How far (radians) a shoulder is past its limits: raised too far for its plane, or turned too
-- far about the upper arm. 0 inside them.
function ArmJoints.shoulderExcess(plane: number, elevation: number, internal: number): number
	local raised = math.max(0, elevation - ArmJoints.maxElevation(plane))
	local turned = math.max(0, internal - SHOULDER.internal * RAD, -SHOULDER.external * RAD - internal)
	return raised + turned
end

-- The nearest and farthest the wrist may be from the shoulder: the elbow bent fully
-- (ArmLimits.ELBOW) and straight.
function ArmJoints.elbowReach(upper: number, lower: number): (number, number)
	local bend = ArmLimits.ELBOW.flexion * RAD
	local near = math.sqrt(upper * upper + lower * lower + 2 * upper * lower * math.cos(bend))
	return near, upper + lower
end

-- The wrist's flexion and deviation stop on an ellipse: as far as each limit straight along
-- it, less on the diagonals. Returns how far (0 to 1 inside) the bend is toward that edge.
local function bendRatio(flexion: number, radial: number): number
	local f = flexion / ((if flexion >= 0 then WRIST.flexion else WRIST.extension) * RAD)
	local d = radial / ((if radial >= 0 then WRIST.radial else WRIST.ulnar) * RAD)
	return math.sqrt(f * f + d * d)
end

-- The wrist's angles moved onto its limits: the collar stops at pronation or supination and the
-- bend is pulled back toward straight onto the ellipse, keeping its direction.
function ArmJoints.clampWrist(pronation: number, flexion: number, radial: number): (number, number, number)
	local turned = math.clamp(pronation, -WRIST.supination * RAD, WRIST.pronation * RAD)
	local ratio = bendRatio(flexion, radial)
	if ratio <= 1 then
		return turned, flexion, radial
	end
	return turned, flexion / ratio, radial / ratio
end

-- How far (radians) a wrist is past its limits: the collar's overturn plus how far the bend
-- reaches past the ellipse. 0 inside them.
function ArmJoints.wristExcess(pronation: number, flexion: number, radial: number): number
	local turned, f, r = ArmJoints.clampWrist(pronation, flexion, radial)
	local over = math.sqrt((flexion - f) ^ 2 + (radial - r) ^ 2)
	return math.abs(pronation - turned) + over
end

-- How the shoulder girdle follows an arm whose upper arm points in `plane` at `elevation`
-- (ArmLimits.GIRDLE): how far it lifts the shoulder and how far it swings it forward (negative:
-- back), radians.
function ArmJoints.girdle(plane: number, elevation: number): (number, number)
	local g = ArmLimits.GIRDLE
	local lift = math.clamp(g.rhythm * (elevation - g.liftFrom * RAD), 0, g.lift * RAD)
	local raised = math.sin(math.clamp(elevation, 0, math.pi / 2))
	local swing = if plane >= 0 then g.rhythm * math.max(plane - g.protractFrom * RAD, 0) else g.rhythm * plane
	return lift, math.clamp(swing * raised, -g.retraction * RAD, g.protraction * RAD)
end

return ArmJoints
