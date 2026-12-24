--!strict
-- The own Frame's melee blow on this screen (docs/combate-controles.md, "Cuerpo a cuerpo"; Data/Melee).
-- As it begins it locks on the rival or enemy nearest the aim, close and in sight, and draws the view to
-- it (CameraController): the lock is only the pilot's look, which travels with the inputs, so the client's
-- blow and the server's never part ways over where a rival is. A dash or a camouflage breaks it.
-- While the fist is out, whatever it meets here is shown at once and told to the server, which checks it
-- against where that was a moment ago (MeleeService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AbilityFxController = require(script.Parent.AbilityFxController)
local CameraController = require(script.Parent.CameraController)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Melee = require(ReplicatedStorage.Shared.Logic.Melee)
local MeleeData = require(ReplicatedStorage.Shared.Data.Melee)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)

local MeleeController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer
local AIM_TARGET = "AimTarget" -- every hitbox that may be shot (EnemyService, FrameBuilder)
local ENEMY_ID = "EnemyId" -- on an enemy's (EnemyService.ID_ATTRIBUTE)
local sight = ShotGroups.params(ShotGroups.SIGHT)

-- Something a blow may strike: a pilot, or an enemy's id.
type Target = {
	key: any,
	pilot: Pilots.Pilot?,
	enemy: number?,
	at: Vector3, -- what the fist goes for
	seen: Vector3, -- its Root, or an enemy's pivot
	root: BasePart?,
}

local use: number? = nil -- MeleeUses last seen
local locked: any = nil -- the key of what this blow is locked on
local struck: { [any]: true } = {}

local function targets(): { Target }
	local found: { Target } = {}
	for _, other in Pilots.all() do
		if other == player or Teams.allies(player, other) or other:GetAttribute(Destruction.DOWN) == true then
			continue
		end
		local frame = Frames.of(other)
		local root = frame and frame.PrimaryPart
		if root and root:GetAttribute(Attr.Arriving) ~= true then
			table.insert(found, {
				key = other,
				pilot = other,
				enemy = nil,
				at = Frames.chest(root),
				seen = root.Position,
				root = root,
			})
		end
	end
	local met: { [number]: true } = {}
	for _, part in CollectionService:GetTagged(AIM_TARGET) do
		local id = part:GetAttribute(ENEMY_ID)
		local model = part:FindFirstAncestorOfClass("Model")
		if type(id) ~= "number" or met[id] or model == nil or not part:IsA("BasePart") then
			continue
		end
		met[id] = true
		table.insert(found, {
			key = id,
			pilot = nil,
			enemy = id,
			at = part.Position,
			seen = model:GetPivot().Position,
			root = nil,
		})
	end
	return found
end

local function clear(from: Vector3, to: Vector3): boolean
	return Workspace:Raycast(from, to - from, sight) == nil
end

local function holds(target: Target, from: Vector3): boolean
	local root = target.root
	if root and (FrameSimulation.dashing(root) or FrameSimulation.hides(root, from)) then
		return false
	end
	return clear(from, target.at)
end

local function pick(list: { Target }, from: Vector3, look: Vector3): any
	local best: any, least = nil, math.huge
	for _, target in list do
		local d = target.at - from
		local off = Melee.lockable(look.X, look.Z, d.X, d.Z)
		if off and off < least and holds(target, from) then
			best, least = target.key, off
		end
	end
	return best
end

local function update()
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local count = root and root:GetAttribute(Attr.MeleeUses)
	if root == nil or type(count) ~= "number" or not FrameSimulation.striking(root) then
		if locked ~= nil then
			locked = nil
			CameraController.setBlowTarget(nil)
		end
		use = if type(count) == "number" then count else nil
		return
	end
	local list = targets()
	local from = Frames.chest(root)
	if count ~= use then
		use = count
		table.clear(struck)
		local look = Workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
		locked = if look.Magnitude > 1e-3 then pick(list, from, look.Unit) else nil
	end
	local active, way = FrameSimulation.blowActive(root)
	local toward: Vector3? = nil
	for _, target in list do
		local d = target.at - from
		if target.key == locked and d.Magnitude <= MeleeData.LOCK.keep and holds(target, from) then
			-- Where it will be when the fist meets it, not where it is: whoever only walks does not get away.
			local rival, blow, left = target.root, FrameSimulation.blowOf(root), root:GetAttribute(Attr.Melee)
			toward = target.at
			if rival and blow and type(left) == "number" then
				local wait = Melee.contact(left, blow)
				toward = target.at + rival.AssemblyLinearVelocity * Vector3.new(wait, 0, wait)
			end
		end
		if
			active
			and not struck[target.key]
			and not (target.root and FrameSimulation.dashing(target.root)) -- it slips past (MeleeService)
			and Melee.reaches(way.X, way.Z, d.X, d.Y, d.Z)
			and clear(from, target.at)
		then
			struck[target.key] = true
			AbilityFxController.foresee(target.key, target.at - d.Unit * math.min(5, d.Magnitude))
			Net.MeleeReport.Fire({ Blow = count, Target = target.pilot, Enemy = target.enemy, Seen = target.seen })
		end
	end
	if toward == nil then
		locked = nil -- lost for this blow
	end
	CameraController.setBlowTarget(toward)
end

function MeleeController.Init() end

function MeleeController.Start()
	-- Before the camera, which goes where the lock draws it.
	RunService:BindToRenderStep("Melee", Enum.RenderPriority.Camera.Value - 1, update)
end

return MeleeController
