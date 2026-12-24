--!strict
-- Game feel numbers (docs/combate-controles.md, "Sensación (game feel)" and "Mareo";
-- docs/direccion-arte.md, "Reglas de peso"). Starting values to tune in Phase 0 playtests.
-- Weapon recoil lives with each weapon in Data/Weapons.

local AirPose = require("../Logic/AirPose")
local BodySway = require("../Logic/BodySway")
local Locomotion = require("./Locomotion")
local RunPose = require("../Logic/RunPose")

local GameFeel = {}

-- Recoil envelope (Logic/Recoil): the kick peaks after RECOIL_RISE seconds, overshoots a little
-- past rest (the servo settles, Bungie's boxing analogy) and is back at rest after the weapon's
-- recoil.recover seconds.
GameFeel.RECOIL_RISE = 0.02
GameFeel.RECOIL_MAX = 1.6 -- cap on overlapping kicks during sustained fire

-- Camera sway from steps: vertical only and at most 0.3 studs (spec, "Mareo"), at full run speed.
GameFeel.STEP_BOB = 0.3
-- Studs per step by chassis. The Heavy's column legs are nearly straight, so its steps are short; its
-- lower speed keeps them slow.
GameFeel.STRIDE = table.freeze({
	Medium = 11,
	Light = 9,
	Heavy = 9,
}) :: { [Locomotion.ChassisClass]: number }
-- Procedural steps (Logic/Gait, LegsController): each foot is planted GAIT_STANCE of its cycle,
-- so at a stride of 11 it lands 6.6 studs ahead of its hip and lifts off 6.6 behind, inside
-- the Medium's 8.3-stud reach. Swings last between GAIT_SWING_MIN and GAIT_SWING_MAX seconds.
GameFeel.GAIT_STANCE = 0.6
GameFeel.GAIT_SETTLE = 1 -- studs: the shortest step, to come back under the hip after a stop
-- Standing, a Frame takes a shooter's stance (RAccess17, 2026-12-22, from references): legs open in an
-- A, `splay` studs further out each (`splayFront` the front one); the left foot, opposite the weapon, `front` studs ahead on a bent
-- knee and the right `back` studs behind on a nearly straight leg. Each leg turns out as a whole, knee
-- and foot (`turnFront`, `turnBack`, radians), the hips turn `hips` toward the weapon's side and sink
-- `drop` studs. It eases in and out at `ease` (1/s) and is gone by `untilPace` of the walk speed.
GameFeel.STAND = table.freeze({
	splay = table.freeze({ Light = 2.4, Medium = 0.3, Heavy = 1.8 }) :: { [Locomotion.ChassisClass]: number },
	front = table.freeze({ Light = 2, Medium = 3, Heavy = 2 }) :: { [Locomotion.ChassisClass]: number },
	back = table.freeze({ Light = 5, Medium = 4.4, Heavy = 3.8 }) :: { [Locomotion.ChassisClass]: number },
	drop = table.freeze({ Light = 0.2, Medium = 0.4, Heavy = 1 }) :: { [Locomotion.ChassisClass]: number },
	-- The Medium's front leg points straight ahead, its foot right under its hip (RAccess17, 2026-12-22).
	turnFront = table.freeze({ Light = math.rad(12), Medium = 0, Heavy = math.rad(12) }) :: { [Locomotion.ChassisClass]: number },
	splayFront = table.freeze({ Light = 2.4, Medium = -0.1, Heavy = 1.8 }) :: { [Locomotion.ChassisClass]: number },
	turnBack = table.freeze({ Light = math.rad(30), Medium = math.rad(14), Heavy = math.rad(30) }) :: { [Locomotion.ChassisClass]: number },
	hips = math.rad(10),
	ease = 7,
	untilPace = 0.3,
	-- Walking keeps some of it (RAccess17, 2026-12-22): all of it sideways, one leg at a time, and this
	-- share ahead or back; running, none. The feet then stand `closer` along, take `shuffle` of a normal
	-- stride, and may pass the middle line up to `cross` or go `reach` past their hips: one is well ahead
	-- of the other, so they do not touch.
	ahead = 0.3,
	closer = 0.75,
	shuffle = table.freeze({ Light = 0.65, Medium = 0.36, Heavy = 0.65 }) :: { [Locomotion.ChassisClass]: number },
	-- Studs each foot comes in from under its hip while it walks: the Medium's hips are wide.
	narrow = table.freeze({ Light = 0, Medium = 0.9, Heavy = 0 }) :: { [Locomotion.ChassisClass]: number },
	cross = 1.2,
	reach = 5,
})
GameFeel.GAIT_SWING_MIN = 0.25
GameFeel.GAIT_SWING_MAX = 0.45
-- How high a foot rises in a step (studs): low, a heavy machine shuffles more than it marches.
GameFeel.GAIT_LIFT = table.freeze({
	Medium = 1.3,
	Light = 1.2,
	Heavy = 1.4,
}) :: { [Locomotion.ChassisClass]: number }
GameFeel.GAIT_LIFT_PEAK = 0.35 -- share of the swing at which the foot is highest
-- Running, the steps lengthen with speed up to this stride at run speed (studs). It fits
-- because the run's stance (RUN_POSE) lowers the hips: a leg reaches further from lower down.
GameFeel.RUN_STRIDE = table.freeze({
	Medium = 14,
	Light = 11,
	Heavy = 12,
}) :: { [Locomotion.ChassisClass]: number }
-- The run's stance (Logic/RunPose): a soldier's run, the torso leaning forward over the hips
-- and the body lower. Every screen draws it and the server tilts the hitboxes by it.
GameFeel.RUN_POSE = table.freeze({
	blendTime = 0.35,
	lean = math.rad(12),
	drop = 1.4,
}) :: RunPose.Params
-- The legs in the air and the body's give on landing and at the end of a dash (Logic/AirPose,
-- LegsController). A jump (8 studs on a Medium) lands at about 56 studs/s. RAccess17 asked on
-- 2026-12-17 for the give to read clearly from outside, then deeper still: the pelvis drops
-- about 2.5 studs on a jump and holds it a little longer. A dash ends near 80 studs/s and a run-dash near 90.
GameFeel.AIR_POSE = table.freeze({
	blendIn = 0.15,
	tuck = 3.5,
	back = 1.2,
	reach = 0.25,
	fallSpeed = 40,
	tuckEase = 6,
	landDrop = 4,
	landSpeed = 70,
	dashDrop = 0.6,
	dashSpeed = 90,
	settleFrequency = 1.5,
	settleDamping = 0.7,
}) :: AirPose.Params
-- Share of the landing's drop the torso follows (the Waist). The server drops the chassis
-- hitboxes by the same share (CombatService, from its own history of the Root).
GameFeel.AIR_TORSO_SHARE = 0.8
-- Swings quicker than this (seconds; a walking swing lasts about 0.4) lift the foot in
-- proportion, so the catch-up steps after a dash shuffle instead of skipping.
GameFeel.GAIT_LIFT_TIME = 0.35
-- The body's weight while walking (Logic/BodySway): the pelvis walks a little sunk, drops at
-- each foot strike and recovers without rebounding, sways like an inverted pendulum over the
-- foot that carries it (swayShare of the full sway, which on a Medium's feet would be about
-- 1.2 studs), drops on the swinging side and turns with the feet; the torso follows its sway,
-- tilts against its roll, leans with acceleration and lags in turns. Other Frames only: the
-- own cockpit has its own step sway (CameraController).
GameFeel.BODY_SWAY = table.freeze({
	sink = 0.25,
	swayShare = 0.35,
	roll = math.rad(2.5),
	yaw = math.rad(8),
	thump = 8,
	pelvisFrequency = 10,
	pelvisDamping = 1,
	liftFrequency = 2.5,
	torsoFrequency = 3,
	torsoDamping = 0.45,
	torsoFollow = 0.8,
	lean = math.rad(0.12),
	leanMax = math.rad(4),
	turnLag = math.rad(2.5),
	turnLagMax = math.rad(6),
	runTwist = math.rad(4),
}) :: BodySway.Params
-- How fast the measured acceleration and turn rate follow the real ones, per second.
GameFeel.BODY_INPUT_EASE = 8
-- The sway moves the chassis and arm hitboxes on each screen. The server tilts its boxes by
-- the torso's lean and turn lag too (BodySway.inertia, CombatService) but not by the rest of
-- the sway (the pendulum, the roll, the run's twist), so it grows its boxes by this many studs
-- to check reported shots: a shot at the edge of a swaying box still counts. Measured in Studio
-- on 2026-12-16 as the largest gap between a drawn box corner and the server's: 1.44 studs
-- walking, 1.36 running (2.04 and 2.72 before the server leaned its boxes).
GameFeel.BODY_HIT_MARGIN = 1.5
-- Mechanical limits of the legs (Logic/LegIK, LegsController).
GameFeel.LEG_REACH = 0.97 -- share of the straight leg a foot may reach: never locked straight
GameFeel.LEG_KNEE_MAX = math.rad(130) -- the knee's stop, from straight
GameFeel.LEG_ANKLE_MAX = math.rad(35) -- past this the foot tilts with the shin
GameFeel.LEG_FOOT_GAP = 2.6 -- studs from the middle line: half a foot plate (2.2) plus a margin
GameFeel.LEG_LATERAL = 3.2 -- studs a foot may go out past its hip
-- Higher than this above the ground (studs) the legs hang in their rest pose instead of stepping.
GameFeel.GAIT_AIRBORNE = 2.5
-- In a dash no foot lifts: both skid along, each a little behind its hip (studs), catching up
-- at DASH_FOOT_EASE (1/s). Without it the trailing foot stayed planted far behind, stretched
-- at the edge of its reach (RAccess17's 2PT, 2026-12-17).
GameFeel.DASH_FOOT_BACK = 2.5
GameFeel.DASH_FOOT_EASE = 14
-- A legs Root that jumps further than this in one frame (studs) was moved, not walked: its
-- steps and body sway start over instead of reading it as a huge acceleration that folds the
-- body (a teleport in RAccess17's 2PT on 2026-12-17). A dash covers under 3 studs a frame.
GameFeel.LEGS_TELEPORT = 20
-- Frames farther than this from the camera keep their rest pose (studs).
GameFeel.GAIT_RANGE = 400
-- Other Frames' arms (MechaFxController): within ARM_SOLVE_RANGE studs of the camera they are
-- solved every frame their pose changes; beyond it at most ARM_SOLVE_FAR_RATE times a second,
-- where a few frames of lag cannot be seen. Solving every arm every frame cost most of a Tab S9
-- FE's frame with 8 Frames (RAccess17's capture, 2026-12-17).
GameFeel.ARM_SOLVE_RANGE = 120
GameFeel.ARM_SOLVE_FAR_RATE = 20
-- How fast the drawn body speed follows the real one, per second (remote Frames move in steps).
GameFeel.GAIT_SPEED_EASE = 10
-- How fast the step sway fades out during a dash or a jump and back in after, per second.
GameFeel.STEP_FADE = 12
-- Weapon sway while running (own cockpit only): the arms and weapon swing to the side of each
-- step (moving and turning toward it around the pilot's eye), dip with it and roll. The turn is
-- what shows: the muzzle is far ahead, near the line of sight, so moving sideways alone barely
-- moves it on screen. Fades in over about 1 / RUN_SWAY_FADE seconds when the run starts and out
-- when it stops or a dash starts.
GameFeel.RUN_SWAY_SIDE = 0.45 -- studs at mid-step
GameFeel.RUN_SWAY_YAW = math.rad(3.5)
GameFeel.RUN_SWAY_DIP = 0.25 -- studs at mid-step
GameFeel.RUN_SWAY_ROLL = math.rad(4)
GameFeel.RUN_SWAY_FADE = 6
-- Walking, the weapon sways the same way at WALK_SWAY_SHARE of the run's sway (RAccess17's 2PT,
-- 2026-12-21: walking, the weapon stood still). Paced by the steps like the run's.
GameFeel.WALK_SWAY_SHARE = 0.45
-- The weight of the arms and weapon on a speed change (own cockpit only): they lag back toward
-- the eye as the Frame speeds up and swing ahead as it brakes, ACCEL_LAG studs per studs/s² of
-- forward acceleration (eased at ACCEL_LAG_EASE, 1/s), at most ACCEL_LAG_MAX studs. Never turns
-- them: the aim is untouched.
-- The acceleration comes from the simulation's planned velocity eased at ACCEL_VELOCITY_EASE
-- (1/s), not from the measured one: that arrives in 1/240 s physics steps, and its rate of change
-- was noise that shook the weapon walking, most visibly on a diagonal (RAccess17's 2PT,
-- 2026-12-21; measured: frame-to-frame weapon jitter 6.6 studs/s rms, 1.3 without the lag).
GameFeel.ACCEL_LAG = 0.008
GameFeel.ACCEL_LAG_EASE = 10
GameFeel.ACCEL_VELOCITY_EASE = 8
GameFeel.ACCEL_LAG_MAX = 0.5
-- The weight of the arms and weapon on a turn of the view (own cockpit only, Logic/LookSway; asked
-- by RAccess17 on 2026-12-21): they trail LAG radians behind per radian/s of turn, at most MAX,
-- bank ROLL of the sideways trail, and come back when the turn stops. The aim is untouched: shots
-- still go where the crosshair is.
GameFeel.LOOK_SWAY = table.freeze({
	lag = 0.025,
	max = math.rad(5),
	rateEase = 12,
	ease = 14,
	roll = 0.6,
	snap = 0.5,
})
-- Shake added by each step at full run speed, by chassis class ("el Pesado pasos lentos con más
-- sacudida").
GameFeel.STEP_SHAKE = table.freeze({
	Light = 0.25,
	Medium = 0.35,
	Heavy = 0.45,
}) :: { [Locomotion.ChassisClass]: number }

-- Camera shake (Logic/CameraFeel): "trauma" from 0 to 1 that decays; the offset grows with its
-- square. Position and roll only, so it never moves where the weapon aims.
GameFeel.SHAKE_SCALE = 1 -- the intensity setting (0 turns it off); a player setting in Phase 2
GameFeel.SHAKE_DECAY = 2.5 -- trauma lost per second
GameFeel.SHAKE_OFFSET = 0.45 -- studs at full trauma
GameFeel.SHAKE_ROLL = math.rad(2) -- at full trauma
-- Landing: falls slower than LAND_MIN studs/s add nothing; LAND_FULL and faster add LAND_TRAUMA.
-- A Medium's 8-stud jump lands at about 55 studs/s: a thump (0.43); a drop from high, more.
GameFeel.LAND_MIN = 15
GameFeel.LAND_FULL = 90
GameFeel.LAND_TRAUMA = 0.8
-- Landing dip: the eye sinks up to LAND_DIP studs (scaled like the trauma), bottoms out after
-- LAND_DIP_RISE seconds, rebounds a little past rest and settles by LAND_DIP_TIME (Logic/Recoil's
-- envelope: the weight lands, the legs absorb it).
-- RAccess17 asked on 2026-12-17 for a heavier landing: an 8-stud jump sinks the eye about
-- 1.2 studs.
GameFeel.LAND_DIP = 2.25
GameFeel.LAND_DIP_RISE = 0.1
GameFeel.LAND_DIP_TIME = 0.6
-- The viewmodel's arms and weapon land late (CameraController.weaponSway): on top of the eye's
-- dip they sink LAND_WEAPON_SHARE of it more, pitch the muzzle down up to LAND_WEAPON_PITCH at a
-- full dip, bottom out after LAND_WEAPON_RISE and settle by LAND_WEAPON_TIME: the weight of the
-- weapon carries on after the body stops.
GameFeel.LAND_WEAPON_SHARE = 0.45
GameFeel.LAND_WEAPON_PITCH = math.rad(4)
GameFeel.LAND_WEAPON_RISE = 0.16
GameFeel.LAND_WEAPON_TIME = 0.75
-- Taking off (asked by RAccess17 on 2026-12-17): the legs push the body up and the viewmodel's
-- arms and weapon come up with the push, LIFT studs and the muzzle up to PITCH, peaking after
-- RISE seconds and settling by TIME, so the cockpit reads the jump as it reads the landing.
-- A Frame leaving the ground faster than JUMP_MIN studs/s upward has jumped.
GameFeel.JUMP_MIN = 10
GameFeel.JUMP_WEAPON_LIFT = 0.7
GameFeel.JUMP_WEAPON_PITCH = math.rad(3)
GameFeel.JUMP_WEAPON_RISE = 0.12
GameFeel.JUMP_WEAPON_TIME = 0.55
-- Below this vertical speed (studs/s) the Frame counts as on the ground for steps and landings.
GameFeel.GROUND_SPEED = 5

-- Hit confirmation (docs/combate-controles.md): the reticle marker and the tinted zone.
GameFeel.PELLET_MARK_TIME = 0.8 -- seconds a shotgun's pellets stay marked on the reticle
GameFeel.HIT_MARKER_TIME = 0.12
GameFeel.HIT_TINT_TIME = 0.15
-- Damage taken (docs/ui-ux.md, "Daño recibido"; Logic/DamageRing; RAccess17, 2026-12-24): one ring around the
-- crosshair and an arrow at its worst way. Shares are of the whole Frame, shield and hull.
GameFeel.DAMAGE_TIME = 3 -- seconds a way stays after its last hit
GameFeel.DAMAGE_FADE = 0.8 -- the last of them, fading
GameFeel.DAMAGE_HALF = 1.2 -- seconds in which what came from one way counts for half
GameFeel.DAMAGE_MERGE = 22 -- degrees: hits closer than this are the same way
GameFeel.DAMAGE_WAYS = 5 -- at most this many at once
GameFeel.DAMAGE_FULL = 0.25 -- the share drawn at full size
GameFeel.DAMAGE_ARC_LEAST = 18 -- degrees the ring lights to each side of a way
GameFeel.DAMAGE_ARC_MOST = 40
GameFeel.DAMAGE_OUT_WEIGHT = 2.5 -- how much more a way struck from out of the view counts for the arrow
-- Integrity panel (docs/ui-ux.md, "HUD del Armazón"): the recent-damage mark stays this long,
-- then drains to the real value in DRAIN; the struck zone of the silhouette flashes red.
GameFeel.INTEGRITY_TRAIL_HOLD = 0.5
GameFeel.INTEGRITY_TRAIL_DRAIN = 0.6
GameFeel.ZONE_FLASH_TIME = 0.6
-- System lines (docs/ui-ux.md, RegistroSistema: SYS and ALERTA): each stays this long and fades
-- out over the last SYSTEM_LINE_FADE; at most SYSTEM_LINES at once.
GameFeel.SYSTEM_LINE_TIME = 4
GameFeel.SYSTEM_LINE_FADE = 0.24
GameFeel.SYSTEM_LINES = 3

-- Thermite cools and falls off a Frame and its pilot's screen in this many seconds once it stops burning.
GameFeel.THERMITE_COOL = 1.6
-- A Frame's shield (ShieldFxController, ShieldGlass), seconds: a hit stays lit, the own screen's edges after it
-- breaks, and the flash when it is whole again.
GameFeel.SHIELD_HIT_TIME = 0.32
GameFeel.SHIELD_BREAK_TIME = 0.9
GameFeel.SHIELD_FULL_TIME = 0.6
-- The kill marker: the reticle's marks, longer and in `alarma`, when the server says your shot
-- destroyed a Frame (asked by RAccess17 on 2026-12-17: make a kill read for the killer).
GameFeel.KILL_MARKER_TIME = 0.6

-- The cockpit takes a heavy blow (Logic/CockpitShock; RAccess17, 2026-12-23): only when the Frame loses at
-- least FROM of its shield and hull together within WINDOW seconds. A drone's plasma or
-- a threat I turret does not; a rocket, a salvo or a shotgun up close does. At FULL it is as strong as it gets.
GameFeel.SHOCK_FROM = 0.08
-- A shotgun is a blow by nature: two pellets are enough (RAccess17, 2026-12-23, felt none of its hits).
GameFeel.SHOCK_FROM_SHOTGUN = 0.015
GameFeel.SHOCK_FULL = 0.3
GameFeel.SHOCK_LEAST = 0.4 -- how strong the weakest one that counts is
GameFeel.SHOCK_WINDOW = 0.15 -- seconds
GameFeel.SHOCK_TIME = 0.9 -- seconds until it is gone
GameFeel.SHOCK_TRAUMA = 0.42 -- added to the camera's shake at full strength
GameFeel.SHOCK_JOLT = 0.2 -- how far the cockpit rattles, of 10 to half the screen's height
-- And how far the blow shoves it, the way the blow goes (RAccess17, 2026-12-24): one from the right throws it
-- left, one from ahead back onto the pilot, one from behind forward. It swings back a little past its place.
-- Forward it goes the least, or its outer edges would show.
GameFeel.SHOCK_SHOVE = table.freeze({
	across = 2.2,
	back = 3.2,
	forward = 0.6,
	roll = math.rad(4.5),
	pitchBack = math.rad(5.5),
	pitchForward = math.rad(3),
})
GameFeel.SHOCK_RISE = 0.07 -- seconds
GameFeel.SHOCK_ROLL = math.rad(1.6)
GameFeel.SHOCK_SPARKS = 8 -- at full strength

-- A hull at or under this share is critical: the edges of the screen, the bars, the monitors and the
-- cockpit's lamps beat in red together, with an alarm (RAccess17, 2026-12-23, asked for it plainer).
GameFeel.CRITICAL_SHARE = 0.25
GameFeel.CRITICAL_PERIOD = 1 -- seconds from one beat to the next

-- 0 to 1: how strong the red is at `now`. Quick up, slow down, like a heart.
function GameFeel.criticalBeat(now: number): number
	local t = now / GameFeel.CRITICAL_PERIOD % 1
	return if t < 0.18 then t / 0.18 else (1 - (t - 0.18) / 0.82) ^ 2
end

-- What a melee blow does to the pilots' cameras.
GameFeel.MELEE_TRAUMA = 0.35 -- to whoever lands it
GameFeel.MELEE_SWING_TRAUMA = 0.2
-- And how its own pilot's view goes with the body (Logic/Melee.pose's `turn`), wound up behind the arm and
-- thrown past it: studs right, up and back, degrees of pitch (up) and roll (left). It never yaws, so the
-- blow goes where the pilot looks. The cockpit, looser, swings around the view: of 10 to half the
-- screen's height to the right, and degrees.
GameFeel.MELEE_VIEW = table.freeze({
	back = table.freeze({ x = -0.9, y = -0.5, z = 0.8, pitch = 2, roll = 5 }),
	ahead = table.freeze({ x = 0.8, y = -0.6, z = -1.3, pitch = -4.5, roll = -6 }),
})
GameFeel.MELEE_COCKPIT = table.freeze({ x = 0.55, y = -0.3, roll = 2.4 })

return table.freeze(GameFeel)
