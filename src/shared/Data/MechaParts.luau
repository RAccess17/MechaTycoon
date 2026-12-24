--!strict
-- Part definitions (docs/mechas-y-partes.md, "Partes del MVP"). A build is saved as ids;
-- every number about a part lives here, never in the model.
-- Only parts whose model exists are listed: the loot drops blueprints from this table, so a listed
-- part is one the player can really fabricate and mount.

local Economy = require("./Economy")
local Locomotion = require("./Locomotion")

export type Slot = "Chassis" | "Weapon" | "Tactical" | "Shoulder" | "System"

export type Part = {
	slot: Slot,
	manufacturer: string?, -- nil where docs/mechas-y-partes.md does not name one yet
	displayName: string,
	trait: string, -- what it is good at, one short line for the Hangar
	rarity: Economy.Rarity,
	cr: number, -- Reactor Capacity cost
	weight: number,
	model: string, -- path under ReplicatedStorage/Assets
	-- Chassis only
	chassisClass: Locomotion.ChassisClass?,
	integrity: number?, -- shield and hull together
	shieldShare: number?, -- how much of it is shield (Data/Shield.SHARE without one)
	allowed: { [string]: { string } }?,
	-- Chassis only: what comes with it, one part it can carry per slot its catalog filters, so it can
	-- always deploy. Mounting a chassis puts these in place of what it cannot carry (Logic/Build).
	kit: { [string]: string }?,
	-- Default arms, models under Assets/MechaParts/Arms (cosmetic slot opens in Phase 2)
	arms: { right: string, left: string }?,
	legs: string?, -- its own legs, a model path like `model`
	-- How long its arms are, times the ones the weapon poses (Data/WeaponPoses) were made for. The
	-- poses, the weapon and what the arms carry are drawn at this size; no number of theirs changes.
	armScale: number?,
}

