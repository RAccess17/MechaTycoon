--!strict
-- Instant-weapon hits (docs/combate-controles.md, "Armas instantáneas" and "Zonas de impacto").
-- The shot itself is decided by the simulation: the server fires on the same frames as the
-- client, from the same inputs, and records each shot's ray here. The client then reports
-- what it saw the shot hit, with the ray its screen fired. The server checks that ray is its
-- own shot give or take a frame of aim motion, rewinds the target (at most 250 ms) to where
-- the shooter saw it, casts the ray against the rewound hitboxes, checks range and line of
-- sight, and decides zone and damage. The chassis boxes follow the tilt of the target's aim and
-- the arm boxes its weapon pose at that moment (Logic/WeaponPose, Simulation/ArmPose), as they do on the shooter's screen.
-- Both also lean and sink into the run's stance as far as the target had eased into it
-- (Logic/RunPose), which every screen draws the same way.
-- Anything that does not add up is dropped silently
-- and counted as suspicion.
-- Projectile weapons skip all that: their shots go to the projectile handler (RocketService),
-- which flies them and asks here what they hit (castFrames) and what the blast does (blast),
-- against the Frames as they are now.
-- A Frame at 0 Integrity is destroyed here (Data/Destruction): it explodes at once, its pieces
-- stop colliding and being hit, and the destroyed handler (DeployService) decides what comes
-- next. The Roblox Reset button asks for the same (SelfDestruct), and so does falling off the
-- map. None of this knows about the base: combat runs the same in any place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local AirPose = require(ReplicatedStorage.Shared.Logic.AirPose)
local ArmPose = require(ReplicatedStorage.Shared.Simulation.ArmPose)
local Blast = require(ReplicatedStorage.Shared.Logic.Blast)
local BodySway = require(ReplicatedStorage.Shared.Logic.BodySway)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local Guard = require(ReplicatedStorage.Shared.Logic.Guard)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local Hitscan = require(ReplicatedStorage.Shared.Logic.Hitscan)
local Landing = require(ReplicatedStorage.Shared.Logic.Landing)
local LegPose = require(ReplicatedStorage.Shared.Simulation.LegPose)
local Locomotion = require(ReplicatedStorage.Shared.Data.Locomotion)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local ModuleData = require(ReplicatedStorage.Shared.Data.Modules)
local Modules = require(ReplicatedStorage.Shared.Logic.Modules)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local RunPose = require(ReplicatedStorage.Shared.Logic.RunPose)
local Shield = require(ReplicatedStorage.Shared.Logic.Shield)
local ShieldData = require(ReplicatedStorage.Shared.Data.Shield)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)
local Weapon = require(ReplicatedStorage.Shared.Logic.Weapon)
local WeaponPose = require(ReplicatedStorage.Shared.Logic.WeaponPose)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

type Pilot = Pilots.Pilot

local CombatService = {}

-- On the pilot, development room only (ZoneService): hits are told but take nothing.
CombatService.INVULNERABLE = "DevInvulnerable"
-- On a hostile Frame's pilot (BotService.hunt): what divides the damage it takes and multiplies what
-- it does.
CombatService.TOUGHNESS = "Toughness"
CombatService.POWER = "Power"

local Attr = FrameSimulation.Attr

local HISTORY_SECONDS = 1
local MAX_REWIND = 0.25
local FRAME = 1 / 60
-- How far the reported target position may be from the rewound path. The path is
-- interpolated between 60 Hz samples, so this only absorbs rounding and render smoothing.
local SEEN_TOLERANCE = 1.5
-- The simulation reads the camera once per 60 Hz step; the screen fires along the camera of
-- the frame it renders. While the aim moves those differ by up to a frame of mouse motion,
-- so the reported ray may drift this far from the server's. Measured in the Phase 0 playtest.
local MAX_AIM_DRIFT = math.rad(3)
local MAX_ORIGIN_DRIFT = 4 -- studs from the cockpit camera point
-- The line-of-sight ray stops short of the hit so it does not touch the floor under a foot.
local SIGHT_MARGIN = 0.5
-- A shot waits this long for its report (and a report for its shot) before it is dropped.
local PAIRING_WINDOW = 0.5
local INTEGRITY = "Integrity" -- the hull, attribute on the Player (not predicted, so writable here)
local SHIELD = "Shield" -- attribute on the Player (Data/Shield)
local GUARD = FrameSimulation.GUARD -- attribute on the Player: what its energy shield still takes
-- Instant hits on enemies: their pivot as the shooter saw it may be farther from the server's
-- path than a Frame's (small, fast, drawn from replicated positions).
local ENEMY_SEEN_TOLERANCE = 4
-- Reports of one shot that may arrive before the shot itself: a shotgun can hit several at once.
local MAX_EARLY = 10

-- A hitbox placed in the world for one moment of its Frame.
type Placed = { read zone: HitZones.Zone, read cframe: CFrame, read half: Vector3 }
-- `pose` is the weapon pose blend (0 Rest, 1 Fire), `pitch` the pilot's vertical aim, `run`
-- the blend into the run's stance (Logic/RunPose).
-- One moment of a Frame: its Root, dash guard, weapon pose, aim pitch, run blend, the
-- torso's lean and turn lag (radians, BodySway.inertia) and its drop on landing or at the end of
-- a dash (studs, Logic/AirPose, the share the torso follows).
type Sample = {
	t: number,
	cframe: CFrame,
	dashGuard: boolean,
	guard: boolean, -- its energy shield is up
	pose: number,
	pitch: number,
	run: number,
	raise: number, -- 0 to 1, the left arm up for the Tactical (Ability.reach)
	lean: number,
	lag: number,
	drop: number,
	standing: number, -- 0 walking to 1 in the shooter's stance (LegPose.settle)
	blow: number, -- 1 to -1, the torso behind a melee blow (Melee.pose)
	boxes: { Placed }?, -- its hitboxes then, once something asked for them (boxesAt)
}
-- A hitbox read once from the assembled Frame, at `offset` from what carries it: the movement
-- Root (legs), the chassis Root (tilts with the aim) or an arm bone (follows the pose).
type Box = {
	zone: HitZones.Zone,
	offset: CFrame,
	half: Vector3,
	carrier: "Root" | "Chassis" | "Bone",
	arm: ArmPose.ArmName?,
	bone: ArmPose.BoneName?,
	leg: number?, -- of a Legs box: LegPose.boxSide
}
type Body = {
	class: Locomotion.ChassisClass,
	boxes: { Box },
	stows: boolean, -- it carries an energy shield: its right arm goes aside with it (ArmPose.stow)
	rig: ArmPose.Rig?,
}
type ShotRecord = {
	id: number,
	t: number,
	origin: Vector3,
	direction: Vector3,
	weapon: string,
	cone: number, -- degrees, as firing had opened it
	used: { [number]: true }, -- its rays that already hit something
	claimed: { [any]: true }, -- whom it was already reported to hit
}
type Report = {
	at: number,
	origin: Vector3,
	direction: Vector3,
	target: Pilot?,
	enemy: number?,
	seen: Vector3,
	claimed: HitZones.Zone,
}
type ShotReport = {
	Shot: number,
	Origin: Vector3,
	Direction: Vector3,
	Target: Pilot?,
	Enemy: number?,
	Seen: Vector3,
	Zone: HitZones.Zone,
}

-- The enemies, as EnemyService answers for them: combat judges hits on them the same way as on
-- Frames without knowing what they are.
-- One of an enemy's hitboxes, and how many times the damage a hit on it takes.
export type EnemyBox = { cframe: CFrame, half: Vector3, share: number }

