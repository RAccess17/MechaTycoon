--!strict
-- Hit zones (docs/combate-controles.md, "Zonas de impacto" and "Hitboxes"). The six zones are
-- the same on every chassis; the chassis only changes the size of the boxes, which live in
-- the chassis model's Hitbox folder (one Part per zone, named as below). Settings and
-- weapons never change the multipliers.

export type Zone = "Cockpit" | "Front" | "Core" | "ArmR" | "ArmL" | "Legs"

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

return HitZones
