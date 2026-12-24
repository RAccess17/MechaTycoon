--!strict
local TestKit = require("./TestKit")
local Tutorial = require("../src/shared/Logic/Tutorial")

local test, equal = TestKit.test, TestKit.equal

local function state(over: { [string]: any }): Tutorial.State
	local base: { [string]: any } = {
		onFoot = false,
		paid = 0,
		craftable = false,
		running = true,
		moved = 0,
		shots = 0,
		dashes = 0,
		tacticals = 0,
		shoulders = 0,
		melees = 0,
		seen = false,
		near = false,
		hull = 1,
		paused = false,
		repairing = false,
	}
	for key, value in over do
		base[key] = value
	end
	return base :: any
end

test("a new Operator is led to the pad", function()
	equal(Tutorial.step(state({ onFoot = true, running = false }), {}), "pad")
end)

test("in the mission each hint comes when it is of use and goes when done", function()
	local finished = {}
	equal(Tutorial.step(state({}), finished), "move")
	equal(Tutorial.step(state({ moved = 30 }), finished), nil, "nobody to shoot yet")
	equal(Tutorial.step(state({ moved = 30, seen = true }), finished), "fire")
	equal(Tutorial.step(state({ moved = 30, seen = true, shots = 9 }), finished), "dash")
	equal(Tutorial.step(state({ moved = 30, seen = true, shots = 9, near = true }), finished), "tactical")
	local close = { moved = 30, seen = true, shots = 9, near = true, tacticals = 1 }
	equal(Tutorial.step(state(close), finished), "melee", "pushed away once, now the fist")
	close.melees = 1
	equal(Tutorial.step(state(close), finished), "dash")
	equal(Tutorial.step(state({ moved = 30, seen = true, shots = 9, dashes = 1 }), finished), "shoulder")
	equal(
		Tutorial.step(state({ moved = 30, seen = true, shots = 9, dashes = 1, tacticals = 1, shoulders = 1 }), finished),
		nil
	)
end)

test("one already done never comes back, even after a new Frame starts from zero", function()
	local finished = {}
	Tutorial.step(state({ moved = 30, seen = true, shots = 9 }), finished)
	equal(Tutorial.step(state({ seen = true }), finished), nil)
end)

test("hurt and between waves, the repair comes first", function()
	equal(Tutorial.step(state({ hull = 0.5, paused = true }), {}), "repair")
	equal(Tutorial.step(state({ hull = 0.5 }), {}), "move")
end)

test("back in the base with the first blueprint, to fabricate it; then nothing more", function()
	equal(Tutorial.step(state({ onFoot = true, running = false, paid = 1, craftable = true }), {}), "craft")
	equal(Tutorial.step(state({ onFoot = true, running = false, paid = 1 }), {}), nil)
	equal(Tutorial.step(state({ paid = 1, seen = true }), {}), nil)
	equal(Tutorial.step(state({ onFoot = true, running = false, paid = 2, craftable = true }), {}), nil)
end)

TestKit.finish()
