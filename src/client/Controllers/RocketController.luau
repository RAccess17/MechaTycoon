--!strict
-- Draws rockets (docs/combate-controles.md, "Proyectiles"). The server flies them and decides
-- the explosion; this only draws. The own shot shows at once (predict, from the simulation's
-- shot), and is swapped for the server's rocket when RocketLaunched arrives. Other Frames'
-- rockets start when theirs arrive. Each starts at its weapon's Boca and eases onto the true
-- flight line from the cockpit point within CONVERGE seconds, so it leaves the barrel yet goes
-- exactly where the server's does. A drawn rocket that meets something hides there and flashes
-- its blast at once, as a prediction: only a look, since damage and hit markers still wait for
-- the server (Hit). When the server's explosion arrives it is drawn only if it landed elsewhere
-- (the target dashed away, a correction). Without that, the blast trails the impact by a round
-- trip: 0.4 s in a Studio playtest. Phase 0 placeholders: the rocket and blast shapes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Blast = require(ReplicatedStorage.Shared.Logic.Blast)
local CameraController = require(script.Parent.CameraController)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponPose = require(ReplicatedStorage.Shared.Logic.WeaponPose)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local RocketController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer

local CONVERGE = 0.12 -- seconds from the Boca onto the flight line
local WAIT_FOR_SERVER = 1 -- seconds a hidden rocket waits for its explosion
local SAME_BLAST = 4 -- studs: a server blast this close to the predicted one is the same
local BODY_COLOR = Color3.fromHex("1E2124")
local FLAME_COLOR = Color3.fromHex("FF8A3D")
local BLAST_COLOR = Color3.fromHex("FF8A3D")
local BLAST_TIME = 0.22
local BLAST_GROW = 0.6 -- the flash reaches this share of the damage radius
-- Camera shake from a blast within SHAKE_RANGE radii of the eye.
local SHAKE_TRAUMA = 0.7
local SHAKE_RANGE = 3

type Drawn = {
	shooter: Player,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	lifetime: number,
	started: number,
	offset: Vector3, -- from the flight line to the Boca at launch; eases to zero
	last: Vector3,
	stoppedAt: number?,
	blastAt: Vector3?, -- where this screen already drew the blast
	radius: number,
	body: Part,
	flame: Part,
}

local drawn: { [string]: Drawn } = {}

local function keyOf(shooter: Player, shot: number): string
	return `{shooter.UserId}:{shot}`
end

-- Where a Frame's shots leave: its weapon's Boca, or `fallback` if it has none. The own Frame's
-- leave the cockpit viewmodel's Boca, where its pilot sees the weapon.
function RocketController.muzzleOf(character: Model, fallback: Vector3): Vector3
	if character == Frames.of(Players.LocalPlayer) then
		local seen = ViewmodelController.muzzle()
		if seen then
			return seen
		end
	end
	local weaponModel = character:FindFirstChild("Weapon")
	local boca = weaponModel and weaponModel:FindFirstChild("Boca", true)
	return if boca and boca:IsA("Attachment") then boca.WorldPosition else fallback
end

