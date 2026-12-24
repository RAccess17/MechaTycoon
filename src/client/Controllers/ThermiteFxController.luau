--!strict
-- What burning thermite looks and sounds like (ThermiteService decides whom it hurts): molten pools where a
-- Mortar's shells landed, with a rim that says whose they are, and embers off the Frames it is on. Its own
-- pilot is told by a line and the silhouette. Local parts only, the same few for each fire.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShieldFxController = require(script.Parent.ShieldFxController)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)
local Stains = require(script.Parent.Parent.Stains)
local Teams = require(ReplicatedStorage.Shared.Teams)

type Pilot = Pilots.Pilot

local ThermiteFxController = {}

local player = Players.LocalPlayer

local BURNING = "Burning" -- on the pilot (ThermiteService)
local CRUST = Color3.fromHex("1E2124")
-- Deep ones: Neon draws them much brighter. From the middle out.
local MOLTEN = { Color3.fromHex("E8641E"), Color3.fromHex("B8400F"), Color3.fromHex("7A240A") }
local RIM_OWN = Color3.fromHex("FF8A3D")
local RIM_RIVAL = Color3.fromHex("E5484D")
local RIM_SIDES = 16
local PUDDLES = 14
local EMBERS = 7 -- of a pool, and of a burning Frame
local EMBER_TIME = 0.9 -- seconds each rises
local EMBER_RISE = 7 -- studs
local SPREAD = 0.3 -- seconds it takes to spread
local FADE = 0.8 -- the last of its life
local BODY = 5 -- studs around a Frame's chest its embers leave from
local LIFT = 0.12 -- studs off the ground
-- What sticks to a Frame: how many, how wide at most, and where. The own pilot's are on the arms and the weapon
-- they see, and on the screen (Components/ThermiteGlass).
local BODY_STAINS, BODY_WIDTH, BODY_PARTS = 22, 3.2, { "Chassis", "ArmL", "ArmR", "Legs" }
local VIEW_STAINS, VIEW_WIDTH, VIEW_PARTS = 9, 1, { "ArmL", "ArmR", "Weapon" }

type Ember = { part: Part, from: Vector3, phase: number }
type Puddle = { part: Part, size: number }
type Pool = { at: Vector3, born: number, life: number, puddles: { Puddle }, embers: { Ember }, all: { Part } }

local pools: { Pool } = {}
type Afire = { embers: { Ember }, stains: { Stains.Set }, coolingAt: number? }
local afire: { [Pilot]: Afire } = {}
local random = Random.new()

local function piece(shape: Enum.PartType, material: Enum.Material, color: Color3): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Parent = Workspace
	return part
end