export type EnemyTargets = {
	-- The enemy's boxes as the shooter saw it at `seen`, searching back from `shotTime` up to
	-- `maxRewind` seconds, and how far from `seen` it passed. nil once it is gone.
	rewind: (id: number, shotTime: number, seen: Vector3, maxRewind: number) -> ({ EnemyBox }?, number),
	-- The first enemy the segment meets now, and the distance along it.
	cast: (origin: Vector3, direction: Vector3, length: number) -> (number?, number),
	-- Every enemy box point within `radius` of `center`: id, nearest point, distance.
	near: (center: Vector3, radius: number) -> { { id: number, point: Vector3, distance: number } },
	damage: (id: number, amount: number, by: Pilot, at: Vector3, weak: boolean) -> (),
}
local enemyTargets: EnemyTargets? = nil
local lastDamaged: { [Pilot]: number } = {}

local history: { [Pilot]: { Sample } } = {}
local shots: { [Pilot]: { [number]: ShotRecord } } = {}
local pending: { [Pilot]: { [number]: { Report } } } = {}
local suspicion: { [Pilot]: number } = {}
local bodies: { [Pilot]: Body } = {}
local shotFx: { { player: Pilot, origin: Vector3, direction: Vector3 } } = {}
local poses: { [Pilot]: WeaponPose.State } = {}
local runs: { [Pilot]: number } = {} -- each Frame's blend into the run's stance
local raises: { [Pilot]: number } = {} -- each Frame's left arm on its way up for the Tactical
-- Each Frame's motion and torso springs, the same every screen runs (LegsController), so the
-- hitboxes lean into acceleration and lag in turns as the Frame is drawn.
local inertias: {
	[Pilot]: { motion: BodySway.Motion, sway: BodySway.State, air: AirPose.State, dashing: boolean, standing: number },
} =
	{}

-- A point of a Frame a blast may reach (CombatService.blast).
type Candidate = { zone: HitZones.Zone, point: Vector3, distance: number }
export type ProjectileHandler = (
	player: Pilot,
	shot: number,
	origin: Vector3,
	direction: Vector3,
	weapon: string
) -> ()
local projectileHandler: ProjectileHandler? = nil
-- Told once a Frame at 0 Integrity has been destroyed (DeployService or BotService redeploys it).
export type DestroyedHandler = (player: Pilot, by: Pilot) -> ()
local destroyedHandlers: { DestroyedHandler } = {}

-- Where a bot's shot really goes, told by BotService: the fairness rules make some of them miss.
export type BotAim = (bot: Pilot, origin: Vector3, direction: Vector3) -> Vector3
local botAim: BotAim? = nil
export type DamagedHandler = (shooter: Pilot, target: Pilot, damage: number) -> ()
local damagedHandlers: { DamagedHandler } = {}
local shieldHandlers: { (pilot: Pilot) -> () } = {}
-- Weapon hits in a row, for the Module Sobrepresión.
local streaks: { [Pilot]: { hits: number, at: number } } = {}
export type BotWorldHit = (bot: Pilot, hit: Instance, damage: number) -> ()
local botWorldHit: BotWorldHit? = nil

local shutDown: (player: Pilot, by: Pilot) -> ()

local function suspect(player: Pilot, reason: string)
	suspicion[player] = (suspicion[player] or 0) + 1
	if RunService:IsStudio() then
		warn(`[CombatService] rejected shot from {player.Name}: {reason} (suspicion {suspicion[player]})`)
	end
end

local function rootOf(player: Pilot): BasePart?
	local character = Frames.of(player)
	return character and character.PrimaryPart
end

-- What a Frame's energy shield takes when whole; 0 without one.
local function guardCapacity(root: BasePart): number
	local guard = FrameSimulation.guardOf(root)
	local chassis = MechaParts[root:GetAttribute(Attr.Chassis) :: string]
	return if guard and chassis then Guard.capacity(chassis.integrity or 0, guard.share) else 0
end

-- An energy shield is whole again as soon as it is down: its cooldown is what it costs.
local function refillGuard(player: Pilot, root: BasePart)
	if FrameSimulation.guardOf(root) and not FrameSimulation.guarding(root) then
		local whole = guardCapacity(root)
		if player:GetAttribute(GUARD) ~= whole then
			player:SetAttribute(GUARD, whole)
		end
	end
end

