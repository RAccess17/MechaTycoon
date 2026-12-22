--!strict
-- What the Hangar shows of the world (docs/ui-ux.md, "Hangar"; asked by RAccess17 on 2026-12-21):
-- the player's whole Frame with nothing in front of it, wearing the build the screen is looking
-- at, mounted or not. It is a local Frame built by the same FrameBuilder as the real one; the
-- server's showcase, the console and the avatars are hidden from this player meanwhile. The camera
-- stands still where the screen's panels leave room (Logic/HangarFraming) and the Frame turns.
-- Nothing here changes the loadout: MenuController asks the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local Build = require(ReplicatedStorage.Shared.Logic.Build)
local BuildRules = require(ReplicatedStorage.Shared.Data.BuildRules)
local FrameBudget = require(script.Parent.FrameBudget)
local FrameBuilder = require(ReplicatedStorage.Shared.FrameBuilder)
local Frames = require(ReplicatedStorage.Shared.Frames)
local HangarFraming = require(ReplicatedStorage.Shared.Logic.HangarFraming)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Tuning = require(ReplicatedStorage.Shared.Data.HangarTuning)

local Tokens = require(script.Parent.UI.Styles.Tokens)

local HangarView = {}

-- The models a slot's part is made of, if more than the one named like it: a chassis brings its arms.
local MODELS: { [string]: { string } } = { Chassis = { "Chassis", "ArmR", "ArmL" } }
-- The slot behind all the others: never hidden, and its fill would tint what it carries.
local BACKDROP = "Chassis"

local STEP = "HangarView"
-- The slot whose part is on the Frame's back: choosing it turns the Frame around.
local BEHIND = "System"
local SLOTS: { string } = {}
for _, slots in { BuildRules.REQUIRED_SLOTS, BuildRules.OPTIONAL_SLOTS } do
	for _, slot in slots do
		table.insert(SLOTS, slot)
	end
end
local player = Players.LocalPlayer

type View = {
	bay: Instance,
	spot: CFrame, -- where the Frame's feet stand, facing out of the bay
	lamps: { BasePart },
	model: Model?,
	wearing: string, -- the build `model` was made for
	marked: string, -- what the outlines in `model` were made for
	yaw: number,
	turnTo: number?, -- the yaw it is turning to on its own
	facing: string?, -- the slot chosen when it last turned
	from: CFrame, -- the avatar's camera when it opened
	openedAt: number,
	hidden: { [Instance]: boolean },
}

local view: View? = nil
local free: HangarFraming.Area = { left = 0, right = 1, top = 0, bottom = 1 }
local turnStick: () -> number = function()
	return 0
end

local function setHidden(root: Instance?, on: boolean, hidden: { [Instance]: boolean })
	if root == nil then
		return
	end
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.LocalTransparencyModifier = if on then 1 else 0
			hidden[item] = on or nil
		elseif item:IsA("LayerCollector") then
			item.Enabled = not on
			hidden[item] = on or nil
		end
	end
end

-- Every frame: Roblox's own camera scripts rewrite the avatar's transparency, and the server
-- rebuilds the showcase after each change.
local function hideTheRest(current: View)
	setHidden(current.bay:FindFirstChild("Showcase"), true, current.hidden)
	setHidden(current.bay:FindFirstChild(Base.CONSOLE_MODEL, true), true, current.hidden)
	for _, other in Players:GetPlayers() do
		if other.Character and not Frames.isFrame(other.Character) then
			setHidden(other.Character, true, current.hidden)
		end
	end
end

local function showTheRest(current: View)
	for item in current.hidden do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.LocalTransparencyModifier = 0
		elseif item:IsA("LayerCollector") then
			item.Enabled = true
		end
	end
end

