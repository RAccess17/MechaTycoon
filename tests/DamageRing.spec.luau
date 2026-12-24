--!strict
local DamageRing = require("../src/shared/Logic/DamageRing")
local GameFeel = require("../src/shared/Data/GameFeel")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal
local TAN = math.tan(math.rad(50))
-- A camera level and facing -Z.
local function seen(x: number, y: number, z: number): boolean
	return DamageRing.inView(x, y, -z, TAN, TAN)
end
local function add(ring: DamageRing.State, x: number, z: number, share: number, now: number)
	DamageRing.add(ring, x, 0, z, share, now, not seen(x, 0, z))
end

test("hits from about the same way are one mark that grows, others are their own", function()
	local ring = DamageRing.new()
	add(ring, 0, -1, 0.02, 0)
	add(ring, math.sin(0.1), -math.cos(0.1), 0.02, 0)
	equal(#ring.marks, 1)
	equal(math.abs(ring.marks[1].share - 0.04) < 1e-9, true)
	add(ring, 1, 0, 0.02, 0)
	equal(#ring.marks, 2)
end)

test("a mark fades out and is gone after its time", function()
	local ring = DamageRing.new()
	add(ring, 0, -1, 0.1, 0)
	equal(DamageRing.ways(ring, 0.1, 0, -1, seen)[1].alpha, 1)
	local late = DamageRing.ways(ring, GameFeel.DAMAGE_TIME - GameFeel.DAMAGE_FADE / 2, 0, -1, seen)[1]
	equal(math.abs(late.alpha - 0.5) < 1e-6, true)
	equal(#DamageRing.ways(ring, GameFeel.DAMAGE_TIME, 0, -1, seen), 0)
end)

test("the least of too many ways goes first", function()
	local ring = DamageRing.new()
	for index = 1, GameFeel.DAMAGE_WAYS + 1 do
		local angle = index * 2 * math.pi / (GameFeel.DAMAGE_WAYS + 1)
		add(ring, math.cos(angle), math.sin(angle), if index == 2 then 0.01 else 0.1, 0)
	end
	equal(#ring.marks, GameFeel.DAMAGE_WAYS)
	for _, mark in ring.marks do
		equal(mark.share, 0.1)
	end
end)

test("the arrow takes the biggest, but one out of the view goes before one in it", function()
	local ring = DamageRing.new()
	add(ring, 0, -1, 0.1, 0)
	add(ring, 1, 0, 0.06, 0)
	local worst = DamageRing.worst(DamageRing.ways(ring, 0, 0, -1, seen)) :: DamageRing.Way
	equal(worst.out, true)
	equal(math.abs(worst.angle - math.pi / 2) < 1e-6, true)
	add(ring, 0, -1, 1, 0)
	add(ring, 1, 0, -0.055, 0)
	equal((DamageRing.worst(DamageRing.ways(ring, 0, 0, -1, seen)) :: DamageRing.Way).out, false)
	equal(DamageRing.worst({}), nil)
end)

test("the arc is wider the more it hurt, and two close ones join", function()
	local ring = DamageRing.new()
	add(ring, 0, -1, 0.001, 0)
	local small = DamageRing.ways(ring, 0, 0, -1, seen)
	local edge = math.rad(GameFeel.DAMAGE_ARC_MOST - 1)
	equal((DamageRing.lit(small, 0)), 1)
	equal((DamageRing.lit(small, edge)), 0)
	add(ring, 0, -1, 1, 0)
	equal((DamageRing.lit(DamageRing.ways(ring, 0, 0, -1, seen), edge)), 1)
	equal((DamageRing.lit(DamageRing.ways(ring, 0, 0, -1, seen), math.pi)), 0)
end)

test("one seen as it struck never alarms, even once it is behind; a new hit from there does", function()
	local ring = DamageRing.new()
	add(ring, 0, -1, 0.1, 0)
	local function behind(x: number, y: number, z: number): boolean
		return DamageRing.inView(-x, y, z, TAN, TAN) -- the camera has turned to +Z
	end
	equal(DamageRing.ways(ring, 0.1, 0, 1, behind)[1].out, false)
	DamageRing.add(ring, 0, 0, -1, 0.1, 0.2, true)
	equal(DamageRing.ways(ring, 0.2, 0, 1, behind)[1].out, true)
	equal(DamageRing.ways(ring, 0.2, 0, -1, seen)[1].out, false, "turned to it, it calms down")
end)

test("one straight ahead but far over the view is out of it", function()
	equal(DamageRing.inView(0, 0.5, 1, TAN, TAN), true)
	equal(DamageRing.inView(0, 2, 1, TAN, TAN), false)
	equal(DamageRing.inView(0, 0, -1, TAN, TAN), false)
end)

TestKit.finish()
