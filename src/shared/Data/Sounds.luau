--!strict
-- Sound effects. PLACEHOLDERS: free Creator Store audio (Pro Sound Effects), allowed by RAccess17
-- on 2026-12-21 for the early phases only, to be replaced by the game's own sounds later
-- (CLAUDE.md, "Sin free models"). Every id here is a placeholder until then.

export type Sound = {
	read ids: { string }, -- one picked at random each time
	read volume: number,
	read start: number, -- seconds into the audio where the clip starts
	read length: number, -- seconds played
	read pitch: { min: number, max: number },
}

local Sounds = {}

-- A foot striking the ground (CameraController for the own Frame, LegsController for others,
-- heard in 3D at the foot within ROLL_OFF studs).
Sounds.STEP = table.freeze({
	ids = table.freeze({ "rbxassetid://9118240078", "rbxassetid://9118240197", "rbxassetid://9118240309" }),
	volume = 0.6,
	start = 0.12, -- the clip's first 0.12 s are near silence: the step would sound late
	length = 0.6,
	pitch = table.freeze({ min = 0.9, max = 1.05 }),
}) :: Sound
-- The own steps are quieter than others' are up close: the pilot hears them through the cockpit.
Sounds.OWN_STEP_VOLUME = 0.35
Sounds.STEP_ROLL_OFF = table.freeze({ min = 20, max = 260 }) -- studs

-- A confirmed hit (the hit marker); a weak spot hit plays higher.
Sounds.HIT = table.freeze({
	ids = table.freeze({ "rbxassetid://9116542659" }),
	volume = 0.5,
	start = 0.49, -- the clip opens with half a second of silence (measured: loudness 0 until 0.5 s)
	length = 0.2,
	pitch = table.freeze({ min = 1.5, max = 1.6 }),
}) :: Sound
Sounds.WEAK_SPOT_PITCH = 1.25 -- times the hit's pitch
Sounds.GUARD_PITCH = 0.5 -- the same, stopped by an energy shield

-- Combat (CombatSoundController, RocketController). Each clip starts where its loudness does, as
-- measured in Studio. The own ones play in the pilot's ears, quieter: they are the ones heard most.
export type RollOff = { read min: number, read max: number } -- studs
Sounds.OWN_VOLUME = 0.6
Sounds.FAR = table.freeze({ min = 30, max = 500 }) :: RollOff -- shots, blasts and what warns of one
Sounds.NEAR = table.freeze({ min = 15, max = 150 }) :: RollOff -- motors and reloads

-- By weapon part id.
Sounds.FIRE = table.freeze({
	rifle_assault_kestrel = table.freeze({
		ids = table.freeze({ "rbxassetid://9113177810" }),
		volume = 0.5,
		start = 0,
		length = 0.35,
		pitch = table.freeze({ min = 0.8, max = 0.88 }),
	}) :: Sound,
	launcher_rocket_shrike = table.freeze({
		ids = table.freeze({ "rbxassetid://9120006287" }),
		volume = 0.7,
		start = 0.2,
		length = 0.9,
		pitch = table.freeze({ min = 0.85, max = 0.95 }),
	}) :: Sound,
	shotgun_double_kestrel = table.freeze({
		ids = table.freeze({ "rbxassetid://9112912379" }),
		volume = 0.9,
		start = 0,
		length = 0.9,
		pitch = table.freeze({ min = 0.8, max = 0.86 }),
	}) :: Sound,
	minigun_heavy_vardek = table.freeze({
		ids = table.freeze({ "rbxassetid://9116335315" }),
		volume = 0.45,
		start = 0,
		length = 0.2,
		pitch = table.freeze({ min = 0.85, max = 0.95 }),
	}) :: Sound,
}) :: { [string]: Sound }

-- The barrels' motor, on a loop: `pitch` is standing still and at full speed.
Sounds.SPIN = table.freeze({
	ids = table.freeze({ "rbxassetid://9114583509" }),
	volume = 0.5,
	start = 1.05,
	length = 1.2,
	pitch = table.freeze({ min = 0.6, max = 1.7 }),
}) :: Sound

