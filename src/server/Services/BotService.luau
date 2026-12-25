--!strict
-- The bots: Frames driven by the server that fight exactly as a player's does (Shared/Pilots,
-- Data/Bots; asked by RAccess17 on 2026-12-21). Each is a Folder in ReplicatedStorage/Bots that
-- combat treats as a pilot. Here it gets a Frame, hands (a CombatInputs.Virtual the simulation
-- reads) and a brain (Logic/BotBrain) that moves them; after its destruction it stands up again
-- where it started. The simulation, hitboxes, shots, abilities and effects are the players' own code.
-- The hostile Frames of a mission are bots too (BotService.hunt): they drop from the sky, always
-- fight, split their fire between the squad and the Relay, and once destroyed do not come back.
-- And so are those that fill an arena match (BotService.duel): every Frame in it is their rival, bots too.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Ability = require(ReplicatedStorage.Shared.Logic.Ability)
local AbilityService = require(script.Parent.AbilityService)
local BotBrain = require(ReplicatedStorage.Shared.Logic.BotBrain)
local Bots = require(ReplicatedStorage.Shared.Data.Bots)
local Build = require(ReplicatedStorage.Shared.Logic.Build)
local CombatInputs = require(ReplicatedStorage.Shared.Simulation.CombatInputs)
local CombatService = require(script.Parent.CombatService)
local Deploy = require(ReplicatedStorage.Shared.Data.Deploy)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local FrameBuilder = require(ReplicatedStorage.Shared.FrameBuilder)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local RocketService = require(script.Parent.RocketService)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Steering = require(ReplicatedStorage.Shared.Logic.Steering)
local Teams = require(ReplicatedStorage.Shared.Teams)
local ThermiteService = require(script.Parent.ThermiteService)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

type Pilot = Pilots.Pilot

local BotService = {}

BotService.MODE = "Mode" -- attribute on the Bots folder: what every bot does

local Attr = FrameSimulation.Attr
local STEER_BOX = Vector3.new(14, 8, 2) -- studs: about as wide as a Frame
local THREAT = 1 -- a test bot reacts and fights as this threat's enemies

-- What a hostile Frame is sent for.
export type Hunt = {
	players: { Player }, -- the squad, as it changes
	relay: BasePart,
	threat: number, -- 1 to 4 (Data/Enemies.FAIR)
	toughness: number, -- times its chassis's Integrity
	power: number, -- times its weapons' damage
	onRelayHit: (damage: number) -> (),
	onDestroyed: () -> (),
}

-- What a match's bot fights for.
export type Duel = {
	level: number, -- how good a pilot it is (Data/Bots.SKILL)
	rivals: () -> { Pilot }, -- everyone in the match, itself too
	landing: (pilot: Pilot) -> CFrame?, -- where it drops in, each time
}

type Bot = {
	pilot: Folder,
	hunt: Hunt?,
	duel: Duel?,
	fixed: BotBrain.Mode?, -- a practice Frame of the range: always does this, and nothing hurts it
	engaged: Player?, -- whose attack turn it holds
	onRelay: boolean, -- goes for the Relay now
	moodLeft: number, -- seconds until it thinks again whether to
	side: number, -- the way it goes around things, -1 or 1
	slots: { [string]: string },
	home: CFrame, -- where its feet stand, facing its way
	hands: CombatInputs.Virtual,
	memory: BotBrain.Memory,
	bornAt: number,
	think: number, -- seconds until the next decision
	rival: Pilot?,
	seenSince: number?, -- time() it last came to see its rival
	sees: boolean,
	respawnAt: number?,
}

local bots: { [Pilot]: Bot } = {}
local folder: Folder
local nextId = 0
local random = Random.new()
local sight = ShotGroups.params(ShotGroups.SIGHT)

-- One the development room added, that its panel rules.
local function isDev(bot: Bot): boolean
	return bot.hunt == nil and bot.fixed == nil and bot.duel == nil
end

-- How good a pilot it is (Data/Bots.SKILL).
local function levelOf(bot: Bot): number
	return if bot.hunt then bot.hunt.threat elseif bot.duel then bot.duel.level else THREAT
end

local function number(root: BasePart, name: string): number
	local value = root:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- A player's Frame a bot may fight: standing, not a wreck.
local function rivalRoot(player: Pilot): BasePart?
	if player:GetAttribute(Destruction.DOWN) == true then
		return nil
	end
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	return if root and root:GetAttribute(Attr.Arriving) ~= true then root else nil
end

