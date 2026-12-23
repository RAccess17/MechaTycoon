--!strict
local Format = require("../src/shared/Logic/Format")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("upper case keeps Spanish accents", function()
	equal(Format.upper("Piernas Bípedas"), "PIERNAS BÍPEDAS")
	equal(Format.upper("Cañón de Pulso · II"), "CAÑÓN DE PULSO · II")
end)

test("thousands", function()
	equal(Format.thousands(0), "0")
	equal(Format.thousands(999), "999")
	equal(Format.thousands(3000), "3.000")
	equal(Format.thousands(1284500), "1.284.500")
end)

test("the threats", function()
	equal(Format.roman(3), "III")
	equal(Format.roman(4), "IV")
end)

test("studs read as meters: a Medium is under seven tall", function()
	equal(Format.meters(0), 0)
	equal(math.floor(Format.meters(142) + 0.5), 40)
	equal(math.floor(Format.meters(24) * 10 + 0.5), 67)
end)

TestKit.finish()
