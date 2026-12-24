--!strict
-- Where a two-handed weapon sits for each pose (docs/direccion-arte.md, "Armas a dos manos").
-- Each pose places the weapon's grip (its Montaje, on the right hand's Agarre) relative to the
-- chassis Root: position in studs, then rotation in degrees applied as CFrame.fromEulerAnglesYXZ.
-- The arms reach the grip and the foregrip (Agarre_Apoyo) with two-bone IK.
--
-- The part models are saved in the Rest pose. In combat the weapon is up, in Fire; it only goes down to run or at
-- ease (Logic/WeaponPose). Shots always leave from the chassis Vista.

local ViewmodelFraming = require("../Logic/ViewmodelFraming")

export type Pose = "Rest" | "Fire" | "Run"

export type GripPlacement = {
	position: { x: number, y: number, z: number },
	pitch: number,
	yaw: number,
	roll: number,
}

-- Lengths here fit the arms of the first Medium. Each chassis draws them times its armScale
-- (Data/MechaParts), so one set of poses serves every body.
local WeaponPoses = {}

WeaponPoses.GRIP = table.freeze({
	-- Low ready: across the belly, muzzle down and to the front-left, clear of the hatch. Placed
	-- for the arms of a person's proportions (2026-12-17) by a search in Studio: no arm part
	-- inside the chest or the legs, both palms on their grips with the Kestrel and the left one
	-- 0.8 studs off the Shrike's.
	Rest = table.freeze({
		position = table.freeze({ x = 0, y = -3, z = -7 }),
		pitch = -1.2,
		yaw = 41.66,
		roll = 4.23,
	}),
	-- Shouldered: right side at shoulder height, barrel straight ahead beside the cockpit. The
	-- chassis turns FIRE_TWIST degrees under it (ArmPose), so this is relative to the chassis
	-- Root as it would be unturned: the weapon stays here while the chest and shoulders turn.
	-- Half a stud further out and nearer the body since the arms took a person's proportions
	-- (2026-12-17), so the right forearm clears the hatch.
	Fire = table.freeze({ position = table.freeze({ x = 3.5, y = 0, z = -6 }), pitch = 8, yaw = 0, roll = 0 }),
	-- Running (decided by RAccess17 on 2026-12-16): held across the chest, muzzle up and to the
	-- left, as a soldier runs, so the arms stay clear of the legs while the torso leans in. The
	-- weapon blends here from Rest with the run's stance (Logic/RunPose) on every screen and in
	-- the server's hitboxes. Placed like Rest for the arms of a person's proportions (2026-12-17):
	-- higher on the chest, further ahead and less turned, so the left arm stays clear of the
	-- hatch; the left palm is 0.5 studs off the Shrike's foregrip.
	Run = table.freeze({
		position = table.freeze({ x = -0.5, y = 0, z = -8.5 }),
		pitch = 10,
		yaw = 50,
		roll = 0,
	}),
} :: { [Pose]: GripPlacement })

