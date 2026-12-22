--!strict
-- Changes the active loadout (docs/mechas-y-partes.md, "Guardado de builds"). For now it mounts one
-- owned part at a time, asked from the Workshop; the Hangar brings whole builds, more loadouts and
-- paint. The build is checked here and again on every deploy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BayService = require(script.Parent.BayService)
local Build = require(ReplicatedStorage.Shared.Logic.Build)
local DataService = require(script.Parent.DataService)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)

local LoadoutService = {}

-- Mounts `partId` in its slot of the active loadout. Returns why it could not.
function LoadoutService.mount(player: Player, partId: string): string?
	local part = MechaParts[partId]
	local profile = DataService.read(player)
	local loadout = profile and profile.loadouts[profile.activeLoadout]
	if part == nil or profile == nil or loadout == nil then
		return "unknown part or no loadout"
	end
	local slots = loadout.slots
	slots[part.slot] = partId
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

function LoadoutService.Init() end

function LoadoutService.Start() end

return LoadoutService
