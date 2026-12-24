--!strict
-- What falls off a Frame and lies on the ground a moment (an old magazine, ReloadFx): each a box with weight that
-- flies, bounces, tips onto a side and stays, then clears away. It is worked out here and not left to the engine's
-- physics: under Server Authority every correction winds the local physics back too, and a magazine halfway down
-- jumped back up into the air (measured on 2026-12-24). Only a look, on this screen alone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)

local FallingPieces = {}

local FALL = 100 -- studs/s²: about half the world's, since something this big looks light falling at a person's scale
local LIFE = 2.6 -- seconds
local FADE = 0.35 -- the last of them, clearing
local MOST = 6 -- at once; the oldest goes first
local BOUNCE = 0.28 -- of its speed down, back up
local SCRAPE = 0.55 -- of its speed along the ground, left after touching it
local STILL = 9 -- studs/s: under this it does not bounce again
local TIP = 11 -- 1/s: how fast it tips onto its side
local GROUND = 80 -- studs under it where the ground is looked for

type Piece = {
	model: Model,
	parts: { BasePart },
	offsets: { CFrame }, -- from the middle of its box
	clear: { number },
	half: Vector3, -- of its box
	at: CFrame,
	speed: Vector3,
	spin: Vector3, -- radians a second, in the world
	down: boolean, -- it has settled on the ground
	born: number,
}
local pieces: { Piece } = {}
local sight = ShotGroups.params(ShotGroups.SIGHT)

local function forget(index: number)
	pieces[index].model:Destroy()
	table.remove(pieces, index)
end

-- Drops a copy of `parts`, as one piece, from where they are.
function FallingPieces.drop(parts: { BasePart }, speed: Vector3, spin: Vector3)
	local first = parts[1]
	if first == nil then
		return
	end
	-- Its box, along the first part's own axes.
	local low: Vector3, high: Vector3 = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in parts do
		local at = first.CFrame:ToObjectSpace(part.CFrame)
		local half = part.Size / 2
		local reach = Vector3.new(
			math.abs(at.XVector.X) * half.X + math.abs(at.YVector.X) * half.Y + math.abs(at.ZVector.X) * half.Z,
			math.abs(at.XVector.Y) * half.X + math.abs(at.YVector.Y) * half.Y + math.abs(at.ZVector.Y) * half.Z,
			math.abs(at.XVector.Z) * half.X + math.abs(at.YVector.Z) * half.Y + math.abs(at.ZVector.Z) * half.Z
		)
		low = low:Min(at.Position - reach) :: Vector3
		high = high:Max(at.Position + reach) :: Vector3
	end
	local middle = first.CFrame * CFrame.new((low + high) / 2)
	local model = Instance.new("Model")
	model.Name = "FallenPiece"
	local copies: { BasePart }, offsets: { CFrame }, clear: { number } = {}, {}, {}
	for _, part in parts do
		local copy: BasePart = part:Clone()
		copy:ClearAllChildren()
		copy.Anchored = true
		copy.CanCollide, copy.CanQuery, copy.CanTouch = false, false, false
		copy.CastShadow = true
		copy.LocalTransparencyModifier = 0
		copy.Parent = model
		local offset: CFrame = middle:ToObjectSpace(part.CFrame)
		table.insert(copies, copy)
		table.insert(offsets, offset)
		table.insert(clear, copy.Transparency)
	end
	model.Parent = Workspace
	table.insert(pieces, {
		model = model,
		parts = copies,
		offsets = offsets,
		clear = clear,
		half = (high - low) / 2,
		at = middle,
		speed = speed,
		spin = spin,
		down = false,
		born = os.clock(),
	})
	if #pieces > MOST then
		forget(1)
	end
end

-- How far under its middle its box reaches, turned as it is.
local function below(piece: Piece): number
	local at, half = piece.at, piece.half
	return math.abs(at.XVector.Y) * half.X + math.abs(at.YVector.Y) * half.Y + math.abs(at.ZVector.Y) * half.Z
end

-- Turns it a little toward lying on the side nearest the ground. Returns the radians left.
local function tip(piece: Piece, dt: number): number
	local best, most = Vector3.yAxis, 0
	local half = piece.half
	local long = math.max(half.X, half.Y, half.Z)
	for axis, reach in
		{ [piece.at.XVector] = half.X, [piece.at.YVector] = half.Y, [piece.at.ZVector] = half.Z } :: { [Vector3]: number }
	do
		-- A long one never stays standing on its end.
		local stands = reach == long and long > 1.25 * math.min(half.X, half.Y, half.Z)
		if not stands and math.abs(axis.Y) > most then
			best, most = axis * math.sign(axis.Y), math.abs(axis.Y)
		end
	end
	local around = best:Cross(Vector3.yAxis)
	local angle = math.acos(math.clamp(best.Y, -1, 1))
	if around.Magnitude < 1e-4 or angle < 1e-3 then
		return 0
	end
	local turn = CFrame.fromAxisAngle(around.Unit, angle * (1 - math.exp(-TIP * dt)))
	piece.at = CFrame.new(piece.at.Position) * turn * piece.at.Rotation
	return angle
end

local function move(piece: Piece, dt: number)
	piece.speed -= Vector3.new(0, FALL * dt, 0)
	local step = piece.speed * dt
	local position = piece.at.Position
	local along = Vector3.new(step.X, 0, step.Z)
	if along.Magnitude > 1e-3 then
		local reach = math.min(piece.half.X, piece.half.Y, piece.half.Z)
		local wall = Workspace:Raycast(position, along + along.Unit * reach, sight)
		if wall and math.abs(wall.Normal.Y) < 0.5 then
			local into = piece.speed:Dot(wall.Normal)
			piece.speed -= wall.Normal * into * (1 + BOUNCE)
			step = piece.speed * dt
		end
	end
	local ground = Workspace:Raycast(position, Vector3.new(0, -GROUND, 0), sight)
	local rate = piece.spin.Magnitude
	local turn = if rate > 1e-3 then CFrame.fromAxisAngle(piece.spin / rate, rate * dt) else CFrame.identity
	piece.at = CFrame.new(position + step) * turn * piece.at.Rotation
	if ground == nil then
		return
	end
	local floor = ground.Position.Y + below(piece)
	if piece.at.Position.Y > floor then
		return
	end
	-- It touches: up again a little, slower each time, and onto its nearest side.
	local fast = -piece.speed.Y
	piece.speed = Vector3.new(piece.speed.X * SCRAPE, if fast > STILL then fast * BOUNCE else 0, piece.speed.Z * SCRAPE)
	piece.spin *= SCRAPE
	local left = tip(piece, dt)
	if fast <= STILL then
		piece.spin = Vector3.zero
		piece.down = left < 0.01 and piece.speed.Magnitude < 0.5
	end
	local at = piece.at.Position
	piece.at = CFrame.new(at.X, ground.Position.Y + below(piece), at.Z) * piece.at.Rotation
end

-- Moves them all and clears away those that have lain long enough; once a frame (MechaFxController).
function FallingPieces.step(dt: number)
	local now = os.clock()
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		local left = LIFE - (now - piece.born)
		if left <= 0 then
			forget(index)
			continue
		end
		if not piece.down then
			move(piece, math.min(dt, 1 / 30))
			for i, part in piece.parts do
				part.CFrame = piece.at * piece.offsets[i]
			end
		end
		if left < FADE then
			for i, part in piece.parts do
				part.Transparency = 1 - (1 - piece.clear[i]) * left / FADE
			end
		end
	end
end

return FallingPieces