-- A weapon's own grips, by weapon id, in place of GRIP and FIRE_TWIST: one that is not held as a
-- rifle. The minigun hangs at the hip, held as a chainsaw (RAccess17, 2026-12-22 and 24): the right hand
-- behind it on a spade grip, the left on the bar that crosses its near side, never at the shoulder. The bar
-- goes around the upper left corner of the weapon, so the left elbow stays low and its forearm off the chest
-- (RAccess17 found it odd with the elbow up and over the top, 2026-12-24). Placed for the Heavy's arms by a search
-- in Studio: both hands exactly on their grips in every pose, no arm part in the torso, the weapon clear of the legs.
-- Where a shoulder of the cockpit viewmodel sits: `out` from the middle, whatever the chassis's width,
-- then how far down and ahead of the real one, studs (VIEW_SHOULDERS).
export type ViewShoulder = { read out: number, read y: number, read z: number }
export type Hold = {
	read grip: { [Pose]: GripPlacement },
	read twist: number, -- degrees, in place of FIRE_TWIST
	-- The left hand's grip is a bar across the weapon, as a chainsaw's front handle, and not along or under
	-- its barrel: the hand turns around that bar (RAccess17, 2026-12-24).
	read across: boolean,
	-- Degrees the left hand turns at its grip (Agarre_Apoyo): which way its forearm comes in. Around the
	-- barrel, to the left; or around a bar across it, its fingers up. `viewTurn` is the same from its own cockpit.
	read turn: number,
	read viewTurn: number,
	read viewShoulders: { read right: ViewShoulder, read left: ViewShoulder },
}
WeaponPoses.HOLDS = table.freeze({
	minigun_heavy_vardek = table.freeze({
		grip = table.freeze({
			Rest = table.freeze({
				position = table.freeze({ x = 2.4, y = -7.4, z = -7 }),
				pitch = -15,
				yaw = 30,
				roll = 0,
			}),
			Fire = table.freeze({
				position = table.freeze({ x = 6.1, y = -6.1, z = -5.8 }),
				pitch = 0,
				yaw = 0,
				roll = 0,
			}),
			Run = table.freeze({
				position = table.freeze({ x = 3.7, y = -5.9, z = -6.8 }),
				pitch = 2,
				yaw = 20,
				roll = 0,
			}),
		} :: { [Pose]: GripPlacement }),
		twist = 29,
		across = true,
		turn = -69,
		viewTurn = -10,
		-- Low, both hands on their grips and the left elbow out of sight under the view (searched in Studio).
		viewShoulders = table.freeze({
			right = table.freeze({ out = 6.9, y = -6, z = -7.8 }),
			left = table.freeze({ out = -1, y = -13, z = -6.5 }),
		}),
	}),
} :: { [string]: Hold })

-- How far off the straight line the weapon swings halfway between two grips (ArmPose), in the
-- chassis Root's space: a little up and ahead, so the hands pass in front of the cockpit hatch
-- instead of through it. Chosen in Studio over the Rest, Fire and Run blends with the Kestrel
-- and the Shrike: further ahead the left hand no longer reaches the Shrike's foregrip.
WeaponPoses.BLEND_ARC = table.freeze({ x = 0, y = 1, z = -0.75 })

-- Fire as the pilot sees it, on the cockpit viewmodel (ViewmodelController), placed by the
-- shooters' composition rules (Logic/ViewmodelFraming; decided by RAccess17 on 2026-12-16): the
-- muzzle at the edge of the aiming zone, low on the right, the weapon in the lower-right safe
-- zone and its bore leading to the crosshair. From the cockpit the weapon stays here and drops
-- to Rest only while it cannot fire: running, a run-dash and its stabilization
-- (WeaponPose.step). Every other client and the server's hitboxes keep Fire.
WeaponPoses.VIEWMODEL = table.freeze({
	right = 12,
	down = 10,
	depth = 20,
	converge = 100,
	cant = 0,
} :: ViewmodelFraming.Framing)

-- Degrees around the crosshair that no muzzle enters: the aiming zone of the combat corridor.
WeaponPoses.AIMING_ZONE = 10

-- A weapon's own cockpit framing, by weapon id, in place of VIEWMODEL (docs/direccion-arte.md,
-- "Armas pensadas para la primera persona"), for a weapon VIEWMODEL does not show well. The minigun
-- sits lower and nearer the middle, held at the hip.
WeaponPoses.COCKPIT = table.freeze({
	minigun_heavy_vardek = table.freeze({ right = 12, down = 18, depth = 26, converge = 100, cant = 0 }),
} :: { [string]: ViewmodelFraming.Framing })

-- The cockpit viewmodel's shoulders (ViewmodelController): its upper arms are hidden, so its
-- shoulder joints move this far from the real ones (studs, chassis space: in toward the
-- middle, then down and ahead). The hands then reach a weapon held well ahead of the eye, as a
-- shooter's viewmodel does, without the forearms crossing the view. Since the arms took a
-- person's proportions and joint limits (2026-12-17) they sit 3 studs further in, 1 higher and 2
-- further ahead, so the shorter left arm reaches the foregrip and the right wrist holds the
-- framed weapon within its limits.
-- `out` is where each shoulder mount ends up from the middle, whatever the chassis's width.
WeaponPoses.VIEW_SHOULDERS = table.freeze({ out = 1.5, y = -3, z = -8 }) :: ViewShoulder

