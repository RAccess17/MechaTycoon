--!strict
local Missions = require("../src/shared/Data/Missions")
local TestKit = require("./TestKit")
local Waves = require("../src/shared/Logic/Waves")

local test, equal = TestKit.test, TestKit.equal

test("one player gets the wave as written", function()
	equal(Waves.count(10, 1, 0.4), 10)
	equal(Waves.health(300, 1, 0.6), 300)
end)

test("a squad of four: +120 % enemies and +180 % health", function()
	equal(Waves.count(10, 4, 0.4), 22)
	equal(Waves.health(300, 4, 0.6), 840)
end)

test("the roster grows with the threat and the squad, up to the caps", function()
	local wave = { drones = 10, turrets = 4, frames = 2 }
	local alone = Waves.roster(wave, 1, 0.4, 1, 7, 4)
	equal(alone.drones, 10)
	equal(alone.turrets, 4)
	equal(alone.frames, 2)
	local full = Waves.roster(wave, 4, 0.4, 1.4, 7, 4)
	equal(full.drones, 31)
	equal(full.turrets, 7)
	equal(full.frames, 4)
	equal(Waves.roster({ drones = 6, turrets = 0, frames = 0 }, 4, 0.4, 1.4, 7, 4).frames, 0)
end)

test("a hostile Frame comes every 5 waves, two in the last, and every turret has its spot", function()
	for index, wave in Missions.WAVES do
		equal(wave.frames, if index == 10 then 2 elseif index % 5 == 0 then 1 else 0, `wave {index}`)
	end
	equal(Missions.MAX_TURRETS <= #Missions.TURRET_SPOTS, true)
end)

TestKit.finish()