local function update(dt: number)
	local current = view
	local camera = Workspace.CurrentCamera
	if current == nil or camera == nil then
		return
	end
	hideTheRest(current)
	local stick = turnStick()
	local turnTo = current.turnTo
	if stick ~= 0 then
		current.turnTo = nil
	elseif turnTo then
		-- The short way around.
		local left = (turnTo - current.yaw + math.pi) % (2 * math.pi) - math.pi
		local step = Tuning.FACE_TURN * dt
		if math.abs(left) <= step then
			current.yaw, current.turnTo = turnTo, nil
		else
			current.yaw += math.sign(left) * step
		end
	end
	current.yaw += stick * Tuning.STICK_TURN * dt
	local root = current.model and current.model.PrimaryPart
	if root then
		root.CFrame = current.spot * CFrame.Angles(0, current.yaw, 0) * CFrame.new(0, FrameBuilder.ROOT_HEIGHT, 0)
	end
	local size = camera.ViewportSize
	local distance, right, up = HangarFraming.place(
		free,
		size.X / math.max(size.Y, 1),
		Tuning.FIELD_OF_VIEW,
		Tuning.FRAME_WIDTH,
		Tuning.FRAME_HEIGHT
	)
	local center = current.spot * CFrame.new(0, Tuning.FRAME_CENTER, 0)
	-- Turned to face the Frame's front, then back away from it.
	local goal = center
		* CFrame.Angles(0, math.pi, 0)
		* CFrame.Angles(-Tuning.PITCH, 0, 0)
		* CFrame.new(right, up, distance)
	local t = math.clamp((os.clock() - current.openedAt) / Tuning.ENTER_TIME, 0, 1)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Tuning.FIELD_OF_VIEW
	camera.CFrame = current.from:Lerp(goal, 1 - (1 - t) * (1 - t)) -- Quad out
end

local function lightUp(spot: CFrame): { BasePart }
	local lamps: { BasePart } = {}
	local center = (spot * CFrame.new(0, Tuning.FRAME_CENTER, 0)).Position
	for _, lamp in Tuning.LAMPS do
		local part = Instance.new("Part")
		part.Name = "HangarLamp"
		part.Size = Vector3.one
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CFrame = CFrame.lookAt(spot * lamp.at, center)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Angle = Tuning.LAMP_ANGLE
		light.Range = Tuning.LAMP_RANGE
		light.Brightness = lamp.brightness
		light.Color = lamp.color
		light.Shadows = false
		light.Parent = part
		part.Parent = Workspace
		table.insert(lamps, part)
	end
	return lamps
end

-- Opens the view on the player's own bay. False if the bay is not there (streamed out).
function HangarView.open(): boolean
	local index = player:GetAttribute("Bay") -- BayService
	local base = Workspace:FindFirstChild(Base.FOLDER)
	local bay = if type(index) == "number" and base
		then base:FindFirstChild(string.format("Bahia_%02d", index))
		else nil
	local spot = bay and bay:FindFirstChild(Base.SHOWCASE, true)
	local camera = Workspace.CurrentCamera
	if bay == nil or camera == nil or not (spot and spot:IsA("Attachment")) then
		return false
	end
	HangarView.close()
	view = {
		bay = bay,
		spot = spot.WorldCFrame,
		lamps = lightUp(spot.WorldCFrame),
		model = nil,
		wearing = "",
		marked = "",
		yaw = Tuning.START_YAW,
		from = camera.CFrame,
		openedAt = os.clock(),
		hidden = {},
	}
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, FrameBudget.wrap(STEP, update))
	return true
end

function HangarView.close()
	local current = view
	if current == nil then
		return
	end
	view = nil
	RunService:UnbindFromRenderStep(STEP)
	if current.model then
		current.model:Destroy()
	end
	for _, lamp in current.lamps do
		lamp:Destroy()
	end
	showTheRest(current)
end

-- Dresses the Frame with these parts and paint. Rebuilds it only if they changed.
function HangarView.wear(slots: Build.Slots, paint: { [string]: number })
	local current = view
	if current == nil then
		return
	end
	local words: { string } = {}
	for slot, partId in slots do
		table.insert(words, `{slot}={partId}`)
	end
	for zone, index in paint do
		table.insert(words, `{zone}={index}`)
	end
	table.sort(words)
	local wearing = table.concat(words, " ")
	if wearing == current.wearing then
		return
	end
	local model = FrameBuilder.statue({
		slots = slots,
		weight = Build.totals(slots, MechaParts).weight,
		paint = paint,
		at = current.spot * CFrame.Angles(0, current.yaw, 0),
	}, "HangarPreview", Workspace)
	if model == nil then
		return -- keeps the last one that could be built
	end
	if current.model then
		current.model:Destroy()
	end
	-- What the pointer can find (slotAt); the hitboxes and the movement body stay out of it.
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanQuery = item.Transparency < 1
		end
	end
	current.model = model
	current.wearing = wearing
	current.marked = ""