-- How a weapon without a Hold of its own is held.
WeaponPoses.DEFAULT_HOLD = table.freeze({
	grip = WeaponPoses.GRIP,
	twist = 30, -- the bladed stance, below
	across = false,
	turn = 0,
	viewTurn = 0,
	viewShoulders = table.freeze({ right = WeaponPoses.VIEW_SHOULDERS, left = WeaponPoses.VIEW_SHOULDERS }),
}) :: Hold

-- The left arm raised for the Tactical (asked by RAccess17 on 2026-12-21, from a reference): the
-- forearm upright, the fist up. On the Frame itself, as every other screen and the server's hitboxes
-- have it: the ways the upper arm and the forearm point, chassis space (left is -x, ahead is -z).
WeaponPoses.RAISED = table.freeze({
	upper = { x = 0, y = -0.5, z = -0.86 },
	fore = { x = 0, y = 1, z = 0 }, -- upright, so the Tactical's face looks straight ahead
	protract = 0,
})
-- The same for an energy shield (RAccess17, 2026-12-22): the forearm level across the chest, as a
-- riot shield is held, its Tactical's face square to the rival. The shoulder comes forward with it,
-- `protract` degrees about the girdle's pivot, so the forearm clears the chest.
WeaponPoses.GUARD_RAISED = table.freeze({
	upper = { x = 0.1, y = -0.35, z = -0.93 },
	fore = { x = 1, y = 0, z = 0 },
	protract = 25,
})
-- Behind an energy shield the right arm tucks the weapon along the body, one-handed: the elbow back
-- and the barrel down and ahead, so it stays short of the field. The ways its upper arm and forearm,
-- the weapon's barrel with it, point.
WeaponPoses.STOWED = table.freeze({
	upper = { x = 0.25, y = -0.55, z = 0.8 },
	fore = { x = 0.1, y = -0.7, z = -0.7 },
})
-- And from its own cockpit, on the left third of the view: where the elbow is from the eye, studs,
-- which way the forearm points, and which way its outer side, where the Tactical sits, faces.
WeaponPoses.RAISED_VIEW = table.freeze({
	elbow = { x = -5.7, y = -5.3, z = -7 },
	fore = { x = 0.1, y = 0.98, z = -0.12 },
	outer = { x = -1, y = 0, z = 0.15 },
})

-- The same for an energy shield: level along the bottom of the view, under what the pilot has to see.
WeaponPoses.GUARD_VIEW = table.freeze({
	elbow = { x = -8, y = -7, z = -9 },
	fore = { x = 1, y = 0, z = 0 },
	outer = { x = 0, y = 1, z = 0 },
})

-- The left arm in a melee blow (Logic/Melee.arm): drawn back, and shot out ahead. On the Frame itself the
-- ways its upper arm and forearm point; from its own cockpit, as RAISED_VIEW.
WeaponPoses.PUNCH = table.freeze({
	-- Turned with the chassis (PUNCH_BODY): these ways are the chassis's own.
	-- `protract`: degrees its shoulder goes ahead on the girdle.
	back = table.freeze({
		protract = -14,
		upper = { x = -0.8, y = 0.22, z = 0.6 },
		fore = { x = -0.12, y = 0.2, z = -1 },
	}),
	ahead = table.freeze({
		protract = 26,
		upper = { x = -0.5, y = 0.3, z = -0.86 },
		fore = { x = -0.52, y = 0.25, z = -0.85 },
	}),
})
-- The body behind that arm (ArmPose.blow): how far the torso turns, leans and sinks at the hip, wound up
-- (`turn` 1) and thrown past (-1). Degrees, right-handed: positive turns the left shoulder back and leans
-- back; studs of the poses' own size.
WeaponPoses.PUNCH_BODY = table.freeze({
	back = table.freeze({ yaw = 50, lean = 6, drop = 0.7 }),
	ahead = table.freeze({ yaw = -42, lean = -13, drop = 0.5 }),
})
WeaponPoses.PUNCH_VIEW = table.freeze({
	back = table.freeze({
		elbow = { x = -8.5, y = -5.5, z = -1 },
		fore = { x = 0.1, y = 0.42, z = -0.9 },
		outer = { x = -1, y = 0, z = -0.15 },
		upper = { x = -0.3, y = -0.4, z = -0.85 },
	}),
	ahead = table.freeze({
		-- The whole arm, from its shoulder at the edge of the view to the fist far ahead.
		elbow = { x = -3.4, y = -3.5, z = -9 },
		fore = { x = 0.2, y = 0.16, z = -1 },
		outer = { x = -1, y = 0, z = -0.2 },
		upper = { x = 0.24, y = 0.26, z = -0.93 },
	}),
})

