--!strict
-- Draws the server's projectiles (docs/combate-controles.md, "Proyectiles"): the Rocket Launcher's
-- and the Shoulder parts'. The server flies them and decides
-- the explosion; this only draws. The own shot shows at once (predict, from the simulation's
-- shot), and is swapped for the server's rocket when RocketLaunched arrives. Other Frames'
-- rockets start when theirs arrive. A weapon's starts at its Boca and eases onto the true flight
-- line from the cockpit point within CONVERGE seconds, so it leaves the barrel yet goes exactly
-- where the server's does. A Shoulder's launcher sits far from that line, in the view's corner, so
-- its projectiles follow the weapons' composition rule instead (docs/direccion-arte.md, "Disparo en
-- cabina"): each leaves its own tube in one line that leads to the crosshair, and meets the true
-- flight line where the pilot aims, or at the target (RAccess17, 2026-12-22). A drawn rocket that meets something hides there and flashes
-- its blast at once, as a prediction: only a look, since damage and hit markers still wait for
-- the server (Hit). When the server's explosion arrives it is drawn only if it landed elsewhere
-- (the target dashed away, a correction). Without that, the blast trails the impact by a round
-- trip: 0.4 s in a Studio playtest. A guided one steers toward its target as the server's does, and
-- one a Repulsor turned back flies on from there. Only what may be guided is not drawn ahead of the
-- server: only it knows what they are locked on. Placeholders: the rocket and blast shapes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local CameraController = require(script.Parent.CameraController)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Fairness = require(ReplicatedStorage.Shared.Logic.Fairness)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local RocketPath = require(ReplicatedStorage.Shared.Logic.RocketPath)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)
local Teams = require(ReplicatedStorage.Shared.Teams)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponPose = require(ReplicatedStorage.Shared.Logic.WeaponPose)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

type Pilot = Pilots.Pilot

local RocketController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer

local CONVERGE = 0.12 -- seconds from a weapon's Boca onto the flight line
local MIN_MEET = 20 -- studs ahead, at least, where a Shoulder's projectile meets its flight line
local MUZZLE_FLASH = 0.8 -- studs wider than the projectile
local MUZZLE_FLASH_TIME = 0.05
local WAIT_FOR_SERVER = 1 -- seconds a hidden rocket waits for its explosion
local SAME_BLAST = 4 -- studs: a server blast this close to the predicted one is the same
local BODY_COLOR = Color3.fromHex("1E2124")
local FLAME_COLOR = Color3.fromHex("FF8A3D")
-- The smoke of one that weaves, so its path can be read.
local SMOKE_COLOR = Color3.fromHex("8A9096")
local SMOKE_TIME = 0.6 -- seconds
local SMOKE_WIDTH = 0.5 -- studs
local PLUME_TIME = 1.6 -- of a mortar shell's
local BOLT_COLOR = Color3.fromHex("FFE3CF")
local BLAST_COLOR = Color3.fromHex("FF8A3D")
local BLAST_TIME = 0.22
local BLAST_GROW = 0.6 -- the flash reaches this share of the damage radius
-- Camera shake from a blast within SHAKE_RANGE radii of the eye.
local SHAKE_TRAUMA = 0.7
local SHAKE_RANGE = 3

-- A shell's landing mark.
local MARK_OWN = Color3.fromHex("FF8A3D")
local MARK_RIVAL = Color3.fromHex("E5484D")
local MARK_FAINT = 0.85
local MARK_SIDES = 20
local MARK_LIFT = 0.15 -- studs off the ground
local MARK_FLAT = 0.6 -- of the ground's normal, up: steeper is a wall
local MARK_STEP = 0.05 -- seconds between two looks along its path
local MARK_STEPS = 80
local SHELL_WARNING = 20 -- studs past its blast: whoever is this near where a rival's comes down is told
local LOB_MEET = 30 -- studs of flight in which a shell goes from its tube onto its true arc

type Source = "Weapon" | "Shoulder"
-- What is needed to draw one, from the Frame that launched it.
type Look = { projectile: Weapons.Projectile, bolt: boolean, width: number, length: number }

