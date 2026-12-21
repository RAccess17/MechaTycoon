--!strict
-- The cockpit viewmodel (docs/direccion-arte.md, "Disparo en cabina"; decided by RAccess17 on
-- 2026-12-16). The pilot never sees their real Frame: the camera hides all of it, and this
-- module draws a local copy of its arms, weapon and Tactical that rides the camera. The copy is
-- the Frame itself, cloned once without its legs, hitboxes, Humanoid or movement, its chassis
-- and Shoulder pod hidden, so MechaFxController poses it with the same ArmPose code
-- (tiltAroundEye, the weapon's cockpit grip). Its eye sits on the camera. The shooters' trick of a
-- separate viewmodel: the copy's upper arms and shoulder pads are hidden and its shoulder joints
-- moved ahead and down (WeaponPoses.VIEW_SHOULDERS), so the hands reach a weapon held well ahead
-- of the eye, where the pilot sees its side and its magazine, and no forearm crosses the view. Every other client and the server keep seeing (and hitting) the real
-- Frame in Fire; its shadow is the only part of it the pilot sees.
--
-- The copy is local: never replicated, never simulated, and it neither casts shadows nor takes
-- hits or rays. All of it is anchored: its Root moves onto the camera each frame before MechaFx
-- poses it, and `place` then puts every other part where its joints say. Left to the joints,
-- Roblox moved the parts only about 60 times a second, so at 240 FPS the arms and weapon held
-- still for three frames and jumped on the fourth: the cockpit jitter of RAccess17's 2PT on
-- 2026-12-17 (measured: the Transforms changed every frame, the drawn parts every ~4th).
-- A shot's tracer starts at the copy's Boca (RocketController.muzzleOf), where the pilot sees it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ArmPose = require(ReplicatedStorage.Shared.Simulation.ArmPose)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local WeaponPoses = require(ReplicatedStorage.Shared.Data.WeaponPoses)

local ViewmodelController = {}

-- Frame children left out of the copy, and those kept but hidden (the Waist and the shoulder
-- joints still need the chassis).
local DROPPED = { "Legs" }
local HIDDEN = { "Chassis", "Shoulder" }
-- Arm shells the copy hides: what the moved shoulders would show out of place.
local HIDDEN_SHELLS = { "UpperArmShell", "ShoulderShell" }
-- What the copy keeps: its parts, the joints between them and their sockets. Everything else
-- (Humanoid, controllers, sensors, constraints) would move or simulate it.
local KEPT = { "BasePart", "Model", "Folder", "JointInstance", "WeldConstraint", "Attachment", "DataModelMesh" }

-- One part placed from another: through a joint (C0 * Transform * C1:Inverse(), read each
-- frame) or a fixed offset (a WeldConstraint's, taken when the copy is built).
type Link = {
	from: BasePart,
	to: BasePart,
	joint: JointInstance?,
	reverse: boolean, -- the joint's Part1 is `from`: invert it
	offset: CFrame,
}

type View = {
	source: Model, -- the own Frame it copies
	weapon: Instance?, -- the Frame's weapon model when copied: a new one rebuilds the copy
	model: Model,
	root: BasePart,
	eye: Vector3, -- the Vista in the copy Root's space
	links: { Link }, -- every part but the Root, each after the part it hangs from
	parts: { BasePart }, -- the links' `to`, for BulkMoveTo
	cframes: { CFrame },
}

local current: View? = nil

local function kept(instance: Instance): boolean
	for _, class in KEPT do
		if instance:IsA(class) then
			return true
		end
	end
	return false
end

-- Orders the copy's parts outward from its Root, each with the joint or weld that places it.
local function linksOf(model: Model, root: BasePart): { Link }
	local edges: { [BasePart]: { Link } } = {}
	local function add(link: Link)
		local list = edges[link.from]
		if list == nil then
			list = {}
			edges[link.from] = list
		end
		table.insert(list, link)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") and d.Part0 and d.Part1 then
			local a, b = d.Part0 :: BasePart, d.Part1 :: BasePart
			add({ from = a, to = b, joint = d, reverse = false, offset = CFrame.identity })
			add({ from = b, to = a, joint = d, reverse = true, offset = CFrame.identity })
		elseif d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
			local a, b = d.Part0 :: BasePart, d.Part1 :: BasePart
			local offset = a.CFrame:ToObjectSpace(b.CFrame)
			add({ from = a, to = b, joint = nil, reverse = false, offset = offset })
			add({ from = b, to = a, joint = nil, reverse = false, offset = offset:Inverse() })
		end
	end
	local ordered: { Link } = {}
	local placed: { [BasePart]: boolean } = { [root] = true }
	local queue = { root }
	local head = 1
	while queue[head] do
		local part = queue[head]
		head += 1
		for _, link in edges[part] or {} do
			if not placed[link.to] then
				placed[link.to] = true
				table.insert(ordered, link)
				table.insert(queue, link.to)
			end
		end
	end
	return ordered
end

local function clear()
	if current then
		current.model:Destroy()
		current = nil
	end
end

local function build(character: Model): View?
	local vista = character.PrimaryPart and character.PrimaryPart:FindFirstChild("Vista")
	if not (vista and vista:IsA("Attachment") and ArmPose.read(character)) then
		return nil -- not all of the Frame has replicated yet: next frame
	end
	-- A character is not Archivable: Clone would return nil.
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	local root = copy and copy.PrimaryPart
	if copy == nil or root == nil then
		return nil
	end
	copy.Name = "Viewmodel"
	for _, name in DROPPED do
		local child = copy:FindFirstChild(name)
		if child then
			child:Destroy()
		end
	end
	for _, descendant in copy:GetDescendants() do
		if descendant.Name == "Hitbox" or not kept(descendant) then
			descendant:Destroy()
		end
	end
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.CastShadow = false
			descendant.Massless = true
			descendant.LocalTransparencyModifier = 0
		end
	end
	local function hide(container: Instance?)
		for _, descendant in if container then container:GetDescendants() else {} do
			if descendant:IsA("BasePart") then
				descendant.Transparency = 1
			end
		end
	end
	for _, name in HIDDEN do
		hide(copy:FindFirstChild(name))
	end
	local shift = WeaponPoses.VIEW_SHOULDERS
	for _, side in { { "ArmR", "ShoulderR", -1 }, { "ArmL", "ShoulderL", 1 } } do
		local arm = copy:FindFirstChild(side[1] :: string)
		local visual = arm and arm:FindFirstChild("Visual")
		for _, shell in HIDDEN_SHELLS do
			hide(visual and visual:FindFirstChild(shell))
		end
		local joint = copy:FindFirstChild(side[2] :: string, true)
		if joint and joint:IsA("Motor6D") then
			joint.C0 += Vector3.new(shift.inward * (side[3] :: number), shift.y, shift.z)
		end
	end
	local links = linksOf(copy, root)
	local parts, cframes = {}, {}
	for i, link in links do
		parts[i] = link.to
		cframes[i] = link.to.CFrame
	end
	copy.Parent = Workspace.CurrentCamera
	return {
		source = character,
		weapon = character:FindFirstChild("Weapon"),
		model = copy,
		root = root,
		eye = vista.Position,
		links = links,
		parts = parts,
		cframes = cframes,
	}
end

-- Keeps the copy current and moves it onto the camera; MechaFxController calls this each frame
-- before posing it. Returns the copy and its eye (in its Root's space), or nil with no Frame.
function ViewmodelController.step(): (Model?, Vector3?)
	local character = Frames.of(Players.LocalPlayer)
	local root = character and character.PrimaryPart
	local camera = Workspace.CurrentCamera
	-- Destroyed: the camera is outside the cockpit (CameraController), so no copy.
	local down = Players.LocalPlayer:GetAttribute(Destruction.DOWN) == true
	if
		character == nil
		or root == nil
		or camera == nil
		or root:GetAttribute(FrameSimulation.Attr.Weapon) == nil
		or down
	then
		clear()
		return nil, nil
	end
	local view = current
	if view == nil or view.source ~= character or view.weapon ~= character:FindFirstChild("Weapon") then
		clear()
		view = build(character)
		current = view
	end
	if view == nil then
		return nil, nil
	end
	view.root.CFrame = camera.CFrame * CFrame.new(-view.eye)
	return view.model, view.eye
end

-- Puts every part of the copy where its joints say, from the Root out; MechaFxController calls
-- this each frame after posing it.
function ViewmodelController.place()
	local view = current
	if view == nil then
		return
	end
	local at: { [BasePart]: CFrame } = { [view.root] = view.root.CFrame }
	for i, link in view.links do
		local base = at[link.from]
		local joint = link.joint
		local step = link.offset
		if joint then
			local transform = if joint:IsA("Motor6D") then joint.Transform else CFrame.identity
			step = joint.C0 * transform * joint.C1:Inverse()
			if link.reverse then
				step = step:Inverse()
			end
		end
		local cframe = base * step
		at[link.to] = cframe
		view.cframes[i] = cframe
	end
	Workspace:BulkMoveTo(view.parts, view.cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The copy's muzzle in the world, where the pilot sees their shots leave; nil without a copy.
function ViewmodelController.muzzle(): Vector3?
	local weapon = current and current.model:FindFirstChild("Weapon")
	local boca = weapon and weapon:FindFirstChild("Boca", true)
	return if boca and boca:IsA("Attachment") then boca.WorldPosition else nil
end

function ViewmodelController.Init() end

function ViewmodelController.Start() end

return ViewmodelController
