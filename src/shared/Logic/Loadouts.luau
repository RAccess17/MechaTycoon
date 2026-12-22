--!strict
-- An Operator's saved loadouts (docs/mechas-y-partes.md, "Guardado de builds"): which one is
-- active, making new ones, how many fit and their paint. Each function changes the profile in
-- place, or returns why it cannot and leaves it as it was. Only DataService calls them on a real
-- profile. Pure functions, tested with Lune (tests/Loadouts.spec.luau).

local Economy = require("../Data/Economy")
local ProfileSchema = require("./ProfileSchema")

local Loadouts = {}

Loadouts.FACTORY = 0 -- the paint index that gives a zone its factory color back

local function isIndex(value: number, min: number, max: number): boolean
	return value == value and value == math.floor(value) and value >= min and value <= max
end

-- Makes loadout `index` the active one. The one after the last is made there and then, as a copy of
-- the active one, if the Operator has room for it.
function Loadouts.select(profile: ProfileSchema.Profile, index: number): string?
	local count = #profile.loadouts
	if not isIndex(index, 1, count + 1) then
		return `no loadout {index}`
	end
	if index > count then
		if index > profile.loadoutSlots then
			return `no room for loadout {index}`
		end
		local active = profile.loadouts[profile.activeLoadout]
		if active == nil then
			return "no active loadout to copy"
		end
		profile.loadouts[index] = {
			name = `Build {index}`,
			slots = table.clone(active.slots),
			torsoPassive = active.torsoPassive,
			adjustmentsBySlot = table.clone(active.adjustmentsBySlot),
			cosmetic = table.clone(active.cosmetic),
			paint = table.clone(active.paint),
			decals = table.clone(active.decals),
		}
	end
	profile.activeLoadout = index
	return nil
end

-- What room for one more loadout costs in Credits, or nil with every slot open.
function Loadouts.nextSlotCost(loadoutSlots: number): number?
	return Economy.LOADOUT_SLOT_COST[loadoutSlots + 1]
end

-- Paints a zone of the active loadout with a color of the palette, or FACTORY.
function Loadouts.paint(
	profile: ProfileSchema.Profile,
	zone: string,
	index: number,
	zones: { string },
	colors: number
): string?
	local active = profile.loadouts[profile.activeLoadout]
	if active == nil then
		return "no active loadout"
	elseif not table.find(zones, zone) then
		return `unknown paint zone: {zone}`
	elseif not isIndex(index, Loadouts.FACTORY, colors) then
		return `unknown color: {index}`
	end
	if index == Loadouts.FACTORY then
		active.paint[zone] = nil
	else
		active.paint[zone] = index
	end
	return nil
end

return Loadouts
