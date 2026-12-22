--!strict
-- The Workshop in the base's yard (docs/economia.md, "Fabricación"): turns a blueprint and Credits
-- into a part, at once and forever, and mounts owned parts on the active loadout (LoadoutService).
-- The client only names the part. An Operator must be on foot next to the station.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local Crafting = require(ReplicatedStorage.Shared.Logic.Crafting)
local DataService = require(script.Parent.DataService)
local Frames = require(ReplicatedStorage.Shared.Frames)
local LoadoutService = require(script.Parent.LoadoutService)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Throttle = require(script.Parent.Parent.Throttle)

local WorkshopService = {}

-- A little over the prompt's reach, for an avatar that drifted while the panel was open.
local REACH_MARGIN = 8

local mayAsk = Throttle.new(5, 5)
local station: Attachment? = nil

local function atStation(player: Player): boolean
	local spot = station
	local character = player.Character
	if spot == nil or character == nil or Frames.isFrame(character) then
		return false
	end
	return (character:GetPivot().Position - spot.WorldPosition).Magnitude <= Base.WORKSHOP_REACH + REACH_MARGIN
end

-- Fabricates `partId`. Returns why it could not; then nothing was charged.
local function craft(player: Player, partId: string): string?
	local part = MechaParts[partId]
	local profile = DataService.read(player)
	if part == nil or profile == nil then
		return "unknown part or no profile"
	end
	local status = Crafting.status(partId, part, profile)
	if status ~= "Craftable" then
		return status
	end
	local ok, problem =
		DataService.transact(player, `craft:{partId}`, { credits = -Crafting.cost(part), parts = { partId } })
	return if ok then nil else problem
end

local function answer(player: Player, partId: string, mounted: boolean, action: (Player, string) -> string?)
	if not mayAsk(player) then
		return
	end
	local problem = if atStation(player) then action(player, partId) else "not at the Workshop"
	if problem then
		warn(`[WorkshopService] {player.Name}, {partId}: {problem}`)
	end
	Net.WorkshopResult.Fire(player, { Part = partId, Mounted = mounted, Ok = problem == nil })
end

-- The station's prompt. Drawn by the client (Style Custom), which opens the panel when it fires.
local function makePrompt()
	local base = Workspace:FindFirstChild(Base.FOLDER)
	local sign = base and base:FindFirstChild(Base.WORKSHOP_SIGN, true)
	if not (sign and sign:IsA("BasePart")) then
		warn(`[WorkshopService] no {Base.WORKSHOP_SIGN} in Workspace.{Base.FOLDER}: nobody can fabricate`)
		return
	end
	local spot = Instance.new("Attachment")
	spot.Name = "Workshop"
	spot.Parent = sign
	spot.WorldPosition = Vector3.new(sign.Position.X, Base.WORKSHOP_PROMPT_HEIGHT, sign.Position.Z)
	station = spot
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Base.WORKSHOP_PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ObjectText = `{Base.WORKSHOP_CODE} · {Base.WORKSHOP_NAME}`
	prompt.ActionText = Base.WORKSHOP_ACTION
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = Base.WORKSHOP_REACH
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
end

function WorkshopService.Init() end

function WorkshopService.Start()
	makePrompt()
	Net.CraftPart.On(function(player: Player, partId: string)
		answer(player, partId, false, craft)
	end)
	Net.MountPart.On(function(player: Player, partId: string)
		answer(player, partId, true, LoadoutService.mount)
	end)
end

return WorkshopService
