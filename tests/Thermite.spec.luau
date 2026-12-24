--!strict
local Abilities = require("../src/shared/Data/Abilities")
local TestKit = require("./TestKit")
local Thermite = require("../src/shared/Logic/Thermite")

local test, equal = TestKit.test, TestKit.equal
local salvo = assert(Abilities.sh_mortar.salvo)
local pool = assert(salvo.projectile.pool)

test("whoever stands on it burns; beside it or over it, no", function()
	equal(Thermite.under(0, 0, 0, pool), true)
	equal(Thermite.under(pool.radius, 0, 0, pool), true, "a foot on its edge")
	equal(Thermite.under(pool.radius + 4, 0, 0, pool), false)
	equal(Thermite.under(0, pool.height + 1, 0, pool), false, "jumping over it")
	equal(Thermite.under(0, -10, 0, pool), false, "a floor below")
end)

test("leaving pays: the fire alone does less than the shells", function()
	local shells = salvo.projectile.damage * salvo.count
	equal(pool.damage * pool.life < shells, true)
	equal(pool.damage * pool.burn < salvo.projectile.damage, true)
	equal(pool.life < Abilities.sh_mortar.cooldown, true, "it goes out before the next salvo")
end)

TestKit.finish()
