--!strict
-- The bots: Frames driven by the server that fight exactly as a player's does (Shared/Pilots,
-- Data/Bots; asked by RAccess17 on 2026-12-21). Each is a Folder in ReplicatedStorage/Bots that
-- combat treats as a pilot. Here it gets a Frame, hands (a CombatInputs.Virtual the simulation
-- reads) and a brain (Logic/BotBrain) that moves them; after its destruction it stands up again
-- where it started. The simulation, hitboxes, shots, abilities and effects are the players' own code.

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
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local Enemies = require(ReplicatedStorage.Shared.Data.Enemies)
local FrameBuilder = require(ReplicatedStorage.Shared.FrameBuilder)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local RocketService = require(script.Parent.RocketService)
local ShotGroups = require(ReplicatedStorage.Shared.Simulation.ShotGroups)
local Teams = require(ReplicatedStorage.Shared.Teams)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

type Pilot = Pilots.Pilot

local BotService = {}

BotService.MODE = "Mode" -- attribute on the Bots folder: what every bot does

local Attr = FrameSimulation.Attr
local THREAT = 1 -- its reaction is that of this threat's enemies

type Bot = {
	pilot: Folder,
	slots: { [string]: string },
	home: CFrame, -- where its feet stand, facing its way
	hands: CombatInputs.Virtual,
	memory: BotBrain.Memory,
	bornAt: number,
	think: number, -- seconds until the next decision
	rival: Player?,
	seenSince: number?, -- time() it last came to see its rival
	sees: boolean,
	respawnAt: number?,
}

local bots: { [Pilot]: Bot } = {}
local folder: Folder
local nextId = 0
local random = Random.new()
local sight = ShotGroups.params(ShotGroups.SIGHT)

local function number(root: BasePart, name: string): number
	local value = root:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- A player's Frame a bot may fight: standing, not a wreck.
local function rivalRoot(player: Player): BasePart?
	if player:GetAttribute(Destruction.DOWN) == true then
		return nil
	end
	local frame = Frames.of(player)
	local root = frame and frame.PrimaryPart
	return if root and root:GetAttribute(Attr.Arriving) ~= true then root else nil
end

