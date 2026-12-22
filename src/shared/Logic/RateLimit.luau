--!strict
-- Token bucket for client messages (docs/arquitectura-tecnica.md, "Seguridad y anti-exploit"): up
-- to `burst` at once, refilled at `perSecond`. Pure functions, tested with Lune
-- (tests/RateLimit.spec.luau).

local RateLimit = {}

export type Bucket = { tokens: number, at: number }

function RateLimit.new(burst: number, now: number): Bucket
	return { tokens = burst, at = now }
end

-- Whether one more message may pass now; takes its token if so.
function RateLimit.take(bucket: Bucket, now: number, perSecond: number, burst: number): boolean
	bucket.tokens = math.min(burst, bucket.tokens + math.max(now - bucket.at, 0) * perSecond)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

return RateLimit
