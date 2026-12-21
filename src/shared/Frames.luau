--!strict
-- Which models are Frames. A player's Character is their Frame only while deployed; in the base
-- it is their own avatar on foot (docs/fases.md, Phase 1). Every piece of combat code asks here
-- instead of reading Player.Character, so an avatar is never stepped, hit or drawn as a Frame.
-- FrameBuilder tags every Frame it builds.

local CollectionService = game:GetService("CollectionService")

local Frames = {}

Frames.TAG = "Frame"

function Frames.isFrame(model: Instance?): boolean
	return model ~= nil and CollectionService:HasTag(model, Frames.TAG)
end

-- The player's deployed Frame, or nil while they are on foot (or have no Character).
function Frames.of(player: Player): Model?
	local character = player.Character
	if character and CollectionService:HasTag(character, Frames.TAG) then
		return character
	end
	return nil
end

return Frames
