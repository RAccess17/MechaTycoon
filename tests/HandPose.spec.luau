--!strict
local HandPose = require("../src/shared/Logic/HandPose")
local Hands = require("../src/shared/Data/Hands")
local TestKit = require("./TestKit")

local test, equal = TestKit.test, TestKit.equal

-- How near a line from a to b comes to the middle of the grip.
local function nearest(a: { x: number, y: number }, b: { x: number, y: number }): number
	local dx, dy = b.x - a.x, b.y - a.y
	local t = ((Hands.GRIP.x - a.x) * dx + (Hands.GRIP.y - a.y) * dy) / (dx * dx + dy * dy)
	t = math.clamp(t, 0, 1)
	local px, py = a.x + dx * t - Hands.GRIP.x, a.y + dy * t - Hands.GRIP.y
	return math.sqrt(px * px + py * py)
end

test("no phalanx sinks into a grip, and the digit touches it", function()
	for _, radius in { 0.42, 0.48, 0.57 } do
		for _, digit in Hands.DIGITS do
			local points = HandPose.points(digit, HandPose.grip(digit, radius))
			local least = math.huge
			for index = 1, #points - 1 do
				least = math.min(least, nearest(points[index], points[index + 1]))
			end
			local gap = least - radius - digit.thick / 2
			equal(gap > -0.02 and gap < 0.02, true, `{digit.name} at {radius}: {gap}`)
		end
	end
end)

test("fingers and thumb end on the far side of the grip, across from the palm", function()
	for _, digit in Hands.DIGITS do
		local points = HandPose.points(digit, HandPose.grip(digit, Hands.RADIUS))
		equal(points[#points].x > Hands.GRIP.x, true, digit.name)
	end
end)

test("a finger closes further in a fist than on a grip, and less when open", function()
	for _, digit in Hands.DIGITS do
		if digit.way < 0 then
			continue
		end
		local function closed(pose: HandPose.Pose): number
			local total = 0
			for _, bend in pose.bends do
				total += bend
			end
			return total
		end
		local held = closed(HandPose.grip(digit, Hands.RADIUS))
		equal(closed(HandPose.fist(digit)) > held, true, digit.name)
		equal(closed(HandPose.open(digit)) < held, true, digit.name)
	end
end)

test("between two poses, halfway is halfway", function()
	local digit = Hands.DIGITS[1]
	local a, b = HandPose.open(digit), HandPose.fist(digit)
	equal(HandPose.between(a, b, 0).bends[2], a.bends[2])
	equal(math.abs(HandPose.between(a, b, 0.5).bends[2] - (a.bends[2] + b.bends[2]) / 2) < 1e-9, true)
end)

TestKit.finish()