type Drawn = {
	owner: Pilot, -- whose Frame it passes through
	at: Vector3, -- on the flight path
	line: Vector3, -- on the straight line it weaves around (Weapons.Wander); the same without
	seed: number?, -- nil: it does not weave
	direction: Vector3,
	projectile: Weapons.Projectile,
	left: number, -- studs of flight left
	started: number,
	offset: Vector3, -- from the flight line to the Boca at launch; goes to zero
	meet: number?, -- studs of flight in which it does, evenly; nil: within CONVERGE
	limit: number, -- radians per second it may turn, as the server's
	last: Vector3,
	target: Pilot?,
	enemy: number?,
	endedAt: number?, -- met something here, or ran out: waits for the server
	blastAt: Vector3?, -- where this screen already drew the blast
	body: Part,
	flame: Part?,
	length: number,
	velocity: Vector3?, -- a lobbed shell's
	mark: { Part }?, -- drawn where it comes down
	lands: Vector3?, -- where that is
}

local drawn: { [string]: Drawn } = {}

local function keyOf(shooter: Pilot, source: Source, shot: number, index: number): string
	return `{Pilots.id(shooter)}:{source}:{shot}:{index}`
end

local function lookOf(root: BasePart, source: Source): Look?
	if source == "Weapon" then
		local weapon = Weapons[root:GetAttribute(Attr.Weapon) :: string]
		local rocket = weapon and weapon.rocket
		if weapon == nil or rocket == nil then
			return nil
		end
		local projectile: Weapons.Projectile =
			{ damage = weapon.damage, range = weapon.maxRange, turn = nil, rocket = rocket }
		return { projectile = projectile, bolt = false, width = 0.6, length = 2.2 }
	end
	local ability = Abilities[root:GetAttribute(Attr.Shoulder) :: string]
	local salvo = ability and ability.salvo
	if salvo == nil then
		return nil
	end
	return { projectile = salvo.projectile, bolt = salvo.bolt, width = salvo.width, length = salvo.length }
end

-- Where a Frame's shots leave: its weapon's Boca, or `fallback` if it has none. The own Frame's
-- leave the cockpit viewmodel's Boca, where its pilot sees the weapon.
function RocketController.muzzleOf(character: Model, fallback: Vector3): Vector3
	if character == Frames.of(Players.LocalPlayer) then
		local seen = ViewmodelController.muzzle()
		if seen then
			return seen
		end
	end
	local weaponModel = character:FindFirstChild("Weapon")
	local boca = weaponModel and weaponModel:FindFirstChild("Boca", true)
	return if boca and boca:IsA("Attachment") then boca.WorldPosition else fallback
end

-- Where a Frame's Shoulder part launches from: its Boca, or the one its pilot sees in the corner of
-- the cockpit's view. `index`: a part with a tube for each projectile launches it from its own.
function RocketController.shoulderOf(character: Model, index: number?): Vector3?
	if character == Frames.of(player) then
		local seen = ViewmodelController.launcherMuzzle(index)
		if seen then
			return seen
		end
	end
	local model = character:FindFirstChild("Shoulder")
	local tube = model and index and model:FindFirstChild(`Tube{index}`, true)
	if tube and tube:IsA("BasePart") then
		return tube.CFrame * Vector3.new(0, 0, -tube.Size.Z / 2)
	end
	local boca = model and model:FindFirstChild("Boca", true)
	return if boca and boca:IsA("Attachment") then boca.WorldPosition else nil
end

