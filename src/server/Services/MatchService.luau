--!strict
-- Arena matches (docs/pve-pvp.md, "Todos contra todos"; numbers in Data/Matches, rules in Logic/Match): every
-- Operator for themselves, one match at a time on the base's own server.
--   Gathering: the first Operator at the arena's pad opens a match; it starts WINDOW seconds later, or as soon
--              as everyone on the server is in.
--   Running:   everyone drops in and comes back each time they are destroyed; bots fill it up to FILL. Whoever
--              comes now drops straight in and is paid for the time they were there. It ends at KILLS Operators
--              brought down or after TIME seconds.
--   Ended:     nobody can hurt anybody. Everyone is paid at once (LootService) and chooses on their report: the
--              next match, straight from the arena, or back to the base on foot.
-- The state everyone's HUD shows is a Folder in ReplicatedStorage with attributes, and each Operator's own
-- kills and place are on their Player.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BotService = require(script.Parent.BotService)
local CombatService = require(script.Parent.CombatService)
local DeployService = require(script.Parent.DeployService)
local Frames = require(ReplicatedStorage.Shared.Frames)
local LootService = require(script.Parent.LootService)
local Match = require(ReplicatedStorage.Shared.Logic.Match)
local Matches = require(ReplicatedStorage.Shared.Data.Matches)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local MissionService = require(script.Parent.MissionService)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local PadService = require(script.Parent.PadService)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local ProfileSchema = require(ReplicatedStorage.Shared.Logic.ProfileSchema)
local Teams = require(ReplicatedStorage.Shared.Teams)
local TelemetryService = require(script.Parent.TelemetryService)
local Throttle = require(script.Parent.Parent.Throttle)

local MatchService = {}

-- Attributes on ReplicatedStorage.Match.
MatchService.STATE = "State" -- "Idle" | "Gathering" | "Running" | "Ended"
MatchService.DEADLINE = "Deadline" -- Workspace:GetServerTimeNow() when it starts, ends or closes
MatchService.OPERATORS = "Operators" -- in it now
MatchService.BEST = "Best" -- the most kills anyone has
-- On each of its Operators' Player.
MatchService.KILLS = "MatchKills"
MatchService.BOTS = "MatchBots" -- bots brought down
MatchService.PLACE = "MatchPlace"

local PLACES_EVERY = 0.5 -- seconds between two looks at the places and at the bots

type State = "Idle" | "Gathering" | "Running" | "Ended"
type Member = {
	joinedAt: number, -- time()
	kills: number, -- Operators
	bots: number,
	deaths: number,
	damage: number,
	again: boolean, -- chose the next match on their report
}

local status: Folder
local state: State = "Idle"
local members: { [Player]: Member } = {}
local queue: { Player } = {} -- came while the last one was closing
local deserters = 0 -- took part and left before the end: they finish behind everyone
local startedAt = 0 -- time()
local endsAt = 0 -- time() the state is over, while Gathering, Running or Ended
local wait = 0
local random = Random.new()
local mayAsk = Throttle.new(2, 2)

local function setStatus(name: string, value: any)
	status:SetAttribute(name, value)
end

local function setState(next: State, seconds: number)
	state = next
	endsAt = time() + seconds
	setStatus(MatchService.DEADLINE, if seconds > 0 then Workspace:GetServerTimeNow() + seconds else 0)
	setStatus(MatchService.STATE, next)
end

local function count(): number
	local found = 0
	for _ in members do
		found += 1
	end
	return found
end

local function line(player: Player?, text: string, alarm: boolean?)
	local value = { Prefix = "SYS", Text = text, Alarm = alarm == true }
	if player then
		Net.MissionLine.Fire(player, value)
		return
	end
	local list: { Player } = {}
	for member in members do
		table.insert(list, member)
	end
	if #list > 0 then
		Net.MissionLine.FireList(list, value)
	end
end

local function clean(player: Player)
	for _, name in { Teams.MATCH, Teams.TRUCE, MatchService.KILLS, MatchService.BOTS, MatchService.PLACE } do
		player:SetAttribute(name, nil)
	end
end

local function add(player: Player)
	members[player] = { joinedAt = time(), kills = 0, bots = 0, deaths = 0, damage = 0, again = false }
	player:SetAttribute(Teams.TRUCE, nil)
	player:SetAttribute(Teams.MATCH, true)
	player:SetAttribute(MatchService.KILLS, 0)
	player:SetAttribute(MatchService.BOTS, 0)
	player:SetAttribute(MatchService.PLACE, 1)
	setStatus(MatchService.OPERATORS, count())
end

local function remove(player: Player)
	members[player] = nil
	clean(player)
	setStatus(MatchService.OPERATORS, count())
end

local function reset()
	BotService.keepDuel(0)
	for player in table.clone(members) do
		remove(player)
	end
	deserters = 0
	setStatus(MatchService.BEST, 0)
	setState("Idle", 0)
end

