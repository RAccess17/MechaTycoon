--!strict
-- Development stress test for the Phase 0 exit criteria (docs/fases.md): "/prueba 7" puts 7
-- dummy Frames on a circle in front of the tester, walking, dashing and firing, so a phone can
-- be measured with 8 Frames on screen; "/prueba 0" removes them. Every REPORT_PERIOD seconds
-- the server sends its simulation rate to the allowed accounts (DevStats), and their clients
-- print a SYS line with it and their own frame rate.
--
-- The command only exists in Studio or on a test place from Data/DevAccess, so the live game
-- never creates it. The dummies are built like a deployed Frame (FrameBuilder) but have no
-- player: the simulation never steps them and CombatService never registers them (they cannot
-- be hit). Their anchored Root is moved here on Heartbeat, and their Shots and AimPitch
-- attributes drive the same pose code as a player's Frame (MechaFxController, tag DUMMY_TAG).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Build = require(ReplicatedStorage.Shared.Logic.Build)
local DevAccess = require(ReplicatedStorage.Shared.Data.DevAccess)
local FrameBuilder = require(script.Parent.Parent.Frame.FrameBuilder)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local StressTest = require(ReplicatedStorage.Shared.Logic.StressTest)

local StressService = {}

StressService.DUMMY_TAG = "FrameDummy"

local Attr = FrameSimulation.Attr

local DUMMY_SLOTS = {
	Chassis = "chassis_medium_osric",
	Legs = "legs_biped_osric",
	Weapon = "rifle_assault_kestrel",
	Tactical = "tac_repulsor",
	Shoulder = "sh_microrockets",
}
local AHEAD = 60 -- studs from the tester to the circle's center
local SHOT_ID_RANGE = 65536

type Dummy = {
	model: Model,
	root: BasePart,
	lift: CFrame, -- the Root relative to the Frame's feet
}

local dummies: { Dummy } = {}
local folder: Folder? = nil
local center = CFrame.identity
local startedAt = 0

local function clear()
	for _, dummy in dummies do
		dummy.model:Destroy()
	end
	table.clear(dummies)
end

-- Builds `count` dummies around a circle AHEAD studs in front of the tester's Frame.
local function spawnDummies(player: Player, count: number): string?
	clear()
	if count == 0 then
		return nil
	end
	local character = Frames.of(player)
	local root = character and character.PrimaryPart
	if root == nil then
		return "no Frame deployed"
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
	local feet = root.Position - Vector3.new(0, FrameBuilder.ROOT_HEIGHT, 0)
	center = CFrame.new(feet + look * AHEAD)

	if folder == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "StressDummies"
		newFolder.Parent = Workspace
		folder = newFolder
	end
	local weight = Build.totals(DUMMY_SLOTS, MechaParts).weight
	for index = 1, count do
		local model, problem = FrameBuilder.build({ slots = DUMMY_SLOTS, weight = weight, at = center })
		if model == nil or model.PrimaryPart == nil then
			clear()
			return problem or "a dummy could not be built"
		end
		local dummyRoot = model.PrimaryPart :: BasePart
		model.Name = `Dummy{index}`
		dummyRoot.Anchored = true
		CollectionService:AddTag(model, StressService.DUMMY_TAG)
		table.insert(dummies, { model = model, root = dummyRoot, lift = center:ToObjectSpace(dummyRoot.CFrame) })
		model.Parent = folder
	end
	startedAt = time()
	return nil
end

local function moveDummies()
	local t = time() - startedAt
	for index, dummy in dummies do
		local point = StressTest.route(index, #dummies, t)
		local position = center.Position + Vector3.new(point.x, 0, point.z)
		local heading = Vector3.new(point.headingX, 0, point.headingZ)
		dummy.root.CFrame = CFrame.lookAlong(position, heading) * dummy.lift
		dummy.root:SetAttribute(Attr.Shots, point.shots % SHOT_ID_RANGE)
		dummy.root:SetAttribute(Attr.AimPitch, point.aimPitch)
	end
end

-- The server's simulation rate over each REPORT_PERIOD, sent to every allowed player.
local stepTimes: { number } = {}
local lastReport = 0

local function onStep()
	table.insert(stepTimes, os.clock())
	local now = os.clock()
	if now - lastReport < StressTest.REPORT_PERIOD then
		return
	end
	lastReport = now
	local summary = StressTest.summarize(stepTimes)
	table.clear(stepTimes)
	table.insert(stepTimes, now)
	local isStudio = RunService:IsStudio()
	for _, player in Players:GetPlayers() do
		if StressTest.allowed(DevAccess, player.UserId, isStudio) then
			Net.DevStats.Fire(player, { ServerHz = summary.rate, ServerWorstMs = summary.worstMs })
		end
	end
end

local function onCommand(source: TextSource, text: string)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player == nil or not StressTest.allowed(DevAccess, player.UserId, RunService:IsStudio()) then
		return
	end
	local count = StressTest.parseCount(text)
	if count == nil then
		return
	end
	local problem = spawnDummies(player, count)
	if problem then
		warn(`[StressService] /prueba {count}: {problem}`)
	end
end

function StressService.Init() end

function StressService.Start()
	if not StressTest.enabled(DevAccess, game.PlaceId, RunService:IsStudio()) then
		return -- the live game: the command is never created
	end
	local command = Instance.new("TextChatCommand")
	command.Name = "StressCommand"
	command.PrimaryAlias = "/prueba"
	command.Triggered:Connect(onCommand)
	command.Parent = TextChatService

	lastReport = os.clock()
	RunService.PostSimulation:Connect(onStep)
	RunService.Heartbeat:Connect(function()
		if #dummies > 0 then
			moveDummies()
		end
	end)
end

return StressService
