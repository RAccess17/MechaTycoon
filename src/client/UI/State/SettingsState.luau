--!strict
-- This player's options (Data/Settings), as a Charm atom: what the screen shows and every controller
-- reads. They change here at once and are then saved by the server (MenuController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Settings = require(ReplicatedStorage.Shared.Logic.Settings)
local SettingsData = require(ReplicatedStorage.Shared.Data.Settings)

local SettingsState = {}

SettingsState.values = Charm.atom(Settings.defaults())

function SettingsState.get(key: SettingsData.Key): number
	return SettingsState.values()[key]
end

function SettingsState.set(key: string, value: number)
	local clean = Settings.clean(key, value)
	if clean and SettingsState.values()[key] ~= clean then
		local changed = table.clone(SettingsState.values())
		changed[key] = clean
		SettingsState.values(changed)
	end
end

return SettingsState
