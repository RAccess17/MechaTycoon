--!strict
-- The arena match as the HUD shows it (MatchService's attributes), as a Charm atom. MatchController copies it;
-- nil while this player is in none.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local MatchStatus = {}

export type Status = {
	state: string, -- "Gathering" | "Running" | "Ended"
	deadline: number, -- Workspace:GetServerTimeNow() the countdown ends
	operators: number,
	kills: number,
	bots: number, -- brought down
	place: number,
	best: number, -- the most kills anyone has
}

MatchStatus.status = Charm.atom(nil :: Status?)

function MatchStatus.set(status: Status?)
	local old = MatchStatus.status()
	if status == nil or old == nil then
		if old ~= status then
			MatchStatus.status(status)
		end
		return
	end
	for key, value in status :: any do
		if (old :: any)[key] ~= value then
			MatchStatus.status(status)
			return
		end
	end
end

return MatchStatus