-- Stands a bot's Frame at its home. Returns why it could not.
local function standUp(bot: Bot): string?
	local drops = bot.hunt ~= nil or bot.duel ~= nil -- from the sky, as a player does
	if bot.duel then
		bot.home = bot.duel.landing(bot.pilot) or bot.home
	end
	local frame, problem = FrameBuilder.build({
		slots = bot.slots,
		weight = Build.totals(bot.slots, MechaParts).weight,
		at = if drops then bot.home + Vector3.new(0, Deploy.ARRIVE_HEIGHT, 0) else bot.home,
		arriving = drops,
		hostile = true,
	})
	local root = frame and frame.PrimaryPart
	if frame == nil or root == nil then
		return problem or "the Frame could not be built"
	end
	local value = bot.pilot:FindFirstChild(Pilots.FRAME) :: ObjectValue
	local old = value.Value
	frame.Name = bot.pilot.Name
	CombatService.registerFrame(bot.pilot, frame, bot.slots.Chassis)
	bot.pilot:SetAttribute(Destruction.DOWN, nil)
	bot.hands.down = {}
	bot.hands.move = Vector2.zero
	bot.hands.look = bot.home.Rotation
	bot.memory = BotBrain.new()
	bot.bornAt = time()
	bot.rival, bot.seenSince, bot.sees, bot.respawnAt = nil, nil, false, nil
	frame.Parent = Workspace
	value.Value = frame
	if old then
		old:Destroy()
	end
	return nil
end

local function create(
	slots: { [string]: string },
	home: CFrame,
	hunt: Hunt?,
	fixed: BotBrain.Mode?,
	duel: Duel?
): string?
	nextId += 1
	local pilot = Instance.new("Folder")
	pilot.Name = string.format(if hunt then "HOSTIL-%02d" elseif fixed then "DIANA-%02d" else "BOT-%02d", nextId)
	pilot:SetAttribute(Pilots.ID, -nextId)
	if hunt then
		pilot:SetAttribute(CombatService.TOUGHNESS, hunt.toughness)
		pilot:SetAttribute(CombatService.POWER, hunt.power)
	elseif duel then
		pilot:SetAttribute(Teams.MATCH, true)
	else
		pilot:SetAttribute(CombatService.INVULNERABLE, fixed ~= nil or folder:GetAttribute(CombatService.INVULNERABLE))
	end
	local value = Instance.new("ObjectValue")
	value.Name = Pilots.FRAME
	value.Parent = pilot
	pilot.Parent = folder
	local bot: Bot = {
		pilot = pilot,
		hunt = hunt,
		duel = duel,
		fixed = fixed,
		engaged = nil,
		onRelay = false,
		moodLeft = 0,
		side = if random:NextNumber() < 0.5 then -1 else 1,
		slots = slots,
		home = home,
		hands = { down = {}, move = Vector2.zero, look = home.Rotation },
		memory = BotBrain.new(),
		bornAt = time(),
		think = 0,
		rival = nil,
		seenSince = nil,
		sees = false,
		respawnAt = nil,
	}
	bots[pilot] = bot
	FrameSimulation.setVirtual(pilot, bot.hands)
	local problem = standUp(bot)
	if problem then
		BotService.remove(pilot)
	end
	return problem
end

-- A new bot with `slots`, its feet at `home`. Returns why it could not come.
function BotService.add(slots: { [string]: string }, home: CFrame): string?
	if BotService.count() >= Bots.MAX then
		return `no more than {Bots.MAX} bots`
	end
	return create(slots, home, nil, nil)
end

-- A practice Frame for the range, that only does `does`. Returns why it could not come.
function BotService.addTarget(slots: { [string]: string }, home: CFrame, does: BotBrain.Mode): string?
	return create(slots, home, nil, does)
end

-- Whether they are standing.
function BotService.hasTargets(): boolean
	for _, bot in bots do
		if bot.fixed then
			return true
		end
	end
	return false
end

-- Takes the range's practice Frames away.
function BotService.clearTargets()
	for pilot, bot in table.clone(bots) do
		if bot.fixed then
			BotService.remove(pilot)
		end
	end
end

-- A hostile Frame that drops at `home` for a mission. Returns why it could not come.
function BotService.hunt(home: CFrame, hunt: Hunt): string?
	return create(Enemies.ELITE.slots, home, hunt, nil)
end

-- A bot for an arena match. Returns why it could not come.
function BotService.duel(slots: { [string]: string }, duel: Duel): string?
	return create(slots, CFrame.identity, nil, nil, duel)
end

