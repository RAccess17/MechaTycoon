--!strict
-- The bones of a Frame's hand (docs/direccion-arte.md, "Manos"): four fingers and a thumb of three
-- phalanges each, so a hand can close into a fist, wrap any grip and, later, handle a magazine (RAccess17,
-- 2026-12-24). Studs of an arm of size 1 (Data/MechaParts, armScale), from the wrist's pivot with the
-- fingers hanging straight: `x` toward what the palm holds, `y` up the forearm, `z` toward the little
-- finger. The arm models are built from these same numbers.

local Hands = {}

export type Digit = {
	read name: string, -- its parts are name1 to name3, from the knuckle out; its joints, name1Joint...
	read knuckle: { read x: number, read y: number, read z: number },
	read lengths: { number },
	read thick: number,
	read width: number,
	read way: number, -- 1 goes around a grip from below, as fingers do; -1 from above, as the thumb
}

Hands.DIGITS = table.freeze({
	{
		name = "Index",
		knuckle = { x = -0.05, y = -2.1, z = -0.36 },
		lengths = { 1, 0.85, 0.72 },
		thick = 0.46,
		width = 0.42,
		way = 1,
	},
	{
		name = "Middle",
		knuckle = { x = -0.05, y = -2.14, z = 0.1 },
		lengths = { 1.06, 0.9, 0.76 },
		thick = 0.46,
		width = 0.42,
		way = 1,
	},
	{
		name = "Ring",
		knuckle = { x = -0.05, y = -2.1, z = 0.56 },
		lengths = { 1, 0.85, 0.72 },
		thick = 0.46,
		width = 0.42,
		way = 1,
	},
	{
		name = "Little",
		knuckle = { x = -0.05, y = -2.02, z = 0.99 },
		lengths = { 0.86, 0.72, 0.62 },
		thick = 0.4,
		width = 0.36,
		way = 1,
	},
	{
		name = "Thumb",
		knuckle = { x = 0.15, y = -0.75, z = -0.86 },
		lengths = { 0.95, 0.8, 0.66 },
		thick = 0.5,
		width = 0.46,
		way = -1,
	},
} :: { Digit })

-- Where the middle of a grip sits in the hand (the arms' Agarre and Apoyo).
Hands.GRIP = table.freeze({ x = 1, y = -2 })

-- How thick a grip is, by its radius: what the fingers close on. A weapon may name its own.
Hands.RADIUS = 0.57
Hands.WEAPONS = table.freeze({
	minigun_heavy_vardek = table.freeze({ right = 0.48, left = 0.42 }),
	shotgun_double_kestrel = table.freeze({ right = 0.53, left = 0.53 }),
} :: { [string]: { read right: number, read left: number } })
-- The hand closed on itself, in degrees each joint bends, from the knuckle out.
Hands.FIST = table.freeze({ finger = { 78, 98, 62 }, thumb = { 72, -22, -38 }, splay = 0 })

-- And open, at ease: `splay` is how far the thumb stands off to its side.
Hands.OPEN = table.freeze({ finger = { 10, 14, 10 }, thumb = { 30, -8, -8 }, splay = 40 })

return Hands
