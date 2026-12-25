--!strict
-- Owns every player profile (ProfileStore, docs/arquitectura-tecnica.md T7).
-- Other Services never touch profile tables: they read copies with DataService.read and
-- change resources only through DataService.transact, the single path for every gain or
-- spend (CLAUDE.md, "Reglas de oro").

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Loadouts = require(ReplicatedStorage.Shared.Logic.Loadouts)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Paint = require(ReplicatedStorage.Shared.Data.Paint)
local ProfileSchema = require(ReplicatedStorage.Shared.Logic.ProfileSchema)
-- Wally's link file does not re-export ProfileStore's types, so the parts used here are
-- declared below and the module is cast to them.
local ProfileStore = require(ServerStorage.ServerPackages.ProfileStore) :: any
local Settings = require(ReplicatedStorage.Shared.Logic.Settings)
local SettingsData = require(ReplicatedStorage.Shared.Data.Settings)
local Throttle = require(script.Parent.Parent.Throttle)
local Transaction = require(ReplicatedStorage.Shared.Logic.Transaction)

-- Studio uses its own store so playtests never touch live player data (T7). Without
-- DataStore API access in Studio, ProfileStore falls back to an in-memory mock by itself.
local STORE_NAME = if RunService:IsStudio() then "PlayerData_Studio" else "PlayerData"

local KICK_LOAD_FAILED = "ENLACE DE DATOS FALLIDO. Vuelve a entrar."
local KICK_SESSION_ENDED = "SESIÓN DE DATOS CERRADA EN OTRO SERVIDOR. Vuelve a entrar."
local KICK_PROFILE_UNREADABLE = "PERFIL INCOMPATIBLE CON ESTE SERVIDOR. Vuelve a entrar más tarde."

type ProfileData = ProfileSchema.Profile

type Profile = {
	Data: ProfileData,
	OnSessionEnd: RBXScriptSignal,
	IsActive: (self: Profile) -> boolean,
	Reconcile: (self: Profile) -> (),
	EndSession: (self: Profile) -> (),
	AddUserId: (self: Profile, userId: number) -> (),
}

type Store = {
	StartSessionAsync: (self: Store, key: string, params: { Cancel: () -> boolean }) -> Profile?,
}

local DataService = {}

local store: Store
local profiles: { [Player]: Profile } = {}
local maySave = Throttle.new(10, 20)

local profileLoaded = Instance.new("BindableEvent")
local changed = Instance.new("BindableEvent")

-- Fires (player) once the player's profile is loaded and migrated.
DataService.ProfileLoaded = profileLoaded.Event
-- Fires (player, reason) after a successful transaction.
DataService.Changed = changed.Event

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function keys(set: { [string]: true }): { string }
	local list: { string } = {}
	for key in set do
		table.insert(list, key)
	end
	return list
end

-- Sends the player the parts of their own profile the menus show (UI/State/ProfileState).
local function publish(player: Player, data: ProfileData)
	local loadouts = {}
	for index, loadout in data.loadouts do
		loadouts[index] = { Slots = loadout.slots, Paint = loadout.paint }
	end
	local options: { [string]: number } = {}
	for _, option in SettingsData.LIST do
		options[option.key] = (data.settings :: any)[option.key]
	end
	Net.ProfileState.Fire(player, {
		Credits = data.credits,
		Isotopes = data.isotopes,
		Missions = data.missions,
		Xp = data.rank.xp,
		Threat = data.threat,
		Blueprints = keys(data.blueprints),
		Parts = keys(data.parts),
		Active = data.activeLoadout,
		LoadoutSlots = data.loadoutSlots,
		Loadouts = loadouts,
		Settings = options,
	})
end

-- The economy log (docs/economia.md, rule 5). Roblox only records it in the published game. The
-- reason is "<type>:<item>" ("craft:launcher_rocket_shrike").
local function logEconomy(player: Player, currency: string, amount: number, balance: number, reason: string)
	if amount == 0 then
		return
	end
	local flow = if amount > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
	local kind, item = string.match(reason, "^([^:]+):(.+)$")
	-- Logging must never undo or stop a payment that is already made.
	local ok, problem = pcall(function()
		AnalyticsService:LogEconomyEvent(player, flow, currency, math.abs(amount), balance, kind or reason, item)
	end)
	if not ok then
		warn(`[DataService] economy event not logged: {problem}`)
	end
