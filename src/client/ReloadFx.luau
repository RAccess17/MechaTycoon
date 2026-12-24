--!strict
-- Draws a weapon's reload (Data/Reloads) on one Frame, another's or the cockpit's copy: where the left hand goes,
-- how the weapon is held, its barrels breaking open and its magazine leaving and coming back.
-- And what the weapon's own motors do: its magazine drawn in, its belt, its bolt.
-- MechaFxController runs it and moves the arms with what it returns.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FallingPieces = require(script.Parent.FallingPieces)
local ReloadMotion = require(ReplicatedStorage.Shared.Logic.ReloadMotion)
local Reloads = require(ReplicatedStorage.Shared.Data.Reloads)

local ReloadFx = {}

type Auto = { data: Reloads.Auto, joint: Motor6D, parts: { BasePart } }

export type State = {
	data: Reloads.Reload,
	scale: number, -- the weapon's, its body's armScale
	magazine: Motor6D?,
	action: Motor6D?,
	hinge: CFrame, -- where the action turns, from the grip
	parts: { BasePart }, -- the magazine's
	hidden: { [any]: boolean }, -- what is unseen now: `parts`, or an Auto's
	autos: { Auto },
	thrown: boolean, -- this reload's magazine has fallen: a correction may take the reload back a little
	t: number?, -- as last drawn; nil with nothing going on
}
-- `carry` moves the weapon from where it is held; `hand` is where the left hand goes, from the grip, nil on it.
export type Pose = { carry: CFrame, hand: CFrame?, open: number, knocked: boolean, motor: number }

local SPIN = 3.5 -- radians a second an old magazine leaves turning at
-- From its own cockpit it also goes forward and up, or it would fall out of the view at once.
local INSIDE_THROW = Vector3.new(-4, 9, -15)

local function vector(way: { read x: number, read y: number, read z: number }): Vector3
	return Vector3.new(way.x, way.y, way.z)
end

-- What rides on a part of the weapon's rig: welded to it in the model, and by ViewmodelController in the
-- cockpit's copy.
local function riders(weapon: Model, holder: BasePart?): { BasePart }
	local parts: { BasePart } = {}
	for _, weld in if holder then weapon:GetDescendants() else {} do
		if weld:IsA("WeldConstraint") or weld:IsA("Weld") then
			local other = if weld.Part0 == holder then weld.Part1 elseif weld.Part1 == holder then weld.Part0 else nil
			if other then
				table.insert(parts, other)
			end
		end
	end
	return parts
end

function ReloadFx.new(weapon: Model, id: string, scale: number): State?
	local data = Reloads.WEAPONS[id]
	local root = weapon.PrimaryPart
	local grip = root and root:FindFirstChild("Montaje")
	if data == nil or grip == nil or not grip:IsA("Attachment") then
		return nil
	end
	local magazine, action = weapon:FindFirstChild("MagazineJoint", true), weapon:FindFirstChild("ActionJoint", true)
	local autos: { Auto } = {}
	for _, auto in data.autos do
		local joint = weapon:FindFirstChild(auto.joint, true)
		if joint and joint:IsA("Motor6D") then
			table.insert(autos, { data = auto, joint = joint, parts = riders(weapon, joint.Part1) })
		end
	end
	return {
		data = data,
		scale = scale,
		magazine = if magazine and magazine:IsA("Motor6D") then magazine else nil,
		action = if action and action:IsA("Motor6D") then action else nil,
		hinge = if action and action:IsA("Motor6D") then grip.CFrame:Inverse() * action.C0 else CFrame.identity,
		parts = riders(weapon, if magazine and magazine:IsA("Motor6D") then magazine.Part1 else nil),
		hidden = {},
		autos = autos,
		thrown = false,
		t = nil,
	}
end

-- A spot in the frame the hand's grip has (Attachment Apoyo): X out of the palm, -Z along the fingers.
local function spotFrame(state: State, name: string, shift: CFrame, foregrip: CFrame, hip: CFrame?): CFrame
	if name == Reloads.GRIP then
		return shift * foregrip
	elseif name == Reloads.HIP and hip then
		return hip
	end
	local spot = state.data.spots[name]
	local palm = vector(spot.palm).Unit
	local back = -vector(spot.fingers)
	back = (back - palm * back:Dot(palm)).Unit
	return CFrame.fromMatrix(vector(spot.at) * state.scale, palm, back:Cross(palm), back)
end

local function hide(state: State, parts: { BasePart }, hidden: boolean)
	if (state.hidden[parts] == true) ~= hidden then
		state.hidden[parts] = hidden
		for _, part in parts do
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

-- Where something is between its keys, studs of the drawn weapon.
local function placed(state: State, keys: { Reloads.Placed }, t: number): CFrame
	local a, b, k = ReloadMotion.between(keys, t)
	local function mix(field: string): number
		return (a :: any)[field] + ((b :: any)[field] - (a :: any)[field]) * k
	end
	return CFrame.new(Vector3.new(mix("x"), mix("y"), mix("z")) * state.scale)
		* CFrame.fromEulerAnglesYXZ(math.rad(mix("pitch")), math.rad(mix("yaw")), math.rad(mix("roll")))