local function piece(size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = size
	part.Parent = Workspace
	return part
end

local function unmark(rocket: Drawn)
	for _, part in rocket.mark or {} do
		part:Destroy()
	end
	rocket.mark, rocket.lands = nil, nil
end

-- Marks the ground where a shell comes down, and returns that point: as wide as its blast: a faint disc and a bright rim,
-- alarm red under a rival's. Everyone sees it, so everyone can leave.
local function markLanding(
	owner: Pilot,
	origin: Vector3,
	velocity: Vector3,
	projectile: Weapons.Projectile
): ({ Part }?, Vector3?)
	local arc = projectile.arc
	if arc == nil then
		return nil, nil
	end
	local params = ShotGroups.params(ShotGroups.SIGHT)
	local at, v = origin, velocity
	local landing: RaycastResult? = nil
	for _ = 1, MARK_STEPS do
		local step = v * MARK_STEP - Vector3.new(0, arc.gravity * MARK_STEP * MARK_STEP / 2, 0)
		landing = Workspace:Raycast(at, step, params)
		if landing then
			break
		end
		at += step
		v -= Vector3.new(0, arc.gravity * MARK_STEP, 0)
	end
	if landing == nil or landing.Normal.Y < MARK_FLAT then
		return nil, landing and landing.Position -- against a wall: nothing to mark
	end
	local friendly = owner == player or Teams.allies(owner, player)
	local color = if friendly then MARK_OWN else MARK_RIVAL
	local radius = projectile.rocket.radius
	local center = CFrame.new(landing.Position + Vector3.new(0, MARK_LIFT, 0))
	local parts: { Part } = {}
	local disc = piece(Vector3.new(0.1, radius * 2, radius * 2), color, Enum.Material.Neon)
	disc.Shape = Enum.PartType.Cylinder
	disc.CFrame = center * CFrame.Angles(0, 0, math.pi / 2)
	disc.Transparency = MARK_FAINT
	table.insert(parts, disc)
	local side = 2 * radius * math.tan(math.pi / MARK_SIDES)
	for index = 1, MARK_SIDES do
		local rim = piece(Vector3.new(side, 0.15, 0.45), color, Enum.Material.Neon)
		rim.CFrame = center * CFrame.Angles(0, 2 * math.pi * index / MARK_SIDES, 0) * CFrame.new(0, 0, -radius)
		table.insert(parts, rim)
	end
	return parts, landing.Position
end

local function remove(key: string)
	local rocket = drawn[key]
	if rocket then
		local trail = rocket.body:FindFirstChildOfClass("Trail")
		if trail then
			rocket.body.Transparency = 1
			local puffs = rocket.body:FindFirstChildWhichIsA("ParticleEmitter", true)
			if puffs then
				puffs.Enabled = false
			end
			task.delay(if puffs then PLUME_TIME else trail.Lifetime, rocket.body.Destroy, rocket.body)
		else
			rocket.body:Destroy()
		end
		if rocket.flame then
			rocket.flame:Destroy()
		end
		unmark(rocket)
		drawn[key] = nil
	end
end

-- Where a guided one's target is on this screen.
local function targetPoint(target: Pilot?, enemy: number?): Vector3?
	if enemy then
		local folder = Workspace:FindFirstChild("Enemies") -- EnemyService
		local model = folder and folder:FindFirstChild(`Enemy{enemy}`)
		return if model and model:IsA("Model") then model:GetPivot().Position else nil
	end
	local frame = target and Frames.of(target)
	return frame and frame.PrimaryPart and Frames.chest(frame.PrimaryPart)
end

-- What each leaves behind stays a moment after its body bursts (remove).
local function smoke(body: Part)
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Position = Vector3.new(0, SMOKE_WIDTH / 2, body.Size.Z / 2)
	to.Position = Vector3.new(0, -SMOKE_WIDTH / 2, body.Size.Z / 2)
	from.Parent, to.Parent = body, body
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = from, to
	trail.Color = ColorSequence.new(FLAME_COLOR, SMOKE_COLOR)
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.Lifetime = SMOKE_TIME
	trail.FaceCamera = true
	trail.LightInfluence = 0.6
	trail.Parent = body
end

-- A shell's: a hot streak in a column of smoke that opens, so whoever it goes to can follow it down.
local function plume(body: Part)
	smoke(body)
	local streak = body:FindFirstChildOfClass("Trail") :: Trail
	streak.Color = ColorSequence.new(BOLT_COLOR, FLAME_COLOR)
	streak.Transparency = NumberSequence.new(0, 1)
	streak.WidthScale = NumberSequence.new(1.6, 0.2)
	streak.LightEmission = 1
	streak.LightInfluence = 0
	local tail = Instance.new("Attachment")
	tail.Position = Vector3.new(0, 0, body.Size.Z / 2)
	tail.Parent = body
	local puffs = Instance.new("ParticleEmitter")
	puffs.Texture = "rbxasset://textures/particles/smoke_main.dds" -- the engine's own
	puffs.Rate = 70
	puffs.Lifetime = NumberRange.new(PLUME_TIME * 0.7, PLUME_TIME)
	puffs.Speed = NumberRange.new(0, 2)
	puffs.SpreadAngle = Vector2.new(180, 180)
	puffs.Rotation = NumberRange.new(0, 360)
	puffs.RotSpeed = NumberRange.new(-40, 40)
	puffs.Size = NumberSequence.new(1.4, 4.5)
	puffs.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, FLAME_COLOR),
		ColorSequenceKeypoint.new(0.12, SMOKE_COLOR),
		ColorSequenceKeypoint.new(1, BODY_COLOR),
	})
	puffs.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.3, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	puffs.LightInfluence = 0.7
	puffs.Parent = tail
