--!strict
local LookSway = require("../src/shared/Logic/LookSway")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local PARAMS: LookSway.Params = {
	lag = 0.025,
	max = math.rad(6),
	rateEase = 12,
	ease = 14,
	roll = 0.6,
	snap = 0.5,
}
local DT = 1 / 60

-- Turns at `rate` rad/s (yaw) for `seconds`, starting from yaw `from`; returns the last result.
local function turn(
	state: LookSway.State,
	from: number,
	rate: number,
	seconds: number
): (number, number, number, number)
	local yaw = from
	local y, p, r = 0, 0, 0
	for _ = 1, math.floor(seconds / DT) do
		yaw += rate * DT
		y, p, r = LookSway.step(state, yaw, 0, DT, PARAMS)
	end
	return y, p, r, yaw
end

test("holding still, the weapon stays centered", function()
	local state = LookSway.new()
	local y, p = turn(state, 0, 0, 1)
	equal(y, 0)
	equal(p, 0)
end)

test("turning left, the weapon trails right, and banks", function()
	local state = LookSway.new()
	local y, _, r = turn(state, 0, 2, 1)
	equal(y < 0, true)
	equal(math.abs(y - -2 * PARAMS.lag) < 0.005, true)
	equal(r < 0, true)
end)

test("a fast turn is capped", function()
	local state = LookSway.new()
	local y = turn(state, 0, 20, 1)
	equal(math.abs(y + PARAMS.max) < 1e-3, true)
end)

test("it comes back when the turn stops", function()
	local state = LookSway.new()
	local _, _, _, yaw = turn(state, 0, 2, 1)
	local y = turn(state, yaw, 0, 1)
	equal(math.abs(y) < 1e-3, true)
end)

test("a view set by a respawn is not a turn", function()
	local state = LookSway.new()
	LookSway.step(state, 0, 0, DT, PARAMS)
	local y = LookSway.step(state, 3, 0, DT, PARAMS)
	equal(y, 0)
end)

test("looking up, the weapon trails down", function()
	local state = LookSway.new()
	local pitch = 0
	local p = 0
	for _ = 1, 60 do
		pitch += 1 * DT
		_, p = LookSway.step(state, 0, pitch, DT, PARAMS)
	end
	equal(p < 0, true)
end)

TestKit.finish()
