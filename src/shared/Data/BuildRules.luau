--!strict
-- Build limits shared by PvE and PvP (docs/mechas-y-partes.md, "Capacidad de Reactor y peso").

return table.freeze({
	REACTOR_CAPACITY = 100, -- hard limit: a build over it cannot deploy
	REQUIRED_SLOTS = table.freeze({ "Chassis", "Legs", "Weapon", "Tactical", "Shoulder" }),
	-- Slots the chassis catalog filters (mechas T1).
	CHASSIS_FILTERED_SLOTS = table.freeze({ "Tactical", "Shoulder" }),
})
