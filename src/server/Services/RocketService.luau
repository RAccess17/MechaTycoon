--!strict
-- Server-simulated projectiles (docs/combate-controles.md, "Proyectiles"): the Rocket Launcher's and
-- the Shoulder parts'. The simulation fires the shot on the same frame as the client; CombatService
-- hands weapon shots here and AbilityService the Shoulder's. Each one flies from the cockpit point
-- along its aim, or curves toward the target it was locked on, checked every simulation step
-- against the world and the Frames as they are now. Where it meets one, CombatService decides the
-- blast. A Repulsor's wave turns it back as its user's own (setDeflector).
-- Clients only draw: launches, deflections and explosions come from here.
-- No Instances: a rocket is a few numbers, so a full arena costs raycasts, not physics.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local Blast = require(ReplicatedStorage.Shared.Logic.Blast)
local CombatService = require(script.Parent.CombatService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local EnemyService = require(script.Parent.EnemyService)
local Fairness = require(ReplicatedStorage.Shared.Logic.Fairness)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local ModuleData = require(ReplicatedStorage.Shared.Data.Modules)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local RocketPath = require(ReplicatedStorage.Shared.Logic.RocketPath)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)
local ThermiteService = require(script.Parent.ThermiteService)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

type Pilot = Pilots.Pilot

local RocketService = {}

-- A wall hit explodes this far in front of the surface, so the blast's line of sight starts
-- in the open. A Frame hit explodes on the hitbox itself: a direct hit deals full damage.
local SURFACE_BACKOFF = 0.5
-- A bot notices a projectile this long before it arrives, if it will pass this close (studs).
local INCOMING_TIME = 0.35
local INCOMING_WIDTH = 12

export type Source = "Weapon" | "Shoulder"
export type Target = { player: Pilot?, enemy: number? }

type Rocket = {
	-- Its name on every client: who launched it, from what, and which one.
	shooter: Pilot,
	source: Source,
	shot: number,
	index: number,
	owner: Pilot, -- whose it is now: the damage is theirs
	projectile: Weapons.Projectile,
	target: Target?,
	limit: number, -- radians per second it may turn (Logic/Ability.arcLimit)
	position: Vector3,
	line: Vector3, -- where it would be if it did not weave (Weapons.Wander); its position without
	direction: Vector3, -- of that line
	straight: boolean, -- turned back by a Repulsor, it no longer weaves
	left: number, -- studs of flight left
	power: number, -- times its damage: its pilot's Modules as it left
	velocity: Vector3?, -- a lobbed shell's (Weapons.Arc); its direction follows it
}

-- Who turns back a projectile of `owner` at `position`, and which way.
export type Deflector = (owner: Pilot, position: Vector3) -> (Pilot?, Vector3?)
local deflector: Deflector? = nil

local rockets: { Rocket } = {}
-- Launched during the simulation step; announced after it (remotes cannot fire inside it).
local announce: { Rocket } = {}
local steppedAt: number? = nil

-- Where a rocket's target is now, or nil once there is nothing left to follow.
local function targetPoint(target: Target): Vector3?
	if target.enemy then
		return EnemyService.positionOf(target.enemy)
	end
	local player = target.player
	if player == nil or player:GetAttribute(Destruction.DOWN) == true then
		return nil
	end
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	-- One that camouflages itself on the way is lost.
	return if root and not FrameSimulation.cloaked(root) then Frames.chest(root) else nil
end

function RocketService.launch(
	player: Pilot,
	source: Source,
	shot: number,
	index: number,
	origin: Vector3,
	direction: Vector3,
	projectile: Weapons.Projectile,
	target: Target?,
	velocity: Vector3? -- of a lobbed shell
)
	if math.abs(direction.Magnitude - 1) > 0.01 then
		return
	end
	local entry: Rocket = {
		shooter = player,
		source = source,
		shot = shot,
		index = index,
		owner = player,
		projectile = projectile,
		target = target,
		limit = 0,
		position = origin,
		line = origin,
		straight = false,
		direction = direction,
		left = projectile.range,
		power = CombatService.shareOf(player, source == "Weapon"),
		velocity = velocity,
	}
	local turn, point = projectile.turn, target and targetPoint(target)
	if turn and point then
		local d = point - origin
		local off = Ability.angleOff(direction.X, direction.Y, direction.Z, d.X, d.Y, d.Z)
		entry.limit = Ability.arcLimit(off, d.Magnitude, projectile.rocket.speed, turn, projectile.turnMax or turn)
	end
	table.insert(rockets, entry)
	table.insert(announce, entry)
end

local function onWeaponShot(player: Pilot, shot: number, origin: Vector3, direction: Vector3, weaponId: string)
	local weapon = Weapons[weaponId]
	local rocket = weapon and weapon.rocket
	if weapon and rocket then
		local projectile: Weapons.Projectile =
			{ damage = weapon.damage, range = weapon.maxRange, turn = nil, rocket = rocket }
		RocketService.launch(player, "Weapon", shot, 1, origin, direction, projectile, nil)
	end
