--!strict
-- Owns every player profile (ProfileStore, docs/arquitectura-tecnica.md T7).
-- Other Services never touch profile tables: they read copies with DataService.read and
-- change resources only through DataService.transact, the single path for every gain or
-- spend (CLAUDE.md, "Reglas de oro").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ProfileSchema = require(ReplicatedStorage.Shared.Logic.ProfileSchema)
-- Wally's link file does not re-export ProfileStore's types, so the parts used here are
-- declared below and the module is cast to them.
local ProfileStore = require(ServerStorage.ServerPackages.ProfileStore) :: any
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

-- The wallet the base HUD shows, as read-only attributes on the Player. Milestone 3 replaces
-- them with the profile synced to the client through Charm.
local WALLET_CREDITS = "Credits"
local WALLET_ISOTOPES = "Isotopes"

local function publishWallet(player: Player, data: ProfileData)
	player:SetAttribute(WALLET_CREDITS, data.credits)
	player:SetAttribute(WALLET_ISOTOPES, data.isotopes)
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
	publishWallet(player, profile.Data)
	profileLoaded:Fire(player)
end

function DataService.Init()
	store = ProfileStore.New(STORE_NAME, ProfileSchema.new())
end

function DataService.Start()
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
	publishWallet(player, profile.Data)
	changed:Fire(player, reason)
	return true, nil
end

return DataService
