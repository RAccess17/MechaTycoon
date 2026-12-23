--!strict
-- The squad's mission as the HUD shows it (MissionService's ReplicatedStorage.Mission attributes),
-- as a Charm atom. MissionController copies it; nil while this player is in no squad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local MissionStatus = {}

export type Status = {
	state: string, -- "Gathering" | "Running" | "Ended"
	threat: number,
	wave: number,
	waves: number,
	relay: number,
	relayMax: number,
	deadline: number, -- Workspace:GetServerTimeNow() a countdown ends, 0 if none
	linkLost: boolean, -- on hold for whoever lost the connection
	respawns: number?,
	out: boolean, -- destroyed with no respawns left: watching until the end
	result: string?, -- "Held" | "Fell" | "Wiped"
}

-- The server's one mission as anyone in the base sees it (the mission cards).
export type Current = { state: string, threat: number, members: number, wave: number, waves: number }

MissionStatus.status = Charm.atom(nil :: Status?)
MissionStatus.current = Charm.atom({ state = "Idle", threat = 1, members = 0, wave = 0, waves = 0 } :: Current)

local function same(a: any, b: any): boolean
	if a == nil or b == nil then
		return a == b
	end
	for key, value in a do
		if b[key] ~= value then
			return false
		end
	end
	for key, value in b do
		if a[key] ~= value then
			return false
		end
	end
	return true
end

function MissionStatus.set(status: Status?)
	if not same(MissionStatus.status(), status) then
		MissionStatus.status(status)
	end
end

function MissionStatus.setCurrent(current: Current)
	if not same(MissionStatus.current(), current) then
		MissionStatus.current(current)
	end
end

return MissionStatus
