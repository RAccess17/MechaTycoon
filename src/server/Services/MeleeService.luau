--!strict
-- What a melee blow does (docs/combate-controles.md, "Cuerpo a cuerpo"; Data/Melee). The simulation says
-- when one lands (FrameSimulation, Logic/Melee); from there, all on the server: every rival Frame and
-- enemy close and ahead, with nothing solid between, takes the damage and goes back. An energy shield in
-- the way takes the damage and half the shove. Where they are now, with no rewind: the reach is wide
-- enough for what the attacker saw a moment ago.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.CombatService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local EnemyService = require(script.Parent.EnemyService)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Melee = require(ReplicatedStorage.Shared.Logic.Melee)
local MeleeData = require(ReplicatedStorage.Shared.Data.Melee)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)

type Pilot = Pilots.Pilot

local MeleeService = {}

-- Landed during the simulation step, handled after it.
local landed: { Pilot } = {}
local sight = ShotGroups.params(ShotGroups.SIGHT)

local function standing(pilot: Pilot): BasePart?
	if pilot:GetAttribute(Destruction.DOWN) == true then
		return nil
	end
	local frame = Frames.of(pilot)
	local root = frame and frame.PrimaryPart
	return if root and root:GetAttribute(FrameSimulation.Attr.Arriving) ~= true then root else nil
end

local function strike(pilot: Pilot)
	local root = standing(pilot)
	local blow = root and FrameSimulation.blowOf(root)
	if root == nil or blow == nil then
		return
	end
	local from = Frames.chest(root)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 1e-3 then look.Unit else -Vector3.zAxis
	local function reached(at: Vector3): boolean
		local d = at - from
		return Melee.reaches(look.X, look.Z, d.X, d.Y, d.Z) and Workspace:Raycast(from, d, sight) == nil
	end
	local function away(at: Vector3): Vector3
		local flat = (at - from) * Vector3.new(1, 0, 1)
		return if flat.Magnitude > 1e-3 then flat.Unit else look
	end
	for _, other in Pilots.all() do
		local rival = if other == pilot or Teams.allies(pilot, other) then nil else standing(other)
		if rival == nil or not reached(Frames.chest(rival)) then
			continue
		end
		local guarded = CombatService.melee(pilot, other, blow.damage)
		local push = blow.push * (if guarded then MeleeData.GUARDED_PUSH else 1)
		FrameSimulation.shove(rival, away(rival.Position), push, MeleeData.PUSH_TIME)
		Net.MeleeHit.FireAll({ Shooter = pilot, Victim = other, At = Frames.chest(rival) - away(rival.Position) * 5 })
	end
	for id, at in EnemyService.positions() do
		if reached(at) then
			CombatService.meleeEnemy(pilot, id, blow.damage, at)
			EnemyService.repel(id, away(at), blow.push, MeleeData.PUSH_TIME)
			Net.MeleeHit.FireAll({ Shooter = pilot, Victim = nil, At = at })
		end
	end
end

function MeleeService.Init() end

function MeleeService.Start()
	FrameSimulation.setMeleeListener(function(pilot: Pilot)
		table.insert(landed, pilot)
	end)
	RunService.PostSimulation:Connect(function()
		for _, pilot in landed do
			strike(pilot)
		end
		table.clear(landed)
	end)
end

return MeleeService
