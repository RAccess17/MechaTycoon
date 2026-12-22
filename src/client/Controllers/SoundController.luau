--!strict
-- Plays sound effects (Data/Sounds): placeholders for now. A flat sound plays in the pilot's ears,
-- a positioned one from a point in the world. Each play takes a Sound cut to its clip with
-- PlaybackRegion, and leaves it for the next one when done: a minigun plays 15 a second.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Charm = require(ReplicatedStorage.Packages.Charm)
local SettingsState = require(script.Parent.Parent.UI.State.SettingsState)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)

local SoundController = {}

-- Every effect goes through it: its volume is the player's option.
local group = Instance.new("SoundGroup")
group.Name = "Effects"
group.Parent = SoundService

-- A Sound with the point it plays from; without one it plays in the pilot's ears.
type Voice = { sound: Sound, at: Attachment?, plays: number, busy: boolean }

-- Per clip, flat and positioned apart. No more than MAX_VOICES of one play at once.
local flat: { [Sounds.Sound]: { Voice } } = {}
local placed: { [Sounds.Sound]: { Voice } } = {}
local MAX_VOICES = 16

-- Seconds a sound may take to start and finish before its voice is freed anyway: a clip cut with
-- PlaybackRegion seeks first, so it sounds a little after Play (stopped at the clip's own length,
-- the hit marker never sounded, RAccess17's 2PT on 2026-12-21).
local SAFETY = 3

local function cut(sound: Sound, spec: Sounds.Sound)
	sound.SoundGroup = group
	sound.SoundId = spec.ids[math.random(1, #spec.ids)]
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = NumberRange.new(spec.start, spec.start + spec.length)
end

local function rollOffOf(sound: Sound, rollOff: Sounds.RollOff)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = rollOff.min
	sound.RollOffMaxDistance = rollOff.max
end

local function voiceOf(pool: { [Sounds.Sound]: { Voice } }, spec: Sounds.Sound): Voice?
	local voices = pool[spec]
	if voices == nil then
		voices = {}
		pool[spec] = voices
	end
	for _, voice in voices do
		if not voice.busy then
			return voice
		end
	end
	if #voices >= MAX_VOICES then
		return nil
	end
	local sound = Instance.new("Sound")
	cut(sound, spec)
	local at: Attachment? = nil
	if pool == placed then
		local point = Instance.new("Attachment")
		point.Parent = Workspace.Terrain
		at = point
	end
	sound.Parent = at or SoundService
	local voice: Voice = { sound = sound, at = at, plays = 0, busy = false }
	sound.Ended:Connect(function()
		voice.busy = false
	end)
	table.insert(voices, voice)
	return voice
end

local function start(voice: Voice, spec: Sounds.Sound, volume: number, pitch: number)
	local sound = voice.sound
	if #spec.ids > 1 then
		cut(sound, spec)
	end
	sound.Volume = spec.volume * volume
	sound.PlaybackSpeed = pitch * (spec.pitch.min + math.random() * (spec.pitch.max - spec.pitch.min))
	voice.busy = true
	voice.plays += 1
	local play = voice.plays
	task.delay(spec.length / math.max(sound.PlaybackSpeed, 0.1) + SAFETY, function()
		if voice.plays == play then
			voice.busy = false
		end
	end)
	sound:Play()
end

-- In the pilot's ears. `pitch` and `volume` scale the spec's.
function SoundController.play(spec: Sounds.Sound, volume: number?, pitch: number?)
	local voice = voiceOf(flat, spec)
	if voice then
		start(voice, spec, volume or 1, pitch or 1)
	end
end

-- From `at` in the world, fading between `rollOff.min` and `rollOff.max` studs.
function SoundController.playAt(
	spec: Sounds.Sound,
	at: Vector3,
	rollOff: Sounds.RollOff,
	volume: number?,
	pitch: number?
)
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - at).Magnitude > rollOff.max then
		return -- out of earshot: it leaves its voice to one that is not
	end
	local voice = voiceOf(placed, spec)
	if voice and voice.at then
		voice.at.WorldPosition = at
		rollOffOf(voice.sound, rollOff)
		start(voice, spec, volume or 1, pitch or 1)
	end
end

-- A clip that repeats until the caller destroys it: from `holder`, or in the pilot's ears.
function SoundController.loop(spec: Sounds.Sound, holder: Instance?, rollOff: Sounds.RollOff): Sound
	local sound = Instance.new("Sound")
	cut(sound, spec)
	sound.LoopRegion = sound.PlaybackRegion
	sound.Looped = true
	sound.Volume = spec.volume * (if holder then 1 else Sounds.OWN_VOLUME)
	sound.PlaybackSpeed = spec.pitch.min
	rollOffOf(sound, rollOff)
	sound.Parent = holder or SoundService
	sound:Play()
	return sound
end

-- Every clip in a table of Data/Sounds, whatever the depth.
local function gather(value: any, into: { Instance })
	if type(value) ~= "table" then
		return
	elseif value.ids then
		for _, id in value.ids do
			local sound = Instance.new("Sound")
			sound.SoundId = id
			table.insert(into, sound)
		end
		return
	end
	for _, inner in value do
		gather(inner, into)
	end
end

function SoundController.Init() end

function SoundController.Start()
	Charm.effect(function()
		group.Volume = SettingsState.values().volume
	end)
	-- Load every clip up front: the first step or hit would otherwise play silent while it loads.
	task.spawn(function()
		local preload: { Instance } = {}
		gather(Sounds, preload)
		ContentProvider:PreloadAsync(preload)
	end)
end

return SoundController
