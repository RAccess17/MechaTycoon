--!strict
-- Client side of instant weapons. The shot is fired by the simulation (Shots attribute on
-- the Root); this only draws it and reports what it hit, outside the simulation, as the
-- server authority docs ask for effects. If a correction undoes a predicted shot, its
-- report finds no shot on the server and is dropped there.
-- Other Frames' shots arrive from the server (ShotFx, the server's own ray) and get the
-- same tracer from their muzzle.
-- The zone an instant shot strikes is tinted for an instant as soon as this screen sees it
-- (docs/ui-ux.md, "Máscara de segmentación"; decided by RAccess17 on 2026-12-15): waiting for the
-- server delayed it by a round trip. It is only a look; a rejected shot showed a 0.15 s tint.
-- A confirmed hit (the server's Hit event) draws, for the shooter, a spark where it landed and
-- the hit marker on the reticle, plus the tint for rockets, whose zone only the server knows;
-- for the victim, the direction it came from (UI/State/CombatFeedback).
-- Rocket weapons are drawn by RocketController and never reported: the server flies them.
-- Phase 0 placeholders: the tracer and the spark. Recoil is drawn by MechaFx and the camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CockpitController = require(script.Parent.CockpitController)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local GuardFxController = require(script.Parent.GuardFxController)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local RocketController = require(script.Parent.RocketController)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)
local Teams = require(ReplicatedStorage.Shared.Teams)
local Weapon = require(ReplicatedStorage.Shared.Logic.Weapon)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

type Pilot = Pilots.Pilot

local WeaponController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer

local TRACER_COLOR = Color3.fromHex("FF8A3D")
local SPARK_COLOR = Color3.fromHex("D9A43A")
local WEAK_SPOT_COLOR = Color3.fromHex("FF8A3D")
local TRACER_TIME = 0.05
local SPARK_TIME = 0.12

-- The Frame model each zone tints: the chassis holds the cockpit, front and core.
local ZONE_MODEL: { [HitZones.Zone]: string } = {
	Cockpit = "Chassis",
	Front = "Chassis",
	Core = "Chassis",
	ArmR = "ArmR",
	ArmL = "ArmL",
	Legs = "Legs",
}
local TINT_COLOR = Color3.fromHex("FF8A3D")

local tint: (victim: Pilot, zone: HitZones.Zone, weakSpot: boolean, at: Vector3) -> ()

local lastShot: number? = nil
local lastRoot: BasePart? = nil

local function flash(cframe: CFrame, size: Vector3, color: Color3, seconds: number)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Parent = Workspace
	task.delay(seconds, part.Destroy, part)
end

local function tracer(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	flash(
		CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2),
		Vector3.new(0.12, 0.12, length),
		TRACER_COLOR,
		TRACER_TIME
	)
end

local muzzleOf = RocketController.muzzleOf

-- What a ray strikes on this screen: a Frame's pilot or an enemy's id, its zone and where.
type Strike = { target: Pilot?, enemy: number?, seen: Vector3, zone: HitZones.Zone, at: Vector3, guard: boolean }

local function strikeOf(result: RaycastResult): Strike?
	-- Hitboxes live in <Frame>/Chassis/Hitbox/<Zone> or <Zone>_<Suffix> (ArmR_Inferior).
	local hitbox = result.Instance
	local folder = hitbox.Parent
	local zone = HitZones.zoneOf(hitbox.Name)
	if folder == nil or folder.Name ~= "Hitbox" or zone == nil then
		return nil
	end
	local guard = hitbox.Name == GuardFxController.HITBOX
	-- An enemy (EnemyService): its hitbox names it.
	local enemyId = hitbox:GetAttribute("EnemyId")
	if type(enemyId) == "number" then
		local enemy = folder.Parent
		if enemy and enemy:IsA("Model") then
			local seen = enemy:GetPivot().Position
			return { target = nil, enemy = enemyId, seen = seen, zone = zone, at = result.Position, guard = guard }
		end
		return nil
	end
	for _, other in Pilots.all() do
		local frame = Frames.of(other)
		local root = frame and frame.PrimaryPart
		-- Friendly fire is off (Shared/Teams): an ally takes no damage, so no tint and no report.
		if other ~= player and frame and root and hitbox:IsDescendantOf(frame) and not Teams.allies(player, other) then
			return {
				target = other,
				enemy = nil,
				seen = root.Position,
				zone = zone,
				at = result.Position,
				guard = guard,
			}
		end
	end
	return nil
end