end

local function start(
	key: string,
	shooter: Pilot,
	source: Source,
	shot: number,
	index: number,
	origin: Vector3,
	direction: Vector3,
	target: Pilot?,
	enemy: number?
)
	local character = Frames.of(shooter)
	local root = character and character.PrimaryPart
	local look = root and lookOf(root, source)
	if character == nil or root == nil or look == nil then
		return
	end
	remove(key)
	local muzzle = if source == "Weapon"
		then RocketController.muzzleOf(character, origin)
		else RocketController.shoulderOf(character, index) or origin
	if source == "Shoulder" then
		local flash = piece(Vector3.one * (look.width + MUZZLE_FLASH), BOLT_COLOR, Enum.Material.Neon)
		flash.Shape = Enum.PartType.Ball
		flash.Position = muzzle
		task.delay(MUZZLE_FLASH_TIME, flash.Destroy, flash)
		local launch = Sounds.LAUNCH[root:GetAttribute(Attr.Shoulder) :: string]
		if launch and shooter == player then
			SoundController.play(launch, Sounds.OWN_VOLUME)
		elseif launch then
			SoundController.playAt(launch, muzzle, Sounds.FAR)
		end
	end
	local projectile = look.projectile
	local point = targetPoint(target, enemy)
	local arc = projectile.arc
	-- A shell comes with its velocity in place of a direction.
	local velocity: Vector3? = nil
	if arc and direction.Magnitude > 1.01 then
		velocity = direction
		direction = direction.Unit
	end
	local meet: number? = nil
	if velocity then
		meet = LOB_MEET
	elseif source == "Shoulder" then
		if point then
			meet = (point - origin).Magnitude
		else
			local params = ShotGroups.params(ShotGroups.SHOT, { character })
			local hit = Workspace:Raycast(origin, direction * projectile.range, params)
			meet = if hit then hit.Distance else projectile.range
		end
		meet = math.max(meet :: number, MIN_MEET)
	end
	local limit = 0
	if point and projectile.turn then
		local d = point - origin
		local off = Ability.angleOff(direction.X, direction.Y, direction.Z, d.X, d.Y, d.Z)
		limit = Ability.arcLimit(
			off,
			d.Magnitude,
			projectile.rocket.speed,
			projectile.turn,
			projectile.turnMax or projectile.turn
		)
	end
	local size = Vector3.new(look.width, look.width, look.length)
	local mark: { Part }?, lands: Vector3? = nil, nil
	if velocity then
		mark, lands = markLanding(shooter, origin, velocity, projectile)
	end
	drawn[key] = {
		owner = shooter,
		at = origin,
		line = origin,
		seed = if projectile.wander then RocketPath.seed(shot, index) else nil,
		direction = direction,
		projectile = look.projectile,
		left = look.projectile.range,
		started = os.clock(),
		offset = muzzle - origin,
		meet = meet,
		limit = limit,
		last = muzzle,
		target = target,
		enemy = enemy,
		endedAt = nil,
		blastAt = nil,
		body = if look.bolt
			then piece(size, BOLT_COLOR, Enum.Material.Neon)
			else piece(size, BODY_COLOR, Enum.Material.Metal),
		flame = if look.bolt then nil else piece(Vector3.one * look.width * 0.75, FLAME_COLOR, Enum.Material.Neon),
		length = look.length,
		velocity = velocity,
		mark = mark,
		lands = lands,
	}
	-- In its tube before it has a trail, or the trail would start at the middle of the map.
	drawn[key].body.CFrame = CFrame.lookAlong(muzzle, direction)
	if velocity then
		plume(drawn[key].body)
	elseif projectile.wander then
		smoke(drawn[key].body)
	end
