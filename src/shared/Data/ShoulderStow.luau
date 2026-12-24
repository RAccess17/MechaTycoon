--!strict
-- How a Frame carries its Shoulder weapon while it is not in use: folded on the back, its mouth to the sky. Using
-- it swings it up and over the shoulder to fire, and it folds back after, so a rival sees the attack coming
-- (RAccess17, 2026-12-24). Only a look: the Shoulder has no hitboxes. Studs and degrees.

local ShoulderStow = {}

-- How far behind the shoulder mount it rests, by chassis: clear of what each one has on its back.
ShoulderStow.BEHIND = table.freeze({
	chassis_light_kestrel = 0.6,
	chassis_medium_osric = 3.4,
	chassis_heavy_vardek = 5.3,
}) :: { [string]: number }

export type Fold = {
	read pitch: number, -- what brings its mouth from where it fires to the sky
	read drop: number, -- below the mount
	read fixed: boolean?, -- it fires from the back, without unfolding: it lobs over its own Frame
}

-- By part id. The Mortar's barrel already looks 58 degrees up. Dropped so that
-- hardly anything shows over the shoulders (RAccess17, 2026-12-24).
ShoulderStow.FOLDS = table.freeze({
	sh_microrockets = table.freeze({ pitch = 90, drop = 1.9 }),
	sh_pulse_cannon = table.freeze({ pitch = 90, drop = 4.8 }),
	sh_mortar = table.freeze({ pitch = 32, drop = 5.2, fixed = true }),
}) :: { [string]: Fold }

-- It is up and still for the last tenth of its charge, and never takes longer than UP to get there.
ShoulderStow.UP_SHARE = 0.9
ShoulderStow.UP = 0.45 -- seconds
ShoulderStow.DOWN = 0.5
-- It clears the shoulder before it comes forward: this many times as fast up as ahead.
ShoulderStow.RISE = 1.6

-- Its pilot sees it come into the corner of the view turning down from this.
ShoulderStow.VIEW_PITCH = 75

return table.freeze(ShoulderStow)
