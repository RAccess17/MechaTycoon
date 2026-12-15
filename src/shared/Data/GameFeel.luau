--!strict
-- Game feel numbers (docs/combate-controles.md, "Sensación (game feel)" and "Mareo";
-- docs/direccion-arte.md, "Reglas de peso"). Starting values to tune in Phase 0 playtests.
-- Weapon recoil lives with each weapon in Data/Weapons.

local Locomotion = require("./Locomotion")

local GameFeel = {}

-- Recoil envelope (Logic/Recoil): the kick peaks after RECOIL_RISE seconds, overshoots a little
-- past rest (the servo settles, Bungie's boxing analogy) and is back at rest after the weapon's
-- recoil.recover seconds.
GameFeel.RECOIL_RISE = 0.02
GameFeel.RECOIL_MAX = 1.6 -- cap on overlapping kicks during sustained fire

-- Camera sway from steps: vertical only and at most 0.3 studs (spec, "Mareo"), at full run speed.
GameFeel.STEP_BOB = 0.3
-- Studs per step by leg type: short quick steps on light legs, long slow ones on heavy legs.
GameFeel.STRIDE = table.freeze({
	Biped = 12,
	Digitigrade = 9,
	Reinforced = 14,
}) :: { [Locomotion.LegsType]: number }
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
-- A Biped's 8-stud jump lands at about 55 studs/s: a thump (0.43); a drop from high, more.
GameFeel.LAND_MIN = 15
GameFeel.LAND_FULL = 90
GameFeel.LAND_TRAUMA = 0.8
-- Landing dip: the eye sinks up to LAND_DIP studs (scaled like the trauma), bottoms out after
-- LAND_DIP_RISE seconds, rebounds a little past rest and settles by LAND_DIP_TIME (Logic/Recoil's
-- envelope: the weight lands, the legs absorb it).
GameFeel.LAND_DIP = 0.8
GameFeel.LAND_DIP_RISE = 0.06
GameFeel.LAND_DIP_TIME = 0.4
-- Below this vertical speed (studs/s) the Frame counts as on the ground for steps and landings.
GameFeel.GROUND_SPEED = 5

-- Hit confirmation (docs/combate-controles.md): the reticle marker and the tinted zone.
GameFeel.HIT_MARKER_TIME = 0.12
GameFeel.HIT_TINT_TIME = 0.15
-- Damage taken: direction blob on the screen edge (docs/ui-ux.md, "Daño recibido": 3 s).
GameFeel.DAMAGE_TIME = 3
GameFeel.DAMAGE_MARKS = 4 -- at most this many directions at once; a repeat refreshes its own

return table.freeze(GameFeel)
