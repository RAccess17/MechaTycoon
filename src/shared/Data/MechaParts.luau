--!strict
-- Part definitions (docs/mechas-y-partes.md, "Partes del MVP"). A build is saved as ids;
-- every number about a part lives here, never in the model.
-- Phase 0 only defines the starter build; the other 10 MVP parts arrive in Phase 1.

local Locomotion = require("./Locomotion")

export type Slot = "Chassis" | "Legs" | "Weapon" | "Tactical" | "Shoulder"

export type Part = {
	slot: Slot,
	manufacturer: string?, -- nil where docs/mechas-y-partes.md does not name one yet
	displayName: string,
	cr: number, -- Reactor Capacity cost
	weight: number,
	model: string, -- path under ReplicatedStorage/Assets
	-- Chassis only
	chassisClass: Locomotion.ChassisClass?,
	integrity: number?,
	allowed: { [string]: { string } }?,
	-- Default arms, models under Assets/MechaParts/Arms (cosmetic slot opens in Phase 2)
	arms: { right: string, left: string }?,
	-- Legs only
	legsType: Locomotion.LegsType?,
}

local MechaParts: { [string]: Part } = {
	chassis_medium_osric = {
		slot = "Chassis",
		manufacturer = "Osric",
		displayName = "Chasis Medio",
		cr = 32,
		weight = 35,
		model = "MechaParts/Chassis/chassis_medium_osric",
		chassisClass = "Medium",
		integrity = 4000,
		allowed = {
			Tactical = { "tac_repulsor" },
			Shoulder = { "sh_microrockets" },
		},
		arms = { right = "arm_r_osric", left = "arm_l_osric" },
	},
	legs_biped_osric = {
		slot = "Legs",
		manufacturer = "Osric",
		displayName = "Piernas Bípedas",
		cr = 22,
		weight = 18,
		model = "MechaParts/Legs/legs_biped_osric",
		legsType = "Biped",
	},
	rifle_assault_kestrel = {
		slot = "Weapon",
		manufacturer = "Kestrel",
		displayName = "Rifle de Asalto",
		cr = 14,
		weight = 12,
		model = "MechaParts/Weapon/rifle_assault_kestrel",
	},
	launcher_rocket_shrike = {
		slot = "Weapon",
		displayName = "Lanzacohetes",
		cr = 20,
		weight = 22,
		model = "MechaParts/Weapon/launcher_rocket_shrike",
	},
	tac_repulsor = {
		slot = "Tactical",
		displayName = "Repulsor",
		cr = 10,
		weight = 8,
		model = "MechaParts/Tactical/tac_repulsor",
	},
	sh_microrockets = {
		slot = "Shoulder",
		displayName = "Microcohetes",
		cr = 10,
		weight = 8,
		model = "MechaParts/Shoulder/sh_microrockets",
	},
}

-- Freeze each definition so no code can change a part at runtime.
for _, part in MechaParts do
	table.freeze(part)
end

return table.freeze(MechaParts)
