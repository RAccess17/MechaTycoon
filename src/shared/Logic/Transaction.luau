--!strict
-- Atomic resource changes on a profile (docs/economia.md, "Reglas para la implementación").
-- Every gain or spend of Credits, Isotopes, blueprints or parts goes through
-- Transaction.apply, called only by DataService.transact: all checks run first, then all
-- changes are written, so a failed transaction never charges or grants anything.
-- Game rules (does the player have the blueprint? what does it cost?) are the caller's
-- job; this module only guarantees the profile stays valid.
-- Pure functions, no Roblox APIs: tested with Lune (tests/Transaction.spec.luau).

local ProfileSchema = require("./ProfileSchema")

export type Change = {
	credits: number?, -- delta: positive gains, negative spends
	isotopes: number?, -- delta
	blueprints: { string }?, -- blueprint ids to grant (must not be owned yet)
	parts: { string }?, -- part ids to grant (must not be owned yet)
	missions: number?, -- paid missions to add
	pity: number?, -- the new count, not a delta
	threat: number?, -- the new unlocked level, not a delta; it never goes down
	loadoutSlots: number?, -- the new number of loadouts that fit, not a delta; it never goes down
}

local Transaction = {}

local function isWhole(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge and value == math.floor(value)
end

local function checkDelta(name: string, delta: number?, balance: number): string?
	if delta == nil then
		return nil
	end
	if not isWhole(delta) then
		return `{name} delta must be a whole number, got {delta}`
	end
	if balance + delta < 0 then
		return `not enough {name}: have {balance}, need {-delta}`
	end
	return nil
end

local function checkGrants(name: string, ids: { string }?, owned: { [string]: true }): string?
	if ids == nil then
		return nil
	end
	local seen: { [string]: true } = {}
	for _, id in ids do
		if id == "" then
			return `empty {name} id`
		end
		if owned[id] or seen[id] then
			return `{name} already owned: {id}`
		end
		seen[id] = true
	end
	return nil
end

local function checkCount(name: string, value: number?, min: number): string?
	if value ~= nil and (not isWhole(value) or value < min) then
		return `{name} must be a whole number of at least {min}, got {value}`
	end
	return nil
end

-- Returns the reason the change cannot be applied, or nil if it can.
function Transaction.validate(profile: ProfileSchema.Profile, change: Change): string?
	return checkDelta("credits", change.credits, profile.credits)
		or checkDelta("isotopes", change.isotopes, profile.isotopes)
		or checkGrants("blueprint", change.blueprints, profile.blueprints)
		or checkGrants("part", change.parts, profile.parts)
		or checkCount("missions", change.missions, 0)
		or checkCount("pity", change.pity, 0)
		or checkCount("threat", change.threat, profile.threat)
		or checkCount("loadoutSlots", change.loadoutSlots, profile.loadoutSlots)
end

-- Validates, then applies the whole change in place. Returns false and the reason
-- without touching the profile if any part of the change is invalid.
function Transaction.apply(profile: ProfileSchema.Profile, change: Change): (boolean, string?)
	local problem = Transaction.validate(profile, change)
	if problem then
		return false, problem
	end

	profile.credits += change.credits or 0
	profile.isotopes += change.isotopes or 0
	for _, id in change.blueprints or {} do
		profile.blueprints[id] = true
	end
	for _, id in change.parts or {} do
		profile.parts[id] = true
	end
	profile.missions += change.missions or 0
	profile.pity = change.pity or profile.pity
	profile.threat = change.threat or profile.threat
	profile.loadoutSlots = change.loadoutSlots or profile.loadoutSlots
	return true, nil
end

return Transaction
