--!strict
-- Keeps an Operator's options valid (Data/Settings). The screen steps through them and the server
-- checks what it is asked to save. Pure functions, tested with Lune (tests/Settings.spec.luau).

local SettingsData = require("../Data/Settings")

local Settings = {}

type Option = SettingsData.Option

function Settings.option(key: string): Option?
	for _, option in SettingsData.LIST do
		if option.key == key then
			return option
		end
	end
	return nil
end

function Settings.defaults(): { [string]: number }
	local values: { [string]: number } = {}
	for _, option in SettingsData.LIST do
		values[option.key] = option.default
	end
	return values
end

-- The nearest valid value to `value`, or nil for a key that does not exist or what is no number.
function Settings.clean(key: string, value: any): number?
	local option = Settings.option(key)
	if option == nil or type(value) ~= "number" or value ~= value then
		return nil
	end
	local choices = option.choices
	if choices then
		return math.clamp(math.floor(value + 0.5), 1, #choices)
	end
	local min, max, step = option.min or 0, option.max or 1, option.step or 1
	local steps = math.floor((math.clamp(value, min, max) - min) / step + 0.5)
	return math.floor((min + steps * step) * 1000 + 0.5) / 1000
end

-- The next value to one side (-1 or 1). A choice goes around; a range stops at its ends.
function Settings.step(option: Option, value: number, way: number): number
	local choices = option.choices
	if choices then
		return (value - 1 + way) % #choices + 1
	end
	return Settings.clean(option.key, value + way * (option.step or 1)) or value
end

-- As the player reads it.
function Settings.text(option: Option, value: number): string
	local choices = option.choices
	if choices then
		return choices[value] or choices[option.default]
	elseif option.percent then
		return `{math.floor(value * 100 + 0.5)} %`
	end
	return (string.gsub(string.format("%.1f", value), "%.", ","))
end

return Settings
