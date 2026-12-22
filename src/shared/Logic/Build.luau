--!strict
-- Build totals and validation (docs/mechas-y-partes.md). The server validates every build
-- when it is saved and again on deploy, so a modified build never enters a match.
-- Pure functions: parts and ownership are passed in. Tested with Lune.

local BuildRules = require("../Data/BuildRules")
local MechaParts = require("../Data/MechaParts")

export type Slots = { [string]: string } -- [Slot] = partId
export type Totals = { cr: number, weight: number }

local Build = {}

-- Sums CR and weight of the parts in `slots`. Unknown ids count as 0 (validate rejects them).
function Build.totals(slots: Slots, parts: { [string]: MechaParts.Part }): Totals
	local cr, weight = 0, 0
	for _, partId in slots do
		local part = parts[partId]
		if part then
			cr += part.cr
			weight += part.weight
		end
	end
	return { cr = cr, weight = weight }
end

-- The build with `partId` mounted. A chassis takes its kit in place of what it cannot carry, and
-- drops the System if that puts the build over the Reactor's capacity.
function Build.mount(slots: Slots, partId: string, parts: { [string]: MechaParts.Part }): Slots
	local new = table.clone(slots)
	local part = parts[partId]
	if part == nil then
		return new
	end
	new[part.slot] = partId
	if part.slot ~= "Chassis" then
		return new
	end
	local allowed, kit = part.allowed or {}, part.kit or {}
	local changed = false
	for _, slot in BuildRules.CHASSIS_FILTERED_SLOTS do
		if not table.find(allowed[slot] or {}, new[slot]) then
			new[slot] = kit[slot]
			changed = true
		end
	end
	if changed and Build.totals(new, parts).cr > BuildRules.REACTOR_CAPACITY then
		new.System = nil
	end
	return new
end

-- Returns why the build cannot deploy, or nil if it is legal.
-- `owned` is the profile's fabricated parts.
function Build.validate(slots: Slots, owned: { [string]: true }, parts: { [string]: MechaParts.Part }): string?
	for _, slot in BuildRules.REQUIRED_SLOTS do
		if slots[slot] == nil then
			return `empty slot: {slot}`
		end
	end
	for slot, partId in slots do
		if not table.find(BuildRules.REQUIRED_SLOTS, slot) and not table.find(BuildRules.OPTIONAL_SLOTS, slot) then
			return `unknown slot: {slot}`
		end
		local part = parts[partId]
		if part == nil then
			return `unknown part: {partId}`
		end
		if part.slot ~= slot then
			return `{partId} does not fit slot {slot}`
		end
		if not owned[partId] then
			return `part not fabricated: {partId}`
		end
	end

	local chassis = parts[slots.Chassis]
	local allowed = chassis.allowed or {}
	for _, slot in BuildRules.CHASSIS_FILTERED_SLOTS do
		local catalog = allowed[slot] or {}
		if not table.find(catalog, slots[slot]) then
			return `{slots[slot]} is not in the {slots.Chassis} catalog`
		end
	end

	local totals = Build.totals(slots, parts)
	if totals.cr > BuildRules.REACTOR_CAPACITY then
		return `Reactor Capacity {totals.cr} over {BuildRules.REACTOR_CAPACITY}`
	end
	return nil
end

return Build
