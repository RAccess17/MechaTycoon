--!strict
-- Builds a deployable Frame: the Character model with Humanoid + ControllerManager.
-- Phase 0 uses a gray placeholder made of Parts in code (Medium chassis, 20 studs tall,
-- docs/direccion-arte.md). It is replaced by the syncback blockout from
-- ReplicatedStorage/Assets/MechaParts once the chassis, legs and Rifle models exist; the
-- Root, sensor and controller setup below stays.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local FrameBuilder = {}

local Attr = FrameSimulation.Attr

local STEEL = Color3.fromHex("4A4F55")
local CHARCOAL = Color3.fromHex("1E2124")
local ACCENT = Color3.fromHex("D9A43A")
local COCKPIT_LIGHT = Color3.fromHex("FF8A3D")

-- Root spans 4 to 14 studs above the ground: the legs below it do not collide, so any
-- step up to 4 studs passes under the Root and the ground controller lifts the Frame.
local ROOT_SIZE = Vector3.new(7, 10, 6)
local ROOT_HEIGHT = HitZones.ROOT_HEIGHT -- center of the Root above the ground
local GROUND_OFFSET = 4 -- tuned in the Phase 0 playtest
local SENSOR_REACH = 11

type Piece = { name: string, size: Vector3, at: Vector3, color: Color3, material: Enum.Material? }

-- Positions are from the ground under the Frame's center; -Z is forward.
local PIECES: { Piece } = {
	{ name = "FootL", size = Vector3.new(3, 1, 4.5), at = Vector3.new(-2.8, 0.5, -0.4), color = CHARCOAL },
	{ name = "FootR", size = Vector3.new(3, 1, 4.5), at = Vector3.new(2.8, 0.5, -0.4), color = CHARCOAL },
	{ name = "ShinL", size = Vector3.new(2.2, 5, 2.2), at = Vector3.new(-2.8, 3.5, -0.6), color = STEEL },
	{ name = "ShinR", size = Vector3.new(2.2, 5, 2.2), at = Vector3.new(2.8, 3.5, -0.6), color = STEEL },
	{ name = "ThighL", size = Vector3.new(2.4, 5, 2.4), at = Vector3.new(-2.8, 8.5, 0.2), color = STEEL },
	{ name = "ThighR", size = Vector3.new(2.4, 5, 2.4), at = Vector3.new(2.8, 8.5, 0.2), color = STEEL },
	{ name = "Hips", size = Vector3.new(7.5, 2, 5), at = Vector3.new(0, 12, 0), color = CHARCOAL },
	{ name = "Torso", size = Vector3.new(9, 5, 7), at = Vector3.new(0, 15.5, 0.5), color = STEEL },
	{ name = "Cockpit", size = Vector3.new(6, 3, 4), at = Vector3.new(0, 17.5, -4.5), color = STEEL },
	{
		name = "Sensors",
		size = Vector3.new(1.6, 0.6, 0.4),
		at = Vector3.new(1.2, 18.2, -6.6),
		color = COCKPIT_LIGHT,
		material = Enum.Material.Neon,
	},
	{ name = "ShoulderPod", size = Vector3.new(2.6, 2, 4), at = Vector3.new(-4, 19, 1), color = ACCENT },
	{ name = "ArmR", size = Vector3.new(1.8, 5, 1.8), at = Vector3.new(5.6, 14.5, -0.5), color = STEEL },
	{ name = "ArmL", size = Vector3.new(1.8, 5, 1.8), at = Vector3.new(-5.6, 14.5, -0.5), color = STEEL },
	{ name = "Rifle", size = Vector3.new(1.2, 1.4, 7), at = Vector3.new(5.6, 12, -3), color = CHARCOAL },
	{ name = "TacticalPod", size = Vector3.new(2, 2, 2.5), at = Vector3.new(-6.4, 12.5, -1), color = ACCENT },
}

-- Cockpit camera point. Not named in the specs yet; documented in docs/arquitectura-tecnica.md.
local VISTA_HEIGHT = 18
local VISTA_FORWARD = -5.5

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.Metal
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

export type Spec = {
	slots: { [string]: string },
	weight: number,
	at: CFrame, -- where the Frame's feet stand
}