Sounds.RELOAD_START = table.freeze({
	ids = table.freeze({ "rbxassetid://9113104176" }),
	volume = 0.6,
	start = 0.05,
	length = 0.45,
	pitch = table.freeze({ min = 0.65, max = 0.7 }),
}) :: Sound
Sounds.RELOAD_END = table.freeze({
	ids = table.freeze({ "rbxassetid://9116545827" }),
	volume = 0.9,
	start = 1.12,
	length = 0.4,
	pitch = table.freeze({ min = 0.85, max = 0.9 }),
}) :: Sound
-- Metal on metal, at each knock of the hands (Data/Reloads).
Sounds.RELOAD_KNOCK = table.freeze({
	ids = table.freeze({ "rbxassetid://9116545827" }),
	volume = 0.55,
	start = 1.12,
	length = 0.3,
	pitch = table.freeze({ min = 0.68, max = 0.76 }),
}) :: Sound
-- Weapons that open some other way.
Sounds.RELOAD = table.freeze({
	shotgun_double_kestrel = table.freeze({
		ids = table.freeze({ "rbxassetid://9112911786" }),
		volume = 0.8,
		start = 0,
		length = 0.75,
		pitch = table.freeze({ min = 0.8, max = 0.85 }),
	}) :: Sound,
}) :: { [string]: Sound }

-- By Shoulder part id: each projectile leaving, and a long charge that announces it.
Sounds.LAUNCH = table.freeze({
	sh_microrockets = table.freeze({
		ids = table.freeze({ "rbxassetid://9113051587" }),
		volume = 0.4,
		start = 0,
		length = 0.35,
		pitch = table.freeze({ min = 1.0, max = 1.15 }),
	}) :: Sound,
	sh_mortar = table.freeze({
		ids = table.freeze({ "rbxassetid://9125698534" }),
		volume = 0.9,
		start = 0.28,
		length = 1.0,
		pitch = table.freeze({ min = 0.75, max = 0.82 }),
	}) :: Sound,
	sh_pulse_cannon = table.freeze({
		ids = table.freeze({ "rbxassetid://9114315051" }),
		volume = 0.8,
		start = 0.15,
		length = 0.9,
		pitch = table.freeze({ min = 0.75, max = 0.8 }),
	}) :: Sound,
}) :: { [string]: Sound }
Sounds.CHARGE = table.freeze({
	sh_pulse_cannon = table.freeze({
		ids = table.freeze({ "rbxassetid://9118808396" }),
		volume = 1.6,
		start = 0.45,
		length = 0.7,
		pitch = table.freeze({ min = 0.85, max = 0.9 }),
	}) :: Sound,
}) :: { [string]: Sound }

-- A blast: the smaller it is, the higher and quieter (BLAST_RADIUS sounds as the clip does).
Sounds.BLAST = table.freeze({
	ids = table.freeze({ "rbxassetid://9120379114" }),
	volume = 0.7,
	start = 0,
	length = 1.6,
	pitch = table.freeze({ min = 0.85, max = 0.95 }),
}) :: Sound
Sounds.BLAST_RADIUS = 12 -- studs
Sounds.BLAST_SCALE = table.freeze({ min = 0.6, max = 1.3 })

Sounds.REPULSE = table.freeze({
	ids = table.freeze({ "rbxassetid://9120711172" }),
	volume = 0.8,
	start = 0.2,
	length = 0.65,
	pitch = table.freeze({ min = 0.65, max = 0.7 }),
}) :: Sound

Sounds.GUARD_UP = table.freeze({
	ids = table.freeze({ "rbxassetid://9117406326" }),
	volume = 0.6,
	start = 0,
	length = 0.75,
	pitch = table.freeze({ min = 0.7, max = 0.75 }),
}) :: Sound
Sounds.GUARD_HUM = table.freeze({
	ids = table.freeze({ "rbxassetid://9114245635" }),
	volume = 0.2,
	start = 5.6,
	length = 1.9,
	pitch = table.freeze({ min = 1.0, max = 1.0 }),
}) :: Sound
Sounds.GUARD_DOWN = table.freeze({
	ids = table.freeze({ "rbxassetid://9117406165" }),
	volume = 0.5,
	start = 0,
	length = 0.75,
	pitch = table.freeze({ min = 0.55, max = 0.6 }),
}) :: Sound
Sounds.GUARD_BREAK = table.freeze({
	ids = table.freeze({ "rbxassetid://9116276946" }),
	volume = 0.8,
	start = 0.05,
	length = 1.3,
	pitch = table.freeze({ min = 0.75, max = 0.8 }),
}) :: Sound
Sounds.GUARD_HIT = table.freeze({
	ids = table.freeze({ "rbxassetid://9125624733" }),
	volume = 0.5,
	start = 0.1,
	length = 0.4,
	pitch = table.freeze({ min = 0.9, max = 1.1 }),
}) :: Sound

