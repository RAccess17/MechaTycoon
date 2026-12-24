--!strict
-- How each weapon is reloaded (docs/direccion-arte.md, "Recargas toscas y robóticas"; RAccess17, 2026-12-24):
-- a few plain poses joined by straight moves at an even speed, with a stop at each. Only a look: the simulation
-- decides when the rounds are back (Logic/Weapon), and every time here is a share of that reload, so a Module that
-- shortens it speeds the hands up. A weapon this big helps: the hand only brings the new magazine to its mouth, and
-- the weapon's own motors pull it in, feed the first rounds and make it ready (RAccess17, 2026-12-24).
-- Studs of a weapon of size 1, from its grip (Montaje): x right, y up, z back.

local Reloads = {}

type Way = { read x: number, read y: number, read z: number }
-- Where the left hand goes: the middle of its grip, the way its palm faces and the way its fingers point.
export type Spot = { read at: Way, read palm: Way, read fingers: Way }

-- Something moved from its place at a moment, and turned, in degrees.
export type Placed = {
	read t: number,
	read x: number,
	read y: number,
	read z: number,
	read pitch: number,
	read yaw: number,
	read roll: number,
}
-- What the weapon's motors move by themselves: a joint of its model, out of its place by these. Unseen from
-- `gone` to `back`, if it has them: the rounds of an empty belt.
export type Auto = { read joint: string, read keys: { Placed }, read gone: number?, read back: number? }

export type Reload = {
	read spots: { [string]: Spot },
	-- Where the hand is at each moment, by spot; GRIP is its place on the weapon, wherever that has moved.
	read hand: { { read t: number, read spot: string } },
	read open: { { read t: number, read v: number } }, -- how open its fingers are, 0 to 1
	-- How the weapon is held for it: moved, then turned in degrees (muzzle up, to the left, its left side down).
	read weapon: { Placed },
	-- And the same on every other screen: brought up before the chest, where both arms reach it (searched in
	-- Studio). In full from `raised` until `lowers`.
	read outside: Placed,
	read raised: number,
	read lowers: number,
	read action: { { read t: number, read v: number } }?, -- degrees its barrels break open
	read drop: number, -- the motors push the old magazine out
	read out: number, -- it is out, and falls
	read take: number, -- the hand has a new one
	read home: number, -- it is at its mouth, the hand at `seat`: it lets go
	read locked: number, -- the motors have it all the way in
	read short: Way, -- how far from in it is at its mouth
	read seat: string,
	read throw: Way, -- studs a second the old one leaves at
	read autos: { Auto },
	read motor: { { read t: number, read v: number } }?, -- how fast rotary barrels turn, 0 to 1
	read knocks: { number }, -- the blows of metal on metal
}

Reloads.GRIP = "Grip"
Reloads.HIP = "Hip"
-- A knock jolts the weapon this much and dies out in about `time` seconds.
Reloads.KNOCK = table.freeze({ pitch = 2.5, back = 0.18, time = 0.07, trauma = 0.16 })

local UP: Way = { x = 0, y = 1, z = 0 }
local FROM_LEFT: Way = { x = 0.8, y = 0, z = -0.6 }
local HIP = { palm = { x = 0.3, y = 0.95, z = 0 }, fingers = { x = 0.35, y = -0.3, z = -0.9 } }

local function even(t: number, x: number, y: number, z: number, pitch: number, yaw: number, roll: number)
	return { t = t, x = x, y = y, z = z, pitch = pitch, yaw = yaw, roll = roll }
end

