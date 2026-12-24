--!strict
-- Molten thermite stuck to a model: hot discs laid on the faces of its larger parts, which go with them while they
-- move and cool to a dark crust (ThermiteFxController). Its own parts, anchored and placed on each frame: the
-- cockpit's copy of the arms is anchored too, so nothing could be welded to it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Hitscan = require(ReplicatedStorage.Shared.Logic.Hitscan)

local Stains = {}

local CRUST = Color3.fromHex("1E2124")
local RIM, CORE = Color3.fromHex("B8400F"), Color3.fromHex("E8641E")
local THICK = 0.07 -- studs
local SMALLEST = 0.45 -- studs across a face that takes one
local SHARE = 0.85 -- of its face's width, at most
local PULSE = 5 -- radians a second its heart beats
local FACING = 0.15 -- how squarely a face must look at the pilot, 0 to 1
local OUTSIDE = 25 -- studs
local EVERY = { "Chassis", "ArmL", "ArmR", "Legs", "Weapon", "Shoulder" } -- what may be in the way
local TRIES = 220 -- points looked at, at most, to find the ones the pilot sees

type Disc = { part: Part, host: BasePart, offset: CFrame, size: number, core: boolean, phase: number }
export type Set = { model: Model, discs: { Disc } }

local FACES = {
	Vector3.xAxis,
	-Vector3.xAxis,
	Vector3.yAxis,
	-Vector3.yAxis,
	Vector3.zAxis,
	-Vector3.zAxis,
}

local function disc(color: Color3): Part
	local part = Instance.new("Part")
	part.Name = "Stain"
	part.Shape = Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Parent = Workspace
	return part
end

-- Where one goes: on which part, in its space, how wide, and the way out of the face.
type Spot = { host: BasePart, at: Vector3, out: Vector3, width: number }

local function isRound(host: BasePart): boolean
	return host:IsA("Part") and host.Shape ~= Enum.PartType.Block
end

-- A point of a face of `host`, or nil if it is too small for one.
local function spotOn(host: BasePart, out: Vector3, most: number, random: Random): Spot?
	local size = host.Size
	local along = if math.abs(out.X) > 0.5 then Vector3.zAxis else Vector3.xAxis
	local across = out:Cross(along)
	local long, wide = math.abs(size:Dot(along)), math.abs(size:Dot(across))
	if math.min(long, wide) < SMALLEST then
		return nil
	end
	local round = isRound(host)
	local width = math.min(math.min(long, wide) * (if round then 0.5 else SHARE), most) * random:NextNumber(0.55, 1)
	return {
		host = host,
		at = out * math.abs(size:Dot(out)) / 2
			+ along * random:NextNumber(-1, 1) * math.max(long - width, 0) / 2
			+ across * random:NextNumber(-1, 1) * (if round then 0 else math.max(wide - width, 0) / 2),
		out = out,
		width = width,
	}
end

-- Whether no other part is in the way of that point from `eye`.
local function open(spot: Spot, eye: Vector3, parts: { BasePart }): boolean
	local way = spot.host.CFrame:PointToWorldSpace(spot.at) - eye
	for _, part in parts do
		if part ~= spot.host then
			local o, d, half = part.CFrame:PointToObjectSpace(eye), part.CFrame:VectorToObjectSpace(way), part.Size / 2
			local met = Hitscan.rayBox(o.X, o.Y, o.Z, d.X, d.Y, d.Z, half.X, half.Y, half.Z)
			if met and met < 0.99 then
				return false
			end
		end
	end
	return true
end

-- Whether it shows: to `camera`'s pilot, facing them and within their view; or, without one, to whoever stands in
-- front of that face.
local function shows(spot: Spot, camera: Camera?, parts: { BasePart }): boolean
	local point = spot.host.CFrame:PointToWorldSpace(spot.at)
	local out = spot.host.CFrame:VectorToWorldSpace(spot.out)
	if camera == nil then
		return out.Y > -0.3 and open(spot, point + out * OUTSIDE, parts)
	end
	local eye = camera.CFrame.Position
	if out:Dot((point - eye).Unit) > -FACING then
		return false
	end
	local _, within = camera:WorldToViewportPoint(point)
	return within and open(spot, eye, parts)
end

-- Up to `count` stains no wider than `most` studs on the parts under `inside` of `model`. `camera`: only where its
-- pilot sees them; without it, all over the outside.
function Stains.new(model: Model, count: number, most: number, camera: Camera?, inside: { string }): Set
	local random = Random.new()
	local function gather(names: { string }): { BasePart }
		local parts: { BasePart } = {}
		for _, name in names do
			local child = model:FindFirstChild(name)
			for _, part in if child then child:GetDescendants() else {} do
				if part:IsA("BasePart") and part.Transparency < 0.5 then
					table.insert(parts, part)
				end
			end
		end
		return parts
	end
	local hosts: { BasePart } = {}
	for _, part in gather(inside) do
		if part.Material ~= Enum.Material.Neon then
			table.insert(hosts, part)
		end
	end
	table.sort(hosts, function(a: BasePart, b: BasePart): boolean
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	local spots: { Spot } = {}
	local all = gather(EVERY)
	for _ = 1, if #hosts > 0 then TRIES else 0 do
		if #spots >= count then
			break
		end
		-- The larger ones more often.
		local host = hosts[math.ceil(#hosts * random:NextNumber() ^ 2 + 1e-6)]
		local spot = spotOn(host, FACES[random:NextInteger(1, #FACES)], most, random)
		if spot and shows(spot, camera, all) then
			table.insert(spots, spot)
		end
	end
	local discs: { Disc } = {}
	for _, spot in spots do
		local along = if math.abs(spot.out.X) > 0.5 then Vector3.zAxis else Vector3.xAxis
		for core = 0, 1 do
			local inner = core == 1
			table.insert(discs, {
				part = disc(if inner then CORE else RIM),
				host = spot.host,
				-- A cylinder's length is X: along the face's normal.
				offset = CFrame.fromMatrix(spot.at + spot.out * core * THICK * 0.4, spot.out, along),
				size = spot.width * (if inner then 0.6 else 1),
				core = inner,
				phase = random:NextNumber(0, 6),
			})
		end
	end
	return { model = model, discs = discs }
end

-- Puts them where their parts are now. `heat`: 1 molten, 0 cold and gone.
function Stains.step(set: Set, now: number, heat: number)
	for _, each in set.discs do
		if each.host.Parent == nil then
			each.part.Transparency = 1
			continue
		end
		local beat = if each.core then 0.9 + 0.1 * math.sin(now * PULSE + each.phase) else 1
		local width = each.size * beat * math.min(heat * 2, 1)
		each.part.Size = Vector3.new(THICK, math.max(width, 0.05), math.max(width, 0.05))
		each.part.CFrame = each.host.CFrame * each.offset
		if heat < 1 then
			each.part.Color = CRUST:Lerp(if each.core then CORE else RIM, heat)
		end
	end
end

function Stains.clear(set: Set)
	for _, each in set.discs do
		each.part:Destroy()
	end
end

return Stains