end

-- The charges a Shoulder projectile scatters with the Module Ojiva múltiple.
type Charge = { owner: Pilot, at: Vector3, damage: number, own: number, wait: number }
local charges: { Charge } = {}

local function scatter(rocket: Rocket, at: Vector3, damage: number)
	local frame = Frames.of(rocket.owner)
	local root = frame and frame.PrimaryPart
	local count = if root and rocket.source == "Shoulder" then FrameSimulation.systemOf(root).warhead else 0
	local data = ModuleData.WARHEAD
	local total = data.count * count
	local sight = ShotGroups.params(ShotGroups.SIGHT)
	for index = 1, total do
		local angle = 2 * math.pi * index / total
		local way = Vector3.new(math.cos(angle), 0.2, math.sin(angle)) * data.spread
		local wall = Workspace:Raycast(at, way, sight)
		table.insert(charges, {
			owner = rocket.owner,
			at = if wall then at + way.Unit * math.max(wall.Distance - SURFACE_BACKOFF, 0) else at + way,
			damage = damage * data.share,
			own = rocket.projectile.rocket.self,
			wait = data.delay + 0.05 * (index % data.count),
		})
	end
end

local function stepCharges(dt: number)
	local data = ModuleData.WARHEAD
	for index = #charges, 1, -1 do
		local charge = charges[index]
		charge.wait -= dt
		if charge.wait <= 0 then
			table.remove(charges, index)
			if charge.owner.Parent then
				CombatService.blast(charge.owner, charge.at, charge.damage, data, charge.own)
				Net.EnemyExploded.FireAll({ At = charge.at, Radius = data.radius })
			end
		end
	end
end

-- `met`: the Frame it hit itself, if any.
local function explode(rocket: Rocket, at: Vector3, met: Pilot?)
	local shape = rocket.projectile.rocket
	-- One turned back has flown enough to be armed, whatever its new range says.
	local flown = if rocket.straight then math.huge else rocket.projectile.range - rocket.left
	local damage = rocket.projectile.damage * rocket.power * Blast.armed(shape.arm, flown)
	local struck = CombatService.blast(rocket.owner, at, damage, shape, shape.self)
	if struck and rocket.source == "Weapon" then
		CombatService.countHit(rocket.owner)
	end
	scatter(rocket, at, damage)
	local pool = rocket.projectile.pool
	if pool then
		if met then
			ThermiteService.ignite(rocket.owner, met, pool, rocket.power, shape.self)
		end
		ThermiteService.light(rocket.owner, at, pool, rocket.power, shape.self)
	end
	if rocket.shooter.Parent then
		Net.RocketExploded.FireAll({
			Shooter = rocket.shooter,
			Source = rocket.source,
			Shot = rocket.shot,
			Index = rocket.index,
			At = at,
			Radius = shape.radius,
		})
	end
end

local function steer(rocket: Rocket, dt: number)
	local target = rocket.target
	if target == nil or rocket.projectile.turn == nil then
		return
	end
	local point = targetPoint(target)
	local toward = point and point - rocket.position
	if toward == nil or toward.Magnitude < 1e-3 then
		rocket.target = nil -- flies on straight
		return
	end
	local frame = target.player and Frames.of(target.player)
	if frame and frame.PrimaryPart and FrameSimulation.dashing(frame.PrimaryPart) then
		rocket.limit = Ability.shaken(rocket.limit, toward.Magnitude, rocket.projectile)
	end
	local d, want = rocket.direction, toward.Unit
	local off = Ability.angleOff(d.X, d.Y, d.Z, want.X, want.Y, want.Z)
	local turn = Ability.arcTurn(off, toward.Magnitude, rocket.projectile.rocket.speed, rocket.limit)
	rocket.direction = Vector3.new(Fairness.steer(d.X, d.Y, d.Z, want.X, want.Y, want.Z, turn * dt))
end

local function deflect(rocket: Rocket)
	if deflector == nil then
		return
	end
	local by, direction = deflector(rocket.owner, rocket.position)
	if by == nil or direction == nil then
		return
	end
	rocket.owner = by
	rocket.direction = direction
	rocket.velocity = nil
	rocket.target = nil
	rocket.straight, rocket.line = true, rocket.position
	rocket.left = rocket.projectile.range
	if rocket.shooter.Parent then
		Net.RocketDeflected.FireAll({
			Shooter = rocket.shooter,
			Source = rocket.source,
			Shot = rocket.shot,
			Index = rocket.index,
			Owner = by,
			Origin = rocket.position,
			Direction = direction,
		})
	end
end

-- Where a rocket that weaves is, `flown` studs along its line.
local function woven(rocket: Rocket, flown: number, wander: Weapons.Wander): Vector3
	local right, up = RocketPath.weave(RocketPath.seed(rocket.shot, rocket.index), flown, wander)
	local frame = CFrame.lookAlong(rocket.line, rocket.direction)
	return frame * Vector3.new(right, up, 0)
