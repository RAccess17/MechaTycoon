--!strict
-- Moves the fingers of a Frame's arm models (Data/Hands, Logic/HandPose). The grip a Frame deploys with is
-- written into the joints' C0 once, as it is built, so every screen gets it from the server and holding a
-- weapon costs nothing per frame. A client moves the fingers on top of that with their Transforms.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HandPose = require(ReplicatedStorage.Shared.Logic.HandPose)
local Hands = require(ReplicatedStorage.Shared.Data.Hands)

local HandJoints = {}

export type Shape = "Open" | "Fist"
export type Side = "ArmR" | "ArmL"

type Finger = { digit: Hands.Digit, joints: { Motor6D } }
export type Hand = {
	side: number, -- 1 for the left hand, whose palm faces +X; -1 for the right
	radius: number, -- of what it holds
	fingers: { Finger },
	shape: Shape?, -- as last posed
	amount: number,
}

-- How thick the grip that hand holds on `weapon` is.
local function radiusOf(weapon: string, name: Side): number
	local own = Hands.WEAPONS[weapon]
	return if own == nil then Hands.RADIUS elseif name == "ArmR" then own.right else own.left
end

-- The turn of a digit's joint in `pose`, from hanging straight.
local function turn(pose: HandPose.Pose, index: number, side: number): CFrame
	local bend = CFrame.Angles(0, 0, side * pose.bends[index])
	return if index == 1 and pose.splay ~= 0 then CFrame.Angles(pose.splay, 0, 0) * bend else bend
end

-- Whether `joint` moves a finger.
function HandJoints.moves(joint: Instance): boolean
	return string.match(joint.Name, "%dJoint$") ~= nil
end

-- Reads the hand of the arm model `arm`, or nil for one without fingers (or not all here yet).
function HandJoints.read(arm: Instance, name: Side, weapon: string): Hand?
	local fingers: { Finger } = {}
	for _, digit in Hands.DIGITS do
		local joints: { Motor6D } = {}
		for index in digit.lengths do
			local joint = arm:FindFirstChild(`{digit.name}{index}Joint`, true)
			if joint == nil or not joint:IsA("Motor6D") then
				return nil
			end
			joints[index] = joint
		end
		table.insert(fingers, { digit = digit, joints = joints })
	end
	return {
		side = if name == "ArmL" then 1 else -1,
		radius = radiusOf(weapon, name),
		fingers = fingers,
		shape = nil,
		amount = 0,
	}
end

-- Closes the fingers around the weapon's grip for good. Only once, on a hand as its model is saved.
function HandJoints.hold(hand: Hand)
	for _, finger in hand.fingers do
		local pose = HandPose.grip(finger.digit, hand.radius)
		for index, joint in finger.joints do
			joint.C0 *= turn(pose, index, hand.side)
		end
	end
end

-- Moves a hand that holds its grip `amount` of the way to `shape`.
function HandJoints.pose(hand: Hand, shape: Shape, amount: number)
	if hand.amount == amount and (amount == 0 or hand.shape == shape) then
		return
	end
	hand.shape, hand.amount = shape, amount
	for _, finger in hand.fingers do
		local held = HandPose.grip(finger.digit, hand.radius)
		local target = if shape == "Fist" then HandPose.fist(finger.digit) else HandPose.open(finger.digit)
		local pose = HandPose.between(held, target, amount)
		for index, joint in finger.joints do
			joint.Transform = turn(held, index, hand.side):Inverse() * turn(pose, index, hand.side)
		end
	end
end

return HandJoints
