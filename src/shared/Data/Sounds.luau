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

return table.freeze(Sounds)
