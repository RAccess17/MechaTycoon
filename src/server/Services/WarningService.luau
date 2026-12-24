--!strict
-- Tells a pilot who has them in their sights, and only then (docs/pve-pvp.md, "Qué muestra el HUD a través de
-- paredes"; RAccess17, 2026-12-24: nothing else out of the view is given away, so flanking pays). Two things warn:
-- a guided lock going on or already on (AbilityService), also while its rockets fly, and a sniper weapon
-- (Data/Weapons, `glare`) held on them, as the glint of a scope. Both need a clear line to the target, so this
-- never follows a rival through a wall. Only the target is told.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.CombatService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)

local WarningService = {}

type Pilot = Pilots.Pilot
export type Kind = "Lock" | "Scope"
export type Level = "None" | "Locking" | "Locked"

local GLARE_PERIOD = 0.1 -- seconds between two looks along each sniper's aim

type Aim = { victim: Pilot?, level: Level }
-- `after`: what it goes back to once it is no longer held.
type Warning = { victim: Pilot, level: Level, heldUntil: number, after: Aim? }
local warnings: { [Kind]: { [Pilot]: Warning } } = { Lock = {}, Scope = {} }
local sight = ShotGroups.params(ShotGroups.SIGHT)

local function tell(victim: Pilot, source: Pilot, kind: Kind, level: Level)
	if victim:IsA("Player") and victim.Parent then
		Net.Warning.Fire(victim, { Source = source, Kind = kind, Level = level })
	end
end

-- `source` has `victim` in their sights this much now (nil or "None": nobody). Told once per change.
function WarningService.set(source: Pilot, kind: Kind, victim: Pilot?, level: Level)
	local list = warnings[kind]
	local last = list[source]
	if last and last.heldUntil > time() then
		last.after = { victim = victim, level = level }
		return
	end
	local target = if level == "None" then nil else victim
	if last and last.victim ~= target then
		tell(last.victim, source, kind, "None")
		list[source] = nil
		last = nil
	end
	if target and (last == nil or last.level ~= level) then
		tell(target, source, kind, level)
		list[source] = { victim = target, level = level, heldUntil = 0, after = nil }
	end
end

-- Keeps the warning on `victim` as "Locked" for `seconds`, whatever `source` aims at: its rockets are coming.
function WarningService.hold(source: Pilot, victim: Pilot, seconds: number)
	WarningService.set(source, "Lock", victim, "Locked")
	local warning = warnings.Lock[source]
	if warning then
		warning.heldUntil = time() + seconds
		warning.after = { victim = nil, level = "None" }
	end
end

local function aimedAt(pilot: Pilot): Pilot?
	local frame = Frames.of(pilot)
	local root = frame and frame.PrimaryPart
	if root == nil or pilot:GetAttribute(Destruction.DOWN) == true then
		return nil
	end
	local weapon = FrameSimulation.weaponOf(root)
	if weapon == nil or not weapon.glare then
		return nil
	end
	local eye, look = FrameSimulation.eye(root), FrameSimulation.lookOf(pilot).LookVector
	local far = weapon.maxRange
	local wall = Workspace:Raycast(eye, look * far, sight)
	local victim = CombatService.castFrames(eye, look, if wall then wall.Distance else far, pilot)
	return if victim and not Teams.allies(pilot, victim) then victim else nil
end

local sinceLook = 0
local function step(dt: number)
	sinceLook += dt
	if sinceLook < GLARE_PERIOD then
		return
	end
	sinceLook = 0
	for _, pilot in Pilots.all() do
		WarningService.set(pilot, "Scope", aimedAt(pilot), "Locked")
	end
	for source, warning in table.clone(warnings.Lock) do
		local after = warning.after
		if after and warning.heldUntil <= time() then
			warning.after = nil
			WarningService.set(source, "Lock", after.victim, after.level)
		end
	end
	-- Whoever left takes their warnings with them.
	for kind, list in warnings do
		for source, warning in list do
			if source.Parent == nil or warning.victim.Parent == nil then
				list[source] = nil
				tell(warning.victim, source, kind, "None")
			end
		end
	end
end

function WarningService.Init() end

function WarningService.Start()
	RunService.PostSimulation:Connect(step)
end

return WarningService
