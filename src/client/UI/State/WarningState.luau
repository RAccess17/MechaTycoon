--!strict
-- Who has this pilot in their sights, as the server last said (WarningService): filled by SensorController and
-- read by it on every frame, a plain table.

local WarningState = {}

export type Warning = {
	source: Instance, -- the pilot who aims (Shared/Pilots)
	kind: "Lock" | "Scope", -- a guided lock, or a sniper weapon
	locked: boolean, -- all the way on; false while a lock is still going on
	since: number, -- os.clock()
}

WarningState.list = {} :: { [string]: Warning } -- by kind and source

return WarningState
