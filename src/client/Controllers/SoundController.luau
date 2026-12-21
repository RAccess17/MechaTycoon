--!strict
-- Plays sound effects (Data/Sounds): placeholders for now. A flat sound plays in the pilot's ears,
-- a positioned one from a point in the world. Each play clones a short-lived Sound, cut to its
-- clip with PlaybackRegion, and removes it when done.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)

local SoundController = {}

local function make(spec: Sounds.Sound, volume: number, pitch: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = spec.ids[math.random(1, #spec.ids)]
	sound.Volume = volume
	sound.PlaybackSpeed = pitch * (spec.pitch.min + math.random() * (spec.pitch.max - spec.pitch.min))
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = NumberRange.new(spec.start, spec.start + spec.length)
	return sound
end

-- Seconds a sound may take to start and finish before it is removed anyway: a clip cut with
-- PlaybackRegion seeks first and only sounds about 0.2 s after Play (measured in Studio; removed
-- at the clip's own length, the hit marker never sounded, RAccess17's 2PT on 2026-12-21).
local SAFETY = 3

local function play(sound: Sound, spec: Sounds.Sound, holder: Instance?)
	sound.Parent = holder or SoundService
	local done = false
	local function remove()
		if done then
			return
		end
		done = true
		if holder then
			holder:Destroy()
		else
			sound:Destroy()
		end
	end
	sound.Ended:Once(remove)
	task.delay(spec.length / math.max(sound.PlaybackSpeed, 0.1) + SAFETY, remove)
	sound:Play()
end

-- In the pilot's ears. `pitch` and `volume` scale the spec's.
function SoundController.play(spec: Sounds.Sound, volume: number?, pitch: number?)
	local sound = make(spec, spec.volume * (volume or 1), pitch or 1)
	play(sound, spec, nil)
end

-- From `at` in the world, fading between `rollOff.min` and `rollOff.max` studs.
function SoundController.playAt(spec: Sounds.Sound, at: Vector3, rollOff: { read min: number, read max: number })
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at
	holder.Parent = Workspace.Terrain
	local sound = make(spec, spec.volume, 1)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = rollOff.min
	sound.RollOffMaxDistance = rollOff.max
	play(sound, spec, holder)
end

function SoundController.Init() end

function SoundController.Start()
	-- Load every clip up front: the first step or hit would otherwise play silent while it loads.
	task.spawn(function()
		local preload: { Instance } = {}
		for _, spec in { Sounds.STEP, Sounds.HIT } do
			for _, id in spec.ids do
				local sound = Instance.new("Sound")
				sound.SoundId = id
				table.insert(preload, sound)
			end
		end
		ContentProvider:PreloadAsync(preload)
	end)
end

return SoundController