-- Records every Frame's Root after each simulation step.
local function recordHistory()
	local now = time()
	for _, player in Pilots.all() do
		local root = rootOf(player)
		if root then
			local samples = history[player]
			if samples == nil then
				samples = {}
				history[player] = samples
			end
			local pose = poses[player]
			if pose == nil then
				pose = WeaponPose.new()
				poses[player] = pose
			end
			local alpha = WeaponPose.step(pose, FrameSimulation.weaponCarried(root), now)
			local aim = root:GetAttribute(Attr.AimPitch)
			local last = samples[#samples]
			local run = RunPose.blend(
				runs[player] or 0,
				root:GetAttribute(Attr.Running) == true,
				if last then now - last.t else 0,
				GameFeel.RUN_POSE
			)
			runs[player] = run
			local raise =
				Ability.reach(raises[player] or 0, FrameSimulation.tacticalBusy(root), if last then now - last.t else 0)
			raises[player] = raise
			refillGuard(player, root)
			local inertia = inertias[player]
			if inertia == nil then
				inertia = {
					motion = BodySway.newMotion(),
					sway = BodySway.new(),
					air = AirPose.new(),
					dashing = false,
					standing = 0,
				}
				inertias[player] = inertia
			end
			local dt = if last then now - last.t else 0
			local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			local lean, lag = 0, 0
			if look.Magnitude > 1e-3 then
				look = look.Unit
				BodySway.track(
					inertia.motion,
					root.Position.X,
					root.Position.Z,
					look.X,
					look.Z,
					dt,
					GameFeel.GAIT_SPEED_EASE,
					GameFeel.BODY_INPUT_EASE
				)
				lean, lag =
					BodySway.inertia(inertia.sway, inertia.motion.accel, inertia.motion.turn, dt, GameFeel.BODY_SWAY)
			end
			local stats = FrameSimulation.statsFor(root)
			local class: Locomotion.ChassisClass = if bodies[player] then bodies[player].class else "Medium"
			local moving = root.CFrame:VectorToObjectSpace(Vector3.new(inertia.motion.vx, 0, inertia.motion.vz))
			local hold = if stats then LegPose.hold(-moving.Z, moving.X, stats.walkSpeed, stats.runSpeed) else 0
			inertia.standing = LegPose.settle(inertia.standing, hold, dt)
			local dashAge = root:GetAttribute(Attr.DashAge)
			local dashLeft = root:GetAttribute(Attr.DashLeft)
			-- The body's drop on landing and at the end of a dash, as each screen draws it
			-- (LegsController), so the chassis boxes come down with the torso.
			local velocity = root.AssemblyLinearVelocity
			local airborne = math.abs(velocity.Y) >= GameFeel.GROUND_SPEED
			local dashing = type(dashLeft) == "number" and dashLeft > 0
			if inertia.dashing and not dashing and not airborne then
				AirPose.settle(inertia.air, Vector3.new(velocity.X, 0, velocity.Z).Magnitude, GameFeel.AIR_POSE)
			end
			inertia.dashing = dashing
			local _, _, drop = AirPose.step(inertia.air, airborne, velocity.Y, dt, GameFeel.AIR_POSE)
			table.insert(samples, {
				t = now,
				cframe = root.CFrame,
				dashGuard = type(dashLeft) == "number"
					and dashLeft > 0
					and type(dashAge) == "number"
					and dashAge <= Locomotion.DASH_DAMAGE_REDUCTION_WINDOW,
				guard = FrameSimulation.guarding(root),
				pose = alpha,
				pitch = if type(aim) == "number" then aim else 0,
				run = run,
				raise = raise,
				lean = lean,
				lag = lag,
				drop = drop * GameFeel.AIR_TORSO_SHARE - GameFeel.STAND.drop[class] * inertia.standing,
				standing = inertia.standing,
				blow = FrameSimulation.blowTurn(root),
			})
			while samples[1] and samples[1].t < now - HISTORY_SECONDS do
				table.remove(samples, 1)
			end
		end
	end
end

-- `player` as the shooter saw it at `seen`, searching back from `shotTime` up to MAX_REWIND:
-- the moment whose Root passed closest to that spot (interpolated between samples), and how
-- far from it.
local function rewind(player: Pilot, shotTime: number, seen: Vector3): (Sample?, number)
	local samples = history[player]
	if samples == nil then
		return nil, math.huge
	end
	local best: Sample?, bestDistance = nil, math.huge
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		if b.t >= shotTime - MAX_REWIND and a.t <= shotTime + FRAME then
			local pa, pb = a.cframe.Position, b.cframe.Position
			local t, distance = Hitscan.closestOnSegment(pa.X, pa.Y, pa.Z, pb.X, pb.Y, pb.Z, seen.X, seen.Y, seen.Z)
			if distance < bestDistance then
				local between: Sample = {
					t = a.t + (b.t - a.t) * t,
					cframe = a.cframe:Lerp(b.cframe, t),
					dashGuard = if t < 0.5 then a.dashGuard else b.dashGuard,
					guard = if t < 0.5 then a.guard else b.guard,
					pose = a.pose + (b.pose - a.pose) * t,
					pitch = a.pitch + (b.pitch - a.pitch) * t,
					run = a.run + (b.run - a.run) * t,
					raise = a.raise + (b.raise - a.raise) * t,
					lean = a.lean + (b.lean - a.lean) * t,
					lag = a.lag + (b.lag - a.lag) * t,
					drop = a.drop + (b.drop - a.drop) * t,
					standing = a.standing + (b.standing - a.standing) * t,
					blow = a.blow + (b.blow - a.blow) * t,
					boxes = nil,
				}
				best = between
				bestDistance = distance
			end
		end
	end
	return best, bestDistance
end

-- `target`'s hitboxes in the world at the moment `at`.
local function placeBoxes(target: Pilot, at: Sample): { Placed }
	local body = bodies[target]
	if body == nil then
		return {}
	end
	local rig = body.rig
	local root, pose = at.cframe, at.pose
	local chassisPitch, weaponPitch = WeaponPose.splitPitch(at.pitch)
	local stance = ArmPose.run(RunPose.shape(at.run, GameFeel.RUN_POSE))
	local torso = CFrame.new(0, at.drop, 0) * CFrame.Angles(at.lean, at.lag, 0)
	if rig and at.blow ~= 0 then
		torso *= ArmPose.blow(rig, at.blow)
	end
	local carry = RunPose.ease(at.run)
	local twist = if rig then ArmPose.twist(rig, pose) else 0
	local chassis = if rig then root * ArmPose.chassis(rig, chassisPitch, stance, torso, twist) else root
	local bones: { [ArmPose.ArmName]: ArmPose.Bones } = {}
	local placed = {}
	for _, box in body.boxes do
		local boxFrame = root * box.offset
		if box.leg then
			boxFrame = root * LegPose.standBox(box.offset, box.half, box.leg, body.class, at.standing)
		end
		local arm, bone = box.arm, box.bone
		if box.carrier == "Chassis" then
			boxFrame = chassis * box.offset
		elseif box.carrier == "Bone" and arm and bone and rig then
			local armBones = bones[arm]
			if armBones == nil then
				armBones = ArmPose.bones(rig, arm, pose, weaponPitch, nil, carry, twist)
				if arm == "ArmL" then
					armBones = ArmPose.raise(rig, armBones, WeaponPose.ease(at.raise), body.stows)
				elseif body.stows then
					armBones = ArmPose.stow(rig, armBones, WeaponPose.ease(at.raise))
				end
			end
			bones[arm] = armBones
			boxFrame = chassis * armBones[bone] * box.offset
		end
		table.insert(placed, { zone = box.zone, cframe = boxFrame, half = box.half })
	end
	return placed
end

-- The same, worked out once for each moment: placing the arms is a whole IK solve, and in a fight every
-- projectile and every bot's bullet asks for every Frame's boxes in the same step (measured on 2026-12-24:
-- 65 ms a step with four bots). Read only: they are shared.
local function boxesAt(target: Pilot, at: Sample): { Placed }
	local placed = at.boxes
	if placed == nil then
		placed = placeBoxes(target, at)
		at.boxes = placed
	end
	return placed :: { Placed }
end

-- No hitbox nor energy shield of any Frame is farther than this from its Root's center (the tallest is 26
-- studs): what passes farther from it cannot touch it, and its boxes need not be placed at all.
local FRAME_REACH = 40

-- Whether the segment passes near enough to a Frame at `at` to touch it.
local function passesNear(at: Sample, origin: Vector3, direction: Vector3, length: number): boolean
	local toward = at.cframe.Position - origin
	local along = math.clamp(toward:Dot(direction), 0, length)
	return (toward - direction * along).Magnitude <= FRAME_REACH
end

-- The first of `boxes`, each grown by `margin` studs, the ray meets, and the distance along it.
local function castBoxes(
	boxes: { Placed },
	origin: Vector3,
	direction: Vector3,
	margin: number?
): (HitZones.Zone?, number)
	local grown = margin or 0
	local bestZone: HitZones.Zone?, bestDistance = nil, math.huge
	for _, box in boxes do
		local o = box.cframe:PointToObjectSpace(origin)
		local d = box.cframe:VectorToObjectSpace(direction)
		local distance =
			Hitscan.rayBox(o.X, o.Y, o.Z, d.X, d.Y, d.Z, box.half.X + grown, box.half.Y + grown, box.half.Z + grown)
		if distance and distance < bestDistance then
			bestZone, bestDistance = box.zone, distance
		end
	end
	return bestZone, bestDistance
end

-- How far along the segment `target`'s energy shield stops it at the moment `at`, or nil.
local function guardStops(target: Pilot, at: Sample, origin: Vector3, direction: Vector3, length: number): number?
	local root = rootOf(target)
	local guard = root and FrameSimulation.guardOf(root)
	if guard == nil or not at.guard then
		return nil
	end
	local frame = FrameSimulation.guardFrame(at.cframe, guard)
	local o, d = frame:PointToObjectSpace(origin), frame:VectorToObjectSpace(direction)
	return Guard.crossing(o.X, o.Y, o.Z, d.X, d.Y, d.Z, length, guard.half.x, guard.half.y, guard.half.z)
end

