--!strict
-- UI Labs story: the report of a match won against others, one alone with the bots, and one without taking
-- part. Controls: which one, the forced input, and waiting for the rest.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchReport = require(script.Parent.MatchReport)
local MenuState = require(script.Parent.Parent.State.MenuState)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local function pay(over: { [string]: any }): any
	local base: any = {
		participated = true,
		credits = 3000,
		bonus = 0,
		isotopes = 3,
		leveled = 0,
		xp = 850,
		totalXp = 3200,
		blueprints = {},
	}
	for key, value in over do
		base[key] = value
	end
	return base
end

local OWN = { name = "RAccess17", kills = 10, deaths = 4, own = true }
local OTHERS = {
	{ name = "Ñandú_Veloz", kills = 7, deaths = 8, own = false },
	{ name = "Operador3", kills = 2, deaths = 7, own = false },
}

local REPORTS: { [string]: MenuState.MatchReport } = {
	First = { place = 1, bots = 2, standings = { OWN, OTHERS[1], OTHERS[2] }, pay = pay({}) },
	Level = {
		place = 1,
		bots = 0,
		standings = { OWN, OTHERS[1] },
		pay = pay({ totalXp = 4700, blueprints = { "chassis_light_kestrel" } }),
	},
	Alone = { place = 1, bots = 9, standings = { OWN }, pay = pay({ credits = 2500, xp = 600, isotopes = 0 }) },
	Absent = {
		place = 2,
		bots = 0,
		standings = { OTHERS[1], OWN },
		pay = pay({ participated = false, credits = 0, xp = 0, isotopes = 0 }),
	},
}

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { report = "First", input = "KeyboardAndMouse", chosen = false },
	story = function(props: { controls: { report: string, input: string, chosen: boolean } })
		return React.createElement(MatchReport, {
			report = REPORTS[props.controls.report] or REPORTS.First,
			chosen = props.controls.chosen,
			input = (Enum.PreferredInput :: any)[props.controls.input],
			onChoose = function() end,
		})
	end,
}