-- Returns the unparented Frame model.
function FrameBuilder.build(spec: Spec): Model
	local model = Instance.new("Model")
	model.Name = "Frame"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local base = spec.at
	local root = newPart("Root", ROOT_SIZE, STEEL)
	root.Transparency = 1
	root.CollisionGroup = ShotGroups.FRAME
	root.CFrame = base * CFrame.new(0, ROOT_HEIGHT, 0)
	root.Parent = model
	model.PrimaryPart = root

	for _, piece in PIECES do
		local part = newPart(piece.name, piece.size, piece.color, piece.material)
		part.CFrame = base * CFrame.new(piece.at)
		part.CanCollide = false
		part.CanQuery = false -- shots and aim assist only see the hitboxes
		part.CanTouch = false
		part.Massless = true
		part.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end

	-- Hit zones: invisible boxes set by the chassis, welded to the Root so they move with it.
	local chassis = MechaParts[spec.slots.Chassis]
	local layout = HitZones.layoutFor(chassis and chassis.chassisClass)
	local hitbox = Instance.new("Folder")
	hitbox.Name = "Hitbox"
	hitbox.Parent = model
	for _, box in layout do
		local part = newPart(box.zone, Vector3.new(box.size[1], box.size[2], box.size[3]), STEEL)
		part.CFrame = base * CFrame.new(box.at[1], box.at[2], box.at[3])
		part.Transparency = 1
		part.CanCollide = false
		part.CanTouch = false
		part.Massless = true
		part.CollisionGroup = ShotGroups.HITBOX
		CollectionService:AddTag(part, "AimTarget")
		part.Parent = hitbox
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end

	local vista = Instance.new("Attachment")
	vista.Name = "Vista"
	vista.Position = Vector3.new(0, VISTA_HEIGHT - ROOT_HEIGHT, VISTA_FORWARD)
	vista.Parent = root

	local humanoid = Instance.new("Humanoid")
	humanoid.EvaluateStateMachine = false -- the ControllerManager moves the Frame
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	local sensor = Instance.new("ControllerPartSensor")
	sensor.Name = "GroundSensor"
	sensor.SensorMode = Enum.SensorMode.Floor
	sensor.SearchDistance = SENSOR_REACH
	sensor.Parent = root

	local manager = Instance.new("ControllerManager")
	manager.RootPart = root
	manager.GroundSensor = sensor
	manager.BaseMoveSpeed = 0
	manager.FacingDirection = base.LookVector

	local ground = Instance.new("GroundController")
	ground.Name = "Ground"
	ground.GroundOffset = GROUND_OFFSET
	-- The simulation feeds a velocity that already has the Frame's inertia, so the
	-- controller only has to track it closely.
	ground.AccelerationTime = 0.05
	ground.DecelerationTime = 0.05
	-- A Frame never tips over on its own: the default balance torque (for a regular avatar)
	-- cannot hold a Root this tall and heavy after a collision, a side dash or a landing.
	-- Being knocked down (the Heavy's Ram, Phase 2) will be a deliberate state, not physics.
	ground.BalanceRigidityEnabled = true
	ground.Parent = manager

	local air = Instance.new("AirController")
	air.Name = "Air"
	air.MaintainLinearMomentum = true
	air.MaintainAngularMomentum = false
	air.BalanceRigidityEnabled = true
	air.MoveMaxForce = root:GetMass() * 300
	air.Parent = manager

	manager.ActiveController = ground
	manager.Parent = model

	root:SetAttribute(Attr.Legs, spec.slots.Legs)
	root:SetAttribute(Attr.Chassis, spec.slots.Chassis)
	root:SetAttribute(Attr.Weight, spec.weight)
	root:SetAttribute(Attr.Weapon, spec.slots.Weapon)
	local weapon = Weapons[spec.slots.Weapon]
	root:SetAttribute(Attr.Ammo, if weapon then weapon.magazine else 0)
	root:SetAttribute(Attr.Shots, 0)
	local stats = FrameSimulation.statsFor(root)
	root:SetAttribute(Attr.Charges, if stats then stats.dashCharges else 0)

	return model
end

return FrameBuilder
