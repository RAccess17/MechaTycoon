--!strict
-- Player profile schema (docs/arquitectura-tecnica.md, T7): the default data for a new
-- Operator and the migrations that bring an older saved profile up to the current version.
-- Pure functions, no Roblox APIs: tested with Lune (tests/ProfileSchema.spec.luau).

export type SlotName = "Chassis" | "Legs" | "Weapon" | "Tactical" | "Shoulder"

export type Loadout = {
	name: string,
	slots: { [string]: string }, -- [SlotName] = partId
	torsoPassive: string?, -- Phase 2
	adjustmentsBySlot: { [string]: string }, -- Phase 2: [SlotName] = adjustmentId
	cosmetic: { [string]: string }, -- Phase 2: Arms, Cockpit
	paint: { [string]: number }, -- PaintZone -> palette index
	decals: { [string]: string }, -- Calco_1 / Calco_2 -> decalId
}

export type Streak = { level: number, updatedAt: number }

export type Profile = {
	version: number,
	credits: number,
	isotopes: number,
	blueprints: { [string]: true },
	parts: { [string]: true }, -- fabricated once, forever
	adjustmentSlots: { [string]: true }, -- Phase 2
	adjustments: { [string]: true }, -- Phase 2
	loadouts: { Loadout },
	activeLoadout: number,
	loadoutSlots: number,
	pity: number, -- won missions in a row without a blueprint
	missions: number, -- paid PvE missions; 0 means the next one is their first (v2)
	threat: number, -- highest threat level unlocked, 1 to 3 (v2)
	rank: { level: number, xp: number }, -- Phase 2
	pvp: { -- Phase 2
		mmr: number?, -- nil until the first rated match (starting value is a Phase 2 decision)
		leaguePoints: number,
		league: string,
		warmupDay: number,
		warmupLeft: number,
		streak: Streak,
		frozenStreak: { level: number, frozenAt: number }?,
	},
	cosmetics: {
		paints: { [string]: true },
		decals: { [string]: true },
		arms: { [string]: true },
		cockpits: { [string]: true },
		accessories: { [string]: true },
	},
	purchases: { [string]: true }, -- processed Robux receipts
	settings: {
		sensitivity: number,
		fieldOfView: number,
		autoFirePvE: boolean,
		hudDensity: string, -- "Full" | "Reduced"
		controls: { [string]: string }, -- Phase 2 rebinding
	},
}

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 2
ProfileSchema.FREE_LOADOUT_SLOTS = 3

-- The starting build every Operator already has fabricated (docs/mechas-y-partes.md,
-- "Inicial"; docs/economia.md, Estándar rarity). Ids follow docs/mechas-y-partes.md and
-- must match src/shared/Data/MechaParts.luau once it exists (Phase 1).
local STARTER_SLOTS: { [string]: string } = {
	Chassis = "chassis_medium_osric",
	Legs = "legs_biped_osric",
	Weapon = "rifle_assault_kestrel",
	Tactical = "tac_repulsor",
	Shoulder = "sh_microrockets",
}
ProfileSchema.STARTER_SLOTS = table.freeze(STARTER_SLOTS)

local function starterOwned(): { [string]: true }
	local owned: { [string]: true } = {}
	for _, partId in ProfileSchema.STARTER_SLOTS do
		owned[partId] = true
	end
	return owned
end

-- A fresh copy of the default profile. ProfileStore stores its own copy as the template
-- and uses it in Profile:Reconcile() to fill keys missing from older saves.
function ProfileSchema.new(): Profile
	return {
		version = ProfileSchema.CURRENT_VERSION,
		credits = 0,
		isotopes = 0,
		blueprints = starterOwned(),
		parts = starterOwned(),
		adjustmentSlots = {},
		adjustments = {},
		loadouts = {
			{
				name = "Inicial",
				slots = table.clone(ProfileSchema.STARTER_SLOTS),
				torsoPassive = nil,
				adjustmentsBySlot = {},
				cosmetic = {},
				paint = {},
				decals = {},
			},
		},
		activeLoadout = 1,
		loadoutSlots = ProfileSchema.FREE_LOADOUT_SLOTS,
		pity = 0,
		missions = 0,
		threat = 1,
		rank = { level = 1, xp = 0 },
		pvp = {
			mmr = nil,
			leaguePoints = 0,
			league = "Bronze",
			warmupDay = 0,
			warmupLeft = 0,
			streak = { level = 1, updatedAt = 0 },
			frozenStreak = nil,
		},
		cosmetics = { paints = {}, decals = {}, arms = {}, cockpits = {}, accessories = {} },
		purchases = {},
		settings = {
			sensitivity = 1,
			fieldOfView = 80,
			autoFirePvE = false,
			hudDensity = "Full",
			controls = {},
		},
	}
end

-- Migrations: MIGRATIONS[n] turns a version n profile into version n + 1, in place.
-- Rule (T7): every schema change bumps CURRENT_VERSION and adds one here; never drop a
-- field without migrating it.
local MIGRATIONS: { [number]: (data: { [string]: any }) -> () } = {
	-- v2: loot (Phase 1, milestone 3). Nobody had been paid for a mission before it.
	[1] = function(data)
		data.missions = 0
		data.threat = 1
	end,
}

-- Brings saved data up to CURRENT_VERSION in place. Returns false and a reason when the
-- data cannot be used (newer than this server, or no migration path), so the caller can
-- refuse the session instead of overwriting it.
function ProfileSchema.migrate(data: { [string]: any }): (boolean, string?)
	local version = data.version
	if version == nil then
		-- A brand-new profile from the template always has a version; missing means the
		-- save predates versioning, which cannot happen for this game.
		return false, "profile has no version"
	end
	if typeof(version) ~= "number" or version ~= math.floor(version) or version < 1 then
		return false, `invalid profile version {tostring(version)}`
	end
	if version > ProfileSchema.CURRENT_VERSION then
		return false, `profile version {version} is newer than this server ({ProfileSchema.CURRENT_VERSION})`
	end

	while data.version < ProfileSchema.CURRENT_VERSION do
		local step = MIGRATIONS[data.version]
		if step == nil then
			return false, `no migration from version {data.version}`
		end
		step(data)
		data.version += 1
	end
	return true, nil
end

return ProfileSchema