-- A block magazine under the weapon: the weapon drops the old one, the left hand brings another from the hip to its
-- mouth and goes back to its grip while the weapon does the rest.
local SHORT: Way = { x = 0, y = -1, z = 0 }
local function magazine(
	seat: Way, -- the hand with the magazine all the way in
	below: Way,
	hip: Way,
	held: { Placed },
	outside: Placed,
	autos: { Auto },
	motor: { { read t: number, read v: number } }?
): Reload
	return table.freeze({
		spots = {
			Seat = { at = { x = seat.x, y = seat.y + SHORT.y, z = seat.z }, palm = UP, fingers = FROM_LEFT },
			Below = { at = below, palm = UP, fingers = FROM_LEFT },
			Hip = { at = hip, palm = HIP.palm, fingers = HIP.fingers },
		},
		hand = {
			{ t = 0.06, spot = Reloads.GRIP },
			{ t = 0.24, spot = "Hip" },
			{ t = 0.31, spot = "Hip" },
			{ t = 0.47, spot = "Below" },
			{ t = 0.51, spot = "Below" },
			{ t = 0.58, spot = "Seat" },
			{ t = 0.62, spot = "Seat" },
			{ t = 0.76, spot = Reloads.GRIP },
		},
		open = {
			{ t = 0.06, v = 0 },
			{ t = 0.12, v = 1 },
			{ t = 0.28, v = 1 },
			{ t = 0.31, v = 0.55 },
			{ t = 0.58, v = 0.55 },
			{ t = 0.61, v = 1 },
			{ t = 0.71, v = 1 },
			{ t = 0.76, v = 0 },
		},
		weapon = held,
		drop = 0.06,
		out = 0.14,
		take = 0.28,
		home = 0.59,
		locked = 0.67,
		short = SHORT,
		seat = "Seat",
		throw = { x = -5, y = -2, z = -3 },
		outside = outside,
		raised = 0.1,
		lowers = 0.84,
		autos = autos,
		motor = motor,
		knocks = { 0.06, 0.67, 0.95 },
	}) :: Reload
end

