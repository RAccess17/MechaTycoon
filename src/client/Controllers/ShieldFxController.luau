--!strict
-- What a Frame's shield (Data/Shield) looks like when it is hit (docs/direccion-arte.md; RAccess17, 2026-12-24): a
-- shell of panels around the Frame, unseen until a hit lights those near it. Its color is how much is
-- left: the HUD's blue, amber by the middle and alarm red near the end, when the panels also tilt and
-- flicker. When it breaks, pieces of it come loose close around the Frame and melt into the air. As it
-- recharges its rings light up one over another and stay, and once whole all of it flashes and is
-- unseen again. The own pilot is inside a wider, fainter one, never drawn over the middle of the view.
-- Nothing shows on a camouflaged Frame. Only a look: the server's numbers decide all of it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraController = require(script.Parent.CameraController)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShieldShell = require(ReplicatedStorage.Shared.Logic.ShieldShell)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)

type Pilot = Pilots.Pilot

local ShieldFxController = {}

local player = Players.LocalPlayer

local RADII = Vector3.new(13, 15.5, 13) -- studs, around a body of size 1
local MIDDLE = Vector3.new(0, -0.5, 0) -- from the Frame's Root
local THIN = 0.1
local FULL = Color3.fromHex("9FD3EE") -- the shield's bar on the HUD
local WORN = Color3.fromHex("FFA24D")
local PALE = Color3.fromHex("CFEBF7") -- shards
local SPENT = Color3.fromHex("E5484D")
local CLEAR, OWN_CLEAR = 0.62, 0.84 -- transparency right where it is hit
local EDGE_CLEAR, OWN_EDGE_CLEAR = 0, 0.35 -- of its edges, which are what is seen best
-- The own shell: past the pilot's weapon, a hit lights it wider, and what is within MIDDLE_CLEAR of the middle of the
-- view (1 is its edge) is not drawn, up to MIDDLE_FULL.
local OWN_SIZE = 1.7
local OWN_REACH = math.rad(95)
local MIDDLE_CLEAR, MIDDLE_FULL = 0.55, 1
local EDGE = 0.045 -- studs
local TILT = math.rad(16) -- of a panel about to go
local SHRINK = 0.3
local FLICKER_RATE = 20 -- a second
local SHARD_TIME = { min = 0.45, max = 1.1 }
local SHARD_NEAR = 0.8 -- of the shell's size, where they come loose: right on the Frame
local SHARD_SPEED = { min = 1.5, max = 6 } -- studs a second, outward
local SHARD_RISE = 3.5 -- studs a second: they go up as they melt
local SHARD_DRAG = 2.2 -- 1/s
local OWN_SHARD_TIME = 0.75
local OWN_SHARD_SPEED = { min = 14, max = 34 }
local OWN_SHARD_FALL = 40 -- studs/s²
local RISE_KEEP = 0.25 -- seconds without growing until it is no longer recharging
local RISE_LIGHT, FRONT_LIGHT = 0.38, 1 -- of the rings already lit, and the one that just was
local EDGES_FROM = 0.5 -- light over which a ring has its edges
local FULL_LIGHT = 1.4 -- over 1 it stays bright a moment before it goes
local SHARD_EVERY = 2 -- panels: as many as can be told apart
local SHARDS = 240 -- at once
local BREAK_TRAUMA = 0.45

type Geometry = { panels: { ShieldShell.Panel }, places: { CFrame } }
type Shell = {
	geometry: Geometry,
	parts: { [number]: Part },
	glow: { [number]: number },
	odd: { number }, -- by panel, how it differs from the rest: -1 to 1
	shield: number,
	roseAt: number, -- os.clock() of the last time it grew
	rising: boolean,
	fullAt: number,
}
type Shard = {
	part: Part,
	at: CFrame,
	speed: Vector3,
	spin: Vector3,
	born: number,
	life: number,
	size: Vector3,
	color: Color3,
	own: boolean,
}

local shells: { [Pilot]: Shell } = {}
local shards: { Shard } = {}
local spare: { Part } = {}
local geometries: { [number]: Geometry } = {}
local random = Random.new()
-- What moves on this frame, all at once at its end: one by one, six shields coming back together halved the frame
-- rate (2026-12-24).
local moving: { BasePart } = {}
local movingTo: { CFrame } = {}

