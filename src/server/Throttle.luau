--!strict
-- Limits how often each player may send one client message (docs/arquitectura-tecnica.md,
-- "Seguridad y anti-exploit"). One Throttle per message; what goes over it is ignored.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimit = require(ReplicatedStorage.Shared.Logic.RateLimit)

local Throttle = {}

-- Returns a function that says whether `player` may send one more now.
function Throttle.new(perSecond: number, burst: number): (player: Player) -> boolean
	local buckets: { [Player]: RateLimit.Bucket } = {}
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
	return function(player: Player): boolean
		local bucket = buckets[player]
		if bucket == nil then
			bucket = RateLimit.new(burst, os.clock())
			buckets[player] = bucket
		end
		return RateLimit.take(bucket, os.clock(), perSecond, burst)
	end
end

return Throttle
