--!strict
local AirPose = require("../src/shared/Logic/AirPose")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local PARAMS: AirPose.Params = {
	blendIn = 0.15,
	tuck = 3.5,
	back = 1.2,
	reach = 0.25,
	fallSpeed = 40,
	tuckEase = 6,
	landDrop = 1,
	landSpeed = 70,
	dashDrop = 0.6,
	dashSpeed = 90,
	settleFrequency = 2.5,
	settleDamping = 0.7,
}
local DT = 1 / 60

-- Runs `seconds` with the Frame `airborne`, moving up at `vy`; returns the last outputs and
-- the lowest drop seen.
local function run(
	state: AirPose.State,
	seconds: number,
	airborne: boolean,
	vy: number
): (number, number, number, number)
	local air, tuck, drop, lowest = 0, 0, 0, math.huge
	for _ = 1, math.floor(seconds / DT + 0.5) do
		air, tuck, drop = AirPose.step(state, airborne, vy, DT, PARAMS)
		lowest = math.min(lowest, drop)
	end
	return air, tuck, drop, lowest
end

test("on the ground nothing moves", function()
	local state = AirPose.new()
	local air, tuck, drop = run(state, 1, false, 0)
	equal(air, 0, "no air pose")
	equal(tuck, 0, "no tuck")
	equal(drop, 0, "no drop")
end)

test("taking off blends the feet into the tuck over blendIn, not at once", function()
	local state = AirPose.new()
	local air = AirPose.step(state, true, 50, DT, PARAMS)
	assert(air > 0 and air < 0.2, `first frame {air}`)
	air = run(state, PARAMS.blendIn, true, 50)
	equal(air, 1, "fully in the air pose")
end)

test("rising the legs draw up; falling fast they reach for the ground", function()
	local state = AirPose.new()
	local _, rising = run(state, 0.6, true, 40)
	assert(rising > 0.9, `rising tuck {rising}`)
	local _, falling = run(state, 0.6, true, -60)
	assert(falling < 0.35, `falling tuck {falling}`)
end)

test("landing drops the body by how fast it fell, then it settles back past rest a little", function()
	local function landing(speed: number): (number, number)
		local state = AirPose.new()
		run(state, 0.5, true, -speed)
		local _, _, _, lowest = run(state, 0.3, false, 0)
		local highest = -math.huge
		for _ = 1, 120 do
			local _, _, drop = AirPose.step(state, false, 0, DT, PARAMS)
			highest = math.max(highest, drop)
		end
		return lowest, highest
	end
	local soft = landing(20)
	local hard, overshoot = landing(70)
	assert(hard < soft, "a harder landing drops more")
	assert(math.abs(hard + PARAMS.landDrop) < 0.25, `full landing dips about landDrop: {hard}`)
	assert(overshoot > 0 and overshoot < 0.2, `overshoot {overshoot}`)
	local state = AirPose.new()
	run(state, 0.5, true, -70)
	local _, _, settled = run(state, 3, false, 0)
	assert(math.abs(settled) < 0.01, `settled {settled}`)
end)

test("after landing the feet blend back to the ground over blendIn", function()
	local state = AirPose.new()
	run(state, 0.5, true, -30)
	local air = AirPose.step(state, false, 0, DT, PARAMS)
	assert(air > 0.8, "still mostly in the air pose the first frame")
	air = run(state, PARAMS.blendIn, false, 0)
	equal(air, 0, "back on the ground")
end)

test("a run-dash settles deeper than a dash, both less than a landing", function()
	local function dip(speed: number): number
		local state = AirPose.new()
		AirPose.settle(state, speed, PARAMS)
		local _, _, _, lowest = run(state, 0.5, false, 0)
		return lowest
	end
	local dash, runDash = dip(70), dip(90)
	assert(runDash < dash and dash < 0, `dash {dash}, run-dash {runDash}`)
	assert(runDash > -PARAMS.landDrop, "less than a full landing")
end)

test("a long hitch does not launch the body", function()
	local state = AirPose.new()
	run(state, 0.5, true, -500)
	local _, _, drop = AirPose.step(state, false, 0, 5, PARAMS)
	assert(drop >= -1.5 * PARAMS.landDrop, `drop {drop}`)
end)

TestKit.finish()
