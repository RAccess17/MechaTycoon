--!strict
-- Where the own Mortar's next shell will land, while there is one still to leave: the beam of the pointer in the
-- corner of the cockpit (client/Designator) and a hologram on the ground, as wide as the blast. Its pilot
-- alone sees them; the marks of shells already in the air, which everyone sees, are RocketController's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local LobAim = require(ReplicatedStorage.Shared.Simulation.LobAim)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local ViewmodelController = require(script.Parent.ViewmodelController)

local MortarSightController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer

-- Amber, as the cockpit's own light.
local GLASS = Color3.fromHex("FFC27A")
local LASER = Color3.fromHex("FF5A2A")
local DASHES = 12
local TURN = 0.7 -- radians a second the ring turns
local HOOPS = 3 -- that come down the column, as the shell will
local HOOP_SIDES = 8
local HOOP_RADIUS = 3.5
local COLUMN = 34 -- studs
local FALL = 1.2 -- times a second a hoop comes down
local LIFT = 0.3

type Sight = { model: Model, beam: Part, column: Part, dashes: { Part }, cross: { Part }, hoops: { { Part } } }
local sight: Sight? = nil

local function number(root: BasePart, name: string): number
	local value = root:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function build(): Sight
	local model = Instance.new("Model")
	model.Name = "MortarSight"
	local function piece(color: Color3, clear: number): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = color
		part.Transparency = clear
		part.Parent = model
		return part
	end
	local function many(count: number, clear: number): { Part }
		local list: { Part } = {}
		for index = 1, count do
			list[index] = piece(GLASS, clear)
		end
		return list
	end
	local hoops: { { Part } } = {}
	for index = 1, HOOPS do
		hoops[index] = many(HOOP_SIDES, 0.4)
	end
	return {
		model = model,
		beam = piece(LASER, 0.45),
		column = piece(GLASS, 0.6),
		dashes = many(DASHES, 0.2),
		cross = many(4, 0.2),
		hoops = hoops,
	}
end

-- The point the next shell goes to and its blast's radius, or nil with none to leave.
local function nextShell(root: BasePart): (Vector3?, Vector3, number)
	local ability = Abilities[root:GetAttribute(Attr.Shoulder) :: string]
	local salvo = ability and ability.salvo
	local arc = salvo and salvo.projectile.arc
	if ability == nil or salvo == nil or arc == nil then
		return nil, Vector3.yAxis, 0
	end
	-- What a Module adds to the salvo is added to the hold too (FrameSimulation).
	local after = ability.hold - salvo.interval * (salvo.count - 1)
	if number(root, Attr.ShoCharge) <= 0 and number(root, Attr.ShoLeft) <= after then
		return nil, Vector3.yAxis, 0
	end
	local eye, look = FrameSimulation.eye(root), Workspace.CurrentCamera.CFrame.LookVector
	local params = ShotGroups.params(ShotGroups.SHOT, { root.Parent :: Instance })
	local met = Workspace:Raycast(eye, look * arc.reach, params)
	local at, normal = LobAim.ground(eye, look, if met then met.Distance else arc.reach)
	return at, normal, salvo.projectile.rocket.radius
end

local function draw(shown: Sight, lens: Vector3, at: Vector3, normal: Vector3, radius: number)
	local now = os.clock()
	local way = at - lens
	shown.beam.Size = Vector3.new(0.12, 0.12, math.max(way.Magnitude, 0.05))
	shown.beam.CFrame = CFrame.lookAt(lens + way / 2, at)
	-- On the ground, whatever its slope.
	local side = if math.abs(normal.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local right = normal:Cross(side).Unit
	local flat = CFrame.fromMatrix(at + normal * LIFT, right, normal)
	local long = 2 * math.pi * radius / DASHES * 0.55
	for index, dash in shown.dashes do
		dash.Size = Vector3.new(long, 0.12, 0.5)
		dash.CFrame = flat * CFrame.Angles(0, now * TURN + 2 * math.pi * index / DASHES, 0) * CFrame.new(0, 0, -radius)
	end
	for index, bar in shown.cross do
		bar.Size = Vector3.new(0.4, 0.12, radius * 0.45)
		bar.CFrame = flat * CFrame.Angles(0, math.pi / 2 * index, 0) * CFrame.new(0, 0, -radius * 0.5)
	end
	shown.column.Size = Vector3.new(0.25, COLUMN, 0.25)
	shown.column.CFrame = CFrame.new(at + Vector3.new(0, COLUMN / 2, 0))
	local width = 2 * HOOP_RADIUS * math.tan(math.pi / HOOP_SIDES)
	for index, hoop in shown.hoops do
		local t = (now * FALL + index / HOOPS) % 1
		for i, bar in hoop do
			bar.Size = Vector3.new(width, 0.2, 0.2)
			bar.Transparency = 1 - 0.7 * math.sin(t * math.pi)
			bar.CFrame = CFrame.new(at + Vector3.new(0, COLUMN * (1 - t), 0))
				* CFrame.Angles(0, 2 * math.pi * i / HOOP_SIDES, 0)
				* CFrame.new(0, 0, -HOOP_RADIUS)
		end
	end
end

local function update()
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local lens = ViewmodelController.designatorLens()
	local at: Vector3?, normal, radius = nil, Vector3.yAxis, 0
	if root and lens then
		at, normal, radius = nextShell(root)
	end
	if at == nil or lens == nil then
		if sight then
			sight.model.Parent = nil
		end
		return
	end
	local shown = sight or build()
	sight = shown
	draw(shown, lens, at :: Vector3, normal, radius)
	shown.model.Parent = Workspace
end

function MortarSightController.Init() end

function MortarSightController.Start()
	RunService:BindToRenderStep(
		"MortarSight",
		Enum.RenderPriority.Camera.Value + 4,
		FrameBudget.wrap("MortarSight", update)
	)
end

return MortarSightController
