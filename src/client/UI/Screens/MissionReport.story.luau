--!strict
-- UI Labs story: the report of a won first mission, a win, one past the last level, a loss and one
-- without taking part. Controls: which one, the forced input, and waiting for the squad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuState = require(script.Parent.Parent.State.MenuState)
local MissionReport = require(script.Parent.MissionReport)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local function report(over: { [string]: any }, pay: { [string]: any }): MenuState.Report
	local base: any = {
		held = true,
		cleared = 10,
		waves = 10,
		elite = 0,
		threat = 1,
		missed = 0,
		pay = {
			participated = true,
			credits = 4000,
			bonus = 0,
			isotopes = 0,
			leveled = 0,
			xp = 1000,
			totalXp = 3200,
			blueprints = {},
		},
	}
	for key, value in over do
		base[key] = value
	end
	for key, value in pay do
		base.pay[key] = value
	end
	return base
end

local REPORTS: { [string]: MenuState.Report } = {
	First = report(
		{ cleared = 5, waves = 5 },
		{ credits = 2750, bonus = 250, xp = 700, totalXp = 700, blueprints = { "launcher_rocket_shrike" } }
	),
	Win = report({}, {}),
	Extra = report({ elite = 3, threat = 2, unlocked = 3 }, { isotopes = 8, leveled = 5, totalXp = 28900 }),
	Late = report({ missed = 4 }, { credits = 2400, xp = 600 }),
	Loss = report({ held = false, cleared = 6 }, { credits = 720, xp = 360 }),
	Absent = report({}, { participated = false, credits = 0, xp = 0 }),
}

return {
	react = React,
	reactRoblox = ReactRoblox,
	controls = { report = "First", input = "KeyboardAndMouse", redeploying = false },
	story = function(props: { controls: { report: string, input: string, redeploying: boolean } })
		return React.createElement(MissionReport, {
			report = REPORTS[props.controls.report] or REPORTS.First,
			redeploying = props.controls.redeploying,
			input = (Enum.PreferredInput :: any)[props.controls.input],
			onChoose = function() end,
		})
	end,
}
