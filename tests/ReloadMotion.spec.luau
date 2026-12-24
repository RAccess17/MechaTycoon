--!strict
local ReloadMotion = require("../src/shared/Logic/ReloadMotion")
local Reloads = require("../src/shared/Data/Reloads")
local TestKit = require("./TestKit")
local Weapons = require("../src/shared/Data/Weapons")

local test, equal = TestKit.test, TestKit.equal

test("every weapon has its reload, and it adds up", function()
	for id in Weapons do
		local reload = Reloads.WEAPONS[id]
		equal(reload ~= nil, true, id)
		equal(
			reload.drop < reload.take
				and reload.take < reload.home
				and reload.home < reload.locked
				and reload.locked < 1,
			true,
			id
		)
		equal(reload.hand[1].spot, Reloads.GRIP, id)
		equal(reload.hand[#reload.hand].spot, Reloads.GRIP, `{id}: back on the weapon`)
		for _, keys in { reload.hand, reload.open, reload.weapon, reload.action or {} } :: { { any } } do
			local last = -1
			for _, key in keys do
				equal(key.t > last and key.t <= 1, true, `{id} at {key.t}`)
				last = key.t
				equal(
					key.spot == nil or key.spot == Reloads.GRIP or reload.spots[key.spot] ~= nil,
					true,
					`{id} {key.spot}`
				)
			end
		end
	end
end)

test("the hand is at the seat as the new magazine goes home, and away as the old one falls", function()
	for id, reload in Reloads.WEAPONS do
		local from, to, alpha = ReloadMotion.between(reload.hand, reload.home)
		equal(from.spot, reload.seat, id)
		equal(to.spot == reload.seat or alpha == 0, true, id)
	end
end)

test("the weapon ends as it began: held to fire, shut, the fingers closed", function()
	for id, reload in Reloads.WEAPONS do
		local held = ReloadMotion.between(reload.weapon, 1)
		for _, field in { "x", "y", "z", "pitch", "yaw", "roll" } do
			equal((held :: any)[field], 0, `{id} {field}`)
		end
		equal(ReloadMotion.value(reload.open, 1), 0, id)
		for _, auto in reload.autos do
			local last = ReloadMotion.between(auto.keys, 1)
			for _, field in { "x", "y", "z", "pitch", "yaw", "roll" } do
				equal((last :: any)[field], 0, `{id} {auto.joint} {field}`)
			end
			equal((auto.back or 0) < 1, true, id)
		end
		if reload.motor then
			equal(ReloadMotion.value(reload.motor, 1), 0, id)
		end
		if reload.action then
			equal(ReloadMotion.value(reload.action, 1), 0, id)
			equal(ReloadMotion.value(reload.action, reload.home) > 0, true, `{id}: open to load it`)
		end
	end
end)

test("moves are straight and even", function()
	local keys = { { t = 0.2, v = 0 }, { t = 0.4, v = 10 } }
	equal(ReloadMotion.value(keys, 0), 0)
	equal(math.abs(ReloadMotion.value(keys, 0.3) - 5) < 1e-9, true)
	equal(ReloadMotion.value(keys, 0.9), 10)
end)

test("a knock jolts at once and has died out well before the next", function()
	local reload = Reloads.WEAPONS.shotgun_double_kestrel
	equal(ReloadMotion.ring(reload, reload.knocks[1], 2), 1)
	equal(math.abs(ReloadMotion.ring(reload, reload.knocks[2] - 0.01, 2)) < 0.01, true)
	equal(ReloadMotion.knocks(reload, 0), 0)
	equal(ReloadMotion.knocks(reload, 1), 3)
end)

TestKit.finish()