local function fireShot(character: Model, root: BasePart, shot: number)
	local weapon = Weapons[root:GetAttribute(Attr.Weapon) :: string]
	if weapon == nil then
		return
	end
	if weapon.rocket then
		-- Projectiles: the server judges the hit; this only draws the rocket.
		RocketController.predict(root, shot)
		return
	end
	local camera = Workspace.CurrentCamera
	local _, direction = FrameSimulation.shotRay(root, camera.CFrame, shot, Weapon.aimSpread(weapon))
	local origin = camera.CFrame.Position
	local muzzle = muzzleOf(character, origin)
	local params = ShotGroups.params(ShotGroups.SHOT, { character })
	-- One report for each one struck, whatever the pellets: the server works them out again.
	local struck: { [any]: Strike } = {}
	local count = weapon.pellets or 1
	local pellets: { CombatFeedback.Pellet } = {}
	for index = 1, count do
		local ray = if weapon.pellets
			then FrameSimulation.pelletRay(direction, shot, index, count, weapon.spread)
			else direction
		local result = Workspace:Raycast(origin, ray * weapon.maxRange, params)
		tracer(muzzle, if result then result.Position else origin + ray * weapon.maxRange)
		local strike = result and strikeOf(result)
		if weapon.pellets then
			local yaw, pitch = Weapon.pelletOffset(shot, index, count, weapon.spread)
			-- One an energy shield stopped did no harm: it counts as a miss.
			local hit = strike ~= nil and not strike.guard
			local weak = strike ~= nil and (strike.zone == "Cockpit" or strike.zone == "Core")
			table.insert(pellets, { x = -yaw, y = pitch, hit = hit, weakSpot = weak })
		end
		if strike then
			local key: any = strike.target or strike.enemy
			struck[key] = struck[key] or strike
		end
	end
	if #pellets > 0 then
		CombatFeedback.markPellets(pellets)
	end
	for _, strike in struck do
		local target = strike.target
		local integrity = target and target:GetAttribute("Integrity")
		if target and type(integrity) == "number" and integrity > 0 and not strike.guard then
			tint(target, strike.zone, strike.zone == "Cockpit" or strike.zone == "Core", strike.at)
		end
		Net.ShotReport.Fire({
			Shot = shot,
			Origin = origin,
			Direction = direction,
			Target = target,
			Enemy = strike.enemy,
			Seen = strike.seen,
			Zone = strike.zone,
		})
	end
end

local function update()
	local character = Frames.of(player)
	local root = character and character.PrimaryPart
	if character == nil or root == nil then
		return
	end
	if root ~= lastRoot then
		lastRoot = root
		lastShot = nil
	end
	local shots = root:GetAttribute(Attr.Shots)
	if type(shots) ~= "number" then
		return
	end
	if lastShot == nil or shots < lastShot then
		-- First frame, or a correction took back predicted shots.
		lastShot = shots
		return
	end
	-- Several shots can land between two rendered frames (60 Hz simulation, low FPS).
	while (lastShot :: number) < shots do
		lastShot = (lastShot :: number) + 1
		fireShot(character, root, lastShot :: number)
	end
end

-- How far `point` is from the nearest Part of `model`.
local function distanceTo(model: Instance, point: Vector3): number
	local best = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local localPoint = part.CFrame:PointToObjectSpace(point)
			local half = part.Size / 2
			local outside = Vector3.new(
				math.max(math.abs(localPoint.X) - half.X, 0),
				math.max(math.abs(localPoint.Y) - half.Y, 0),
				math.max(math.abs(localPoint.Z) - half.Z, 0)
			)
			best = math.min(best, outside.Magnitude)
		end
	end
	return best
end

-- Arms and legs are split into segments (Visual/<Bone>Shell: the parts that move with one
-- bone, as this screen draws them, plus ShoulderShell and PelvisShell for the parts on their
-- Root). The tint picks the segment nearest the hit; damage and the zone do not change. A model
-- without segments (the chassis) is tinted whole.
local function segmentOf(model: Instance, at: Vector3): Instance
	local visual = model:FindFirstChild("Visual")
	local nearest: Instance = model
	local best = math.huge
	for _, shell in if visual then visual:GetChildren() else {} do
		if shell:IsA("Model") and string.match(shell.Name, "Shell$") then
			local distance = distanceTo(shell, at)
			if distance < best then
				nearest, best = shell, distance
			end
		end
	end
	return nearest
end

-- Tints the struck zone of the victim's Frame for an instant: one Highlight per victim, reused,
-- because Roblox limits how many Highlights draw at once.
local tints: { [Pilot]: { highlight: Highlight, token: number } } = {}
tint = function(victim: Pilot, zone: HitZones.Zone, weakSpot: boolean, at: Vector3)
	local character = Frames.of(victim)
	local model = character and character:FindFirstChild(ZONE_MODEL[zone])
	if model == nil then
		return
	end
	model = segmentOf(model, at)
	local entry = tints[victim]
	-- A new Frame after a respawn needs its own Highlight: the old one stays inside the removed
	-- Frame, which is out of the Workspace but still its parent, and draws nothing.
	if entry == nil or entry.highlight.Parent ~= character then
		if entry then
			entry.highlight:Destroy()
		end
		local highlight = Instance.new("Highlight")
		highlight.FillColor = TINT_COLOR
		highlight.OutlineColor = TINT_COLOR
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Parent = character
		entry = { highlight = highlight, token = 0 }
		tints[victim] = entry
	end
	local current = entry :: { highlight: Highlight, token: number }
	current.token += 1
	local token = current.token
	current.highlight.Adornee = model
	current.highlight.FillTransparency = if weakSpot then 0.35 else 0.55
	current.highlight.OutlineTransparency = 0
	current.highlight.Enabled = true
	task.delay(GameFeel.HIT_TINT_TIME, function()
		if current.token == token then
			current.highlight.Enabled = false
		end
	end)
