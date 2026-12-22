--!strict
-- What a bot's hands do next (docs/pve-pvp.md, "Cerebro de los enemigos"): what it perceives goes in,
-- the same buttons and stick a player has come out. Aiming is not its business: BotService turns the
-- bot toward its rival, and the fairness rules decide how many shots land. Pure, with the dice
-- passed in; tested with Lune (tests/BotBrain.spec.luau).

local Bots = require("../Data/Bots")

local BotBrain = {}

-- Still: a dummy. Strafe: a dummy that walks from side to side. Shoot: stands and fires. Fight:
-- everything a player does. Guard: stands and uses its Tactical whenever it is ready.
export type Mode = "Still" | "Strafe" | "Shoot" | "Guard" | "Fight"
BotBrain.MODES = table.freeze({ "Still", "Strafe", "Shoot", "Guard", "Fight" }) :: { Mode }

export type Memory = {
	side: number, -- -1 or 1: the way it strafes
	sideLeft: number, -- seconds until it turns the other way
	dashIn: number, -- seconds until it may dash
	guardLeft: number, -- seconds it still wants its energy shield up
}

export type Sense = {
	clock: number, -- seconds since it stood up
	distance: number?, -- studs to its rival; nil with none
	visible: boolean,
	close: boolean, -- its weapon only works up close
	off: number, -- radians from its aim to the rival
	reacted: boolean, -- it has seen the rival for its reaction time
	tacticalReady: boolean,
	guard: boolean, -- its Tactical is an energy shield, held up
	guarding: boolean, -- and it is up now
	cloak: boolean, -- its Tactical is a camouflage
	cloaked: boolean, -- and it is on, or coming on
	shoulderReady: boolean,
	shoulderLocks: boolean, -- its Shoulder part guides on a lock
	lock: number, -- 0 to 1
	incoming: boolean, -- a rival projectile is about to arrive
	object: boolean?, -- its rival is no Frame but a thing to destroy (the Relay): only its weapon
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
	return { side = 1, sideLeft = 0, dashIn = Bots.FIGHT.dashMin, guardLeft = 0 }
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
	if mode == "Guard" then
		hands.tactical = sense.guarding or sense.tacticalReady
		return hands
	end
	local fight = Bots.FIGHT
	local distance = sense.distance
	local near = if sense.close then fight.closeNear else fight.near
	local far = if sense.close then fight.closeFar else fight.far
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
	hands.moveY = if not sense.visible or distance > far then 1 elseif distance < near then -1 else 0
	-- It runs only to close a long way: running takes its weapon down.
	hands.run = distance > fight.runFrom or not sense.visible
	if hands.run then
		hands.moveX = 0
		hands.fire = false
	end
	if sense.cloaked then
		-- It goes around its rival, running, and shoots only once seen again.
		hands.moveX, hands.run, hands.fire = memory.side, true, false
		return hands
	end
	if memory.dashIn <= 0 and (sense.incoming or sense.visible) then
		hands.dash = true
		memory.dashIn = fight.dashMin + (fight.dashMax - fight.dashMin) * roll()
	end
	if sense.guard then
		memory.guardLeft = if sense.incoming then fight.guard else math.max(0, memory.guardLeft - dt)
		hands.tactical = memory.guardLeft > 0 and (sense.guarding or sense.tacticalReady)
		if hands.tactical then
			hands.fire, hands.run = false, false
			return hands
		end
	end
	if may and not sense.object then
		hands.tactical = not sense.guard
			and sense.tacticalReady
			and (sense.incoming or (if sense.cloak then distance >= fight.near / 2 else distance <= fight.repulse))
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