local function take(): Part
	local kept = table.remove(spare)
	local part: Part = kept or Instance.new("Part")
	if kept == nil then
		part.Name = "ShieldPanel"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		local edge = Instance.new("SelectionBox")
		edge.Name = "Edge"
		edge.LineThickness = EDGE
		edge.Adornee = part
		edge.Parent = part
	end
	part.Parent = Workspace
	return part
end

local function give(part: Part)
	part.Parent = nil
	table.insert(spare, part)
end

-- Colors a panel and its edges. `lit`: 0 unseen, 1 as bright as it gets.
-- `plain`: without its edges, which cost as much as the panel.
local function paint(part: Part, color: Color3, light: number, own: boolean, plain: boolean?)
	local lit = math.min(light, 1)
	local edge = part:FindFirstChild("Edge") :: SelectionBox
	part.Color = color
	part.Transparency = 1 - (1 - (if own then OWN_CLEAR else CLEAR)) * lit
	edge.Visible = not plain
	if plain then
		return
	end
	edge.Color3 = color
	edge.Transparency = 1 - (1 - (if own then OWN_EDGE_CLEAR else EDGE_CLEAR)) * lit
end

local function geometryOf(size: number): Geometry
	local found = geometries[size]
	if found == nil then
		local radii = RADII * size
		local panels = ShieldShell.panels(radii.X, radii.Y, radii.Z)
		local places: { CFrame } = {}
		for index, p in panels do
			places[index] = CFrame.fromMatrix(
				Vector3.new(p.x, p.y, p.z) + MIDDLE,
				Vector3.new(p.ax, 0, p.az),
				Vector3.new(p.bx, p.by, p.bz)
			)
		end
		found = { panels = panels, places = places }
		geometries[size] = found
	end
	return found
end

local function colorOf(share: number): Color3
	local strain = ShieldShell.strain(share)
	return if strain < 0.5 then FULL:Lerp(WORN, strain * 2) else WORN:Lerp(SPENT, strain * 2 - 1)
end

local function shareOf(root: BasePart, shield: number): number
	local most = FrameSimulation.integrityOf(root)
	return math.clamp(shield / math.max(most, 1), 0, 1)
end

local function clear(shell: Shell)
	for _, part in shell.parts do
		give(part)
	end
	table.clear(shell.parts)
	table.clear(shell.glow)
end

-- `victim`'s Frame was hit from, or at, the point `at`: the panels there light up if its shield holds.
function ShieldFxController.strike(victim: Pilot, at: Vector3)
	local shell = shells[victim]
	local frame = Frames.of(victim)
	local root = frame and frame.PrimaryPart
	if shell == nil or shell.shield <= 0 or root == nil or (victim ~= player and FrameSimulation.cloaked(root)) then
		return
	end
	local way = root.CFrame:PointToObjectSpace(at) - MIDDLE
	local unit = way / RADII
	if unit.Magnitude < 1e-3 then
		return
	end
	unit = unit.Unit
	local reach = if victim == player then OWN_REACH else nil
	for index, panel in shell.geometry.panels do
		local glow = ShieldShell.glow(panel, unit.X, unit.Y, unit.Z, reach)
		if glow > (shell.glow[index] or 0) then
			shell.glow[index] = glow
		end
	end
end

-- How much of a panel at `at` the own pilot is shown: nothing in the middle of the view, all of it at its edge.
local function aside(at: Vector3): number
	local camera = Workspace.CurrentCamera
	local p = camera.CFrame:PointToObjectSpace(at)
	if p.Z > -1 then
		return 0
	end
	local high = -p.Z * math.tan(math.rad(camera.FieldOfView) / 2)
	local wide = high * camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	local out = math.sqrt((p.X / wide) ^ 2 + (p.Y / high) ^ 2)
	return math.clamp((out - MIDDLE_CLEAR) / (MIDDLE_FULL - MIDDLE_CLEAR), 0, 1)
end