local function lastSample(player: Pilot): Sample?
	local samples = history[player]
	return samples and samples[#samples]
end

-- The zone the ray hits first on `target`'s Frame at the moment `at`, and the distance.
local function hitZone(target: Pilot, at: Sample, origin: Vector3, direction: Vector3): (HitZones.Zone?, number)
	-- Each screen also draws the chassis and arms swaying with the steps (GameFeel.BODY_HIT_MARGIN);
	-- these boxes lean and lag but do not sway, so they are grown by the most the sway moves them.
	return castBoxes(boxesAt(target, at), origin, direction, GameFeel.BODY_HIT_MARGIN)
end

-- Whether a fresh dash halves what hits `player` now.
local function dashGuarded(player: Pilot): boolean
	local last = lastSample(player)
	return last ~= nil and last.dashGuard
end

-- `player`'s hitboxes as the last simulation step left them, and its dash guard then.
local function currentBoxes(player: Pilot): ({ Placed }, boolean)
	local last = lastSample(player)
	if last == nil then
		return {}, false
	end
	return boxesAt(player, last), last.dashGuard
end

-- A pilot's multiplier for its damage or its resistance: the hostile Frames' (BotService).
local function scaleOf(pilot: Pilot, name: string): number
	local value = pilot:GetAttribute(name)
	return if type(value) == "number" and value > 0 then value else 1
end

local function tellShield(pilot: Pilot, before: any, after: number, hull: number)
	if type(before) == "number" and before > 0 and after <= 0 and hull > 0 then
		for _, handler in shieldHandlers do
			handler(pilot)
		end
	end
end

-- Takes `damage` off `target`'s shield, then its hull (Data/Shield), and tells everyone (the
-- shooter's marker, the victim's damage direction). At 0 hull the Frame is destroyed.
local function applyDamage(
	shooter: Pilot,
	target: Pilot,
	zone: HitZones.Zone,
	damage: number,
	at: Vector3,
	burn: boolean?
)
	damage *= scaleOf(shooter, CombatService.POWER) / scaleOf(target, CombatService.TOUGHNESS)
	-- Friendly fire is off (Shared/Teams): a squad member's shots, rockets and landing never hurt
	-- another member. A Frame's own rocket still hurts itself (its self share).
	if Teams.allies(shooter, target) then
		return
	end
	local integrity = target:GetAttribute(INTEGRITY)
	if type(integrity) ~= "number" or integrity <= 0 or damage <= 0 then
		return
	end
	local shield = target:GetAttribute(SHIELD)
	local shieldLeft, left = Shield.absorb(if type(shield) == "number" then shield else 0, integrity, damage)
	if target:GetAttribute(CombatService.INVULNERABLE) == true then
		shieldLeft, left = if type(shield) == "number" then shield else 0, integrity
	end
	target:SetAttribute(SHIELD, shieldLeft)
	target:SetAttribute(INTEGRITY, left)
	lastDamaged[target] = time()
	local taken = integrity - left + (if type(shield) == "number" then shield - shieldLeft else 0)
	for _, handler in damagedHandlers do
		handler(shooter, target, taken * scaleOf(target, CombatService.TOUGHNESS))
	end
	if burn then
		Net.Burned.FireAll({ Shooter = shooter, Victim = target, At = at })
	else
		Net.Hit.FireAll({
			Shooter = shooter,
			Victim = target,
			Zone = zone,
			Damage = damage,
			At = at,
		})
	end
	tellShield(target, shield, shieldLeft, left)
	if left <= 0 then
		shutDown(target, shooter)
	end
end

-- `target`'s energy shield stops `damage` at `at`. A shot from the past may find it already down:
-- then it is stopped all the same, at no cost.
local function strikeGuard(shooter: Pilot?, target: Pilot, damage: number, at: Vector3)
	if shooter and Teams.allies(shooter, target) then
		return
	end
	local root = rootOf(target)
	local left = target:GetAttribute(GUARD)
	if
		root
		and FrameSimulation.guarding(root)
		and type(left) == "number"
		and target:GetAttribute(CombatService.INVULNERABLE) ~= true
	then
		target:SetAttribute(GUARD, Guard.absorb(left, damage))
	end
	Net.GuardHit.FireAll({ Shooter = shooter, Victim = target, At = at })
end

-- Line of sight from the server's own eye, which never sits inside a wall
-- (FrameSimulation.eye), to the hit at `distance` along the reported ray: the reported origin may
-- be off by MAX_ORIGIN_DRIFT, far enough to start on the far side of a wall the shooter is
-- pressed against.
local function clearSight(shot: ShotRecord, origin: Vector3, ray: Vector3, distance: number): boolean
	local toward = origin + ray * distance - shot.origin
	local sightLength = math.max(0, toward.Magnitude - SIGHT_MARGIN)
	return sightLength <= 0
		or Workspace:Raycast(shot.origin, toward.Unit * sightLength, ShotGroups.params(ShotGroups.SIGHT)) == nil
end

-- Every ray of a shot along `direction`: one, or a shotgun's pellets, the same the shooter's screen threw.
local function raysOf(weapon: Weapons.Weapon, shotId: number, direction: Vector3, cone: number): { Vector3 }
	local pellets = weapon.pellets
	if pellets == nil then
		return { direction }
	end
	local rays: { Vector3 } = {}
	for index = 1, pellets do
		rays[index] = FrameSimulation.pelletRay(direction, shotId, index, pellets, cone)
	end
	return rays
end

-- What a pilot's Modules multiply their damage by now: after a dash and, for a weapon, by its hits in a row.
function CombatService.shareOf(pilot: Pilot, weapon: boolean): number
	local root = rootOf(pilot)
	if root == nil then
		return 1
	end
	local changed = FrameSimulation.systemOf(root)
	local age = root:GetAttribute(Attr.DashAge)
	local share = if type(age) == "number" then Modules.inertia(age, changed.inertia) else 1
	local streak = streaks[pilot]
	if weapon and streak and time() - streak.at <= ModuleData.PRESSURE.keep then
		share *= Modules.pressure(streak.hits, changed.pressure)
	end
	return share
end

-- A weapon hit something: one more in a row.
function CombatService.countHit(pilot: Pilot)
	local streak = streaks[pilot]
	local now = time()
	local going = streak ~= nil and now - streak.at <= ModuleData.PRESSURE.keep
	streaks[pilot] = { hits = if streak and going then streak.hits + 1 else 1, at = now }
end

-- What the shooter's Modules add to a hit on a weak spot.
local function weakShare(shooter: Pilot, zone: HitZones.Zone): number
	local root = rootOf(shooter)
	return if root and (zone == "Cockpit" or zone == "Core") then FrameSimulation.systemOf(root).weakSpot else 1
end

-- An instant hit on an enemy: the same checks as on a Frame, against the enemy's boxes.
local function resolveEnemy(shooter: Pilot, shot: ShotRecord, report: Report, id: number)
	local weapon = Weapons[shot.weapon]
	local targets = enemyTargets
	if weapon == nil or targets == nil then
		return
	end
	local boxes, offset = targets.rewind(id, shot.t, report.seen, MAX_REWIND)
	if boxes == nil then
		return -- already destroyed: nothing to judge
	end
	if offset > ENEMY_SEEN_TOLERANCE then
		return suspect(shooter, `enemy was never at the reported spot (off by {math.floor(offset * 10) / 10})`)
	end
	local weak = false
	local total = 0
	local at: Vector3? = nil
	local problem = "the shot's ray misses the rewound enemy"
	for index, ray in raysOf(weapon, shot.id, report.direction, shot.cone) do
		local share: number?, distance = nil, math.huge
		for _, box in boxes do
			local _, reach = castBoxes({ { zone = "Front", cframe = box.cframe, half = box.half } }, report.origin, ray)
			if reach < distance then
				share, distance = box.share, reach
			end
		end
		if share == nil or shot.used[index] then
			continue
		elseif distance > weapon.maxRange then
			problem = "out of range"
		elseif not clearSight(shot, report.origin, ray, distance) then
			problem = "no line of sight"
		else
			shot.used[index] = true
			total += Weapon.damageAt(weapon, distance, share * (if share > 1 then weakShare(shooter, "Core") else 1))
			weak = weak or share > 1
			at = at or report.origin + ray * distance
		end
	end
	if at then
		targets.damage(id, total * CombatService.shareOf(shooter, true), shooter, at, weak)
		CombatService.countHit(shooter)
	else
		suspect(shooter, problem)
	end
end

