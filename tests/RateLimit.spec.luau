--!strict
local RateLimit = require("../src/shared/Logic/RateLimit")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("a burst passes, then one per refill", function()
	local bucket = RateLimit.new(2, 0)
	equal(RateLimit.take(bucket, 0, 5, 2), true)
	equal(RateLimit.take(bucket, 0, 5, 2), true)
	equal(RateLimit.take(bucket, 0, 5, 2), false)
	equal(RateLimit.take(bucket, 0.25, 5, 2), true)
	equal(RateLimit.take(bucket, 0.25, 5, 2), false)
end)

test("a long wait never saves up more than the burst", function()
	local bucket = RateLimit.new(1, 0)
	equal(RateLimit.take(bucket, 100, 5, 1), true)
	equal(RateLimit.take(bucket, 100, 5, 1), false)
end)

TestKit.finish()
