--!strict
-- What the zone panel shows (UI/Screens/ZonePanel), as Charm atoms ZoneController fills from the
-- server's attributes, plus the player's own picks in it. Only the picks are this client's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotBrain = require(ReplicatedStorage.Shared.Logic.BotBrain)
local Charm = require(ReplicatedStorage.Packages.Charm)

local ZoneState = {}

-- What the development room is doing, as the server has it.
export type Room = {
	bots: number,
	mode: BotBrain.Mode,
	invulnerable: boolean, -- this player's Frame
	noCooldown: boolean,
	botsInvulnerable: boolean,
}

ZoneState.zone = Charm.atom(nil :: string?) -- a name of Data/Zones, or nil outside them
ZoneState.room = Charm.atom({
	bots = 0,
	mode = "Still" :: BotBrain.Mode,
	invulnerable = false,
	noCooldown = false,
	botsInvulnerable = false,
} :: Room)

-- The picks: what the next bot carries, and the aids drawn on this screen only.
ZoneState.chassis = Charm.atom("chassis_medium_osric")
ZoneState.weapon = Charm.atom("rifle_assault_kestrel")
ZoneState.shoulder = Charm.atom("sh_microrockets")
ZoneState.system = Charm.atom("sys_supercapacitors") -- empty for none
ZoneState.boxes = Charm.atom(false) -- draw every Frame's hitboxes
ZoneState.log = Charm.atom(false) -- a system line for each hit

-- On the range: the damage per second of the burst this pilot is firing and its last hit; nil before
-- the first one.
export type Practice = { dps: number, last: number }
ZoneState.practice = Charm.atom(nil :: Practice?)

return ZoneState
