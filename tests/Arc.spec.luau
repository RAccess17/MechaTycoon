--!strict
local Abilities = require("../src/shared/Data/Abilities")
local Arc = require("../src/shared/Logic/Arc")
local TestKit = require("./TestKit")
local Weapons = require("../src/shared/Data/Weapons")

local test, equal = TestKit.test, TestKit.equal

local function mortar(): Weapons.Arc
	local salvo = assert(Abilities.sh_mortar.salvo)
	return assert(salvo.projectile.arc)
end

test("a shell lands where it was aimed, near or far, up or down", function()
	local arc = mortar()
	for _, to in { { 40, -20, 0 }, { 0, -20, 200 }, { -90, 15, 60 } } do
		local vx, vy, vz, t = Arc.launch(arc, to[1], to[2], to[3])
		equal(math.abs(vx * t - to[1]) < 1e-6, true, "x")
		equal(math.abs(vy * t - arc.gravity * t * t / 2 - to[2]) < 1e-6, true, "y")
		equal(math.abs(vz * t - to[3]) < 1e-6, true, "z")
	end
end)

test("it clears a 30-stud cover halfway and comes down steeply", function()
	local arc = mortar()
	local vx, vy, _, t = Arc.launch(arc, 120, -20, 0)
	local half = t / 2
	equal(vy * half - arc.gravity * half * half / 2 > 70, true, "well over it")
	local fall = arc.gravity * t - vy
	equal(math.deg(math.atan(fall / vx)) > 65, true, "steep")
end)

test("everyone has almost two seconds to leave, and its shells stay in its range's reach", function()
	equal(Arc.time(mortar(), 30) > 1.9, true)
	equal(Arc.time(mortar(), mortar().reach) < 3, true)
end)

TestKit.finish()