-- Leaves `most` bots in the match. Returns how many there are.
function BotService.keepDuel(most: number): number
	local kept = 0
	for pilot, bot in table.clone(bots) do
		if bot.duel then
			if kept < most then
				kept += 1
			else
				BotService.remove(pilot)
			end
		end
	end
	return kept
end

-- The hostile Frames still fighting.
function BotService.hunting(): number
	local standing = 0
	for _, bot in bots do
		if bot.hunt and bot.respawnAt == nil then
			standing += 1
		end
	end
	return standing
end

function BotService.isHunting(pilot: Pilot): boolean
	local bot = bots[pilot]
	return bot ~= nil and bot.hunt ~= nil
end

-- How many of them hold one of `player`'s attack turns (docs/pve-pvp.md, "Juego limpio").
function BotService.engaging(player: Player): number
	local held = 0
	for _, bot in bots do
		if bot.engaged == player and bot.respawnAt == nil then
			held += 1
		end
	end
	return held
end

function BotService.remove(pilot: Pilot)
	if bots[pilot] == nil then
		return
	end
	bots[pilot] = nil
	FrameSimulation.setVirtual(pilot, nil)
	CombatService.forget(pilot)
	AbilityService.forget(pilot)
	local frame = Pilots.body(pilot)
	pilot:Destroy()
	if frame then
		frame:Destroy()
	end
end

-- Takes the development room's bots away.
function BotService.clear()
	for pilot, bot in table.clone(bots) do
		if isDev(bot) then
			BotService.remove(pilot)
		end
	end
end

-- Takes a mission's hostile Frames away.
function BotService.clearHunt()
	for pilot, bot in table.clone(bots) do
		if bot.hunt then
			BotService.remove(pilot)
		end
	end
end

-- Of the development room's.
function BotService.count(): number
	local found = 0
	for _, bot in bots do
		if isDev(bot) then
			found += 1
		end
	end
	return found
end

-- What every bot does from now on; each goes back to where it started.
function BotService.setMode(mode: BotBrain.Mode)
	folder:SetAttribute(BotService.MODE, mode)
	for _, bot in bots do
		if bot.respawnAt == nil and isDev(bot) then
			standUp(bot)
		end
	end
end

-- Whether hits take anything from the bots.
function BotService.setInvulnerable(on: boolean)
	folder:SetAttribute(CombatService.INVULNERABLE, on)
	for pilot, bot in bots do
		if isDev(bot) then
			pilot:SetAttribute(CombatService.INVULNERABLE, on)
		end
	end
end

local function mode(bot: Bot): BotBrain.Mode
	if bot.hunt or bot.duel then
		return "Fight"
	elseif bot.fixed then
		return bot.fixed
	end
	local value = folder:GetAttribute(BotService.MODE)
	return if table.find(BotBrain.MODES, value :: any) then value :: BotBrain.Mode else "Still"
end

-- Everyone it may have for a rival.
local function rivalsOf(bot: Bot): { Pilot }
	if bot.hunt then
		return bot.hunt.players :: any
	end
	return if bot.duel then bot.duel.rivals() else Players:GetPlayers() :: any
end

-- The nearest one it sees, or the nearest at all.
local function chooseRival(bot: Bot, eye: Vector3): (Pilot?, boolean)
	local best: Pilot?, bestSeen, bestDistance = nil, false, math.huge
	for _, player in rivalsOf(bot) do
		local root = if player == bot.pilot or Teams.allies(bot.pilot, player) then nil else rivalRoot(player)
		if root == nil or FrameSimulation.cloaked(root) then
			continue
		end
		local toward = root.Position - eye
		local distance = toward.Magnitude
		if distance > Bots.SIGHT and bot.hunt == nil then
			continue
		end
		local seen = Workspace:Raycast(eye, toward, sight) == nil
		if (seen and not bestSeen) or (seen == bestSeen and distance < bestDistance) then
			best, bestSeen, bestDistance = player, seen, distance
		end
	end
	return best, bestSeen
end

-- Where to aim to meet the rival: ahead of it with a rocket, by the time the rocket takes.
local function aimPoint(root: BasePart, eye: Vector3, rival: BasePart): Vector3
	local weapon = Weapons[root:GetAttribute(Attr.Weapon) :: string]
	local rocket = weapon and weapon.rocket
	local at = rival.Position
	if rocket then
		local v = rival.AssemblyLinearVelocity
		at += Vector3.new(v.X, 0, v.Z) * ((at - eye).Magnitude / rocket.speed)
	end
	return at
end

-- The Relay, if this bot goes for it now: with no rival in sight, or in the mood to.
local function relayOf(bot: Bot): BasePart?
	return if bot.hunt and bot.onRelay then bot.hunt.relay else nil
