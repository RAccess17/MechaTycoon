--!strict
-- The client side of the Relay Defense (MissionService, EnemyService): copies the squad's mission
-- into UI/State/MissionStatus, puts the mission's lines in the system log, marks an enemy's hit
-- on this player's Frame (damage direction and zone), and draws enemies' explosions.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CockpitController = require(script.Parent.CockpitController)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Frames = require(ReplicatedStorage.Shared.Frames)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local MissionStatus = require(script.Parent.Parent.UI.State.MissionStatus)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local RocketController = require(script.Parent.RocketController)

local MissionController = {}

local player = Players.LocalPlayer
local ENEMY_SOURCE = 0 -- damage marks from enemies share one source (CombatFeedback.addDamage)

local function number(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function read(): MissionStatus.Status?
	local folder = ReplicatedStorage:FindFirstChild("Mission")
	if folder == nil or player:GetAttribute("InSquad") ~= true then
		return nil
	end
	local state = folder:GetAttribute("State")
	if type(state) ~= "string" or state == "Idle" then
		return nil
	end
	local respawns = player:GetAttribute("Respawns")
	local result = folder:GetAttribute("Result")
	return {
		state = state,
		threat = math.max(number(folder, "Threat"), 1),
		wave = number(folder, "Wave"),
		waves = number(folder, "Waves"),
		relay = number(folder, "Relay"),
		relayMax = number(folder, "RelayMax"),
		deadline = number(folder, "Deadline"),
		linkLost = folder:GetAttribute("LinkLost") == true,
		out = player:GetAttribute("OutOfRespawns") == true,
		respawns = if type(respawns) == "number" then respawns else nil,
		result = if type(result) == "string" then result else nil,
	}
end

local function onStrike(value: { Zone: HitZones.Zone, Damage: number, From: Vector3 })
	CombatFeedback.markZone(value.Zone)
	CockpitController.strike(value.Damage, false)
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	if root then
		local flat = Vector3.new(value.From.X - root.Position.X, 0, value.From.Z - root.Position.Z)
		if flat.Magnitude > 1e-3 then
			CombatFeedback.addDamage(ENEMY_SOURCE, flat.Unit.X, flat.Unit.Z)
		end
	end
end

function MissionController.Init() end

function MissionController.Start()
	Net.MissionLine.On(function(value: { Prefix: string, Text: string, Alarm: boolean })
		CombatFeedback.addLine(value.Prefix, value.Text, value.Alarm)
	end)
	Net.EnemyStrike.On(onStrike)
	Net.EnemyExploded.On(function(value: { At: Vector3, Radius: number })
		RocketController.blast(value.At, value.Radius)
	end)
	player:GetAttributeChangedSignal("Repairing"):Connect(function() -- RepairService
		if player:GetAttribute("Repairing") == true then
			CombatFeedback.addLine("SYS", "REPARANDO BLINDAJE", false)
		end
	end)
	RunService.Heartbeat:Connect(FrameBudget.wrap("Mission", function()
		MissionStatus.set(read())
		local folder = ReplicatedStorage:FindFirstChild("Mission")
		local state = folder and folder:GetAttribute("State")
		if folder and type(state) == "string" then
			MissionStatus.setCurrent({
				state = state,
				threat = math.max(number(folder, "Threat"), 1),
				members = number(folder, "Members"),
				wave = number(folder, "Wave"),
				waves = number(folder, "Waves"),
			})
		end
	end))
end

return MissionController
