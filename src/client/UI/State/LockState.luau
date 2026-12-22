--!strict
-- The Micro-rockets' lock as the server last told this pilot (AbilityService), as a Charm atom
-- AbilityFxController fills. nil with nothing near the aim. The HUD only draws it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local LockState = {}

export type Lock = {
	player: Instance?, -- the pilot of the Frame it is on (Shared/Pilots)
	enemy: number?, -- or an enemy's id
	progress: number, -- 0 to 1; at 1 a salvo is guided
	kept: number, -- seconds a full lock still lasts with the aim off it; 0 while the aim is on it
}

LockState.lock = Charm.atom(nil :: Lock?)

return LockState
