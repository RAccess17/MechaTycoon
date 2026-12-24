--!strict
-- Builds a deployable Frame: the Character model with Humanoid + ControllerManager, dressed
-- with the part models from ReplicatedStorage/Assets/MechaParts (docs/mechas-y-partes.md,
-- "Ensamblaje con Parts").
--
-- Bodies: the Frame moves and collides with one code-built movement Root (7 x 10 x 6, its
-- center 9 studs up), the body every movement test was tuned on. Each part model's own Root
-- is its pivot and its box for the validator; once assembled it does not collide or weigh
-- (decided by RAccess17 on 2026-12-14).
--
-- Sockets: the chassis's own legs stand on the ground under the movement Root; the chassis fits its
-- Anclaje_Piernas onto the legs' Montaje; each arm's Montaje goes on Anclaje_BrazoD /
-- Anclaje_BrazoI through a Motor6D (the arm will turn to aim); the weapon's Montaje goes on
-- the right hand's Agarre, the Tactical's on the left forearm's Montaje_Tactico and the
-- Shoulder's on the chassis's Anclaje_Hombro. One of these two without a model yet is a code-built
-- box. The System, if any, goes on the chassis's Anclaje_Sistema.
--
-- The server builds the Frames that deploy and the ones on show in the bays; the client builds the
-- one the Hangar previews, with this same code.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmPose = require(ReplicatedStorage.Shared.Simulation.ArmPose)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local FrameState = require(ReplicatedStorage.Shared.Data.FrameState)
local Frames = require(ReplicatedStorage.Shared.Frames)
local HandJoints = require(ReplicatedStorage.Shared.Simulation.HandJoints)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local LegPose = require(ReplicatedStorage.Shared.Simulation.LegPose)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Paint = require(ReplicatedStorage.Shared.Data.Paint)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local ShoulderMount = require(ReplicatedStorage.Shared.Simulation.ShoulderMount)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local FrameBuilder = {}

local Attr = FrameSimulation.Attr

local AIM_TARGET = "AimTarget" -- the hitbox tag (docs/mechas-y-partes.md, "Hitbox")

local STEEL = Color3.fromHex("4A4F55")
local ACCENT = Color3.fromHex("D9A43A")
local HOSTILE = Color3.fromHex("B8322A")

-- The movement Root spans 4 to 22 studs above the ground (a Medium Frame stands about 24 tall,
-- with 16-stud legs): the legs below it do not collide, so any step up to 4 studs passes under
-- the Root and the ground controller lifts the Frame.
local ROOT_SIZE = Vector3.new(8, 18, 7)
local ROOT_HEIGHT = 13 -- center of the movement Root above the ground
-- The Body box (ShotGroups.BODY), around the Root at its height: about as wide as the shoulders
-- (the medium chassis spans ±10 studs) and as deep as the torso and the held weapon, so Frames
-- that meet stop before their models sink into each other.
local BODY_SIZE = Vector3.new(18, 18, 10)
FrameBuilder.ROOT_HEIGHT = ROOT_HEIGHT
local GROUND_OFFSET = 4 -- tuned in the Phase 0 playtest
local SENSOR_REACH = 15 -- from the Root's center to 2 studs below the ground

local PLACEHOLDERS = {
	Tactical = Vector3.new(2, 2, 2.5),
	Shoulder = Vector3.new(2.6, 2, 4),
}

export type Spec = {
	slots: { [string]: string },
	weight: number,
	at: CFrame, -- where the Frame's feet stand
	paint: { [string]: number }?, -- PaintZone -> index in Data/Paint; the rest keep their factory color
	hostile: boolean?, -- wears the enemies' red, which no player can (docs/direccion-arte.md)
	arriving: boolean?, -- drops from the sky until it lands (Data/Deploy, FrameSimulation)
}

local function asset(path: string): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for name in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("Model") and node.PrimaryPart then node else nil
end

-- Moves the whole model so its Root ends up at `rootCFrame`.
local function placeRoot(model: Model, rootCFrame: CFrame)
	local root = model.PrimaryPart :: BasePart
	model:PivotTo(rootCFrame * root.CFrame:ToObjectSpace(model:GetPivot()))
end

local function findAttachment(model: Model, name: string): Attachment
	local found = model:FindFirstChild(name, true)
	assert(found and found:IsA("Attachment"), `{model.Name} has no Attachment {name}`)
	return found
end

-- Places `child` so its Attachment `own` sits on the world CFrame `socket`.
local function fit(child: Model, own: string, socket: CFrame)
	local root = child.PrimaryPart :: BasePart
	local mount = findAttachment(child, own)
	placeRoot(child, socket * root.CFrame:ToObjectSpace(mount.WorldCFrame):Inverse())
end