local function resolve(shooter: Pilot, shot: ShotRecord, report: Report)
	local weapon = Weapons[shot.weapon]
	if weapon == nil then
		return
	end
	-- The reported ray must be the server's own shot, give or take a frame of aim motion.
	local reported = report.direction
	if math.abs(reported.Magnitude - 1) > 0.01 then
		return suspect(shooter, "direction is not a unit vector")
	end
	local aimDrift = math.acos(math.clamp(reported:Dot(shot.direction), -1, 1))
	if aimDrift > MAX_AIM_DRIFT then
		return suspect(shooter, `aim drift {math.floor(math.deg(aimDrift) * 10) / 10} degrees`)
	end
	if (report.origin - shot.origin).Magnitude > MAX_ORIGIN_DRIFT then
		return suspect(shooter, "origin away from the cockpit")
	end
	local enemy = report.enemy
	if enemy then
		return resolveEnemy(shooter, shot, report, enemy)
	end
	local target = report.target
	if target == nil then
		return suspect(shooter, "reported no target")
	end
	if target == shooter then
		return suspect(shooter, "hit itself")
	end
	if Teams.allies(shooter, target) then
		return -- friendly fire is off; the client does not report allies, but a race may
	end
	local targetRoot = rootOf(target)
	if targetRoot == nil then
		return -- the target left or was rebuilt; nothing to judge
	end
	if RunService:IsStudio() then
		local most = shooter:GetAttribute("DebugAimDrift")
		shooter:SetAttribute("DebugAimDrift", math.max(if type(most) == "number" then most else 0, math.deg(aimDrift)))
	end
	local origin = report.origin

	local at, offset = rewind(target, shot.t, report.seen)
	if at == nil or offset > SEEN_TOLERANCE then
		return suspect(shooter, `target was never at the reported spot (off by {math.floor(offset * 10) / 10})`)
	end
	local guard = if at.dashGuard then HitZones.DASH_DAMAGE_MULTIPLIER else 1
	-- A shotgun's pellets add up to one hit, told where the hardest one struck.
	local dealt, most, stopped = 0, 0, 0
	local hit: { zone: HitZones.Zone, at: Vector3 }? = nil
	local plateAt: Vector3? = nil
	local problem = "the shot's ray misses the rewound hitboxes"
	for index, ray in raysOf(weapon, shot.id, reported, shot.cone) do
		if shot.used[index] then
			continue
		end
		local zone, distance = hitZone(target, at, origin, ray)
		local plate = guardStops(target, at, origin, ray, weapon.maxRange)
		local shielded = plate ~= nil and plate < distance
		local reach = if plate and shielded then plate else distance
		if not shielded and zone == nil then
			continue
		elseif reach > weapon.maxRange then
			problem = "out of range"
		elseif not clearSight(shot, origin, ray, reach) then
			problem = "no line of sight"
		elseif shielded then
			shot.used[index] = true
			stopped += Weapon.damageAt(weapon, reach, guard)
			plateAt = plateAt or origin + ray * reach
		elseif zone then
			shot.used[index] = true
			local damage = Weapon.damageAt(weapon, reach, HitZones.MULTIPLIER[zone] * weakShare(shooter, zone) * guard)
			dealt += damage
			if hit == nil or damage > most then
				hit, most = { zone = zone, at = origin + ray * reach }, damage
			end
		end
	end
	if plateAt then
		strikeGuard(shooter, target, stopped, plateAt)
	end
	if hit then
		applyDamage(shooter, target, hit.zone, dealt * CombatService.shareOf(shooter, true), hit.at)
		CombatService.countHit(shooter)
	elseif plateAt == nil then
		suspect(shooter, problem)
	end
end

-- What was reported is judged once: a second report of a shot may only name another target, and only
-- for a shotgun's.
local function judge(shooter: Pilot, shot: ShotRecord, report: Report)
	local key: any = report.enemy or report.target
	if key ~= nil then
		if shot.claimed[key] then
			return suspect(shooter, "reported the same shot twice")
		end
		shot.claimed[key] = true
	end
	resolve(shooter, shot, report)
end

-- A bot's instant shot, against the Frames as they are now: the bot sees what the server sees, so
-- there is nothing to rewind.
local function botShot(bot: Pilot, shotId: number, origin: Vector3, direction: Vector3, weaponId: string, cone: number)
	local weapon = Weapons[weaponId]
	if weapon == nil then
		return
	end
	local onWorld = botWorldHit
	local sight = ShotGroups.params(ShotGroups.SIGHT)
	-- One hit for each rival, however many pellets struck it.
	local hits: { [Pilot]: { damage: number, stopped: number, zone: HitZones.Zone, at: Vector3 } } = {}
	for _, ray in raysOf(weapon, shotId, direction, cone) do
		local world = Workspace:Raycast(origin, ray * weapon.maxRange, sight)
		local reach = if world then (world.Position - origin).Magnitude else weapon.maxRange
		local target, zone, distance, guarded = CombatService.castFrames(origin, ray, reach, bot)
		if target == nil or zone == nil then
			if world and onWorld then
				onWorld(bot, world.Instance, Weapon.damageAt(weapon, reach, 1))
			end
			continue
		end
		local hit = hits[target] or { damage = 0, stopped = 0, zone = zone, at = origin + ray * distance }
		hits[target] = hit
		local dashGuard = dashGuarded(target)
		local share = if dashGuard then HitZones.DASH_DAMAGE_MULTIPLIER else 1
		if guarded then
			hit.stopped += Weapon.damageAt(weapon, distance, share)
		else
			hit.damage += Weapon.damageAt(weapon, distance, HitZones.MULTIPLIER[zone] * share)
		end
	end
	for target, hit in hits do
		if hit.stopped > 0 then
			strikeGuard(bot, target, hit.stopped, hit.at)
		end
		if hit.damage > 0 then
			applyDamage(bot, target, hit.zone, hit.damage, hit.at)
		end
	end
end

local botShots: { { bot: Pilot, id: number, origin: Vector3, direction: Vector3, weapon: string, cone: number } } = {}
local function judgeBotShots()
	for _, shot in botShots do
		botShot(shot.bot, shot.id, shot.origin, shot.direction, shot.weapon, shot.cone)
	end
	table.clear(botShots)
end

local function onShot(player: Pilot, shotId: number, origin: Vector3, direction: Vector3, cone: number)
	local root = rootOf(player)
	if root == nil then
		return
	end
	local weaponId = root:GetAttribute(Attr.Weapon) :: string
	local weapon = Weapons[weaponId]
	if weapon and weapon.rocket then
		if projectileHandler then
			projectileHandler(player, shotId, origin, direction, weaponId)
		end
		return
	end
	if Pilots.isBot(player) then
		-- Nobody reports a bot's shot: the server sees where it lands.
		-- Judged after the step: a hit tells everyone, and remotes cannot fire inside it.
		direction = if botAim then botAim(player, origin, direction) else direction
		table.insert(shotFx, { player = player, origin = origin, direction = direction })
		table.insert(
			botShots,
			{ bot = player, id = shotId, origin = origin, direction = direction, weapon = weaponId, cone = cone }
		)
		return
	end
	-- Every other client draws this shot's tracer; the shooter already drew it. Remotes cannot
	-- fire inside a simulation callback, so it goes out after the step (sendShotFx).
	table.insert(shotFx, { player = player, origin = origin, direction = direction })
	local record: ShotRecord = {
		id = shotId,
		t = time(),
		origin = origin,
		direction = direction,
		weapon = weaponId,
		cone = cone,
		used = {},
		claimed = {},
	}
	local reports = pending[player]
	local early = reports and reports[shotId]
	if early then
		reports[shotId] = nil
		for _, report in early do
			judge(player, record, report)
		end
		if weapon == nil or weapon.pellets == nil then
			return
		end
	end
	local records = shots[player]
	if records == nil then
		records = {}
		shots[player] = records
	end
	records[shotId] = record
end

local function finite(vector: Vector3): boolean
	return Hitscan.finite(vector.X, vector.Y, vector.Z)
end

local function onReport(player: Player, value: ShotReport)
	-- Blink checks the shape only. A NaN ray would pass every check below and hit through walls.
	if not (finite(value.Origin) and finite(value.Direction) and finite(value.Seen)) then
		return suspect(player, "the report has numbers that are not finite")
	end
	local report = {
		at = time(),
		origin = value.Origin,
		direction = value.Direction,
		target = value.Target,
		enemy = value.Enemy,
		seen = value.Seen,
		claimed = value.Zone,
	}
	local records = shots[player]
	local record = records and records[value.Shot]
	if record then
		-- A shotgun's shot may hit several: it waits for its other reports until it expires.
		local weapon = Weapons[record.weapon]
		if weapon == nil or weapon.pellets == nil then
			records[value.Shot] = nil
		end
		judge(player, record, report)
		return
	end
	local reports = pending[player]
	if reports == nil then
		reports = {}
		pending[player] = reports
	end
	local early = reports[value.Shot] or {}
	if #early >= MAX_EARLY then
		return suspect(player, "reported the same shot too many times")
	end
	table.insert(early, report)
	reports[value.Shot] = early
