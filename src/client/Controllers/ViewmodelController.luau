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
-- hits or rays. Its Root moves onto the camera each frame before MechaFx poses it, and `place` then puts
-- every other piece where its joints say. A piece is one anchored part with all that never moves apart
-- from it welded on, so a dozen parts are placed and not a hundred: four times cheaper (2026-12-24). Left to the joints,
-- Roblox moved the parts only about 60 times a second, so at 240 FPS the arms and weapon held
-- still for three frames and jumped on the fourth: the cockpit jitter of RAccess17's 2PT on
-- 2026-12-17 (measured: the Transforms changed every frame, the drawn parts every ~4th).
-- The Shoulder's launcher is a second copy, out of the arms' reach: hidden until the ability comes,
-- then in the view's upper left corner while it fires (placeLauncher).
-- A shot's tracer starts at the copy's Boca (RocketController.muzzleOf), where the pilot sees it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ArmPose = require(ReplicatedStorage.Shared.Simulation.ArmPose)
local Designator = require(script.Parent.Parent.Designator)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local HandJoints = require(ReplicatedStorage.Shared.Simulation.HandJoints)
local ShoulderStow = require(ReplicatedStorage.Shared.Data.ShoulderStow)
local WeaponPoses = require(ReplicatedStorage.Shared.Data.WeaponPoses)

local ViewmodelController = {}

-- Frame children left out of the copy, and those kept but hidden (the Waist and the shoulder
-- joints still need the chassis).
local DROPPED = { "Legs" }
local HIDDEN = { "Chassis", "Shoulder" }
-- Arm shells the copy hides: what the moved shoulders would show out of place.
local HIDDEN_SHELLS = { "UpperArmShell", "ShoulderShell" }
local ON_SHOULDER = { Mast = true, Turntable = true }

-- The launcher's arm, in the steel of the art palette (docs/direccion-arte.md, "Paleta base").
local ARM_STEEL = Color3.fromHex("4A4F55")
local ARM_JOINT = Color3.fromHex("1E2124")
local ARM_PISTON = Color3.fromHex("8A9096")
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

-- A piece placed from another each frame: `before` * the joint's Transform * `after`, from the other's part.
type Move = { from: BasePart, joint: Motor6D, before: CFrame, after: CFrame, reverse: boolean }

-- The Shoulder part as the pilot sees it while it is used.
type Launcher = {
	model: Model,
	parts: { BasePart },
	offsets: { CFrame }, -- from the launcher's Root
	boca: Vector3?, -- in its Root's space
	tubes: { [string]: Vector3 }, -- the mouth of each of its tubes, by name
	scale: number, -- the body's (MechaParts' armScale): it is drawn that much nearer, so it looks the same
	shown: boolean,
	lamps: { BasePart }, -- Logic/Ability.lamps
	lens: Vector3?, -- it is a Designator, in place of a weapon that fires from the back
}

