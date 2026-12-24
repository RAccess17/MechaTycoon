--!strict
-- What the Tactical and Shoulder abilities look like (docs/direccion-arte.md, "Efectos de los
-- Tácticos"), on every Frame, read from the simulation's attributes on its Root: the Repulsor's
-- wave with the dust it lifts, and the light that grows in a Shoulder cannon while it charges, so a
-- rival sees the shot coming. The own ones show at once, predicted. The projectiles are
-- RocketController's. Also keeps the Micro-rockets' lock for the HUD (UI/State/LockState), which
-- only the server decides. Local parts only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local CameraController = require(script.Parent.CameraController)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local LockState = require(script.Parent.Parent.UI.State.LockState)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local RocketController = require(script.Parent.RocketController)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)
local WeaponPose = require(ReplicatedStorage.Shared.Logic.WeaponPose)

type Pilot = Pilots.Pilot

local AbilityFxController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer

local WAVE_COLOR = Color3.fromHex("FF8A3D")
local WAVE_TIME = 0.3
local HOOPS = 2
local HOOP_GAP = 0.08 -- seconds between them
local HOOP_BLOCKS = 14
local HOOP_START = 5 -- studs ahead of the eye
local HOOP_OPEN = 0.8 -- of the cone's radius there
local HOOP_THICK = 0.7
local DUST_COLOR = Color3.fromHex("5B5F63")
local DUST_BLOCKS = 9
local DUST_SIZE = 1.6
local DUST_TIME = 0.5
local CHARGE_COLOR = Color3.fromHex("FFE3CF")
local CHARGE_SIZE = { min = 0.4, max = 2.4 }
local WAVE_TRAUMA = 0.35
local LAUNCH_TRAUMA = 0.12 -- each projectile leaving the own shoulder
local PULSE_TRAUMA = 0.4

type Effect = { part: Part, born: number, life: number, update: (t: number) -> () }
local FORESEEN_LIFE = 0.8 -- seconds
local foreseen: { [any]: number } = {} -- struck by the own blow on this screen, and when

type Watch = { tactical: number, shoulder: number, melee: number, swinging: boolean, glow: Part? }
local SPARK_COLOR = Color3.fromHex("FFC27A")
local SPARKS = 14
local SPARK_TIME = 0.4
local SPARK_REACH = 14 -- studs

local effects: { Effect } = {}
local watched: { [BasePart]: Watch } = {}

local function number(root: BasePart, name: string): number
	local value = root:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function piece(material: Enum.Material, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Parent = Workspace
	return part
end

-- The wave: hoops that run ahead and open with the cone, so a rival reads how far it reaches, and
-- dust thrown out along the ground. (A ForceField ball, the first idea, does not show on a plain
-- Part.)
local function wave(root: BasePart, look: Vector3, shape: Abilities.Repulse)
	local eye = FrameSimulation.eye(root)
	local range = shape.range
	local facing = CFrame.lookAlong(eye, look)
	for hoop = 1, HOOPS do
		for index = 1, HOOP_BLOCKS do
			local bar = piece(Enum.Material.Neon, WAVE_COLOR)
			local around = 2 * math.pi * index / HOOP_BLOCKS
			table.insert(effects, {
				part = bar,
				born = os.clock() + (hoop - 1) * HOOP_GAP,
				life = WAVE_TIME,
				update = function(t: number)
					local ahead = HOOP_START + (range - HOOP_START) * WeaponPose.ease(t)
					local radius = ahead * math.sin(shape.angle) * HOOP_OPEN
					local thick = HOOP_THICK * (1 - t)
					bar.Size =
						Vector3.new(2 * math.pi * radius / HOOP_BLOCKS, math.max(thick, 0.05), math.max(thick, 0.05))
					bar.CFrame = facing
						* CFrame.new(0, 0, -ahead * math.cos(shape.angle))
						* CFrame.Angles(0, 0, around)
						* CFrame.new(0, radius, 0)
				end,
			})
		end
	end
	local ground = Workspace:Raycast(eye, Vector3.new(0, -60, 0), ShotGroups.params(ShotGroups.SIGHT))
	if ground == nil then
		return
	end
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = CFrame.lookAlong(ground.Position, if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis)
	for index = 1, DUST_BLOCKS do
		local block = piece(Enum.Material.Concrete, DUST_COLOR)
		local angle = math.rad(100) * ((index - 1) / (DUST_BLOCKS - 1) - 0.5)
		local way = (forward * CFrame.Angles(0, angle, 0)).LookVector
		table.insert(effects, {
			part = block,
			born = os.clock(),
			life = DUST_TIME,
			update = function(t: number)
				block.Size = Vector3.one * math.max(0.05, DUST_SIZE * (1 - t))
				local at = ground.Position + way * range * WeaponPose.ease(t) + Vector3.new(0, 3 * t, 0)
				block.CFrame = CFrame.new(at) * CFrame.Angles(t * 3, angle, t * 2)
			end,
		})
	end
end

local function removeGlow(watch: Watch)
	if watch.glow then
		watch.glow:Destroy()
		watch.glow = nil
	end
end

local function watch(frame: Model, root: BasePart, own: boolean)
	local tactical, shoulder = number(root, Attr.TacUses), number(root, Attr.ShoUses)
	local melee = number(root, Attr.MeleeUses)
	local entry = watched[root]
	if entry == nil then
		watched[root] = { tactical = tactical, shoulder = shoulder, melee = melee, swinging = false, glow = nil }
		return
	end
	-- A correction may take a predicted use back: then the count goes down and nothing shows.
	local repulse = Abilities[root:GetAttribute(Attr.Tactical) :: string]
	local shape = repulse and repulse.repulse
	if tactical > entry.tactical and shape then
		local pitch = number(root, Attr.AimPitch)
		local look = if own
			then Workspace.CurrentCamera.CFrame.LookVector
			else (root.CFrame.Rotation * CFrame.Angles(pitch, 0, 0)).LookVector
		wave(root, look, shape)
		if own then
			CameraController.addTrauma(WAVE_TRAUMA)
		end
	end
	entry.tactical = tactical
	if melee > entry.melee then
		if own then
			SoundController.play(Sounds.MELEE_WINDUP, Sounds.OWN_VOLUME)
		else
			-- A rival must hear it coming.
			SoundController.playAt(Sounds.MELEE_WINDUP, root.Position, Sounds.NEAR)
		end
	end
	entry.melee = melee
	local _, out = FrameSimulation.blowPose(root)
	local swinging = out > 0
	if swinging and not entry.swinging then
		if own then
			SoundController.play(Sounds.MELEE_SWING, Sounds.OWN_VOLUME)
			CameraController.addTrauma(GameFeel.MELEE_SWING_TRAUMA)
		else
			SoundController.playAt(Sounds.MELEE_SWING, root.Position, Sounds.NEAR)
		end
	end
	entry.swinging = swinging
	local ability = Abilities[root:GetAttribute(Attr.Shoulder) :: string]
	if shoulder > entry.shoulder and own and ability and ability.salvo then
		RocketController.predictShoulder(root, shoulder)
		CameraController.addTrauma(if ability.salvo.count > 1 then LAUNCH_TRAUMA * 2 else PULSE_TRAUMA)
	end
	entry.shoulder = shoulder

	local charge = number(root, Attr.ShoCharge)
	local muzzle = if charge > 0 then RocketController.shoulderOf(frame) else nil
	if muzzle == nil or ability == nil then
		removeGlow(entry)
		return
	end
	local glow: Part = entry.glow or piece(Enum.Material.Neon, CHARGE_COLOR)
	glow.Shape = Enum.PartType.Ball
	entry.glow = glow
	local t = 1 - math.clamp(charge / math.max(ability.charge, 1e-3), 0, 1)
	glow.Size = Vector3.one * (CHARGE_SIZE.min + (CHARGE_SIZE.max - CHARGE_SIZE.min) * t)
	glow.Position = muzzle
end

-- A fist met metal at `at`: sparks thrown all around.
local function sparks(at: Vector3)
	for _ = 1, SPARKS do
		local bar = piece(Enum.Material.Neon, SPARK_COLOR)
		local way = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5).Unit
		local reach = SPARK_REACH * (0.5 + math.random() * 0.5)
		table.insert(effects, {
			part = bar,
			born = os.clock(),
			life = SPARK_TIME,
			update = function(t: number)
				local thick = 0.35 * (1 - t)
				bar.Size = Vector3.new(thick, thick, 2.4 * (1 - t) + 0.05)
				bar.CFrame = CFrame.lookAlong(at + way * reach * WeaponPose.ease(t) - Vector3.new(0, 7 * t * t, 0), way)
			end,
		})
	end
