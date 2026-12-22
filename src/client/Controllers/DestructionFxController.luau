--!strict
-- Draws Frame destruction (Data/Destruction). When the server says a Frame exploded
-- (FrameExploded), it blasts in two beats with debris, and the Frame breaks into PIECES: its arms,
-- weapon, shoulder pod, legs and chassis fly out as blocks of copied parts, bounce, and rest on
-- the ground darkened and smoking until it deploys again; the Frame itself is hidden. When the
-- server says who destroyed whom (FrameDestroyed), the victim gets an ALERTA line and the
-- destruction camera (CameraController, while UI/State/CombatFeedback.down is set) and the killer
-- a SYS line and the kill marker. The Llegada comes in Phase 1.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CloakFxController = require(script.Parent.CloakFxController)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local RocketController = require(script.Parent.RocketController)

type Pilot = Pilots.Pilot

local DestructionFxController = {}

local DEBRIS_HOT = Color3.fromHex("FF8A3D")
local GRAVITY = 196.2
-- The Frame's children thrown as pieces; anything else (its hitboxes, the Root) stays hidden.
local PIECE_NAMES = { "ArmR", "ArmL", "Weapon", "Shoulder", "Legs", "Chassis" }

-- One flying block of copied parts, moved as a rigid body until it rests.
type Piece = {
	parts: { BasePart },
	offsets: { CFrame }, -- each part from the piece's pivot
	cframes: { CFrame },
	pivot: CFrame,
	velocity: Vector3,
	spin: Vector3, -- radians per second about world axes
	floor: number, -- the ground's height under it
	bounces: number,
	resting: boolean,
}

-- A destroyed Frame's pieces: since when, the last smoke block, and the model holding them.
type Wreck = { frame: Model, holder: Model, pieces: { Piece }, lastSmoke: number, smokeAt: BasePart? }
local wrecks: { [Pilot]: Wreck } = {}

type Effect = { part: BasePart, born: number, life: number, update: (age: number) -> () }
local effects: { Effect } = {}

local function block(size: number, color: Color3, material: Enum.Material, at: CFrame): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = Vector3.one * size
	part.CFrame = at
	part.Parent = Workspace
	return part
end

local function between(range: { read min: number, read max: number }): number
	return range.min + math.random() * (range.max - range.min)
end

-- Blocks thrown up and out of the blast; they fall and vanish.
local function debris(at: Vector3)
	local d = Destruction.DEBRIS
	for i = 1, d.count do
		local angle = math.random() * 2 * math.pi
		local velocity = Vector3.new(math.cos(angle), 0.5 + math.random() * 0.8, math.sin(angle)).Unit
			* between(d.speed)
		local hot = i % 3 == 0
		local part = block(
			between(d.size),
			if hot then DEBRIS_HOT else Destruction.WRECK_COLOR,
			if hot then Enum.Material.Neon else Enum.Material.Metal,
			CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		)
		local spin = CFrame.Angles(math.random() * 0.3, math.random() * 0.3, math.random() * 0.3)
		table.insert(effects, {
			part = part,
			born = os.clock(),
			life = d.time,
			update = function(age: number)
				local position = at + velocity * age - Vector3.new(0, GRAVITY * age * age / 2, 0)
				part.CFrame = CFrame.new(position) * part.CFrame.Rotation * spin
			end,
		})
	end
end

local function smoke(from: Vector3)
	local s = Destruction.SMOKE
	local part = block(s.size, s.color, Enum.Material.SmoothPlastic, CFrame.new(from))
	local angle = math.random() * 2 * math.pi
	local drift = Vector3.new(math.cos(angle), 0, math.sin(angle)) * s.drift * math.random()
	table.insert(effects, {
		part = part,
		born = os.clock(),
		life = s.time,
		update = function(age: number)
			local t = age / s.time
			part.Size = Vector3.one * math.max(s.size * (1 - t), 0.05)
			part.CFrame = CFrame.new(from + Vector3.new(0, s.rise * t, 0) + drift * t) * CFrame.Angles(0, t * 2, t)
		end,
	})
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- The ground's height under `at`, or `fallback` with nothing below.
local function groundBelow(at: Vector3, ignore: { Instance }, fallback: number): number
	groundParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -200, 0), groundParams)
	return if hit then hit.Position.Y else fallback
end

-- Copies one visible part of the Frame for a piece: anchored, inert, darkened, Neon dulled.
local function copyOf(part: BasePart, holder: Model): BasePart?
	if part.Transparency >= 1 then
		return nil
	end
	local archivable = part.Archivable
	part.Archivable = true
	local copy = part:Clone()
	part.Archivable = archivable
	if copy == nil then
		return nil
	end
	copy:ClearAllChildren()
	for _, child in part:GetChildren() do
		if child:IsA("DataModelMesh") then
			child:Clone().Parent = copy
		end
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.LocalTransparencyModifier = 0
	copy.Color = copy.Color:Lerp(Destruction.WRECK_COLOR, Destruction.WRECK_SHADE)
	if copy.Material == Enum.Material.Neon then
		copy.Material = Enum.Material.Metal
	end
	copy.Parent = holder
	return copy
