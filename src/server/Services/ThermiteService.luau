--!strict
-- The thermite a Mortar leaves (docs/combate-controles.md, "Mortero"; numbers in Data/Weapons.Pool): pools that
-- burn on the ground and hurt whoever stands on them, and the fire a direct hit leaves on a Frame, which goes
-- with it for a while. Only the server decides: RocketService lights both, this hurts every TICK seconds,
-- and clients draw (ThermiteFxController). Pools and burns never add up on one Frame: it takes one of them.
-- The pilot carries BURNING while their Frame takes it, for every screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.CombatService)
local FrameBuilder = require(ReplicatedStorage.Shared.FrameBuilder)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)
local Thermite = require(ReplicatedStorage.Shared.Logic.Thermite)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

type Pilot = Pilots.Pilot

local ThermiteService = {}

ThermiteService.BURNING = "Burning"

local TICK = 0.5 -- seconds
local DROP = 30 -- studs down from the blast where the ground is looked for: it may have met a Frame's top
local GROUND = 0.6 -- of the ground's normal, up: it does not stay on anything steeper

-- `power`: times its damage, its pilot's Modules as it left. `own`: the share it does to its own pilot.
type Fire = { owner: Pilot, shape: Weapons.Pool, power: number, own: number, left: number }
type Pool = Fire & { at: Vector3 }

local pools: { Pool } = {}
local burns: { [Pilot]: Fire } = {}
local burning: { [Pilot]: true } = {}
local wait = TICK

-- Leaves a pool on the ground under `at`, if there is any.
function ThermiteService.light(owner: Pilot, at: Vector3, shape: Weapons.Pool, power: number, own: number)
	local ground =
		Workspace:Raycast(at + Vector3.new(0, 0.5, 0), Vector3.new(0, -DROP, 0), ShotGroups.params(ShotGroups.SIGHT))
	if ground == nil or ground.Normal.Y < GROUND then
		return
	end
	table.insert(pools, {
		owner = owner,
		shape = shape,
		power = power,
		own = own,
		left = shape.life,
		at = ground.Position,
	})
	Net.ThermiteLit.FireAll({ Owner = owner, At = ground.Position, Radius = shape.radius, Life = shape.life })
end

-- A direct hit: it goes on burning on `victim`, from the start again if it already did.
function ThermiteService.ignite(owner: Pilot, victim: Pilot, shape: Weapons.Pool, power: number, own: number)
	if not Teams.allies(owner, victim) then
		burns[victim] = { owner = owner, shape = shape, power = power, own = own, left = shape.burn }
	end
end

local function standsOn(root: BasePart, pool: Pool): boolean
	local feet = root.Position - Vector3.new(0, FrameBuilder.ROOT_HEIGHT, 0) - pool.at
	return Thermite.under(feet.X, feet.Y, feet.Z, pool.shape)
end

-- The fire on `pilot`, the one that hurts most, or nil. An ally's does nothing.
local function fireOn(pilot: Pilot, root: BasePart): Fire?
	local worst: Fire?, most = burns[pilot], 0
	if worst then
		most = worst.shape.damage * worst.power * (if worst.owner == pilot then worst.own else 1)
	end
	for _, pool in pools do
		local damage = pool.shape.damage * pool.power * (if pool.owner == pilot then pool.own else 1)
		if damage > most and not Teams.allies(pool.owner, pilot) and standsOn(root, pool) then
			worst, most = pool, damage
		end
	end
	return worst
end

-- Whether `pilot`'s Frame stands on a pool that hurts it (a bot's brain: it dashes out).
function ThermiteService.under(pilot: Pilot, root: BasePart): boolean
	for _, pool in pools do
		if not Teams.allies(pool.owner, pilot) and standsOn(root, pool) then
			return true
		end
	end
	return false
end

local function hurt()
	for _, pilot in Pilots.all() do
		local frame = Frames.of(pilot)
		local root = frame and frame.PrimaryPart
		local fire = if root and CombatService.standing(pilot) then fireOn(pilot, root) else nil
		if fire == nil or root == nil then
			burns[pilot] = nil
			if burning[pilot] then
				burning[pilot] = nil
				pilot:SetAttribute(ThermiteService.BURNING, nil)
			end
			continue
		end
		if not burning[pilot] then
			burning[pilot] = true
			pilot:SetAttribute(ThermiteService.BURNING, true)
		end
		local damage = fire.shape.damage * TICK * fire.power * (if fire.owner == pilot then fire.own else 1)
		CombatService.burn(fire.owner, pilot, damage, root.Position - Vector3.new(0, FrameBuilder.ROOT_HEIGHT - 2, 0))
	end
	-- Enemies on the ground, once each.
	local done: { [number]: true } = {}
	for _, pool in pools do
		CombatService.scorch(pool.owner, pool.at, pool.shape, pool.shape.damage * TICK * pool.power, done)
	end
end

local function step(dt: number)
	if #pools == 0 and next(burns) == nil and next(burning) == nil then
		wait = 0 -- the first one hurts at once
		return
	end
	for index = #pools, 1, -1 do
		local pool = pools[index]
		pool.left -= dt
		if pool.left <= 0 or pool.owner.Parent == nil then
			table.remove(pools, index)
		end
	end
	for pilot, fire in burns do
		fire.left -= dt
		if fire.left <= 0 or fire.owner.Parent == nil or pilot.Parent == nil then
			burns[pilot] = nil
		end
	end
	wait -= dt
	if wait <= 0 then
		wait += TICK
		hurt()
	end
end

function ThermiteService.Init() end

function ThermiteService.Start()
	RunService.PostSimulation:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		burns[player], burning[player] = nil, nil
	end)
end

return ThermiteService