end

local function sendShotFx()
	for _, fx in shotFx do
		local value = { Shooter = fx.player, Origin = fx.origin, Direction = fx.direction }
		if fx.player.Parent == nil then
			continue
		elseif fx.player:IsA("Player") then
			Net.ShotFx.FireExcept(fx.player, value)
		else
			Net.ShotFx.FireAll(value)
		end
	end
	table.clear(shotFx)
end

-- Drops shots nobody reported (misses) and reports whose shot never fired on the server.
-- The second is normal now and then: a client can predict a shot that a correction undoes.
local function expire()
	local cutoff = time() - PAIRING_WINDOW
	for _, records in shots do
		for id, record in records do
			if record.t < cutoff then
				records[id] = nil
			end
		end
	end
	for _, reports in pending do
		for id, early in reports do
			if early[1].at < cutoff then
				reports[id] = nil
			end
		end
	end
end

-- Called for a freshly built Frame, still in Rest and untilted: reads its hitboxes (the
-- chassis model's Hitbox folder), each relative to what carries it (the movement Root for the
-- legs, the chassis Root, or an arm bone), and resets its Integrity.
function CombatService.registerFrame(player: Pilot, frame: Model, chassisId: string)
	local root = frame.PrimaryPart :: BasePart
	local rig = ArmPose.read(frame)
	local chassisRoot = rig and rig.chassisRoot
	local list: { Box } = {}
	local chassisModel = frame:FindFirstChild("Chassis")
	local hitbox = chassisModel and chassisModel:FindFirstChild("Hitbox")
	for _, part in if hitbox then hitbox:GetChildren() else {} do
		local zone = HitZones.zoneOf(part.Name)
		if zone == nil or not part:IsA("BasePart") then
			continue
		end
		local suffix = string.match(part.Name, "_([^_]+)$")
		local bone = suffix and HitZones.ARM_BONE[suffix]
		local half = part.Size / 2
		if rig and chassisRoot and bone and (zone == "ArmR" or zone == "ArmL") then
			local restBone = ArmPose.restBone(rig, zone, bone)
			local inChassis = chassisRoot.CFrame:ToObjectSpace(part.CFrame)
			local offset = restBone:ToObjectSpace(inChassis)
			table.insert(
				list,
				{ zone = zone, offset = offset, half = half, carrier = "Bone" :: "Bone", arm = zone, bone = bone }
			)
		elseif chassisRoot and not HitZones.ON_LEGS[zone] then
			local offset = chassisRoot.CFrame:ToObjectSpace(part.CFrame)
			table.insert(list, { zone = zone, offset = offset, half = half, carrier = "Chassis" :: "Chassis" })
		else
			table.insert(list, {
				zone = zone,
				offset = root.CFrame:ToObjectSpace(part.CFrame),
				half = half,
				carrier = "Root" :: "Root",
				leg = LegPose.boxSide(part.Name),
			})
		end
	end
	local data = MechaParts[chassisId]
	local class: Locomotion.ChassisClass = data and data.chassisClass or "Medium"
	bodies[player] = { class = class, boxes = list, rig = rig, stows = FrameSimulation.guardOf(root) ~= nil }
	player:SetAttribute(GUARD, if FrameSimulation.guardOf(root) then guardCapacity(root) else nil)
	history[player] = nil
	runs[player] = nil
	raises[player] = nil
	inertias[player] = nil
	poses[player] = nil
	local shield, hull = FrameSimulation.integrityOf(root)
	player:SetAttribute(SHIELD, shield)
	player:SetAttribute(INTEGRITY, hull)
	lastDamaged[player] = nil
end

-- Projectile weapons' shots go here instead of waiting for a client report (RocketService).
function CombatService.setProjectileHandler(handler: ProjectileHandler)
	projectileHandler = handler
end

-- The first Frame a segment meets, as the Frames are now (no rewind: the server flies the
-- projectile itself), leaving out `ignore` and whoever `accept` refuses. Returns the player, the zone, the distance and whether it
-- is its energy shield.
function CombatService.castFrames(
	origin: Vector3,
	direction: Vector3,
	length: number,
	ignore: Pilot?,
	accept: ((Pilot) -> boolean)?
): (Pilot?, HitZones.Zone?, number, boolean)
	local bestPlayer: Pilot?, bestZone: HitZones.Zone?, bestDistance = nil, nil, math.huge
	local guarded = false
	for player in bodies do
		if player ~= ignore and rootOf(player) and (accept == nil or accept(player)) then
			local last = lastSample(player)
			if last == nil or not passesNear(last, origin, direction, length) then
				continue
			end
			local zone, distance = castBoxes(boxesAt(player, last), origin, direction)
			if zone and distance <= length and distance < bestDistance then
				bestPlayer, bestZone, bestDistance = player, zone, distance
				guarded = false
			end
			local plate = guardStops(player, last, origin, direction, length)
			if plate and plate < bestDistance then
				bestPlayer, bestZone, bestDistance = player, "Front", plate
				guarded = true
			end
		end
	end
	return bestPlayer, bestZone, bestDistance, guarded
end

-- A blast of `damage` at `center` with `shape` (docs/combate-controles.md, "Zonas de impacto":
-- explosions ignore the zones): a rocket or a destroyed Frame. Every Frame within the radius
-- takes damage by the distance to its nearest visible point, unless walls hide all of it; the
-- HUD marks that point's zone. The owner's own Frame takes `selfShare` of it, and a fresh dash
-- halves it as it does for instant hits.
-- Each box offers two points, its closest point to the center and its own center, tried nearest
-- first: a Frame pressed against the wall the rocket hit has its closest point inside that wall,
-- and its line of sight would hit the wall itself (found in the 2-client playtest).
-- Returns whether it hurt anything but its owner.
function CombatService.blast(
	owner: Pilot,
	center: Vector3,
	damage: number,
	shape: Blast.Shape,
	selfShare: number
): boolean
	local struck = false
	local sight = ShotGroups.params(ShotGroups.SIGHT)
	local function visible(point: Vector3): boolean
		local toward = point - center
		local length = toward.Magnitude - SIGHT_MARGIN
		return length <= 0 or Workspace:Raycast(center, toward.Unit * length, sight) == nil
	end
	-- Enemies in the radius take it by the distance to their nearest point, unless walls hide it.
	local targets = enemyTargets
	if targets then
		for _, candidate in targets.near(center, shape.radius) do
			if visible(candidate.point) then
				struck = true
				targets.damage(
					candidate.id,
					Blast.damageAt(damage, shape, candidate.distance, 1),
					owner,
					candidate.point,
					false
				)
			end
		end
	end
	for target in bodies do
		if rootOf(target) == nil then
			continue
		end
		local now = lastSample(target)
		if now == nil or (now.cframe.Position - center).Magnitude > FRAME_REACH + shape.radius then
			continue
		end
		local boxes, dashGuard = currentBoxes(target)
		local candidates: { Candidate } = {}
		for _, box in boxes do
			local p = box.cframe:PointToObjectSpace(center)
			local x, y, z, distance = Blast.closestOnBox(p.X, p.Y, p.Z, box.half.X, box.half.Y, box.half.Z)
			if distance <= shape.radius then
				local middle = box.cframe.Position
				table.insert(
					candidates,
					{ zone = box.zone, point = box.cframe:PointToWorldSpace(Vector3.new(x, y, z)), distance = distance }
				)
				table.insert(candidates, { zone = box.zone, point = middle, distance = (middle - center).Magnitude })
			end
		end
		table.sort(candidates, function(a: Candidate, b: Candidate): boolean
			return a.distance < b.distance
		end)
		for _, candidate in candidates do
			if candidate.distance > shape.radius then
				break
			end
			if visible(candidate.point) then
				local multiplier = if target == owner then selfShare else 1
				if dashGuard then
					multiplier *= HitZones.DASH_DAMAGE_MULTIPLIER
				end
				local dealt = Blast.damageAt(damage, shape, candidate.distance, multiplier)
				struck = struck or (target ~= owner and not Teams.allies(owner, target))
				-- Its energy shield is between the blast and it.
				local toward = candidate.point - center
				local last = lastSample(target)
				local plate = last
					and toward.Magnitude > 1e-3
					and guardStops(target, last, center, toward.Unit, toward.Magnitude)
				if plate then
					strikeGuard(owner, target, dealt, center + toward.Unit * plate)
				else
					applyDamage(owner, target, candidate.zone, dealt, candidate.point)
				end
				break
			end
		end
	end
	return struck
