--!strict
-- Draws the Energy Shield (Data/Abilities.Guard; docs/direccion-arte.md, "Efectos de los Tácticos"):
-- a curved, see-through field with a bright edge that grows out of the emitter on the left forearm and
-- goes back into it. On other Frames it stands in the very box the server stops shots with, and an
-- invisible hitbox there makes this screen's shots end on it. Its color goes from the cockpit's orange
-- to alarm red as it runs out, and it flickers near the end, so a rival reads how much is left. A
-- stopped hit (the server's GuardHit) lights the panels around it. The pilot sees their own further
-- away and fainter, to look and aim through it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local CameraController = require(script.Parent.CameraController)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Guard = require(ReplicatedStorage.Shared.Logic.Guard)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)
local WeaponPose = require(ReplicatedStorage.Shared.Logic.WeaponPose)

type Pilot = Pilots.Pilot

local GuardFxController = {}

-- Named after the zone it stands before, so a shot on it is reported like any other.
GuardFxController.HITBOX = "Front_Guard"

local player = Players.LocalPlayer

local COLUMNS, ROWS = 7, 3 -- panels
local CURVE = math.rad(48) -- the arc it spans, its edges back toward the Frame
local EMITTER = Vector3.new(-4.5, 1.3, 2) -- where it grows from, in the shield's own space
local THIN = 0.08 -- studs, a panel
local EDGE = 0.3 -- studs, the bright edge
local PANEL = 0.78 -- transparency
local OWN_PANEL = 0.93
local OWN_EDGE = 0.4 -- of the edge's thickness
local LIT = 0.35 -- a panel's transparency right where a hit was stopped
local FULL = Color3.fromHex("FF8A3D")
local EMPTY = Color3.fromHex("E5484D")
local HIT = Color3.fromHex("FFE3CF")
local HIT_RADIUS = 6 -- studs around a stopped hit that light up
local HIT_TIME = 0.18
local FLICKER_FROM = 0.25 -- share left under which it flickers
local FLICKER_RATE = 18 -- a second
local FLICKER = 0.12 -- transparency it adds
local VIEW_AHEAD = 8 -- studs further from the pilot than it really is
local HIT_TRAUMA = 0.06

-- One piece of it: where it goes when open, and which of its sizes grow with it.
type Piece = { part: Part, at: CFrame, size: Vector3, grows: Vector3, edge: boolean }
type Strike = { at: Vector3, born: number } -- in the shield's own space
type Shown = { open: number, at: number, pieces: { Piece }, strikes: { Strike }, hitbox: Part? }

local shown: { [Pilot]: Shown } = {}

