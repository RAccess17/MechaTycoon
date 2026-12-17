--!strict
-- Rules of the development stress test (docs/fases.md, Phase 0 exit criteria: 8 Frames on a
-- low-end phone at 45 FPS, server at 59 Hz): who may run it, how the command reads, and the
-- route the dummy Frames drive. Pure functions; StressService and StressController apply them.

local StressTest = {}

StressTest.MAX_DUMMIES = 7 -- plus the tester's own Frame: the 8 of the exit criterion
StressTest.REPORT_PERIOD = 5 -- seconds between SYS lines

-- The route: every dummy drives the same circle, spread evenly around it, walking with a
-- short dash every DASH_PERIOD seconds and a burst of fire every FIRE_PERIOD seconds.
StressTest.RADIUS = 34
StressTest.WALK_SPEED = 22 -- studs per second
StressTest.DASH_SPEED = 80
StressTest.DASH_PERIOD = 3
StressTest.DASH_TIME = 0.3
StressTest.FIRE_PERIOD = 6
StressTest.FIRE_TIME = 1.5
StressTest.FIRE_RATE = 10 -- shots per second, as the Assault Rifle
StressTest.AIM_SWING = 0.15 -- radians of vertical aim, up and down

export type Access = {
	read testPlaces: { number },
	read users: { number },
}

-- Whether the commands exist at all on this server.
function StressTest.enabled(access: Access, placeId: number, isStudio: boolean): boolean
	return isStudio or table.find(access.testPlaces, placeId) ~= nil
end

-- Whether this account may run them (Studio test players have made-up ids: all may).
function StressTest.allowed(access: Access, userId: number, isStudio: boolean): boolean
	return isStudio or table.find(access.users, userId) ~= nil
end

-- "/prueba 7" -> 7. The count is clamped to 0..MAX_DUMMIES; anything else is nil.
function StressTest.parseCount(text: string): number?
	local digits = string.match(text, "^%s*/%S+%s+(%d+)%s*$")
	if digits == nil then
		return nil
	end
	return math.clamp(tonumber(digits) :: number, 0, StressTest.MAX_DUMMIES)
end

-- Seconds spent dashing in the first `t` seconds of a route that dashes DASH_TIME out of
-- every DASH_PERIOD.
local function dashTimeBy(t: number): number
	local periods = math.floor(t / StressTest.DASH_PERIOD)
	return periods * StressTest.DASH_TIME + math.min(t - periods * StressTest.DASH_PERIOD, StressTest.DASH_TIME)
end

export type RoutePoint = {
	x: number, -- offset from the circle's center, on the ground plane
	z: number,
	headingX: number, -- unit direction of travel
	headingZ: number,
	dashing: boolean,
	shots: number, -- shots fired so far (the Frame's Shots counter)
	aimPitch: number,
}

-- Where dummy `index` (1..count) is `t` seconds after the route started. Each dummy is shifted
-- in time as well as around the circle, so their dashes and bursts do not line up.
function StressTest.route(index: number, count: number, t: number): RoutePoint
	local lag = (index - 1) * StressTest.DASH_PERIOD / math.max(count, 1)
	local localT = t + lag
	local distance = StressTest.WALK_SPEED * localT
		+ (StressTest.DASH_SPEED - StressTest.WALK_SPEED) * dashTimeBy(localT)
	local angle = distance / StressTest.RADIUS + (index - 1) * 2 * math.pi / math.max(count, 1)
	local intoPeriod = localT % StressTest.DASH_PERIOD

	local bursts = math.floor(localT / StressTest.FIRE_PERIOD)
	local intoBurst = math.min(localT - bursts * StressTest.FIRE_PERIOD, StressTest.FIRE_TIME)
	local perBurst = math.floor(StressTest.FIRE_TIME * StressTest.FIRE_RATE)
	local shots = bursts * perBurst + math.floor(intoBurst * StressTest.FIRE_RATE)

	return {
		x = math.cos(angle) * StressTest.RADIUS,
		z = math.sin(angle) * StressTest.RADIUS,
		headingX = -math.sin(angle),
		headingZ = math.cos(angle),
		dashing = intoPeriod < StressTest.DASH_TIME,
		shots = shots,
		aimPitch = StressTest.AIM_SWING * math.sin(localT),
	}
end

export type Summary = {
	rate: number, -- steps or frames per second
	worstMs: number, -- longest gap between two of them
}

-- From the times of consecutive steps (seconds), their rate and the worst gap.
function StressTest.summarize(times: { number }): Summary
	if #times < 2 then
		return { rate = 0, worstMs = 0 }
	end
	local worst = 0
	for i = 2, #times do
		worst = math.max(worst, times[i] - times[i - 1])
	end
	return { rate = (#times - 1) / (times[#times] - times[1]), worstMs = worst * 1000 }
end

-- The system line every tester reads, e.g. "SYS PRUEBA 8 ARM · SRV 60 Hz 18 ms · CLI 47 FPS 31 ms".
function StressTest.line(frames: number, server: Summary, client: Summary): string
	return string.format(
		"SYS PRUEBA %d ARM · SRV %d Hz %d ms · CLI %d FPS %d ms",
		frames,
		math.round(server.rate),
		math.round(server.worstMs),
		math.round(client.rate),
		math.round(client.worstMs)
	)
end

-- The client's Luau cost per Controller (FrameBudget), costliest first: "SYS CPU Legs 4.1 ·
-- MechaFx 3.0 · ... ms". Names under 0.05 ms are left out.
function StressTest.budgetLine(costs: { [string]: number }): string
	local names = {}
	for name, ms in costs do
		if ms >= 0.05 then
			table.insert(names, name)
		end
	end
	table.sort(names, function(a, b)
		return costs[a] > costs[b]
	end)
	local parts = {}
	local total = 0
	for _, ms in costs do
		total += ms
	end
	for _, name in names do
		table.insert(parts, string.format("%s %.1f", name, costs[name]))
	end
	return string.format("SYS CPU %.1f ms · %s", total, table.concat(parts, " · "))
end

return table.freeze(StressTest)
