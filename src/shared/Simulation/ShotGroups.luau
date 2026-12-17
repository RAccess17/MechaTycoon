--!strict
-- Collision groups that decide what a shot can hit. The server registers them (they
-- replicate); client and server build their raycast params from here.
--   Frame:   a Frame's solid Root. Collides with the world and other Frames; shots pass through.
--   Body:    a wider box around each Frame that only collides with other Frames' Body, so two
--            Frames stop shoulder to shoulder instead of sinking into each other, while walls,
--            cover and steps still meet the narrow Root (asked by RAccess17 on 2026-12-17).
--   Hitbox:  the six zone boxes. Never collides; only shots see it.
--   Shot:    raycasts for hits: the world and hitboxes.
--   Sight:   raycasts for line of sight: the world only.

local PhysicsService = game:GetService("PhysicsService")

local ShotGroups = {}

ShotGroups.FRAME = "Frame"
ShotGroups.HITBOX = "Hitbox"
ShotGroups.SHOT = "Shot"
ShotGroups.SIGHT = "Sight"
ShotGroups.BODY = "Body"

function ShotGroups.register()
	local all = { ShotGroups.FRAME, ShotGroups.HITBOX, ShotGroups.SHOT, ShotGroups.SIGHT, ShotGroups.BODY }
	for _, name in all do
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
	PhysicsService:CollisionGroupSetCollidable(ShotGroups.BODY, "Default", false)
	for _, name in all do
		PhysicsService:CollisionGroupSetCollidable(ShotGroups.BODY, name, name == ShotGroups.BODY)
	end
end

function ShotGroups.params(group: string, exclude: { Instance }?): RaycastParams
	local params = RaycastParams.new()
	params.CollisionGroup = group
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude or {}
	return params
end

return ShotGroups
