--!strict
-- Draws the Light's camouflage (Data/Abilities.Cloak; docs/direccion-arte.md, "Efectos de los
-- Tácticos"): each part of the Frame turns into thin glass that bends what is behind it, in a wave from
-- the feet up while it comes on, its color, its lights and its shadow gone. It is never quite invisible: it
-- shows more the closer it is, below the reach within which it hides nothing, and the faster it moves.
-- It all comes back at once when it ends, so a rival notices. The pilot sees their own arms and weapon
-- as clearer glass. Everything here is only on this screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Pilots = require(ReplicatedStorage.Shared.Pilots)

local CloakFxController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer

-- Transparency of the glass.
local FAR = 0.96 -- standing still, beyond its reach
local EDGE = 0.94 -- right inside it
local NEAR = 0.8 -- at NEAR_AT studs: it shows, but never plainly (RAccess17, 2026-12-22)
local NEAR_AT = 20
local MOVING = 0.06 -- less at FAST studs per second
local FAST = 38
local OWN = 0.6
local TINT = Color3.fromHex("8A9096") -- the glass has no color of its own: no paint gives it away
local STEP = 0.01 -- it is only written again when it changes this much
local JITTER = 0.15 -- share of the rise each part may come late

type Kept =
	{ part: BasePart, material: Enum.Material, transparency: number, color: Color3, shadow: boolean, at: number }
type Cloaked = { parts: { Kept }, on: { [Kept]: boolean }, shown: number }

local cloaked: { [Model]: Cloaked } = {}
local random = Random.new()

-- What there is to hide, each with its turn in the wave: 0 at the feet, 1 at the top.
local function gather(model: Model): Cloaked
	local parts: { Kept } = {}
	local low, high = math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local y = part.Position.Y
			low, high = math.min(low, y), math.max(high, y)
			table.insert(parts, {
				part = part,
				material = part.Material,
				transparency = part.Transparency,
				color = part.Color,
				shadow = part.CastShadow,
				at = y,
			})
		end
	end
	for _, kept in parts do
		local height = (kept.at - low) / math.max(high - low, 1e-3)
		kept.at = height * (1 - JITTER) + random:NextNumber(0, JITTER)
	end
	return { parts = parts, on = {}, shown = -1 }
end

-- Shows the Frame again, as it was. DestructionFxController asks before it copies the pieces.
function CloakFxController.reveal(model: Model)
	local entry = cloaked[model]
	if entry == nil then
		return
	end
	cloaked[model] = nil
	for _, kept in entry.parts do
		kept.part.Material = kept.material
		kept.part.Transparency = kept.transparency
		kept.part.Color = kept.color
		kept.part.CastShadow = kept.shadow
	end
end

-- Hides the parts whose turn has come, `progress` 0 to 1 of the wave, behind glass of `transparency`.
local function hide(model: Model, progress: number, transparency: number)
	local entry = cloaked[model]
	if entry == nil then
		entry = gather(model)
		cloaked[model] = entry
	end
	local shown = math.floor(transparency / STEP + 0.5) * STEP
	local changed = shown ~= entry.shown
	entry.shown = shown
	for _, kept in entry.parts do
		local on = entry.on[kept]
		if not on and progress >= kept.at then
			entry.on[kept] = true
			kept.part.Material = Enum.Material.Glass
			kept.part.CastShadow = false
			kept.part.Color = TINT
		elseif not on or not changed then
			continue
		end
		-- Lights go out whole: glass would keep their glow.
		kept.part.Transparency = if kept.material == Enum.Material.Neon then 1 else shown
	end
end

-- How transparent another Frame is from here.
local function glass(root: BasePart, cloak: Abilities.Cloak): number
	local distance = (root.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude
	local near = math.clamp((distance - NEAR_AT) / (cloak.reach - NEAR_AT), 0, 1)
	local still = if distance > cloak.reach then FAR else NEAR + (EDGE - NEAR) * near
	local speed = root.AssemblyLinearVelocity.Magnitude
	return still - MOVING * math.min(speed / FAST, 1)
end

local function update()
	local seen: { [Model]: boolean } = {}
	for _, pilot in Pilots.all() do
		local frame = Frames.of(pilot)
		local root = frame and frame.PrimaryPart
		local cloak = root and FrameSimulation.cloakOf(root)
		local left = root and root:GetAttribute(Attr.Cloak)
		if
			frame == nil
			or root == nil
			or cloak == nil
			or type(left) ~= "number"
			or left <= 0
			or pilot:GetAttribute(Destruction.DOWN) == true
		then
			continue
		end
		local progress = 1 - math.clamp((left - cloak.time) / cloak.rise, 0, 1)
		if pilot == player then
			-- The own Frame is hidden from its pilot: what they see is its copy (ViewmodelController).
			local view = Workspace.CurrentCamera:FindFirstChild("Viewmodel")
			if view and view:IsA("Model") then
				seen[view] = true
				hide(view, progress, OWN)
			end
		else
			seen[frame] = true
			hide(frame, progress, glass(root, cloak))
		end
	end
	for model in cloaked do
		if not seen[model] then
			CloakFxController.reveal(model)
		end
	end
end

function CloakFxController.Init() end

function CloakFxController.Start()
	RunService:BindToRenderStep("CloakFx", Enum.RenderPriority.Camera.Value + 5, FrameBudget.wrap("CloakFx", update))
end

return CloakFxController
