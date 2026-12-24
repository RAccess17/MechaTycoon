--!strict
-- Frame movement under Server Authority (docs/combate-controles.md, "Movimiento del
-- Armazón" and "Red"). Bound with RunService:BindToSimulation() on both sides: the server
-- steps every Frame; the client predicts only its own. The rules are the pure functions in
-- Logic/Movement; this module reads inputs and the camera, keeps state in attributes on the
-- Frame's Root (so rollback restores it) and drives the ControllerManager.
-- Inside the simulation: no Destroy, time() only, attributes only on predicted instances.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require("../Data/Abilities")
local Ability = require("../Logic/Ability")
local CockpitCamera = require("../Data/CockpitCamera")
local CombatInputs = require("./CombatInputs")
local Deploy = require("../Data/Deploy")
local Destruction = require("../Data/Destruction")
local Frames = require("../Frames")
local Locomotion = require("../Data/Locomotion")
local MechaParts = require("../Data/MechaParts")
local Melee = require("../Logic/Melee")
local MeleeData = require("../Data/Melee")
local Modules = require("../Logic/Modules")
local Movement = require("../Logic/Movement")
local Pilots = require("../Pilots")
local Shield = require("../Logic/Shield")
local ShieldData = require("../Data/Shield")
local ShotGroups = require("./ShotGroups")
local Systems = require("../Data/Systems")
local Weapon = require("../Logic/Weapon")
local WeaponPoses = require("../Data/WeaponPoses")
local Weapons = require("../Data/Weapons")

type Pilot = Pilots.Pilot

local FrameSimulation = {}

-- Attribute names on the Root part (short, well under the 64-attribute limit).
FrameSimulation.Attr = table.freeze({
	-- Set by the server when the Frame is built
	System = "System", -- part id; none with the slot empty
	Chassis = "Chassis", -- part id
	Weight = "Weight",
	Weapon = "Weapon", -- part id
	Modules = "Modules", -- this mission's (Logic/Modules); none outside one
	-- Simulation state
	VelX = "VelX", -- planned horizontal velocity, studs/s
	VelZ = "VelZ",
	Charges = "DashCharges",
	Recharge = "DashRecharge", -- seconds toward the next charge
	DashLeft = "DashLeft", -- seconds of dash remaining
	DashAge = "DashAge", -- seconds since the dash started (damage reduction window)
	DashX = "DashX", -- dash velocity
	DashZ = "DashZ",
	RunDash = "RunDash", -- the current dash is a run-dash
	Buffer = "DashBuffer", -- seconds a dash press stays queued
	RunTime = "RunTime", -- seconds at full run speed
	Running = "Running",
	Stabilize = "Stabilize", -- seconds of post-run-dash stabilization left
	AirLock = "AirLock", -- seconds after a jump before the ground controller may take over
	DashWas = "DashWas", -- previous frame's Dash input, for edge detection
	JumpWas = "JumpWas",
	-- Weapon state
	Ammo = "Ammo",
	FireCd = "FireCd", -- seconds until the next shot may fire
	Reload = "Reload", -- seconds of reload left
	Spin = "Spin", -- 0 to 1, a rotary weapon's barrels (Weapon.State)
	Shots = "Shots", -- shots fired since deploy; also the shot's id and spread seed
	AimPitch = "AimPitch", -- radians, up positive: the pilot's vertical aim, for the body's pose
	ReloadWas = "ReloadWas",
	AimIn = "AimIn", -- seconds until the lowered weapon is aimed again (Weapon.aimIn)
	-- Tactical and Shoulder (Data/Abilities)
	Tactical = "Tactical", -- part id, set by the server
	Shoulder = "Shoulder", -- part id, set by the server
	TacCd = "TacCd", -- seconds until it can be used again
	TacLeft = "TacLeft", -- seconds it still acts, the left arm up
	TacUses = "TacUses", -- times used since deploy; also the use's id
	TacWas = "TacWas",
	Cloak = "Cloak", -- seconds its camouflage still lasts, its rise included
	ShoCd = "ShoCd",
	ShoCharge = "ShoCharge", -- seconds until a charging one fires
	ShoLeft = "ShoLeft", -- seconds the launcher still stays out after firing
	ShoUses = "ShoUses",
	ShoWas = "ShoWas",
	-- The melee blow (Data/Melee)
	Melee = "Melee", -- seconds it still lasts
	MeleeCd = "MeleeCd", -- seconds until another
	MeleeUses = "MeleeUses", -- since deploy
	MeleeWas = "MeleeWas",
	-- A shove along the ground (Ability.shoveSpeed): the Repulsor's, on its user or on a rival
	ShoveX = "ShoveX", -- direction times distance, studs
	ShoveZ = "ShoveZ",
	ShoveTime = "ShoveTime",
	ShoveLeft = "ShoveLeft",
	-- Deploy
	Arriving = "Arriving", -- dropping from the sky until it touches the ground (Data/Deploy)
})
local Attr = FrameSimulation.Attr

-- On the pilot, written by the server (CombatService): what its energy shield still takes. At 0 it is
-- broken and comes down.
FrameSimulation.GUARD = "Guard"
FrameSimulation.NO_COOLDOWN = "DevNoCooldown" -- on the pilot, development room only

local MIN_SPEED = 0.05
local SHOT_ID_RANGE = 65536 -- shot ids travel as u16

export type ShotListener = (player: Pilot, shot: number, origin: Vector3, direction: Vector3) -> ()
-- Server only: told of every shot the simulation fires, on the frame it fires.
local shotListener: ShotListener? = nil
export type AbilitySlot = "Tactical" | "Shoulder"
export type AbilityListener = (player: Pilot, slot: AbilitySlot, partId: string, use: number) -> ()
-- Server only: told of every ability that acts, on the frame it does.
local abilityListener: AbilityListener? = nil
export type LandListener = (player: Pilot, at: Vector3) -> ()
-- Server only: told when a dropping Frame touches the ground.
local landListener: LandListener? = nil
export type MeleeListener = (player: Pilot) -> ()
-- Server only: told of every melee blow, on the step it lands.
local meleeListener: MeleeListener? = nil
local JUMP_AIR_LOCK = 0.2

-- Server only: the bots' hands, by bot (setVirtual).
local virtual: { [Pilot]: CombatInputs.Virtual } = {}

-- Server only. Gives a bot its hands; nil takes them away. The table is read on every step.
function FrameSimulation.setVirtual(pilot: Pilot, inputs: CombatInputs.Virtual?)
	virtual[pilot] = inputs
end

-- Where a pilot looks: the camera that travels with a player's inputs, or a bot's own.
function FrameSimulation.lookOf(pilot: Pilot): CFrame
	local inputs = virtual[pilot]
	if inputs then
		return inputs.look
	end
	return (pilot :: Player):GetCameraState().CFrame
end

type FrameParts = {
	root: BasePart,
	manager: ControllerManager,
	ground: GroundController,
	air: AirController,
	sensor: ControllerPartSensor,
}

local function frameParts(character: Model?): FrameParts?
	if character == nil then
		return nil
	end
	local root = character.PrimaryPart
	local manager = character:FindFirstChildOfClass("ControllerManager")
	if root == nil or manager == nil then
		return nil
	end
	local ground = manager:FindFirstChildOfClass("GroundController")
	local air = manager:FindFirstChildOfClass("AirController")
	local sensor = manager.GroundSensor
	if ground == nil or air == nil or sensor == nil or not sensor:IsA("ControllerPartSensor") then
		return nil
	end
	return { root = root, manager = manager, ground = ground, air = air, sensor = sensor }
end

local function number(root: BasePart, name: string): number
	local value = root:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- Whether a Frame's weapon is down, from its attributes (Weapon.lowered): for the pose drawn
-- on every client and the server's hitboxes. The simulation decides it from the same values.
function FrameSimulation.weaponLowered(root: BasePart): boolean
	return FrameSimulation.weaponCarried(root) or Weapon.lowered(false, false, 0, FrameSimulation.acting(root))
end

-- Whether the left arm is up for the Tactical now, and whether the Shoulder's launcher is out.
function FrameSimulation.tacticalBusy(root: BasePart): boolean
	return number(root, Attr.TacLeft) > 0
end

-- The camouflage this Frame carries, whether it is up now, risen, and whether it hides the Frame from
-- `from`: up close it hides nothing.
function FrameSimulation.cloakOf(root: BasePart): Abilities.Cloak?
	local ability = Abilities[root:GetAttribute(Attr.Tactical) :: string]
	return ability and ability.cloak
end

function FrameSimulation.cloaked(root: BasePart): boolean
	local left = number(root, Attr.Cloak)
	local cloak = FrameSimulation.cloakOf(root)
	return cloak ~= nil and left > 0 and left <= cloak.time
end

function FrameSimulation.hides(root: BasePart, from: Vector3): boolean
	local cloak = FrameSimulation.cloakOf(root)
	return cloak ~= nil and FrameSimulation.cloaked(root) and (root.Position - from).Magnitude > cloak.reach
end

-- The energy shield this Frame carries, whether it is up now, and where it stands when it is.
function FrameSimulation.guardOf(root: BasePart): Abilities.Guard?
	local ability = Abilities[root:GetAttribute(Attr.Tactical) :: string]
	return ability and ability.guard
end

function FrameSimulation.guarding(root: BasePart): boolean
	return FrameSimulation.tacticalBusy(root) and FrameSimulation.guardOf(root) ~= nil
end

function FrameSimulation.guardFrame(root: CFrame, guard: Abilities.Guard): CFrame
	return root * CFrame.new(0, guard.up, -guard.ahead)
end

function FrameSimulation.shoulderBusy(root: BasePart): boolean
	return number(root, Attr.ShoCharge) > 0 or number(root, Attr.ShoLeft) > 0
end

-- The melee blow of this Frame's chassis, and whether it is in the middle of one.
function FrameSimulation.blowOf(root: BasePart): MeleeData.Blow?
	local chassis = MechaParts[root:GetAttribute(Attr.Chassis) :: string]
	return chassis and chassis.chassisClass and MeleeData.BLOWS[chassis.chassisClass]
end

function FrameSimulation.striking(root: BasePart): boolean
	return number(root, Attr.Melee) > 0
end

-- Whether an ability or a blow keeps the weapon away.
function FrameSimulation.acting(root: BasePart): boolean
	return FrameSimulation.tacticalBusy(root) or FrameSimulation.shoulderBusy(root) or FrameSimulation.striking(root)
end

-- Whether it is down because of how the Frame moves: running, a run-dash or its stabilization. From
-- its own cockpit it then hangs in Rest; for an ability it leaves the view instead (MechaFx).
function FrameSimulation.weaponCarried(root: BasePart): boolean
	local dashLeft = root:GetAttribute(Attr.DashLeft)
	local stabilize = root:GetAttribute(Attr.Stabilize)
	return Weapon.lowered(
		root:GetAttribute(Attr.Running) == true,
		type(dashLeft) == "number" and dashLeft > 0 and root:GetAttribute(Attr.RunDash) == true,
		if type(stabilize) == "number" then stabilize else 0
	)
end

-- What a Frame's System and its mission Modules change, together.
local effects: { [string]: Modules.Effects } = {}
function FrameSimulation.systemOf(root: BasePart): Modules.Effects
	local system, modules = root:GetAttribute(Attr.System), root:GetAttribute(Attr.Modules)
	local key = `{system}|{modules}`
	local found = effects[key]
	if found == nil then
		found = Modules.effects(Systems.of(system), Modules.parse(modules))
		effects[key] = found
	end
	return found
end

-- A Frame's whole shield and hull.
function FrameSimulation.integrityOf(root: BasePart): (number, number)
	local chassis = MechaParts[root:GetAttribute(Attr.Chassis) :: string]
	local changed = FrameSimulation.systemOf(root)
	return Shield.split(
		(chassis and chassis.integrity or 0) * changed.hull,
		chassis and chassis.shieldShare or ShieldData.SHARE,
		changed.shield
	)
end

-- The weapon a Frame carries, with what its Modules do to its magazine and its reload.
local weapons: { [string]: Weapons.Weapon } = {}
function FrameSimulation.weaponOf(root: BasePart): Weapons.Weapon?
	local id = root:GetAttribute(Attr.Weapon) :: string
	local weapon = Weapons[id]
	local modules = root:GetAttribute(Attr.Modules)
	if weapon == nil or modules == nil then
		return weapon
	end
	local key = `{id}|{modules}`
	local found = weapons[key]
	if found == nil then
		local changed = FrameSimulation.systemOf(root)
		found = table.clone(weapon)
		found.magazine = math.floor(weapon.magazine * changed.magazine + 0.5)
		found.reloadTime = weapon.reloadTime * changed.reload
		weapons[key] = found
	end
	return found
end

-- Final movement stats for a Frame, from the part ids and weight the server wrote.
function FrameSimulation.statsFor(root: BasePart): Movement.Stats?
	local chassis = MechaParts[root:GetAttribute(Attr.Chassis) :: string]
	local weight = root:GetAttribute(Attr.Weight)
	if chassis == nil or chassis.chassisClass == nil then
		return nil
	end
	if type(weight) ~= "number" then
		return nil
	end
	return Movement.stats(Locomotion.Chassis[chassis.chassisClass], weight, FrameSimulation.systemOf(root))
end

local function flat(vector: Vector3): Vector3
	local v = Vector3.new(vector.X, 0, vector.Z)
	return if v.Magnitude > 1e-4 then v.Unit else Vector3.zero
end

-- Line of sight sees the world only, never a Frame (ShotGroups).
local sightParams = ShotGroups.params(ShotGroups.SIGHT)

-- The cockpit eye: the Vista on the Root, or `wanted` near it (the camera leads it by the
-- velocity), pulled back so it never enters a wall. The Vista sits ahead of the solid Root, so
-- pressed against a wall it would be inside it; the ray comes from the middle of the Root at the
-- eye's height, which collides with the world and so is never inside a wall, and the eye stops
-- CockpitCamera.EYE_CLEARANCE short of whatever it meets. The camera and the shot ray both
-- start here, on the client and on the server.
function FrameSimulation.eye(root: BasePart, wanted: Vector3?): Vector3
	local vista = root:FindFirstChild("Vista")
	if not (vista and vista:IsA("Attachment")) then
		return root.Position
	end
	local target = wanted or vista.WorldPosition
	local anchor = root.CFrame:PointToWorldSpace(Vector3.new(0, vista.Position.Y, 0))
	local reach = target - anchor
	local length = reach.Magnitude
	if length < 1e-4 then
		return target
	end
	local clearance = CockpitCamera.EYE_CLEARANCE
	local hit = Workspace:Raycast(anchor, reach * ((length + clearance) / length), sightParams)
	if hit == nil then
		return target
	end
	return anchor + reach * (math.max(hit.Distance - clearance, 0) / length)
end

-- Whether a Frame is dashing now.
function FrameSimulation.dashing(root: BasePart): boolean
	return number(root, Attr.DashLeft) > 0
end

-- Where a shot starts and where it goes: from the cockpit eye (the crosshair is at the center
-- of the screen), along the camera's aim plus this shot's spread. The Rifle's muzzle converges
-- on that line, so validation only needs this ray.
function FrameSimulation.shotRay(root: BasePart, look: CFrame, shot: number, spread: number): (Vector3, Vector3)
	local origin = FrameSimulation.eye(root)
	local yaw, pitch = Weapon.spreadOffset(shot, spread)
	local direction = (look.Rotation * CFrame.Angles(pitch, yaw, 0)).LookVector
	return origin, direction
end

-- The ray of a shotgun's pellet, off its shot's `direction`.
function FrameSimulation.pelletRay(direction: Vector3, shot: number, index: number, count: number, spread: number)
	local yaw, pitch = Weapon.pelletOffset(shot, index, count, spread)
	return (CFrame.lookAlong(Vector3.zero, direction) * CFrame.Angles(pitch, yaw, 0)).LookVector
end

local function stepWeapon(
	player: Pilot,
	frame: FrameParts,
	context: Instance | CombatInputs.Virtual,
	look: CFrame,
	lowered: boolean,
	down: boolean,
	dt: number
)
	local root = frame.root
	local weapon = FrameSimulation.weaponOf(root)
	if weapon == nil then
		return
	end
	local reloadDown = not down and CombatInputs.isDown(context, "Reload")
	local reloadPressed = reloadDown and root:GetAttribute(Attr.ReloadWas) ~= true
	root:SetAttribute(Attr.ReloadWas, reloadDown)

	-- Running, a run-dash and its stabilization lower the weapon: the trigger does nothing until
	-- it is aimed again. Reloading still works.
	local aimIn = Weapon.aimIn(number(root, Attr.AimIn), lowered, WeaponPoses.READY_TIME, dt)
	root:SetAttribute(Attr.AimIn, aimIn)
	local state, fired = Weapon.step({
		ammo = number(root, Attr.Ammo),
		cooldown = number(root, Attr.FireCd),
		reload = number(root, Attr.Reload),
		spin = if weapon.spin then number(root, Attr.Spin) else nil,
	}, weapon, not down and aimIn <= 0 and CombatInputs.isDown(context, "Fire"), reloadPressed, dt)
	root:SetAttribute(Attr.Ammo, state.ammo)
	root:SetAttribute(Attr.FireCd, state.cooldown)
	root:SetAttribute(Attr.Reload, state.reload)
	if state.spin then
		root:SetAttribute(Attr.Spin, state.spin)
	end
	if fired then
		local shot = (number(root, Attr.Shots) + 1) % SHOT_ID_RANGE
		root:SetAttribute(Attr.Shots, shot)
		if shotListener then
			local origin, direction = FrameSimulation.shotRay(root, look, shot, Weapon.aimSpread(weapon))
			shotListener(player, shot, origin, direction)
		end
	end
end

-- Shoves a Frame `distance` studs along the flat unit `direction` in `time` seconds, on top of its
-- own movement. The simulation calls it for the user's recoil, the server for a rival's push.
function FrameSimulation.shove(root: BasePart, direction: Vector3, distance: number, time: number)
	root:SetAttribute(Attr.ShoveX, direction.X * distance)
	root:SetAttribute(Attr.ShoveZ, direction.Z * distance)
	root:SetAttribute(Attr.ShoveTime, time)
	root:SetAttribute(Attr.ShoveLeft, time)
end

-- The shove's velocity on this step, and its time running out.
local function stepShove(root: BasePart, dt: number): Vector2
	local left = number(root, Attr.ShoveLeft)
	if left <= 0 then
		return Vector2.zero
	end
	root:SetAttribute(Attr.ShoveLeft, math.max(0, left - dt))
	local way = Vector2.new(number(root, Attr.ShoveX), number(root, Attr.ShoveZ))
	local distance = way.Magnitude
	if distance < 1e-3 then
		return Vector2.zero
	end
	return way / distance * Ability.shoveSpeed(distance, number(root, Attr.ShoveTime), left)
end

type AbilityNames = { was: string, cooldown: string, charge: string?, uses: string }

-- One ability slot: its button, charge and cooldown. Returns the ability on the step it acts.
local function stepAbility(
	player: Pilot,
	root: BasePart,
	context: Instance | CombatInputs.Virtual,
	slot: AbilitySlot,
	names: AbilityNames,
	locked: boolean,
	blocked: boolean,
	dt: number
): Abilities.Ability?
	local partId = root:GetAttribute(if slot == "Tactical" then Attr.Tactical else Attr.Shoulder) :: string
	local ability = Abilities[partId]
	if ability == nil then
		return nil
	end
	local down = not locked and CombatInputs.isDown(context, slot)
	local pressed = down and not blocked and root:GetAttribute(names.was) ~= true
	root:SetAttribute(names.was, down)
	local charge = if names.charge then number(root, names.charge) else 0
	local state, acted =
		Ability.step({ cooldown = number(root, names.cooldown), charge = charge }, ability, pressed, locked, dt)
	if acted then
		local changed = FrameSimulation.systemOf(root)
		state.cooldown *= changed.cooldown * (if slot == "Tactical" then changed.tactical else 1)
	end
	-- In the development room a pilot may ask for no recharges (ZoneService).
	root:SetAttribute(
		names.cooldown,
		if player:GetAttribute(FrameSimulation.NO_COOLDOWN) == true then 0 else state.cooldown
	)
	if names.charge then
		root:SetAttribute(names.charge, state.charge)
	end
	if not acted then
		return nil
	end
	local use = (number(root, names.uses) + 1) % SHOT_ID_RANGE
	root:SetAttribute(names.uses, use)
	if abilityListener then
		abilityListener(player, slot, partId, use)
	end
	return ability
end

local TACTICAL_NAMES: AbilityNames = { was = Attr.TacWas, cooldown = Attr.TacCd, uses = Attr.TacUses }
local SHOULDER_NAMES: AbilityNames =
	{ was = Attr.ShoWas, cooldown = Attr.ShoCd, charge = Attr.ShoCharge, uses = Attr.ShoUses }

-- An energy shield stays up while its button is down, its time lasts and it is not broken. Its cooldown
-- waits, full, until it ends.
local function stepGuard(player: Pilot, root: BasePart, context: Instance | CombatInputs.Virtual, locked: boolean)
	local ability = Abilities[root:GetAttribute(Attr.Tactical) :: string]
	local guard = ability and ability.guard
	local left = number(root, Attr.TacLeft)
	if ability == nil or guard == nil or left <= 0 then
		return
	end
	local held = not locked and CombatInputs.isDown(context, "Tactical")
	local broken = player:GetAttribute(FrameSimulation.GUARD) == 0
	if broken or (not held and ability.hold - left >= guard.least) then
		root:SetAttribute(Attr.TacLeft, 0)
	end
	root:SetAttribute(
		Attr.TacCd,
		if player:GetAttribute(FrameSimulation.NO_COOLDOWN) == true
			then 0
			else ability.cooldown * FrameSimulation.systemOf(root).cooldown * FrameSimulation.systemOf(root).tactical
	)
end

-- The melee blow: its button, its times and the step ahead it takes. Returns whether one begins now.
local function stepMelee(
	player: Pilot,
	root: BasePart,
	context: Instance | CombatInputs.Virtual,
	forward: Vector3,
	locked: boolean,
	barred: boolean,
	dt: number
): boolean
	local blow = FrameSimulation.blowOf(root)
	if blow == nil then
		return false
	end
	local down = not locked and CombatInputs.isDown(context, "Melee")
	local pressed = down and not barred and root:GetAttribute(Attr.MeleeWas) ~= true
	root:SetAttribute(Attr.MeleeWas, down)
	local state, begins, lands = Melee.step(
		{ left = number(root, Attr.Melee), cooldown = number(root, Attr.MeleeCd) },
		blow,
		pressed,
		locked,
		dt
	)
	root:SetAttribute(Attr.Melee, state.left)
	root:SetAttribute(Attr.MeleeCd, state.cooldown)
	if begins then
		root:SetAttribute(Attr.MeleeUses, (number(root, Attr.MeleeUses) + 1) % SHOT_ID_RANGE)
		FrameSimulation.shove(root, forward, blow.lunge, MeleeData.LUNGE_TIME)
	end
	if lands and meleeListener then
		meleeListener(player)
	end
	return begins
end

local function stepFrame(player: Pilot, frame: FrameParts, dt: number)
	local root = frame.root
	local stats = FrameSimulation.statsFor(root)
	local context: (Instance | CombatInputs.Virtual)? = virtual[player]
		or player:FindFirstChild(CombatInputs.CONTEXT_NAME)
	if stats == nil or context == nil then
		return
	end

	-- Inputs. Movement is relative to where the camera looks, flattened to the ground.
	local move = CombatInputs.direction(context, "Move")
	if move.Magnitude > 1 then
		move = move.Unit
	end
	-- A destroyed Frame (Data/Destruction) is shut down: no input reaches it. The server sets the
	-- flag on the Player; the client predicts with it once it replicates.
	local down = player:GetAttribute(Destruction.DOWN) == true
	-- Dropping from the sky (Data/Deploy): no input either, but the pilot can look around.
	local arriving = root:GetAttribute(Attr.Arriving) == true
	local landed = arriving and frame.sensor.SensedPart ~= nil
	if landed then
		arriving = false
		root:SetAttribute(Attr.Arriving, false)
		if landListener then
			landListener(player, root.Position - Vector3.new(0, root.Size.Y / 2 + frame.ground.GroundOffset, 0))
		end
	end
	local locked = down or arriving
	if locked then
		move = Vector2.zero
	end
	-- Behind its shield a Frame only walks (and dashes).
	local runHeld = not locked and not FrameSimulation.guarding(root) and CombatInputs.isDown(context, "Run")
	local triggerHeld = not locked and CombatInputs.isDown(context, "Fire")
	local dashDown = not locked and CombatInputs.isDown(context, "Dash")
	local jumpDown = not locked and CombatInputs.isDown(context, "Jump")
	-- Down, it keeps facing where it fell: the destruction camera orbits the wreck with the
	-- mouse, and the Frame turning and aiming after it spun the wreck around.
	local look = if down then root.CFrame else FrameSimulation.lookOf(player)
	local forward = flat(look.LookVector)
	if forward == Vector3.zero then
		forward = flat(root.CFrame.LookVector)
	end
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local wish = right * move.X + forward * move.Y

	local dashPressed = dashDown and root:GetAttribute(Attr.DashWas) ~= true
	local jumpPressed = jumpDown and root:GetAttribute(Attr.JumpWas) ~= true
	root:SetAttribute(Attr.DashWas, dashDown)
	root:SetAttribute(Attr.JumpWas, jumpDown)

	-- Dash charges
	local charges, recharge = Movement.rechargeDash(number(root, Attr.Charges), number(root, Attr.Recharge), stats, dt)

	-- Timers
	local dashLeft = math.max(0, number(root, Attr.DashLeft) - dt)
	local stabilize = math.max(0, number(root, Attr.Stabilize) - dt)
	local airLock = math.max(0, number(root, Attr.AirLock) - dt)
	local buffer = if dashPressed then Locomotion.INPUT_BUFFER else math.max(0, number(root, Attr.Buffer) - dt)
	local dashAge = number(root, Attr.DashAge) + dt

	-- Planned horizontal velocity (X, Z in a Vector2). It depends only on inputs and time,
	-- never on the physics result: client and server physics can differ for a frame, and
	-- feeding that back in would turn small differences into rollbacks. Against a wall the
	-- plan simply stays at top speed and the physics stops the Frame.
	local planned = Vector2.new(number(root, Attr.VelX), number(root, Attr.VelZ))
	local actual = root.AssemblyLinearVelocity

	local wasDashing = number(root, Attr.DashLeft) > 0
	if wasDashing and dashLeft <= 0 then
		-- Dash over: drop to normal top speed at once so the distance stays as specified.
		local cap = if Movement.runs(runHeld, triggerHeld, 1) then stats.runSpeed else stats.walkSpeed
		if planned.Magnitude > cap then
			planned = planned.Unit * cap
		end
		if root:GetAttribute(Attr.RunDash) == true then
			stabilize = Locomotion.STABILIZE_DURATION
		end
		root:SetAttribute(Attr.RunDash, false)
	end

	-- Start a dash (also from the 150 ms buffer when the previous dash just ended).
	if buffer > 0 and dashLeft <= 0 and charges >= 1 then
		local runDash = Movement.isRunDash(number(root, Attr.RunTime), move.X, move.Y)
		local direction = if wish.Magnitude > 1e-3 then wish.Unit else forward
		local speed, duration = Movement.dashMotion(stats, runDash)
		charges -= 1
		buffer = 0
		dashLeft = duration
		dashAge = 0
		root:SetAttribute(Attr.DashX, direction.X * speed)
		root:SetAttribute(Attr.DashZ, direction.Z * speed)
		root:SetAttribute(Attr.RunDash, runDash)
	end

	local dashing = dashLeft > 0
	local running = false
	if dashing then
		planned = Vector2.new(number(root, Attr.DashX), number(root, Attr.DashZ))
	else
		-- Pulling the trigger cuts the run.
		running = Movement.runs(runHeld, triggerHeld, move.Magnitude)
		local topSpeed = if running then stats.runSpeed else stats.walkSpeed
		local target = wish * topSpeed
		local nextX, nextZ = Movement.stepVelocity(planned.X, planned.Y, target.X, target.Z, stats, dt)
		planned = Vector2.new(nextX, nextZ)
	end
	local speed = planned.Magnitude
	local runTime = if running then Movement.updateRunTime(number(root, Attr.RunTime), speed, stats, dt) else 0

	-- The Tactical waits out the stabilization after a run-dash (C7); the Shoulder does not.
	root:SetAttribute(Attr.TacLeft, math.max(0, number(root, Attr.TacLeft) - dt))
	root:SetAttribute(Attr.ShoLeft, math.max(0, number(root, Attr.ShoLeft) - dt))
	local cloak = FrameSimulation.cloakOf(root)
	-- With the trigger down a camouflage would break as it starts: the press does nothing.
	local striking = FrameSimulation.striking(root)
	local barred = stabilize > 0 or striking or (cloak ~= nil and triggerHeld)
	local tactical = stepAbility(player, root, context, "Tactical", TACTICAL_NAMES, locked, barred, dt)
	if tactical then
		root:SetAttribute(Attr.TacLeft, tactical.hold)
	end
	stepGuard(player, root, context, locked)
	local repulse = tactical and tactical.repulse
	if repulse then
		FrameSimulation.shove(root, -forward, repulse.recoil.distance, repulse.recoil.time)
	end
	local shoulder = stepAbility(player, root, context, "Shoulder", SHOULDER_NAMES, locked, striking, dt)
	if shoulder then
		-- A longer salvo keeps the launcher out until its last projectile.
		local salvo = shoulder.salvo
		local more = if salvo then FrameSimulation.systemOf(root).salvo * salvo.interval else 0
		root:SetAttribute(Attr.ShoLeft, shoulder.hold + more)
	end
	-- The left arm does one thing at a time, and the stabilization after a run-dash holds it too.
	local busy = stabilize > 0 or FrameSimulation.tacticalBusy(root) or FrameSimulation.shoulderBusy(root)
	local struck = stepMelee(player, root, context, forward, locked, busy, dt)
	if cloak then
		local left = math.max(0, number(root, Attr.Cloak) - dt)
		if tactical then
			left = cloak.rise + cloak.time
		elseif locked or triggerHeld or shoulder or struck or number(root, Attr.ShoCharge) > 0 then
			left = 0
		end
		root:SetAttribute(Attr.Cloak, left)
	end
	local shove = stepShove(root, dt)

	-- Ground or air. A jump keeps the air controller for a moment so the ground
	-- controller does not pull the Frame back down while the sensor still sees the floor.
	local grounded = frame.sensor.SensedPart ~= nil and airLock <= 0
	local verticalSpeed = actual.Y
	local sensor = frame.sensor
	local clearance = if sensor.SensedPart
		then root.Position.Y - root.Size.Y / 2 - sensor.HitFrame.Position.Y - frame.ground.GroundOffset
		else math.huge
	if jumpPressed and Movement.canJump(grounded, dashing, actual.Y, clearance) then
		verticalSpeed = math.sqrt(2 * Workspace.Gravity * stats.jumpHeight)
		airLock = JUMP_AIR_LOCK
		grounded = false
	end
	-- The drop falls at a fixed speed; on the step it lands it stops, so the ground controller
	-- takes over without a bounce.
	if arriving then
		verticalSpeed = -Deploy.ARRIVE_SPEED
		grounded = false
	elseif landed then
		verticalSpeed = 0
	end
	-- The planned horizontal velocity is written straight onto the Root. It is identical on
	-- client and server, so physics only has to resolve gravity and collisions; leaving the
	-- controllers to reach it with limited force let client and server physics drift apart
	-- (a 1.3 stud correction after a run-dash at 150 ms ping). The controllers still hold
	-- the Frame upright, at its ground offset, and turn it.
	-- A shove adds to it and stays out of the plan, so the Frame takes its own pace up again after.
	local moving = planned + shove
	root.AssemblyLinearVelocity = Vector3.new(moving.X, verticalSpeed, moving.Y)

	local manager = frame.manager
	manager.ActiveController = if grounded then frame.ground else frame.air
	local movingSpeed = moving.Magnitude
	if movingSpeed > MIN_SPEED then
		manager.MovingDirection = Vector3.new(moving.X / movingSpeed, 0, moving.Y / movingSpeed)
		manager.BaseMoveSpeed = movingSpeed
	else
		manager.MovingDirection = Vector3.zero
		manager.BaseMoveSpeed = 0
	end
	-- The legs follow the camera. During stabilization the camera itself turns at half rate.
	manager.FacingDirection = forward
	manager.BaseTurnSpeed = math.rad(stats.turnRate)

	local runDashing = dashing and root:GetAttribute(Attr.RunDash) == true
	local lowered = Weapon.lowered(running, runDashing, stabilize, FrameSimulation.acting(root))
	stepWeapon(player, frame, context, look, lowered, locked, dt)
	-- Every client tilts this Frame's chassis and weapon toward it (Logic/WeaponPose), and the
	-- server places the hitboxes the same way. Rounded so a still aim does not replicate.
	local aimPitch = math.asin(math.clamp(look.LookVector.Y, -1, 1))
	root:SetAttribute(Attr.AimPitch, math.floor(aimPitch * 500 + 0.5) / 500)

	root:SetAttribute(Attr.VelX, planned.X)
	root:SetAttribute(Attr.VelZ, planned.Y)
	root:SetAttribute(Attr.Charges, charges)
	root:SetAttribute(Attr.Recharge, recharge)
	root:SetAttribute(Attr.DashLeft, dashLeft)
	root:SetAttribute(Attr.DashAge, dashAge)
	root:SetAttribute(Attr.Buffer, buffer)
	root:SetAttribute(Attr.RunTime, runTime)
	root:SetAttribute(Attr.Running, running)
	root:SetAttribute(Attr.Stabilize, stabilize)
	root:SetAttribute(Attr.AirLock, airLock)
end

local started = false

-- Server only. Damage is not decided here: the client reports what it hit and the server
-- checks it against this ray (CombatService).
function FrameSimulation.setShotListener(listener: ShotListener)
	assert(RunService:IsServer(), "shots are only listened to on the server")
	shotListener = listener
end

-- Server only. What an ability does to others is decided outside the simulation (AbilityService).
function FrameSimulation.setAbilityListener(listener: AbilityListener)
	assert(RunService:IsServer(), "abilities are only listened to on the server")
	abilityListener = listener
end

-- Server only. What a melee blow does is decided outside the simulation (MeleeService).
function FrameSimulation.setMeleeListener(listener: MeleeListener)
	assert(RunService:IsServer(), "blows are only listened to on the server")
	meleeListener = listener
end

-- Server only. The landing's blast is applied outside the simulation (DeployService).
function FrameSimulation.setLandListener(listener: LandListener)
	assert(RunService:IsServer(), "landings are only listened to on the server")
	landListener = listener
end

-- Binds the simulation once. Call from the server loader and the client loader.
function FrameSimulation.start()
	if started then
		return
	end
	started = true
	local isServer = RunService:IsServer()
	RunService:BindToSimulation(function(dt: number)
		if isServer then
			for _, player in Pilots.all() do
				local frame = frameParts(Frames.of(player))
				if frame then
					stepFrame(player, frame, dt)
				end
			end
		else
			local player = Players.LocalPlayer
			local frame = frameParts(Frames.of(player))
			if frame then
				stepFrame(player, frame, dt)
			end
		end
	end)
end

return FrameSimulation
