--!strict
-- Where a two-handed weapon sits for each pose (docs/direccion-arte.md, "Armas a dos manos").
-- Each pose places the weapon's grip (its Montaje, on the right hand's Agarre) relative to the
-- chassis Root: position in studs, then rotation in degrees applied as CFrame.fromEulerAnglesYXZ.
-- The arms reach the grip and the foregrip (Agarre_Apoyo) with two-bone IK.
--
-- The part models are saved in the Rest pose. The Frame raises the weapon to Fire while it
-- shoots and lowers it back to Rest after a pause (MechaFxController, visual only: shots
-- always leave from the chassis Vista).

export type Pose = "Rest" | "Fire" | "CockpitFire"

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
		position = table.freeze({ x = 3.6, y = -4.28, z = -7.12 }),
		pitch = -1.2,
		yaw = 31.66,
		roll = 4.23,
	}),
	-- Shouldered: right side at shoulder height, barrel straight ahead beside the cockpit
	Fire = table.freeze({ position = table.freeze({ x = 3.4, y = -0.44, z = -7.18 }), pitch = 8, yaw = 0, roll = 0 }),
	-- Fire as the pilot sees it from the cockpit (decided by RAccess17 on 2026-12-14, framed on
	-- the reference they gave): Fire crosses the left arm in front of the camera, so the own
	-- client draws its own Frame with this one instead. The weapon comes in from the bottom-right
	-- corner with the muzzle just below and right of the crosshair; the left hand shows under it.
	-- From the cockpit the weapon stays in this pose and drops to Rest only while it cannot fire:
	-- running, a run-dash and its stabilization (WeaponPose.stepCockpit). Every other client and the server's hitboxes keep Fire.
	-- Measured in Studio: 13 % of the screen covered (Fire: 55 %), the same at any pitch.
	CockpitFire = table.freeze({
		position = table.freeze({ x = 3.6, y = -3.2, z = -1.5 }),
		pitch = 12,
		yaw = 10,
		roll = -15,
	}),
} :: { [Pose]: GripPlacement })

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