local function embers(reach: number, height: number): { Ember }
	local list: { Ember } = {}
	for index = 1, EMBERS do
		local way, out = random:NextNumber(0, 2 * math.pi), reach * math.sqrt(random:NextNumber())
		table.insert(list, {
			part = piece(Enum.PartType.Block, Enum.Material.Neon, MOLTEN[index % #MOLTEN + 1]),
			from = Vector3.new(math.cos(way) * out, random:NextNumber(-height, height), math.sin(way) * out),
			phase = index / EMBERS,
		})
	end
	return list
end

-- They rise from around `at`, shrinking. `strength`: 0 to 1.
local function rise(list: { Ember }, at: Vector3, now: number, strength: number)
	for _, ember in list do
		local t = (now / EMBER_TIME + ember.phase) % 1
		ember.part.Size = Vector3.one * math.max(0.6 * (1 - t) * strength, 0.05)
		ember.part.CFrame = CFrame.new(at + ember.from + Vector3.new(0, EMBER_RISE * t, 0))
			* CFrame.Angles(t * 5, ember.phase * 6, t * 3)
	end
end

local function put(out: { Ember })
	for _, ember in out do
		ember.part:Destroy()
	end
end

local function flat(part: Part, at: Vector3, size: number, thick: number)
	part.Size = Vector3.new(thick, size, size)
	part.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
end

local function onLit(value: { Owner: Pilot, At: Vector3, Radius: number, Life: number })
	local at, radius = value.At + Vector3.new(0, LIFT, 0), value.Radius
	local friendly = value.Owner == player or Teams.allies(value.Owner, player)
	local pool: Pool = {
		at = at,
		born = os.clock(),
		life = value.Life,
		puddles = {},
		embers = embers(radius * 0.8, 0),
		all = {},
	}
	local function puddle(where: Vector3, size: number, color: Color3, material: Enum.Material)
		local part = piece(Enum.PartType.Cylinder, material, color)
		flat(part, where, size, 0.1)
		table.insert(pool.puddles, { part = part, size = size })
	end
	puddle(at, radius * 2, CRUST, Enum.Material.Basalt)
	for index = 1, PUDDLES do
		-- Evenly over the pool, the hottest in the middle.
		local out, way = math.sqrt((index - 0.5) / PUDDLES), index * 2.4
		local size = radius * (1.25 - 0.55 * out) * random:NextNumber(0.8, 1.1)
		local reach = math.min(out * radius, radius - size / 2)
		local where = at + Vector3.new(math.cos(way) * reach, 0.02 * (PUDDLES - index + 1), math.sin(way) * reach)
		puddle(where, size, MOLTEN[math.min(math.ceil(out * #MOLTEN), #MOLTEN)], Enum.Material.Neon)
	end
	local side = 2 * radius * math.tan(math.pi / RIM_SIDES)
	for index = 1, RIM_SIDES do
		local rim = piece(Enum.PartType.Block, Enum.Material.Neon, if friendly then RIM_OWN else RIM_RIVAL)
		rim.Size = Vector3.new(side, 0.2, 0.4)
		rim.CFrame = CFrame.new(at) * CFrame.Angles(0, 2 * math.pi * index / RIM_SIDES, 0) * CFrame.new(0, 0, -radius)
		table.insert(pool.all, rim)
	end
	SoundController.loop(Sounds.THERMITE, pool.puddles[1].part, Sounds.NEAR)
	table.insert(pools, pool)
end

local function clear(pool: Pool)
	put(pool.embers)
	for _, puddle in pool.puddles do
		puddle.part:Destroy()
	end
	for _, part in pool.all do
		part:Destroy()
	end
end

local function stepPools(now: number)
	for index = #pools, 1, -1 do
		local pool = pools[index]
		local age = now - pool.born
		local left = pool.life - age
		if left <= 0 then
			clear(pool)
			table.remove(pools, index)
			continue
		end
		local strength = math.min(left / FADE, 1)
		rise(pool.embers, pool.at, now, strength)
		-- Only while it changes: a pool that burns costs its embers.
		if age < SPREAD * 2 then
			local grown = math.min(age / SPREAD, 1)
			for _, puddle in pool.puddles do
				puddle.part.Size = Vector3.new(0.1, puddle.size * grown, puddle.size * grown)
			end
		end
		if strength < 1 or age < SPREAD * 2 then
			for _, puddle in pool.puddles do
				-- Solid while it burns: clear ones would be drawn in the wrong order.
				puddle.part.Transparency = 1 - strength
			end
			for _, part in pool.all do
				part.Transparency = 1 - strength
			end
		end
	end
end

local function extinguish(pilot: Pilot, entry: Afire)
	put(entry.embers)
	for _, set in entry.stains do
		Stains.clear(set)
	end
	afire[pilot] = nil
	if pilot == player then
		CombatFeedback.burn(nil)
	end
end

local function ignite(pilot: Pilot, model: Model, now: number): Afire
	local own = pilot == player
	local stains: { Stains.Set } = {}
	if own then
		-- Some on each, so neither the arms nor the weapon is left clean.
		local camera = Workspace.CurrentCamera
		for _, name in VIEW_PARTS do
			table.insert(stains, Stains.new(model, VIEW_STAINS, VIEW_WIDTH, camera, { name }))
		end
		CombatFeedback.addLine("ALERTA", "TERMITA EN EL ARMAZÓN", true)
		CombatFeedback.burn({ at = now, cooledAt = nil })
	else
		table.insert(stains, Stains.new(model, BODY_STAINS, BODY_WIDTH, nil, BODY_PARTS))
	end
	-- From inside, embers around the eye would only be in the way.
	local entry: Afire = { embers = if own then {} else embers(BODY, BODY), stains = stains, coolingAt = nil }
	afire[pilot] = entry
	return entry
end

local function stepFrames(now: number)
	local standing: { [Pilot]: boolean } = {}
	for _, pilot in Pilots.all() do
		local frame = Frames.of(pilot)
		local root = frame and frame.PrimaryPart
		-- The own Frame is hidden from its pilot: they see its copy (ViewmodelController).
		local model: Instance? = if pilot == player then Workspace.CurrentCamera:FindFirstChild("Viewmodel") else frame
		if root == nil or not (model and model:IsA("Model")) or pilot:GetAttribute(Destruction.DOWN) == true then
			continue
		end
		local burns = pilot:GetAttribute(BURNING) == true
		local entry = afire[pilot]
		local set = entry and entry.stains[1]
		if entry and set and set.model ~= model then
			extinguish(pilot, entry) -- a new copy of the arms
			entry = nil
		end
		if entry == nil and not burns then
			continue
		end
		local lit = entry or ignite(pilot, model, now)
		standing[pilot] = true
		if burns and lit.coolingAt then
			lit.coolingAt = nil
		elseif not burns and lit.coolingAt == nil then
			lit.coolingAt = now
		end
		local cooling = lit.coolingAt
		local shown = CombatFeedback.burn()
		if pilot == player and shown and shown.cooledAt ~= cooling then
			CombatFeedback.burn({ at = shown.at, cooledAt = cooling })
		end
		local heat = if cooling then 1 - (now - cooling) / GameFeel.THERMITE_COOL else 1
		if heat <= 0 then
			extinguish(pilot, lit)
			continue
		end
		rise(lit.embers, Frames.chest(root), now, heat)
		for _, each in lit.stains do
			Stains.step(each, now, heat)
		end
	end
	for pilot, entry in afire do
		if not standing[pilot] then
			extinguish(pilot, entry)
		end
	end
end

local function update()
	local now = os.clock()
	stepPools(now)
	stepFrames(now)
end

local function onBurned(value: { Shooter: Pilot, Victim: Pilot, At: Vector3 })
	ShieldFxController.strike(value.Victim, value.At)
	if value.Victim == player then
		CombatFeedback.markZone("Legs")
	elseif value.Shooter == player then
		CombatFeedback.confirmHit(false)
	end
end

function ThermiteFxController.Init() end

function ThermiteFxController.Start()
	Net.ThermiteLit.On(onLit)
	Net.Burned.On(onBurned)
	RunService:BindToRenderStep(
		"ThermiteFx",
		Enum.RenderPriority.Camera.Value + 4,
		FrameBudget.wrap("ThermiteFx", update)
	)
end

return ThermiteFxController