local function shatter(root: BasePart, shell: Shell, now: number, own: boolean)
	local center = (root.CFrame * CFrame.new(MIDDLE)).Position
	clear(shell)
	for index, place in shell.geometry.places do
		if index % SHARD_EVERY ~= 0 then
			continue
		end
		local panel = shell.geometry.panels[index]
		local at = root.CFrame * place
		local out = at.Position - center
		local speed = if own then OWN_SHARD_SPEED else SHARD_SPEED
		local near = if own then 1 else SHARD_NEAR
		table.insert(shards, {
			part = take(),
			at = CFrame.new(center + out * near) * at.Rotation,
			speed = out.Unit * random:NextNumber(speed.min, speed.max) + root.AssemblyLinearVelocity,
			spin = random:NextUnitVector() * random:NextNumber(1, 4),
			born = now,
			life = if own then OWN_SHARD_TIME else random:NextNumber(SHARD_TIME.min, SHARD_TIME.max),
			size = Vector3.new(panel.wide, panel.tall, THIN) * near * random:NextNumber(0.4, 0.9),
			color = if index % 3 == 0 then PALE else FULL,
			own = own,
		})
	end
	while #shards > SHARDS do
		give(shards[1].part)
		table.remove(shards, 1)
	end
end

local function stepShards(now: number, dt: number)
	local rise = Vector3.new(0, SHARD_RISE, 0)
	for index = #shards, 1, -1 do
		local shard = shards[index]
		local t = (now - shard.born) / shard.life
		if t >= 1 then
			give(shard.part)
			table.remove(shards, index)
			continue
		end
		if shard.own then
			shard.speed -= Vector3.new(0, OWN_SHARD_FALL * dt, 0)
		else
			shard.speed = rise + (shard.speed - rise) * math.exp(-SHARD_DRAG * dt)
		end
		shard.at = CFrame.new(shard.at.Position + shard.speed * dt)
			* CFrame.fromEulerAnglesXYZ(shard.spin.X * dt, shard.spin.Y * dt, shard.spin.Z * dt)
			* shard.at.Rotation
		table.insert(moving, shard.part)
		table.insert(movingTo, shard.at)
		local left = if shard.own then 1 else 1 - t
		shard.part.Size = Vector3.new(shard.size.X * left, shard.size.Y * left, THIN)
		local light = if shard.own then (1 - t * t) * aside(shard.at.Position) else 1 - t
		paint(shard.part, shard.color, light, shard.own)
	end
end

-- Keeps the rings a recharge has reached lit, the newest one brighter.
local function climb(shell: Shell, share: number)
	if not shell.rising then
		return
	end
	local front = math.ceil(share * ShieldShell.ROWS)
	for index in shell.geometry.panels do
		local row = ShieldShell.rowOf(index)
		if row <= front then
			shell.glow[index] = math.max(shell.glow[index] or 0, if row == front then FRONT_LIGHT else RISE_LIGHT)
		end
	end
end

