--!strict
local ProfileSchema = require("../src/shared/Logic/ProfileSchema")
local Settings = require("../src/shared/Logic/Settings")
local SettingsData = require("../src/shared/Data/Settings")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

test("a new profile has every option at its default", function()
	local saved: any = ProfileSchema.new().settings
	for _, option in SettingsData.LIST do
		equal(saved[option.key], option.default, option.key)
		equal(Settings.clean(option.key, option.default), option.default, `{option.key} is valid`)
	end
end)

test("what is asked is brought to a valid value, or refused", function()
	equal(Settings.clean("sensitivity", 99), 3)
	equal(Settings.clean("sensitivity", -1), 0.2)
	equal(Settings.clean("sensitivity", 1.234), 1.2)
	equal(Settings.clean("cockpit", 7), 3)
	equal(Settings.clean("credits", 1), nil)
	equal(Settings.clean("volume", 0 / 0), nil)
	equal(Settings.clean("volume", "1"), nil)
end)

test("a range stops at its ends; a choice goes around", function()
	local volume = assert(Settings.option("volume"))
	equal(Settings.step(volume, 1, 1), 1)
	equal(Settings.step(volume, 1, -1), 0.9)
	local cockpit = assert(Settings.option("cockpit"))
	equal(Settings.step(cockpit, 3, 1), 1)
	equal(Settings.step(cockpit, 1, -1), 3)
end)

test("ten steps down and up come back to the same value", function()
	local option = assert(Settings.option("sensitivity"))
	local value = option.default
	for _ = 1, 5 do
		value = Settings.step(option, value, -1)
	end
	for _ = 1, 5 do
		value = Settings.step(option, value, 1)
	end
	equal(value, option.default)
end)

test("the player reads it in Spanish", function()
	equal(Settings.text(assert(Settings.option("volume")), 0.7), "70 %")
	equal(Settings.text(assert(Settings.option("sensitivity")), 1.5), "1,5")
	equal(Settings.text(assert(Settings.option("hudDensity")), 2), "REDUCIDA")
end)

TestKit.finish()
