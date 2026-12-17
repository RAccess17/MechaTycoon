--!strict
-- Where the client's frame goes. Every per-frame update a Controller binds goes through `wrap`:
-- it is labeled for the MicroProfiler (debug.profilebegin, "Hp.<name>"), so a capture from a
-- device shows each Controller instead of one Script_Client block, and its time is summed
-- here so the stress test's SYS line can list it (StressController, `/prueba`). The first
-- Tab S9 FE capture with 8 Frames (2026-12-17) showed 36 ms of Script_Client in a 49 ms frame.

local FrameBudget = {}

local totals: { [string]: number } = {} -- seconds since the last take
local frames = 0

-- Wraps a per-frame update so it is labeled and timed under `name`.
function FrameBudget.wrap<A...>(name: string, update: (A...) -> ()): (A...) -> ()
	local label = "Hp." .. name
	totals[name] = totals[name] or 0
	return function(...: A...)
		debug.profilebegin(label)
		local start = os.clock()
		update(...)
		totals[name] += os.clock() - start
		debug.profileend()
	end
end

-- Counts one rendered frame (StressController).
function FrameBudget.tick()
	frames += 1
end

-- Each name's average milliseconds per frame since the last take, and starts over.
function FrameBudget.take(): { [string]: number }
	local averages = {}
	local count = math.max(frames, 1)
	for name, total in totals do
		averages[name] = total * 1000 / count
		totals[name] = 0
	end
	frames = 0
	return averages
end

return FrameBudget