local function drop(player: Player)
	TelemetryService.deployed(player)
	local problem = DeployService.deploy(player, nil, Matches.FOLDER)
	if problem then
		warn(`[MatchService] {player.Name} could not deploy: {problem}`)
		remove(player)
		line(player, "DESPLIEGUE RECHAZADO", true)
		if Frames.of(player) then
			task.spawn(DeployService.toBase, player)
		end
	end
end

-- Everyone in the match, bots too: the rivals of its bots.
local function fighters(): { Pilots.Pilot }
	local found: { Pilots.Pilot } = {}
	for player in members do
		table.insert(found, player)
	end
	for _, bot in Pilots.bots() do
		if bot:GetAttribute(Teams.MATCH) == true then
			table.insert(found, bot)
		end
	end
	return found
end

local function fillWithBots()
	local want = Match.bots(count())
	for _ = BotService.keepDuel(want) + 1, want do
		local chassis = Matches.BOT_CHASSIS[random:NextInteger(1, #Matches.BOT_CHASSIS)]
		local slots = table.clone(MechaParts[chassis].kit or ProfileSchema.STARTER_SLOTS)
		slots.Chassis = chassis
		slots.System = ProfileSchema.STARTER_SLOTS.System
		local problem = BotService.duel(slots, {
			level = Matches.BOT_LEVEL,
			rivals = fighters,
			landing = function(pilot)
				return DeployService.landingPoint(pilot, Matches.FOLDER)
			end,
		})
		if problem then
			warn(`[MatchService] no bot: {problem}`)
			return
		end
	end
end

local function readPlaces()
	local best = 0
	for player, mine in members do
		local others: { Match.Score } = {}
		for other, score in members do
			if other ~= player then
				table.insert(others, score)
			end
		end
		player:SetAttribute(MatchService.PLACE, Match.place(mine, others))
		best = math.max(best, mine.kills)
	end
	setStatus(MatchService.BEST, best)
end

local function begin()
	for player in table.clone(members) do
		if player.Parent == nil then
			remove(player)
		end
	end
	if next(members) == nil then
		reset()
		return
	end
	deserters = 0
	startedAt = time()
	wait = PLACES_EVERY
	setStatus(MatchService.BEST, 0)
	setState("Running", Matches.TIME)
	line(nil, `DESPLIEGUE · {Matches.TITLE} · A {Matches.KILLS} DERRIBOS`)
	for player in table.clone(members) do
		drop(player)
	end
	fillWithBots()
end

local function finish()
	local elapsed = time() - startedAt
	-- Only who took part has a place; the rest are paid nothing.
	local standings: { LootService.Standing } = {}
	local fought: { [Player]: { score: Member, share: number } } = {}
	for player, member in members do
		table.insert(standings, { player = player, kills = member.kills, deaths = member.deaths })
		local share = Match.share(time() - member.joinedAt, elapsed)
		if Match.participated(member.damage, share) then
			fought[player] = { score = member, share = share }
		end
	end
	table.sort(standings, function(a: LootService.Standing, b: LootService.Standing): boolean
		return Match.ahead(members[a.player], members[b.player])
	end)
	local operators = deserters
	for _ in fought do
		operators += 1
	end
	readPlaces()
	BotService.keepDuel(0)
	setState("Ended", Matches.END_DELAY)
	for player, member in members do
		player:SetAttribute(Teams.TRUCE, true)
		local mine = fought[player]
		local others: { Match.Score } = {}
		for other, theirs in fought do
			if other ~= player then
				table.insert(others, theirs.score)
			end
		end
		TelemetryService.matchEnded(player, member.kills, operators)
		LootService.payMatch(player, {
			share = if mine then mine.share else 0,
			damage = if mine then member.damage else 0,
			place = Match.place(member, others),
			operators = operators,
		}, member.bots, standings)
	end
end

-- The report's time is over, or everyone chose: the next match for whoever wants it, the base for the rest.
local function conclude()
	local staying: { Player } = {}
	local returning: { Player } = {}
	for player, member in members do
		table.insert(if member.again then staying else returning, player)
	end
	local waiting = queue
	queue = {}
	reset()
	for _, player in returning do
		if player.Parent then
			task.spawn(DeployService.toBase, player)
		end
	end
	for _, player in staying do
		add(player)
	end
	for _, player in waiting do
		if player.Parent and Frames.of(player) == nil then
			add(player)
		end
	end
	if next(members) then
		begin()
	end
end

local function concludeIfAllChose()
	for _, member in members do
		if not member.again then
			return
		end
	end
	conclude()
end

-- Into the arena, from its pad or the global menu.
function MatchService.join(player: Player)
	if Frames.of(player) ~= nil or members[player] or table.find(queue, player) then
		return
	end
	MissionService.leave(player)
	if state == "Ended" then
		table.insert(queue, player)
		line(player, "PARTIDA TERMINANDO · ENTRAS EN LA SIGUIENTE")
		return
	end
	add(player)
	if state == "Running" then
		-- One bot fewer before they land, or it would take their landing point.
		BotService.keepDuel(Match.bots(count()))
		drop(player)
		line(nil, `{string.upper(player.DisplayName)} ENTRA A LA ARENA`)
		return
	end
	if state == "Idle" then
		setState("Gathering", Matches.WINDOW)
	end
	if count() >= #Players:GetPlayers() then
		begin()
	else
		line(nil, `ARENA · {count()} OPERADORES · DESPLIEGUE EN CURSO`)
	end
end

-- Takes a player out, unpaid: they gave it up, chose something else or left the game.
function MatchService.leave(player: Player)
	local index = table.find(queue, player)
	if index then
		table.remove(queue, index)
	end
	local member = members[player]
	if member == nil then
		return
	end
	if
		state == "Running"
		and Match.participated(member.damage, Match.share(time() - member.joinedAt, time() - startedAt))
	then
		deserters += 1
	end
	remove(player)
	if next(members) == nil then
		if state == "Ended" then
			conclude()
		else
			reset()
		end
	elseif state == "Ended" then
		concludeIfAllChose()
	end
end

-- `player` leaves the match they are fighting for the base. False if they are in none.
function MatchService.abandon(player: Player): boolean
	if members[player] == nil or Frames.of(player) == nil then
		return false
	end
	MatchService.leave(player)
	task.spawn(DeployService.toBase, player)
	return true
end

-- Development: leaves the running match `seconds` more (DevService /partida).
function MatchService.hurry(seconds: number?)
	if state == "Running" and seconds then
		setState("Running", math.clamp(seconds, 1, Matches.TIME))
	end
end

local function onChoice(player: Player, again: boolean)
	local member = members[player]
	if state ~= "Ended" or member == nil or not mayAsk(player) then
		return
	end
	if again then
		member.again = true
		concludeIfAllChose()
	else
		MatchService.abandon(player)
	end
end

local function onDamaged(shooter: Instance, target: Instance, damage: number)
	local member = members[shooter :: any]
	if state == "Running" and member and shooter ~= target and target:GetAttribute(Teams.MATCH) == true then
		member.damage += damage
	end
end

local function onDestroyed(pilot: Instance, by: Instance)
	if state ~= "Running" or pilot:GetAttribute(Teams.MATCH) ~= true then
		return
	end
	local victim, killer = members[pilot :: any], members[by :: any]
	if victim then
		victim.deaths += 1
	end
	if killer == nil or pilot == by then
		return
	end
	if victim == nil then
		killer.bots += 1
		by:SetAttribute(MatchService.BOTS, killer.bots)
		return
	end
	killer.kills += 1
	by:SetAttribute(MatchService.KILLS, killer.kills)
	if killer.kills >= Matches.KILLS then
		task.defer(function() -- once this blow has told everyone
			if state == "Running" then
				finish()
			end
		end)
	end
end

local function update(dt: number)
	if state == "Idle" then
		return
	end
	if time() >= endsAt then
		if state == "Gathering" then
			begin()
		elseif state == "Running" then
			finish()
		else
			conclude()
		end
		return
	end
	wait -= dt
	if state == "Running" and wait <= 0 then
		wait = PLACES_EVERY
		readPlaces()
		fillWithBots()
	end
end

-- The arena stands in the place with a landing point at each end: these are the rest.
local function addLandings()
	local arena = Workspace:FindFirstChild(Matches.FOLDER)
	if arena == nil then
		warn(`[MatchService] no Workspace.{Matches.FOLDER}: nobody can fight there`)
		return
	end
	local center = Vector3.new(Matches.CENTER.x, 0, Matches.CENTER.z)
	for index, spot in Matches.LANDINGS do
		local at = center + Vector3.new(spot.x, 0, spot.z)
		local point = Instance.new("SpawnLocation")
		point.Name = `Landing{index}`
		point.Enabled = false
		point.Anchored = true
		point.CanCollide = false
		point.CanQuery = false
		point.CanTouch = false
		point.Transparency = 1
		point.Size = Vector3.new(24, 0.2, 24)
		point.CFrame = CFrame.lookAt(at, center)
		point.Parent = arena
	end
end

function MatchService.Init()
	status = Instance.new("Folder")
	status.Name = "Match"
	status.Parent = ReplicatedStorage
	reset()
end

function MatchService.Start()
	addLandings()
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if prompt.Name == PadService.MATCH_PROMPT then
			MatchService.join(player)
		end
	end)
	Net.JoinMatch.On(function(player: Player)
		if mayAsk(player) then
			MatchService.join(player)
		end
	end)
	Net.MatchChoice.On(onChoice)
	MissionService.addJoinHandler(MatchService.leave)
	CombatService.addDamagedHandler(onDamaged)
	CombatService.addDestroyedHandler(onDestroyed)
	RunService.Heartbeat:Connect(update)
	Players.PlayerRemoving:Connect(MatchService.leave)
end

return MatchService
