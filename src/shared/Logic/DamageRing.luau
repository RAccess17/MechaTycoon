--!strict
-- Where the damage of the last moments came from (docs/ui-ux.md, "Daño recibido"; RAccess17, 2026-12-24): one
-- ring for all of it and not a mark for each hit. Hits from about the same way add up; each way is a direction
-- on the ground frozen when it was struck, so it never follows whoever shot. Pure functions, tested with Lune
-- (tests/DamageRing.spec.luau).

local CameraFeel = require("./CameraFeel")
local GameFeel = require("../Data/GameFeel")

local DamageRing = {}

-- `share`: of the whole Frame (shield and hull) that came this way, as it stood `at`. `y` is how high it came
-- from for each stud on the ground. `hidden`: its last hit came from out of the view.
export type Mark = { x: number, y: number, z: number, share: number, at: number, hidden: boolean }
export type State = { marks: { Mark } }

-- How a mark shows: its angle on the ground from the camera's (0 ahead, clockwise), how strong it is and how
-- faded. `out`: struck from out of the view and still there, the pilot has not seen who. One seen as it struck
-- and left behind by turning is not (RAccess17, 2026-12-24).
export type Way = {
	angle: number,
	size: number,
	alpha: number,
	at: number,
	out: boolean,
	x: number,
	y: number,
	z: number,
}

local SAME = math.cos(math.rad(GameFeel.DAMAGE_MERGE))

function DamageRing.new(): State
	return { marks = {} }
end

-- What is left of a mark's damage at `now`: it keeps adding up under fire and drains without it.
local function left(mark: Mark, now: number): number
	return mark.share * 0.5 ^ (math.max(now - mark.at, 0) / GameFeel.DAMAGE_HALF)
end

-- `share` of the Frame came from the way (x, z), of unit length on the ground, and `y` up.
function DamageRing.add(state: State, x: number, y: number, z: number, share: number, now: number, hidden: boolean)
	local kept: { Mark } = {}
	local near: Mark?, nearest = nil, SAME
	for _, mark in state.marks do
		if now - mark.at < GameFeel.DAMAGE_TIME then
			table.insert(kept, mark)
			local close = mark.x * x + mark.z * z
			if close >= nearest then
				near, nearest = mark, close
			end
		end
	end
	if near then
		-- The newest hit says where it is now: its shooter may be walking.
		near.share, near.at = left(near, now) + share, now
		near.x, near.y, near.z, near.hidden = x, y, z, hidden
	else
		table.insert(kept, { x = x, y = y, z = z, share = share, at = now, hidden = hidden })
	end
	while #kept > GameFeel.DAMAGE_WAYS do
		local least, index = math.huge, 1
		for i, mark in kept do
			local value = left(mark, now)
			if value < least then
				least, index = value, i
			end
		end
		table.remove(kept, index)
	end
	state.marks = kept
end

-- 0 to 1: how big `share` of the Frame is drawn. Small hits already show; it grows less and less.
function DamageRing.size(share: number): number
	return math.sqrt(math.clamp(share / GameFeel.DAMAGE_FULL, 0, 1))
end

-- Whether a camera sees a way that is `right`, `up` and `ahead` of it, with these tangents of half its view.
function DamageRing.inView(right: number, up: number, ahead: number, tanX: number, tanY: number): boolean
	return ahead > 0 and math.abs(right) <= ahead * tanX and math.abs(up) <= ahead * tanY
end

-- The ways to draw for a camera facing (fx, fz) on the ground; `seen` says whether it has a way in its view.
function DamageRing.ways(
	state: State,
	now: number,
	fx: number,
	fz: number,
	seen: (x: number, y: number, z: number) -> boolean
): { Way }
	local ways: { Way } = {}
	for _, mark in state.marks do
		local age = now - mark.at
		if age < GameFeel.DAMAGE_TIME then
			local angle = CameraFeel.screenAngle(fx, fz, mark.x, mark.z)
			table.insert(ways, {
				angle = angle,
				size = DamageRing.size(left(mark, now)),
				alpha = math.clamp((GameFeel.DAMAGE_TIME - age) / GameFeel.DAMAGE_FADE, 0, 1),
				at = mark.at,
				out = mark.hidden and not seen(mark.x, mark.y, mark.z),
				x = mark.x,
				y = mark.y,
				z = mark.z,
			})
		end
	end
	return ways
end

-- The one the arrow points at: the biggest, and one struck from out of the view before any other.
function DamageRing.worst(ways: { Way }): Way?
	local worst: Way?, most = nil, 0
	for _, way in ways do
		local weight = (way.size + 0.05) * way.alpha * (if way.out then GameFeel.DAMAGE_OUT_WEIGHT else 1)
		if weight > most then
			worst, most = way, weight
		end
	end
	return worst
end

-- How lit the ring is at `angle`, 0 to 1, and how thick: each way lights an arc around itself, wider the more
-- it hurt, so two close ones make a single longer arc.
function DamageRing.lit(ways: { Way }, angle: number): (number, number)
	local lit, thick = 0, 0
	for _, way in ways do
		local off = math.abs((angle - way.angle + math.pi) % (2 * math.pi) - math.pi)
		local reach =
			math.rad(GameFeel.DAMAGE_ARC_LEAST + (GameFeel.DAMAGE_ARC_MOST - GameFeel.DAMAGE_ARC_LEAST) * way.size)
		if off <= reach then
			lit = math.max(lit, way.alpha)
			thick = math.max(thick, way.size)
		end
	end
	return lit, thick
end

return DamageRing
