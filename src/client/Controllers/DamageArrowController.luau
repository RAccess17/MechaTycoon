--!strict
-- The arrow at the way that hurts the most (docs/ui-ux.md, "Daño recibido"; asked for by RAccess17 on
-- 2026-12-24): a real one, in 3D, under the crosshair and before the weapon, pointing at where the damage comes
-- from, up and down too. It only points, but for a hit that lands from out of the view, which goes first
-- (Logic/DamageRing.worst): then it is bigger and stabs that way over and over until the pilot turns to it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DamageRing = require(ReplicatedStorage.Shared.Logic.DamageRing)
local DamageState = require(script.Parent.Parent.UI.State.DamageState)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Tokens = require(script.Parent.Parent.UI.Styles.Tokens)

local DamageArrowController = {}

local player = Players.LocalPlayer

local DEPTH = 0.75 -- studs before the camera without zoom: past the cockpit's frame, nearer than the weapon
local DOWN = 0.45 -- of half the screen's height, under the crosshair
local LENGTH = 0.075 -- its half length, in the same measure
local THICKNESS = 0.03
local TILT = math.rad(40) -- its nose down onto the pilot's side, so its shape reads from behind
local TURN_RATE = 16 -- 1/s: how fast it swings to a new way
local POP = 0.22 -- seconds it jumps for at each hit
local STAB_TIME = 0.34 -- seconds from one stab to the next
local STAB = 0.6 -- how far each one goes, times its half length
local OUT_SCALE = 1.5
local IN_CLEAR = 0.3 -- how clear it is for a way in the view

-- The outline of the arrow lying on its plane, nose to -Z: a notched head.
local NOSE, WING, NOTCH = Vector3.new(0, 0, -1), Vector3.new(0.82, 0, 0.8), Vector3.new(0, 0, 0.38)

type Arrow = { model: Model, root: BasePart, plates: { BasePart }, clear: number }

local arrow: Arrow? = nil
local heading: CFrame? = nil -- the turn it is drawn at

local function wedge(model: Model, root: BasePart, size: Vector3, at: CFrame): BasePart
	local part = Instance.new("WedgePart")
	part.Size = size
	part.Color = Tokens.color.alarma
	part.Material = Enum.Material.Neon
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = root, part, at
	weld.Parent = part
	part.Parent = model
	return part
end

-- A flat triangle `thick` deep, of two wedges back to back on its longest side.
local function triangle(add: (size: Vector3, at: CFrame) -> (), a: Vector3, b: Vector3, c: Vector3, thick: number)
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	if bc >= ab and bc >= ca then
		a, b, c = b, c, a
	elseif ca >= ab and ca >= bc then
		a, b, c = c, a, b
	end
	-- a-b is the longest side now, and c's foot falls on it.
	local along = (b - a).Unit
	local foot = a + along * (c - a):Dot(along)
	local up = c - foot
	local normal = along:Cross(up).Unit
	for _, corner in { a, b } do
		local base = corner - foot
		-- A wedge is highest at its +Z end.
		local back = -base.Unit
		local size = Vector3.new(thick, up.Magnitude, base.Magnitude)
		local middle = (corner + c) / 2
		add(size, CFrame.fromMatrix(middle, up.Unit:Cross(back), up.Unit, back))
	end
	assert(normal.Magnitude > 0, "a flat triangle")
end

local function build(camera: Camera, unit: number): Arrow
	local model = Instance.new("Model")
	model.Name = "DamageArrow"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.05
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Parent = model
	local plates: { BasePart } = {}
	local half = LENGTH * unit
	local thick = THICKNESS * unit
	for _, side in { -1, 1 } do
		triangle(function(size: Vector3, at: CFrame)
			table.insert(plates, wedge(model, root, size, at))
		end, NOSE * half, WING * Vector3.new(side, 1, 1) * half, NOTCH * half, thick)
	end
	model.Parent = camera
	return { model = model, root = root, plates = plates, clear = 0 }
end

local function hide()
	if arrow then
		arrow.model:Destroy()
		arrow = nil
	end
	heading = nil
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local frame = Frames.of(player)
	if camera == nil or frame == nil or player:GetAttribute(Destruction.DOWN) == true then
		DamageState.clear()
		return hide()
	end
	local way = DamageRing.worst(DamageState.ways())
	if way == nil then
		return hide()
	end
	-- As big at any zoom: farther as the view narrows (as the cockpit, CockpitController).
	local wide = math.tan(math.rad(camera.FieldOfView) / 2)
	local unit = DEPTH -- half the screen's height there is this at a 90 degree view
	local current = arrow
	if current == nil or current.model.Parent ~= camera then
		hide()
		current = build(camera, unit)
		arrow = current
	end
	local shown = current :: Arrow
	-- The way as the pilot's eye has it: to the side and, over or under the view's middle, up or down.
	local toward = camera.CFrame:VectorToObjectSpace(Vector3.new(way.x, way.y, way.z)).Unit
	local want = CFrame.Angles(0, math.atan2(-toward.X, -toward.Z), 0)
		* CFrame.Angles(math.asin(math.clamp(toward.Y, -1, 1)), 0, 0)
	local turn = (heading or want):Lerp(want, 1 - math.exp(-TURN_RATE * dt))
	heading = turn

	local now = os.clock()
	local fresh = math.max(1 - (now - way.at) / POP, 0)
	local scale = (0.8 + 0.35 * way.size) * (1 + 0.25 * fresh * fresh)
	local stab, clear = 0, 1 - way.alpha
	if way.out then
		local t = now % STAB_TIME / STAB_TIME
		stab = (1 - t) ^ 2 * STAB
		scale *= OUT_SCALE
	else
		clear = 1 - way.alpha * (1 - IN_CLEAR)
	end
	-- Bigger is nearer: its parts are never resized.
	local depth = unit / wide / scale
	local flat = CFrame.new(0, -DOWN * wide * depth, -depth) * CFrame.Angles(TILT, 0, 0) * turn
	shown.root.CFrame = camera.CFrame * flat * CFrame.new(0, 0, -stab * LENGTH * unit)
	if math.abs(clear - shown.clear) > 0.01 then
		shown.clear = clear
		for _, plate in shown.plates do
			plate.Transparency = clear
		end
	end
end

function DamageArrowController.Init() end

function DamageArrowController.Start()
	RunService:BindToRenderStep(
		"DamageArrow",
		Enum.RenderPriority.Camera.Value + 9,
		FrameBudget.wrap("DamageArrow", update)
	)
end

return DamageArrowController