end

-- The own Frame fired its weapon's rocket: draw it now along the same ray the simulation used.
function RocketController.predict(root: BasePart, shot: number)
	local weapon = Weapons[root:GetAttribute(Attr.Weapon) :: string]
	if weapon == nil then
		return
	end
	local origin, direction =
		FrameSimulation.shotRay(root, Workspace.CurrentCamera.CFrame, shot, FrameSimulation.coneOf(root, shot))
	start(keyOf(player, "Weapon", shot, 1), player, "Weapon", shot, 1, origin, direction, nil, nil)
end

-- The own Frame's Shoulder part fired (AbilityFxController): the same, unless it may be guided.
function RocketController.predictShoulder(root: BasePart, use: number)
	local ability = Abilities[root:GetAttribute(Attr.Shoulder) :: string]
	local salvo = ability and ability.salvo
	if salvo == nil or salvo.lock or salvo.projectile.arc then -- the server picks where a shell goes
		return
	end
	local look = Workspace.CurrentCamera.CFrame.Rotation
	local wander = salvo.projectile.wander
	if wander then
		local yaw, pitch = RocketPath.scatter(RocketPath.seed(use, 1), wander)
		look *= CFrame.Angles(pitch, yaw, 0)
	end
	local origin, direction = FrameSimulation.eye(root), look.LookVector
	start(keyOf(player, "Shoulder", use, 1), player, "Shoulder", use, 1, origin, direction, nil, nil)
end

local function onLaunched(value: {
	Shooter: Pilot,
	Source: Source,
	Shot: number,
	Index: number,
	Origin: Vector3,
	Direction: Vector3,
	Target: Pilot?,
	Enemy: number?,
})
	local key = keyOf(value.Shooter, value.Source, value.Shot, value.Index)
	local own = drawn[key]
	if own then
		-- The server's rocket replaces the predicted one: same moment, the server's line.
		own.line = value.Origin + value.Direction * (own.projectile.range - own.left)
		if own.seed == nil then
			own.at = own.line
		end
		own.direction = value.Direction
		return
	end
	if value.Shooter == player and value.Source == "Weapon" then
		return -- already exploded here, or a correction took the shot back
	end
	start(
		key,
		value.Shooter,
		value.Source,
		value.Shot,
		value.Index,
		value.Origin,
		value.Direction,
		value.Target,
		value.Enemy
	)
end

-- A Repulsor turned it back: from there it is its user's.
local function onDeflected(value: {
	Shooter: Pilot,
	Source: Source,
	Shot: number,
	Index: number,
	Owner: Pilot,
	Origin: Vector3,
	Direction: Vector3,
})
	local rocket = drawn[keyOf(value.Shooter, value.Source, value.Shot, value.Index)]
	if rocket == nil then
		return
	end
	rocket.owner = value.Owner
	rocket.at, rocket.line, rocket.seed = value.Origin, value.Origin, nil
	rocket.last = value.Origin
	rocket.offset, rocket.meet = Vector3.zero, nil
	rocket.direction = value.Direction
	rocket.velocity = nil
	unmark(rocket)
	rocket.left = rocket.projectile.range
	rocket.target, rocket.enemy = nil, nil
	-- This screen may have stopped it against the Frame it was about to hit.
	rocket.endedAt, rocket.blastAt = nil, nil
	rocket.body.Transparency = 0
	if rocket.flame then
		rocket.flame.Transparency = 0
	end