end

-- Moves a rocket for `dt` seconds. Returns where it explodes, if it does, and the Frame it met: not one behind
-- its energy shield.
local function fly(rocket: Rocket, dt: number, sight: RaycastParams): (Vector3?, Pilot?)
	deflect(rocket)
	steer(rocket, dt)
	local from, direction = rocket.position, rocket.direction
	local arc, velocity = rocket.projectile.arc, rocket.velocity
	local speed = RocketPath.speed(rocket.projectile, rocket.projectile.range - rocket.left)
	local length = math.min(speed * dt, rocket.left)
	if arc and velocity then
		local step = velocity * dt - Vector3.new(0, arc.gravity * dt * dt / 2, 0)
		rocket.velocity = velocity - Vector3.new(0, arc.gravity * dt, 0)
		length = math.min(step.Magnitude, rocket.left)
		direction = if step.Magnitude > 1e-6 then step.Unit else direction
		rocket.direction = direction
	end
	local ahead = length -- along its line
	local wander = rocket.projectile.wander
	if wander and not rocket.straight then
		local flown = rocket.projectile.range - rocket.left + length
		rocket.line += rocket.direction * length
		local step = woven(rocket, flown, wander) - from
		length = step.Magnitude
		direction = if length > 1e-6 then step.Unit else direction
	end
	if length > 0 then
		local world = Workspace:Raycast(from, direction * length, sight)
		local worldDistance = if world then (world.Position - from).Magnitude else math.huge
		local victim, _, frameDistance, guarded = CombatService.castFrames(from, direction, length, rocket.owner)
		local enemy, enemyDistance = CombatService.castEnemies(from, direction, length)
		if enemy and enemyDistance <= worldDistance and (victim == nil or enemyDistance < frameDistance) then
			return from + direction * enemyDistance, nil
		elseif victim and frameDistance <= worldDistance then
			return from + direction * frameDistance, if guarded then nil else victim
		elseif world then
			return from + direction * math.max(0, worldDistance - SURFACE_BACKOFF), nil
		end
	end
	local fuse = rocket.projectile.fuse
	if fuse and length > 0 and rocket.owner:IsA("Player") then
		local way = direction * length
		local first = math.huge
		for _, at in EnemyService.drones() do
			local d = at - from
			first = math.min(first, RocketPath.passes(way.X, way.Y, way.Z, d.X, d.Y, d.Z, fuse) or math.huge)
		end
		if first < 1 then
			return from + way * first, nil
		end
	end
	rocket.position = from + direction * length
	rocket.left -= ahead
	-- Out of range: it bursts in the air.
	return if rocket.left <= 0 then rocket.position else nil, nil
end

-- Moves every rocket to where it is now and explodes those that met something on the way.
local function step()
	for _, rocket in announce do
		if rocket.shooter.Parent then
			local target = rocket.target
			Net.RocketLaunched.FireAll({
				Shooter = rocket.shooter,
				Source = rocket.source,
				Shot = rocket.shot,
				Index = rocket.index,
				Origin = rocket.position,
				-- A shell's is its velocity, not a unit: what its screens need to draw the arc.
				Direction = rocket.velocity or rocket.direction,
				Target = target and target.player,
				Enemy = target and target.enemy,
			})
		end
	end
	table.clear(announce)

	local now = time()
	local dt = now - (steppedAt or now)
	steppedAt = now
	stepCharges(dt)
	local sight = ShotGroups.params(ShotGroups.SIGHT)
	for i = #rockets, 1, -1 do
		local rocket = rockets[i]
		if rocket.owner.Parent == nil then
			table.remove(rockets, i)
			continue
		end
		local at, met = fly(rocket, dt, sight)
		if at then
			table.remove(rockets, i)
			explode(rocket, at, met)
		end
	end
end

-- Whether a rival's projectile will pass close to `at` within INCOMING_TIME seconds (a bot's brain).
function RocketService.incoming(pilot: Pilot, at: Vector3): boolean
	for _, rocket in rockets do
		if rocket.owner == pilot or Teams.allies(rocket.owner, pilot) then
			continue
		end
		local toward = at - rocket.position
		local along = toward:Dot(rocket.direction)
		if
			along > 0
			and along <= RocketPath.speed(rocket.projectile, rocket.projectile.range - rocket.left) * INCOMING_TIME
		then
			if (toward - rocket.direction * along).Magnitude <= INCOMING_WIDTH then
				return true
			end
		end
	end
	return false
end

function RocketService.setDeflector(new: Deflector)
	deflector = new
end

function RocketService.Init() end

function RocketService.Start()
	CombatService.setProjectileHandler(onWeaponShot)
	RunService.PostSimulation:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		for i = #rockets, 1, -1 do
			if rockets[i].owner == player then
				table.remove(rockets, i)
			end
		end
	end)
end

return RocketService