-- Stands a bot's Frame at its home. Returns why it could not.
local function standUp(bot: Bot): string?
	local frame, problem = FrameBuilder.build({
		slots = bot.slots,
		weight = Build.totals(bot.slots, MechaParts).weight,
		at = bot.home,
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

-- A new bot with `slots`, its feet at `home`. Returns why it could not come.
function BotService.add(slots: { [string]: string }, home: CFrame): string?
	if #folder:GetChildren() >= Bots.MAX then
		return `no more than {Bots.MAX} bots`
	end
	nextId += 1
	local pilot = Instance.new("Folder")
	pilot.Name = string.format("BOT-%02d", nextId)
	pilot:SetAttribute(Pilots.ID, -nextId)
	pilot:SetAttribute(CombatService.INVULNERABLE, folder:GetAttribute(CombatService.INVULNERABLE))
	local value = Instance.new("ObjectValue")
	value.Name = Pilots.FRAME
	value.Parent = pilot
	pilot.Parent = folder
	local bot: Bot = {
		pilot = pilot,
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

function BotService.clear()
	for pilot in table.clone(bots) do
		BotService.remove(pilot)
	end
end

function BotService.count(): number
	return #folder:GetChildren()
end

-- What every bot does from now on; each goes back to where it started.
function BotService.setMode(mode: BotBrain.Mode)
	folder:SetAttribute(BotService.MODE, mode)
	for _, bot in bots do
		if bot.respawnAt == nil then
			standUp(bot)
		end
	end
end

-- Whether hits take anything from the bots.
function BotService.setInvulnerable(on: boolean)
	folder:SetAttribute(CombatService.INVULNERABLE, on)
	for pilot in bots do
		pilot:SetAttribute(CombatService.INVULNERABLE, on)
	end
end

local function mode(): BotBrain.Mode
	local value = folder:GetAttribute(BotService.MODE)
	return if table.find(BotBrain.MODES, value :: any) then value :: BotBrain.Mode else "Still"
end

-- The nearest player it sees, or the nearest at all.
local function chooseRival(bot: Bot, eye: Vector3): (Player?, boolean)
	local best: Player?, bestSeen, bestDistance = nil, false, math.huge
	for _, player in Players:GetPlayers() do
		local root = if Teams.allies(bot.pilot, player) then nil else rivalRoot(player)
		if root == nil or FrameSimulation.hides(root, eye) then
			continue
		end
		local toward = root.Position - eye
		local distance = toward.Magnitude
		if distance > Bots.SIGHT then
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

local function think(bot: Bot, root: BasePart)
	local eye = FrameSimulation.eye(root)
	local rival, sees = chooseRival(bot, eye)
	if rival ~= bot.rival or not sees then
		bot.seenSince = nil
	end
	if sees and bot.seenSince == nil then
		bot.seenSince = time()
	end
	bot.rival, bot.sees = rival, sees
	local other = rival and rivalRoot(rival)
	local look = bot.hands.look.LookVector
	local toward = other and aimPoint(root, eye, other) - eye
	local shoulder = Abilities[bot.slots.Shoulder]
	local held = Weapons[root:GetAttribute(Attr.Weapon) :: string]
	local hands = BotBrain.think(
		mode(),
		bot.memory,
		{
			clock = time() - bot.bornAt,
			distance = toward and toward.Magnitude,
			visible = sees,
			close = held ~= nil and held.maxRange < Bots.FIGHT.closeReach,
			off = if toward then Ability.angleOff(look.X, look.Y, look.Z, toward.X, toward.Y, toward.Z) else math.pi,
			reacted = bot.seenSince ~= nil and time() - bot.seenSince >= Enemies.FAIR.reaction[THREAT],
			tacticalReady = number(root, Attr.TacCd) <= 0,
			guard = FrameSimulation.guardOf(root) ~= nil,
			cloak = FrameSimulation.cloakOf(root) ~= nil,
			cloaked = number(root, Attr.Cloak) > 0,
			guarding = FrameSimulation.guarding(root),
			shoulderReady = number(root, Attr.ShoCd) <= 0 and not FrameSimulation.shoulderBusy(root),
			shoulderLocks = shoulder ~= nil and shoulder.salvo ~= nil and shoulder.salvo.lock ~= nil,
			lock = if rival then AbilityService.lockOn(bot.pilot, rival) else 0,
			incoming = RocketService.incoming(bot.pilot, root.Position),
		},
		Bots.THINK,
		function()
			return random:NextNumber()
		end
	)
	bot.hands.move = Vector2.new(hands.moveX, hands.moveY)
	bot.hands.down = {
		Run = hands.run,
		Dash = hands.dash,
		Fire = hands.fire,
		Tactical = hands.tactical,
		Shoulder = hands.shoulder,
	}
end

-- Turns the bot's look toward its rival, as fast as it may. The dummies keep looking their way.
local function turn(bot: Bot, root: BasePart, dt: number)
	local now = mode()
	local rival = if now == "Shoot" or now == "Guard" or now == "Fight" then bot.rival else nil
	local other = rival and rivalRoot(rival)
	local eye = FrameSimulation.eye(root)
	local want = if other then CFrame.lookAt(eye, aimPoint(root, eye, other)).Rotation else bot.home.Rotation
	local have = bot.hands.look
	local angle = math.acos(math.clamp(have.LookVector:Dot(want.LookVector), -1, 1))
	bot.hands.look = if angle < 1e-3 then want else have:Lerp(want, math.min(1, Bots.TURN * dt / angle))
end

local function step(dt: number)
	for _, bot in bots do
		if bot.respawnAt then
			if time() >= bot.respawnAt then
				standUp(bot)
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

-- The fairness rules on its instant shots (docs/pve-pvp.md, "Juego limpio"): some leave off its aim.
local function aim(pilot: Pilot, _origin: Vector3, direction: Vector3): Vector3
	local bot = bots[pilot]
	local other = bot and bot.rival and rivalRoot(bot.rival)
	if bot == nil or other == nil then
		return direction
	end
	local tracked = if bot.seenSince then time() - bot.seenSince else 0
	if random:NextNumber() < BotBrain.hitChance(tracked, number(other, Attr.DashLeft) > 0) then
		return direction
	end
	local miss = Bots.HIT.miss
	local off = math.rad(random:NextNumber(miss.min, miss.max))
	local around = random:NextNumber(0, 2 * math.pi)
	return (
		CFrame.lookAlong(Vector3.zero, direction) * CFrame.Angles(off * math.cos(around), off * math.sin(around), 0)
	).LookVector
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
			bot.respawnAt = time() + Bots.RESPAWN
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return BotService
