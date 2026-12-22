--!strict
-- Changes an Operator's loadouts (docs/mechas-y-partes.md, "Guardado de builds"): the parts and
-- paint of the active one, which one is active, and room for more. HangarService asks for it. The
-- Frame on show in the bay follows every change. The build is checked here and again on deploy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BayService = require(script.Parent.BayService)
local Build = require(ReplicatedStorage.Shared.Logic.Build)
local BuildRules = require(ReplicatedStorage.Shared.Data.BuildRules)
local DataService = require(script.Parent.DataService)
local Loadouts = require(ReplicatedStorage.Shared.Logic.Loadouts)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)

local LoadoutService = {}

-- Mounts `partId` in its slot of the active loadout; a chassis brings its kit for what it cannot
-- carry (Build.mount). Returns why it could not.
function LoadoutService.mount(player: Player, partId: string): string?
	local part = MechaParts[partId]
	local profile = DataService.read(player)
	local loadout = profile and profile.loadouts[profile.activeLoadout]
	if part == nil or profile == nil or loadout == nil then
		return "unknown part or no loadout"
	end
	local slots = Build.mount(loadout.slots, partId, MechaParts)
	local problem = Build.validate(slots, profile.parts, MechaParts)
	if problem then
		return problem
	end
	if not DataService.saveSlots(player, slots) then
		return "profile not loaded"
	end
	BayService.refreshShowcase(player)
	return nil
end

-- Empties an optional slot of the active loadout. Returns why it could not.
function LoadoutService.unmount(player: Player, slot: string): string?
	local profile = DataService.read(player)
	local loadout = profile and profile.loadouts[profile.activeLoadout]
	if loadout == nil or not table.find(BuildRules.OPTIONAL_SLOTS, slot) then
		return "no loadout or the slot cannot be empty"
	end
	local slots = loadout.slots
	slots[slot] = nil
	if not DataService.saveSlots(player, slots) then
		return "profile not loaded"
	end
	BayService.refreshShowcase(player)
	return nil
end

-- Makes loadout `index` the active one; the next number makes a copy of the current one there.
function LoadoutService.select(player: Player, index: number): string?
	local problem = DataService.selectLoadout(player, index)
	if problem == nil then
		BayService.refreshShowcase(player)
	end
	return problem
end

-- Paints a zone of the active loadout.
function LoadoutService.paint(player: Player, zone: string, color: number): string?
	local problem = DataService.savePaint(player, zone, color)
	if problem == nil then
		BayService.refreshShowcase(player)
	end
	return problem
end

-- Buys room for loadout number `index`, which must be the next one.
function LoadoutService.buySlot(player: Player, index: number): string?
	local profile = DataService.read(player)
	if profile == nil then
		return "profile not loaded"
	end
	local cost = Loadouts.nextSlotCost(profile.loadoutSlots)
	if cost == nil or index ~= profile.loadoutSlots + 1 then
		return `loadout slot {index} is not for sale`
	end
	local ok, problem = DataService.transact(player, `slot:loadout_{index}`, { credits = -cost, loadoutSlots = index })
	return if ok then nil else problem
end

function LoadoutService.Init() end

function LoadoutService.Start() end

return LoadoutService
