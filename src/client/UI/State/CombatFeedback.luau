--!strict
-- What the cockpit HUD shows about hits, as Charm atoms. Only the server's Hit event fills them
-- (WeaponController), but for the pellets, which this screen throws and marks at once: the UI reads,
-- never decides.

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

-- A system line (docs/ui-ux.md, RegistroSistema): a prefix and one color by gravity.
export type SystemLine = { id: number, prefix: string, text: string, alarm: boolean, at: number }

-- While this player's Frame is destroyed: who destroyed it (nil for a self-destruction or a
-- fall), and when it deploys again.
export type Down = { by: string?, at: number, respawnAt: number }

-- Where each pellet of this player's last shotgun shot went, radians off the crosshair (right and up),
-- and what it met on this screen. The hit marker still waits for the server.
export type Pellet = { x: number, y: number, hit: boolean, weakSpot: boolean }
export type Pellets = { at: number, list: { Pellet } }

CombatFeedback.pellets = Charm.atom(nil :: Pellets?)
CombatFeedback.hitConfirm = Charm.atom(nil :: HitConfirm?)
CombatFeedback.zoneHit = Charm.atom(nil :: ZoneHit?)
CombatFeedback.killConfirm = Charm.atom(nil :: number?) -- os.clock() of this player's last kill
CombatFeedback.systemLines = Charm.atom({} :: { SystemLine })
CombatFeedback.down = Charm.atom(nil :: Down?)

local nextLine = 0

function CombatFeedback.addLine(prefix: string, text: string, alarm: boolean)
	local now = os.clock()
	local lines: { SystemLine } = {}
	for _, line in CombatFeedback.systemLines() do
		if now - line.at < GameFeel.SYSTEM_LINE_TIME then
			table.insert(lines, line)
		end
	end
	nextLine += 1
	table.insert(lines, { id = nextLine, prefix = prefix, text = text, alarm = alarm, at = now })
	while #lines > GameFeel.SYSTEM_LINES do
		table.remove(lines, 1)
	end
	CombatFeedback.systemLines(lines)
end

function CombatFeedback.confirmKill()
	CombatFeedback.killConfirm(os.clock())
end

function CombatFeedback.setDown(down: Down?)
	CombatFeedback.down(down)
end
CombatFeedback.damageMarks = Charm.atom({} :: { DamageMark })

function CombatFeedback.confirmHit(weakSpot: boolean)
	CombatFeedback.hitConfirm({ at = os.clock(), weakSpot = weakSpot })
end

function CombatFeedback.markPellets(list: { Pellet })
	CombatFeedback.pellets({ at = os.clock(), list = list })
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
