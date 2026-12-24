--!strict
-- The tutorial (RAccess17, 2026-12-22: inside the first mission, never taking control): which hint an
-- Operator on their first mission sees now. Each comes when it is of use and goes when they do it.
-- Pure functions, tested with Lune (tests/Tutorial.spec.luau). TutorialController watches the game.

local Tutorial = {}

export type Id = "pad" | "move" | "fire" | "dash" | "tactical" | "melee" | "shoulder" | "repair" | "craft"

export type State = {
	onFoot: boolean,
	paid: number, -- missions already paid
	craftable: boolean, -- has a blueprint, and the Credits, for a part not fabricated yet
	running: boolean, -- in a mission, standing
	moved: number, -- studs walked in it
	shots: number,
	dashes: number,
	tacticals: number,
	shoulders: number,
	melees: number,
	seen: boolean, -- an enemy in sight
	near: boolean, -- one close enough to push away
	hull: number, -- 0 to 1
	paused: boolean, -- between waves
	repairing: boolean,
}

type Step = { id: Id, when: (State) -> boolean, done: (State) -> boolean }

local WALK = 25 -- studs
local SHOTS = 6
local HURT = 0.75 -- of the hull

-- In the order they matter: the first that applies and is not done shows.
local STEPS: { Step } = {
	{
		id = "craft",
		when = function(state)
			return state.onFoot and state.paid == 1 and state.craftable
		end,
		done = function(state)
			return state.paid >= 1 and not state.craftable
		end,
	},
	{
		id = "pad",
		when = function(state)
			return state.onFoot and state.paid == 0
		end,
		done = function(state)
			return state.running
		end,
	},
	{
		id = "repair",
		when = function(state)
			return state.running and state.paused and state.hull < HURT
		end,
		done = function(state)
			return state.repairing
		end,
	},
	{
		id = "move",
		when = function(state)
			return state.running
		end,
		done = function(state)
			return state.moved >= WALK
		end,
	},
	{
		id = "fire",
		when = function(state)
			return state.running and state.seen
		end,
		done = function(state)
			return state.shots >= SHOTS
		end,
	},
	{
		id = "tactical",
		when = function(state)
			return state.running and state.near
		end,
		done = function(state)
			return state.tacticals > 0
		end,
	},
	-- Right after the Tactical, which comes first while something is this close.
	{
		id = "melee",
		when = function(state)
			return state.running and state.near
		end,
		done = function(state)
			return state.melees > 0
		end,
	},
	{
		id = "dash",
		when = function(state)
			return state.running and state.shots >= SHOTS
		end,
		done = function(state)
			return state.dashes > 0
		end,
	},
	{
		id = "shoulder",
		when = function(state)
			return state.running and state.seen and state.dashes > 0
		end,
		done = function(state)
			return state.shoulders > 0
		end,
	},
}

-- Marks in `finished` what `state` shows as done, and returns the hint to show, or nil.
function Tutorial.step(state: State, finished: { [string]: boolean }): Id?
	if state.paid > 1 then
		return nil
	end
	local show: Id? = nil
	for _, step in STEPS do
		-- Only what came in this mission counts: before it, everything is at zero.
		if not finished[step.id] and step.done(state) and (state.running or state.onFoot) then
			finished[step.id] = true
		end
		if show == nil and not finished[step.id] and step.when(state) then
			show = step.id
		end
	end
	-- The mission's hints are for the first one only.
	if state.running and state.paid > 0 then
		return nil
	end
	return show
end

return Tutorial
