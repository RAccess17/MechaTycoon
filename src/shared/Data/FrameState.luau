--!strict
-- The state of a deployed Frame: the attributes of its Root, which Server Authority keeps the same on the
-- server and its pilot's client (Simulation/FrameSimulation). Two limits of the engine, for all of them
-- together: 64 attributes and 1024 bytes. Past either, SetAttribute errors and the Frame's step stops
-- there: it freezes on the server and rubberbands on its pilot's screen (RAccess17, 2026-12-24, as the
-- melee blow's joined). So their names are two letters, and tests/FrameState.spec.luau keeps the worst
-- case under BUDGET. A new one goes here and nowhere else.

local FrameState = {}

FrameState.Attr = table.freeze({
	-- Set by the server when the Frame is built
	System = "sy", -- part id; none with the slot empty
	Chassis = "ch", -- part id
	Weight = "wt",
	Weapon = "wp", -- part id
	Modules = "mo", -- this mission's (Logic/Modules); none outside one
	-- Simulation state
	VelX = "vx", -- planned horizontal velocity, studs/s
	VelZ = "vz",
	Charges = "dc",
	Recharge = "dr", -- seconds toward the next charge
	DashLeft = "dl", -- seconds of dash remaining
	DashAge = "da", -- seconds since the dash started (damage reduction window)
	DashX = "dx", -- dash velocity
	DashZ = "dz",
	RunDash = "rd", -- the current dash is a run-dash
	Buffer = "db", -- seconds a dash press stays queued
	RunTime = "rt", -- seconds at full run speed
	Running = "ru",
	Stabilize = "st", -- seconds of post-run-dash stabilization left
	AirLock = "al", -- seconds after a jump before the ground controller may take over
	DashWas = "dw", -- previous frame's Dash input, for edge detection
	JumpWas = "jw",
	-- Weapon state
	Ammo = "am",
	FireCd = "fc", -- seconds until the next shot may fire
	Reload = "re", -- seconds of reload left
	Bloom = "bl", -- degrees firing has opened its cone (Weapon.State)
	Spin = "sp", -- 0 to 1, a rotary weapon's barrels (Weapon.State)
	Shots = "sh", -- shots fired since deploy; also the shot's id and spread seed
	AimPitch = "ap", -- radians, up positive: the pilot's vertical aim, for the body's pose
	ReloadWas = "rw",
	Ease = "es", -- at ease: its pilot lowered the weapon (WeaponPoses.EASE_HOLD)
	EaseHeld = "eh", -- seconds Reload has been down with nothing to reload
	AimIn = "ai", -- seconds until the lowered weapon is aimed again (Weapon.aimIn)
	-- Tactical and Shoulder (Data/Abilities)
	Tactical = "ta", -- part id, set by the server
	Shoulder = "so", -- part id, set by the server
	TacCd = "tc", -- seconds until it can be used again
	TacLeft = "tl", -- seconds it still acts, the left arm up
	TacUses = "tu", -- times used since deploy; also the use's id
	TacWas = "tw",
	Cloak = "cl", -- seconds its camouflage still lasts, its rise included
	ShoCd = "sc",
	ShoCharge = "sg", -- seconds until a charging one fires
	ShoLeft = "sl", -- seconds the launcher still stays out after firing
	ShoUses = "su",
	ShoWas = "sw",
	-- The melee blow (Data/Melee)
	Melee = "ml", -- seconds it still lasts
	MeleeYaw = "my", -- radians, the heading it goes to
	MeleeBroken = "mb", -- a shove cut it: only its recovery is left
	MeleeUses = "mu", -- since deploy
	MeleeWas = "mw",
	-- A shove along the ground (Ability.shoveSpeed): the Repulsor's, on its user or on a rival
	ShoveX = "px", -- direction times distance, studs
	ShoveZ = "pz",
	ShoveTime = "pt",
	ShoveLeft = "pl",
	-- Deploy
	Arriving = "ar", -- dropping from the sky until it touches the ground (Data/Deploy)
})
local Attr = FrameState.Attr

-- What each holds: a flag, a text or, any other, a number.
FrameState.FLAGS = table.freeze({
	[Attr.RunDash] = true,
	[Attr.Running] = true,
	[Attr.DashWas] = true,
	[Attr.JumpWas] = true,
	[Attr.ReloadWas] = true,
	[Attr.Ease] = true,
	[Attr.TacWas] = true,
	[Attr.ShoWas] = true,
	[Attr.MeleeBroken] = true,
	[Attr.MeleeWas] = true,
	[Attr.Arriving] = true,
}) :: { [string]: true }
FrameState.TEXTS = table.freeze({
	[Attr.System] = true,
	[Attr.Chassis] = true,
	[Attr.Weapon] = true,
	[Attr.Modules] = true,
	[Attr.Tactical] = true,
	[Attr.Shoulder] = true,
}) :: { [string]: true }

FrameState.MOST = 64 -- attributes
FrameState.LIMIT = 1024 -- bytes
FrameState.BUDGET = 940 -- bytes: room for what is still to come before the limit

-- Bytes one takes, as the engine counts them (measured in Studio, 2026-12-24).
function FrameState.bytes(name: string, value: boolean | number | string): number
	if type(value) == "string" then
		return #name + 10 + #value
	end
	return #name + (if type(value) == "boolean" then 7 else 14)
end

return table.freeze(FrameState)