end

-- Thermite on `target`'s Frame (ThermiteService).
function CombatService.burn(owner: Pilot, target: Pilot, damage: number, at: Vector3)
	applyDamage(owner, target, "Legs", damage, at, true)
end

-- Thermite on the enemies over a pool at `at` and not yet in `done`, once each.
function CombatService.scorch(owner: Pilot, at: Vector3, pool: Weapons.Pool, damage: number, done: { [number]: true })
	local targets = enemyTargets
	for _, found in if targets then targets.near(at, pool.radius) else {} do
		if targets and not done[found.id] and found.point.Y - at.Y <= pool.height then
			done[found.id] = true
			targets.damage(found.id, damage, owner, found.point, false)
		end
	end
end

-- Whether a pilot's Frame is up, not destroyed.
function CombatService.standing(pilot: Pilot): boolean
	local hull = pilot:GetAttribute(INTEGRITY)
	return type(hull) == "number" and hull > 0
end

-- Hurts whatever is within `radius` of `owner`'s Frame at `center` and not yet in `done`, once each: the
-- Module Embestida térmica, while it dashes.
function CombatService.ram(owner: Pilot, center: Vector3, radius: number, damage: number, done: { [any]: true })
	local targets = enemyTargets
	for _, found in if targets then targets.near(center, radius) else {} do
		if targets and not done[found.id] then
			done[found.id] = true
			targets.damage(found.id, damage, owner, found.point, false)
		end
	end
	for target in bodies do
		local root = rootOf(target)
		if target == owner or done[target] or root == nil or Teams.allies(owner, target) then
			continue
		end

		if (root.Position - center).Magnitude <= radius then
			done[target] = true
			applyDamage(owner, target, "Front", damage, Frames.chest(root))
		end
	end
end

-- Whether `target`, or the enemy `id`, was at `seen` at most MAX_REWIND ago: what a pilot reports of a
-- melee blow (MeleeService).
function CombatService.wasAt(target: Pilot?, id: number?, seen: Vector3): boolean
	if not finite(seen) then
		return false
	elseif target then
		local at, offset = rewind(target, time(), seen)
		return at ~= nil and offset <= SEEN_TOLERANCE
	elseif id and enemyTargets then
		local boxes, offset = enemyTargets.rewind(id, time(), seen, MAX_REWIND)
		return boxes ~= nil and offset <= ENEMY_SEEN_TOLERANCE
	end
	return false
end

-- `owner`'s fist strikes `target`'s Frame (MeleeService): full damage whatever the zone, half against a fresh
-- dash. Returns whether an energy shield took it instead.
function CombatService.melee(owner: Pilot, target: Pilot, damage: number): boolean
	local from, root = rootOf(owner), rootOf(target)
	if from == nil or root == nil then
		return false
	end
	local eye, chest = Frames.chest(from), Frames.chest(root)
	local toward = chest - eye
	local dashGuard = dashGuarded(target)
	local dealt = damage
		* CombatService.shareOf(owner, false)
		* (if dashGuard then HitZones.DASH_DAMAGE_MULTIPLIER else 1)
	local last = lastSample(target)
	local plate = last and toward.Magnitude > 1e-3 and guardStops(target, last, eye, toward.Unit, toward.Magnitude)
	if plate then
		strikeGuard(owner, target, dealt, eye + toward.Unit * plate)
		return true
	end
	applyDamage(owner, target, "Front", dealt, chest)
	return false
end

-- The same on an enemy that is no Frame.
function CombatService.meleeEnemy(owner: Pilot, id: number, damage: number, at: Vector3)
	if enemyTargets then
		enemyTargets.damage(id, damage * CombatService.shareOf(owner, false), owner, at, false)
	end
end

-- A Frame dropping from the sky landed at `feet`: every other Frame right under it is destroyed
-- at once, and the kill is `owner`'s (Data/Deploy, Logic/Landing).
function CombatService.crush(owner: Pilot, feet: Vector3, radius: number, height: number)
	for target in bodies do
		local root = rootOf(target)
		local integrity = target:GetAttribute(INTEGRITY)
		if target == owner or root == nil or type(integrity) ~= "number" or integrity <= 0 then
			continue
		end
		if Landing.crushes(feet, root.Position, radius, height) then
			local shield = target:GetAttribute(SHIELD)
			applyDamage(
				owner,
				target,
				"Front",
				(integrity + (if type(shield) == "number" then shield else 0))
					* scaleOf(target, CombatService.TOUGHNESS)
					/ scaleOf(owner, CombatService.POWER),
				root.Position
			)
		end
	end
end

-- EnemyService answers for the enemies (EnemyTargets).
function CombatService.setEnemyTargets(targets: EnemyTargets)
	enemyTargets = targets
end

-- The first enemy a projectile's segment meets now (RocketService), and the distance.
function CombatService.castEnemies(origin: Vector3, direction: Vector3, length: number): (number?, number)
	if enemyTargets == nil then
		return nil, math.huge
	end
	return enemyTargets.cast(origin, direction, length)
end

-- An enemy hit `victim`'s Frame for `damage` from `from` (EnemyService): shield, then hull, the
-- pilot's damage direction, and the destruction at 0 hull. Enemies' explosions only ever hurt
-- the Frame they strike.
function CombatService.strike(victim: Pilot, damage: number, from: Vector3)
	local integrity = victim:GetAttribute(INTEGRITY)
	local root = rootOf(victim)
	if type(integrity) ~= "number" or integrity <= 0 or damage <= 0 or root == nil then
		return
	end
	local toward = Frames.chest(root) - from
	local last = lastSample(victim)
	local plate = last and toward.Magnitude > 1e-3 and guardStops(victim, last, from, toward.Unit, toward.Magnitude)
	if plate then
		return strikeGuard(nil, victim, damage, from + toward.Unit * plate)
	end
	local shield = victim:GetAttribute(SHIELD)
	local shieldLeft, left = Shield.absorb(if type(shield) == "number" then shield else 0, integrity, damage)
	if victim:GetAttribute(CombatService.INVULNERABLE) == true then
		shieldLeft, left = if type(shield) == "number" then shield else 0, integrity
	end
	victim:SetAttribute(SHIELD, shieldLeft)
	victim:SetAttribute(INTEGRITY, left)
	lastDamaged[victim] = time()
	if victim:IsA("Player") then
		Net.EnemyStrike.Fire(victim, { Zone = "Front", Damage = math.min(damage, 65535), From = from })
	end
	tellShield(victim, shield, shieldLeft, left)
	if left <= 0 then
		shutDown(victim, victim)
	end
end

