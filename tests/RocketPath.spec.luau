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
			local yaw, pitch = RocketPath.scatter(seed, wander)
			local past = math.max(flown - wander.gather, 0)
			equal(math.abs(x - math.tan(yaw) * past) <= wander.sway + 1e-9, true)
			equal(math.abs(y + math.tan(pitch) * past) <= wander.sway + 1e-9, true)
			equal(math.abs(x - lastX) < 0.5 and math.abs(y - lastY) < 0.5, true, `a jump at {flown}`)
			most = math.max(most, math.abs(x), math.abs(y))
			lastX, lastY = x, y
		end
		equal(most > wander.sway * 0.4, true, `rocket {index} flies too straight: {most}`)
	end
end)

-- Rockets of a salvo, on average, that touch a Medium `distance` studs away: one that passes beside it flies on,
-- its blast counts for nothing (measured in Studio on 2026-12-24). What the shooter sees is SEEN seconds old.
-- "Walk": it goes on at its pace and the shooter aims ahead of it by `lead` of what is needed. "Dash": it dashes
-- 0.3 s after the first one leaves, and the shooter keeps the aim on it.
local HALF_WIDTH, HALF_HEIGHT, SEEN, REACTION = 5, 8, 0.1, 0.3
local function flight(distance: number): number
	local seconds, flown = 0, 0
	while flown < distance do
		flown += RocketPath.speed(shot, flown) / 480
		seconds += 1 / 480
	end
	return seconds
end
local function hits(distance: number, what: "Stand" | "Walk" | "Dash", lead: number): number
	local stats = Locomotion.Chassis.Medium
	local function dashed(now: number): number
		local since = math.max(now - REACTION, 0)
		local dash = Locomotion.DASH_DURATION
		return stats.dashDistance * math.min(since / dash, 1) + stats.walkSpeed * math.max(since - dash, 0)
	end
	local count, seconds = 0, flight(distance)
	for use = 1, USES do
		for index = 1, salvo.count do
			local seed = RocketPath.seed(use, index)
			local yaw, pitch = RocketPath.scatter(seed, wander)
			local x, y = RocketPath.weave(seed, distance, wander)
			local leaves = (index - 1) * salvo.interval
			local moved = 0
			if what == "Walk" then
				moved = stats.walkSpeed * (seconds * (1 - lead) + SEEN)
			elseif what == "Dash" then
				moved = dashed(leaves + seconds) - dashed(leaves - SEEN)
			end
			local aside = math.abs(x - math.tan(yaw) * distance - moved)
			local above = math.abs(y + math.tan(pitch) * distance)
			count += if aside <= HALF_WIDTH and above <= HALF_HEIGHT then 1 else 0
		end
	end
	return count / USES
end

test("up close it is hard to get away, from afar a dash does it", function()
	equal(hits(30, "Dash", 0) >= 2, true, "30 studs: some of it always")
	equal(hits(50, "Dash", 0) <= 1.5, true, "50 studs: a quick dash takes most of it away")
	equal(hits(70, "Dash", 0) <= 0.5, true, "70 studs: all of it")
	equal(hits(100, "Dash", 0) <= 0.1, true, "100 studs: all of it")
end)

test("at medium range, whoever leads a walking rival gets most of the salvo in", function()
	for _, distance in { 50, 70, 100, 140 } do
		equal(hits(distance, "Walk", 1) >= 4.8, true, `{distance} studs`)
	end
	equal(flight(100) <= 0.5, true, "little to lead by")
	equal(hits(100, "Walk", 0) <= 1, true, "aimed right at it, it still misses")
end)

test("whoever stands still takes nearly all of it at the range it is meant for", function()
	equal(hits(60, "Stand", 0) >= 5.5, true)
	equal(hits(120, "Stand", 0) >= 5.5, true)
end)

test("past `gather` a salvo stops opening, and it flies faster the further it goes", function()
	for index = 1, salvo.count do
		local seed = RocketPath.seed(3, index)
		local yaw = RocketPath.scatter(seed, wander)
		local function off(distance: number): number
			return -math.tan(yaw) * distance + RocketPath.weave(seed, distance, wander)
		end
		equal(math.abs(off(200)) <= math.tan(math.rad(wander.spread)) * wander.gather + wander.sway + 1e-6, true)
	end
	equal(RocketPath.speed(shot, 30), shot.rocket.speed, "as ever up close")
	equal(RocketPath.speed(shot, 200), wander.boost.speed)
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