end

local function modelsOf(slot: string): { string }
	return MODELS[slot] or { slot }
end

-- Outlines the chosen slot's part, or fills the one under the pointer (RAccess17, 2026-12-21).
function HangarView.mark(chosen: string?, hovered: string?)
	local current = view
	local model = current and current.model
	if current and current.facing ~= chosen then
		if chosen == BEHIND then
			current.turnTo = Tuning.START_YAW + math.pi
		elseif current.facing == BEHIND then
			current.turnTo = Tuning.START_YAW
		end
		current.facing = chosen
	end
	local marked = `{chosen or ""}/{hovered or ""}`
	if current == nil or model == nil or current.marked == marked then
		return
	end
	current.marked = marked
	for _, child in model:GetChildren() do
		if child:IsA("Highlight") then
			child:Destroy()
		end
	end
	-- One slot at a time: where two highlights cross, the one in front hides the other, so the
	-- chosen weapon's outline would cover the fill of the Tactical behind it. The line and the button
	-- still show which one is chosen.
	local slot = hovered or chosen
	if slot == nil then
		return
	end
	for _, name in modelsOf(slot) do
		local item = model:FindFirstChild(name)
		if item then
			local highlight = Instance.new("Highlight")
			highlight.Adornee = item
			-- Seen through the Frame, so a part behind another still shows where it is.
			highlight.DepthMode = if slot == BACKDROP and slot == hovered
				then Enum.HighlightDepthMode.Occluded
				else Enum.HighlightDepthMode.AlwaysOnTop
			highlight.OutlineColor = Tokens.color.acero200
			highlight.OutlineTransparency = if slot == chosen then 0 else 1
			highlight.FillColor = Tokens.color.acero200
			highlight.FillTransparency = if slot == hovered then Tuning.HOVER_FILL else 1
			highlight.Parent = model
		end
	end
end

-- The slot whose part is under a point of the screen (an InputObject's position), or nil.
function HangarView.slotAt(point: Vector2): string?
	local camera = Workspace.CurrentCamera
	local model = view and view.model
	if camera == nil or model == nil then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local ray = camera:ScreenPointToRay(point.X, point.Y)
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * Tuning.POINTER_REACH, params)
	if hit == nil then
		return nil
	end
	for _, slot in SLOTS do
		for _, name in modelsOf(slot) do
			local item = model:FindFirstChild(name)
			if item and (hit.Instance == item or hit.Instance:IsDescendantOf(item)) then
				return slot
			end
		end
	end
	return nil
end

-- The part of the screen the panels leave for the Frame, in shares of it.
function HangarView.setFree(area: HangarFraming.Area)
	free = area
end

-- Turns the Frame by a drag of `pixels` across the screen.
function HangarView.drag(pixels: number)
	if view then
		view.yaw += pixels * Tuning.DRAG_TURN
		view.turnTo = nil
	end
end

-- Where the Frame's turn comes from with a gamepad: -1 to 1, read every frame (MenuController).
function HangarView.setStick(read: () -> number)
	turnStick = read
end

-- Where a slot's part is on the screen, in real pixels, or nil.
function HangarView.pointOf(slot: string): Vector2?
	local camera = Workspace.CurrentCamera
	local item = view and view.model and view.model:FindFirstChild(slot)
	if camera == nil or item == nil then
		return nil
	end
	-- Its biggest part, not its center: between two legs there is nothing to point at.
	local part = if item:IsA("BasePart") then item else nil
	local biggest = 0
	for _, piece in item:GetDescendants() do
		if piece:IsA("BasePart") and piece.Transparency < 1 then
			local volume = piece.Size.X * piece.Size.Y * piece.Size.Z
			if volume > biggest then
				part, biggest = piece, volume
			end
		end
	end
	if part == nil then
		return nil
	end
	local point = camera:WorldToViewportPoint(part.Position)
	return if point.Z > 0 then Vector2.new(point.X, point.Y) else nil
end

return HangarView
