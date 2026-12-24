--!strict
-- What a bot's hands do next (docs/pve-pvp.md, "Cerebro de los enemigos"): what it perceives goes in,
-- the same buttons and stick a player has come out. Aiming is not its business: BotService turns the
-- bot toward its rival, and the fairness rules decide how many shots land. Pure, with the dice
-- passed in; tested with Lune (tests/BotBrain.spec.luau).

local Bots = require("../Data/Bots")

local BotBrain = {}

-- Still: a dummy. Strafe: a dummy that walks from side to side. Shoot: stands and fires. Fight:
-- everything a player does. Brawl: goes up to its rival and strikes, over and over, to practice against.
-- Guard: stands and uses its Tactical whenever it is ready.
export type Mode = "Still" | "Strafe" | "Shoot" | "Guard" | "Brawl" | "Fight"
BotBrain.MODES = table.freeze({ "Still", "Strafe", "Shoot", "Guard", "Brawl", "Fight" }) :: { Mode }

export type Memory = {
	side: number, -- -1 or 1: the way it strafes
	sideLeft: number, -- seconds until it turns the other way
	dashIn: number, -- seconds until it may dash
	guardLeft: number, -- seconds it still wants its energy shield up
	burst: number, -- seconds of fire left before a rest
	rest: number, -- seconds of rest left
	shoulderIn: number, -- seconds until it may use its Shoulder
	blowIn: number, -- seconds until it may strike with its fist
	coming: boolean, -- a projectile was coming a moment ago
	noticed: boolean, -- and it does something about that one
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
	melee: boolean,
}

function BotBrain.new(): Memory
	return {
		side = 1,
		sideLeft = 0,
		dashIn = Bots.FIGHT.dashMin,
		guardLeft = 0,
		burst = 0,
		rest = 0,
		shoulderIn = Bots.FIGHT.shoulderFirst,
		blowIn = Bots.FIGHT.blowFirst,
		coming = false,
		noticed = false,
	}
end

function BotBrain.skill(level: number?): Bots.Skill
	return Bots.SKILL[math.clamp(level or 1, 1, #Bots.SKILL)]
end

local function still(): Hands
	return {
		moveX = 0,
		moveY = 0,
		run = false,
		dash = false,
		fire = false,
		tactical = false,
		shoulder = false,
		melee = false,
	}
end

-- Whether it holds its fire now: it shoots in bursts, so its rival has moments to answer.
local function resting(memory: Memory, skill: Bots.Skill, wants: boolean, dt: number): boolean
	if memory.rest > 0 then
		memory.rest -= dt
		if memory.rest <= 0 then
			memory.burst = skill.burst
		end
		return true
	end
	if wants then
		if memory.burst <= 0 then
			memory.burst = skill.burst
		end
		memory.burst -= dt
		if memory.burst <= 0 then
			memory.rest = skill.rest
		end
	end
	return false
end

-- Whether it throws a blow now, and when it may again.
local function strikes(memory: Memory, sense: Sense, skill: Bots.Skill, roll: () -> number): boolean
	local fight, distance = Bots.FIGHT, sense.distance
	if memory.blowIn > 0 or distance == nil or distance > fight.blowReach or sense.off > fight.blowAimed then
		return false
	end
	memory.blowIn = skill.blow * (1 + fight.blowVary * (2 * roll() - 1))
	return true
end

-- One decision, `dt` seconds after the last. `roll` returns a number from 0 to 1. `level`: how good a pilot
-- it is (Data/Bots.SKILL). Changes `memory`.
function BotBrain.think(mode: Mode, memory: Memory, sense: Sense, dt: number, roll: () -> number, level: number?): Hands
	local skill = BotBrain.skill(level)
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
	memory.blowIn -= dt
	if mode == "Brawl" then
		hands.fire = false
		if distance then
			hands.moveY = if distance > fight.closeNear + 5 then 1 else 0
			hands.melee = may and strikes(memory, sense, BotBrain.skill(#Bots.SKILL), roll)
		end
		return hands
	end

	memory.sideLeft -= dt
	memory.dashIn -= dt
	memory.shoulderIn -= dt
	-- One roll for each projectile: it sees that one coming or it does not.
	if sense.incoming and not memory.coming then
		memory.noticed = roll() < skill.notices
	end
	memory.coming = sense.incoming
	local incoming = sense.incoming and memory.noticed
	if resting(memory, skill, hands.fire, dt) then
		hands.fire = false
	end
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
	if memory.dashIn <= 0 and (incoming or sense.visible) then
		hands.dash = true
		memory.dashIn = (fight.dashMin + (fight.dashMax - fight.dashMin) * roll()) * skill.calm
	end
	if sense.guard then
		memory.guardLeft = if incoming then fight.guard else math.max(0, memory.guardLeft - dt)
		hands.tactical = memory.guardLeft > 0 and (sense.guarding or sense.tacticalReady)
		if hands.tactical then
			hands.fire, hands.run = false, false
			return hands
		end
	end
	if may and not sense.object then
		hands.tactical = not sense.guard
			and sense.tacticalReady
			and (incoming or (if sense.cloak then distance >= fight.near / 2 else distance <= fight.repulse))
		hands.shoulder = sense.shoulderReady
			and memory.shoulderIn <= 0
			and not hands.tactical
			and (if sense.shoulderLocks then sense.lock >= 1 else sense.off <= fight.aimed)
		-- One thing at a time: a blow drops whatever the arms were at.
		hands.melee = not (hands.tactical or hands.shoulder) and strikes(memory, sense, skill, roll)
		if hands.shoulder then
			memory.shoulderIn = (fight.shoulderMin + (fight.shoulderMax - fight.shoulderMin) * roll()) * skill.calm
		end
	end
	return hands
end

-- The chance that an instant shot goes where it aims, after following the rival for `tracked` seconds.
function BotBrain.hitChance(tracked: number, rivalDashing: boolean, level: number?): number
	local hit, skill = Bots.HIT, BotBrain.skill(level)
	local chance = skill.from + (skill.to - skill.from) * math.clamp(tracked / hit.time, 0, 1)
	return if rivalDashing then chance * hit.dashing else chance
end

-- Radians a shot that misses leaves aside of a rival `distance` studs away, from a weapon with a cone of
-- `spread` degrees: past its body, so a miss is one from any distance.
function BotBrain.missAngle(distance: number, spread: number, roll: number): number
	local hit = Bots.HIT
	local body = math.atan(hit.width / math.max(distance, 1))
	return body + math.rad(spread + hit.miss.min + (hit.miss.max - hit.miss.min) * roll)
end

return BotBrain
