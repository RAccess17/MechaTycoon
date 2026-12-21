--!strict
-- Server-simulated rockets (docs/combate-controles.md, "Proyectiles"). The simulation fires the
-- shot on the same frame as the client; CombatService hands rocket shots here. Each rocket flies
-- straight from the cockpit point along the shot's aim, checked every simulation step against
-- the world and the Frames as they are now. Where it meets one, CombatService decides the blast.
-- Clients only draw: the launch (RocketLaunched) and the explosion (RocketExploded) come from here.
-- No Instances: a rocket is a few numbers, so a full arena costs raycasts, not physics.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Blast = require(ReplicatedStorage.Shared.Logic.Blast)
local CombatService = require(script.Parent.CombatService)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local RocketService = {}

-- A wall hit explodes this far in front of the surface, so the blast's line of sight starts
-- in the open. A Frame hit explodes on the hitbox itself: a direct hit deals full damage.
local SURFACE_BACKOFF = 0.5

type Rocket = {
	shooter: Player,
	shot: number,
	weapon: string,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	lifetime: number,
	launched: number,
	position: Vector3,
}

local rockets: { Rocket } = {}
-- Launched during the simulation step; announced after it (remotes cannot fire inside it).
local announce: { Rocket } = {}

local function launch(player: Player, shot: number, origin: Vector3, direction: Vector3, weaponId: string)
	local weapon = Weapons[weaponId]
	local rocket = weapon and weapon.rocket
	if weapon == nil or rocket == nil or math.abs(direction.Magnitude - 1) > 0.01 then
		return
	end
	local entry = {
		shooter = player,
		shot = shot,
		weapon = weaponId,
		origin = origin,
		direction = direction,
		speed = rocket.speed,
		lifetime = Blast.lifetime(weapon, rocket),
		launched = time(),
		position = origin,
	}
	table.insert(rockets, entry)
	table.insert(announce, entry)
end

local function explode(rocket: Rocket, at: Vector3)
	CombatService.explode(rocket.shooter, at, rocket.weapon)
	Net.RocketExploded.FireAll({ Shooter = rocket.shooter, Shot = rocket.shot, At = at })
end

-- Moves every rocket to where it is now and explodes those that met something on the way.
local function step()
	for _, rocket in announce do
		if rocket.shooter.Parent then
			Net.RocketLaunched.FireAll({
				Shooter = rocket.shooter,
				Shot = rocket.shot,
				Origin = rocket.origin,
				Direction = rocket.direction,
			})
		end
	end
	table.clear(announce)

	local now = time()
	local sight = ShotGroups.params(ShotGroups.SIGHT)
	for i = #rockets, 1, -1 do
		local rocket = rockets[i]
		if rocket.shooter.Parent == nil then
			table.remove(rockets, i)
			continue
		end
		local age = math.min(now - rocket.launched, rocket.lifetime)
		local target = rocket.origin + rocket.direction * (rocket.speed * age)
		local length = (target - rocket.position).Magnitude
		if length > 0 then
			local from, direction = rocket.position, rocket.direction
			local world = Workspace:Raycast(from, direction * length, sight)
			local worldDistance = if world then (world.Position - from).Magnitude else math.huge
			local victim, _, frameDistance = CombatService.castFrames(from, direction, length, rocket.shooter)
			local enemy, enemyDistance = CombatService.castEnemies(from, direction, length)
			if enemy and enemyDistance <= worldDistance and (victim == nil or enemyDistance < frameDistance) then
				explode(rocket, from + direction * enemyDistance)
				table.remove(rockets, i)
				continue
			elseif victim and frameDistance <= worldDistance then
				explode(rocket, from + direction * frameDistance)
				table.remove(rockets, i)
				continue
			elseif world then
				explode(rocket, from + direction * math.max(0, worldDistance - SURFACE_BACKOFF))
				table.remove(rockets, i)
				continue
			end
		end
		rocket.position = target
		if age >= rocket.lifetime then
			-- Out of range: it bursts in the air.
			explode(rocket, target)
			table.remove(rockets, i)
		end
	end
end

function RocketService.Init() end

function RocketService.Start()
	CombatService.setProjectileHandler(launch)
	RunService.PostSimulation:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		for i = #rockets, 1, -1 do
			if rockets[i].shooter == player then
				table.remove(rockets, i)
			end
		end
	end)
end

return RocketService