end

-- The Frame's parts grouped into its pieces: each arm, the weapon, the shoulder pod and the
-- chassis whole, and the legs split at the hips and knees (each thigh, each shin with its foot,
-- the pelvis), so nothing stays joined at the crotch.
local LEG_PIECES = {
	ThighLShell = "ThighL",
	ThighRShell = "ThighR",
	ShinLShell = "ShinL",
	FootLShell = "ShinL",
	ShinRShell = "ShinR",
	FootRShell = "ShinR",
	PelvisShell = "Pelvis",
}
local function groups(frame: Model): { [string]: { BasePart } }
	CloakFxController.reveal(frame)
	local found: { [string]: { BasePart } } = {}
	local function add(key: string, container: Instance)
		local list = found[key] or {}
		for _, part in container:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 1 then
				table.insert(list, part)
			end
		end
		if container:IsA("BasePart") and container.Transparency < 1 then
			table.insert(list, container)
		end
		found[key] = list
	end
	for _, name in PIECE_NAMES do
		local source = frame:FindFirstChild(name)
		if source == nil then
			continue
		end
		local visual = if name == "Legs" then source:FindFirstChild("Visual") else nil
		if visual then
			for _, shell in visual:GetChildren() do
				add(LEG_PIECES[shell.Name] or "Pelvis", shell)
			end
		else
			add(name, source)
		end
	end
	return found
end

