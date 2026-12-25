--!strict
-- The yard's two deploy pads, told apart from any bay (RAccess17, 2026-12-24: one for PvE and one for PvP): the
-- missions' stands in the place, the arena's is a model of ours (Data/Matches.PAD_ASSET), and over each a sign
-- (Data/Base.SIGN_ASSET) says what it is and what is going on there now.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Matches = require(ReplicatedStorage.Shared.Data.Matches)
local Missions = require(ReplicatedStorage.Shared.Data.Missions)

local PadService = {}

PadService.MATCH_PROMPT = "MatchPrompt"

local function asset(path: string): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for name in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("Model") then node:Clone() else nil
end

local function number(folder: Instance, name: string): number
	local value = folder:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function missionNow(folder: Instance): string
	local state = folder:GetAttribute("State")
	local squad = `ESCUADRÓN {number(folder, "Members")}/{Missions.SQUAD_SIZE}`
	if state == "Gathering" then
		return `{squad} · SALIENDO`
	elseif state == "Running" then
		return `{squad} · AMENAZA {Format.roman(math.max(number(folder, "Threat"), 1))}`
	end
	return "DEFENSA DEL RELÉ"
end

local function matchNow(folder: Instance): string
	local state = folder:GetAttribute("State")
	local inside = number(folder, "Operators")
	local who = `{inside} {if inside == 1 then "OPERADOR" else "OPERADORES"}`
	if state == "Gathering" then
		return `{who} · SALIENDO`
	elseif state == "Running" then
		return `{who} EN COMBATE`
	end
	return "TODOS CONTRA TODOS"
end

-- The sign over the pad at `at`: `title` on both faces and, under it, what `read` says of `folderName`.
local function addSign(
	base: Instance,
	at: Vector3,
	title: string,
	tone: Color3,
	folderName: string,
	read: (Instance) -> string
)
	local sign = asset(Base.SIGN_ASSET)
	if sign == nil then
		warn(`[PadService] no Assets/{Base.SIGN_ASSET}`)
		return
	end
	sign:TranslateBy(at) -- built around its pad's middle, on the ground
	local lines: { TextLabel } = {}
	for _, item in sign:GetDescendants() do
		if item:IsA("BasePart") and item.Name == Base.SIGN_TRIM then
			item.Color = tone
		elseif item:IsA("TextLabel") then
			if item.Name == Base.SIGN_TITLE then
				item.Text = title
				item.TextColor3 = tone
			elseif item.Name == Base.SIGN_LINE then
				table.insert(lines, item)
			end
		end
	end
	sign.Parent = base
	local folder = ReplicatedStorage:WaitForChild(folderName)
	local function write()
		local text = read(folder)
		for _, label in lines do
			label.Text = text
		end
	end
	folder.AttributeChanged:Connect(function(name: string)
		if name == "State" or name == "Members" or name == "Operators" or name == "Threat" then
			write()
		end
	end)
	write()
end

local function addArenaPad(base: Instance)
	local pad = asset(Matches.PAD_ASSET)
	local floor = pad and pad:FindFirstChild(Matches.PAD)
	if pad == nil or not (floor and floor:IsA("BasePart")) then
		warn(`[PadService] no Assets/{Matches.PAD_ASSET} with its {Matches.PAD}: nobody can enter the arena`)
		return
	end
	pad:TranslateBy(Vector3.new(Matches.PAD_AT.x, 0, Matches.PAD_AT.z))
	pad.Parent = base
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PadService.MATCH_PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ObjectText = `{Matches.CODE} · {Matches.TITLE}`
	prompt.ActionText = Matches.ACTION
	prompt.HoldDuration = Base.DEPLOY_HOLD
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = Matches.PAD_REACH
	prompt.RequiresLineOfSight = false
	prompt.Parent = floor
end

function PadService.Init() end

function PadService.Start()
	local base = Workspace:FindFirstChild(Base.FOLDER)
	local pad = base and base:FindFirstChild(Base.DEPLOY_PAD)
	if base == nil or not (pad and pad:IsA("BasePart")) then
		warn("[PadService] no base: no pads")
		return
	end
	addArenaPad(base)
	local at = pad.Position * Vector3.new(1, 0, 1)
	addSign(base, at, Base.MISSION_SIGN, Base.STENCIL_COLOR, "Mission", missionNow)
	at = Vector3.new(Matches.PAD_AT.x, 0, Matches.PAD_AT.z)
	addSign(base, at, Matches.TITLE, Base.ARENA_COLOR, "Match", matchNow)
end

return PadService
