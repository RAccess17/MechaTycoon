--!strict
-- The laser pointer that comes down on the cockpit's arm for a Shoulder weapon that lobs its shells, in place of the
-- weapon, which stays on the back and fires from there (RAccess17, 2026-12-24). Its lights are the weapon's:
-- one for each shell left. MortarSightController draws its beam and the hologram where the next one lands.

local Designator = {}

local STEEL = Color3.fromHex("4A4F55")
local DARK = Color3.fromHex("1E2124")
local PIPE = Color3.fromHex("8A9096")
local ACCENT = Color3.fromHex("D9A43A")
local LIGHT = Color3.fromHex("FF8A3D")

type Piece = { name: string, size: Vector3, at: CFrame, color: Color3, glow: boolean?, round: boolean? }

local ALONG = CFrame.Angles(0, math.pi / 2, 0) -- a cylinder's length is X

-- From its middle, its light going to -Z. The lamps are on its back, which faces the pilot.
local PIECES: { Piece } = {
	{ name = "Body", size = Vector3.new(1.3, 1.1, 2.2), at = CFrame.new(0, 0, 0.3), color = STEEL },
	{ name = "Back", size = Vector3.new(1.05, 0.85, 0.5), at = CFrame.new(0, 0, 1.6), color = DARK },
	{ name = "Hood", size = Vector3.new(1.1, 1, 1), at = CFrame.new(0, 0, -1.3) * ALONG, color = DARK, round = true },
	{
		name = "Lens",
		size = Vector3.new(0.1, 0.6, 0.6),
		at = CFrame.new(0, 0, -1.84) * ALONG,
		color = LIGHT,
		glow = true,
		round = true,
	},
	{ name = "Rail", size = Vector3.new(0.5, 0.25, 2.6), at = CFrame.new(0, -0.66, 0.1), color = DARK },
	{
		name = "Coolant",
		size = Vector3.new(2, 0.3, 0.3),
		at = CFrame.new(0.78, -0.2, 0.3) * ALONG,
		color = PIPE,
		round = true,
	},
	{ name = "Band", size = Vector3.new(1.36, 1.16, 0.2), at = CFrame.new(0, 0, -0.65), color = ACCENT },
	{ name = "Lamp1", size = Vector3.new(0.2, 0.42, 0.1), at = CFrame.new(-0.3, 0, 1.86), color = LIGHT, glow = true },
	{ name = "Lamp2", size = Vector3.new(0.2, 0.42, 0.1), at = CFrame.new(0, 0, 1.86), color = LIGHT, glow = true },
	{ name = "Lamp3", size = Vector3.new(0.2, 0.42, 0.1), at = CFrame.new(0.3, 0, 1.86), color = LIGHT, glow = true },
}

Designator.LENS = Vector3.new(0, 0, -1.9)
Designator.HOLD = { x = -0.6, y = 0.2, z = 0.5 } -- where the arm takes it

-- Its parts and where each goes from its middle.
function Designator.build(scale: number): ({ BasePart }, { CFrame })
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	for _, piece in PIECES do
		local part = Instance.new("Part")
		part.Name = piece.name
		part.Shape = if piece.round then Enum.PartType.Cylinder else Enum.PartType.Block
		part.Size = piece.size * scale
		part.Color = piece.color
		part.Material = if piece.glow then Enum.Material.Neon else Enum.Material.Metal
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		table.insert(parts, part)
		table.insert(offsets, CFrame.new(piece.at.Position * scale) * piece.at.Rotation)
	end
	return parts, offsets
end

return Designator
