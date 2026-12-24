--!strict
-- Where this player's Frame is being hit from (Logic/DamageRing), read on every frame by the HUD's ring and by
-- the arrow (DamageArrowController): a plain table, not an atom, so no hit re-renders anything. Only what the
-- server says fills it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DamageRing = require(ReplicatedStorage.Shared.Logic.DamageRing)

local DamageState = {}

local ring = DamageRing.new()

local function seen(x: number, y: number, z: number): boolean
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return true
	end
	local way = camera.CFrame:VectorToObjectSpace(Vector3.new(x, y, z))
	local tall = math.tan(math.rad(camera.FieldOfView) / 2)
	local view = camera.ViewportSize
	return DamageRing.inView(way.X, way.Y, -way.Z, tall * view.X / math.max(view.Y, 1), tall)
end

-- `share` of the whole Frame was struck from `way`: from the Frame to where it came from, in the world. Nothing
-- to mark right over or under it.
function DamageState.add(way: Vector3, share: number)
	local far = Vector3.new(way.X, 0, way.Z).Magnitude
	if far > 1e-3 then
		local x, y, z = way.X / far, way.Y / far, way.Z / far
		DamageRing.add(ring, x, y, z, share, os.clock(), not seen(x, y, z))
	end
end

function DamageState.clear()
	ring.marks = {}
end

-- The way the camera looks on the ground, unit length.
function DamageState.forward(): (number, number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return 0, -1
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		-- Looking straight up or down: the camera's up vector still says which way it faces.
		local up = camera.CFrame.UpVector * (if look.Y > 0 then -1 else 1)
		flat = Vector3.new(up.X, 0, up.Z)
	end
	flat = flat.Unit
	return flat.X, flat.Z
end

function DamageState.ways(): { DamageRing.Way }
	local camera = Workspace.CurrentCamera
	if camera == nil or #ring.marks == 0 then
		return {}
	end
	local fx, fz = DamageState.forward()
	return DamageRing.ways(ring, os.clock(), fx, fz, seen)
end

return DamageState
