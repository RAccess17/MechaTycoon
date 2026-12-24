--!strict
local FrameState = require("../src/shared/Data/FrameState")
local MechaParts = require("../src/shared/Data/MechaParts")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal
local Attr = FrameState.Attr

test("the worst Frame there can be fits what the engine keeps in sync", function()
	-- The longest part id of any slot, in every slot, and the longest text the engine takes for the Modules.
	local id = ""
	for part in MechaParts :: { [string]: any } do
		id = if #part > #id then part else id
	end
	local count, bytes = 0, 0
	local seen: { [string]: true } = {}
	for _, name in Attr :: any do
		equal(seen[name], nil, `{name} twice`)
		seen[name] = true
		count += 1
		local value: any = if name == Attr.Modules
			then string.rep("a", 50)
			elseif FrameState.TEXTS[name] then id
			elseif FrameState.FLAGS[name] then false
			else 0
		bytes += FrameState.bytes(name, value)
	end
	equal(count <= FrameState.MOST, true, `{count} attributes`)
	equal(bytes <= FrameState.BUDGET, true, `{bytes} bytes`)
	equal(#id <= 50, true, "a text past 50 characters is not kept in sync")
end)

test("the bytes are the engine's: these many of each filled a Part in Studio", function()
	local function fills(name: string, value: any): number
		return math.floor(FrameState.LIMIT / FrameState.bytes(name, value))
	end
	equal(fills("a001", 1.5), 56)
	equal(fills("a0000001", 1.5), 46)
	equal(fills("a000000000000001", 1.5), 34)
	equal(fills("a000000000000001", true), 44)
	equal(fills("a001", "12345678"), 46)
	equal(fills("a001", string.rep("x", 28)), 24)
end)

TestKit.finish()