end

-- Draws and sounds a blast of `radius` at `at` and shakes the cockpit camera if it is close: rockets here,
-- destroyed Frames from DestructionFxController.
function RocketController.blast(at: Vector3, radius: number)
	local flash = piece(Vector3.one, BLAST_COLOR, Enum.Material.Neon)
	flash.Shape = Enum.PartType.Ball
	flash.Position = at
	local scale = math.clamp(radius / Sounds.BLAST_RADIUS, Sounds.BLAST_SCALE.min, Sounds.BLAST_SCALE.max)
	SoundController.playAt(Sounds.BLAST, at, Sounds.FAR, scale, 1 / math.sqrt(scale))
	local began = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - began) / BLAST_TIME
		if t >= 1 then
			connection:Disconnect()
			flash:Destroy()
			return
		end
		flash.Size = Vector3.one * math.max(1, radius * 2 * BLAST_GROW * WeaponPose.ease(t))
	end)

	local eye = Workspace.CurrentCamera.CFrame.Position
	local closeness = 1 - (eye - at).Magnitude / (radius * SHAKE_RANGE)
	if closeness > 0 then
		CameraController.addTrauma(SHAKE_TRAUMA * closeness)
	end
end

local function onExploded(value: {
	Shooter: Pilot,
	Source: Source,
	Shot: number,
	Index: number,
	At: Vector3,
	Radius: number,
})
	local key = keyOf(value.Shooter, value.Source, value.Shot, value.Index)
	local predicted = drawn[key]
	remove(key)
	if predicted and predicted.blastAt and (predicted.blastAt - value.At).Magnitude <= SAME_BLAST then
		return -- already drawn at the impact
	end
	RocketController.blast(value.At, value.Radius)
end

-- Where one with a fuse bursts on this step beside a drone, as the server's does.
local function besideDrone(rocket: Drawn, from: Vector3, step: Vector3): Vector3?
	local fuse = rocket.projectile.fuse
	local folder = if fuse and rocket.owner:IsA("Player") then Workspace:FindFirstChild("Enemies") else nil
	if fuse == nil or folder == nil then
		return nil
	end
	local first = math.huge
	for _, model in folder:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Kind") == "Drone" then
			local d = model:GetPivot().Position - from
			first = math.min(first, RocketPath.passes(step.X, step.Y, step.Z, d.X, d.Y, d.Z, fuse) or math.huge)
		end
	end
	return if first < 1 then from + step * first else nil
end

