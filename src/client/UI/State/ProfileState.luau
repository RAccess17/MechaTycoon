--!strict
-- The player's own profile as the menus show it, as a Charm atom the server fills (DataService's
-- ProfileState event, received by MenuController). The UI only reads it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local ProfileState = {}

export type Profile = {
	credits: number,
	isotopes: number,
	blueprints: { [string]: true },
	parts: { [string]: true },
	slots: { [string]: string }, -- the active loadout's
}

ProfileState.profile = Charm.atom({ credits = 0, isotopes = 0, blueprints = {}, parts = {}, slots = {} } :: Profile)

return ProfileState