end

local function update()
	local seen: { [BasePart]: boolean } = {}
	for _, other in Pilots.all() do
		local frame = Frames.of(other)
		local root = frame and frame.PrimaryPart
		if frame and root then
			seen[root] = true
			watch(frame, root, other == player)
		end
	end
	for root, entry in watched do
		if not seen[root] then
			removeGlow(entry)
			watched[root] = nil
		end
	end
	local now = os.clock()
	for i = #effects, 1, -1 do
		local effect = effects[i]
		local t = math.max(0, (now - effect.born) / effect.life)
		if t >= 1 then
			effect.part:Destroy()
			table.remove(effects, i)
		else
			effect.update(t)
		end
	end
end

-- The own blow met `key` (a pilot or an enemy's id) at `at` on this screen: it is shown at once, and not
-- again when the server says so.
function AbilityFxController.foresee(key: any, at: Vector3)
	foreseen[key] = os.clock()
	sparks(at)
	SoundController.play(Sounds.MELEE_HIT)
	CameraController.addTrauma(GameFeel.MELEE_TRAUMA)
end

function AbilityFxController.Init() end

function AbilityFxController.Start()
	Net.MeleeHit.On(function(value: { Shooter: Pilot, Victim: Pilot?, Enemy: number?, At: Vector3 })
		local key: any = value.Victim or value.Enemy
		local shownAt = if value.Shooter == player and key ~= nil then foreseen[key] else nil
		if shownAt and os.clock() - shownAt < FORESEEN_LIFE then
			foreseen[key] = nil
			return -- already seen the moment it struck
		end
		sparks(value.At)
		if value.Shooter == player or value.Victim == player then
			SoundController.play(Sounds.MELEE_HIT)
			CameraController.addTrauma(GameFeel.MELEE_TRAUMA)
		else
			SoundController.playAt(Sounds.MELEE_HIT, value.At, Sounds.FAR)
		end
	end)
	Net.LockState.On(function(value: { Target: Pilot?, Enemy: number?, Progress: number, Kept: number })
		LockState.lock(if value.Target or value.Enemy
			then {
				player = value.Target,
				enemy = value.Enemy,
				progress = value.Progress / 100,
				kept = value.Kept / 100,
			}
			else nil)
	end)
	RunService:BindToRenderStep(
		"AbilityFx",
		Enum.RenderPriority.Camera.Value + 4,
		FrameBudget.wrap("AbilityFx", update)
	)
end

return AbilityFxController
