--!strict
local RunPose = require("../src/shared/Logic/RunPose")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

local PARAMS: RunPose.Params = { blendTime = 0.35, lean = math.rad(12), drop = 1.4 }

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-6 then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

test("the stance eases in over blendTime and back out", function()
	local blend = 0
	for _ = 1, 21 do -- 0.35 s at 60 Hz
		blend = RunPose.blend(blend, true, 1 / 60, PARAMS)
	end
	near(blend, 1, "fully in")
	equal(RunPose.blend(blend, true, 1 / 60, PARAMS), 1, "never past 1")
	for _ = 1, 21 do
		blend = RunPose.blend(blend, false, 1 / 60, PARAMS)
	end
	near(blend, 0, "fully out")
end)

test("the server and a client at any frame rate reach the same blend", function()
	local at60, at24 = 0, 0
	for _ = 1, 12 do -- 0.2 s at 60 Hz
		at60 = RunPose.blend(at60, true, 1 / 60, PARAMS)
	end
	for _ = 1, 4 do -- the same 0.2 s at 20 fps
		at24 = RunPose.blend(at24, true, 1 / 20, PARAMS)
	end
	near(at60, at24, "same blend")
end)

test("shape: nothing walking, the full lean and drop running, eased at both ends", function()
	local lean, drop = RunPose.shape(0, PARAMS)
	equal(lean, 0, "no lean")
	equal(drop, 0, "no drop")
	lean, drop = RunPose.shape(1, PARAMS)
	near(lean, PARAMS.lean, "full lean")
	near(drop, PARAMS.drop, "full drop")
	local early = RunPose.shape(0.1, PARAMS)
	assert(early < PARAMS.lean * 0.1, "starts gently")
end)

TestKit.finish()
