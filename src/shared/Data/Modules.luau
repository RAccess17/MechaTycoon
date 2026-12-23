--!strict
-- Mission Modules (docs/pve-pvp.md, "Módulos de misión"): bonuses that last one PvE mission, chosen 1
-- of 3. Never saved, bought or seen in PvP. The two for heat weapons wait for the first of those. The last
-- eight (RAccess17, 2026-12-23) change how a Frame plays and feed one another: broken builds are the
-- point, and the higher threats, which give more Modules, answer for them. Starting values for playtests.

export type Module = {
	read code: string, -- one letter, its own: how it travels on the Frame (Logic/Modules)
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
	-- The eight below: how many of it are on. What each does is in the tables after LIST.
	read chain: number?,
	read warhead: number?,
	read service: number?,
	read feed: number?,
	read pressure: number?,
	read ram: number?,
	read inertia: number?,
	read discharge: number?,
}

local Modules = {}

Modules.MAX = 10 -- in one mission, at the threats that give the most
Modules.OPTIONS = 3
-- By threat, the waves after which one is offered, besides the one on dropping in: 5, 7, 10 and 10 in all.
Modules.WAVES = table.freeze({
	table.freeze({ 2, 4, 6, 8 }),
	table.freeze({ 1, 2, 4, 5, 7, 8 }),
	table.freeze({ 1, 2, 3, 4, 5, 6, 7, 8, 9 }),
	table.freeze({ 1, 2, 3, 4, 5, 6, 7, 8, 9 }),
}) :: { { number } }
Modules.TIME = 18 -- seconds to choose before one is taken at random

Modules.LIST = table.freeze({
	armor = table.freeze({ code = "a", name = "Blindaje reforzado", effect = "+15 % de Integridad", hull = 0.15 }),
	tactical = table.freeze({
		code = "t",
		name = "Recarga táctica",
		effect = "−20 % de recarga del Táctico",
		tactical = 0.8,
	}),
	dash = table.freeze({ code = "d", name = "Carga extra", effect = "+1 carga de dash", dashCharges = 1 }),
	salvo = table.freeze({
		code = "s",
		name = "Salva extendida",
		effect = "+2 proyectiles por salva del Hombro",
		salvo = 2,
	}),
	recovery = table.freeze({
		code = "r",
		name = "Recuperación",
		effect = "Cada derribo repara 5 % del blindaje",
		killRepair = 0.05,
	}),
	relay = table.freeze({
		code = "l",
		name = "Escudo del Relé",
		effect = "El Relé recibe 30 % menos de daño",
		relay = 0.7,
	}),
	magazine = table.freeze({
		code = "m",
		name = "Cargador ampliado",
		effect = "+25 % de munición por cargador",
		magazine = 0.25,
	}),
	reload = table.freeze({
		code = "o",
		name = "Recarga rápida",
		effect = "−20 % de tiempo de recarga",
		reload = 0.8,
	}),
	response = table.freeze({
		code = "p",
		name = "Escudo de respuesta",
		effect = "El escudo vuelve 2 s antes",
		shieldSooner = 2,
	}),
	weakspot = table.freeze({
		code = "w",
		name = "Punto débil",
		effect = "+20 % de daño en puntos débiles",
		weakSpot = 0.2,
	}),
	chain = table.freeze({ code = "c", name = "Reacción en cadena", effect = "Lo que derribas explota", chain = 1 }),
	warhead = table.freeze({
		code = "h",
		name = "Ojiva múltiple",
		effect = "El Hombro suelta 3 cargas al impactar",
		warhead = 1,
	}),
	service = table.freeze({
		code = "v",
		name = "Ciclo de servicio",
		effect = "Cada derribo: −2 s de recarga del Hombro",
		service = 1,
	}),
	feed = table.freeze({
		code = "f",
		name = "Alimentación directa",
		effect = "Cada derribo: +30 % del cargador",
		feed = 1,
	}),
	pressure = table.freeze({
		code = "x",
		name = "Sobrepresión",
		effect = "+3 % de daño por acierto, hasta 60 %",
		pressure = 1,
	}),
	ram = table.freeze({
		code = "b",
		name = "Embestida térmica",
		effect = "El dash quema lo que tiene cerca",
		ram = 1,
	}),
	inertia = table.freeze({ code = "i", name = "Inercia", effect = "Tras un dash: +40 % de daño, 2 s", inertia = 1 }),
	discharge = table.freeze({
		code = "g",
		name = "Descarga",
		effect = "Al romperse tu escudo, onda de choque",
		discharge = 1,
	}),
}) :: { [string]: Module }

-- What one of each does. Several add up their damage, seconds or share.
Modules.CHAIN = table.freeze({ damage = 200, radius = 25, edge = 0.6 })
Modules.WARHEAD = table.freeze({ count = 3, share = 0.3, spread = 9, radius = 10, edge = 0.5, delay = 0.2 })
Modules.SERVICE = 2 -- seconds off the Shoulder's recharge for each kill
Modules.FEED = 0.3 -- of the magazine for each kill
Modules.PRESSURE = table.freeze({ step = 0.03, most = 0.6, keep = 1.5 }) -- lost `keep` seconds without a hit
Modules.RAM = table.freeze({ damage = 300, radius = 24 }) -- a dash and this reach a drone that keeps its distance
Modules.INERTIA = table.freeze({ share = 0.4, time = 2 }) -- seconds from the start of the dash
Modules.DISCHARGE = table.freeze({ damage = 250, radius = 45, push = 25, pushTime = 0.4 })

return table.freeze(Modules)
