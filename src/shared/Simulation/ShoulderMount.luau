--!strict
-- Where the Shoulder weapon sits on its joint (ShoulderMount, FrameBuilder), from folded on the back to over
-- the shoulder (Data/ShoulderStow). Each client moves it on every Frame (MechaFxController) and FrameBuilder
-- folds it on a Frame that only stands there.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShoulderStow = require(ReplicatedStorage.Shared.Data.ShoulderStow)
local WeaponPoses = require(ReplicatedStorage.Shared.Data.WeaponPoses)

local ShoulderMount = {}

local LAMP_ON = Color3.fromHex("FF8A3D")
local LAMP_OFF = Color3.fromHex("1E2124")

-- The joint's Transform. `out`: 0 folded, 1 up to fire, already eased. `kick`: studs jumped back.
function ShoulderMount.at(chassisId: string, shoulderId: string, scale: number, out: number, kick: number): CFrame
	local fold = ShoulderStow.FOLDS[shoulderId]
	local lift = WeaponPoses.LAUNCHER_LIFT * scale
	if fold == nil then
		return CFrame.new(0, lift * out, kick)
	end
	local behind = ShoulderStow.BEHIND[chassisId] or 0
	if fold.fixed then
		-- Folded, its barrel looks straight up: it jumps down.
		return CFrame.new(0, -fold.drop - kick, behind) * CFrame.Angles(math.rad(fold.pitch), 0, 0)
	end
	local risen = math.min(out * ShoulderStow.RISE, 1)
	return CFrame.new(0, -fold.drop + (fold.drop + lift) * risen, behind * (1 - out))
		* CFrame.Angles(math.rad(fold.pitch) * (1 - out), 0, 0)
		* CFrame.new(0, 0, kick)
end

-- The lights of a launcher that has them, Lamp1 up, in order.
function ShoulderMount.lamps(model: Instance): { BasePart }
	local found: { BasePart } = {}
	while true do
		local lamp = model:FindFirstChild(`Lamp{#found + 1}`, true)
		if not (lamp and lamp:IsA("BasePart")) then
			return found
		end
		table.insert(found, lamp)
	end
end

-- Lights the last `lit` of them: the one by the mouth goes out first.
function ShoulderMount.light(lamps: { BasePart }, lit: number)
	for index, lamp in lamps do
		local on = index > #lamps - lit
		lamp.Material = if on then Enum.Material.Neon else Enum.Material.Metal
		lamp.Color = if on then LAMP_ON else LAMP_OFF
	end
end

return ShoulderMount
