--!strict
-- Hit zones (docs/combate-controles.md, "Zonas de impacto" and "Hitboxes"). The six zones are
-- the same on every chassis; the chassis only changes the size of the boxes, which live in
-- the chassis model's Hitbox folder. Each zone has one or more Parts, named after the zone
-- (`Core`) or the zone plus a suffix (`ArmR_Superior`): an arm that holds the weapon is an L
-- and needs two boxes. Settings and weapons never change the multipliers.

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

local IS_ZONE: { [string]: boolean } = {}
for _, zone in HitZones.ZONES do
	IS_ZONE[zone] = true
end

-- The zone a hitbox Part belongs to, from its name: `ArmR` and `ArmR_Inferior` are both ArmR.
function HitZones.zoneOf(name: string): Zone?
	local zone = string.match(name, "^([^_]+)_[^_]+$") or name
	return if IS_ZONE[zone] then zone :: Zone else nil
end

-- The arm bone each arm box rides on, by its suffix (`ArmR_Superior` follows the UpperArm).
-- Arm boxes follow the weapon pose (Rest or Fire) on the server and on every client, so a
-- raised arm is hit as an arm (decided by RAccess17 on 2026-12-14). Unlisted boxes stay on
-- the chassis.
HitZones.ARM_BONE = table.freeze({
	Superior = "UpperArm",
	Inferior = "Forearm",
} :: { [string]: "UpperArm" | "Forearm" })

-- Zones that stay with the legs when the chassis tilts at the hip to aim; every other box
-- tilts with the chassis.
HitZones.ON_LEGS = table.freeze({ Legs = true } :: { [Zone]: boolean })

-- Dash: 50 % less damage during the first part of a dash.
HitZones.DASH_DAMAGE_MULTIPLIER = 0.5

return HitZones
