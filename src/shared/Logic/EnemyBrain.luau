--!strict
-- What an enemy wants to do next (docs/pve-pvp.md, "Cerebro de los enemigos"): a brain takes what
-- the enemy perceives and returns one action. Phase 1 brains are utility AI: every action gets a
-- score and the highest wins. The fairness rules (Logic/Fairness) are not the brain's business:
-- it only says it wants to attack; EnemyService decides whether it may. A trained network can
-- replace a brain later with the same inputs and outputs.
-- Pure functions, tested with Lune (tests/EnemyBrain.spec.luau).

local EnemyBrain = {}

export type DroneAction = "Dive" | "Approach" | "Circle" | "Relay"

export type DroneSense = {
	targetDistance: number?, -- studs to the nearest Frame it sees, nil if none
	ready: boolean, -- may attack now: its reaction time is up and it is not recovering
	hasTurn: boolean, -- holds one of its target's attack turns
	diveRange: number,
	orbit: number,
	relayBias: number, -- 0 to 1: how much this drone prefers the Relay when it cannot attack
}

-- The swarm drone: dive at a Frame when allowed; otherwise close in, circle it, or go for the
-- Relay instead.
function EnemyBrain.drone(sense: DroneSense): DroneAction
	local distance = sense.targetDistance
	local scores: { [DroneAction]: number } = {
		Relay = 0.3 + 0.5 * sense.relayBias,
	}
	if distance then
		if sense.hasTurn and sense.ready and distance <= sense.diveRange then
			scores.Dive = 1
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

return EnemyBrain