local function draw(root: BasePart, shell: Shell, now: number, dt: number, own: boolean)
	local share = shareOf(root, shell.shield)
	climb(shell, share)
	if next(shell.glow) == nil then
		return
	end
	local calm = shell.rising or now - shell.fullAt < GameFeel.SHIELD_FULL_TIME
	local strain = if calm then 0 else ShieldShell.strain(share)
	local color = if calm then FULL else colorOf(share)
	local dim = not calm and share < ShieldShell.FLICKER and math.floor(now * FLICKER_RATE) % 2 == 0
	local eye, center = Workspace.CurrentCamera.CFrame.Position, (root.CFrame * CFrame.new(MIDDLE)).Position
	for index, glow in shell.glow do
		local left = glow - dt / GameFeel.SHIELD_HIT_TIME
		local part = shell.parts[index]
		if left <= 0 then
			shell.glow[index] = nil
			if part then
				give(part)
				shell.parts[index] = nil
			end
			continue
		end
		shell.glow[index] = left
		local place = root.CFrame * shell.geometry.places[index]
		local shown = 1
		if own then
			shown = aside(place.Position)
		elseif calm and (place.Position - eye):Dot(place.Position - center) > 0 then
			shown = 0 -- the far side of a whole shell: behind the near one and the Frame
		end
		if shown <= 0 then
			if part then
				give(part)
				shell.parts[index] = nil
			end
			continue
		end
		if part == nil then
			part = take()
			shell.parts[index] = part
		end
		local panel, odd = shell.geometry.panels[index], shell.odd[index]
		local shrink = 1 - SHRINK * strain * math.abs(odd)
		part.Size = Vector3.new(panel.wide * shrink, panel.tall * shrink, THIN)
		table.insert(moving, part)
		table.insert(
			movingTo,
			if strain > 0
				then place * CFrame.Angles(TILT * strain * odd, TILT * strain * shell.odd[index % #shell.odd + 1], 0)
				else place
		)
		paint(
			part,
			color,
			math.min(left, 1) * shown * (if dim and odd > 0 then 0.35 else 1),
			own,
			shell.rising and left < EDGES_FROM
		)
	end
end

-- Follows its shield: breaking, recharging and whole again.
local function watch(pilot: Pilot, root: BasePart, now: number): Shell
	local value = pilot:GetAttribute("Shield") -- CombatService
	local shield = if type(value) == "number" then value else 0
	local shell = shells[pilot]
	if shell == nil then
		local chassis = MechaParts[root:GetAttribute(FrameSimulation.Attr.Chassis) :: string]
		local geometry = geometryOf((chassis and chassis.armScale or 1) * (if pilot == player then OWN_SIZE else 1))
		local odd: { number } = {}
		for index in geometry.panels do
			odd[index] = random:NextNumber(-1, 1)
		end
		shell = {
			geometry = geometry,
			parts = {},
			glow = {},
			odd = odd,
			shield = shield,
			roseAt = -math.huge,
			rising = false,
			fullAt = -math.huge,
		}
		shells[pilot] = shell
	end
	local own = pilot == player
	local hidden = not own and FrameSimulation.cloaked(root)
	local function sound(spec: Sounds.Sound, rollOff: Sounds.RollOff)
		if own then
			SoundController.play(spec, Sounds.OWN_VOLUME)
		elseif not hidden then
			SoundController.playAt(spec, root.Position, rollOff)
		end
	end
	local before, was = shell.shield, shell.rising
	shell.shield = shield
	local hull = pilot:GetAttribute("Integrity")
	if before > 0 and shield <= 0 and type(value) == "number" and type(hull) == "number" and hull > 0 then
		if own then
			CombatFeedback.shieldBroke(now)
			CameraController.addTrauma(BREAK_TRAUMA)
		end
		if not hidden then
			shatter(root, shell, now, own)
		end
		sound(Sounds.SHIELD_BREAK, Sounds.FAR)
	end
	if shield > before then
		shell.roseAt = now
	end
	local share = shareOf(root, shield)
	shell.rising = shield >= before and share < 1 and now - shell.roseAt < RISE_KEEP
	if shell.rising and not was then
		sound(Sounds.SHIELD_RISE, Sounds.NEAR)
	elseif was and share >= 1 then
		shell.fullAt = now
		for index in shell.geometry.panels do
			shell.glow[index] = FULL_LIGHT
		end
		sound(Sounds.SHIELD_FULL, Sounds.NEAR)
	end
	if hidden then
		clear(shell)
	end
	return shell
end

local function update(dt: number)
	local now = os.clock()
	local seen: { [Pilot]: boolean } = {}
	for _, pilot in Pilots.all() do
		local frame = Frames.of(pilot)
		local root = frame and frame.PrimaryPart
		if root and pilot:GetAttribute(Destruction.DOWN) ~= true then
			seen[pilot] = true
			local shell = watch(pilot, root, now)
			if pilot == player or not FrameSimulation.cloaked(root) then
				draw(root, shell, now, dt, pilot == player)
			end
		end
	end
	for pilot, shell in shells do
		if not seen[pilot] then
			clear(shell)
			shells[pilot] = nil
		end
	end
	stepShards(now, dt)
	if #moving > 0 then
		Workspace:BulkMoveTo(moving, movingTo, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(movingTo)
	end
end

function ShieldFxController.Init() end

function ShieldFxController.Start()
	RunService:BindToRenderStep("ShieldFx", Enum.RenderPriority.Camera.Value + 4, FrameBudget.wrap("ShieldFx", update))
end

return ShieldFxController
