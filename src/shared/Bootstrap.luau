--!strict
-- Lifecycle runner shared by the server and client loaders.
-- Phase 1: every module's Init() runs in list order. Init must not yield, so that
--          by the time any Start() runs, every module is initialized.
-- Phase 2: every module's Start() runs in its own thread; Start may yield.
-- No Roblox APIs, so it also runs under Lune for tests.

-- `read` so any module table with these functions (plus its own API) fits.
export type Module = {
	read Init: (() -> ())?,
	read Start: (() -> ())?,
}

export type Entry = {
	name: string,
	module: Module,
}

local Bootstrap = {}

local function runInit(entry: Entry, init: () -> ())
	local thread = coroutine.create(init)
	local ok, err = coroutine.resume(thread)
	if not ok then
		error(`[Bootstrap] {entry.name}.Init failed: {debug.traceback(thread, tostring(err))}`, 0)
	end
	if coroutine.status(thread) ~= "dead" then
		error(`[Bootstrap] {entry.name}.Init yielded; move waiting work to Start()`, 0)
	end
end

export type Options = {
	-- Receives Start() errors (default: warn), so one failing module does not stop the rest.
	report: ((message: string) -> ())?,
	-- Runs each Start() in its own thread (default: task.spawn). Tests pass Lune's task.spawn.
	spawn: ((fn: () -> ()) -> ())?,
}

-- Runs Init() on all entries, then Start() on all entries.
function Bootstrap.run(entries: { Entry }, options: Options?)
	local reportError = (options and options.report) or warn
	local spawn = (options and options.spawn) or function(fn: () -> ())
		task.spawn(fn)
	end

	for _, entry in entries do
		local init = entry.module.Init
		if init then
			runInit(entry, init)
		end
	end

	for _, entry in entries do
		local start = entry.module.Start
		if start then
			spawn(function()
				-- Wrapped so the success value has a type: xpcall(start) alone types as `boolean` only.
				local ok, err = xpcall(function(): string?
					start()
					return nil
				end, function(problem: unknown): string
					return debug.traceback(tostring(problem), 2)
				end)
				if not ok then
					reportError(`[Bootstrap] {entry.name}.Start failed: {err}`)
				end
			end)
		end
	end
end

return Bootstrap
