--!strict
-- How far each joint of a hand bends (Data/Hands), pure and tested with Lune (tests/HandPose.spec.luau).
-- Around a grip each phalanx lies against it in turn, so any thickness is held without a pose made for it.
-- Angles are radians from hanging straight down, turning toward what the palm holds.

local Hands = require("../Data/Hands")

local HandPose = {}

-- `splay`: how far the digit stands off to the thumb's side, at its knuckle.
export type Pose = { bends: { number }, splay: number }

-- How far a joint may bend from the phalanx before it: a machine's, not beyond a person's.
local KNUCKLE_MOST, JOINT_MOST = math.rad(100), math.rad(110)

-- A digit closed around a grip `radius` thick.
function HandPose.grip(digit: Hands.Digit, radius: number): Pose
	local around = radius + digit.thick / 2 -- the line of its bones stays this far from the middle
	local x, y = digit.knuckle.x, digit.knuckle.y
	local bends: { number } = {}
	local heading = 0
	for index, length in digit.lengths do
		local dx, dy = Hands.GRIP.x - x, Hands.GRIP.y - y
		local far = math.sqrt(dx * dx + dy * dy)
		-- The tangent that leaves the grip on the digit's inner side.
		local toward = math.atan2(dx, -dy)
		local want = toward - digit.way * math.asin(math.min(around / math.max(far, 1e-6), 1))
		local bend = (want - heading + math.pi) % (2 * math.pi) - math.pi
		local most = if index == 1 then KNUCKLE_MOST else JOINT_MOST
		bend = math.clamp(bend, -most, most)
		if index > 1 and bend * digit.way < 0 then
			bend = 0 -- past the grip: straight on, never backward
		end
		heading += bend
		bends[index] = bend
		x += math.sin(heading) * length
		y -= math.cos(heading) * length
	end
	return { bends = bends, splay = 0 }
end

type Shape = { read finger: { number }, read thumb: { number }, read splay: number }
local function shaped(digit: Hands.Digit, shape: Shape): Pose
	local thumb = digit.way < 0
	local bends: { number } = {}
	for index, degrees in if thumb then shape.thumb else shape.finger do
		bends[index] = math.rad(degrees)
	end
	return { bends = bends, splay = if thumb then math.rad(shape.splay) else 0 }
end

function HandPose.open(digit: Hands.Digit): Pose
	return shaped(digit, Hands.OPEN)
end

function HandPose.fist(digit: Hands.Digit): Pose
	return shaped(digit, Hands.FIST)
end

-- `amount` of the way from one pose to another.
function HandPose.between(from: Pose, to: Pose, amount: number): Pose
	local bends: { number } = {}
	for index, bend in from.bends do
		bends[index] = bend + (to.bends[index] - bend) * amount
	end
	return { bends = bends, splay = from.splay + (to.splay - from.splay) * amount }
end

-- Where the bones of a digit are: its knuckle, its joints and its tip.
function HandPose.points(digit: Hands.Digit, pose: Pose): { { x: number, y: number } }
	local x, y, heading = digit.knuckle.x, digit.knuckle.y, 0
	local points = { { x = x, y = y } }
	for index, length in digit.lengths do
		heading += pose.bends[index]
		x += math.sin(heading) * length
		y -= math.cos(heading) * length
		table.insert(points, { x = x, y = y })
	end
	return points
end

return HandPose