local function piece(size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = size
	part.Parent = Workspace
	return part
end

local function remove(key: string)
	local rocket = drawn[key]
	if rocket then
		rocket.body:Destroy()
		rocket.flame:Destroy()
		drawn[key] = nil
	end
end

local function start(shooter: Player, shot: number, origin: Vector3, direction: Vector3, weaponId: string)
	local weapon = Weapons[weaponId]
	local rocket = weapon and weapon.rocket
	local character = Frames.of(shooter)
	if weapon == nil or rocket == nil or character == nil then
		return
	end
	local key = keyOf(shooter, shot)
	remove(key)
	local muzzle = RocketController.muzzleOf(character, origin)
	drawn[key] = {
		shooter = shooter,
		origin = origin,
		direction = direction,
		speed = rocket.speed,
		lifetime = Blast.lifetime(weapon, rocket),
		started = os.clock(),
		offset = muzzle - origin,
		last = muzzle,
		radius = rocket.radius,
		body = piece(Vector3.new(0.6, 0.6, 2.2), BODY_COLOR, Enum.Material.Metal),
		flame = piece(Vector3.new(0.45, 0.45, 0.45), FLAME_COLOR, Enum.Material.Neon),
	}
end

-- The own Frame fired a rocket: draw it now along the same ray the simulation used.
function RocketController.predict(root: BasePart, shot: number)
	local weaponId = root:GetAttribute(Attr.Weapon) :: string
	local weapon = Weapons[weaponId]
	if weapon == nil then
		return
	end
	local origin, direction = FrameSimulation.shotRay(root, Workspace.CurrentCamera.CFrame, shot, weapon.spread)
	start(player, shot, origin, direction, weaponId)
end

local function onLaunched(value: { Shooter: Player, Shot: number, Origin: Vector3, Direction: Vector3 })
	local key = keyOf(value.Shooter, value.Shot)
	local own = drawn[key]
	if own then
		-- The server's rocket replaces the predicted one: same moment, the server's line.
		own.origin = value.Origin
		own.direction = value.Direction
		return
	end
	if value.Shooter == player then
		return -- already exploded here, or a correction took the shot back
	end
	local character = Frames.of(value.Shooter)
	local root = character and character.PrimaryPart
	if root == nil then
		return
	end
	start(value.Shooter, value.Shot, value.Origin, value.Direction, root:GetAttribute(Attr.Weapon) :: string)
end

-- Draws a blast of `radius` at `at` and shakes the cockpit camera if it is close: rockets here,
-- destroyed Frames from DestructionFxController.
function RocketController.blast(at: Vector3, radius: number)
	local flash = piece(Vector3.one, BLAST_COLOR, Enum.Material.Neon)
	flash.Shape = Enum.PartType.Ball
	flash.Position = at
	local began = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - began) / BLAST_TIME
		if t >= 1 then
			connection:Disconnect()
			flash:Destroy()
			return
		end
		flash.Size = Vector3.one * math.max(1, radius * 2 * BLAST_GROW * WeaponPose.ease(t))
	end)

	local eye = Workspace.CurrentCamera.CFrame.Position
	local closeness = 1 - (eye - at).Magnitude / (radius * SHAKE_RANGE)
	if closeness > 0 then
		CameraController.addTrauma(SHAKE_TRAUMA * closeness)
	end
end

local function onExploded(value: { Shooter: Player, Shot: number, At: Vector3 })
	local key = keyOf(value.Shooter, value.Shot)
	local predicted = drawn[key]
	remove(key)
	if predicted and predicted.blastAt and (predicted.blastAt - value.At).Magnitude <= SAME_BLAST then
		return -- already drawn at the impact
	end
	local character = Frames.of(value.Shooter)
	local root = character and character.PrimaryPart
	local weapon = root and Weapons[root:GetAttribute(Attr.Weapon) :: string]
	local rocket = weapon and weapon.rocket
	RocketController.blast(value.At, if rocket then rocket.radius else 12)
end

local function update()
	local now = os.clock()
	for key, rocket in drawn do
		local age = now - rocket.started
		if rocket.stoppedAt then
			if now - rocket.stoppedAt > WAIT_FOR_SERVER then
				remove(key)
			end
			continue
		end
		if age > rocket.lifetime + WAIT_FOR_SERVER then
			remove(key)
			continue
		end
		local onLine = rocket.origin + rocket.direction * (rocket.speed * math.min(age, rocket.lifetime))
		local position = onLine + rocket.offset * (1 - WeaponPose.ease(age / CONVERGE))
		-- Hide where it meets the world or a Frame; the server's explosion follows.
		local step = position - rocket.last
		if step.Magnitude > 1e-3 then
			local exclude = { rocket.body, rocket.flame } :: { Instance }
			local shooterFrame = Frames.of(rocket.shooter)
			if shooterFrame then
				table.insert(exclude, shooterFrame)
			end
			local hit = Workspace:Raycast(rocket.last, step, ShotGroups.params(ShotGroups.SHOT, exclude))
			if hit then
				rocket.stoppedAt = now
				rocket.body.Transparency = 1
				rocket.flame.Transparency = 1
				local at = hit.Position - rocket.direction * 0.5
				rocket.blastAt = at
				RocketController.blast(at, rocket.radius)
				continue
			end
		end
		rocket.last = position
		local facing = CFrame.lookAt(position, position + rocket.direction)
		rocket.body.CFrame = facing
		rocket.flame.CFrame = facing * CFrame.new(0, 0, 1.3)
	end
end

function RocketController.Init() end

function RocketController.Start()
	Net.RocketLaunched.On(onLaunched)
	Net.RocketExploded.On(onExploded)
	RunService:BindToRenderStep("RocketFx", Enum.RenderPriority.Camera.Value + 4, FrameBudget.wrap("RocketFx", update))
end

return RocketController
