--!strict
local MechaParts = require("../src/shared/Data/MechaParts")
local Shield = require("../src/shared/Logic/Shield")
local ShieldData = require("../src/shared/Data/Shield")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("a Medium chassis splits 4000 into 1200 shield and 2800 hull", function()
	local shield, hull = Shield.split(4000, 0.3)
	equal(shield, 1200)
	equal(hull, 2800)
end)

test("a System changes the shield and never the hull", function()
	local shield, hull = Shield.split(4000, 0.3, 1.25)
	equal(shield, 1500)
	equal(hull, 2800)
end)

test("the shield absorbs first", function()
	local shield, hull = Shield.absorb(1200, 2800, 500)
	equal(shield, 700)
	equal(hull, 2800)
end)

test("damage past the shield goes to the hull", function()
	local shield, hull = Shield.absorb(200, 2800, 500)
	equal(shield, 0)
	equal(hull, 2500)
end)

test("the hull never goes below zero", function()
	local _, hull = Shield.absorb(0, 100, 500)
	equal(hull, 0)
end)

test("no regeneration before the delay", function()
	equal(Shield.regen(100, 1200, 4.9, 0.1, 5, 4), 100)
end)

test("after the delay it fills at max / regenTime per second", function()
	equal(Shield.regen(0, 1200, 6, 1, 5, 4), 300)
end)

test("it never passes the maximum", function()
	equal(Shield.regen(1190, 1200, 6, 1, 5, 4), 1200)
end)

test("the Light is the most shield, the Heavy the most hull", function()
	local function split(id: string): (number, number)
		local chassis = MechaParts[id]
		return Shield.split(chassis.integrity or 0, chassis.shieldShare or ShieldData.SHARE)
	end
	local lightShield, lightHull = split("chassis_light_kestrel")
	local mediumShield, mediumHull = split("chassis_medium_osric")
	local heavyShield, heavyHull = split("chassis_heavy_vardek")
	equal(lightShield > mediumShield and mediumShield > heavyShield, true)
	equal(lightHull < mediumHull and mediumHull < heavyHull, true)
end)

TestKit.finish()
