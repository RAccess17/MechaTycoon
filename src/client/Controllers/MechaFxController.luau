--!strict
-- Visual effects on every deployed Frame. For now: the body's aim pose
-- (docs/direccion-arte.md, "Armas a dos manos"). A Frame holds its weapon in Rest, raises it
-- to Fire on its first shot and lowers it again WeaponPoses.HOLD seconds after the last one.
-- Its chassis tilts at the hip toward the pilot's vertical aim (AimPitch, from the
-- simulation), and in Fire the weapon turns the rest of the way.
--
-- The blend and the split come from Logic/WeaponPose and the bones from Simulation/ArmPose,
-- the same code the server uses for the hitboxes. Here it only turns joints
-- (Motor6D.Transform: not simulated, never replicated). The hitboxes are welded to the chassis
-- and the bones (FrameBuilder), so on this client they follow what it draws, and the shots it
-- reports hit what it sees.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArmPose = require(ReplicatedStorage.Shared.Simulation.ArmPose)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local WeaponPose = require(ReplicatedStorage.Shared.Logic.WeaponPose)

local MechaFxController = {}

local Attr = FrameSimulation.Attr

type Tracked = {
	root: BasePart,
	rig: ArmPose.Rig,
	pose: WeaponPose.State,
	applied: number?,
	appliedPitch: number?,
}

local tracked: { [Model]: Tracked } = {}

local function step(entry: Tracked, now: number)
	local shots = entry.root:GetAttribute(Attr.Shots)
	local alpha = WeaponPose.step(entry.pose, if type(shots) == "number" then shots else 0, now)
	local aim = entry.root:GetAttribute(Attr.AimPitch)
	local pitch = if type(aim) == "number" then aim else 0
	if entry.applied == alpha and entry.appliedPitch == pitch then
		return -- the joints keep their Transform until it changes
	end
	entry.applied = alpha
	entry.appliedPitch = pitch
	local chassisPitch, weaponPitch = WeaponPose.splitPitch(pitch)
	ArmPose.tilt(entry.rig, chassisPitch)
	for _, name in ArmPose.ARMS do
		ArmPose.apply(entry.rig, name, ArmPose.bones(entry.rig, name, alpha, weaponPitch))
	end
end

local function update()
	local now = os.clock()
	local seen: { [Model]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if character == nil or root == nil or root:GetAttribute(Attr.Weapon) == nil then
			continue
		end
		seen[character] = true
		local entry = tracked[character]
		if entry == nil or entry.root ~= root then
			local rig = ArmPose.read(character)
			if rig == nil then
				continue
			end
			entry = { root = root, rig = rig, pose = WeaponPose.new(), applied = nil, appliedPitch = nil } :: Tracked
			tracked[character] = entry
		end
		step(entry :: Tracked, now)
	end
	for character in tracked do
		if not seen[character] then
			tracked[character] = nil
		end
	end
end

function MechaFxController.Init() end

function MechaFxController.Start()
	-- Before WeaponFx (Camera + 2), so a tracer starts at the muzzle where it is drawn and the
	-- shot's raycast meets the arm hitboxes where the arms are drawn.
	RunService:BindToRenderStep("MechaFx", Enum.RenderPriority.Camera.Value + 1, update)
end

return MechaFxController
