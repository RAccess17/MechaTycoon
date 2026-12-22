--!strict
-- Hostile units (docs/pve-pvp.md, "Enemigos"). All their AI runs here, on the server. Phase 1,
-- milestone 2: the swarm drone. Each enemy's brain (Logic/EnemyBrain) picks what it wants; the
-- fairness rules (Logic/Fairness, Data/Enemies.FAIR) decide whether it may: a reaction time
-- before its first attack on a Frame, longer from behind the pilot; a cap on how many may attack
-- one player at once; and a dive that can only turn so fast, so a dash dodges it.
-- Enemies are anchored models the server moves every frame. Combat judges hits on them through
-- the EnemyTargets it is given here: an instant hit is checked against where the enemy was when
-- the shooter saw it (a 1 s history, like the Frames').
-- An encounter (MissionService) says which players the enemies hunt and what Relay they go for.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local Blast = require(ReplicatedStorage.Shared.Logic.Blast)
local CombatService = require(script.Parent.CombatService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyBrain = require(ReplicatedStorage.Shared.Logic.EnemyBrain)
local Fairness = require(ReplicatedStorage.Shared.Logic.Fairness)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Hitscan = require(ReplicatedStorage.Shared.Logic.Hitscan)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)

local EnemyService = {}

EnemyService.ID_ATTRIBUTE = "EnemyId" -- on each enemy's hitbox part, for the shooter's report
local AIM_TARGET = "AimTarget"
local DRONE_ASSET = "Enemies/drone_swarm"
local THINK_PERIOD = 0.1 -- seconds between two brain decisions of one enemy
local SIGHT_RANGE = 260 -- studs: farther Frames are not seen
local HISTORY_SECONDS = 1
local BLAST_RADIUS = 8 -- the drawn blast of a drone (EnemyExploded)
local ID_RANGE = 65536 -- ids travel as u16

export type Encounter = {
	players: { Player }, -- who the enemies hunt (the squad)
	relay: BasePart?, -- what they go for when they cannot attack a Frame
	threat: number, -- 1 to 3 (Data/Enemies.FAIR)
	onRelayHit: (damage: number) -> (),
	onKilled: (id: number) -> (), -- shot down or blown up: gone either way
	onDamaged: (by: Instance, amount: number) -> (), -- health a player took off an enemy
}

type State = "Approach" | "Circle" | "Relay" | "Dive" | "Recover"

type Sample = { t: number, cframe: CFrame }

type Drone = {
	id: number,
	model: Model,
	parts: { BasePart },
	offsets: { CFrame },
	hitbox: BasePart,
	health: number,
	cframe: CFrame,
	state: State,
	target: Player?,
	diveTarget: Player?, -- the player whose attack turn it holds
	heading: Vector3, -- unit, while diving
	diveLeft: number,
	recover: number,
	think: number, -- seconds until the next decision
	seenSince: { [Player]: number }, -- time() it first saw each Frame (reaction)
	relayBias: number,
	orbitAngle: number,
	floor: number, -- ground height under it, read at each decision
	history: { Sample },
	shove: Vector3, -- direction times distance, studs (EnemyService.repel)
	shoveTime: number,
	shoveLeft: number,
}

local encounter: Encounter? = nil
local drones: { [number]: Drone } = {}
local count = 0
local nextId = 0
local folder: Folder? = nil
local random = Random.new()
-- Damage can be judged inside a simulation step (a shot whose report arrived first), where
-- remotes and Destroy are not allowed: it is queued and applied at the next Heartbeat.
local queued: { { id: number, amount: number, by: Instance, at: Vector3 } } = {}

local function holder(): Folder
	if folder == nil or folder.Parent == nil then
		local new = Instance.new("Folder")
		new.Name = "Enemies"
		new.Parent = Workspace
		folder = new
	end
	return folder :: Folder
end

local function asset(path: string): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for name in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("Model") then node else nil
end

-- The Root of a Frame that may be hunted, or nil: a wreck is nobody's target, and neither is a
-- Frame still dropping from the sky, whose pilot cannot dodge yet. Both make every enemy forget
-- it (seenSince), so its reaction time starts over once the Frame has landed.
local function frameRoot(player: Player): BasePart?
	if player:GetAttribute(Destruction.DOWN) == true then
		return nil
	end
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	if root and root:GetAttribute(FrameSimulation.Attr.Arriving) == true then
		return nil
	end
	return root
end

local sight = ShotGroups.params(ShotGroups.SIGHT)

local function sees(from: Vector3, to: Vector3): boolean
	local toward = to - from
	if toward.Magnitude > SIGHT_RANGE then
		return false
	end
	return Workspace:Raycast(from, toward, sight) == nil
end

-- How many enemies are diving at `player` now (its attack turns taken).
local function turnsTaken(player: Player): number
	local taken = 0
	for _, drone in drones do
		if drone.diveTarget == player then
			taken += 1
		end
	end
	return taken
end

local function remove(drone: Drone, exploded: boolean)
	if drones[drone.id] == nil then
		return
	end
	drones[drone.id] = nil
	count -= 1
	if exploded then
		Net.EnemyExploded.FireAll({ At = drone.cframe.Position, Radius = BLAST_RADIUS })
	end
	drone.model:Destroy()
	local current = encounter
	if current then
		current.onKilled(drone.id)
	end
end

-- Ground height under `at`, for hovering.
local function groundBelow(at: Vector3): number
	local hit = Workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -400, 0), sight)
	return if hit then hit.Position.Y else 0
