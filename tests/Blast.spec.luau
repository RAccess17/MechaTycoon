--!strict
local Blast = require("../src/shared/Logic/Blast")
local TestKit = require("./TestKit")
local Weapons = require("../src/shared/Data/Weapons")

local test, equal = TestKit.test, TestKit.equal

local launcher = Weapons.launcher_rocket_shrike
local rocket = launcher.rocket :: Weapons.Rocket

local function near(actual: number, expected: number, label: string?)
	assert(math.abs(actual - expected) < 1e-6, `{label or "value"}: expected {expected}, got {actual}`)
end

test("falloff: full at the center, the edge share at the radius, nothing beyond", function()
	near(Blast.falloff(rocket, 0), 1, "center")
	near(Blast.falloff(rocket, rocket.radius), rocket.edge, "edge")
	near(Blast.falloff(rocket, rocket.radius / 2), (1 + rocket.edge) / 2, "halfway is linear")
	equal(Blast.falloff(rocket, rocket.radius + 0.01), 0, "outside")
end)

test("damage: the shooter takes its share, the edge its share", function()
	equal(Blast.damageAt(launcher.damage, rocket, 0, 1), launcher.damage)
	equal(Blast.damageAt(launcher.damage, rocket, 0, rocket.self), math.floor(launcher.damage * rocket.self + 0.5))
	equal(Blast.damageAt(launcher.damage, rocket, rocket.radius, 1), math.floor(launcher.damage * rocket.edge + 0.5))
end)

test("direct hits destroy a Medium chassis with one magazine, faster than the Rifle", function()
	local integrity = 4000
	local hits = math.ceil(integrity / Blast.damageAt(launcher.damage, rocket, 0, 1))
	assert(hits <= launcher.magazine, `{hits} direct hits do not fit in one magazine`)
	local seconds = (hits - 1) / launcher.fireRate
	assert(seconds < 7, `direct-hit TTK {seconds} s should beat the Rifle's 7 to 9 s`)
end)

test("lifetime: the flight covers the weapon's range", function()
	local projectile = { damage = launcher.damage, range = launcher.maxRange, rocket = rocket }
	near(Blast.lifetime(projectile) * rocket.speed, launcher.maxRange)
end)

test("closest point on a box: inside is 0, outside measures to the nearest face or corner", function()
	local _, _, _, inside = Blast.closestOnBox(0.5, 0, 0, 1, 1, 1)
	equal(inside, 0, "inside")
	local x, y, z, face = Blast.closestOnBox(4, 0.5, 0, 1, 1, 1)
	equal(face, 3, "in front of a face")
	equal(x, 1)
	equal(y, 0.5)
	equal(z, 0)
	local _, _, _, corner = Blast.closestOnBox(4, 5, 1, 1, 1, 1)
	near(corner, 5, "to a corner")
end)

test("the rocket arms as it flies: a third of its damage point blank, all of it from afar", function()
	local rocket = Weapons.launcher_rocket_shrike.rocket :: any
	equal(Blast.armed(rocket.arm, 0), 0.35)
	equal(Blast.armed(rocket.arm, rocket.arm.from), 0.35)
	equal(math.abs(Blast.armed(rocket.arm, 40) - 0.675) < 1e-9, true)
	equal(Blast.armed(rocket.arm, rocket.arm.full), 1)
	equal(Blast.armed(rocket.arm, math.huge), 1)
	equal(Blast.armed(nil, 0), 1, "the others always are")
end)

TestKit.finish()