local function draw(key: string, rocket: Drawn, now: number, dt: number)
	if rocket.endedAt then
		if now - rocket.endedAt > WAIT_FOR_SERVER then
			remove(key)
		end
		return
	end
	local turn = rocket.projectile.turn
	local point = if turn then targetPoint(rocket.target, rocket.enemy) else nil
	local toward = point and point - rocket.at
	if turn and toward and toward.Magnitude > 1e-3 then
		local frame = rocket.target and Frames.of(rocket.target)
		if frame and frame.PrimaryPart and FrameSimulation.dashing(frame.PrimaryPart) then
			rocket.limit = Ability.shaken(rocket.limit, toward.Magnitude, rocket.projectile)
		end
		local d, want = rocket.direction, toward.Unit
		local off = Ability.angleOff(d.X, d.Y, d.Z, want.X, want.Y, want.Z)
		local rate = Ability.arcTurn(off, toward.Magnitude, rocket.projectile.rocket.speed, rocket.limit)
		rocket.direction = Vector3.new(Fairness.steer(d.X, d.Y, d.Z, want.X, want.Y, want.Z, rate * dt))
	end
	local before = rocket.at
	local speed = RocketPath.speed(rocket.projectile, rocket.projectile.range - rocket.left)
	local length = math.min(speed * dt, rocket.left)
	local arc, velocity = rocket.projectile.arc, rocket.velocity
	if arc and velocity then
		local fall = velocity * dt - Vector3.new(0, arc.gravity * dt * dt / 2, 0)
		rocket.velocity = velocity - Vector3.new(0, arc.gravity * dt, 0)
		length = fall.Magnitude
		rocket.direction = if length > 1e-6 then fall.Unit else rocket.direction
	end
	rocket.line += rocket.direction * length
	rocket.left -= length
	local seed, wander = rocket.seed, rocket.projectile.wander
	if seed and wander then
		local right, up = RocketPath.weave(seed, rocket.projectile.range - rocket.left, wander)
		rocket.at = CFrame.lookAlong(rocket.line, rocket.direction) * Vector3.new(right, up, 0)
	else
		rocket.at = rocket.line
	end
	if rocket.left <= 0 then
		rocket.endedAt = now
	end
	local meet = rocket.meet
	local met = if meet
		then math.min((rocket.projectile.range - rocket.left) / meet, 1)
		else WeaponPose.ease((now - rocket.started) / CONVERGE)
	local position = rocket.at + rocket.offset * (1 - met)
	-- Hide where it meets the world or a Frame, on the server's line, not the drawn one: a wall beside
	-- the pilot is not in its way. The server's explosion follows.
	local step = rocket.at - before
	if step.Magnitude > 1e-3 then
		local exclude: { Instance } = {}
		local ownerFrame = Frames.of(rocket.owner)
		if ownerFrame then
			table.insert(exclude, ownerFrame)
		end
		local hit = Workspace:Raycast(before, step, ShotGroups.params(ShotGroups.SHOT, exclude))
		local beside = if hit then nil else besideDrone(rocket, before, step)
		if hit or beside then
			rocket.endedAt = now
			rocket.body.Transparency = 1
			if rocket.flame then
				rocket.flame.Transparency = 1
			end
			local at = if hit then hit.Position - rocket.direction * 0.5 else beside :: Vector3
			rocket.blastAt = at
			unmark(rocket)
			RocketController.blast(at, rocket.projectile.rocket.radius)
			return
		end
	end
	local moved = position - rocket.last
	rocket.last = position
	local ahead = if (meet or seed) and moved.Magnitude > 1e-3 then moved else rocket.direction
	local facing = CFrame.lookAt(position, position + ahead)
	rocket.body.CFrame = facing
	if rocket.flame then
		rocket.flame.CFrame = facing * CFrame.new(0, 0, rocket.length * 0.6)
	end
end

-- Tells the pilot of a rival's shell that will come down close: a line, and a beep until the last one lands.
local threatened = false
local beepAt = 0
local function warnOfShells(now: number)
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local near = false
	if root then
		for _, rocket in drawn do
			local lands = rocket.lands
			if
				lands
				and rocket.endedAt == nil
				and rocket.owner ~= player
				and not Teams.allies(rocket.owner, player)
			then
				local away = (lands - root.Position) * Vector3.new(1, 0, 1)
				near = near or away.Magnitude <= rocket.projectile.rocket.radius + SHELL_WARNING
			end
		end
	end
	if near and not threatened then
		CombatFeedback.addLine("ALERTA", "MORTERO EN CAMINO", true)
	end
	threatened = near
	if near and now >= beepAt then
		beepAt = now + Sounds.INCOMING_PERIOD
		SoundController.play(Sounds.INCOMING)
	end
end

local function update(dt: number)
	local now = os.clock()
	for key, rocket in drawn do
		draw(key, rocket, now, dt)
	end
	warnOfShells(now)
end

function RocketController.Init() end

function RocketController.Start()
	Net.RocketLaunched.On(onLaunched)
	Net.RocketDeflected.On(onDeflected)
	Net.RocketExploded.On(onExploded)
	RunService:BindToRenderStep("RocketFx", Enum.RenderPriority.Camera.Value + 4, FrameBudget.wrap("RocketFx", update))
end

return RocketController
