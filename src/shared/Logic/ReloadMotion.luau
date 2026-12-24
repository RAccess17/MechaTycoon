--!strict
-- The moments of a reload (Data/Reloads), pure and tested with Lune (tests/ReloadMotion.spec.luau): between two
-- keys everything moves in a straight line at an even speed, as a servo does.

local Reloads = require("../Data/Reloads")

local ReloadMotion = {}

-- The keys (each with its moment, `t`) before and after `t` and how far between them it is, 0 to 1. Before the first or after the last, that
-- one alone.
function ReloadMotion.between<K>(keys: { K }, t: number): (K, K, number)
	local last: any = keys[1]
	for _, key: any in keys do
		if t < key.t then
			local span = key.t - last.t
			return last, key, if span > 0 then math.max(t - last.t, 0) / span else 0
		end
		last = key
	end
	return last, last, 0
end

function ReloadMotion.value(keys: { { read t: number, read v: number } }, t: number): number
	local from, to, alpha = ReloadMotion.between(keys, t)
	return from.v + (to.v - from.v) * alpha
end

-- How hard the last knock still rings, -1 to 1: a jolt and a small settle. `seconds`: the whole reload's.
function ReloadMotion.ring(reload: Reloads.Reload, t: number, seconds: number): number
	local ring = 0
	for _, knock in reload.knocks do
		local since = (t - knock) * seconds
		if since >= 0 then
			ring += math.exp(-since / Reloads.KNOCK.time) * math.cos(since / Reloads.KNOCK.time * 1.6)
		end
	end
	return math.clamp(ring, -1, 1)
end

-- How many of its knocks have sounded by `t`.
function ReloadMotion.knocks(reload: Reloads.Reload, t: number): number
	local count = 0
	for _, knock in reload.knocks do
		count += if t >= knock then 1 else 0
	end
	return count
end

return ReloadMotion
