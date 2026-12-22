--!strict
-- The squad's mission as the HUD shows it (MissionService's ReplicatedStorage.Mission attributes),
-- as a Charm atom. MissionController copies it; nil while this player is in no squad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local MissionStatus = {}

export type Status = {
	state: string, -- "Gathering" | "Running" | "Ended"
	wave: number,
	waves: number,
	relay: number,
	relayMax: number,
	deadline: number, -- Workspace:GetServerTimeNow() a countdown ends, 0 if none
	respawns: number?,
	out: boolean, -- destroyed with no respawns left: watching until the end
	result: string?, -- "Held" | "Fell" | "Wiped"
}

MissionStatus.status = Charm.atom(nil :: Status?)

local function same(a: Status?, b: Status?): boolean
	if a == nil or b == nil then
		return a == b
	end
	for key, value in a :: any do
		if (b :: any)[key] ~= value then
			return false
		end
	end
	for key, value in b :: any do
		if (a :: any)[key] ~= value then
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

return MissionStatus
