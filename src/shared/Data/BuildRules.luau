--!strict
-- Build limits shared by PvE and PvP (docs/mechas-y-partes.md, "Capacidad de Reactor y peso").

return table.freeze({
	REACTOR_CAPACITY = 100, -- hard limit: a build over it cannot deploy
	REQUIRED_SLOTS = table.freeze({ "Chassis", "Weapon", "Tactical", "Shoulder" }),
	OPTIONAL_SLOTS = table.freeze({ "System" }), -- may stay empty
	-- Slots the chassis catalog filters (mechas T1).
	CHASSIS_FILTERED_SLOTS = table.freeze({ "Weapon", "Tactical", "Shoulder" }),
})
