--!strict
-- What the cockpit HUD shows about hits, as Charm atoms. Only the server's Hit event fills them
-- (WeaponController): the UI reads, never decides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)

local CombatFeedback = {}

-- The last hit the server confirmed for this player's shots. `at` is os.clock() when it arrived.
export type HitConfirm = { at: number, weakSpot: boolean }

-- Where damage came from: a direction on the ground plane in world space (X, Z), frozen when the
-- hit arrived, so it never follows the shooter afterwards (docs/ui-ux.md: through walls only a
-- direction, for 3 s). `source` is the shooter's UserId, so a repeat refreshes its own mark.
export type DamageMark = { source: number, x: number, z: number, at: number }

-- The last zone of this player's own Frame that the server said was struck (the silhouette in
-- the Integrity panel flashes it).
export type ZoneHit = { zone: HitZones.Zone, at: number }

CombatFeedback.hitConfirm = Charm.atom(nil :: HitConfirm?)
CombatFeedback.zoneHit = Charm.atom(nil :: ZoneHit?)
CombatFeedback.damageMarks = Charm.atom({} :: { DamageMark })

function CombatFeedback.confirmHit(weakSpot: boolean)
	CombatFeedback.hitConfirm({ at = os.clock(), weakSpot = weakSpot })
end

function CombatFeedback.markZone(zone: HitZones.Zone)
	CombatFeedback.zoneHit({ zone = zone, at = os.clock() })
end

function CombatFeedback.addDamage(source: number, x: number, z: number)
	local now = os.clock()
	local marks: { DamageMark } = {}
	for _, mark in CombatFeedback.damageMarks() do
		if mark.source ~= source and now - mark.at < GameFeel.DAMAGE_TIME then
			table.insert(marks, mark)
		end
	end
	table.insert(marks, { source = source, x = x, z = z, at = now })
	while #marks > GameFeel.DAMAGE_MARKS do
		table.remove(marks, 1)
	end
	CombatFeedback.damageMarks(marks)
end

return CombatFeedback
