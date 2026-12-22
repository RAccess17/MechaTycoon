--!strict
-- Mission Modules (docs/pve-pvp.md, "Módulos de misión"): bonuses that last one PvE mission, chosen 1
-- of 3 every two waves. Never saved, bought or seen in PvP. The last four were added by RAccess17 on
-- 2026-12-22; the two for heat weapons wait for the first of those. Starting values for playtests.

export type Module = {
	read name: string, -- as the player reads it
	read effect: string,
	-- What one of them does; Logic/Modules adds up several.
	read hull: number?, -- added to 1: times the Integrity
	read tactical: number?, -- times the Tactical's recharge
	read dashCharges: number?, -- added
	read salvo: number?, -- projectiles added to the Shoulder's
	read killRepair: number?, -- share of the hull each kill gives back
	read relay: number?, -- times the damage the Relay takes, for the whole squad
	read magazine: number?, -- added to 1: times the magazine
	read reload: number?, -- times the reload
	read shieldSooner: number?, -- seconds less without damage before the shield regenerates
	read weakSpot: number?, -- added to 1: times the damage on a weak spot
}

local Modules = {}

Modules.MAX = 5 -- in one mission
Modules.OPTIONS = 3
Modules.EVERY = 2 -- waves
Modules.TIME = 18 -- seconds to choose before one is taken at random

Modules.LIST = table.freeze({
	armor = table.freeze({ name = "Blindaje reforzado", effect = "+15 % de Integridad", hull = 0.15 }),
	tactical = table.freeze({ name = "Recarga táctica", effect = "−20 % de recarga del Táctico", tactical = 0.8 }),
	dash = table.freeze({ name = "Carga extra", effect = "+1 carga de dash", dashCharges = 1 }),
	salvo = table.freeze({ name = "Salva extendida", effect = "+2 proyectiles por salva del Hombro", salvo = 2 }),
	recovery = table.freeze({
		name = "Recuperación",
		effect = "Cada derribo repara 5 % del blindaje",
		killRepair = 0.05,
	}),
	relay = table.freeze({ name = "Escudo del Relé", effect = "El Relé recibe 30 % menos de daño", relay = 0.7 }),
	magazine = table.freeze({ name = "Cargador ampliado", effect = "+25 % de munición por cargador", magazine = 0.25 }),
	reload = table.freeze({ name = "Recarga rápida", effect = "−20 % de tiempo de recarga", reload = 0.8 }),
	response = table.freeze({ name = "Escudo de respuesta", effect = "El escudo vuelve 2 s antes", shieldSooner = 2 }),
	weakspot = table.freeze({ name = "Punto débil", effect = "+20 % de daño en puntos débiles", weakSpot = 0.2 }),
}) :: { [string]: Module }

return table.freeze(Modules)