end

local function loadProfile(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		-- Only happens when the player left first or the server is shutting down.
		if player.Parent == Players then
			player:Kick(KICK_LOAD_FAILED)
		end
		return
	end

	profile:AddUserId(player.UserId) -- GDPR
	local migrated, reason = ProfileSchema.migrate(profile.Data :: any)
	if not migrated then
		warn(`[DataService] {player.UserId}: {reason}`)
		profile:EndSession()
		player:Kick(KICK_PROFILE_UNREADABLE)
		return
	end
	profile:Reconcile() -- fill keys added to the template since this profile was saved

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick(KICK_SESSION_ENDED)
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	publish(player, profile.Data)
	profileLoaded:Fire(player)
end

-- Saves one of the player's options, if it is valid. The screen already shows it: nothing goes back.
local function saveSetting(player: Player, value: { Key: string, Value: number })
	local profile = profiles[player]
	local clean = Settings.clean(value.Key, value.Value)
	if profile and profile:IsActive() and clean and maySave(player) then
		(profile.Data.settings :: any)[value.Key] = clean
	end
end

function DataService.Init()
	store = ProfileStore.New(STORE_NAME, ProfileSchema.new())
end

function DataService.Start()
	Net.SaveSetting.On(saveSetting)
	Players.PlayerAdded:Connect(loadProfile)
	for _, player in Players:GetPlayers() do
		task.spawn(loadProfile, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile:EndSession()
		end
	end)
end

function DataService.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- A copy of the player's profile, or nil if it is not loaded. Changing the copy does nothing.
function DataService.read(player: Player): ProfileData?
	local profile = profiles[player]
	return if profile then deepCopy(profile.Data) else nil
end

-- The single path for every gain or spend of Credits, Isotopes, blueprints and parts.
-- Atomic: on failure nothing changes. `reason` names the source ("craft:shotgun_heavy",
-- "loot:defense_t1") for the economy log.
function DataService.transact(player: Player, reason: string, change: Transaction.Change): (boolean, string?)
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false, "profile not loaded"
	end
	local ok, problem = Transaction.apply(profile.Data, change)
	if not ok then
		return false, problem
	end
	publish(player, profile.Data)
	logEconomy(player, "Credits", change.credits or 0, profile.Data.credits, reason)
	logEconomy(player, "Isotopes", change.isotopes or 0, profile.Data.isotopes, reason)
	changed:Fire(player, reason)
	return true, nil
end

-- Replaces the parts of the active loadout. LoadoutService has checked the build; no resource
-- changes. False if the profile is not loaded.
function DataService.saveSlots(player: Player, slots: { [string]: string }): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end
	local loadout = profile.Data.loadouts[profile.Data.activeLoadout]
	if loadout == nil then
		return false
	end
	loadout.slots = table.clone(slots)
	publish(player, profile.Data)
	return true
end

-- Runs one of Logic/Loadouts' changes on the profile. Returns why it could not.
local function changeLoadouts(player: Player, change: (data: ProfileData) -> string?): string?
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return "profile not loaded"
	end
	local problem = change(profile.Data)
	if problem == nil then
		publish(player, profile.Data)
	end
	return problem
end

-- Makes loadout `index` the active one, or a new one if it is the next. No resource changes.
function DataService.selectLoadout(player: Player, index: number): string?
	return changeLoadouts(player, function(data)
		return Loadouts.select(data, index)
	end)
end

-- Paints a zone of the active loadout. The palette is free: no resource changes.
function DataService.savePaint(player: Player, zone: string, color: number): string?
	return changeLoadouts(player, function(data)
		return Loadouts.paint(data, zone, color, Paint.ZONES, #Paint.COLORS)
	end)
end

return DataService
