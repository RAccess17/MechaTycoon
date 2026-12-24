--!strict
-- Hostile units (docs/pve-pvp.md, "Enemigos"): the swarm drones and the turrets. The hostile Frames are
-- bots (BotService). All their AI runs on the server. Each enemy's brain (Logic/EnemyBrain) picks what it wants; the
-- fairness rules (Logic/Fairness, Data/Enemies.FAIR) decide whether it may: a reaction time
-- before its first attack on a Frame, longer from behind the pilot; a cap on how many may attack
-- one player at once; and a warning before each shot. The drones' plasma flies in PlasmaService.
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
local BotBrain = require(ReplicatedStorage.Shared.Logic.BotBrain)
local CombatService = require(script.Parent.CombatService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local EnemyBrain = require(ReplicatedStorage.Shared.Logic.EnemyBrain)
local Fairness = require(ReplicatedStorage.Shared.Logic.Fairness)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Hitscan = require(ReplicatedStorage.Shared.Logic.Hitscan)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local PlasmaService = require(script.Parent.PlasmaService)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)

local EnemyService = {}

EnemyService.ID_ATTRIBUTE = "EnemyId" -- on each enemy's hitbox part, for the shooter's report
-- On its model, for the pilots' sensors: what is left of its health, 0 to 1, and what it is.
EnemyService.HEALTH_ATTRIBUTE = "Health"
EnemyService.KIND_ATTRIBUTE = "Kind" -- "Drone" | "Turret"
local AIM_TARGET = "AimTarget"
local DRONE_ASSET = "Enemies/drone_swarm"
local TURRET_ASSET = "Enemies/turret_gate"
local TURRET_HEAD = CFrame.new(0, 7, 0) -- what its head turns about, from its feet
local HEAD_BOX = "Core_Head" -- the hitbox that rides on it
local TURRET_AIMED = math.rad(3) -- it lets go of the laser only this close to its aim
local THINK_PERIOD = 0.1 -- seconds between two brain decisions of one enemy
local SIGHT_RANGE = 260 -- studs: farther Frames are not seen
local HISTORY_SECONDS = 1
local BLAST_RADIUS = 8 -- the drawn blast of a drone (EnemyExploded)
local ID_RANGE = 65536 -- ids travel as u16
local PATROL_SPEED = 20 -- studs/s of a practice drone on its beat
local NOSE = 3.5 -- studs ahead of a drone's center its shots leave from

export type Encounter = {
	players: { Player }, -- who the enemies hunt (the squad)
	relay: BasePart?, -- what they go for when they cannot attack a Frame
	threat: number, -- 1 to 4 (Data/Enemies.FAIR)
	damage: number, -- times each enemy's (Data/Missions.THREATS)
	engaging: (player: Player) -> number, -- attack turns on them the hostile Frames hold (BotService)
	onRelayHit: (damage: number) -> (),
	onKill: (by: Instance, at: Vector3) -> (), -- who shot one down, and where it was
	onKilled: (id: number) -> (), -- it is gone
	onDamaged: (by: Instance, amount: number) -> (), -- health a player took off an enemy
}

type State = "Approach" | "Circle" | "Relay" | "Charge" | "Patrol"

-- A practice enemy's beat: it hurts nobody and hunts nobody. A drone goes around `center`, `radius` studs
-- away, and a turret just stands.
export type Patrol = { read center: Vector3, read radius: number }

-- A hitbox: it rides on the enemy's body, or on its head if it has one that turns.
type Box = { offset: CFrame, half: Vector3, share: number, head: boolean }

type Sample = { t: number, cframe: CFrame, head: CFrame }

-- What a turret adds. Its body never moves once it has landed.
type Turret = {
	ground: CFrame, -- where its feet stand
	landsAt: number, -- time() it touches down
	look: CFrame, -- its head's rotation
	aim: "Frame" | "Relay" | "Wait",
	laser: number?, -- seconds left of the one showing
	cooldown: number,
}

