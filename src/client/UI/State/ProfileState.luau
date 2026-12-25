--!strict
-- The player's own profile as the menus show it, as a Charm atom the server fills (DataService's
-- ProfileState event, received by MenuController). The UI only reads it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local ProfileState = {}

export type Loadout = {
	slots: { [string]: string },
	paint: { [string]: number }, -- zone -> index in Data/Paint
}

export type Profile = {
	credits: number,
	isotopes: number,
	missions: number,
	xp: number, -- in all; the level comes from it (Logic/Levels)
	threat: number, -- the highest unlocked
	blueprints: { [string]: true },
	parts: { [string]: true },
	loadouts: { Loadout },
	active: number, -- the active loadout's number
	loadoutSlots: number, -- how many fit
}

ProfileState.profile = Charm.atom({
	credits = 0,
	isotopes = 0,
	missions = 0,
	xp = 0,
	threat = 1,
	blueprints = {},
	parts = {},
	loadouts = {},
	active = 1,
	loadoutSlots = 0,
} :: Profile)

return ProfileState
