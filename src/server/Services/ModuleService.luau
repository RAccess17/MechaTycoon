--!strict
-- The mission Modules of each squad member (Data/Modules, Logic/Modules). MissionService says when to
-- offer; each pilot chooses 1 of 3 on their own screen, and one is taken at random if they do not in
-- time. What they have goes on every Frame they deploy in that mission (DeployService asks for it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local CombatService = require(script.Parent.CombatService)
local DeployService = require(script.Parent.DeployService)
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

-- The mission is over for `player`, or for everyone.
function ModuleService.clear(player: Player?)
	if player then
		entries[player] = nil
	else
		table.clear(entries)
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

-- `player` brought an enemy down.
function ModuleService.onKill(player: Player)
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	local share = root and FrameSimulation.systemOf(root).killRepair or 0
	if root and share > 0 then
		CombatService.repair(player, CombatService.hullOf(root) * share, 0)
	end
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
	RunService.Heartbeat:Connect(function()
		for player, entry in entries do
			if entry.options and time() >= entry.endsAt then
				take(player, entry, entry.options[random:NextInteger(1, #entry.options)])
			end
		end
	end)
end

return ModuleService