-- A Frame's shield breaking.
Sounds.SHIELD_BREAK = table.freeze({
	ids = table.freeze({ "rbxassetid://9116276946" }),
	volume = 0.9,
	start = 0.05,
	length = 1.1,
	pitch = table.freeze({ min = 1.15, max = 1.25 }),
}) :: Sound

-- It starts to come back, and it is whole again.
Sounds.SHIELD_RISE = table.freeze({
	ids = table.freeze({ "rbxassetid://9117406326" }),
	volume = 0.3,
	start = 0,
	length = 0.75,
	pitch = table.freeze({ min = 1.0, max = 1.0 }),
}) :: Sound
Sounds.SHIELD_FULL = table.freeze({
	ids = table.freeze({ "rbxassetid://9117406326" }),
	volume = 0.55,
	start = 0,
	length = 0.45,
	pitch = table.freeze({ min = 1.6, max = 1.6 }),
}) :: Sound

-- A turret's laser, and its shot.
Sounds.TURRET_AIM = table.freeze({
	ids = table.freeze({ "rbxassetid://9118808396" }),
	volume = 1.4,
	start = 0.5,
	length = 0.55,
	pitch = table.freeze({ min = 1.35, max = 1.4 }),
}) :: Sound
Sounds.TURRET_FIRE = table.freeze({
	ids = table.freeze({ "rbxassetid://9118173988" }),
	volume = 0.9,
	start = 0,
	length = 0.7,
	pitch = table.freeze({ min = 0.8, max = 0.86 }),
}) :: Sound

-- A melee blow: the servos winding the arm up, its rush, and the metal it meets.
Sounds.MELEE_WINDUP = table.freeze({
	ids = table.freeze({ "rbxassetid://9117406326" }),
	volume = 0.9,
	start = 0,
	length = 0.7,
	pitch = table.freeze({ min = 0.5, max = 0.55 }),
}) :: Sound
Sounds.MELEE_SWING = table.freeze({
	ids = table.freeze({ "rbxassetid://9120711172" }),
	volume = 0.5,
	start = 0.2,
	length = 0.35,
	pitch = table.freeze({ min = 1.35, max = 1.5 }),
}) :: Sound
Sounds.MELEE_HIT = table.freeze({
	ids = table.freeze({ "rbxassetid://9116276946" }),
	volume = 1.1,
	start = 0.05,
	length = 0.8,
	pitch = table.freeze({ min = 0.5, max = 0.56 }),
}) :: Sound

-- The critical hull's alarm, once each beat.
Sounds.CRITICAL = table.freeze({
	ids = table.freeze({ "rbxassetid://9118808396" }),
	volume = 0.55,
	start = 0.5,
	length = 0.16,
	pitch = table.freeze({ min = 0.8, max = 0.8 }),
}) :: Sound

-- A rival's mortar shell is coming down close (RocketController), every INCOMING_PERIOD seconds until it lands.
Sounds.INCOMING = table.freeze({
	ids = table.freeze({ "rbxassetid://9118808396" }),
	volume = 0.7,
	start = 0.5,
	length = 0.12,
	pitch = table.freeze({ min = 1.7, max = 1.7 }),
}) :: Sound
Sounds.INCOMING_PERIOD = 0.35
-- Burning thermite, on a loop: rain on asphalt, which sizzles.
Sounds.THERMITE = table.freeze({
	ids = table.freeze({ "rbxassetid://9112876167" }),
	volume = 0.5,
	start = 2,
	length = 6,
	pitch = table.freeze({ min = 0.8, max = 0.8 }),
}) :: Sound

-- A drone's plasma leaving.
Sounds.PLASMA = table.freeze({
	ids = table.freeze({ "rbxassetid://9114315051" }),
	volume = 0.45,
	start = 0.15,
	length = 0.35,
	pitch = table.freeze({ min = 1.5, max = 1.7 }),
}) :: Sound

Sounds.CLOAK_ON = table.freeze({
	ids = table.freeze({ "rbxassetid://9126079778" }),
	volume = 0.8,
	start = 0.65,
	length = 0.7,
	pitch = table.freeze({ min = 0.95, max = 1.0 }),
}) :: Sound
Sounds.CLOAK_OFF = table.freeze({
	ids = table.freeze({ "rbxassetid://9126000739" }),
	volume = 1.3,
	start = 0.2,
	length = 0.5,
	pitch = table.freeze({ min = 0.9, max = 1.0 }),
}) :: Sound
-- Only heard from close: from afar, nothing gives it away.
Sounds.CLOAK_ROLL_OFF = table.freeze({ min = 10, max = 60 }) :: RollOff

return table.freeze(Sounds)
