--!strict
-- Which menu is open and what it shows, as Charm atoms. MenuController fills them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

local MenuState = {}

export type Menu = "Report" | "Hangar" | "Zone" | "Deploy" | "Global" | "Settings"

-- What the last mission paid (the server's MissionReport).
export type Report = {
	held: boolean,
	cleared: number,
	waves: number,
	participated: boolean,
	credits: number,
	bonus: number,
	isotopes: number, -- in all
	elite: number, -- of them, from the hostile Frames
	threat: number,
	missed: number, -- waves over before they joined
	unlocked: number?, -- the threat it opened
	blueprint: string?, -- part id
	pityLeft: number,
}

MenuState.open = Charm.atom(nil :: Menu?)
MenuState.report = Charm.atom(nil :: Report?)
MenuState.redeploying = Charm.atom(false) -- chose to deploy again; waiting for the squad
MenuState.threat = Charm.atom(1) -- the chosen mission card
MenuState.pending = Charm.atom(false) -- the Hangar waits for the server's answer

return MenuState
