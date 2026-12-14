--!strict
-- Minimal test helpers for Lune specs. A spec file calls TestKit.test(...) for each case
-- and TestKit.finish() at the end; finish() errors (non-zero exit) if any case failed.

local TestKit = {}

local passed = 0
local failures: { string } = {}

function TestKit.test(name: string, fn: () -> ())
	local ok, err = xpcall(fn, function(problem: unknown): string
		return debug.traceback(tostring(problem), 2)
	end)
	if ok then
		passed += 1
		print(`  ok   {name}`)
	else
		table.insert(failures, name)
		print(`  FAIL {name}\n{err}`)
	end
end

function TestKit.equal<T>(actual: T, expected: T, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
	end
end

function TestKit.throws(fn: () -> (), contains: string?)
	local ok, err = pcall(fn)
	if ok then
		error("expected an error, but none was raised", 2)
	end
	if contains and not string.find(tostring(err), contains, 1, true) then
		error(`error "{tostring(err)}" does not contain "{contains}"`, 2)
	end
end

function TestKit.finish()
	print(`  {passed} passed, {#failures} failed`)
	if #failures > 0 then
		error(`failed: {table.concat(failures, ", ")}`, 0)
	end
end

return TestKit