Reloads.WEAPONS = table.freeze({
	-- Its belt climbs the chute at its side and jerks into the tray, and the bolt chambers the first round.
	rifle_assault_kestrel = magazine(
		{ x = -0.9, y = -1.7, z = -3 },
		{ x = -2.2, y = -4.6, z = -2.2 },
		{ x = -5, y = -7.5, z = 1.5 },
		{
			even(0, 0, 0, 0, 0, 0, 0),
			even(0.1, -0.6, 1, 0.4, 10, 0, -22),
			even(0.64, -0.6, 1, 0.4, 10, 0, -22),
			even(0.74, -0.4, 0.4, 0.2, 5, 0, 8),
			even(0.93, -0.4, 0.4, 0.2, 5, 0, 8),
			even(1, 0, 0, 0, 0, 0, 0),
		},
		even(0, 1.5, 1, -1.5, 16, 11, 0),
		{
			{
				joint = "FeedJoint",
				gone = 0.06,
				back = 0.67,
				keys = {
					even(0.67, -1.1, -2.6, 0, 0, 0, 0),
					even(0.75, -1.1, 0, 0, 0, 0, 0),
					even(0.77, -1.1, 0, 0, 0, 0, 0),
					even(0.79, -0.7, 0, 0, 0, 0, 0),
					even(0.81, -0.7, 0, 0, 0, 0, 0),
					even(0.83, -0.35, 0, 0, 0, 0, 0),
					even(0.85, -0.35, 0, 0, 0, 0, 0),
					even(0.87, 0, 0, 0, 0, 0, 0),
				},
			},
			{
				joint = "BoltJoint",
				keys = {
					even(0.04, 0, 0, 0, 0, 0, 0),
					even(0.08, 0, 0, 1.3, 0, 0, 0), -- open on an empty magazine
					even(0.92, 0, 0, 1.3, 0, 0, 0),
					even(0.95, 0, 0, 0, 0, 0, 0),
				},
			},
		}
	),
	-- The breech slides back to take a rocket from the cassette and shuts behind it.
	launcher_rocket_shrike = magazine(
		{ x = -0.3, y = -0.3, z = -2 },
		{ x = -1.8, y = -3.8, z = -1.4 },
		{ x = -5, y = -7, z = 1.5 },
		{
			even(0, 0, 0, 0, 0, 0, 0),
			even(0.1, -0.6, 1.2, 0, 14, 0, -26),
			even(0.67, -0.6, 1.2, 0, 14, 0, -26),
			even(0.78, -0.3, 0.4, -0.4, 4, 0, 0),
			even(0.95, -0.3, 0.4, -0.4, 4, 0, 0),
			even(1, 0, 0, 0, 0, 0, 0),
		},
		even(0, 0.8, 1, -2, 19, 13, 0),
		{
			{
				joint = "BreechJoint",
				keys = {
					even(0.68, 0, 0, 0, 0, 0, 0),
					even(0.76, 0, 0, 1.4, 0, 0, 0),
					even(0.87, 0, 0, 1.4, 0, 0, 45),
					even(0.89, 0, 0, 1.4, 0, 0, 45),
					even(0.95, 0, 0, 0, 0, 0, 0),
				},
			},
		}
	),
	-- The belt climbs from the drum into the receiver, and the barrels turn over to draw the first round.
	minigun_heavy_vardek = magazine(
		{ x = -0.6, y = -2.7, z = -4.2 },
		{ x = -2.8, y = -5.6, z = -3.4 },
		{ x = -6, y = -6.5, z = 0 },
		{
			even(0, 0, 0, 0, 0, 0, 0),
			even(0.1, -0.8, 1.6, 0.4, 8, 0, -18),
			even(0.72, -0.8, 1.6, 0.4, 8, 0, -18),
			even(0.95, 0, 0, 0, 0, 0, 0),
		},
		even(0, -0.7, 1, 0.4, 12, 6, -30),
		{
			{
				joint = "FeedJoint",
				gone = 0.06,
				back = 0.67,
				keys = {
					even(0.67, 0, -2.4, 0, 0, 0, 0),
					even(0.71, 0, -1.6, 0, 0, 0, 0),
					even(0.73, 0, -1.6, 0, 0, 0, 0),
					even(0.76, 0, -0.8, 0, 0, 0, 0),
					even(0.78, 0, -0.8, 0, 0, 0, 0),
					even(0.81, 0, 0, 0, 0, 0, 0),
				},
			},
		},
		{ { t = 0.8, v = 0 }, { t = 0.86, v = 0.3 }, { t = 0.91, v = 0.3 }, { t = 0.95, v = 0 } }
	),
	-- It breaks open by itself, the double case flies out whole, the hand brings the next one, two shells on one base
	-- (asked for by RAccess17), and the extractor draws it in. Then it shuts and cocks its hammers.
	shotgun_double_kestrel = table.freeze({
		spots = {
			-- With the case still SHELL_SHORT out, along the open barrels.
			Seat = {
				at = { x = -1.7, y = 2.1, z = -3.2 },
				palm = { x = 1, y = 0, z = 0 },
				fingers = { x = 0.15, y = 0.75, z = -0.65 },
			},
			Behind = {
				at = { x = -1.7, y = 3.4, z = -2.1 },
				palm = { x = 1, y = 0, z = 0 },
				fingers = { x = 0.15, y = 0.75, z = -0.65 },
			},
			Hip = { at = { x = -5, y = -7, z = 1.5 }, palm = HIP.palm, fingers = HIP.fingers },
		},
		hand = {
			{ t = 0.17, spot = Reloads.GRIP },
			{ t = 0.31, spot = "Hip" },
			{ t = 0.38, spot = "Hip" },
			{ t = 0.53, spot = "Behind" },
			{ t = 0.57, spot = "Behind" },
			{ t = 0.63, spot = "Seat" },
			{ t = 0.66, spot = "Seat" },
			{ t = 0.8, spot = Reloads.GRIP },
		},
		open = {
			{ t = 0.17, v = 0 },
			{ t = 0.23, v = 1 },
			{ t = 0.35, v = 1 },
			{ t = 0.38, v = 0.4 },
			{ t = 0.63, v = 0.4 },
			{ t = 0.66, v = 1 },
			{ t = 0.75, v = 1 },
			{ t = 0.8, v = 0 },
		},
		weapon = {
			even(0, 0, 0, 0, 0, 0, 0),
			even(0.13, -1.8, 0.8, -0.5, 10, -14, 26),
			even(0.86, -1.8, 0.8, -0.5, 10, -14, 26),
			even(0.98, 0, 0, 0, 0, 0, 0),
		},
		action = { { t = 0.05, v = 0 }, { t = 0.14, v = 50 }, { t = 0.8, v = 50 }, { t = 0.88, v = 0 } },
		drop = 0.15,
		out = 0.21,
		outside = even(0, -0.6, 1, -2, 20, 23, 29),
		raised = 0.12,
		lowers = 0.84,
		take = 0.35,
		home = 0.64,
		locked = 0.72,
		short = { x = 0, y = 0, z = 1.3 },
		seat = "Seat",
		throw = { x = -14, y = 15, z = 5 },
		autos = {
			{
				joint = "HammerJoint",
				keys = {
					even(0, 0, 0, 0, -40, 0, 0), -- down, as they struck
					even(0.9, 0, 0, 0, -40, 0, 0),
					even(0.96, 0, 0, 0, 0, 0, 0),
				},
			},
		},
		knocks = { 0.14, 0.72, 0.88 },
	}) :: Reload,
} :: { [string]: Reload })

return Reloads
