--!strict
-- Which models are Frames. A player's Character is their Frame only while deployed; in the base
-- it is their own avatar on foot (docs/fases.md, Phase 1). Every piece of combat code asks here
-- instead of reading Player.Character, so an avatar is never stepped, hit or drawn as a Frame.
-- FrameBuilder tags every Frame it builds.

local CollectionService = game:GetService("CollectionService")

local Pilots = require("./Pilots")

local Frames = {}

Frames.TAG = "Frame"

function Frames.isFrame(model: Instance?): boolean
	return model ~= nil and CollectionService:HasTag(model, Frames.TAG)
end

-- The pilot's deployed Frame (Shared/Pilots: a Player or a bot), or nil while they are on foot (or
-- have none).
function Frames.of(pilot: Instance): Model?
	local character = Pilots.body(pilot)
	if character and CollectionService:HasTag(character, Frames.TAG) then
		return character
	end
	return nil
end

-- The middle of a Frame's torso, where a pilot aims at it: its Root's center is down at the hips.
local CHEST = 5 -- studs over the Root's center
function Frames.chest(root: BasePart): Vector3
	return root.Position + Vector3.new(0, CHEST, 0)
end

return Frames
