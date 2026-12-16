--!strict
-- Where a two-handed weapon sits for each pose (docs/direccion-arte.md, "Armas a dos manos").
-- Each pose places the weapon's grip (its Montaje, on the right hand's Agarre) relative to the
-- chassis Root: position in studs, then rotation in degrees applied as CFrame.fromEulerAnglesYXZ.
-- The arms reach the grip and the foregrip (Agarre_Apoyo) with two-bone IK.
--
-- The part models are saved in the Rest pose. The Frame raises the weapon to Fire while it
-- shoots and lowers it back to Rest after a pause (MechaFxController, visual only: shots
-- always leave from the chassis Vista).

local ViewmodelFraming = require("../Logic/ViewmodelFraming")

export type Pose = "Rest" | "Fire" | "Run"

export type GripPlacement = {
	position: { x: number, y: number, z: number },
	pitch: number,
	yaw: number,
	roll: number,
}

local WeaponPoses = {}

WeaponPoses.GRIP = table.freeze({
	-- Low ready: across the belly, muzzle down and to the front-left, clear of the hatch
	Rest = table.freeze({
		position = table.freeze({ x = 1, y = -3.5, z = -7.5 }),
		pitch = -1.2,
		yaw = 41.66,
		roll = 4.23,
	}),
	-- Shouldered: right side at shoulder height, barrel straight ahead beside the cockpit. The
	-- chassis turns FIRE_TWIST degrees under it (ArmPose), so this is relative to the chassis
	-- Root as it would be unturned: the weapon stays here while the chest and shoulders turn.
	Fire = table.freeze({ position = table.freeze({ x = 3.5, y = 0, z = -6.5 }), pitch = 8, yaw = 0, roll = 0 }),
	-- Running (decided by RAccess17 on 2026-12-16): held across the chest, muzzle up and to the
	-- left, as a soldier runs, so the arms stay clear of the legs while the torso leans in. The
	-- weapon blends here from Rest with the run's stance (Logic/RunPose) on every screen and in
	-- the server's hitboxes. Measured with the 18-stud Kestrel: clear of the chest, left wrist bent 14°.
	Run = table.freeze({
		position = table.freeze({ x = 2, y = -2, z = -8.5 }),
		pitch = 25,
		yaw = 60,
		roll = 0,
	}),
} :: { [Pose]: GripPlacement })

-- Fire as the pilot sees it, on the cockpit viewmodel (ViewmodelController), placed by the
-- shooters' composition rules (Logic/ViewmodelFraming; decided by RAccess17 on 2026-12-16): the
-- muzzle at the edge of the aiming zone, low on the right, the weapon in the lower-right safe
-- zone and its bore leading to the crosshair. From the cockpit the weapon stays here and drops
-- to Rest only while it cannot fire: running, a run-dash and its stabilization
-- (WeaponPose.stepCockpit). Every other client and the server's hitboxes keep Fire.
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
-- "Armas pensadas para la primera persona"), for a weapon VIEWMODEL does not show well. None
-- needs one yet.
WeaponPoses.COCKPIT = table.freeze({} :: { [string]: ViewmodelFraming.Framing })

-- The cockpit viewmodel's shoulders (ViewmodelController): its upper arms are hidden, so its
-- shoulder joints move this far from the real ones (studs, chassis space: `inward` toward the
-- middle, then down and ahead). The hands then reach a weapon held well ahead of the eye, as a
-- shooter's viewmodel does, without the forearms crossing the view.
WeaponPoses.VIEW_SHOULDERS = table.freeze({ inward = 1.5, y = -4, z = -6 })

-- Bladed stance (decided by RAccess17 on 2026-12-16): in Fire the chassis turns this many
-- degrees to the right at the hip, the left shoulder forward, as a rifleman shoulders a weapon,
-- so the left hand reaches the foregrip without the stock entering the chest. The weapon keeps
-- pointing straight ahead. It blends with the raise, on other screens and in the server's
-- hitboxes alike; the own cockpit (CockpitFire) never turns.
WeaponPoses.FIRE_TWIST = 30

-- Rest -> Fire on the first shot, Fire -> Rest HOLD seconds after the last one, with a Quad
-- ease (docs/ui-ux.md: 90 to 240 ms).
WeaponPoses.RAISE_TIME = 0.12
WeaponPoses.LOWER_TIME = 0.24
WeaponPoses.HOLD = 0.6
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
-- elbow, elbow to wrist pivot), so any arm model brings its own.

return WeaponPoses
