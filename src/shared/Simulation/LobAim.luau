--!strict
-- Where a lobbed shell goes for an aim (docs/combate-controles.md, "Mortero"): the server sends it there
-- (AbilityService) and its pilot's hologram shows it there before it leaves (MortarSightController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)

local LobAim = {}

local GROUND_DEPTH = 300 -- studs down

-- The ground under the point `far` studs along the aim, where it meets something or its reach ends.
function LobAim.ground(eye: Vector3, look: Vector3, far: number): (Vector3, Vector3)
	local at = eye + look * far
	local ground = Workspace:Raycast(
		at - look + Vector3.yAxis,
		Vector3.new(0, -GROUND_DEPTH, 0),
		ShotGroups.params(ShotGroups.SIGHT)
	)
	if ground then
		return ground.Position, ground.Normal
	end
	return at, Vector3.yAxis
end

return LobAim
