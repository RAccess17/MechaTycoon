--!strict
-- Checks a part model against docs/direccion-arte.md ("Reglas de construcción con Parts",
-- "Materiales y paleta", "Presupuesto de rendimiento") and the socket names decided by
-- RAccess17 on 2026-12-14. Run it before moving a model out of Workspace/_Taller, and the
-- server runs it on every asset when a Studio session starts.
--
--   local problems = ModelValidator.validate(model, "Chassis")
--   local report = ModelValidator.validateAll(ReplicatedStorage.Assets.MechaParts)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)

local ModelValidator = {}

export type Kind = "Chassis" | "Legs" | "Arms" | "Weapon" | "Tactical" | "Shoulder" | "System"

-- Visual Part budget per model.
ModelValidator.BUDGET = table.freeze({
	Chassis = 90,
	Legs = 60,
	Arms = 40, -- 15 of them the phalanges of a five-fingered hand (Data/Hands)
	Weapon = 27, -- the Rifle has a bolt its reload moves (Data/Reloads)
	Tactical = 10,
	Shoulder = 15,
	System = 10,
} :: { [Kind]: number })

-- Attachments each kind must carry. Arms are checked by side below.
local REQUIRED: { [Kind]: { string } } = {
	Chassis = {
		"Anclaje_Piernas",
		"Anclaje_BrazoD",
		"Anclaje_BrazoI",
		"Anclaje_Hombro",
		"Anclaje_Nucleo",
		"Anclaje_Sistema",
		"Vista",
	},
	Legs = { "Montaje" },
	Arms = { "Montaje" },
	-- Weapons are two-handed: Montaje on the right hand's Agarre, Agarre_Apoyo for the left hand.
	Weapon = { "Montaje", "Agarre_Apoyo", "Boca" },
	Tactical = { "Montaje" },
	Shoulder = { "Montaje", "Boca" },
	System = { "Montaje" },
}

local ZONES = HitZones.ZONES
local PAINT_ZONES = { Primario = true, Secundario = true, Acento = true, Luz = true }
local FORBIDDEN_COLORS = { ["Bright blue"] = true, ["Lime green"] = true, ["Really red"] = true }
local MAX_NEON_SHARE = 0.05
local SMALL_DETAIL = 1 -- studs: details smaller than this must not cast shadows

local function surface(part: BasePart): number
	local s = part.Size
	return 2 * (s.X * s.Y + s.Y * s.Z + s.X * s.Z)
end

local function attachmentsIn(model: Model): { [string]: number }
	local found = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Attachment") then
			found[item.Name] = (found[item.Name] or 0) + 1
		end
	end
	return found
end

-- Parts held to the rest of the model by a weld or joint inside the model. Reads the joint
-- instances themselves: BasePart:GetJoints() only sees joints of parts in the Workspace,
-- and assets live in ReplicatedStorage.
local function weldedParts(model: Model): { [BasePart]: boolean }
	local held = {}
	for _, item in model:GetDescendants() do
		if not (item:IsA("WeldConstraint") or item:IsA("JointInstance")) then
			continue
		end
		-- Both classes expose Part0 and Part1 but share no typed base class.
		local joint = item :: any
		local a: BasePart?, b: BasePart? = joint.Part0, joint.Part1
		if a and b and a:IsDescendantOf(model) and b:IsDescendantOf(model) then
			held[a] = true
			held[b] = true
		end
	end
	return held
end