end

-- The old magazine falls to the ground.
local function throw(state: State, weapon: CFrame, inside: boolean)
	local parts: { BasePart } = {}
	for _, part in state.parts do
		if part.Transparency < 1 then
			table.insert(parts, part)
		end
	end
	local speed = vector(state.data.throw) + (if inside then INSIDE_THROW else Vector3.zero)
	FallingPieces.drop(
		parts,
		weapon:VectorToWorldSpace(speed * state.scale),
		weapon:VectorToWorldSpace(Vector3.new(-1, 0.4, 0.6).Unit * SPIN)
	)
end

-- Puts everything back in its place, as with no reload.
local function rest(state: State)
	if state.t ~= nil then
		state.t = nil
		hide(state, state.parts, false)
		for _, auto in state.autos do
			hide(state, auto.parts, false)
			auto.joint.Transform = CFrame.identity
		end
		if state.magazine then
			state.magazine.Transform = CFrame.identity
		end
		if state.action then
			state.action.Transform = CFrame.identity
		end
	end
end

-- Draws the reload `t` of the way through, 0 to 1, one of `seconds`; nil with none. `foregrip`: the left hand's
-- place on the weapon, from the grip. `weapon`: the grip in the world, as last drawn. `inside`: the cockpit's copy;
-- `quiet`: a Frame nobody sees, whose magazine need not fall. `hip`: where the hand takes the new magazine from,
-- from the grip, on a Frame seen whole; the cockpit's copy takes it from under the view. Returns nil with no reload.
function ReloadFx.step(
	state: State,
	t: number?,
	seconds: number,
	foregrip: CFrame,
	weapon: CFrame,
	inside: boolean,
	quiet: boolean,
	hip: CFrame?
): Pose?
	if t == nil then
		rest(state)
		return nil
	end
	local data = state.data
	local last = state.t or 0
	state.t = t
	local shift = CFrame.identity -- what its open barrels do to all that hangs from them
	local function open(at: number): CFrame
		local degrees = if data.action then ReloadMotion.value(data.action, at) else 0
		return state.hinge * CFrame.Angles(-math.rad(degrees), 0, 0) * state.hinge:Inverse()
	end
	if state.action and data.action then
		shift = open(t)
		state.action.Transform = CFrame.Angles(-math.rad(ReloadMotion.value(data.action, t)), 0, 0)
	end

	local from, to, alpha = ReloadMotion.between(data.hand, t)
	local hand =
		spotFrame(state, from.spot, shift, foregrip, hip):Lerp(spotFrame(state, to.spot, shift, foregrip, hip), alpha)
	local onGrip = from.spot == Reloads.GRIP and (to.spot == Reloads.GRIP or alpha == 0)

	if t < data.drop then
		state.thrown = false
	elseif t >= data.out and not state.thrown then
		state.thrown = true
		-- Seen from the middle on, there is no old one to see fall.
		if last < data.out and last > 0 and not quiet then
			throw(state, weapon, inside)
		end
	end
	hide(state, state.parts, t >= data.out and t < data.take)
	if state.magazine then
		-- In the hand it goes with it, to where it lets go; from there the weapon draws it in.
		local short = vector(data.short) * state.scale
		local left = math.clamp((data.locked - t) / (data.locked - data.home), 0, 1)
		state.magazine.Transform = if t < data.take
			then CFrame.new(short * math.clamp((t - data.drop) / (data.out - data.drop), 0, 1))
			elseif t < data.home then shift:Inverse()
				* hand
				* spotFrame(state, data.seat, shift, foregrip):Inverse()
				* open(data.home)
				* CFrame.new(short)
			else CFrame.new(short * left)
	end
	for _, auto in state.autos do
		auto.joint.Transform = placed(state, auto.data.keys, t)
		local gone, back = auto.data.gone, auto.data.back
		if gone and back then
			hide(state, auto.parts, t >= gone and t < back)
		end
	end

	local ring = ReloadMotion.ring(data, t, seconds)
	local held = if inside
		then placed(state, data.weapon, t)
		else CFrame.new():Lerp(
			placed(state, { data.outside }, t),
			math.clamp(math.min(t / data.raised, (1 - t) / (1 - data.lowers)), 0, 1)
		)
	local carry = held
		* CFrame.new(0, 0, Reloads.KNOCK.back * ring * state.scale)
		* CFrame.Angles(math.rad(Reloads.KNOCK.pitch) * ring, 0, 0)
	return {
		carry = carry,
		hand = if onGrip and state.action == nil then nil else hand,
		open = ReloadMotion.value(data.open, t),
		motor = if data.motor then ReloadMotion.value(data.motor, t) else 0,
		knocked = ReloadMotion.knocks(data, t) > ReloadMotion.knocks(data, last),
	}
end

return ReloadFx
