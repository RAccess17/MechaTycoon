--!strict
-- Who drives a Frame: a Player, or a bot (RAccess17, 2026-12-21: bots that fight exactly like a
-- player, for tests now and for the hostile Frames of the waves later). A bot is a Folder in
-- ReplicatedStorage/Bots (server's BotService) that stands where a Player would: combat keeps the
-- same attributes on it (Integrity, Shield, Destroyed), the network names it in the same events, and
-- its FRAME value holds the Frame it drives, as a Player's Character does. The simulation,
-- hitboxes, weapons and effects never ask which one it is; only what a person needs (a screen, a
-- profile, a camera) is for Players.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Pilot = Instance -- a Player or a bot's Folder

local Pilots = {}

Pilots.FOLDER = "Bots"
Pilots.FRAME = "Frame" -- ObjectValue in the bot: its Frame
Pilots.ID = "BotId" -- attribute of the bot: a negative number, where a Player has its UserId

local folder: Instance? = nil

-- The folder of the bots, or nil on a client before it has replicated.
function Pilots.folder(): Instance?
	if folder == nil then
		folder = ReplicatedStorage:FindFirstChild(Pilots.FOLDER)
	end
	return folder
end

function Pilots.isBot(pilot: Instance?): boolean
	return pilot ~= nil and pilot.Parent ~= nil and pilot.Parent == Pilots.folder()
end

function Pilots.bots(): { Pilot }
	local found = Pilots.folder()
	return if found then found:GetChildren() else {}
end

-- Everyone who may be driving a Frame.
function Pilots.all(): { Pilot }
	local all: { Pilot } = Players:GetPlayers() :: any
	for _, bot in Pilots.bots() do
		table.insert(all, bot)
	end
	return all
end

-- What the pilot drives now: a Player's Character (a Frame, or their avatar on foot) or a bot's
-- Frame. nil for anything that is not a pilot: clients name pilots in what they send.
function Pilots.body(pilot: Instance?): Model?
	if pilot == nil then
		return nil
	elseif pilot:IsA("Player") then
		return pilot.Character
	elseif Pilots.isBot(pilot) then
		local value = pilot:FindFirstChild(Pilots.FRAME)
		local frame = if value and value:IsA("ObjectValue") then value.Value else nil
		return if frame and frame:IsA("Model") then frame else nil
	end
	return nil
end

-- A number that is this pilot's alone: a Player's UserId, a bot's negative one.
function Pilots.id(pilot: Pilot): number
	if pilot:IsA("Player") then
		return pilot.UserId
	end
	local id = pilot:GetAttribute(Pilots.ID)
	return if type(id) == "number" then id else 0
end

return Pilots
