--!strict
-- The mission Modules of each squad member (Data/Modules, Logic/Modules). MissionService says when to
-- offer; each pilot chooses 1 of 3 on their own screen, and one is taken at random if they do not in
-- time. What they have goes on every Frame they deploy in that mission (DeployService asks for it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local CombatService = require(script.Parent.CombatService)
local DeployService = require(script.Parent.DeployService)
local EnemyService = require(script.Parent.EnemyService)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local ModuleData = require(ReplicatedStorage.Shared.Data.Modules)
local Modules = require(ReplicatedStorage.Shared.Logic.Modules)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Systems = require(ReplicatedStorage.Shared.Data.Systems)

local ModuleService = {}

-- What a pilot who lost the connection had.
export type Held = { read ids: { string }, read choosing: boolean }

type Entry = { ids: { string }, options: { string }?, endsAt: number }

local entries: { [Player]: Entry } = {}
local random = Random.new()

-- What the Modules set off, done at the next Heartbeat: a hit may be judged inside a simulation step, and
-- a chain of blasts goes one link at a time.
local queued: { () -> () } = {}
-- Whom each pilot's dash has already struck.
local rammed: { [Player]: { [any]: true } } = {}

local function entryOf(player: Player): Entry
	local found = entries[player]
	if found then
		return found
	end
	local entry: Entry = { ids = {}, options = nil, endsAt = 0 }
	entries[player] = entry
	return entry
end

local function roll(): number
	return random:NextNumber()
end

local function take(player: Player, entry: Entry, id: string)
	entry.options = nil
	table.insert(entry.ids, id)
	CombatService.setModules(player, Modules.encode(entry.ids))
	Net.ModuleTaken.Fire(player, id)
end

-- Offers `player` a choice of three. The one still open, if any, is settled first.
function ModuleService.offer(player: Player)
	local entry = entryOf(player)
	if entry.options then
		take(player, entry, entry.options[random:NextInteger(1, #entry.options)])
	end
	if #entry.ids >= ModuleData.MAX then
		return
	end
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local shoulder = root and Abilities[root:GetAttribute(FrameSimulation.Attr.Shoulder) :: string]
	local options = Modules.offer(shoulder ~= nil and shoulder.salvo ~= nil, roll)
	entry.options = options
	entry.endsAt = time() + ModuleData.TIME
	Net.ModuleOffer.Fire(player, { Options = options, Seconds = ModuleData.TIME })
end

-- What `player` has now, to give it back if they come back (MissionService).
function ModuleService.held(player: Player): Held
	local entry = entries[player]
	return if entry then { ids = entry.ids, choosing = entry.options ~= nil } else { ids = {}, choosing = false }
end

-- Gives `held` back to who had it, before they deploy.
function ModuleService.restore(player: Player, held: Held)
	entryOf(player).ids = table.clone(held.ids)
end

-- Development: puts one on at once (DevService /modulo). False if there is no such Module or no room.
function ModuleService.give(player: Player, id: string): boolean
	local entry = entryOf(player)
	if ModuleData.LIST[id] == nil or #entry.ids >= ModuleData.MAX then
		return false
	end
	local offer = entry.options
	take(player, entry, id)
	entry.options = offer
	return true
end

-- The mission is over for `player`, or for everyone.
function ModuleService.clear(player: Player?)
	if player then
		entries[player] = nil
		rammed[player] = nil
	else
		table.clear(entries)
		table.clear(rammed)
		table.clear(queued)
	end
end

-- Times the damage the Relay takes, by what `squad` carries.
function ModuleService.relayShare(squad: { Player }): number
	local share = 1
	for _, player in squad do
		local entry = entries[player]
		if entry then
			share *= Modules.effects(Systems.NONE, entry.ids).relay
		end
	end
	return share
end

local Attr = FrameSimulation.Attr
local function rootOf(player: Player): BasePart?
	local frame = Frames.of(player)
	return frame and frame.PrimaryPart
end

local function number(root: BasePart, name: string): number
	local value = root:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- `player` brought an enemy down at `at`.
function ModuleService.onKill(player: Player, at: Vector3)
	local root = rootOf(player)
	if root == nil then
		return
	end
	local changed = FrameSimulation.systemOf(root)
	if changed.killRepair > 0 then
		CombatService.repair(player, CombatService.hullOf(root) * changed.killRepair, 0)
	end
	if changed.service > 0 then
		local left = number(root, Attr.ShoCd)
		root:SetAttribute(Attr.ShoCd, math.max(0, left - ModuleData.SERVICE * changed.service))
	end
	local weapon = FrameSimulation.weaponOf(root)
	if changed.feed > 0 and weapon and number(root, Attr.Reload) <= 0 then
		local more = math.ceil(weapon.magazine * ModuleData.FEED * changed.feed)
		root:SetAttribute(Attr.Ammo, math.min(weapon.magazine, number(root, Attr.Ammo) + more))
	end
	if changed.chain > 0 then
		table.insert(queued, function()
			local data = ModuleData.CHAIN
			CombatService.blast(player, at, data.damage * changed.chain, data, 0)
			Net.EnemyExploded.FireAll({ At = at, Radius = data.radius })
		end)
	end
end

-- `player`'s shield broke: the wave of Descarga hurts and throws back whatever is near.
local function onShieldBroken(player: Player)
	local root = rootOf(player)
	local count = if root then FrameSimulation.systemOf(root).discharge else 0
	if root == nil or count == 0 then
		return
	end
	table.insert(queued, function()
		local data = ModuleData.DISCHARGE
		local center = Frames.chest(root)
		for id, position in EnemyService.positions() do
			local away = position - center
			if away.Magnitude <= data.radius and away.Magnitude > 1e-3 then
				EnemyService.repel(id, away.Unit, data.push, data.pushTime)
				Net.EnemyExploded.FireAll({ At = position, Radius = 5 })
			end
		end
		CombatService.blast(player, center, data.damage * count, { radius = data.radius, edge = 0.6 }, 0)
	end)
end

-- Embestida térmica: a dash strikes each enemy it goes through once.
local function stepRam(player: Player)
	local root = rootOf(player)
	local count = if root then FrameSimulation.systemOf(root).ram else 0
	if root == nil or count == 0 or not FrameSimulation.dashing(root) then
		rammed[player] = nil
		return
	end
	local done = rammed[player] or {}
	rammed[player] = done
	local data = ModuleData.RAM
	CombatService.ram(player, Frames.chest(root), data.radius, data.damage * count, done)
end

function ModuleService.Init() end

function ModuleService.Start()
	DeployService.setModuleSource(function(player: Player): string?
		local entry = entries[player]
		return if entry and #entry.ids > 0 then Modules.encode(entry.ids) else nil
	end)
	Net.ModuleChoice.On(function(player: Player, index: number)
		local entry = entries[player]
		local id = entry and entry.options and entry.options[index]
		if entry and id then
			take(player, entry, id)
		end
	end)
	CombatService.addShieldHandler(function(pilot: Instance)
		if pilot:IsA("Player") and entries[pilot] then
			onShieldBroken(pilot)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local now = queued
		queued = {}
		for _, act in now do
			act()
		end
		for player in entries do
			stepRam(player)
		end
		for player, entry in entries do
			if entry.options and time() >= entry.endsAt then
				take(player, entry, entry.options[random:NextInteger(1, #entry.options)])
			end
		end
	end)
end

return ModuleService