-- Shields come back DELAY seconds after the last damage (Data/Shield).
local function regenerateShields(dt: number)
	local now = time()
	for player in bodies do
		local shield = player:GetAttribute(SHIELD)
		local hull = player:GetAttribute(INTEGRITY)
		local root = rootOf(player)
		if type(shield) ~= "number" or type(hull) ~= "number" or hull <= 0 or root == nil then
			continue
		end
		local max = FrameSimulation.integrityOf(root)
		local delay = Modules.shieldDelay(ShieldData.DELAY, FrameSimulation.systemOf(root))
		local since = now - (lastDamaged[player] or -math.huge)
		local next = Shield.regen(shield, max, since, dt, delay, ShieldData.REGEN_TIME)
		local rounded = math.floor(next + 0.5)
		if rounded ~= shield then
			player:SetAttribute(SHIELD, rounded)
		end
	end
end

function CombatService.addDestroyedHandler(handler: DestroyedHandler)
	table.insert(destroyedHandlers, handler)
end

-- Told when a pilot's shield breaks and their Frame still stands.
function CombatService.addShieldHandler(handler: (pilot: Pilot) -> ())
	table.insert(shieldHandlers, handler)
end

-- Told of all the damage one pilot does to another's Frame.
function CombatService.addDamagedHandler(handler: DamagedHandler)
	table.insert(damagedHandlers, handler)
end

-- Told when a bot's instant shot ends on something that is not a Frame.
function CombatService.setBotWorldHit(handler: BotWorldHit)
	botWorldHit = handler
end

-- Gives back up to `amount` of a standing Frame's hull if nothing has hurt it for `calm` seconds (the
-- repair stations). Returns how much.
function CombatService.repair(pilot: Pilot, amount: number, calm: number): number
	local hull = pilot:GetAttribute(INTEGRITY)
	local root = rootOf(pilot)
	if type(hull) ~= "number" or hull <= 0 or root == nil or time() - (lastDamaged[pilot] or -math.huge) < calm then
		return 0
	end
	local max = CombatService.hullOf(root)
	local next = math.min(max, hull + amount)
	pilot:SetAttribute(INTEGRITY, math.max(hull, next))
	return math.max(next - hull, 0)
end

-- A Frame's whole hull.
function CombatService.hullOf(root: BasePart): number
	local _, hull = FrameSimulation.integrityOf(root)
	return hull
end

-- How much of its hull a pilot's Frame has left, 0 to 1. Whole without one, or down and about to drop in.
function CombatService.hullShare(pilot: Pilot): number
	local root = rootOf(pilot)
	local hull = pilot:GetAttribute(INTEGRITY)
	if root == nil or type(hull) ~= "number" or hull <= 0 then
		return 1
	end
	return math.clamp(hull / CombatService.hullOf(root), 0, 1)
end

-- Leaves a Frame that just deployed with `share` of its hull.
function CombatService.wound(pilot: Pilot, share: number)
	local root = rootOf(pilot)
	if root and type(pilot:GetAttribute(INTEGRITY)) == "number" then
		pilot:SetAttribute(INTEGRITY, math.max(1, CombatService.hullOf(root) * share))
	end
end

-- Changes a deployed Frame's mission Modules (ModuleService). What they add to its Integrity and its
-- magazine it gets at once.
function CombatService.setModules(pilot: Pilot, modules: string)
	local root = rootOf(pilot)
	local hull, shield = pilot:GetAttribute(INTEGRITY), pilot:GetAttribute(SHIELD)
	if root == nil or type(hull) ~= "number" or type(shield) ~= "number" or hull <= 0 then
		return -- the next Frame they deploy comes with them
	end
	local oldShield, oldHull = FrameSimulation.integrityOf(root)
	local oldWeapon = FrameSimulation.weaponOf(root)
	root:SetAttribute(Attr.Modules, modules)
	local newShield, newHull = FrameSimulation.integrityOf(root)
	local newWeapon = FrameSimulation.weaponOf(root)
	pilot:SetAttribute(SHIELD, shield + newShield - oldShield)
	pilot:SetAttribute(INTEGRITY, hull + newHull - oldHull)
	local ammo = root:GetAttribute(Attr.Ammo)
	if oldWeapon and newWeapon and type(ammo) == "number" and ammo > 0 then
		root:SetAttribute(Attr.Ammo, ammo + newWeapon.magazine - oldWeapon.magazine)
	end
end

function CombatService.setBotAim(aim: BotAim)
	botAim = aim
end

-- The Frame reached 0: shut it down and blow it up. Nothing happens twice for the same Frame.
function shutDown(player: Pilot, by: Pilot)
	local frame = Frames.of(player)
	if frame == nil or player:GetAttribute(Destruction.DOWN) == true then
		return
	end
	player:SetAttribute(Destruction.DOWN, true)
	Net.FrameDestroyed.FireAll({ Victim = player, By = by })
	local chassis = frame:FindFirstChild("Chassis")
	local center = if chassis and chassis:IsA("Model") then chassis:GetPivot().Position else nil
	-- Fell off the map: nothing to see. The explosion is only drawn, it hurts nobody.
	if center and center.Y >= Workspace.FallenPartsDestroyHeight + Destruction.FALL_MARGIN then
		Net.FrameExploded.FireAll({ Player = player, At = center, Radius = Destruction.BLAST.radius })
	end
	-- What is left is drawn as flying pieces on each client (DestructionFxController): the hidden
	-- Frame holds still and stops colliding and taking shots, so it leaves no invisible wall.
	local root = frame.PrimaryPart
	if root then
		root.Anchored = true
	end
	for _, part in frame:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	for _, handler in destroyedHandlers do
		handler(player, by)
	end
end

-- Takes a Frame to 0 at once: the Roblox Reset button (self-destruction) or a fall off the map,
-- which may already have taken its parts.
function CombatService.destroy(player: Pilot)
	local integrity = player:GetAttribute(INTEGRITY)
	if type(integrity) ~= "number" or integrity <= 0 or Frames.of(player) == nil then
		return
	end
	player:SetAttribute(INTEGRITY, 0)
	shutDown(player, player)
end

-- The player left their Frame (back to the base): forget its hitboxes and Integrity.
function CombatService.unregisterFrame(player: Pilot)
	bodies[player] = nil
	history[player] = nil
	runs[player] = nil
	raises[player] = nil
	inertias[player] = nil
	poses[player] = nil
	player:SetAttribute(INTEGRITY, nil)
	player:SetAttribute(SHIELD, nil)
	player:SetAttribute(GUARD, nil)
	player:SetAttribute(Destruction.DOWN, nil)
	lastDamaged[player] = nil
end

-- The pilot is gone: a player who left, a bot taken away.
function CombatService.forget(pilot: Pilot)
	history[pilot] = nil
	runs[pilot] = nil
	raises[pilot] = nil
	inertias[pilot] = nil
	shots[pilot] = nil
	pending[pilot] = nil
	suspicion[pilot] = nil
	streaks[pilot] = nil
	bodies[pilot] = nil
	poses[pilot] = nil
	lastDamaged[pilot] = nil
end

-- A Frame that fell off the map is destroyed like any other.
local function checkFalls()
	local limit = Workspace.FallenPartsDestroyHeight + Destruction.FALL_MARGIN
	for _, player in Pilots.all() do
		local frame = Frames.of(player)
		if frame and player:GetAttribute(Destruction.DOWN) ~= true then
			local root = frame.PrimaryPart
			if root == nil or root.Position.Y < limit then
				CombatService.destroy(player)
			end
		end
	end
end

function CombatService.suspicionOf(player: Pilot): number
	return suspicion[player] or 0
end

function CombatService.Init()
	ShotGroups.register()
end

function CombatService.Start()
	FrameSimulation.setShotListener(onShot)
	Net.ShotReport.On(onReport)
	Net.SelfDestruct.On(function(player: Player)
		CombatService.destroy(player)
	end)
	RunService.Heartbeat:Connect(checkFalls)
	RunService.Heartbeat:Connect(regenerateShields)
	RunService.PostSimulation:Connect(function()
		recordHistory()
		judgeBotShots()
		sendShotFx()
		expire()
	end)
	Players.PlayerRemoving:Connect(CombatService.forget)
end

return CombatService
