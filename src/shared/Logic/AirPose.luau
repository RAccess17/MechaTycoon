--!strict
-- The legs off the ground and the body's give when it comes back down (docs/direccion-arte.md,
-- "Reglas de peso": every landing weighs; the analogy of the boxer, the servo settles a little
-- past rest). Plain numbers, so Lune can test it; LegsController turns them into foot targets
-- and the Pelvis and Waist joints.
--
-- In the air the feet blend (`air`, 0 on the ground to 1 in the air, over `blendIn` seconds)
-- from where they stood into a tuck: drawn up while the Frame rises, reaching back down for the
-- ground as it falls faster (`tuck`, 1 drawn up to `reach` at `fallSpeed`). On touchdown the
-- body drops in proportion to how fast it fell and a spring brings it back, overshooting a
-- little: with the feet planted, the knees bend to take the load. The end of a dash settles
-- the body the same way, less, in proportion to the speed it carried, so a run-dash sinks more.

local BodySway = require("./BodySway")

export type Params = {
	blendIn: number, -- seconds to blend the feet between the ground and the tuck
	tuck: number, -- studs the feet draw up, fully tucked
	back: number, -- studs they trail behind, fully tucked
	reach: number, -- share of the tuck left when falling at fallSpeed or faster
	fallSpeed: number, -- studs/s down at which the legs fully reach for the ground
	tuckEase: number, -- 1/s: how fast the tuck follows the vertical speed
	landDrop: number, -- studs the body drops landing at landSpeed or faster
	landSpeed: number, -- studs/s down
	dashDrop: number, -- studs the body drops ending a dash at dashSpeed or faster
	dashSpeed: number, -- studs/s across
	settleFrequency: number, -- Hz of the spring that brings the body back up
	settleDamping: number, -- its damping ratio: under 1 overshoots a little
}

export type State = {
	air: number,
	tuck: number,
	drop: BodySway.Spring, -- studs, negative is down
	airborne: boolean,
	vy: number, -- vertical speed last seen in the air, studs/s
}

local AirPose = {}

function AirPose.new(): State
	return { air = 0, tuck = 0, drop = { x = 0, v = 0 }, airborne = false, vy = 0 }
end

-- Pushes the body down so the spring's first dip reaches about `depth` studs.
local function push(state: State, depth: number, params: Params)
	local omega = 2 * math.pi * params.settleFrequency
	-- A spring at rest kicked with speed v dips about v / (omega e) when near critical.
	state.drop.v -= depth * omega * math.exp(1)
end

-- The body comes down at `speed` studs/s (positive down).
function AirPose.land(state: State, speed: number, params: Params)
	push(state, params.landDrop * math.clamp(speed / params.landSpeed, 0, 1), params)
end

-- A dash ends while the body moves at `speed` studs/s across.
function AirPose.settle(state: State, speed: number, params: Params)
	push(state, params.dashDrop * math.clamp(speed / params.dashSpeed, 0, 1), params)
end

-- Advances by `dt` (clamped like BodySway.step) with the Frame `airborne` or not, moving up at
-- `vy` studs/s. Lands by itself on the first frame back on the ground. Returns the feet's
-- blend into the air pose, how tucked they are and the body's drop.
function AirPose.step(state: State, airborne: boolean, vy: number, dt: number, params: Params): (number, number, number)
	dt = math.min(dt, 1 / 30)
	if state.airborne and not airborne then
		AirPose.land(state, math.max(0, -state.vy), params)
	end
	state.airborne = airborne
	if airborne then
		state.vy = vy
	end
	local rate = dt / math.max(params.blendIn, 1e-3)
	state.air = math.clamp(state.air + (if airborne then rate else -rate), 0, 1)
	local target = if vy >= 0 then 1 else 1 + (params.reach - 1) * math.clamp(-vy / params.fallSpeed, 0, 1)
	if not airborne then
		target = state.tuck -- holds while the feet blend back to the ground
	end
	state.tuck += (target - state.tuck) * (1 - math.exp(-params.tuckEase * dt))
	BodySway.pull(state.drop, 0, params.settleFrequency, params.settleDamping, dt)
	state.drop.x = math.max(state.drop.x, -1.5 * params.landDrop)
	return state.air, state.tuck, state.drop.x
end

return AirPose
