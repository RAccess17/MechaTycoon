--!strict
-- What a melee blow does (docs/combate-controles.md, "Cuerpo a cuerpo"; Data/Melee). While the fist is
-- out (FrameSimulation.blowActive), on every step, whatever rival Frame or enemy it meets with nothing
-- solid between takes the damage and goes back, once a blow. An energy shield in the way takes the damage
-- and half the shove.
-- Two eyes judge it, as shooters do so that a hit seen is a hit: the server's own, on where everything is
-- now, and its pilot's, who saw the others a moment ago (MeleeReport). The second only counts if the server
-- had the target right there within the rewind, in the reach of the blow it knows of.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.CombatService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local EnemyService = require(script.Parent.EnemyService)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Melee = require(ReplicatedStorage.Shared.Logic.Melee)
local MeleeData = require(ReplicatedStorage.Shared.Data.Melee)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)

type Pilot = Pilots.Pilot

local MeleeService = {}

type Report = { target: Pilot?, enemy: number?, seen: Vector3, at: number }
type Swing = {
	use: number, -- MeleeUses
	struck: { [any]: true }, -- pilots and enemies' ids: each once a blow
	last: number, -- time() the fist was last out
	reports: { Report }, -- they may come a moment before the server's own blow gets there
}
local swings: { [Pilot]: Swing } = {}
local MOST_REPORTS = 12 -- a blow

local sight = ShotGroups.params(ShotGroups.SIGHT)

local function standing(pilot: Pilot): BasePart?
	if pilot:GetAttribute(Destruction.DOWN) == true then
		return nil
	end
	local frame = Frames.of(pilot)
	local root = frame and frame.PrimaryPart
	return if root and root:GetAttribute(FrameSimulation.Attr.Arriving) ~= true then root else nil
end

local function away(from: Vector3, at: Vector3, look: Vector3): Vector3
	local flat = (at - from) * Vector3.new(1, 0, 1)
	return if flat.Magnitude > 1e-3 then flat.Unit else look
end

local function strikeFrame(
	pilot: Pilot,
	other: Pilot,
	rival: BasePart,
	from: Vector3,
	look: Vector3,
	blow: MeleeData.Blow
)
	local way = away(from, rival.Position, look)
	local guarded = CombatService.melee(pilot, other, blow.damage)
	local push = blow.push * (if guarded then MeleeData.GUARDED_PUSH else 1)
	FrameSimulation.shove(rival, way, push, MeleeData.PUSH_TIME)
	FrameSimulation.breakBlow(rival) -- whoever lands first wins
	Net.MeleeHit.FireAll({ Shooter = pilot, Victim = other, Enemy = nil, At = Frames.chest(rival) - way * 5 })
end

local function strikeEnemy(pilot: Pilot, id: number, at: Vector3, from: Vector3, look: Vector3, blow: MeleeData.Blow)
	CombatService.meleeEnemy(pilot, id, blow.damage, at)
	EnemyService.repel(id, away(from, at, look), blow.push, MeleeData.PUSH_TIME)
	Net.MeleeHit.FireAll({ Shooter = pilot, Victim = nil, Enemy = id, At = at })
end

local function step(pilot: Pilot)
	local root = standing(pilot)
	local blow = root and FrameSimulation.blowOf(root)
	if root == nil or blow == nil then
		swings[pilot] = nil
		return
	end
	local use = root:GetAttribute(FrameSimulation.Attr.MeleeUses)
	local swing = swings[pilot]
	if type(use) ~= "number" then
		return
	elseif swing == nil or swing.use ~= use then
		swing = { use = use, struck = {}, last = -math.huge, reports = {} }
		swings[pilot] = swing :: Swing
	end
	local current = swing :: Swing
	local now = time()
	local active, look = FrameSimulation.blowActive(root)
	if active then
		current.last = now
	elseif now - current.last > MeleeData.REPORT.grace then
		return
	end
	local from = Frames.chest(root)
	local function reached(at: Vector3, slack: number): boolean
		local d = at - from
		return Melee.reaches(look.X, look.Z, d.X, d.Y, d.Z, slack) and Workspace:Raycast(from, d, sight) == nil
	end
	local struck = current.struck
	if active then
		for _, other in Pilots.all() do
			local rival = if other == pilot or struck[other] or Teams.allies(pilot, other) then nil else standing(other)
			-- A dash slips past the fist: the answer to it, however late it comes.
			if rival and not FrameSimulation.dashing(rival) and reached(Frames.chest(rival), 0) then
				struck[other] = true
				strikeFrame(pilot, other, rival, from, look, blow)
			end
		end
		for id, at in EnemyService.positions() do
			if not struck[id] and reached(at, 0) then
				struck[id] = true
				strikeEnemy(pilot, id, at, from, look, blow)
			end
		end
	end
	for _, report in current.reports do
		local other, id = report.target, report.enemy
		if not CombatService.wasAt(other, id, report.seen) then
			continue
		elseif other then
			local rival = if other == pilot or struck[other] or Teams.allies(pilot, other) then nil else standing(other)
			-- Seen is its Root; the fist goes for the chest.
			-- Whoever already dashes here got away, even if the attacker could not see it yet: a dodge in
			-- time must work at any ping.
			if
				rival
				and not FrameSimulation.dashing(rival)
				and reached(report.seen + Frames.chest(rival) - rival.Position, MeleeData.REPORT.slack)
			then
				struck[other] = true
				strikeFrame(pilot, other, rival, from, look, blow)
			end
		elseif id and not struck[id] and reached(report.seen, MeleeData.REPORT.slack) then
			struck[id] = true
			strikeEnemy(pilot, id, EnemyService.positionOf(id) or report.seen, from, look, blow)
		end
	end
	table.clear(current.reports)
end

-- Reports ahead of the server's own blow, by its id: it takes them as it begins.
local early: { [Pilot]: { [number]: { Report } } } = {}
local EARLY_LIFE = 0.5 -- seconds

local function onReport(player: Player, value: { Blow: number, Target: Instance?, Enemy: number?, Seen: Vector3 })
	local target = value.Target
	if target and Pilots.body(target) == nil then
		return
	end
	local waiting = early[player] or {}
	early[player] = waiting
	local reports = waiting[value.Blow] or {}
	waiting[value.Blow] = reports
	if #reports < MOST_REPORTS then
		table.insert(reports, { target = target :: Pilot?, enemy = value.Enemy, seen = value.Seen, at = time() })
	end
end

-- Hands a pilot's reports to the blow they are about once its fist is out.
local function deliver(pilot: Pilot)
	local waiting, swing = early[pilot], swings[pilot]
	if waiting == nil then
		return
	end
	local now = time()
	for use, reports in waiting do
		if swing and swing.use == use and now - swing.last <= MeleeData.REPORT.grace then
			for _, report in reports do
				table.insert(swing.reports, report)
			end
			waiting[use] = nil
		elseif #reports == 0 or now - reports[1].at > EARLY_LIFE then
			waiting[use] = nil
		end
	end
end

function MeleeService.Init() end

function MeleeService.Start()
	Net.MeleeReport.On(onReport)
	RunService.PostSimulation:Connect(function()
		for _, pilot in Pilots.all() do
			deliver(pilot)
			step(pilot)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		swings[player] = nil
		early[player] = nil
	end)
end

return MeleeService
