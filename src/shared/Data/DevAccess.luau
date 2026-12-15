--!strict
-- Who may use the development commands, and where (docs/fases.md, Phase 0 exit criteria).
-- Decided by RAccess17 on 2026-12-14: the commands only exist on a test place listed here, or
-- in Studio, so the live game never even creates them; on a test place only the listed
-- accounts may run them.

export type Access = {
	testPlaces: { number }, -- PlaceIds of published test places (never the live place)
	users: { number }, -- UserIds allowed to run the commands on a test place
}

local DevAccess: Access = {
	testPlaces = {
		84364777844013, -- "TEST HP", its own experience (universe 10788061882)
	},
	users = {
		68976140, -- RAccess17
	},
}

return table.freeze(DevAccess)
