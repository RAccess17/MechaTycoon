--!strict
-- What a bot's hands do next (docs/pve-pvp.md, "Cerebro de los enemigos"): what it perceives goes in,
-- the same buttons and stick a player has come out. Aiming is not its business: BotService turns the
-- bot toward its rival, and the fairness rules decide how many shots land. Pure, with the dice
-- passed in; tested with Lune (tests/BotBrain.spec.luau).

local Bots = require("../Data/Bots")

local BotBrain = {}

-- Still: a dummy. Strafe: a dummy that walks from side to side. Shoot: stands and fires. Fight:
-- everything a player does.
export type Mode = "Still" | "Strafe" | "Shoot" | "Fight"
BotBrain.MODES = table.freeze({ "Still", "Strafe", "Shoot", "Fight" }) :: { Mode }

export type Memory = {
	side: number, -- -1 or 1: the way it strafes
	sideLeft: number, -- seconds until it turns the other way
	dashIn: number, -- seconds until it may dash
}

export type Sense = {
	clock: number, -- seconds since it stood up
	distance: number?, -- studs to its rival; nil with none
	visible: boolean,
	off: number, -- radians from its aim to the rival
	reacted: boolean, -- it has seen the rival for its reaction time
	tacticalReady: boolean,
	shoulderReady: boolean,
	shoulderLocks: boolean, -- its Shoulder part guides on a lock
	lock: number, -- 0 to 1
	incoming: boolean, -- a rival projectile is about to arrive
}

export type Hands = {
	moveX: number, -- right
	moveY: number, -- ahead
	run: boolean,
	dash: boolean,
	fire: boolean,
	tactical: boolean,
	shoulder: boolean,
}

function BotBrain.new(): Memory
	return { side = 1, sideLeft = 0, dashIn = Bots.FIGHT.dashMin }
end

local function still(): Hands
	return { moveX = 0, moveY = 0, run = false, dash = false, fire = false, tactical = false, shoulder = false }
end

-- One decision, `dt` seconds after the last. `roll` returns a number from 0 to 1. Changes `memory`.
function BotBrain.think(mode: Mode, memory: Memory, sense: Sense, dt: number, roll: () -> number): Hands
	local hands = still()
	if mode == "Still" then
		return hands
	end
	if mode == "Strafe" then
		-- Half a side first, so it goes to and fro around where it started.
		local turn = math.floor(sense.clock / Bots.STRAFE_TIME + 0.5)
		hands.moveX = if turn % 2 == 0 then 1 else -1
		return hands
	end
	local fight = Bots.FIGHT
	local distance = sense.distance
	local may = distance ~= nil and sense.visible and sense.reacted
	hands.fire = may and sense.off <= fight.aimed
	if mode == "Shoot" then
		return hands
	end

	memory.sideLeft -= dt
	memory.dashIn -= dt
	if memory.sideLeft <= 0 then
		memory.side = -memory.side
		memory.sideLeft = fight.turnMin + (fight.turnMax - fight.turnMin) * roll()
	end
	if distance == nil then
		return hands -- nobody to fight: waits
	end
	hands.moveX = memory.side
	hands.moveY = if not sense.visible or distance > fight.far then 1 elseif distance < fight.near then -1 else 0
	-- It runs only to close a long way: running takes its weapon down.
	hands.run = distance > fight.runFrom or not sense.visible
	if hands.run then
		hands.moveX = 0
		hands.fire = false
	end
	if memory.dashIn <= 0 and (sense.incoming or sense.visible) then
		hands.dash = true
		memory.dashIn = fight.dashMin + (fight.dashMax - fight.dashMin) * roll()
	end
	if may then
		hands.tactical = sense.tacticalReady and (sense.incoming or distance <= fight.repulse)
		hands.shoulder = sense.shoulderReady
			and not hands.tactical
			and (if sense.shoulderLocks then sense.lock >= 1 else sense.off <= fight.aimed)
	end
	return hands
end

-- The chance that an instant shot goes where it aims, after following the rival for `tracked` seconds.
function BotBrain.hitChance(tracked: number, rivalDashing: boolean): number
	local hit = Bots.HIT
	local chance = hit.from + (hit.to - hit.from) * math.clamp(tracked / hit.time, 0, 1)
	return if rivalDashing then chance * hit.dashing else chance
end

return BotBrain
