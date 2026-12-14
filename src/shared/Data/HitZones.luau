--!strict
-- Hit zones (docs/combate-controles.md, "Zonas de impacto" and "Hitboxes"). The six zones are
-- the same on every chassis; the chassis only changes the size of the boxes. Settings and
-- weapons never change the multipliers.

local Locomotion = require("./Locomotion")

export type Zone = "Cockpit" | "Front" | "Core" | "ArmR" | "ArmL" | "Legs"

export type Box = {
	zone: Zone,
	size: { number }, -- x, y, z
	at: { number }, -- center from the ground under the Frame's center; -Z is forward
}

local HitZones = {}

HitZones.ZONES = table.freeze({ "Cockpit", "Front", "Core", "ArmR", "ArmL", "Legs" } :: { Zone })

HitZones.MULTIPLIER = table.freeze({
	Cockpit = 1.25,
	Front = 1.0,
	Core = 1.5,
	ArmR = 0.8,
	ArmL = 0.8,
	Legs = 0.8,
} :: { [Zone]: number })

-- Dash: 50 % less damage during the first part of a dash.
HitZones.DASH_DAMAGE_MULTIPLIER = 0.5

-- Height of the Root's center above the ground. Layouts are measured from the ground.
HitZones.ROOT_HEIGHT = 9

-- Box layouts by chassis class. The Medium one wraps the Phase 0 placeholder (20 studs);
-- it is re-fitted to the blockout when the syncback models exist.
HitZones.LAYOUT = table.freeze({
	Medium = table.freeze({
		{ zone = "Cockpit", size = { 6, 3, 4 }, at = { 0, 17.5, -4.5 } },
		{ zone = "Front", size = { 9, 7, 4.5 }, at = { 0, 14.5, -0.75 } },
		{ zone = "Core", size = { 7, 5.5, 2.5 }, at = { 0, 15, 2.75 } },
		{ zone = "ArmR", size = { 2.4, 6.5, 7.5 }, at = { 5.6, 13.75, -2.75 } },
		{ zone = "ArmL", size = { 2.6, 6, 3 }, at = { -6, 14, -0.75 } },
		{ zone = "Legs", size = { 8, 11, 5 }, at = { 0, 5.5, -0.2 } },
	} :: { Box }),
} :: { [Locomotion.ChassisClass]: { Box } })

-- The layout for a chassis class; the Medium one when the class is unknown.
function HitZones.layoutFor(class: Locomotion.ChassisClass?): { Box }
	local layout = if class then HitZones.LAYOUT[class] else nil
	return layout or HitZones.LAYOUT.Medium
end

return HitZones
