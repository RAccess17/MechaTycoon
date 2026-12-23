--!strict
-- What an enemy wants to do next (docs/pve-pvp.md, "Cerebro de los enemigos"): a brain takes what
-- the enemy perceives and returns one action. Phase 1 brains are utility AI: every action gets a
-- score and the highest wins. The fairness rules (Logic/Fairness) are not the brain's business:
-- it only says it wants to attack; EnemyService decides whether it may. A trained network can
-- replace a brain later with the same inputs and outputs.
-- Pure functions, tested with Lune (tests/EnemyBrain.spec.luau).

local EnemyBrain = {}

export type DroneAction = "Fire" | "Approach" | "Circle" | "Relay"

export type DroneSense = {
	targetDistance: number?, -- studs to the nearest Frame it sees, nil if none
	ready: boolean, -- may attack now: its reaction time is up and it is not between shots
	hasTurn: boolean, -- holds one of its target's attack turns
	range: number, -- it shoots from this close
	orbit: number,
	relayBias: number, -- 0 to 1: how much this drone prefers the Relay when it cannot attack
}

-- The swarm drone: shoot at a Frame when allowed; otherwise close in, circle it, or go for the
-- Relay instead.
function EnemyBrain.drone(sense: DroneSense): DroneAction
	local distance = sense.targetDistance
	local scores: { [DroneAction]: number } = {
		Relay = 0.3 + 0.5 * sense.relayBias,
	}
	if distance then
		if sense.hasTurn and sense.ready and distance <= sense.range then
			scores.Fire = 1
		end
		scores.Approach = if distance > sense.orbit * 1.2 then 0.6 else 0
		scores.Circle = 0.5
	else
		scores.Relay = 0.9
	end
	local best: DroneAction, bestScore = "Relay", -math.huge
	for action, score in scores do
		if score > bestScore or (score == bestScore and action < best) then
			best, bestScore = action, score
		end
	end
	return best
end

export type TurretAction = "Frame" | "Relay" | "Wait"

export type TurretSense = {
	frame: boolean, -- sees a Frame in range
	ready: boolean, -- its reaction time to that Frame is up
	hasTurn: boolean, -- may take one of that player's attack turns
	relay: boolean, -- sees the Relay in range
	relayBias: number, -- 0 to 1: how much this turret prefers the Relay
}

-- The turret: shoots at a Frame when allowed, at the Relay otherwise or when it prefers it.
function EnemyBrain.turret(sense: TurretSense): TurretAction
	local frame = if sense.frame and sense.ready and sense.hasTurn then 0.7 else 0
	local relay = if sense.relay then 0.3 + 0.5 * sense.relayBias else 0
	if frame <= 0 and relay <= 0 then
		return "Wait"
	end
	return if frame >= relay then "Frame" else "Relay"
end

return EnemyBrain