-- Returns every problem found; an empty list means the model passes.
function ModelValidator.validate(model: Model, kind: Kind): { string }
	local problems = {}
	local function fail(message: string)
		table.insert(problems, `{model.Name}: {message}`)
	end

	local root = model.PrimaryPart
	if root == nil or root.Name ~= "Root" then
		fail("PrimaryPart must be the Part named Root")
	elseif root.Transparency ~= 1 then
		fail("Root must be invisible (Transparency 1)")
	end

	local visual = model:FindFirstChild("Visual")
	if visual == nil or not visual:IsA("Folder") then
		fail("missing the Visual folder")
	end

	-- Sockets
	local attachments = attachmentsIn(model)
	local required = table.clone(REQUIRED[kind])
	if kind == "Arms" then
		if model.Name:find("_r_") then
			table.insert(required, "Agarre")
		else
			table.insert(required, "Montaje_Tactico")
			table.insert(required, "Apoyo")
		end
	end
	-- Arms are saved in the neutral pose ArmPose measures joint angles from (Data/ArmLimits):
	-- shoulder, elbow and wrist pivots hanging straight down from the arm's Root, in that order.
	local rigFolder = model:FindFirstChild("Rig")
	if kind == "Arms" and rigFolder and model.PrimaryPart then
		local mount = (model.PrimaryPart :: BasePart).CFrame
		local pivots: { Vector3 } = {}
		for _, boneName in { "UpperArm", "Forearm", "Hand" } do
			local bone = rigFolder:FindFirstChild(boneName)
			if bone and bone:IsA("BasePart") then
				table.insert(pivots, (mount:PointToObjectSpace(bone.Position)))
			end
		end
		for i = 2, #pivots do
			local step = pivots[i] - pivots[i - 1]
			if math.abs(step.X) > 0.05 or math.abs(step.Z) > 0.05 or step.Y >= 0 then
				fail("arm bones must hang straight down from the Root (the neutral pose)")
				break
			end
		end
	end

	for _, name in required do
		if attachments[name] == nil then
			fail(`missing Attachment {name}`)
		elseif attachments[name] > 1 then
			fail(`Attachment {name} appears {attachments[name]} times`)
		end
	end

	-- Hitbox: chassis only, every zone covered by one or more boxes (Zone or Zone_Suffix)
	local hitbox = model:FindFirstChild("Hitbox")
	if kind == "Chassis" then
		if hitbox == nil then
			fail("missing the Hitbox folder")
		else
			local covered: { [string]: boolean } = {}
			for _, box in hitbox:GetChildren() do
				local zone = HitZones.zoneOf(box.Name)
				if zone == nil or not box:IsA("BasePart") then
					fail(`Hitbox/{box.Name} is not a Part named after a zone`)
					continue
				end
				covered[zone] = true
				if box.Transparency ~= 1 or box.CanCollide or box.CanTouch or not box.CanQuery then
					fail(`Hitbox/{box.Name} must be invisible, query-only (CanQuery on, CanCollide and CanTouch off)`)
				end
				if not CollectionService:HasTag(box, "AimTarget") then
					fail(`Hitbox/{box.Name} needs the AimTarget tag`)
				end
			end
			for _, zone in ZONES do
				if not covered[zone] then
					fail(`Hitbox is missing zone {zone}`)
				end
			end
		end
	elseif hitbox then
		fail("only a chassis carries a Hitbox")
	end

	-- Visual parts
	local held = weldedParts(model)
	local count, area, neon = 0, 0, 0
	local siblings: { [Instance]: { [string]: boolean } } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			fail(`no scripts allowed ({item:GetFullName()})`)
		end
		local parent = item.Parent :: Instance
		siblings[parent] = siblings[parent] or {}
		if siblings[parent][item.Name] and not item:IsA("JointInstance") and not item:IsA("WeldConstraint") then
			fail(`two children of {parent.Name} are named {item.Name} (syncback needs unique names)`)
		end
		siblings[parent][item.Name] = true

		if item:IsA("BasePart") and visual and item:IsDescendantOf(visual) then
			count += 1
			local where = item:GetFullName()
			if item.CanCollide or item.CanTouch or item.CanQuery then
				fail(`{where}: Visual parts need CanCollide, CanTouch and CanQuery off`)
			end
			if not item.Massless then
				fail(`{where}: Visual parts must be Massless`)
			end
			if FORBIDDEN_COLORS[item.BrickColor.Name] then
				fail(`{where}: stock color {item.BrickColor.Name} is not in the palette`)
			end
			local zone = item:GetAttribute("PaintZone")
			if zone ~= nil and not PAINT_ZONES[zone :: any] then
				fail(`{where}: PaintZone must be Primario, Secundario, Acento or Luz`)
			end
			if item.CastShadow and math.max(item.Size.X, item.Size.Y, item.Size.Z) < SMALL_DETAIL then
				fail(`{where}: details under {SMALL_DETAIL} stud must not cast shadows`)
			end
			if item:IsA("UnionOperation") and item.CollisionFidelity ~= Enum.CollisionFidelity.Box then
				fail(`{where}: Unions use CollisionFidelity Box`)
			end
			if not held[item] then
				fail(`{where}: not welded to the model`)
			end
			if item.Transparency < 1 then
				area += surface(item)
				if item.Material == Enum.Material.Neon then
					neon += surface(item)
				end
			end
		end
	end
	-- Joints point at the bones they hang from. Rojo's live sync does not update a reference on
	-- an existing joint that should point at a part it creates in the same change (the legs
	-- lost their hips that way when the Pelvis bone arrived), so a place saved before such a
	-- change keeps stale references until they are fixed and the place saved again.
	local rig = model:FindFirstChild("Rig")
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") and item.Part0 ~= item.Parent then
			fail(`{item:GetFullName()}: Part0 must be its parent, {(item.Parent :: Instance).Name}`)
		end
		local shell = item.Parent
		if item:IsA("WeldConstraint") and shell and shell.Parent and shell.Parent.Parent == visual and rig then
			local boneName = (shell.Parent :: Instance).Name:gsub("Shell$", "")
			local bone = rig:FindFirstChild(boneName)
			if (shell.Parent :: Instance).Name:match("Shell$") and bone and item.Part0 ~= bone then
				fail(`{item:GetFullName()}: a {(shell.Parent :: Instance).Name} part welds to Rig/{bone.Name}`)
			end
		end
	end

	local budget = ModelValidator.BUDGET[kind]
	if count > budget then
		fail(`{count} visual parts, over the {kind} budget of {budget}`)
	end
	if area > 0 and neon / area > MAX_NEON_SHARE then
		fail(`Neon is {math.floor(neon / area * 1000) / 10} % of the surface (max 5 %)`)
	end
	return problems
end

-- Validates every model under Assets/MechaParts/<Slot>/<id>. Returns the problems and the
-- visual part count of each model.
function ModelValidator.validateAll(mechaParts: Instance): ({ string }, { [string]: number })
	local problems, counts = {}, {}
	for _, slotFolder in mechaParts:GetChildren() do
		local kind = slotFolder.Name :: Kind
		if ModelValidator.BUDGET[kind] == nil then
			table.insert(problems, `unknown slot folder {slotFolder.Name}`)
			continue
		end
		for _, model in slotFolder:GetChildren() do
			if not model:IsA("Model") then
				table.insert(problems, `{slotFolder.Name}/{model.Name} is not a Model`)
				continue
			end
			for _, problem in ModelValidator.validate(model, kind) do
				table.insert(problems, problem)
			end
			local visual = model:FindFirstChild("Visual")
			local count = 0
			if visual then
				for _, item in visual:GetDescendants() do
					if item:IsA("BasePart") then
						count += 1
					end
				end
			end
			counts[`{slotFolder.Name}/{model.Name}`] = count
		end
	end
	return problems, counts
end

return ModelValidator
