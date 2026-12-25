--!strict
-- Which menu is open and what it shows, as Charm atoms. MenuController fills them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local ReportPanel = require(script.Parent.Parent.Components.ReportPanel)

local MenuState = {}

export type Menu = "Report" | "Match" | "Hangar" | "Zone" | "Deploy" | "Global" | "Settings"

-- What the last mission paid (the server's MissionReport).
export type Report = {
	held: boolean,
	cleared: number,
	waves: number,
	pay: ReportPanel.Pay,
	elite: number, -- of its Isotopes, from the hostile Frames
	threat: number,
	missed: number, -- waves over before they joined
	unlocked: number?, -- the threat it opened
}

-- And the last arena match (the server's MatchReport).
export type MatchReport = {
	pay: ReportPanel.Pay,
	place: number,
	bots: number, -- brought down
	standings: { { name: string, kills: number, deaths: number, own: boolean } }, -- the first one first
}

MenuState.open = Charm.atom(nil :: Menu?)
MenuState.report = Charm.atom(nil :: Report?)
MenuState.match = Charm.atom(nil :: MatchReport?)
MenuState.redeploying = Charm.atom(false) -- chose to deploy again, on either; waiting for the rest
MenuState.threat = Charm.atom(1) -- the chosen mission card
MenuState.pending = Charm.atom(false) -- the Hangar waits for the server's answer

return MenuState
