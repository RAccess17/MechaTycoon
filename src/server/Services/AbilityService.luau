--!strict
-- What the Tactical and Shoulder abilities do to others (docs/combate-controles.md, "Tácticos y
-- Hombros"; behaviors chosen by RAccess17 on 2026-12-21). The simulation decides when one acts
-- (FrameSimulation, Logic/Ability); from there, all on the server:
-- - Repulsor: for its window, shoves the rivals and enemies in its cone once each, and turns back
--   the projectiles that cross it, which become the user's (RocketService.setDeflector).
-- - Shoulder salvos: launches their projectiles one by one along the pilot's aim at each moment.
-- - The Micro-rockets' lock: keeps each pilot's target and progress from where they really aim and
--   sees, and tells only them. A full lock when the salvo starts makes it guided, and stays on for a
--   moment after the aim leaves the target, so a pilot can look aside, or have the target go behind
--   cover, and curve the salvo in.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local Arc = require(ReplicatedStorage.Shared.Logic.Arc)
local CombatService = require(script.Parent.CombatService)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local EnemyService = require(script.Parent.EnemyService)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local PlasmaService = require(script.Parent.PlasmaService)
local RocketPath = require(ReplicatedStorage.Shared.Logic.RocketPath)
local RocketService = require(script.Parent.RocketService)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)
local WarningService = require(script.Parent.WarningService)

type Pilot = Pilots.Pilot

local AbilityService = {}

local Attr = FrameSimulation.Attr
local GROUND_DEPTH = 300 -- studs below the aim where a lobbed salvo looks for the ground
local GUIDED_WARNING = 2.5 -- seconds a guided salvo's target stays warned once it leaves
local LOCK_PERIOD = 0.05 -- seconds between two looks for each pilot's target

type Use = { player: Pilot, slot: FrameSimulation.AbilitySlot, partId: string, use: number }
type Wave = {
	player: Pilot,
	repulse: Abilities.Repulse,
	left: number,
	frames: { [Pilot]: true }, -- already shoved by this use
	enemies: { [number]: true },
}
type Launch = {
	player: Pilot,
	salvo: Abilities.Salvo,
	count: number, -- of its projectiles: a Module may add some
	use: number,
	next: number, -- index of the next projectile
	wait: number, -- seconds until it leaves
	target: RocketService.Target?,
}
type LockOn = {
	target: RocketService.Target?,
	progress: number,
	kept: number, -- seconds a full lock still stays on without the target
	sent: string, -- what its pilot was last told
}

-- Acted during the simulation step, handled after it.
local uses: { Use } = {}
local waves: { Wave } = {}
local launches: { Launch } = {}
local locks: { [Pilot]: LockOn } = {}
local shovedAt: { [Pilot]: number } = {}
local sinceLocks = 0

local sight = ShotGroups.params(ShotGroups.SIGHT)

local function clear(from: Vector3, to: Vector3): boolean
	return Workspace:Raycast(from, to - from, sight) == nil
end

-- A Frame that can act or be acted on: standing on the ground, not a wreck.
local function liveRoot(player: Pilot): BasePart?
	if player:GetAttribute(Destruction.DOWN) == true then
		return nil
	end
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	return if root and root:GetAttribute(Attr.Arriving) ~= true then root else nil
end

local function aimOf(player: Pilot, root: BasePart): (Vector3, CFrame)
	return FrameSimulation.eye(root), FrameSimulation.lookOf(player).Rotation
end

local function inCone(repulse: Abilities.Repulse, eye: Vector3, look: Vector3, point: Vector3): boolean
	local d = point - eye
	return d.Magnitude <= repulse.range and Ability.angleOff(look.X, look.Y, look.Z, d.X, d.Y, d.Z) <= repulse.angle
end

local function flat(vector: Vector3, fallback: Vector3): Vector3
	local v = Vector3.new(vector.X, 0, vector.Z)
	return if v.Magnitude > 1e-3 then v.Unit else fallback
end

-- Shoves whatever has come into the wave since the last step.
local function push(wave: Wave)
	local root = liveRoot(wave.player)
	if root == nil then
		wave.left = 0
		return
	end
	local repulse = wave.repulse
	local eye, turn = aimOf(wave.player, root)
	local look = turn.LookVector
	local now = time()
	for _, other in Pilots.all() do
		if other == wave.player or wave.frames[other] or Teams.allies(wave.player, other) then
			continue
		end
		local otherRoot = liveRoot(other)
		if
			otherRoot
			and inCone(repulse, eye, look, otherRoot.Position)
			and clear(eye, otherRoot.Position)
			and now - (shovedAt[other] or -math.huge) >= repulse.immunity
		then
			wave.frames[other] = true
			shovedAt[other] = now
			local away = flat(otherRoot.Position - root.Position, flat(look, Vector3.zAxis))
			FrameSimulation.shove(otherRoot, away, repulse.push.distance, repulse.push.time)
			FrameSimulation.breakBlow(otherRoot)
		end
	end
	for id, position in EnemyService.positions() do
		if not wave.enemies[id] and inCone(repulse, eye, look, position) and clear(eye, position) then
			wave.enemies[id] = true
			local d = position - eye
			local away = if d.Magnitude > 1e-3 then d.Unit else look
			EnemyService.repel(id, away, repulse.push.distance, repulse.push.time)
		end
	end