-- Breaks `frame` into its pieces at the blast `at` and hides it.
local function shatter(player: Pilot, frame: Model, at: Vector3)
	local old = wrecks[player]
	if old then
		old.holder:Destroy()
	end
	local holder = Instance.new("Model")
	holder.Name = "Wreck"
	local p = Destruction.PIECES
	local ignore: { Instance } = { holder }
	for _, other in Pilots.all() do
		local otherFrame = Frames.of(other)
		if otherFrame then
			table.insert(ignore, otherFrame)
		end
	end
	local pieces: { Piece } = {}
	local smokeAt: BasePart? = nil
	for key, originals in groups(frame) do
		local parts: { BasePart }, offsets: { CFrame }, cframes: { CFrame } = {}, {}, {}
		local center = Vector3.zero
		for _, original in originals do
			center += original.Position
		end
		if #originals == 0 then
			continue
		end
		-- The piece turns about the middle of what is drawn (the chassis's hitboxes are invisible
		-- and much bigger: around its bounding box it hung in the air).
		local pivot = CFrame.new(center / #originals) * frame:GetPivot().Rotation
		for _, original in originals do
			local copy = copyOf(original, holder)
			if copy then
				table.insert(parts, copy)
				local offset: CFrame = pivot:Inverse() * original.CFrame
				table.insert(offsets, offset)
				table.insert(cframes, original.CFrame)
			end
		end
		if #parts == 0 then
			continue
		end
		if key == "Chassis" then
			smokeAt = parts[1]
		end
		local out = pivot.Position - at
		local flat = Vector3.new(out.X, 0, out.Z)
		if flat.Magnitude < 0.5 then
			local angle = math.random() * 2 * math.pi
			flat = Vector3.new(math.cos(angle), 0, math.sin(angle))
		end
		local heavy = key == "Chassis"
		local speed = between(p.speed) * (if heavy then p.heavy else 1)
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * math.pi * p.spin
		table.insert(pieces, {
			parts = parts,
			offsets = offsets,
			cframes = cframes,
			pivot = pivot,
			velocity = (flat.Unit + Vector3.new(0, p.up * (0.8 + math.random() * 0.4), 0)).Unit * speed,
			spin = if heavy then spin * p.heavy else spin,
			floor = groundBelow(pivot.Position, ignore, pivot.Y - 20),
			bounces = 0,
			resting = false,
		})
	end
	holder.Parent = Workspace
	for _, part in frame:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = 1 -- here only: the Frame is replaced by its pieces until it deploys
		end
	end
	wrecks[player] = { frame = frame, holder = holder, pieces = pieces, lastSmoke = 0, smokeAt = smokeAt }
end

-- How far the piece's lowest corner, at `pivot`, sits below the ground (0 when above it).
local function sunk(piece: Piece, pivot: CFrame): number
	local lowest = math.huge
	for i, offset in piece.offsets do
		local cframe = pivot * offset
		local half = piece.parts[i].Size / 2
		local reach = math.abs(cframe.XVector.Y) * half.X
			+ math.abs(cframe.YVector.Y) * half.Y
			+ math.abs(cframe.ZVector.Y) * half.Z
		lowest = math.min(lowest, cframe.Y - reach)
	end
	return math.max(piece.floor - lowest, 0)
end

local function stepPiece(piece: Piece, dt: number)
	if piece.resting then
		return
	end
	local p = Destruction.PIECES
	piece.velocity -= Vector3.new(0, GRAVITY * dt, 0)
	local turn = piece.spin * dt
	local rotation = CFrame.fromAxisAngle(if turn.Magnitude > 1e-6 then turn.Unit else Vector3.yAxis, turn.Magnitude)
		* piece.pivot.Rotation
	local pivot = CFrame.new(piece.pivot.Position + piece.velocity * dt) * rotation
	local below = sunk(piece, pivot)
	if below > 0 and piece.velocity.Y < 0 then
		-- Hit the ground: lift it out, bounce, and after the last bounce lie there.
		pivot += Vector3.new(0, below, 0)
		piece.bounces += 1
		if piece.bounces > p.bounces then
			piece.resting = true
		else
			piece.velocity = Vector3.new(piece.velocity.X, -piece.velocity.Y, piece.velocity.Z) * p.keep
			piece.spin *= p.keep
		end
	end
	piece.pivot = pivot
	for i, offset in piece.offsets do
		piece.cframes[i] = pivot * offset
	end
	Workspace:BulkMoveTo(piece.parts, piece.cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function watch(player: Pilot)
	player:GetAttributeChangedSignal(Destruction.DOWN):Connect(function()
		if player:GetAttribute(Destruction.DOWN) ~= true then
			local wreck = wrecks[player]
			if wreck then
				wreck.holder:Destroy()
				wrecks[player] = nil
			end
			if player == Players.LocalPlayer then
				CombatFeedback.setDown(nil) -- deployed again
			end
		end
	end)
end

local function update(dt: number)
	local now = os.clock()
	for player, wreck in wrecks do
		if player.Parent == nil or (Pilots.body(player) ~= wreck.frame and Pilots.body(player) ~= nil) then
			wreck.holder:Destroy()
			wrecks[player] = nil
			continue
		end
		for _, piece in wreck.pieces do
			stepPiece(piece, dt)
		end
		local at = wreck.smokeAt
		if at and now - wreck.lastSmoke >= Destruction.SMOKE.every then
			wreck.lastSmoke = now
			smoke(at.Position)
		end
	end
	for i = #effects, 1, -1 do
		local effect = effects[i]
		local age = now - effect.born
		if age >= effect.life then
			effect.part:Destroy()
			table.remove(effects, i)
		else
			effect.update(age)
		end
	end
end

local function onExploded(value: { Player: Pilot, At: Vector3, Radius: number })
	RocketController.blast(value.At, value.Radius)
	task.delay(Destruction.BLAST_SECOND_DELAY, function()
		RocketController.blast(value.At + Vector3.new(0, 2, 0), value.Radius * Destruction.BLAST_SECOND_SCALE)
		debris(value.At)
	end)
	local frame = Frames.of(value.Player)
	if frame then
		shatter(value.Player, frame, value.At)
	end
end

function DestructionFxController.Init() end

function DestructionFxController.Start()
	local function forget(pilot: Pilot)
		local wreck = wrecks[pilot]
		if wreck then
			wreck.holder:Destroy()
			wrecks[pilot] = nil
		end
	end
	local bots = ReplicatedStorage:WaitForChild(Pilots.FOLDER)
	for _, pilot in Pilots.all() do
		watch(pilot)
	end
	Players.PlayerAdded:Connect(watch)
	bots.ChildAdded:Connect(watch)
	Players.PlayerRemoving:Connect(forget)
	bots.ChildRemoved:Connect(forget)
	Net.FrameDestroyed.On(function(value: { Victim: Pilot, By: Pilot })
		local me = Players.LocalPlayer
		if value.Victim == me then
			local now = os.clock()
			local by = if value.By ~= me then value.By.Name else nil
			CombatFeedback.setDown({ by = by, at = now, respawnAt = now + Destruction.RESPAWN_TIME })
			-- Usernames are ASCII, so string.upper is safe on them (not on "ó").
			local text = if by then `ARMAZÓN DESTRUIDO POR {string.upper(by)}` else "ARMAZÓN DESTRUIDO"
			CombatFeedback.addLine("ALERTA", text, true)
		elseif value.By == me then
			CombatFeedback.confirmKill()
			CombatFeedback.addLine("SYS", `OBJETIVO DESTRUIDO: {string.upper(value.Victim.Name)}`, false)
		end
	end)
	Net.FrameExploded.On(onExploded)
	RunService.Heartbeat:Connect(FrameBudget.wrap("DestructionFx", update))
end

return DestructionFxController
