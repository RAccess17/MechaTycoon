--!strict
-- Procedural steps for the Frame's legs (docs/direccion-arte.md, "Animación": legs and weight
-- are procedural). Each foot stays planted where it landed until it falls too far behind its
-- home spot under the hip, then swings to a spot ahead of the hip; only one foot swings at a
-- time, so the weight always rests on a leg. Plain numbers on the ground plane (x, z), so Lune
-- can test it; the client raycasts the ground height and poses the legs.
--
-- The numbers come from the step length: a foot is planted for `stance` of its cycle and swings
-- for the rest, so with stride S (studs between foot strikes) it lands S * stance ahead of its
-- hip and lifts off the same distance behind, and the swing lasts as long as the body takes to
-- travel 2 * S * (1 - stance). Slower than `refSpeed` the steps shorten in proportion, down to
-- `settle`: standing still, a foot more than `settle` from home takes a step to come back under
-- the hip, which also turns the feet when the Frame turns in place. Faster than `refSpeed` the
-- stride grows, up to `runStride` at `runSpeed`: a run takes longer steps, not only quicker ones.

export type Params = {
	stride: number, -- studs between foot strikes at refSpeed and faster
	stance: number, -- share of a foot's cycle spent planted, above 0.5
	refSpeed: number, -- studs/s at which steps reach full length (the walk speed)
	runStride: number, -- studs between foot strikes at runSpeed and faster
	runSpeed: number, -- studs/s
	settle: number, -- studs: the shortest step
	swingMin: number, -- seconds
	swingMax: number, -- seconds
	lift: number, -- studs the foot rises at the top of the swing
	liftPeak: number, -- share of the swing at which the foot is highest, 0 to 1
	liftTime: number, -- seconds: a quicker swing lifts the foot in proportion, never faster
}

export type Foot = {
	x: number,
	z: number,
	swing: number?, -- 0 to 1 while swinging, nil while planted
	fromX: number,
	fromZ: number,
	duration: number,
}

export type State = {
	feet: { Foot },
	nextFoot: number, -- the foot that steps first when both are due
}

local Gait = {}

local function planted(x: number, z: number): Foot
	return { x = x, z = z, swing = nil, fromX = x, fromZ = z, duration = 0 }
end

-- Both feet planted on their homes: a list of { x, z }, one per foot.
function Gait.new(homes: { { number } }): State
	local feet = {}
	for _, home in homes do
		table.insert(feet, planted(home[1], home[2]))
	end
	return { feet = feet, nextFoot = 1 }
end

-- Plants every foot on its home at once (after a landing or a teleport).
function Gait.reset(state: State, homes: { { number } })
	for i, home in homes do
		state.feet[i] = planted(home[1], home[2])
	end
end

-- Studs between foot strikes at `speed`: `stride` up to the walk speed, growing to `runStride`
-- at the run speed.
function Gait.strideAt(params: Params, speed: number): number
	local span = params.runSpeed - params.refSpeed
	local k = if span > 0 then math.clamp((speed - params.refSpeed) / span, 0, 1) else 0
	return params.stride + (params.runStride - params.stride) * k
end

-- How far ahead of its home a foot lands, and how far behind it lifts off, at `speed`.
function Gait.reach(params: Params, speed: number): number
	local k = math.clamp(speed / params.refSpeed, 0, 1)
	return math.max(params.settle, Gait.strideAt(params, speed) * params.stance * k)
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