local MechaParts: { [string]: Part } = {
	chassis_medium_osric = {
		slot = "Chassis",
		manufacturer = "Osric",
		displayName = "Chasis Medio",
		trait = "Versátil, sostiene la línea",
		rarity = "Standard",
		cr = 46,
		weight = 35,
		model = "MechaParts/Chassis/chassis_medium_osric",
		legs = "MechaParts/Legs/legs_biped_osric",
		armScale = 0.918,
		chassisClass = "Medium",
		integrity = 4000,
		allowed = {
			Weapon = { "rifle_assault_kestrel", "launcher_rocket_shrike" },
			Tactical = { "tac_repulsor" },
			Shoulder = { "sh_microrockets", "sh_pulse_cannon" },
		},
		kit = { Weapon = "rifle_assault_kestrel", Tactical = "tac_repulsor", Shoulder = "sh_microrockets" },
		arms = { right = "arm_r_osric", left = "arm_l_osric" },
	},
	-- These two are for the development room for now: threat II, which drops them, has no missions yet.
	chassis_light_kestrel = {
		slot = "Chassis",
		manufacturer = "Kestrel",
		displayName = "Chasis Ligero",
		trait = "Flanquea, entra y sale",
		rarity = "Chassis",
		cr = 36,
		weight = 25,
		model = "MechaParts/Chassis/chassis_light_kestrel",
		legs = "MechaParts/Legs/legs_light_kestrel",
		armScale = 0.87,
		chassisClass = "Light",
		-- Half of it comes back between two charges: it fights in and out (RAccess17, 2026-12-23).
		integrity = 3000,
		shieldShare = 0.5,
		allowed = {
			Weapon = { "shotgun_double_kestrel" },
			Tactical = { "tac_cloak" },
			Shoulder = { "sh_microrockets" },
		},
		kit = { Weapon = "shotgun_double_kestrel", Tactical = "tac_cloak", Shoulder = "sh_microrockets" },
		arms = { right = "arm_r_kestrel", left = "arm_l_kestrel" },
	},
	chassis_heavy_vardek = {
		slot = "Chassis",
		manufacturer = "Vardek",
		displayName = "Chasis Pesado",
		trait = "Aguanta y niega zonas",
		rarity = "Chassis",
		cr = 52,
		weight = 55,
		model = "MechaParts/Chassis/chassis_heavy_vardek",
		legs = "MechaParts/Legs/legs_heavy_vardek",
		armScale = 1.07,
		chassisClass = "Heavy",
		-- Nearly all hull, which does not come back: 400 more than it had, for the shield it gave up
		-- (RAccess17, 2026-12-23).
		integrity = 5800,
		shieldShare = 0.18,
		allowed = {
			Weapon = { "minigun_heavy_vardek" },
			Tactical = { "tac_energy_shield" },
			Shoulder = { "sh_pulse_cannon", "sh_mortar" },
		},
		kit = { Weapon = "minigun_heavy_vardek", Tactical = "tac_energy_shield", Shoulder = "sh_pulse_cannon" },
		arms = { right = "arm_r_vardek", left = "arm_l_vardek" },
	},
	shotgun_double_kestrel = {
		slot = "Weapon",
		manufacturer = "Kestrel",
		displayName = "Escopeta de doble cañón",
		trait = "Dos tiros brutales de cerca",
		rarity = "Standard", -- comes with the Light
		cr = 16,
		weight = 16,
		model = "MechaParts/Weapon/shotgun_double_kestrel",
	},
	minigun_heavy_vardek = {
		slot = "Weapon",
		manufacturer = "Vardek",
		displayName = "Minigun",
		trait = "Fuego sostenido de cerca; tarda en girar",
		rarity = "Standard", -- comes with the Heavy
		cr = 14,
		weight = 18,
		model = "MechaParts/Weapon/minigun_heavy_vardek",
	},
	rifle_assault_kestrel = {
		slot = "Weapon",
		manufacturer = "Kestrel",
		displayName = "Rifle de Asalto",
		trait = "Daño constante a media distancia",
		rarity = "Standard",
		cr = 14,
		weight = 12,
		model = "MechaParts/Weapon/rifle_assault_kestrel",
	},
	launcher_rocket_shrike = {
		slot = "Weapon",
		displayName = "Lanzacohetes",
		trait = "Daño en área, recarga larga",
		rarity = "Special",
		cr = 20,
		weight = 22,
		model = "MechaParts/Weapon/launcher_rocket_shrike",
	},
	tac_repulsor = {
		slot = "Tactical",
		displayName = "Repulsor",
		trait = "Onda que empuja y desvía proyectiles",
		rarity = "Standard",
		cr = 10,
		weight = 8,
		model = "MechaParts/Tactical/tac_repulsor",
	},
	tac_cloak = {
		slot = "Tactical",
		manufacturer = "Kestrel",
		displayName = "Camuflaje óptico",
		trait = "Casi invisible de lejos; disparar lo rompe",
		rarity = "Standard", -- comes with the Light
		cr = 12,
		weight = 6,
		model = "MechaParts/Tactical/tac_cloak",
	},
	tac_energy_shield = {
		slot = "Tactical",
		manufacturer = "Vardek",
		displayName = "Escudo de Energía",
		trait = "Bloquea el frente mientras lo mantienes",
		rarity = "Standard", -- comes with the Heavy
		cr = 10,
		weight = 16,
		model = "MechaParts/Tactical/tac_energy_shield",
	},
	sh_microrockets = {
		slot = "Shoulder",
		displayName = "Microcohetes",
		trait = "Salva de seis cohetes que se dispersan en vuelo",
		rarity = "Standard",
		cr = 10,
		weight = 8,
		model = "MechaParts/Shoulder/sh_microrockets",
	},
	sh_pulse_cannon = {
		slot = "Shoulder",
		displayName = "Cañón de Pulso",
		trait = "Un disparo cargado de alto daño",
		rarity = "Special",
		cr = 14,
		weight = 14,
		model = "MechaParts/Shoulder/sh_pulse_cannon",
	},
	-- What each System does is in Data/Systems.
	sh_mortar = {
		slot = "Shoulder",
		manufacturer = "Vardek",
		displayName = "Mortero",
		trait = "Tiro curvo que deja termita ardiendo en el suelo",
		rarity = "Prototype",
		cr = 14,
		weight = 18,
		model = "MechaParts/Shoulder/sh_mortar",
	},
	sys_supercapacitors = {
		slot = "System",
		displayName = "Supercapacitores",
		trait = "Más escudo, pero tarda más en empezar a volver",
		rarity = "Standard",
		cr = 10,
		weight = 6,
		model = "MechaParts/System/sys_supercapacitors",
	},
	sys_turbo = {
		slot = "System",
		displayName = "Motor Turbo",
		trait = "Una carga de dash más, pero cada una tarda más en volver",
		rarity = "Special",
		cr = 14,
		weight = 7,
		model = "MechaParts/System/sys_turbo",
	},
	sys_cooling = {
		slot = "System",
		displayName = "Refrigeración",
		trait = "Táctico y Hombro vuelven antes, a cambio de escudo",
		rarity = "Special",
		cr = 12,
		weight = 6,
		model = "MechaParts/System/sys_cooling",
	},
}

-- Freeze each definition so no code can change a part at runtime.
for _, part in MechaParts do
	table.freeze(part)
end

return table.freeze(MechaParts)