type View = {
	source: Model, -- the own Frame it copies
	weapon: Instance?, -- the Frame's weapon model when copied: a new one rebuilds the copy
	model: Model,
	root: BasePart,
	eye: Vector3, -- the Vista in the copy Root's space
	moves: { Move }, -- every piece but the Root's, each after the one it hangs from
	parts: { BasePart }, -- the anchored part of each, for BulkMoveTo
	cframes: { CFrame },
	launcher: Launcher?,
	upperArm: { [BasePart]: number }, -- the left one's shell, and how clear each part really is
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

-- Orders the copy's parts outward from its Root, each with the joint or weld that places it. The fingers
-- are left to their joints: they hang from an anchored hand and hardly ever move on it.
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
		if d:IsA("JointInstance") and HandJoints.moves(d) then
			if d.Part1 then
				d.Part1.Anchored = false
			end
		elseif d:IsA("JointInstance") and d.Part0 and d.Part1 then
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

-- Welds each part to the one it never moves apart from and drops what is never seen nor needed. Returns the
-- moves between what is left, and the part each one places.
local function weld(root: BasePart, links: { Link }, keep: { [BasePart]: any }): ({ Move }, { BasePart })
	local moves: { Move }, parts: { BasePart } = {}, {}
	local heads: { [BasePart]: BasePart } = { [root] = root } -- the anchored part of each part's piece
	local offsets: { [BasePart]: CFrame } = { [root] = CFrame.identity } -- and where it is on it
	local jointed: { [BasePart]: boolean } = {}
	for _, link in links do
		local joint = link.joint
		local head, offset = heads[link.from], offsets[link.from]
		if joint and joint:IsA("Motor6D") then
			heads[link.to], offsets[link.to] = link.to, CFrame.identity
			table.insert(parts, link.to)
			table.insert(moves, {
				from = head,
				joint = joint,
				before = offset * (if link.reverse then joint.C1 else joint.C0),
				after = (if link.reverse then joint.C0 else joint.C1):Inverse(),
				reverse = link.reverse,
			})
			jointed[link.from] = true
		else
			local step = link.offset
			if joint then
				step = joint.C0 * joint.C1:Inverse()
				step = if link.reverse then step:Inverse() else step
			end
			heads[link.to], offsets[link.to] = head, offset * step
		end
	end
	for _, link in links do
		local part = link.to
		local head = heads[part]
		if head == part then
			continue
		end
		local model = part:FindFirstAncestorOfClass("Model")
		if
			part.Transparency >= 1
			and keep[part] == nil
			and not jointed[part]
			and part:FindFirstChildWhichIsA("Attachment") == nil
			and (model == nil or model.PrimaryPart ~= part)
		then
			part:Destroy()
			continue
		end
		local hold = Instance.new("Weld")
		hold.Part0, hold.Part1 = head, part
		hold.C0 = offsets[part]
		hold.Parent = part
		part.Anchored = false
	end
	return moves, parts
end

local function clear()
	if current then
		current.model:Destroy()
		if current.launcher then
			current.launcher.model:Destroy()
		end
		current = nil
	end
end

-- A copy of the Frame's launcher, out of the world until it is shown.
local function buildLauncher(character: Model, scale: number): Launcher?
	local source = character:FindFirstChild("Shoulder")
	local sourceRoot = source and source:IsA("Model") and source.PrimaryPart
	if source == nil or not sourceRoot then
		return nil
	end
	local boca = sourceRoot:FindFirstChild("Boca")
	local model = Instance.new("Model")
	model.Name = "ViewLauncher"
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	local tubes: { [string]: Vector3 } = {}
	local lamps: { BasePart } = {}
	local shoulderId = character.PrimaryPart and character.PrimaryPart:GetAttribute(FrameSimulation.Attr.Shoulder)
	local fold = if type(shoulderId) == "string" then ShoulderStow.FOLDS[shoulderId] else nil
	local pointer = fold ~= nil and fold.fixed == true
	if pointer then
		parts, offsets = Designator.build(scale)
		for _, part in parts do
			part.Parent = model
			local lamp = tonumber(string.match(part.Name, "^Lamp(%d+)$"))
			if lamp then
				lamps[lamp] = part
			end
		end
	end
	for _, part in if pointer then {} else source:GetDescendants() do
		-- Not what stands on the shoulder: here the arm below holds it.
		if part:IsA("BasePart") and part.Transparency < 1 and not ON_SHOULDER[part.Name] then
			local archivable = part.Archivable
			part.Archivable = true
			local copy = part:Clone()
			part.Archivable = archivable
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.CastShadow = false
			copy.LocalTransparencyModifier = 0
			copy.Parent = model
			table.insert(parts, copy)
			local offset: CFrame = sourceRoot.CFrame:ToObjectSpace(part.CFrame)
			table.insert(offsets, offset)
			local lamp = tonumber(string.match(part.Name, "^Lamp(%d+)$"))
			if lamp then
				lamps[lamp] = copy
			elseif string.match(part.Name, "^Tube%d+$") then
				tubes[part.Name] = offset * Vector3.new(0, 0, -part.Size.Z / 2)
			end
		end
	end
	-- The arm that holds it: two struts, an elbow and a piston, up and out of the view.
	local arm = WeaponPoses.LAUNCHER_VIEW.arm
	local function point(p: { x: number, y: number, z: number }): Vector3
		return Vector3.new(p.x, p.y, p.z) * scale
	end
	local from, elbow, to = point(if pointer then Designator.HOLD else arm.from), point(arm.elbow), point(arm.to)
	local thick = arm.width * scale
	local aside = Vector3.new(0, 0, thick)
	local function strut(a: Vector3, b: Vector3, width: number, color: Color3)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Metal
		part.Color = color
		part.Size = Vector3.new(width, width, (b - a).Magnitude)
		part.Parent = model
		table.insert(parts, part)
		local offset: CFrame = CFrame.lookAt(a:Lerp(b, 0.5), b)
		table.insert(offsets, offset)
	end
	strut(from, elbow, thick, ARM_STEEL)
	strut(elbow, to, thick, ARM_STEEL)
	strut(elbow - aside * 0.8, elbow + aside * 0.8, thick * 1.5, ARM_JOINT)
	strut(from + aside, elbow:Lerp(to, 0.35) + aside, thick * 0.4, ARM_PISTON)
	return {
		model = model,
		parts = parts,
		offsets = offsets,
		boca = if boca and boca:IsA("Attachment") then boca.Position else nil,
		tubes = tubes,
		scale = scale,
		shown = false,
		lamps = lamps,
		lens = if pointer then Designator.LENS * scale else nil,
	}
end

local function build(character: Model): View?
	local vista = character.PrimaryPart and character.PrimaryPart:FindFirstChild("Vista")
	local rig = ArmPose.read(character)
	if not (vista and vista:IsA("Attachment") and rig) then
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
	local shoulders = rig.hold.viewShoulders
	local upperArm: { [BasePart]: number } = {}
	for _, side in { "R", "L" } do
		local shift = if side == "R" then shoulders.right else shoulders.left
		local arm = copy:FindFirstChild(`Arm{side}`)
		local visual = arm and arm:FindFirstChild("Visual")
		for _, name in HIDDEN_SHELLS do
			local shell = visual and visual:FindFirstChild(name)
			if side == "L" and name == "UpperArmShell" and shell then
				for _, part in shell:GetDescendants() do
					if part:IsA("BasePart") then
						upperArm[part] = part.Transparency
					end
				end
			end
			hide(shell)
		end
		local joint = copy:FindFirstChild(`Shoulder{side}`, true)
		if joint and joint:IsA("Motor6D") then
			local from = joint.C0.Position
			local out = shift.out * rig.scale * (if side == "R" then 1 else -1)
			joint.C0 += Vector3.new(out - from.X, shift.y * rig.scale, shift.z * rig.scale)
		end
	end
	local links = linksOf(copy, root)
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("WeldConstraint") or (descendant:IsA("JointInstance") and not descendant:IsA("Motor6D")) then
			descendant:Destroy() -- `weld` makes its own
		end
	end
	local moves, parts = weld(root, links, upperArm)
	copy.Parent = Workspace.CurrentCamera
	return {
		source = character,
		weapon = character:FindFirstChild("Weapon"),
		model = copy,
		root = root,
		eye = vista.Position,
		moves = moves,
		parts = parts,
		cframes = {},
		launcher = buildLauncher(character, rig.scale),
		upperArm = upperArm,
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
	for i, move in view.moves do
		local transform = move.joint.Transform
		local cframe = at[move.from]
			* move.before
			* (if move.reverse then transform:Inverse() else transform)
			* move.after
		at[view.parts[i]] = cframe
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

-- Where the launcher's Root is, `out` of the way into the view and jumped `kick` studs back.
local launcherAt = CFrame.identity

-- Shows the launcher `out` of the way into the view, 0 to 1, kicked back `kick` studs; MechaFxController
-- calls this each frame.
function ViewmodelController.placeLauncher(out: number, kick: number)
	local launcher = current and current.launcher
	local camera = Workspace.CurrentCamera
	if launcher == nil or camera == nil then
		return
	end
	local shown = out > 0
	if shown ~= launcher.shown then
		launcher.shown = shown
		launcher.model.Parent = if shown then camera else nil
	end
	if not shown then
		return
	end
	local view = WeaponPoses.LAUNCHER_VIEW
	local depth = view.depth * launcher.scale
	local half = depth * math.tan(math.rad(camera.FieldOfView) / 2)
	local size = camera.ViewportSize
	local at = Vector3.new(half * (2 * view.aside - size.X / math.max(size.Y, 1)), half * view.up, -depth)
	local away = Vector3.new(view.hidden.x, view.hidden.y, view.hidden.z) * (launcher.scale * (1 - out))
	launcherAt = camera.CFrame
		* CFrame.lookAt(at, Vector3.new(0, 0, -view.converge))
		* CFrame.new(away)
		* CFrame.Angles(math.rad(ShoulderStow.VIEW_PITCH) * (1 - out), 0, 0)
		* CFrame.new(0, 0, if launcher.lens then 0 else kick)
	local cframes: { CFrame } = {}
	for i, offset in launcher.offsets do
		cframes[i] = launcherAt * offset
	end
	Workspace:BulkMoveTo(launcher.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Where the pointer's light leaves, in the world, while the pilot sees one.
function ViewmodelController.designatorLens(): Vector3?
	local launcher = current and current.launcher
	local lens = launcher and launcher.shown and launcher.lens
	return if lens then launcherAt * lens else nil
end

-- The lights on the launcher the pilot sees (ShoulderMount.light).
function ViewmodelController.launcherLamps(): { BasePart }
	local launcher = current and current.launcher
	return if launcher then launcher.lamps else {}
end

-- A melee blow reaches so far that the left upper arm comes into the view (ArmPose.punchInView).
function ViewmodelController.showUpperArm(shown: boolean)
	local view = current
	if view then
		for part, transparency in view.upperArm do
			part.Transparency = if shown then transparency else 1
		end
	end
end

-- The launcher's muzzle in the world while the pilot sees it, or nil: tube `index`'s if it has one.
function ViewmodelController.launcherMuzzle(index: number?): Vector3?
	local launcher = current and current.launcher
	if launcher == nil or launcher.lens or not launcher.shown then
		return nil
	end
	local at = (if index then launcher.tubes[`Tube{index}`] else nil) or launcher.boca
	return if at then launcherAt * at else nil
end

function ViewmodelController.Init() end

function ViewmodelController.Start() end

return ViewmodelController