-- An ability takes the weapon out of the cockpit's view, both arms with it: this far from where they
-- are, studs from the eye.
WeaponPoses.AWAY = table.freeze({ x = 2, y = -15, z = 3 })

-- The Shoulder's launcher comes into the cockpit's view at its upper left corner while it is used
-- (RAccess17, 2026-12-21): `up` is a share of half the view at `depth` studs, so it sits
-- there on any screen; from `hidden` studs away, up and out. It points at the crosshair `converge`
-- studs ahead.
WeaponPoses.LAUNCHER_VIEW = table.freeze({
	depth = 12,
	-- From the left edge, in view heights: just past the cockpit's left monitor, which is as wide on any screen.
	aside = 0.48,
	up = 0.5,
	hidden = { x = -5, y = 9, z = 2 },
	converge = 90,
	-- The folding arm that holds it, so it never floats: from its left side to an elbow and on out of
	-- the view, studs from the launcher's Root.
	arm = {
		from = { x = -1.8, y = 0.1, z = 1.2 },
		elbow = { x = -4, y = 2.3, z = 2.2 },
		to = { x = -7.8, y = 13, z = 4.8 },
		width = 0.95,
	},
})

-- On every other screen the launcher rises this far off the shoulder on its mast while it is used.
WeaponPoses.LAUNCHER_LIFT = 1.3

-- Bladed stance (decided by RAccess17 on 2026-12-16): in Fire the chassis turns this many
-- degrees to the right at the hip, the left shoulder forward, as a rifleman shoulders a weapon,
-- so the left hand reaches the foregrip without the stock entering the chest. The weapon keeps
-- pointing straight ahead. It blends with the raise, on other screens and in the server's
-- hitboxes alike; the own cockpit (CockpitFire) never turns.
WeaponPoses.FIRE_TWIST = WeaponPoses.DEFAULT_HOLD.twist

-- Seconds from Fire down to Rest, with a Quad ease; back up it takes READY_TIME.
WeaponPoses.LOWER_TIME = 0.24
-- Weapon down (docs/combate-controles.md, "Correr" and C7): while running, during a run-dash
-- and its stabilization the weapon is lowered and cannot fire; once allowed up it takes
-- READY_TIME seconds to aim again ("volver a apuntar tarda 0,3 s"). From the cockpit the weapon
-- rises over that same time, so it fires the moment it looks ready.
WeaponPoses.READY_TIME = 0.3

-- Vertical aim (decided by RAccess17 on 2026-12-14): the chassis tilts at the hip up to
-- AIM_CHASSIS_PITCH degrees toward where the pilot looks; in Fire the weapon turns the rest
-- around the shoulder line, up to AIM_WEAPON_PITCH more. Legs never tilt.
WeaponPoses.AIM_CHASSIS_PITCH = 10
WeaponPoses.AIM_WEAPON_PITCH = 40

-- Arm lengths are not data: ArmPose.read measures them from each arm's Rig (shoulder to
-- elbow, elbow to wrist pivot), so any arm model brings its own. Their joint limits are in
-- Data/ArmLimits.

-- At ease, an easter egg for whoever films the game, after Halo's (RAccess17, 2026-12-24): with a full magazine,
-- Reload held this many seconds lowers the weapon, and held again raises it. So does anything that needs it up.
WeaponPoses.EASE_HOLD = 2

return WeaponPoses
