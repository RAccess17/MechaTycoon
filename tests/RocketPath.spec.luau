--!strict
local Abilities = require("../src/shared/Data/Abilities")
local Enemies = require("../src/shared/Data/Enemies")
local Locomotion = require("../src/shared/Data/Locomotion")
local RocketPath = require("../src/shared/Logic/RocketPath")
local TestKit = require("./TestKit")
local Weapons = require("../src/shared/Data/Weapons")

local test, equal = TestKit.test, TestKit.equal

local salvo = assert(Abilities.sh_microrockets.salvo)
local shot = salvo.projectile
local wander = assert(shot.wander) :: Weapons.Wander
local USES = 200

test("each rocket has its own way, and always the same one", function()
	local seen: { [string]: true } = {}
	for use = 1, 20 do
		for index = 1, salvo.count do
			local seed = RocketPath.seed(use, index)
			local x, y = RocketPath.weave(seed, 90, wander)
			local again, too = RocketPath.weave(seed, 90, wander)
			equal(x == again and y == too, true)
			local key = `{math.floor(x * 1000)}:{math.floor(y * 1000)}`
			equal(seen[key], nil, `use {use}, rocket {index}`)
			seen[key] = true
		end
	end
end)

test("it leaves its tube on its line and never strays far from it, nor jumps", function()
	for index = 1, salvo.count do
		local seed = RocketPath.seed(7, index)
		local lastX, lastY = RocketPath.weave(seed, 0, wander)
		equal(lastX == 0 and lastY == 0, true)
		local most = 0
		for flown = 1, shot.range do
			local x, y = RocketPath.weave(seed, flown, wander)
			equal(math.abs(x) <= wander.sway and math.abs(y) <= wander.sway, true)
			equal(math.abs(x - lastX) < 0.5 and math.abs(y - lastY) < 0.5, true, `a jump at {flown}`)
			most = math.max(most, math.abs(x), math.abs(y))
			lastX, lastY = x, y
		end
		equal(most > wander.sway * 0.4, true, `rocket {index} flies too straight: {most}`)
	end
end)

-- Rockets of a salvo, on average, whose blast reaches a Medium `distance` studs away. Its shooter keeps the
-- aim on it all along; it does `what` `reaction` seconds after the first one leaves.
local HALF_WIDTH = 5
local function hits(distance: number, what: "Stand" | "Walk" | "Dash", reaction: number): number
	local stats = Locomotion.Chassis.Medium
	local function aside(now: number): number
		local since = now - reaction
		if since <= 0 or what == "Stand" then
			return 0
		elseif what == "Walk" then
			return stats.walkSpeed * math.max(since - 0.175, 0) -- 0.35 s to its pace
		end
		local dash = Locomotion.DASH_DURATION
		return stats.dashDistance * math.min(since / dash, 1) + stats.walkSpeed * math.max(since - dash, 0)
	end
	local count = 0
	for use = 1, USES do
		for index = 1, salvo.count do
			local leaves = (index - 1) * salvo.interval
			local seed = RocketPath.seed(use, index)
			local yaw = RocketPath.scatter(seed, wander)
			local at = aside(leaves) + math.tan(yaw) * distance + RocketPath.weave(seed, distance, wander)
			local off = math.abs(at - aside(leaves + distance / shot.rocket.speed)) - HALF_WIDTH
			count += if off <= shot.rocket.radius then 1 else 0
		end
	end
	return count / USES
end

test("up close it is hard to get away, from afar there is time to", function()
	-- 0.3 s: a person seeing the first one leave.
	local reaction = 0.3
	equal(hits(30, "Dash", reaction) >= 3, true, "30 studs: half the salvo at least")
	equal(hits(50, "Walk", reaction) >= 5, true, "50 studs: walking is not enough")
	equal(hits(50, "Dash", reaction) <= 2, true, "50 studs: a quick dash takes most of it away")
	equal(hits(70, "Dash", reaction) <= 0.5, true, "70 studs: all of it")
	equal(hits(140, "Walk", reaction) <= 1, true, "140 studs: walking is enough")
	local last = math.huge
	for _, distance in { 30, 50, 70, 100, 140 } do
		local now = hits(distance, "Dash", reaction)
		equal(now <= last + 0.1, true, `{distance} studs`)
		last = now
	end
end)

test("whoever stands still takes nearly all of it at the range it is meant for", function()
	equal(hits(60, "Stand", 0) >= 5.9, true)
	equal(hits(120, "Stand", 0) >= 5, true)
end)

test("the fuse goes off beside a drone, where it is nearest, and only once", function()
	-- One 5 studs aside, 10 ahead, passed in steps of 2.2.
	local told = 0
	for step = 0, 9 do
		local share = RocketPath.passes(0, 0, 2.2, 5, 0, 10 - step * 2.2, 7)
		if share then
			told += 1
			equal(math.abs((step + share) * 2.2 - 10) < 1e-9, true)
		end
	end
	equal(told, 1)
	equal(RocketPath.passes(0, 0, 2.2, 7.1, 0, 1, 7), nil, "too far aside")
	equal(RocketPath.passes(0, 0, 2.2, 0, 0, -1, 7), nil, "already behind")
end)

test("beside a drone it still hurts: three at the edge of the fuse bring one down", function()
	local fuse = assert(shot.fuse)
	local off = fuse - Enemies.DRONE.box / 2
	local damage = shot.damage * (1 - (1 - shot.rocket.edge) * off / shot.rocket.radius)
	equal(off < shot.rocket.radius, true, "inside the blast")
	equal(damage * 3 >= Enemies.DRONE.health, true, `{damage} each`)
end)

TestKit.finish()