end

-- A rival projectile inside an active wave goes where that wave's pilot looks (RocketService). Without an
-- owner it is a drone's plasma (PlasmaService).
local function deflect(owner: Pilot?, position: Vector3): (Pilot?, Vector3?)
	for _, wave in waves do
		if owner and (wave.player == owner or Teams.allies(wave.player, owner)) then
			continue
		end
		local root = liveRoot(wave.player)
		if root then
			local eye, turn = aimOf(wave.player, root)
			if inCone(wave.repulse, eye, turn.LookVector, position) then
				return wave.player, turn.LookVector
			end
		end
	end
	return nil, nil
end

local function begin(use: Use)
	local ability = Abilities[use.partId]
	if ability.repulse then
		local wave: Wave = {
			player = use.player,
			repulse = ability.repulse,
			left = ability.repulse.window,
			frames = {},
			enemies = {},
		}
		table.insert(waves, wave)
	end
	if ability.salvo then
		local lock = locks[use.player]
		local root = liveRoot(use.player)
		table.insert(launches, {
			player = use.player,
			salvo = ability.salvo,
			count = ability.salvo.count + (if root then FrameSimulation.systemOf(root).salvo else 0),
			use = use.use,
			next = 1,
			wait = 0,
			target = if ability.salvo.lock and lock and lock.progress >= 1 then lock.target else nil,
		})
		local prey = launches[#launches].target
		if prey and prey.player then
			WarningService.hold(use.player, prey.player, GUIDED_WARNING)
		end
	end
end

-- The ground a lobbed shell goes to: under whatever the pilot aims at, no further than its reach.
local function groundAt(player: Pilot, eye: Vector3, look: Vector3, reach: number): Vector3
	local far = reach
	local wall = Workspace:Raycast(eye, look * reach, sight)
	if wall then
		far = wall.Distance
	end
	local rival, _, rivalFar = CombatService.castFrames(eye, look, far, player)
	local enemy, enemyFar = CombatService.castEnemies(eye, look, far)
	far = math.min(far, if rival then rivalFar else far, if enemy then enemyFar else far)
	local at = eye + look * far
	local ground = Workspace:Raycast(at - look + Vector3.yAxis, Vector3.new(0, -GROUND_DEPTH, 0), sight)
	return if ground then ground.Position else at
end

-- Launches what is due. Returns whether the salvo is over.
local function stepLaunch(launch: Launch, dt: number): boolean
	local root = liveRoot(launch.player)
	if root == nil then
		return true
	end
	local salvo = launch.salvo
	launch.wait -= dt
	while launch.wait <= 0 and launch.next <= launch.count do
		local eye, turn = aimOf(launch.player, root)
		-- Only a guided salvo fans out, to come at its target from all around. Without a lock every
		-- rocket goes straight where the pilot aims (RAccess17, 2026-12-21).
		local yaw, pitch = Ability.fan(launch.next, launch.count, if launch.target then salvo.fan else 0)
		local wander = salvo.projectile.wander
		if wander then
			yaw, pitch = RocketPath.scatter(RocketPath.seed(launch.use, launch.next), wander)
		end
		local direction = (turn * CFrame.Angles(pitch, yaw, 0)).LookVector
		local velocity: Vector3? = nil
		local arc = salvo.projectile.arc
		if arc then
			-- Each shell takes its own aim, so sweeping it spaces them out.
			local way = groundAt(launch.player, eye, turn.LookVector, arc.reach) - eye
			local vx, vy, vz = Arc.launch(arc, way.X, way.Y, way.Z)
			local v = Vector3.new(vx, vy, vz)
			velocity, direction = v, v.Unit
		end
		RocketService.launch(
			launch.player,
			"Shoulder",
			launch.use,
			launch.next,
			eye,
			direction,
			salvo.projectile,
			launch.target,
			velocity
		)
		launch.next += 1
		launch.wait += salvo.interval
	end
	return launch.next > launch.count
end

-- Whether a lock may stay on (or start on) something at `point`.
local function aimedAt(
	lock: Abilities.Lock,
	eye: Vector3,
	look: Vector3,
	point: Vector3,
	angle: number
): (boolean, number)
	local d = point - eye
	local off = Ability.angleOff(look.X, look.Y, look.Z, d.X, d.Y, d.Z)
	return d.Magnitude <= lock.range and off <= angle, off
end

local function pointOf(target: RocketService.Target): Vector3?
	if target.enemy then
		return EnemyService.positionOf(target.enemy)
	end
	local root = target.player and liveRoot(target.player)
	return root and Frames.chest(root)
end

type Candidate = { target: RocketService.Target, point: Vector3, off: number }

-- The visible target closest to the aim, if any is near enough.
local function acquire(player: Pilot, lock: Abilities.Lock, eye: Vector3, look: Vector3): RocketService.Target?
	local near: { Candidate } = {}
	for id, position in EnemyService.positions() do
		local ok, off = aimedAt(lock, eye, look, position, lock.angle)
		if ok then
			table.insert(near, { target = { enemy = id, player = nil }, point = position, off = off })
		end
	end
	for _, other in Pilots.all() do
		local root = if other ~= player and not Teams.allies(player, other) then liveRoot(other) else nil
		if root and not FrameSimulation.hides(root, eye) then
			local chest = Frames.chest(root)
			local ok, off = aimedAt(lock, eye, look, chest, lock.angle)
			if ok then
				table.insert(near, { target = { player = other, enemy = nil }, point = chest, off = off })
			end
		end
	end
	table.sort(near, function(a: Candidate, b: Candidate): boolean
		return a.off < b.off
	end)
	for _, candidate in near do
		if clear(eye, candidate.point) then
			return candidate.target
		end
	end
	return nil
end

local function send(player: Pilot, state: LockOn, away: boolean)
	local target = state.target
	-- Only with the aim off it: what is left of it, in hundredths of a second.
	local kept = if away and target then math.ceil(state.kept * 100) else 0
	local progress = math.floor(state.progress * 100 + 0.5)
	local name = if target == nil
		then ""
		elseif target.enemy then `e{target.enemy}`
		else `p{Pilots.id(target.player :: Pilot)}`
	local lock = `{name}:{progress}:{kept}`
	if lock == state.sent then
		return
	end
	state.sent = lock
	WarningService.set(player, "Lock", target and target.player, if progress >= 100 then "Locked" else "Locking")
	if not player:IsA("Player") then
		return -- a bot has no screen: its brain asks AbilityService.lockOn
	end
	Net.LockState.Fire(player, {
		Target = target and target.player,
		Enemy = target and target.enemy,
		Progress = progress,
		Kept = kept,
	})
end

-- The pilot's lock, made the first time it is asked for.
local function lockOf(player: Pilot): LockOn
	local state = locks[player]
	if state == nil then
		local new: LockOn = { target = nil, progress = 0, kept = 0, sent = ":0:0" }
		locks[player] = new
		return new
	end
	return state
end

local function stepLock(player: Pilot, dt: number)
	local root = liveRoot(player)
	local ability = root and Abilities[root:GetAttribute(Attr.Shoulder) :: string]
	local lock = ability and ability.salvo and ability.salvo.lock
	local cooldown = root and root:GetAttribute(Attr.ShoCd)
	local state = lockOf(player)
	if root == nil or lock == nil or (type(cooldown) == "number" and cooldown > 0) then
		state.target, state.progress, state.kept = nil, 0, 0
		send(player, state, false)
		return
	end
	local eye, turn = aimOf(player, root)
	local look = turn.LookVector
	local target = state.target
	local point = target and pointOf(target)
	local prey = target and target.player and liveRoot(target.player)
	if prey and FrameSimulation.hides(prey, eye) then
		point = nil -- camouflaged: as good as gone
	end
	local held = false
	if target and point == nil then
		-- Gone: nothing to hold on to.
		state.target, state.progress, state.kept = nil, 0, 0
	elseif target and point then
		held = aimedAt(lock, eye, look, point, lock.hold) and clear(eye, point)
		state.progress, state.kept = Ability.lockStep(state.progress, state.kept, held, lock, dt)
		if state.progress <= 0 then
			state.target = nil
		end
	end
	if state.target == nil then
		state.target = acquire(player, lock, eye, look)
		held = true
	end
	send(player, state, not held)
end

local steppedAt: number? = nil
local function step()
	local now = time()
	local dt = now - (steppedAt or now)
	steppedAt = now
	for _, use in uses do
		begin(use)
	end
	table.clear(uses)
	for i = #waves, 1, -1 do
		local wave = waves[i]
		push(wave)
		wave.left -= dt
		if wave.left <= 0 or wave.player.Parent == nil then
			table.remove(waves, i)
		end
	end
	for i = #launches, 1, -1 do
		if launches[i].player.Parent == nil or stepLaunch(launches[i], dt) then
			table.remove(launches, i)
		end
	end
	sinceLocks += dt
	if sinceLocks >= LOCK_PERIOD then
		for _, player in Pilots.all() do
			stepLock(player, sinceLocks)
		end
		sinceLocks = 0
	end
end

-- How far a pilot's lock is on `target` (0 to 1), for a bot's brain.
function AbilityService.lockOn(pilot: Pilot, target: Pilot): number
	local state = locks[pilot]
	return if state and state.target and state.target.player == target then state.progress else 0
end

-- A bot was taken away.
function AbilityService.forget(pilot: Pilot)
	locks[pilot] = nil
	shovedAt[pilot] = nil
end

function AbilityService.Init() end

function AbilityService.Start()
	FrameSimulation.setAbilityListener(function(player, slot, partId, use)
		table.insert(uses, { player = player, slot = slot, partId = partId, use = use })
	end)
	RocketService.setDeflector(deflect)
	PlasmaService.setDeflector(function(position: Vector3): (Pilot?, Vector3?)
		return deflect(nil, position)
	end)
	RunService.PostSimulation:Connect(step)
	Players.PlayerRemoving:Connect(AbilityService.forget)
end

return AbilityService