end

-- Another Frame fired: draw its tracer to whatever its ray meets on this screen.
local function onShotFx(value: { Shooter: Pilot, Origin: Vector3, Direction: Vector3 })
	local shooter = Frames.of(value.Shooter)
	local root = shooter and shooter.PrimaryPart
	if shooter == nil or root == nil or value.Shooter == player then
		return
	end
	local weapon = Weapons[root:GetAttribute(Attr.Weapon) :: string]
	local direction = value.Direction
	if weapon == nil or math.abs(direction.Magnitude - 1) > 0.01 then
		return
	end
	local muzzle = muzzleOf(shooter, value.Origin)
	local params = ShotGroups.params(ShotGroups.SHOT, { shooter })
	local count = weapon.pellets or 1
	-- Only a look: the pattern's turn need not be this shot's.
	local pattern = math.random(1, 1000)
	for index = 1, count do
		local ray = if weapon.pellets
			then FrameSimulation.pelletRay(direction, pattern, index, count, weapon.spread)
			else direction
		local result = Workspace:Raycast(value.Origin, ray * weapon.maxRange, params)
		tracer(muzzle, if result then result.Position else value.Origin + ray * weapon.maxRange)
	end
end

local hitSeen = Instance.new("BindableEvent")
-- Fires (shooter, victim, zone, damage) for every hit on a Frame the server confirms.
WeaponController.HitSeen = hitSeen.Event

local function onHit(value: { Shooter: Pilot, Victim: Pilot, Zone: HitZones.Zone, Damage: number, At: Vector3 })
	hitSeen:Fire(value.Shooter, value.Victim, value.Zone, value.Damage)
	if value.Victim == player then
		CombatFeedback.markZone(value.Zone)
		local held = Frames.of(value.Shooter)
		local weapon = held and held.PrimaryPart and FrameSimulation.weaponOf(held.PrimaryPart)
		CockpitController.strike(value.Damage, weapon ~= nil and weapon.pellets ~= nil and value.Shooter ~= player)
		-- Where it came from, frozen now: the shooter's Root at the moment of the hit.
		local shooter = Frames.of(value.Shooter)
		local from = shooter and shooter.PrimaryPart
		local me = Frames.of(player)
		local root = me and me.PrimaryPart
		if from and root then
			local flat = Vector3.new(from.Position.X - root.Position.X, 0, from.Position.Z - root.Position.Z)
			if flat.Magnitude > 1e-3 then
				CombatFeedback.addDamage(Pilots.id(value.Shooter), flat.Unit.X, flat.Unit.Z)
			end
		end
	end
	if value.Shooter ~= player then
		return
	end
	local weakSpot = value.Zone == "Cockpit" or value.Zone == "Core"
	flash(
		CFrame.new(value.At),
		Vector3.one * (if weakSpot then 1.2 else 0.8),
		if weakSpot then WEAK_SPOT_COLOR else SPARK_COLOR,
		SPARK_TIME
	)
	CombatFeedback.confirmHit(weakSpot)
	SoundController.play(Sounds.HIT, nil, if weakSpot then Sounds.WEAK_SPOT_PITCH else 1)
	local me = Frames.of(player)
	local myRoot = me and me.PrimaryPart
	local weapon = myRoot and Weapons[myRoot:GetAttribute(Attr.Weapon) :: string]
	if weapon and weapon.rocket then
		tint(value.Victim, value.Zone, weakSpot, value.At) -- instant shots were tinted when they struck
	end
end

-- This player's shot or rocket hit an enemy (EnemyService): the same marker and sound as on a
-- Frame, and the kill marker when it went down.
local function onEnemyHit(value: {
	Shooter: Pilot,
	Enemy: number,
	Damage: number,
	At: Vector3,
	Killed: boolean,
	Weak: boolean,
})
	if value.Shooter ~= player then
		return
	end
	flash(CFrame.new(value.At), Vector3.one * 0.8, if value.Weak then WEAK_SPOT_COLOR else SPARK_COLOR, SPARK_TIME)
	CombatFeedback.confirmHit(value.Weak)
	SoundController.play(Sounds.HIT, nil, if value.Weak then Sounds.WEAK_SPOT_PITCH else 1)
	if value.Killed then
		CombatFeedback.confirmKill()
	end
end

function WeaponController.Init() end

function WeaponController.Start()
	RunService:BindToRenderStep("WeaponFx", Enum.RenderPriority.Camera.Value + 3, FrameBudget.wrap("WeaponFx", update))
	Net.Hit.On(onHit)
	Net.ShotFx.On(onShotFx)
	Net.EnemyHit.On(onEnemyHit)
end

return WeaponController
