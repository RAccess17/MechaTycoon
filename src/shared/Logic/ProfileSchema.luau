--!strict
-- Player profile schema (docs/arquitectura-tecnica.md, T7): the default data for a new
-- Operator and the migrations that bring an older saved profile up to the current version.
-- Pure functions, no Roblox APIs: tested with Lune (tests/ProfileSchema.spec.luau).

local Levels = require("./Levels")

export type SlotName = "Chassis" | "Weapon" | "Tactical" | "Shoulder" | "System"

export type Loadout = {
	name: string,
	slots: { [string]: string }, -- [SlotName] = partId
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
	missions: number, -- paid missions and arena matches; 0 means the next one is their first (v2)
	threat: number, -- highest threat level unlocked, 1 to 4 (v2)
	rank: { xp: number }, -- total experience; the level comes from it (Logic/Levels, v5)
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
		-- Those of Data/Settings, by key (v4).
		sensitivity: number,
		stick: number,
		touch: number,
		volume: number,
		shake: number,
		cockpit: number,
		hudDensity: number,
		-- Not in any screen yet.
		fieldOfView: number,
		autoFirePvE: boolean,
		controls: { [string]: string }, -- Phase 2 rebinding
	},
}

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = 5
ProfileSchema.FREE_LOADOUT_SLOTS = 3

-- The starting build every Operator already has fabricated (docs/mechas-y-partes.md,
-- "Inicial"; docs/economia.md, Estándar rarity). Ids follow docs/mechas-y-partes.md and
-- must match src/shared/Data/MechaParts.luau once it exists (Phase 1).
local STARTER_SLOTS: { [string]: string } = {
	Chassis = "chassis_medium_osric",
	Weapon = "rifle_assault_kestrel",
	Tactical = "tac_repulsor",
	Shoulder = "sh_microrockets",
	System = "sys_supercapacitors",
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
				adjustmentsBySlot = {},
				cosmetic = {},
				paint = {},
				decals = {},
			},
		},
		activeLoadout = 1,
		loadoutSlots = ProfileSchema.FREE_LOADOUT_SLOTS,
		missions = 0,
		threat = 1,
		rank = { xp = 0 },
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
			stick = 1,
			touch = 1,
			volume = 1,
			shake = 1,
			cockpit = 1,
			fieldOfView = 80,
			autoFirePvE = false,
			hudDensity = 1,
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
	-- v3: each chassis has its own legs, and the System slot takes their place with the part every
	-- Operator starts with. The torso passives became Systems before any existed.
	[2] = function(data)
		for _, owned in { data.parts, data.blueprints } do
			owned.legs_biped_osric = nil
			owned.sys_supercapacitors = true
		end
		for _, loadout in data.loadouts do
			loadout.slots.Legs = nil
			loadout.slots.System = "sys_supercapacitors"
			loadout.torsoPassive = nil
		end
	end,
	-- v4: the options screen. Every option is a number (Data/Settings).
	[3] = function(data)
		local settings = data.settings
		settings.stick = 1
		settings.touch = 1
		settings.volume = 1
		settings.shake = 1
		settings.cockpit = 1
		settings.hudDensity = if settings.hudDensity == "Reduced" then 2 else 1
	end,
	-- v5: levels open the blueprints, not luck. Whoever had won some starts at the level they are worth.
	[4] = function(data)
		data.pity = nil
		data.rank = { xp = Levels.earned(data.blueprints) }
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
