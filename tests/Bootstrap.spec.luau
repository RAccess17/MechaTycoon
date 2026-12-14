--!strict
local Bootstrap = require("../src/shared/Bootstrap")
local TestKit = require("./TestKit")
local task = require("@lune/task")

local test, equal, throws = TestKit.test, TestKit.equal, TestKit.throws

-- Lune has no global `task`; hand Bootstrap the library's spawn.
local function options(report: ((string) -> ())?): Bootstrap.Options
	return { spawn = task.spawn, report = report or function(message)
		error(message)
	end }
end

test("runs every Init before any Start, in list order", function()
	local log: { string } = {}
	local function entry(name: string): Bootstrap.Entry
		return {
			name = name,
			module = {
				Init = function()
					table.insert(log, `init:{name}`)
				end,
				Start = function()
					table.insert(log, `start:{name}`)
				end,
			},
		}
	end

	Bootstrap.run({ entry("A"), entry("B") }, options())
	equal(table.concat(log, ","), "init:A,init:B,start:A,start:B", "order")
end)

test("modules without Init or Start are allowed", function()
	Bootstrap.run({ { name = "Empty", module = {} } }, options())
end)

test("an Init that yields is rejected", function()
	throws(function()
		Bootstrap.run({
			{
				name = "Slow",
				module = {
					Init = function()
						coroutine.yield()
					end,
				},
			},
		}, options())
	end, "Slow.Init yielded")
end)

test("an Init error names the module and stops the boot", function()
	local started = false
	throws(function()
		Bootstrap.run({
			{
				name = "Broken",
				module = {
					Init = function()
						error("boom")
					end,
				},
			},
			{
				name = "Next",
				module = {
					Start = function()
						started = true
					end,
				},
			},
		}, options())
	end, "Broken.Init failed")
	equal(started, false, "Start after failed Init")
end)

test("a failing Start is reported and does not stop the others", function()
	local reports: { string } = {}
	local secondStarted = false
	Bootstrap.run(
		{
			{
				name = "Bad",
				module = {
					Start = function()
						error("start boom")
					end,
				},
			},
			{
				name = "Good",
				module = {
					Start = function()
						secondStarted = true
					end,
				},
			},
		},
		options(function(message)
			table.insert(reports, message)
		end)
	)
	equal(#reports, 1, "reports")
	equal(string.find(reports[1], "Bad.Start failed", 1, true) ~= nil, true, "report names module")
	equal(secondStarted, true, "Good started")
end)

TestKit.finish()
