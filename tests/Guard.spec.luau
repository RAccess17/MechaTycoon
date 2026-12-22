--!strict
local Abilities = require("../src/shared/Data/Abilities")
local Guard = require("../src/shared/Logic/Guard")
local MechaParts = require("../src/shared/Data/MechaParts")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("the Heavy's shield takes 30 % of its Integrity", function()
	local guard = assert(Abilities.tac_energy_shield.guard)
	equal(Guard.capacity(MechaParts.chassis_heavy_vardek.integrity :: number, guard.share), 1620)
end)

test("the hit that breaks it is stopped whole", function()
	equal(Guard.absorb(100, 36), 64)
	equal(Guard.absorb(20, 750), 0)
	equal(Guard.absorb(20, -5), 20)
end)

test("a shot from ahead meets it; one that ends short, goes under or away does not", function()
	local function cross(x: number, y: number, z: number, dz: number, length: number): number?
		return Guard.crossing(x, y, z, 0, 0, dz, length, 9, 8, 1)
	end
	equal(cross(0, 0, -20, 1, 100), 19)
	equal(cross(0, 0, -20, 1, 10), nil, "ends short")
	equal(cross(0, -9, -20, 1, 100), nil, "under it")
	equal(cross(0, 0, -20, -1, 100), nil, "away")
	equal(cross(0, 0, 0, 1, 100), 0, "from inside")
	equal(cross(0, 0, -1, 1, 100), 0, "from its face")
end)

TestKit.finish()