local function piece(material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Parent = Workspace
	return part
end

-- Its panels, and the edge all around them.
local function build(guard: Abilities.Guard): { Piece }
	local half = guard.half
	local radius = half.x / math.sin(CURVE / 2)
	local function point(column: number, row: number): Vector3
		local angle = CURVE * (column / COLUMNS - 0.5)
		return Vector3.new(
			radius * math.sin(angle),
			half.y * (2 * row / ROWS - 1),
			radius * (1 - math.cos(angle)) - half.z
		)
	end
	local pieces: { Piece } = {}
	local function edge(a: Vector3, b: Vector3)
		table.insert(pieces, {
			part = piece(Enum.Material.Neon),
			at = CFrame.lookAt((a + b) / 2, b),
			size = Vector3.new(EDGE, EDGE, (b - a).Magnitude + EDGE / 2),
			grows = Vector3.zAxis,
			edge = true,
		})
	end
	for column = 1, COLUMNS do
		edge(point(column - 1, 0), point(column, 0))
		edge(point(column - 1, ROWS), point(column, ROWS))
		for row = 1, ROWS do
			local low, across, high = point(column - 1, row - 1), point(column, row - 1), point(column - 1, row)
			table.insert(pieces, {
				part = piece(Enum.Material.Neon),
				at = CFrame.fromMatrix((across + high) / 2, (across - low).Unit, Vector3.yAxis),
				size = Vector3.new((across - low).Magnitude, (high - low).Magnitude, THIN),
				grows = Vector3.new(1, 1, 0),
				edge = false,
			})
		end
	end
	edge(point(0, 0), point(0, ROWS))
	edge(point(COLUMNS, 0), point(COLUMNS, ROWS))
	return pieces
end

local function clear(pilot: Pilot)
	local entry = shown[pilot]
	if entry == nil then
		return
	end
	for _, each in entry.pieces do
		each.part:Destroy()
	end
	if entry.hitbox then
		entry.hitbox:Destroy()
	end
	shown[pilot] = nil
end

-- How much of the shield is left, 0 to 1: the server tells everyone (CombatService).
local function leftOf(pilot: Pilot, root: BasePart, guard: Abilities.Guard): number
	local chassis = MechaParts[root:GetAttribute(FrameSimulation.Attr.Chassis) :: string]
	local left = pilot:GetAttribute(FrameSimulation.GUARD)
	if chassis == nil or type(left) ~= "number" then
		return 1
	end
	return math.clamp(left / math.max(Guard.capacity(chassis.integrity or 0, guard.share), 1), 0, 1)
end

local function draw(entry: Shown, frame: CFrame, open: number, left: number, now: number, own: boolean)
	for index = #entry.strikes, 1, -1 do
		if now - entry.strikes[index].born >= HIT_TIME then
			table.remove(entry.strikes, index)
		end
	end
	local color = EMPTY:Lerp(FULL, left)
	local dim = left < FLICKER_FROM and math.floor(now * FLICKER_RATE) % 2 == 0
	local panel = (if own then OWN_PANEL else PANEL)
	for _, each in entry.pieces do
		-- It opens out of the emitter.
		local middle = EMITTER:Lerp(each.at.Position, open)
		local glow = 0
		for _, strike in entry.strikes do
			local near = 1 - (middle - strike.at).Magnitude / HIT_RADIUS
			glow = math.max(glow, near * (1 - (now - strike.born) / HIT_TIME))
		end
		local part = each.part
		local size = each.size * (Vector3.one - each.grows * (1 - math.max(open, 0.02)))
		part.Size = if own and each.edge then Vector3.new(size.X * OWN_EDGE, size.Y * OWN_EDGE, size.Z) else size
		part.CFrame = frame * CFrame.new(middle) * each.at.Rotation
		part.Color = color:Lerp(HIT, glow)
		local base = if each.edge then 0 else panel + ((if own then panel else LIT) - panel) * glow
		part.Transparency = math.min(base + (if dim then FLICKER else 0), 0.97)
	end
end

local function show(pilot: Pilot, frame: Model, root: BasePart, guard: Abilities.Guard, now: number)
	local up = FrameSimulation.guarding(root)
	local entry = shown[pilot]
	if entry == nil then
		if not up then
			return
		end
		local new: Shown = { open = 0, at = now, pieces = build(guard), strikes = {}, hitbox = nil }
		shown[pilot] = new
		entry = new
	end
	entry.open = Ability.reach(entry.open, up, math.min(now - entry.at, 0.1))
	entry.at = now
	if entry.open <= 0 and not up then
		clear(pilot)
		return
	end
	local at = FrameSimulation.guardFrame(root.CFrame, guard)
	local own = pilot == player
	draw(
		entry,
		if own then at * CFrame.new(0, 0, -VIEW_AHEAD) else at,
		WeaponPose.ease(entry.open),
		if up then leftOf(pilot, root, guard) else 1,
		now,
		own
	)
	if own then
		return
	end
	-- Up on the server from the first moment, so shots end on it from then on too.
	local chassis = frame:FindFirstChild("Chassis")
	local folder = chassis and chassis:FindFirstChild("Hitbox")
	if up and entry.hitbox == nil and folder then
		local box = piece(Enum.Material.SmoothPlastic)
		box.Name = GuardFxController.HITBOX
		box.Transparency = 1
		box.CanQuery = true
		box.CollisionGroup = ShotGroups.HITBOX
		box.Size = Vector3.new(guard.half.x, guard.half.y, guard.half.z) * 2
		box.Parent = folder
		entry.hitbox = box
	elseif not up and entry.hitbox then
		entry.hitbox:Destroy()
		entry.hitbox = nil
	end
	if entry.hitbox then
		entry.hitbox.CFrame = at
	end
end

local function update()
	local now = os.clock()
	local seen: { [Pilot]: boolean } = {}
	for _, pilot in Pilots.all() do
		local frame = Frames.of(pilot)
		local root = frame and frame.PrimaryPart
		local guard = root and FrameSimulation.guardOf(root)
		if frame and root and guard and pilot:GetAttribute(Destruction.DOWN) ~= true then
			seen[pilot] = true
			show(pilot, frame, root, guard, now)
		end
	end
	for pilot in shown do
		if not seen[pilot] then
			clear(pilot)
		end
	end
end

local function onGuardHit(value: { Shooter: Pilot?, Victim: Pilot, At: Vector3 })
	local entry = shown[value.Victim]
	local victim = Frames.of(value.Victim)
	local root = victim and victim.PrimaryPart
	local guard = root and FrameSimulation.guardOf(root)
	if entry and root and guard then
		local at = FrameSimulation.guardFrame(root.CFrame, guard):PointToObjectSpace(value.At)
		table.insert(entry.strikes, { at = at, born = os.clock() })
	end
	if value.Shooter == player then
		SoundController.play(Sounds.HIT, nil, Sounds.GUARD_PITCH)
	elseif value.Victim ~= player then
		SoundController.playAt(Sounds.GUARD_HIT, value.At, Sounds.NEAR)
	elseif root then
		SoundController.play(Sounds.GUARD_HIT, Sounds.OWN_VOLUME)
		CameraController.addTrauma(HIT_TRAUMA)
		local shooter = value.Shooter and Frames.of(value.Shooter)
		local from = shooter and shooter.PrimaryPart
		if from and value.Shooter then
			local flat = (from.Position - root.Position) * Vector3.new(1, 0, 1)
			if flat.Magnitude > 1e-3 then
				CombatFeedback.addDamage(Pilots.id(value.Shooter), flat.Unit.X, flat.Unit.Z)
			end
		end
	end
end

function GuardFxController.Init() end

function GuardFxController.Start()
	Net.GuardHit.On(onGuardHit)
	RunService:BindToRenderStep("GuardFx", Enum.RenderPriority.Camera.Value + 2, FrameBudget.wrap("GuardFx", update))
end

return GuardFxController
