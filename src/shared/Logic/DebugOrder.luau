--!strict
-- How the debug area's orders read (DebugService): "/debug dron 4 60 ataca" and the rest of HELP. The words
-- may come in any order; numbers are read by their place. Pure functions, tested with Lune
-- (tests/DebugOrder.spec.luau).

local DebugOrder = {}

export type Verb =
	"Enter"
	| "Help"
	| "Bot"
	| "Mode"
	| "Drone"
	| "Turret"
	| "Clear"
	| "Equip"
	| "Go"
	| "Hull"
	| "Invulnerable"
	| "Recharge"
	| "Return"
	| "Measure"
	| "Report"
export type Manner = "Idle" | "Patrol" | "Attack"
export type What = "All" | "Bots" | "Enemies" | "Self"

export type Order = {
	verb: Verb,
	numbers: { number },
	on: boolean,
	chassis: string?, -- part ids
	parts: { [string]: string }, -- by slot
	mode: string?, -- Logic/BotBrain's
	manner: Manner?,
	what: What,
}

DebugOrder.HELP = table.freeze({
	"bot [ligero|medio|pesado] [cuántos] [distancia] [modo]",
	"modo quieto|lado|dispara|guardia|golpea|combate",
	"dron o torreta [cuántos] [distancia] [quieto|ronda|ataca]",
	"limpiar [bots|enemigos] · reponer si|no",
	"equipo ligero|medio|pesado [arma] [hombro]",
	"ir X Z · vida PORCENTAJE · invulnerable si|no [bots] · recargas si|no",
	"medir · cuenta",
})

local VERBS: { [string]: Verb } = {
	entrar = "Enter",
	ayuda = "Help",
	bot = "Bot",
	bots = "Bot",
	modo = "Mode",
	dron = "Drone",
	drones = "Drone",
	torreta = "Turret",
	torretas = "Turret",
	limpiar = "Clear",
	equipo = "Equip",
	ir = "Go",
	vida = "Hull",
	invulnerable = "Invulnerable",
	recargas = "Recharge",
	reponer = "Return",
	medir = "Measure",
	cuenta = "Report",
}

local CHASSIS: { [string]: string } = {
	ligero = "chassis_light_kestrel",
	medio = "chassis_medium_osric",
	pesado = "chassis_heavy_vardek",
}

local PARTS: { [string]: { slot: string, id: string } } = {
	rifle = { slot = "Weapon", id = "rifle_assault_kestrel" },
	escopeta = { slot = "Weapon", id = "shotgun_double_kestrel" },
	minigun = { slot = "Weapon", id = "minigun_heavy_vardek" },
	lanzacohetes = { slot = "Weapon", id = "launcher_rocket_shrike" },
	micro = { slot = "Shoulder", id = "sh_microrockets" },
	pulso = { slot = "Shoulder", id = "sh_pulse_cannon" },
	mortero = { slot = "Shoulder", id = "sh_mortar" },
}

local MODES: { [string]: string } = {
	quieto = "Still",
	lado = "Strafe",
	dispara = "Shoot",
	guardia = "Guard",
	golpea = "Brawl",
	combate = "Fight",
}

local MANNERS: { [string]: Manner } = { quieto = "Idle", ronda = "Patrol", ataca = "Attack" }
local WHAT: { [string]: What } = { bots = "Bots", enemigos = "Enemies", drones = "Enemies", todo = "All" }
local ANSWERS: { [string]: boolean } = { si = true, ["sí"] = true, no = false }

-- The verbs that make no sense without a number, or a word of theirs.
local NEEDS: { [string]: number } = { Go = 2, Hull = 1 }

-- Reads an order, with or without the command before it. Returns it, or nil and what is wrong with it.
function DebugOrder.parse(text: string): (Order?, string?)
	local words: { string } = {}
	for word in string.gmatch(string.lower(text), "%S+") do
		if string.sub(word, 1, 1) ~= "/" then
			table.insert(words, word)
		end
	end
	local order: Order = {
		verb = "Enter",
		numbers = {},
		on = true,
		chassis = nil,
		parts = {},
		mode = nil,
		manner = nil,
		what = "All",
	}
	local first = table.remove(words, 1)
	if first == nil then
		return order, nil
	end
	local verb = VERBS[first]
	if verb == nil then
		return nil, `NO CONOZCO "{first}" · PRUEBA /debug ayuda`
	end
	order.verb = verb
	for _, word in words do
		local value = tonumber(word)
		if value and value == value and math.abs(value) ~= math.huge then
			table.insert(order.numbers, value)
		elseif CHASSIS[word] then
			order.chassis = CHASSIS[word]
		elseif PARTS[word] then
			order.parts[PARTS[word].slot] = PARTS[word].id
		elseif ANSWERS[word] ~= nil then
			order.on = ANSWERS[word]
		elseif (verb == "Drone" or verb == "Turret") and MANNERS[word] then
			order.manner = MANNERS[word]
		elseif (verb == "Bot" or verb == "Mode") and MODES[word] then
			order.mode = MODES[word]
		elseif WHAT[word] then
			order.what = WHAT[word]
		else
			return nil, `NO ENTIENDO "{word}" · PRUEBA /debug ayuda`
		end
	end
	if #order.numbers < (NEEDS[verb] or 0) then
		return nil, `FALTAN NÚMEROS EN "{first}"`
	elseif verb == "Mode" and order.mode == nil then
		return nil, "FALTA EL MODO: QUIETO, LADO, DISPARA, GUARDIA, GOLPEA O COMBATE"
	elseif verb == "Equip" and order.chassis == nil and next(order.parts) == nil then
		return nil, "FALTA QUÉ EQUIPAR"
	end
	return order, nil
end

-- Where `index` of `count` stands across a line, in shares of the gap between two, 0 in the middle.
function DebugOrder.across(index: number, count: number): number
	return index - (count + 1) / 2
end

return table.freeze(DebugOrder)