end

-- The point a drone flies to for `action`, and its speed.
local function goal(drone: Drone, action: State, targetRoot: BasePart?, relay: BasePart?): (Vector3?, number)
	local data = Enemies.DRONE
	local here = drone.cframe.Position
	if action == "Relay" and relay then
		return relay.Position, data.speed
	end
	if targetRoot == nil then
		return nil, data.speed
	end
	local center = targetRoot.Position
	if action == "Circle" then
		drone.orbitAngle += 0.6 * THINK_PERIOD
		local offset = Vector3.new(math.cos(drone.orbitAngle), 0, math.sin(drone.orbitAngle)) * data.orbit
		return center + offset, data.speed
	end
	-- Approach: to the orbit's edge, on its own side.
	local away = Vector3.new(here.X - center.X, 0, here.Z - center.Z)
	away = if away.Magnitude > 1e-3 then away.Unit else Vector3.xAxis
	return center + away * data.orbit, data.speed
end

-- One decision: perceive, ask the brain, then let the fairness rules say yes or no to an attack.
local function think(drone: Drone, current: Encounter)
	local data = Enemies.DRONE
	local fair = Enemies.FAIR
	local here = drone.cframe.Position
	drone.floor = groundBelow(here)
	local best: Player?, bestDistance = nil, math.huge
	local now = time()
	for _, player in current.players do
		local root = frameRoot(player)
		if root and sees(here, root.Position) and not FrameSimulation.hides(root, here) then
			local distance = (root.Position - here).Magnitude
			if drone.seenSince[player] == nil then
				drone.seenSince[player] = now
			end
			if distance < bestDistance then
				best, bestDistance = player, distance
			end
		elseif root == nil or FrameSimulation.hides(root, here) then
			drone.seenSince[player] = nil
		end
	end
	drone.target = best
	local ready = false
	local hasTurn = false
	if best then
		local root = frameRoot(best) :: BasePart
		local look = root.CFrame.LookVector
		local inView =
			Fairness.inView(look.X, look.Z, here.X - root.Position.X, here.Z - root.Position.Z, fair.viewAngle)
		local reaction = Fairness.reaction(fair.reaction, current.threat, inView, fair.outOfView)
		ready = drone.recover <= 0 and now - (drone.seenSince[best] or now) >= reaction
		local cap = fair.droneTurns[math.clamp(current.threat, 1, #fair.droneTurns)]
		hasTurn = Fairness.mayTakeTurn(turnsTaken(best), cap)
	end
	local action = EnemyBrain.drone({
		targetDistance = if best then bestDistance else nil,
		ready = ready,
		hasTurn = hasTurn,
		diveRange = data.diveRange,
		orbit = data.orbit,
		relayBias = drone.relayBias,
	})
	if action == "Dive" and best then
		local root = frameRoot(best) :: BasePart
		drone.state = "Dive"
		drone.diveTarget = best
		drone.diveLeft = data.diveTime
		local toward = root.Position - here
		drone.heading = if toward.Magnitude > 1e-3 then toward.Unit else Vector3.zAxis
	else
		drone.state = action
	end
end

local function moveDrone(drone: Drone, dt: number, current: Encounter)
	local data = Enemies.DRONE
	local here = drone.cframe.Position
	local relay = current.relay
	if drone.shoveLeft > 0 then
		-- Thrown back by a Repulsor: it flies nowhere of its own until that ends, and stops at walls.
		local distance = drone.shove.Magnitude
		local way = drone.shove.Unit
		local step = Ability.shoveSpeed(distance, drone.shoveTime, drone.shoveLeft) * dt
		drone.shoveLeft -= dt
		if Workspace:Raycast(here, way * (step + data.box / 2), sight) == nil then
			drone.cframe += way * step
		end
		return
	end
	if drone.state == "Dive" then
		local victim = drone.diveTarget
		local root = victim and frameRoot(victim)
		drone.diveLeft -= dt
		if root == nil or drone.diveLeft <= 0 then
			-- Missed (or the target is gone): give the turn back and wait before trying again.
			drone.state = "Recover"
			drone.diveTarget = nil
			drone.recover = data.recover
			return
		end
		local toward = root.Position - here
		-- One that camouflages itself is no longer followed: the dive goes on straight.
		local lost = toward.Magnitude <= 1e-3 or FrameSimulation.hides(root, here)
		local want = if lost then drone.heading else toward.Unit
		local h = drone.heading
		local x, y, z = Fairness.steer(h.X, h.Y, h.Z, want.X, want.Y, want.Z, data.diveTurn * dt)
		drone.heading = Vector3.new(x, y, z)
		local nextPosition = here + drone.heading * data.diveSpeed * dt
		drone.cframe = CFrame.lookAlong(nextPosition, drone.heading)
		if (root.Position - nextPosition).Magnitude <= data.hitRadius then
			CombatService.strike(victim :: Player, data.damage, nextPosition)
			remove(drone, true)
		end
		return
	end
	if drone.state == "Recover" then
		drone.recover -= dt
	end
	local target = drone.target
	local targetRoot = target and frameRoot(target)
	local point, speed = goal(drone, if drone.state == "Recover" then "Circle" else drone.state, targetRoot, relay)
	if point == nil then
		return
	end
	if
		drone.state == "Relay"
		and relay
		and (relay.Position - here).Magnitude <= data.hitRadius + relay.Size.Magnitude / 2
	then
		current.onRelayHit(data.relayDamage)
		remove(drone, true)
		return
	end
	local hover = if drone.state == "Relay" then point.Y else drone.floor + data.hover
	local flatGoal = Vector3.new(point.X, hover, point.Z)
	local toward = flatGoal - here
	local step = math.min(toward.Magnitude, speed * dt)
	if step < 1e-3 then
		return
	end
	local direction = toward.Unit
	-- Something in the way: climb over it.
	local ahead = Workspace:Raycast(here, direction * math.max(step * 8, 12), sight)
	if ahead then
		direction = (direction + Vector3.new(0, 1.5, 0)).Unit
	end
	local nextPosition = here + direction * step
	local flat = Vector3.new(direction.X, 0, direction.Z)
	drone.cframe = if flat.Magnitude > 1e-3
		then CFrame.lookAlong(nextPosition, flat.Unit)
		else CFrame.new(nextPosition) * drone.cframe.Rotation
end

local function record(drone: Drone, now: number)
	table.insert(drone.history, { t = now, cframe = drone.cframe })
	while #drone.history > 0 and drone.history[1].t < now - HISTORY_SECONDS do
		table.remove(drone.history, 1)
	end
end

local applyQueued: () -> ()

local function step(dt: number)
	applyQueued()
	local current = encounter
	if current == nil then
		return
	end
	local now = time()
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, drone in drones do
		drone.think -= dt
		if drone.think <= 0 and drone.state ~= "Dive" then
			drone.think = THINK_PERIOD
			think(drone, current)
		end
		moveDrone(drone, dt, current)
		if drones[drone.id] then
			record(drone, now)
			for i, part in drone.parts do
				table.insert(parts, part)
				table.insert(cframes, drone.cframe * drone.offsets[i])
			end
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Starts hunting for `encounter`'s players. Enemies of an earlier encounter are cleared.
function EnemyService.begin(newEncounter: Encounter)
	EnemyService.clear()
	encounter = newEncounter
end

-- Removes every enemy and ends the encounter.
function EnemyService.clear()
	encounter = nil
	table.clear(queued)
	for _, drone in drones do
		drone.model:Destroy()
	end
	table.clear(drones)
	count = 0
end

-- Every living enemy and where it is (AbilityService's locks).
function EnemyService.positions(): { [number]: Vector3 }
	local found: { [number]: Vector3 } = {}
	for id, drone in drones do
		found[id] = drone.cframe.Position
	end
	return found
end

function EnemyService.positionOf(id: number): Vector3?
	local drone = drones[id]
	return if drone then drone.cframe.Position else nil
end

-- Throws an enemy `distance` studs along the unit `direction` and breaks off its dive.
function EnemyService.repel(id: number, direction: Vector3, distance: number, seconds: number)
	local drone = drones[id]
	if drone == nil then
		return
	end
	drone.shove = direction * distance
	drone.shoveTime = seconds
	drone.shoveLeft = seconds
	drone.state = "Recover"
	drone.diveTarget = nil
	drone.recover = Enemies.DRONE.recover
end

function EnemyService.alive(): number
	return count
end

-- A drone at `at` with `health` (already scaled for the squad). Returns its id, or nil at the
-- MAX_ACTIVE cap or without an encounter.
function EnemyService.spawnDrone(at: Vector3, health: number): number?
	local template = asset(DRONE_ASSET)
	if encounter == nil or template == nil or count >= Enemies.MAX_ACTIVE then
		return nil
	end
	repeat
		nextId = (nextId + 1) % ID_RANGE
	until drones[nextId] == nil
	local model = template:Clone()
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = model:FindFirstChild("Root") :: BasePart
	model.PrimaryPart = root
	local hitboxFolder = model:FindFirstChild("Hitbox")
	local hitbox = hitboxFolder and hitboxFolder:FindFirstChild("Front") :: BasePart
	if hitbox == nil then
		model:Destroy()
		warn("[EnemyService] the drone model has no Hitbox/Front")
		return nil
	end
	hitbox:SetAttribute(EnemyService.ID_ATTRIBUTE, nextId)
	CollectionService:AddTag(hitbox, AIM_TARGET)
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(parts, item)
			local offset: CFrame = root.CFrame:ToObjectSpace(item.CFrame)
			table.insert(offsets, offset)
		end
	end
	local cframe = CFrame.new(at)
	model:PivotTo(cframe)
	model.Name = `Drone{nextId}`
	model.Parent = holder()
	drones[nextId] = {
		id = nextId,
		model = model,
		parts = parts,
		offsets = offsets,
		hitbox = hitbox,
		health = health,
		cframe = cframe,
		state = "Approach",
		target = nil,
		diveTarget = nil,
		heading = Vector3.zAxis,
		diveLeft = 0,
		recover = 0,
		think = random:NextNumber(0, THINK_PERIOD),
		seenSince = {},
		relayBias = random:NextNumber(),
		orbitAngle = random:NextNumber(0, math.pi * 2),
		floor = groundBelow(at),
		history = {},
		shove = Vector3.zero,
		shoveTime = 0,
		shoveLeft = 0,
	}
	count += 1
	return nextId
end

-- What combat asks about enemies (CombatService.EnemyTargets).
local function rewind(id: number, shotTime: number, seen: Vector3, maxRewind: number): (CFrame?, Vector3, number)
	local drone = drones[id]
	if drone == nil then
		return nil, Vector3.zero, math.huge
	end
	local half = drone.hitbox.Size / 2
	local samples = drone.history
	local best: CFrame?, bestDistance = nil, math.huge
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		if b.t >= shotTime - maxRewind and a.t <= shotTime + 1 / 60 then
			local pa, pb = a.cframe.Position, b.cframe.Position
			local t, distance = Hitscan.closestOnSegment(pa.X, pa.Y, pa.Z, pb.X, pb.Y, pb.Z, seen.X, seen.Y, seen.Z)
			if distance < bestDistance then
				best, bestDistance = a.cframe:Lerp(b.cframe, t), distance
			end
		end
	end
	if best == nil then
		best, bestDistance = drone.cframe, (drone.cframe.Position - seen).Magnitude
	end
	return best, half, bestDistance
end

local function cast(origin: Vector3, direction: Vector3, length: number): (number?, number)
	local bestId: number?, bestDistance = nil, math.huge
	for id, drone in drones do
		local half = drone.hitbox.Size / 2
		local o = drone.cframe:PointToObjectSpace(origin)
		local d = drone.cframe:VectorToObjectSpace(direction)
		local distance = Hitscan.rayBox(o.X, o.Y, o.Z, d.X, d.Y, d.Z, half.X, half.Y, half.Z)
		if distance and distance <= length and distance < bestDistance then
			bestId, bestDistance = id, distance
		end
	end
	return bestId, bestDistance
end

local function near(center: Vector3, radius: number): { { id: number, point: Vector3, distance: number } }
	local found: { { id: number, point: Vector3, distance: number } } = {}
	for id, drone in drones do
		local half = drone.hitbox.Size / 2
		local p = drone.cframe:PointToObjectSpace(center)
		local x, y, z, distance = Blast.closestOnBox(p.X, p.Y, p.Z, half.X, half.Y, half.Z)
		if distance <= radius then
			table.insert(
				found,
				{ id = id, point = drone.cframe:PointToWorldSpace(Vector3.new(x, y, z)), distance = distance }
			)
		end
	end
	return found
end

local function damage(id: number, amount: number, by: Instance, at: Vector3)
	table.insert(queued, { id = id, amount = amount, by = by, at = at })
end

local function applyDamage(id: number, amount: number, by: Instance, at: Vector3)
	local drone = drones[id]
	if drone == nil or amount <= 0 then
		return
	end
	local current = encounter
	if current then
		current.onDamaged(by, math.min(amount, drone.health))
	end
	drone.health -= amount
	local killed = drone.health <= 0
	Net.EnemyHit.FireAll({
		Shooter = by,
		Enemy = id,
		Damage = math.min(math.floor(amount + 0.5), 65535),
		At = at,
		Killed = killed,
	})
	if killed then
		remove(drone, true)
	end
end

function applyQueued()
	if #queued == 0 then
		return
	end
	local batch = queued
	queued = {}
	for _, hit in batch do
		applyDamage(hit.id, hit.amount, hit.by, hit.at)
	end
end

function EnemyService.Init() end

function EnemyService.Start()
	CombatService.setEnemyTargets({ rewind = rewind, cast = cast, near = near, damage = damage })
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		for _, drone in drones do
			drone.seenSince[player] = nil
			if drone.target == player then
				drone.target = nil
			end
			if drone.diveTarget == player then
				drone.diveTarget = nil
				drone.state = "Recover"
				drone.recover = Enemies.DRONE.recover
			end
		end
	end)
end

return EnemyService
