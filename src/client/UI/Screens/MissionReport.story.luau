--!strict
-- UI Labs story: the report of a won first mission, a win without a blueprint, a loss and one
-- without taking part. Controls: which one, the forced input, and waiting for the squad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuState = require(script.Parent.Parent.State.MenuState)
local MissionReport = require(script.Parent.MissionReport)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local function report(over: { [string]: any }): MenuState.Report
	local base: any = {
		held = true,
		cleared = 10,
		waves = 10,
		participated = true,
		credits = 4000,
		bonus = 0,
		isotopes = 0,
		elite = 0,
		threat = 1,
		missed = 0,
		blueprint = nil,
		pityLeft = 3,
	}
	for key, value in over do
		base[key] = value
	end
	return base
end

local REPORTS: { [string]: MenuState.Report } = {
	First = report({ cleared = 5, waves = 5, credits = 2750, bonus = 250, blueprint = "launcher_rocket_shrike" }),
	Win = report({}),
	Duplicate = report({ isotopes = 6, elite = 1, pityLeft = 5, threat = 2, unlocked = 3 }),
	Late = report({ missed = 4, credits = 2400 }),
	Loss = report({ held = false, cleared = 6, credits = 720, pityLeft = 1 }),
	Absent = report({ participated = false, credits = 0 }),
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
