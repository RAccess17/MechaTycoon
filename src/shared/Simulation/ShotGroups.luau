--!strict
-- Collision groups that decide what a shot can hit. The server registers them (they
-- replicate); client and server build their raycast params from here.
--   Frame:   a Frame's solid Root. Collides with the world and other Frames; shots pass through.
--   Hitbox:  the six zone boxes. Never collides; only shots see it.
--   Shot:    raycasts for hits: the world and hitboxes.
--   Sight:   raycasts for line of sight: the world only.

local PhysicsService = game:GetService("PhysicsService")

local ShotGroups = {}

ShotGroups.FRAME = "Frame"
ShotGroups.HITBOX = "Hitbox"
ShotGroups.SHOT = "Shot"
ShotGroups.SIGHT = "Sight"

function ShotGroups.register()
	for _, name in { ShotGroups.FRAME, ShotGroups.HITBOX, ShotGroups.SHOT, ShotGroups.SIGHT } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(ShotGroups.SHOT, ShotGroups.FRAME, false)
	PhysicsService:CollisionGroupSetCollidable(ShotGroups.SIGHT, ShotGroups.FRAME, false)
	PhysicsService:CollisionGroupSetCollidable(ShotGroups.SIGHT, ShotGroups.HITBOX, false)
	PhysicsService:CollisionGroupSetCollidable(ShotGroups.HITBOX, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(ShotGroups.HITBOX, ShotGroups.FRAME, false)
	PhysicsService:CollisionGroupSetCollidable(ShotGroups.HITBOX, ShotGroups.HITBOX, false)
end

function ShotGroups.params(group: string, exclude: { Instance }?): RaycastParams
	local params = RaycastParams.new()
	params.CollisionGroup = group
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude or {}
	return params
end

return ShotGroups
