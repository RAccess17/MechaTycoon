--!strict
-- The drones' plasma bolts (docs/pve-pvp.md, "Enemigos"; RAccess17, 2026-12-23: shots that can be dodged
-- and turned back, in place of the dives). Each one flies straight and slow enough to see coming. It
-- strikes the first player's Frame, wall or Relay it meets, checked every simulation step against
-- where they are now. A Repulsor's wave turns it back as its pilot's own, toward where they look:
-- then it hurts enemies instead, and enough to bring a drone down.
-- Clients only draw them (EnemyFxController). Like the rockets, a bolt is a few numbers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.CombatService)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)

type Pilot = Pilots.Pilot

local PlasmaService = {}

local ID_RANGE = 65536 -- ids travel as u16
local BACK = 6 -- studs behind the impact a hit is told from: its direction, for the pilot and the guard

export type Shot = {
	from: Vector3,
	direction: Vector3, -- unit
	damage: number, -- to a Frame
	relay: Instance?, -- the Relay's model
	onRelayHit: () -> (),
}

type Bolt = {
	id: number,
	owner: Pilot?, -- who turned it back
	at: Vector3,
	direction: Vector3,
	left: number, -- studs
	shot: Shot,
}

-- Who turns back a bolt at `position`, and which way.
export type Deflector = (position: Vector3) -> (Pilot?, Vector3?)
local deflector: Deflector? = nil

local bolts: { Bolt } = {}
local nextId = 0
local steppedAt: number? = nil

function PlasmaService.fire(shot: Shot)
	nextId = (nextId + 1) % ID_RANGE
	table.insert(bolts, {
		id = nextId,
		owner = nil,
		at = shot.from,
		direction = shot.direction,
		left = Enemies.PLASMA.range,
		shot = shot,
	})
	Net.PlasmaFired.FireAll({ Id = nextId, Owner = nil, At = shot.from, Direction = shot.direction })
end

-- The encounter is over.
function PlasmaService.clear()
	for _, bolt in bolts do
		Net.PlasmaEnded.FireAll({ Id = bolt.id, At = bolt.at })
	end
	table.clear(bolts)
end

function PlasmaService.setDeflector(new: Deflector)
	deflector = new
end

local function isPlayer(pilot: Pilot): boolean
	return pilot:IsA("Player")
end

local function deflect(bolt: Bolt)
	local turnBack = deflector
	if bolt.owner or turnBack == nil then
		return
	end
	local by, direction = turnBack(bolt.at)
	if by and direction then
		bolt.owner = by
		bolt.direction = direction
		bolt.left = Enemies.PLASMA.range
		Net.PlasmaFired.FireAll({ Id = bolt.id, Owner = by, At = bolt.at, Direction = direction })
	end
end

-- A drone's own: the first Frame of a player, wall or Relay on the way. Where it ended, if it did.
local function flyHostile(bolt: Bolt, length: number, sight: RaycastParams): Vector3?
	local world = Workspace:Raycast(bolt.at, bolt.direction * length, sight)
	local reach = if world then world.Distance else length
	local victim, _, distance = CombatService.castFrames(bolt.at, bolt.direction, reach, nil, isPlayer)
	if victim then
		local at = bolt.at + bolt.direction * distance
		local frame = Frames.of(victim)
		local root = frame and frame.PrimaryPart
		local dash = if root and FrameSimulation.dashing(root) then HitZones.DASH_DAMAGE_MULTIPLIER else 1
		CombatService.strike(victim, bolt.shot.damage * dash, at - bolt.direction * BACK)
		return at
	elseif world then
		local relay = bolt.shot.relay
		if relay and world.Instance:IsDescendantOf(relay) then
			bolt.shot.onRelayHit()
		end
		return world.Position
	end
	return nil
end

-- One turned back: it bursts on the first enemy, or on a wall.
local function flyReturned(bolt: Bolt, owner: Pilot, length: number, sight: RaycastParams): Vector3?
	local world = Workspace:Raycast(bolt.at, bolt.direction * length, sight)
	local reach = if world then world.Distance else length
	local victim, _, frameDistance = CombatService.castFrames(bolt.at, bolt.direction, reach, owner, Pilots.isBot)
	local enemy, enemyDistance = CombatService.castEnemies(bolt.at, bolt.direction, reach)
	local distance = math.min(if victim then frameDistance else math.huge, if enemy then enemyDistance else math.huge)
	if distance == math.huge then
		if world == nil then
			return nil
		end
		distance = math.max(world.Distance - 0.5, 0)
	end
	local at = bolt.at + bolt.direction * distance
	CombatService.blast(owner, at, Enemies.PLASMA.returned, Enemies.PLASMA.burst, 0)
	return at
end

local function step()
	local now = time()
	local dt = now - (steppedAt or now)
	steppedAt = now
	if #bolts == 0 then
		return
	end
	local sight = ShotGroups.params(ShotGroups.SIGHT)
	for index = #bolts, 1, -1 do
		local bolt = bolts[index]
		deflect(bolt)
		local owner = bolt.owner
		if owner and owner.Parent == nil then
			table.remove(bolts, index)
			continue
		end
		local length = math.min(Enemies.PLASMA.speed * dt, bolt.left)
		if length <= 0 and bolt.left > 0 then
			continue -- no time has passed
		end
		local ended = if owner then flyReturned(bolt, owner, length, sight) else flyHostile(bolt, length, sight)
		bolt.at += bolt.direction * length
		bolt.left -= length
		if ended or bolt.left <= 0 then
			-- A strike may have ended the mission, and cleared them all.
			local place = table.find(bolts, bolt)
			if place then
				table.remove(bolts, place)
				Net.PlasmaEnded.FireAll({ Id = bolt.id, At = ended or bolt.at })
			end
		end
	end
end

function PlasmaService.Init() end

function PlasmaService.Start()
	RunService.PostSimulation:Connect(step)
end

return PlasmaService