type Drone = {
	id: number,
	encounter: Encounter,
	patrol: Patrol?,
	turret: Turret?,
	boxes: { Box },
	head: { boolean }, -- of `parts`: rides on the head
	headCFrame: CFrame,
	model: Model,
	parts: { BasePart },
	offsets: { CFrame },
	health: number,
	maxHealth: number,
	cframe: CFrame,
	state: State,
	target: Player?,
	victim: Player?, -- the player whose attack turn it holds
	chargeLeft: number, -- seconds until the shot it is charging, at `victim` or, without one, at the Relay
	cooldown: number, -- seconds until it may charge another
	onRelay: boolean, -- holds one of the Relay's attack turns
	height: number, -- studs above the ground it flies at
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

-- The mission's. The firing range and the debug area keep theirs apart (ZoneService, DebugService).
local encounter: Encounter? = nil
local drones: { [number]: Drone } = {}
local nextId = 0
local folder: Folder? = nil
local random = Random.new()
-- Damage can be judged inside a simulation step (a shot whose report arrived first), where
-- remotes and Destroy are not allowed: it is queued and applied at the next Heartbeat.
local queued: { { id: number, amount: number, by: Instance, at: Vector3, weak: boolean } } = {}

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

local function sees(from: Vector3, to: Vector3, range: number): boolean
	local toward = to - from
	if toward.Magnitude > range then
		return false
	end
	return Workspace:Raycast(from, toward, sight) == nil
end

-- How many drones are shooting at `player` now, or turrets holding their laser on them: its attack
-- turns taken. The hostile Frames count with the turrets, and go first.
local function turnsTaken(player: Player, ranged: boolean, current: Encounter): number
	local taken = if ranged then current.engaging(player) else 0
	for _, drone in drones do
		if drone.victim == player and (drone.turret ~= nil) == ranged then
			taken += 1
		end
	end
	return taken
end

-- The same, of the Relay's.
local function relayTurnFree(threat: number): boolean
	local caps = Enemies.FAIR.relayTurns
	local taken = 0
	for _, drone in drones do
		if drone.onRelay then
			taken += 1
		end
	end
	return Fairness.mayTakeTurn(taken, caps[math.clamp(threat, 1, #caps)])
end

local function remove(drone: Drone, exploded: boolean)
	if drones[drone.id] == nil then
		return
	end
	drones[drone.id] = nil
	if exploded then
		Net.EnemyExploded.FireAll({ At = drone.headCFrame.Position, Radius = BLAST_RADIUS })
	end
	drone.model:Destroy()
	drone.encounter.onKilled(drone.id)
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
	local patrol = drone.patrol
	if patrol then
		local around = Vector3.new(math.cos(drone.orbitAngle), 0, math.sin(drone.orbitAngle))
		return patrol.center + around * patrol.radius, data.speed
	end
	if action == "Relay" and relay then
		drone.orbitAngle += data.orbitTurn * THINK_PERIOD
		return relay.Position + Vector3.new(math.cos(drone.orbitAngle), 0, math.sin(drone.orbitAngle)) * data.relayOrbit,
			data.speed
	end
	if targetRoot == nil then
		return nil, data.speed
	end
	local center = targetRoot.Position
	if action == "Circle" then
		drone.orbitAngle += data.orbitTurn * THINK_PERIOD
		local offset = Vector3.new(math.cos(drone.orbitAngle), 0, math.sin(drone.orbitAngle)) * data.orbit
		return center + offset, data.speed
	end
	-- Approach: to the orbit's edge, on its own side.
	local away = Vector3.new(here.X - center.X, 0, here.Z - center.Z)
	away = if away.Magnitude > 1e-3 then away.Unit else Vector3.xAxis
	return center + away * data.orbit, data.speed
end

-- The nearest Frame this enemy sees from `here` within `range`, and how far. Keeps when it first saw each.
local function perceive(drone: Drone, current: Encounter, here: Vector3, range: number): (Player?, number)
	local best: Player?, bestDistance = nil, math.huge
	local now = time()
	for _, player in current.players do
		local root = frameRoot(player)
		if root and sees(here, root.Position, range) and not FrameSimulation.hides(root, here) then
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
	return best, bestDistance
end

-- Whether its reaction time to `player`, whom it sees from `here`, is up.
local function reacted(drone: Drone, current: Encounter, player: Player, here: Vector3): boolean
	local fair = Enemies.FAIR
	local root = frameRoot(player)
	if root == nil then
		return false
	end
	local look = root.CFrame.LookVector
	local inView = Fairness.inView(look.X, look.Z, here.X - root.Position.X, here.Z - root.Position.Z, fair.viewAngle)
	local reaction = Fairness.reaction(fair.reaction, current.threat, inView, fair.outOfView)
	return time() - (drone.seenSince[player] or time()) >= reaction
end

-- Whether the Relay is in an enemy's sight: only the Relay itself may be in the way.
local function seesRelay(from: Vector3, relay: BasePart): boolean
	local toward = relay.Position - from
	if toward.Magnitude > Enemies.TURRET.range then
		return false
	end
	local hit = Workspace:Raycast(from, toward, sight)
	return hit == nil or (relay.Parent ~= nil and hit.Instance:IsDescendantOf(relay.Parent))
end

-- Starts the warning of a shot at `victim`, whose attack turn it takes, or at the Relay.
local function charge(drone: Drone, victim: Player?)
	drone.state = "Charge"
	drone.victim = victim
	drone.onRelay = victim == nil
	drone.chargeLeft = Enemies.DRONE.charge
	Net.EnemyCharge.FireAll({ Enemy = drone.id, Seconds = Enemies.DRONE.charge })
end

-- One decision: perceive, ask the brain, then let the fairness rules say yes or no to an attack.
local function think(drone: Drone, current: Encounter)
	local data = Enemies.DRONE
	local fair = Enemies.FAIR
	local here = drone.cframe.Position
	drone.floor = groundBelow(here)
	if drone.patrol then
		drone.state = "Patrol"
		return
	end
	local best, bestDistance = perceive(drone, current, here, SIGHT_RANGE)
	drone.target = best
	local ready = false
	local hasTurn = false
	if best then
		ready = drone.cooldown <= 0 and reacted(drone, current, best, here)
		local cap = fair.droneTurns[math.clamp(current.threat, 1, #fair.droneTurns)]
		hasTurn = Fairness.mayTakeTurn(turnsTaken(best, false, current), cap)
	end
	local action = EnemyBrain.drone({
		targetDistance = if best then bestDistance else nil,
		ready = ready,
		hasTurn = hasTurn,
		range = data.range,
		orbit = data.orbit,
		relayBias = drone.relayBias,
	})
	if action == "Fire" and best then
		charge(drone, best)
	elseif action ~= "Fire" then
		drone.state = action
		local relay = current.relay
		if
			action == "Relay"
			and relay
			and drone.cooldown <= 0
			and (relay.Position - here).Magnitude <= data.range
			and relayTurnFree(current.threat)
			and seesRelay(here, relay)
		then
			charge(drone, nil)
		end
	end
end

-- The shot it charged, a little ahead of a target that moves.
local function shoot(drone: Drone, current: Encounter, from: Vector3)
	local plasma = Enemies.PLASMA
	local victim, relay = drone.victim, current.relay
	local root = victim and frameRoot(victim)
	local at: Vector3
	if root then
		at = Frames.chest(root)
		local lead = plasma.lead[math.clamp(current.threat, 1, #plasma.lead)]
		local motion = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		at += motion * lead * (at - from).Magnitude / plasma.speed
	elseif relay then
		at = relay.Position
	else
		return
	end
	local off = CFrame.Angles(
		random:NextNumber(-plasma.spread, plasma.spread),
		random:NextNumber(-plasma.spread, plasma.spread),
		0
	)
	PlasmaService.fire({
		from = from,
		direction = (CFrame.lookAt(from, at) * off).LookVector,
		damage = plasma.damage * current.damage,
		relay = if relay then relay.Parent else nil,
		onRelayHit = function()
			current.onRelayHit(plasma.relayDamage * current.damage)
		end,
	})
end

-- Standing still while it charges. It lets go if its target dies, hides or gets behind something.
local function stepCharge(drone: Drone, dt: number, current: Encounter)
	local data = Enemies.DRONE
	local here = drone.cframe.Position
	local victim = drone.victim
	local root = victim and frameRoot(victim)
	local at = if root then Frames.chest(root) elseif current.relay then current.relay.Position else nil
	if
		at == nil
		or (victim and root == nil)
		or (root and (FrameSimulation.hides(root, here) or not sees(here, root.Position, SIGHT_RANGE)))
	then
		drone.state = "Circle"
		drone.victim = nil
		drone.cooldown = data.cooldown / 2
		Net.EnemyCharge.FireAll({ Enemy = drone.id, Seconds = 0 })
		return
	end
	drone.cframe = CFrame.lookAt(here, at)
	drone.chargeLeft -= dt
	if drone.chargeLeft <= 0 then
		shoot(drone, current, here + drone.cframe.LookVector * NOSE)
		drone.state = "Circle"
		drone.cooldown = data.cooldown * random:NextNumber(0.9, 1.3)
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
	if drone.state == "Charge" then
		return stepCharge(drone, dt, current)
	end
	local patrol = drone.patrol
	if patrol and patrol.radius > 0 then
		drone.orbitAngle += PATROL_SPEED / patrol.radius * dt
	end
	drone.cooldown -= dt
	if drone.cooldown <= data.cooldown - data.turnTime then
		drone.victim, drone.onRelay = nil, false -- someone else's turn
	end
	local target = drone.target
	local targetRoot = target and frameRoot(target)
	local point, speed = goal(drone, drone.state, targetRoot, relay)
	if point == nil then
		return
	end
	local flatGoal = Vector3.new(point.X, drone.floor + drone.height, point.Z)
	if targetRoot then
		-- Around whoever is in the way, not over them.
		local away = (here - targetRoot.Position) * Vector3.new(1, 0, 1)
		if away.Magnitude < data.keep then
			local out = if away.Magnitude > 1e-3 then away.Unit else Vector3.xAxis
			local side = out:Cross(Vector3.yAxis)
			local along = if side:Dot(flatGoal - here) >= 0 then side else -side
			flatGoal = here + (out * 2 + along).Unit * data.keep
		end
	end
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
	-- It faces whom it circles, and otherwise where it goes.
	local face = if targetRoot and drone.state ~= "Relay" then targetRoot.Position - nextPosition else direction
	local flat = Vector3.new(face.X, 0, face.Z)
	drone.cframe = if flat.Magnitude > 1e-3
		then CFrame.lookAlong(nextPosition, flat.Unit)
		else CFrame.new(nextPosition) * drone.cframe.Rotation
end

-- Where a turret aims from.
local function headOf(turret: Turret): CFrame
	return turret.ground * TURRET_HEAD
end

local function thinkTurret(drone: Drone, turret: Turret, current: Encounter)
	if drone.patrol then
		turret.aim = "Wait"
		return
	end
	local eye = headOf(turret).Position
	local best = perceive(drone, current, eye, Enemies.TURRET.range)
	drone.target = best
	local caps = Enemies.FAIR.rangedTurns
	local cap = caps[math.clamp(current.threat, 1, #caps)]
	turret.aim = EnemyBrain.turret({
		frame = best ~= nil,
		ready = best ~= nil and reacted(drone, current, best, eye),
		hasTurn = best ~= nil and Fairness.mayTakeTurn(turnsTaken(best, true, current), cap),
		relay = current.relay ~= nil and seesRelay(eye, current.relay),
		relayBias = drone.relayBias,
	})
end

-- The shot the laser announced: at the Relay it always lands; at a Frame, as often as fair play says,
-- and never through a wall.
local function fireTurret(drone: Drone, current: Encounter, muzzle: Vector3)
	local data = Enemies.TURRET
	local victim = drone.victim
	local root = victim and frameRoot(victim)
	local relay = current.relay
	local to: Vector3
	if victim and root then
		local chest = Frames.chest(root)
		local tracked = time() - (drone.seenSince[victim] or time())
		local hit = random:NextNumber() < BotBrain.hitChance(tracked, FrameSimulation.dashing(root))
		to = chest
		if hit and sees(muzzle, chest, math.huge) then
			CombatService.strike(victim, data.damage * current.damage, muzzle)
		else
			-- It goes past one side of the Frame, and on to what is behind.
			local off = BotBrain.missAngle((chest - muzzle).Magnitude, 0, random:NextNumber())
				* (if random:NextNumber() < 0.5 then -1 else 1)
			local way = (CFrame.lookAt(muzzle, chest) * CFrame.Angles(math.abs(off) / 2, off, 0)).LookVector
			local world = Workspace:Raycast(muzzle, way * data.range, sight)
			to = if world then world.Position else muzzle + way * data.range
		end
	elseif relay and drone.victim == nil then
		to = relay.Position
		current.onRelayHit(data.relayDamage * current.damage)
	else
		return -- its target is gone
	end
	Net.EnemyShot.FireAll({ Enemy = drone.id, From = muzzle, To = to })
end

local function moveTurret(drone: Drone, turret: Turret, dt: number, current: Encounter)
	local data = Enemies.TURRET
	local falling = turret.landsAt - time()
	if falling > 0 then
		local share = falling / data.dropTime
		drone.cframe = turret.ground + Vector3.new(0, data.dropHeight * share, 0)
		drone.headCFrame = drone.cframe * TURRET_HEAD
		return
	end
	drone.cframe = turret.ground
	turret.cooldown -= dt
	local eye = headOf(turret).Position
	-- With the laser on, it stays with whom it chose.
	local laser = turret.laser
	local onFrame = if laser then drone.victim else (if turret.aim == "Frame" then drone.target else nil)
	local root = onFrame and frameRoot(onFrame)
	local relay = current.relay
	local at: Vector3? = nil
	if root then
		at = Frames.chest(root)
	elseif relay and ((laser and drone.victim == nil) or (laser == nil and turret.aim == "Relay")) then
		at = relay.Position
	end
	local aimed = false
	if at then
		local want = CFrame.lookAt(eye, at).Rotation
		local angle = math.acos(math.clamp(turret.look.LookVector:Dot(want.LookVector), -1, 1))
		turret.look = if angle < 1e-3 then want else turret.look:Lerp(want, math.min(1, data.turn * dt / angle))
		aimed = angle <= TURRET_AIMED
	end
	drone.headCFrame = CFrame.new(eye) * turret.look
	if laser then
		-- One that camouflages itself, dies or hides takes its laser away.
		if at == nil or (root and (FrameSimulation.hides(root, eye) or not sees(eye, root.Position, data.range))) then
			turret.laser = nil
			drone.victim = nil
			turret.cooldown = data.cooldown / 2
			Net.EnemyAim.FireAll({ Enemy = drone.id, Target = nil, Seconds = 0 })
			return
		end
		laser -= dt
		turret.laser = laser
		if laser <= 0 then
			fireTurret(drone, current, eye + turret.look.LookVector * 9)
			turret.laser = nil
			drone.victim = nil
			turret.cooldown = data.cooldown
		end
	elseif at and aimed and turret.cooldown <= 0 then
		turret.laser = data.aim
		drone.victim = onFrame
		Net.EnemyAim.FireAll({ Enemy = drone.id, Target = onFrame, Seconds = data.aim })
	end
end

local function record(drone: Drone, now: number)
	table.insert(drone.history, { t = now, cframe = drone.cframe, head = drone.headCFrame })
	while #drone.history > 0 and drone.history[1].t < now - HISTORY_SECONDS do
		table.remove(drone.history, 1)
	end
end

local applyQueued: () -> ()

local function step(dt: number)
	applyQueued()
	local now = time()
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, drone in drones do
		local current = drone.encounter
		drone.think -= dt
		local turret = drone.turret
		if drone.think <= 0 and drone.state ~= "Charge" then
			drone.think = THINK_PERIOD
			if turret then
				thinkTurret(drone, turret, current)
			else
				think(drone, current)
			end
		end
		if turret then
			moveTurret(drone, turret, dt, current)
		else
			moveDrone(drone, dt, current)
			drone.headCFrame = drone.cframe
		end
		if drones[drone.id] then
			record(drone, now)
			for i, part in drone.parts do
				table.insert(parts, part)
				table.insert(cframes, (if drone.head[i] then drone.headCFrame else drone.cframe) * drone.offsets[i])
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

-- Development: changes the running encounter's threat (MissionService.startNow).
function EnemyService.setThreat(threat: number, damage: number)
	local current = encounter
	if current then
		current.threat = threat
		current.damage = damage
	end
end

-- Takes an encounter's enemies away, without a blast.
function EnemyService.dismiss(which: Encounter)
	for id, drone in drones do
		if drone.encounter == which then
			drone.model:Destroy()
			drones[id] = nil
		end
	end
end

-- Removes the mission's enemies and ends its encounter.
function EnemyService.clear()
	local ended = encounter
	encounter = nil
	PlasmaService.clear()
	if ended then
		EnemyService.dismiss(ended)
	end
end

local function countOf(which: Encounter?): number
	local found = 0
	for _, drone in drones do
		if drone.encounter == which then
			found += 1
		end
	end
	return found
end

-- Every living enemy and where it is (AbilityService's locks).
function EnemyService.positions(): { [number]: Vector3 }
	local found: { [number]: Vector3 } = {}
	for id, drone in drones do
		found[id] = drone.headCFrame.Position
	end
	return found
end

function EnemyService.positionOf(id: number): Vector3?
	local drone = drones[id]
	return if drone then drone.headCFrame.Position else nil
end

-- The middle of every drone, for what bursts beside them (RocketService).
function EnemyService.drones(): { Vector3 }
	local found: { Vector3 } = {}
	for _, drone in drones do
		if drone.turret == nil then
			table.insert(found, drone.cframe.Position)
		end
	end
	return found
end

-- Throws an enemy `distance` studs along the unit `direction` and breaks off its shot.
function EnemyService.repel(id: number, direction: Vector3, distance: number, seconds: number)
	local drone = drones[id]
	if drone == nil or drone.turret then -- a turret is bolted down
		return
	end
	drone.shove = direction * distance
	drone.shoveTime = seconds
	drone.shoveLeft = seconds
	if drone.state == "Charge" then
		Net.EnemyCharge.FireAll({ Enemy = drone.id, Seconds = 0 })
	end
	drone.state = "Circle"
	drone.victim = nil
	drone.cooldown = Enemies.DRONE.cooldown
end

-- The mission's, or those of `other`.
function EnemyService.alive(other: Encounter?): number
	return countOf(other or encounter)
end

-- Puts an enemy in the world with `health` (already scaled for the squad). Returns nil at the
-- MAX_ACTIVE cap or without an encounter.
local function spawn(
	path: string,
	at: CFrame,
	health: number,
	turret: Turret?,
	owner: Encounter?,
	patrol: Patrol?
): Drone?
	local template = asset(path)
	local mine = owner or encounter
	if mine == nil or template == nil or countOf(mine) >= Enemies.MAX_ACTIVE then
		return nil
	end
	repeat
		nextId = (nextId + 1) % ID_RANGE
	until drones[nextId] == nil
	local model = template:Clone()
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = model:FindFirstChild("Root") :: BasePart
	model.PrimaryPart = root
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local head: { boolean } = {}
	local boxes: { Box } = {}
	for _, item in model:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		local onHead = turret ~= nil and (item.Name == HEAD_BOX or (item.Parent :: Instance).Name == "Head")
		local offset: CFrame = root.CFrame:ToObjectSpace(item.CFrame)
		offset = if onHead then TURRET_HEAD:ToObjectSpace(offset) else offset
		table.insert(parts, item)
		table.insert(offsets, offset)
		table.insert(head, onHead)
		if (item.Parent :: Instance).Name == "Hitbox" then
			item:SetAttribute(EnemyService.ID_ATTRIBUTE, nextId)
			CollectionService:AddTag(item, AIM_TARGET)
			local share = if onHead then Enemies.TURRET.headShare else 1
			table.insert(boxes, { offset = offset, half = item.Size / 2, share = share, head = onHead })
		end
	end
	model:PivotTo(at)
	model.Name = `Enemy{nextId}`
	model:SetAttribute(EnemyService.HEALTH_ATTRIBUTE, 1)
	model:SetAttribute(EnemyService.KIND_ATTRIBUTE, if turret then "Turret" else "Drone")
	model.Parent = holder()
	local drone: Drone = {
		id = nextId,
		encounter = mine,
		patrol = patrol,
		turret = turret,
		boxes = boxes,
		head = head,
		headCFrame = if turret then at * TURRET_HEAD else at,
		model = model,
		parts = parts,
		offsets = offsets,
		health = health,
		maxHealth = health,
		cframe = at,
		state = "Approach",
		target = nil,
		victim = nil,
		chargeLeft = 0,
		cooldown = random:NextNumber(0, Enemies.DRONE.cooldown),
		onRelay = false,
		height = Enemies.DRONE.hover + random:NextNumber(0, Enemies.DRONE.climb),
		think = random:NextNumber(0, THINK_PERIOD),
		seenSince = {},
		relayBias = random:NextNumber(),
		orbitAngle = random:NextNumber(0, math.pi * 2),
		floor = groundBelow(at.Position),
		history = {},
		shove = Vector3.zero,
		shoveTime = 0,
		shoveLeft = 0,
	}
	drones[nextId] = drone
	return drone
end

-- A drone at `at`, of the mission or of `owner`. Returns its id, or nil if it could not come.
function EnemyService.spawnDrone(at: Vector3, health: number, owner: Encounter?, patrol: Patrol?): number?
	local drone = spawn(DRONE_ASSET, CFrame.new(at), health, nil, owner, patrol)
	return if drone then drone.id else nil
end

-- A turret that falls from the sky and stands at `at`, facing the Relay. The same.
function EnemyService.spawnTurret(at: Vector3, health: number, owner: Encounter?, patrol: Patrol?): number?
	local data = Enemies.TURRET
	local mine = owner or encounter
	local relay = mine and mine.relay
	local flat = if relay then (relay.Position - at) * Vector3.new(1, 0, 1) else Vector3.zAxis
	local ground = CFrame.lookAlong(at, if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis)
	local drone = spawn(TURRET_ASSET, ground + Vector3.new(0, data.dropHeight, 0), health, {
		ground = ground,
		landsAt = time() + data.dropTime,
		look = ground.Rotation,
		aim = "Wait",
		laser = nil,
		cooldown = random:NextNumber(0.5, 1.5),
	}, owner, patrol)
	return if drone then drone.id else nil
end

local function boxCFrame(box: Box, body: CFrame, head: CFrame): CFrame
	return (if box.head then head else body) * box.offset
end

-- What combat asks about enemies (CombatService.EnemyTargets).
local function rewind(
	id: number,
	shotTime: number,
	seen: Vector3,
	maxRewind: number
): ({ CombatService.EnemyBox }?, number)
	local drone = drones[id]
	if drone == nil then
		return nil, math.huge
	end
	local samples = drone.history
	local best: Sample = { t = 0, cframe = drone.cframe, head = drone.headCFrame }
	local bestDistance = math.huge
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		if b.t >= shotTime - maxRewind and a.t <= shotTime + 1 / 60 then
			local pa, pb = a.cframe.Position, b.cframe.Position
			local t, distance = Hitscan.closestOnSegment(pa.X, pa.Y, pa.Z, pb.X, pb.Y, pb.Z, seen.X, seen.Y, seen.Z)
			if distance < bestDistance then
				best = { t = a.t, cframe = a.cframe:Lerp(b.cframe, t), head = a.head:Lerp(b.head, t) }
				bestDistance = distance
			end
		end
	end
	if bestDistance == math.huge then
		bestDistance = (drone.cframe.Position - seen).Magnitude
	end
	local boxes: { CombatService.EnemyBox } = {}
	for index, box in drone.boxes do
		boxes[index] = { cframe = boxCFrame(box, best.cframe, best.head), half = box.half, share = box.share }
	end
	return boxes, bestDistance
end

local function cast(origin: Vector3, direction: Vector3, length: number): (number?, number)
	local bestId: number?, bestDistance = nil, math.huge
	for id, drone in drones do
		for _, box in drone.boxes do
			local at, half = boxCFrame(box, drone.cframe, drone.headCFrame), box.half
			local o = at:PointToObjectSpace(origin)
			local d = at:VectorToObjectSpace(direction)
			local distance = Hitscan.rayBox(o.X, o.Y, o.Z, d.X, d.Y, d.Z, half.X, half.Y, half.Z)
			if distance and distance <= length and distance < bestDistance then
				bestId, bestDistance = id, distance
			end
		end
	end
	return bestId, bestDistance
end

local function near(center: Vector3, radius: number): { { id: number, point: Vector3, distance: number } }
	local found: { { id: number, point: Vector3, distance: number } } = {}
	for id, drone in drones do
		-- Once for each enemy, by its nearest box.
		local nearest: { id: number, point: Vector3, distance: number }? = nil
		for _, box in drone.boxes do
			local at, half = boxCFrame(box, drone.cframe, drone.headCFrame), box.half
			local p = at:PointToObjectSpace(center)
			local x, y, z, distance = Blast.closestOnBox(p.X, p.Y, p.Z, half.X, half.Y, half.Z)
			if distance <= radius and (nearest == nil or distance < nearest.distance) then
				nearest = { id = id, point = at:PointToWorldSpace(Vector3.new(x, y, z)), distance = distance }
			end
		end
		if nearest then
			table.insert(found, nearest)
		end
	end
	return found
end

local function damage(id: number, amount: number, by: Instance, at: Vector3, weak: boolean)
	table.insert(queued, { id = id, amount = amount, by = by, at = at, weak = weak })
end

local function applyDamage(id: number, amount: number, by: Instance, at: Vector3, weak: boolean)
	local drone = drones[id]
	if drone == nil or amount <= 0 then
		return
	end
	local current = drone.encounter
	current.onDamaged(by, math.min(amount, drone.health))
	drone.health -= amount
	drone.model:SetAttribute(EnemyService.HEALTH_ATTRIBUTE, math.max(drone.health / drone.maxHealth, 0))
	local killed = drone.health <= 0
	Net.EnemyHit.FireAll({
		Shooter = by,
		Enemy = id,
		Damage = math.min(math.floor(amount + 0.5), 65535),
		At = at,
		Killed = killed,
		Weak = weak,
	})
	if killed then
		current.onKill(by, drone.headCFrame.Position)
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
		applyDamage(hit.id, hit.amount, hit.by, hit.at, hit.weak)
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
			if drone.victim == player then
				drone.victim = nil
				drone.state = "Circle"
			end
		end
	end)
end

return EnemyService
