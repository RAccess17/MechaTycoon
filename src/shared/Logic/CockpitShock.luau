--!strict
-- How hard the cockpit takes a blow (docs/direccion-arte.md, "Cabina en primera persona"; RAccess17,
-- 2026-12-23: it answers to a lot of damage at once, not to small hits). What the Frame loses within a
-- moment adds up, so a salvo or a shotgun counts as the one blow it is, and only a big enough share of
-- the whole Frame shakes it. Pure functions, tested with Lune (tests/CockpitShock.spec.luau).

local GameFeel = require("../Data/GameFeel")

local CockpitShock = {}

export type State = {
	losses: { { at: number, share: number } },
	level: number, -- of the last blow, 0 to 1
	at: number, -- when it struck
}

function CockpitShock.new(): State
	return { losses = {}, level = 0, at = -math.huge }
end

-- How strong losing `share` of the whole Frame at once is: nothing under SHOCK_FROM, or less for a `shotgun`,
-- SHOCK_LEAST right there and 1 from FULL on.
function CockpitShock.strength(share: number, shotgun: boolean?): number
	local from, full = if shotgun then GameFeel.SHOCK_FROM_SHOTGUN else GameFeel.SHOCK_FROM, GameFeel.SHOCK_FULL
	if share < from then
		return 0
	end
	local t = math.min((share - from) / (full - from), 1)
	return GameFeel.SHOCK_LEAST + (1 - GameFeel.SHOCK_LEAST) * t
end

-- What is left of the last blow, 0 to 1.
function CockpitShock.level(state: State, now: number): number
	local left = 1 - math.clamp((now - state.at) / GameFeel.SHOCK_TIME, 0, 1)
	return state.level * left * left
end

-- The Frame lost `share` of its shield and hull together. Returns the blow's strength if it is a new one,
-- or a stronger one than what is left of the last.
function CockpitShock.hurt(state: State, share: number, now: number, shotgun: boolean?): number?
	local kept: { { at: number, share: number } } = { { at = now, share = share } }
	local total = share
	for _, loss in state.losses do
		if now - loss.at <= GameFeel.SHOCK_WINDOW then
			table.insert(kept, loss)
			total += loss.share
		end
	end
	state.losses = kept
	local strength = CockpitShock.strength(total, shotgun)
	-- Within the moment of the last blow this is still the same one: only more of it counts.
	local same = now - state.at <= GameFeel.SHOCK_WINDOW
	if strength <= (if same then state.level else CockpitShock.level(state, now)) then
		return nil
	end
	state.level, state.at = strength, now
	return strength
end

return CockpitShock
