--!strict
local GameFeel = require("../src/shared/Data/GameFeel")
local Recoil = require("../src/shared/Logic/Recoil")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local RISE, RECOVER, CAP = GameFeel.RECOIL_RISE, 0.15, GameFeel.RECOIL_MAX

test("a kick rises to 1, swings a little past rest and is 0 after recover", function()
	equal(Recoil.envelope(-0.01, RISE, RECOVER), 0, "before the shot")
	equal(Recoil.envelope(0, RISE, RECOVER), 0, "at the shot")
	equal(Recoil.envelope(RISE, RISE, RECOVER), 1, "peak")
	local lowest = 1
	for i = 0, 100 do
		lowest = math.min(lowest, Recoil.envelope(RISE + (RECOVER - RISE) * i / 100, RISE, RECOVER))
	end
	assert(lowest < -0.05 and lowest > -0.15, `overshoot past rest between 5 and 15 %, got {lowest}`)
	equal(Recoil.envelope(RECOVER, RISE, RECOVER), 0, "back at rest")
end)

test("overlapping kicks add up, are capped and finished ones are dropped", function()
	local state = Recoil.new()
	for i = 0, 9 do
		Recoil.kick(state, i * 0.01)
	end
	equal(Recoil.amount(state, 0.1, RISE, RECOVER, CAP), CAP, "capped")
	equal(Recoil.amount(state, 1, RISE, RECOVER, CAP), 0, "all finished")
	equal(#state.kicks, 0, "dropped")
end)

test("sustained fire at 10 shots/s stays kicked without exceeding the cap", function()
	local state = Recoil.new()
	local highest, lowest = 0, 1
	for frame = 0, 120 do
		local now = frame / 60
		if frame % 6 == 0 then
			Recoil.kick(state, now)
		end
		local amount = Recoil.amount(state, now, RISE, RECOVER, CAP)
		highest = math.max(highest, amount)
		lowest = math.min(lowest, amount)
	end
	assert(highest <= CAP, "within the cap")
	assert(lowest > -0.2, `never far past rest, got {lowest}`)
end)

TestKit.finish()