end

local function seesRelay(eye: Vector3, relay: BasePart): boolean
	local hit = Workspace:Raycast(eye, relay.Position - eye, sight)
	return hit == nil or (relay.Parent ~= nil and hit.Instance:IsDescendantOf(relay.Parent))
end

-- Turns a wish to walk (right, ahead, as the bot looks) away from the walls in its way.
local function steer(bot: Bot, root: BasePart, move: Vector2): Vector2
	if move.Magnitude < 1e-3 then
		return move
	end
	local look = bot.hands.look.LookVector
	local yaw = CFrame.lookAlong(root.Position, Vector3.new(look.X, 0, look.Z))
	local wanted = yaw:VectorToWorldSpace(Vector3.new(move.X, 0, -move.Y)).Unit
	local angle, side = Steering.around(bot.side, function(turned: number): boolean
		local way = CFrame.Angles(0, turned, 0):VectorToWorldSpace(wanted)
		return Workspace:Blockcast(
			CFrame.lookAlong(root.Position, way),
			STEER_BOX,
			way * Bots.LOOK_AHEAD,
			ShotGroups.params(ShotGroups.SIGHT)
		) == nil
	end)
	bot.side = side
	if angle == 0 then
		return move
	end
	local way = yaw:VectorToObjectSpace(CFrame.Angles(0, angle, 0):VectorToWorldSpace(wanted))
	return Vector2.new(way.X, -way.Z) * math.min(move.Magnitude, 1)
end