--[[
	Advances the gait by `dt` seconds. `homes` are the spots under each hip now, (vx, vz) the
	body's velocity on the ground. With `lift` false (a dash) a swing in progress finishes but no
	foot lifts off: the planted feet stay down and the caller drags them. Returns the index of a
	foot that struck the ground this step, or nil.
]]
function Gait.step(
	state: State,
	homes: { { number } },
	vx: number,
	vz: number,
	dt: number,
	params: Params,
	lift: boolean?
): number?
	local speed = math.sqrt(vx * vx + vz * vz)
	local reach = Gait.reach(params, speed)
	local dirX, dirZ = 0, 0
	if speed > 1e-6 then
		dirX, dirZ = vx / speed, vz / speed
	end

	local struck: number? = nil
	local swinging = false
	for i, foot in state.feet do
		local swing = foot.swing
		if swing == nil then
			continue
		end
		-- The landing spot follows the body, so a turn mid-swing still lands under the hip.
		local toX = homes[i][1] + dirX * reach
		local toZ = homes[i][2] + dirZ * reach
		swing = math.min(1, swing + dt / foot.duration)
		local s = smooth(swing)
		foot.x = foot.fromX + (toX - foot.fromX) * s
		foot.z = foot.fromZ + (toZ - foot.fromZ) * s
		if swing >= 1 then
			foot.swing = nil
			struck = i
		else
			foot.swing = swing
			swinging = true
		end
	end
	if swinging or struck or lift == false then
		return struck
	end

	-- Every foot is planted: the one furthest from home past `reach` lifts off. On a tie the
	-- feet take turns. Walking, a foot still ahead of its hip waits (in a curve it drifts out
	-- past `reach` sideways): stepping it again lands it about where it was, a stomp in place
	-- while the other leg drags behind, which reads as a skip.
	local due: number? = nil
	local worst = reach
	local count = #state.feet
	local walking = speed > params.settle
	for offset = 0, count - 1 do
		local i = (state.nextFoot - 1 + offset) % count + 1
		local foot = state.feet[i]
		local dx, dz = foot.x - homes[i][1], foot.z - homes[i][2]
		local gap = math.sqrt(dx * dx + dz * dz)
		if walking and dx * dirX + dz * dirZ > 0 then
			continue
		end
		if gap > worst + 1e-6 then
			due, worst = i, gap
		end
	end
	-- Walking, a foot behind its hip also lifts off once the other foot has rolled back to
	-- where it would be at that moment in an even gait. Without this the gait settles into
	-- whatever rhythm it started with, often a limp (one short gap between strikes, one long).
	if due == nil and walking and count == 2 then
		local i = state.nextFoot
		local foot, other = state.feet[i], state.feet[i % 2 + 1]
		local ahead = (foot.x - homes[i][1]) * dirX + (foot.z - homes[i][2]) * dirZ
		local otherHome = homes[i % 2 + 1]
		local otherAhead = (other.x - otherHome[1]) * dirX + (other.z - otherHome[2]) * dirZ
		if ahead < -params.settle and otherAhead <= reach * (1 - params.stance) / params.stance then
			due = i
		end
	end
	if due then
		local foot = state.feet[due]
		foot.swing = 0
		foot.fromX, foot.fromZ = foot.x, foot.z
		local travel = 2 * Gait.strideAt(params, speed) * (1 - params.stance)
		foot.duration = math.clamp(travel / math.max(speed, 1e-6), params.swingMin, params.swingMax)
		state.nextFoot = due % #state.feet + 1
	end
	return nil
end

-- The foot's height above the ground: 0 planted, `lift` at `liftPeak` of the swing. A heavy
-- step, not a hop: the foot peels off the ground with no upward speed (a sine arc leaves the
-- ground at its fastest, which reads as a spring), rises early, carries forward low and comes
-- down faster and faster, so it plants with weight. A quick swing (catching up after a dash)
-- lifts less: at full height it would pop up and down like a skip.
function Gait.height(foot: Foot, params: Params): number
	local swing = foot.swing
	if swing == nil then
		return 0
	end
	local lift = params.lift * math.clamp(foot.duration / params.liftTime, 0, 1)
	local peak = params.liftPeak
	if swing < peak then
		local t = swing / peak
		return lift * t * t * (3 - 2 * t)
	end
	local t = (swing - peak) / (1 - peak)
	return lift * (1 - t * t)
end

return Gait