local function weld(a: BasePart, b: BasePart)
	local joint = Instance.new("WeldConstraint")
	joint.Part0 = a
	joint.Part1 = b
	joint.Parent = b
end

-- Every part of an assembled model rides on the movement Root: no mass, no collisions.
-- Only hitboxes answer raycasts.
local function settle(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
			item.Massless = true
			item.CanCollide = false
			item.CanTouch = false
			local isHitbox = item.Parent ~= nil and item.Parent.Name == "Hitbox"
			item.CanQuery = isHitbox
			if isHitbox then
				item.CollisionGroup = ShotGroups.HITBOX
			end
		end
	end
end

-- Arm hitboxes ride on the arm bones they cover (HitZones.ARM_BONE) and the Legs box on the
-- legs (HitZones.ON_LEGS), so on each client they follow the weapon pose and the chassis tilt
-- it draws. Their welds move off the chassis Root, keeping the Rest offset they have now. The
-- server never moves these parts: CombatService places the same boxes with ArmPose.
local function rideArmBoxes(frame: Model, chassis: Model, legsRoot: BasePart)
	local hitbox = chassis:FindFirstChild("Hitbox")
	for _, box in if hitbox then hitbox:GetChildren() else {} do
		local zone = HitZones.zoneOf(box.Name)
		if not box:IsA("BasePart") or zone == nil then
			continue
		end
		local suffix = string.match(box.Name, "_([^_]+)$")
		local boneName = suffix and HitZones.ARM_BONE[suffix]
		local carrier: BasePart? = nil
		if (zone == "ArmR" or zone == "ArmL") and boneName then
			local arm = frame:FindFirstChild(zone :: string)
			local rig = arm and arm:FindFirstChild("Rig")
			local bone = rig and rig:FindFirstChild(boneName :: string)
			assert(bone and bone:IsA("BasePart"), `{zone} has no Rig/{boneName} for Hitbox/{box.Name}`)
			carrier = bone
		elseif HitZones.ON_LEGS[zone] then
			-- Stays with the legs when the chassis tilts to aim.
			carrier = legsRoot
		end
		if carrier == nil then
			continue
		end
		for _, joint in chassis:GetDescendants() do
			if joint:IsA("WeldConstraint") and (joint.Part0 == box or joint.Part1 == box) then
				joint:Destroy()
			end
		end
		if carrier == legsRoot then
			-- A joint: each client leans it with the stance (LegsController), as the server does.
			local joint = Instance.new("Motor6D")
			joint.Name = `{box.Name}Mount`
			joint.Part0 = legsRoot
			joint.Part1 = box
			joint.C0 = legsRoot.CFrame:ToObjectSpace(box.CFrame)
			joint.Parent = legsRoot
		else
			weld(carrier, box)
		end
	end
end

local function placeholder(name: string, socket: Attachment): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = PLACEHOLDERS[name]
	part.Color = ACCENT
	part.Material = Enum.Material.Metal
	part.CFrame = socket.WorldCFrame
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	weld(socket.Parent :: BasePart, part)
	return part
end

-- Colors the parts of each painted zone.
local function paintModel(model: Model, paint: { [string]: number })
	for _, item in model:GetDescendants() do
		local zone = item:IsA("BasePart") and item:GetAttribute("PaintZone")
		local color = if type(zone) == "string" then Paint.COLORS[paint[zone] or 0] else nil
		if color then
			(item :: BasePart).Color = color.color
		end
	end
end

local function clonePart(path: string, name: string, frame: Model): (Model?, string?)
	local source = asset(path)
	if source == nil then
		return nil, `missing model Assets/{path}`
	end
	local model = source:Clone()
	model.Name = name
	model:SetAttribute("PartPath", path)
	model.Parent = frame
	return model, nil
end

-- Returns the unparented Frame model, or why it could not be built.
function FrameBuilder.build(spec: Spec): (Model?, string?)
	local chassisData = MechaParts[spec.slots.Chassis]
	local weaponData = MechaParts[spec.slots.Weapon]
	if chassisData == nil or weaponData == nil or chassisData.arms == nil or chassisData.legs == nil then
		return nil, "unknown parts in the build"
	end
	local arms = chassisData.arms :: { right: string, left: string }

	local frame = Instance.new("Model")
	frame.Name = "Frame"
	frame.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local base = spec.at
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = ROOT_SIZE
	root.Color = STEEL
	root.Transparency = 1
	root.CollisionGroup = ShotGroups.FRAME
	root.CFrame = base * CFrame.new(0, ROOT_HEIGHT, 0)
	root.Parent = frame
	frame.PrimaryPart = root

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = BODY_SIZE
	body.Transparency = 1
	body.Massless = true
	body.CanQuery = false
	body.CanTouch = false
	body.CollisionGroup = ShotGroups.BODY
	body.CFrame = root.CFrame
	body.Parent = frame
	weld(root, body)

	local legs, legsProblem = clonePart(chassisData.legs :: string, "Legs", frame)
	local chassis, chassisProblem = clonePart(chassisData.model, "Chassis", frame)
	local armR, armRProblem = clonePart(`MechaParts/Arms/{arms.right}`, "ArmR", frame)
	local armL, armLProblem = clonePart(`MechaParts/Arms/{arms.left}`, "ArmL", frame)
	local weapon, weaponProblem = clonePart(weaponData.model, "Weapon", frame)
	local problem = legsProblem or chassisProblem or armRProblem or armLProblem or weaponProblem
	if problem or not (legs and chassis and armR and armL and weapon) then
		frame:Destroy()
		return nil, problem
	end

	-- What the body carries is drawn at its size.
	local size = chassisData.armScale or 1
	weapon:ScaleTo(size)

	-- Legs: the bottom of their Root box is the ground.
	local legsRoot = legs.PrimaryPart :: BasePart
	placeRoot(legs, base * CFrame.new(0, legsRoot.Size.Y / 2, 0))
	fit(chassis, "Anclaje_Piernas", findAttachment(legs, "Montaje").WorldCFrame)
	fit(armR, "Montaje", findAttachment(chassis, "Anclaje_BrazoD").WorldCFrame)
	fit(armL, "Montaje", findAttachment(chassis, "Anclaje_BrazoI").WorldCFrame)
	local grip = findAttachment(armR, "Agarre")
	fit(weapon, "Montaje", grip.WorldCFrame)

	local chassisRoot = chassis.PrimaryPart :: BasePart
	weld(root, legsRoot)
	-- Waist: the chassis rides on the movement Root through a hip joint at the legs' Montaje,
	-- upright like the Root, so each client can tilt it toward the pilot's aim (MechaFx).
	local hip = CFrame.new(findAttachment(legs, "Montaje").WorldPosition) * root.CFrame.Rotation
	local waist = Instance.new("Motor6D")
	waist.Name = "Waist"
	waist.Part0 = root
	waist.Part1 = chassisRoot
	waist.C0 = root.CFrame:ToObjectSpace(hip)
	waist.C1 = chassisRoot.CFrame:ToObjectSpace(hip)
	waist.Parent = root
	for _, pair in { { armR, "Anclaje_BrazoD", "ShoulderR" }, { armL, "Anclaje_BrazoI", "ShoulderL" } } do
		local arm, socketName, jointName = pair[1] :: Model, pair[2] :: string, pair[3] :: string
		local armRoot = arm.PrimaryPart :: BasePart
		local socket = findAttachment(chassis, socketName)
		local shoulder = Instance.new("Motor6D")
		shoulder.Name = jointName
		shoulder.Part0 = chassisRoot
		shoulder.Part1 = armRoot
		shoulder.C0 = chassisRoot.CFrame:ToObjectSpace(socket.WorldCFrame)
		shoulder.C1 = armRoot.CFrame:ToObjectSpace(socket.WorldCFrame)
		shoulder.Parent = chassisRoot
	end
	weld(grip.Parent :: BasePart, weapon.PrimaryPart :: BasePart)

	for name, arm in { ArmR = armR, ArmL = armL } :: { [HandJoints.Side]: Model } do
		local hand = HandJoints.read(arm, name, spec.slots.Weapon)
		if hand then
			HandJoints.hold(hand)
		end
	end

	local models = { legs, chassis, armR, armL, weapon }
	local sockets: { [string]: Attachment } = {
		Tactical = findAttachment(armL, "Montaje_Tactico"),
		Shoulder = findAttachment(chassis, "Anclaje_Hombro"),
	}
	for name, socket in sockets do
		local data = MechaParts[spec.slots[name]]
		local model = if data and asset(data.model) then clonePart(data.model, name, frame) else nil
		if model then
			model:ScaleTo(size)
			fit(model, "Montaje", socket.WorldCFrame)
			local carrier, modelRoot = socket.Parent :: BasePart, model.PrimaryPart :: BasePart
			-- Joints, so each client can raise the launcher and kick it back as it fires (MechaFx).
			local mount = Instance.new("Motor6D")
			mount.Name = `{name}Mount`
			mount.Part0 = carrier
			mount.Part1 = modelRoot
			mount.C0 = socket.CFrame
			mount.C1 = findAttachment(model, "Montaje").CFrame
			mount.Parent = carrier
			table.insert(models, model)
		else
			placeholder(name, socket).Parent = frame
		end
	end

	-- The System shows on the lower back, so a rival who gets behind can tell which one it is.
	local system = MechaParts[spec.slots.System]
	local systemModel = if system then clonePart(system.model, "System", frame) else nil
	if systemModel then
		systemModel:ScaleTo(size)
		fit(systemModel, "Montaje", findAttachment(chassis, "Anclaje_Sistema").WorldCFrame)
		weld(chassisRoot, systemModel.PrimaryPart :: BasePart)
		table.insert(models, systemModel)
	end

	for _, model in models do
		settle(model)
		if spec.paint then
			paintModel(model, spec.paint)
		end
		if spec.hostile then
			for _, item in model:GetDescendants() do
				if item:IsA("BasePart") and item:GetAttribute("PaintZone") == "Secundario" then
					item.Color = HOSTILE
				end
			end
		end
	end
	rideArmBoxes(frame, chassis, legsRoot)

	-- Cockpit camera point, copied onto the movement Root so the camera and the shot ray
	-- read it from there.
	local vista = Instance.new("Attachment")
	vista.Name = "Vista"
	vista.CFrame = root.CFrame:ToObjectSpace(findAttachment(chassis, "Vista").WorldCFrame)
	vista.Parent = root

	local humanoid = Instance.new("Humanoid")
	humanoid.EvaluateStateMachine = false -- the ControllerManager moves the Frame
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = frame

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
	manager.Parent = frame

	-- All of it from the start: its size never changes in play, and nothing is born on one side only.
	for _, name in Attr :: { [string]: string } do
		if not FrameState.TEXTS[name] then
			root:SetAttribute(name, if FrameState.FLAGS[name] then false else 0)
		end
	end
	root:SetAttribute(Attr.System, spec.slots.System)
	root:SetAttribute(Attr.Chassis, spec.slots.Chassis)
	root:SetAttribute(Attr.Weight, spec.weight)
	root:SetAttribute(Attr.Weapon, spec.slots.Weapon)
	root:SetAttribute(Attr.Tactical, spec.slots.Tactical)
	root:SetAttribute(Attr.Shoulder, spec.slots.Shoulder)
	local weaponStats = Weapons[spec.slots.Weapon]
	root:SetAttribute(Attr.Ammo, if weaponStats then weaponStats.magazine else 0)
	local stats = FrameSimulation.statsFor(root)
	root:SetAttribute(Attr.Charges, if stats then stats.dashCharges else 0)
	root:SetAttribute(Attr.Arriving, spec.arriving == true)
	CollectionService:AddTag(frame, Frames.TAG)

	return frame, nil
end

-- Holds the weapon in both hands, as Rest does in combat (Simulation/ArmPose), and stands as a shooter
-- (Simulation/LegPose). Nothing animates a
-- statue, and a joint's Transform does not replicate, so the pose is written into the joints' C0.
local function holdWeapon(frame: Model)
	local rig = ArmPose.read(frame)
	if rig == nil then
		return
	end
	for _, name in ArmPose.ARMS do
		ArmPose.apply(rig, name, ArmPose.bones(rig, name, 0, 0))
	end
	local legs = frame:FindFirstChild("Legs")
	local root = frame.PrimaryPart :: BasePart
	local chassisId = root:GetAttribute(Attr.Chassis) :: string
	local data = MechaParts[chassisId]
	local pod = frame:FindFirstChild("ShoulderMount", true)
	if pod and pod:IsA("Motor6D") then
		pod.Transform = ShoulderMount.at(chassisId, root:GetAttribute(Attr.Shoulder) :: string, rig.scale, 0, 0)
	end
	if legs and legs:IsA("Model") and data and data.chassisClass then
		LegPose.stand(legs, rig.waist, data.chassisClass)
	end
	for _, joint in frame:GetDescendants() do
		if joint:IsA("Motor6D") then
			joint.C0 *= joint.Transform
			joint.Transform = CFrame.identity
		end
	end
end

-- Builds a Frame that only stands there: anchored, never stepped, driven, hit or drawn as a Frame
-- (no tag, no Humanoid, no hitbox targets). It is parented here: a WeldConstraint keeps the offset
-- its parts have when they enter the world, so the arms can only move after that.
function FrameBuilder.statue(spec: Spec, name: string, parent: Instance): Model?
	local model = FrameBuilder.build(spec)
	local root = model and model.PrimaryPart
	if model == nil or root == nil then
		return nil
	end
	CollectionService:RemoveTag(model, Frames.TAG)
	root.Anchored = true
	for _, item in model:GetDescendants() do
		if item:IsA("Humanoid") or item:IsA("ControllerManager") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanTouch = false
			item.CanQuery = false
			CollectionService:RemoveTag(item, AIM_TARGET)
		end
	end
	model.Name = name
	model.Parent = parent
	holdWeapon(model)
	return model
end

return FrameBuilder