-- Whether a hostile Frame may attack `player`: each has only so many turns.
local function mayEngage(bot: Bot, player: Player): boolean
	local hunt = bot.hunt
	if hunt == nil or bot.engaged == player then
		return true
	end
	local caps = Enemies.FAIR.rangedTurns
	return BotService.engaging(player) < caps[math.clamp(hunt.threat, 1, #caps)]
end

local function think(bot: Bot, root: BasePart)
	if root:GetAttribute(Attr.Arriving) == true then
		return -- still in the sky
	end
	local eye = FrameSimulation.eye(root)
	local rival, sees = chooseRival(bot, eye)
	if rival ~= bot.rival or not sees then
		bot.seenSince = nil
	end
	if sees and bot.seenSince == nil then
		bot.seenSince = time()
	end
	bot.rival, bot.sees = rival, sees
	local hunt = bot.hunt
	if hunt then
		bot.moodLeft -= Bots.THINK
		if bot.moodLeft <= 0 then
			bot.moodLeft = Enemies.ELITE.moodTime
			bot.onRelay = random:NextNumber() < Enemies.ELITE.relayChance
		end
		if not sees then
			bot.onRelay = true
		end
	end
	local relay = relayOf(bot)
	local reacted = false
	if relay then
		sees = seesRelay(eye, relay)
		reacted = true
		bot.engaged = nil
	elseif rival and sees and mayEngage(bot, rival :: any) then
		local reaction = Enemies.FAIR.reaction[levelOf(bot)]
		reacted = bot.seenSince ~= nil and time() - bot.seenSince >= reaction
		bot.engaged = if hunt then rival :: any else nil
	else
		bot.engaged = nil
	end
	local other = relay or (rival and rivalRoot(rival))
	local look = bot.hands.look.LookVector
	local toward = other and aimPoint(root, eye, other) - eye
	local shoulder = Abilities[bot.slots.Shoulder]
	local held = Weapons[root:GetAttribute(Attr.Weapon) :: string]
	local hands = BotBrain.think(
		mode(bot),
		bot.memory,
		{
			clock = time() - bot.bornAt,
			distance = toward and toward.Magnitude,
			visible = sees,
			close = held ~= nil and held.maxRange < Bots.FIGHT.closeReach,
			off = if toward then Ability.angleOff(look.X, look.Y, look.Z, toward.X, toward.Y, toward.Z) else math.pi,
			reacted = reacted,
			object = relay ~= nil,
			tacticalReady = number(root, Attr.TacCd) <= 0,
			guard = FrameSimulation.guardOf(root) ~= nil,
			cloak = FrameSimulation.cloakOf(root) ~= nil,
			cloaked = number(root, Attr.Cloak) > 0,
			guarding = FrameSimulation.guarding(root),
			shoulderReady = number(root, Attr.ShoCd) <= 0 and not FrameSimulation.shoulderBusy(root),
			shoulderLocks = shoulder ~= nil and shoulder.salvo ~= nil and shoulder.salvo.lock ~= nil,
			lock = if rival then AbilityService.lockOn(bot.pilot, rival) else 0,
			incoming = RocketService.incoming(bot.pilot, root.Position) or ThermiteService.under(bot.pilot, root),
		},
		Bots.THINK,
		function()
			return random:NextNumber()
		end,
		levelOf(bot)
	)
	bot.hands.move = if mode(bot) == "Fight" or mode(bot) == "Brawl"
		then steer(bot, root, Vector2.new(hands.moveX, hands.moveY))
		else Vector2.new(hands.moveX, hands.moveY)
	bot.hands.down = {
		Run = hands.run,
		Dash = hands.dash,
		Fire = hands.fire,
		Tactical = hands.tactical,
		Shoulder = hands.shoulder,
		Melee = hands.melee,
	}
end

-- Turns the bot's look toward its rival, as fast as it may. The dummies keep looking their way.
local function turn(bot: Bot, root: BasePart, dt: number)
	local now = mode(bot)
	local rival = if now == "Shoot" or now == "Guard" or now == "Brawl" or now == "Fight" then bot.rival else nil
	local other = relayOf(bot) or (rival and rivalRoot(rival))
	local eye = FrameSimulation.eye(root)
	local want = if other then CFrame.lookAt(eye, aimPoint(root, eye, other)).Rotation else bot.home.Rotation
	local have = bot.hands.look
	local angle = math.acos(math.clamp(have.LookVector:Dot(want.LookVector), -1, 1))
	bot.hands.look = if angle < 1e-3
		then want
		else have:Lerp(want, math.min(1, BotBrain.skill(levelOf(bot)).turn * dt / angle))
end

local function step(dt: number)
	for _, bot in table.clone(bots) do
		if bot.respawnAt then
			if time() >= bot.respawnAt then
				if bot.hunt then
					BotService.remove(bot.pilot)
				else
					standUp(bot)
				end
			end
			continue
		end
		local frame = Frames.of(bot.pilot)
		local root = frame and frame.PrimaryPart
		if root == nil then
			continue
		end
		turn(bot, root, dt)
		bot.think -= dt
		if bot.think <= 0 then
			bot.think = Bots.THINK
			think(bot, root)
		end
	end
end

-- The fairness rules on its instant shots (docs/pve-pvp.md, "Juego limpio"): some pass beside the rival.
local function aim(pilot: Pilot, origin: Vector3, direction: Vector3): Vector3
	local bot = bots[pilot]
	local other = bot and bot.rival and rivalRoot(bot.rival)
	if bot == nil or other == nil or bot.onRelay then
		return direction
	end
	local tracked = if bot.seenSince then time() - bot.seenSince else 0
	if random:NextNumber() < BotBrain.hitChance(tracked, number(other, Attr.DashLeft) > 0, levelOf(bot)) then
		return direction
	end
	local frame = Frames.of(pilot)
	local weapon = frame and frame.PrimaryPart and Weapons[frame.PrimaryPart:GetAttribute(Attr.Weapon) :: string]
	local distance = (other.Position - origin).Magnitude
	local off = BotBrain.missAngle(distance, if weapon then weapon.spread else 0, random:NextNumber())
	local side = if random:NextNumber() < 0.5 then -1 else 1
	return (CFrame.lookAlong(Vector3.zero, direction) * CFrame.Angles(
		off * random:NextNumber(-0.15, 0.3),
		off * side,
		0
	)).LookVector
end

function BotService.Init()
	folder = Instance.new("Folder")
	folder.Name = Pilots.FOLDER
	folder:SetAttribute(BotService.MODE, "Still")
	folder.Parent = ReplicatedStorage
end

function BotService.Start()
	CombatService.setBotAim(aim)
	CombatService.addDestroyedHandler(function(pilot: Pilot)
		local bot = bots[pilot]
		if bot then
			bot.respawnAt = time()
				+ (if bot.hunt then Enemies.ELITE.wreck elseif bot.duel then Destruction.RESPAWN_TIME else Bots.RESPAWN)
			bot.engaged = nil
			if bot.hunt then
				bot.hunt.onDestroyed()
			end
		end
	end)
	-- A hostile Frame's shots on the Relay.
	CombatService.setBotWorldHit(function(pilot: Pilot, hit: Instance, damage: number)
		local bot = bots[pilot]
		local hunt = bot and bot.hunt
		local relay = hunt and hunt.relay.Parent
		if hunt and relay and hit:IsDescendantOf(relay) then
			hunt.onRelayHit(damage * hunt.power * Enemies.ELITE.relayShare)
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return BotService
