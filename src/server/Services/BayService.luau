--!strict
-- The base's hangar bays (docs/economia.md, "La base"; docs/direccion-arte.md, "Base común").
-- Clones the one bay model (Data/Base.BAY_ASSET) onto each of the place's bay slots, gives each
-- Operator the lowest free bay when they join, and keeps their Frame standing in it as a
-- showcase: an anchored copy of their active loadout that nobody can shoot or drive. The bay
-- number is a Player attribute everyone can read (the base HUD, the name plates).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Data.Base)
local Bays = require(ReplicatedStorage.Shared.Logic.Bays)
local Build = require(ReplicatedStorage.Shared.Logic.Build)
local DataService = require(script.Parent.DataService)
local FrameBuilder = require(ReplicatedStorage.Shared.FrameBuilder)
local Frames = require(ReplicatedStorage.Shared.Frames)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)

local BayService = {}

BayService.ATTRIBUTE = "Bay" -- on the Player: their bay number, 1 to Base.BAY_COUNT

local SHOWCASE = "Showcase" -- the statue's name; not Base.SHOWCASE, which finds the Attachment

type Bay = {
	model: Model,
	owner: Player?,
	showcase: Model?,
}

local bays: { Bay } = {}

local function findAsset(path: string): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for name in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("Model") then node else nil
end

local function attachment(model: Model, name: string): Attachment?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("Attachment") then found else nil
end

-- One line of stenciled text on a face of `part`.
local function stencil(
	part: BasePart,
	face: Enum.NormalId,
	text: string,
	font: Font,
	color: Color3,
	height: number, -- letter height in studs
	rotation: number?
)
	local old = part:FindFirstChild("Stencil")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Stencil"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextColor3 = color
	label.TextSize = math.floor(height * gui.PixelsPerStud)
	label.Text = text
	label.Rotation = rotation or 0
	label.Parent = gui
end

local function nameBay(bay: Bay, index: number)
	local number = bay.model:FindFirstChild(Base.NUMBER, true)
	if number and number:IsA("BasePart") then
		-- Reads from the yard, the way an Operator walks up to the bay.
		stencil(number, Enum.NormalId.Top, Base.bayLabel(index), Base.STENCIL_FONT, Base.STENCIL_COLOR, 4)
	end
	local screen = bay.model:FindFirstChild(Base.CONSOLE_SCREEN, true)
	if screen and screen:IsA("BasePart") then
		local text = `{Base.hangarCode(index)} · {Base.HANGAR_NAME}`
		stencil(screen, Enum.NormalId.Front, text, Base.PLATE_FONT, Base.STENCIL_COLOR, 0.6)
	end
	local plate = bay.model:FindFirstChild(Base.PLATE, true)
	if plate and plate:IsA("BasePart") then
		local owner = bay.owner
		local text = if owner
			then `{Base.bayLabel(index)} · {string.upper(owner.DisplayName)}`
			else Base.bayLabel(index)
		stencil(plate, Enum.NormalId.Front, text, Base.PLATE_FONT, Base.PLATE_COLOR, 2.2)
	end
end

local function clearShowcase(bay: Bay)
	if bay.showcase then
		bay.showcase:Destroy()
		bay.showcase = nil
	end
end

-- Builds (or rebuilds) the owner's active loadout standing in their bay.
function BayService.refreshShowcase(player: Player)
	local index = player:GetAttribute(BayService.ATTRIBUTE)
	local bay = if type(index) == "number" then bays[index] else nil
	local profile = DataService.read(player)
	if bay == nil or profile == nil then
		return
	end
	clearShowcase(bay)
	local loadout = profile.loadouts[profile.activeLoadout]
	local spot = attachment(bay.model, Base.SHOWCASE)
	if loadout == nil or spot == nil then
		return
	end
	local model = FrameBuilder.statue({
		slots = loadout.slots,
		weight = Build.totals(loadout.slots, MechaParts).weight,
		paint = loadout.paint,
		at = spot.WorldCFrame,
	}, SHOWCASE, bay.model)
	bay.showcase = model
end

-- Where the owner appears on foot in their bay, or nil without one.
function BayService.spawnCFrame(player: Player): CFrame?
	local index = player:GetAttribute(BayService.ATTRIBUTE)
	local bay = if type(index) == "number" then bays[index] else nil
	local spot = bay and attachment(bay.model, Base.SPAWN)
	return spot and spot.WorldCFrame
end

-- Where the console of each bay stands, by bay number (HangarService puts its prompts there).
function BayService.consoles(): { [number]: Attachment }
	local found: { [number]: Attachment } = {}
	for index, bay in bays do
		found[index] = attachment(bay.model, Base.CONSOLE) :: Attachment
	end
	return found
end

-- Whether the player stands at the console of their own bay, within `reach` studs.
function BayService.atConsole(player: Player, reach: number): boolean
	local index = player:GetAttribute(BayService.ATTRIBUTE)
	local bay = if type(index) == "number" then bays[index] else nil
	local spot = bay and attachment(bay.model, Base.CONSOLE)
	local character = player.Character
	return spot ~= nil
		and character ~= nil
		and not Frames.isFrame(character)
		and (character:GetPivot().Position - spot.WorldPosition).Magnitude <= reach
end

local function assign(player: Player)
	local taken: { [number]: boolean } = {}
	for index, bay in bays do
		taken[index] = bay.owner ~= nil
	end
	local index = Bays.firstFree(taken, #bays)
	if index == nil then
		warn(`[BayService] no free bay for {player.Name}`)
		return
	end
	bays[index].owner = player
	player:SetAttribute(BayService.ATTRIBUTE, index)
	nameBay(bays[index], index)
end

local function release(player: Player)
	for index, bay in bays do
		if bay.owner == player then
			bay.owner = nil
			clearShowcase(bay)
			nameBay(bay, index)
		end
	end
end

local function buildBays()
	local base = Workspace:FindFirstChild(Base.FOLDER)
	local slots = base and base:FindFirstChild(Base.SLOTS)
	local template = findAsset(Base.BAY_ASSET)
	if base == nil or slots == nil or template == nil then
		warn(`[BayService] missing Workspace.{Base.FOLDER}.{Base.SLOTS} or Assets/{Base.BAY_ASSET}: no bays`)
		return
	end
	for index = 1, Base.BAY_COUNT do
		local slot = slots:FindFirstChild(string.format("Bahia_%02d", index))
		if not (slot and slot:IsA("BasePart")) then
			warn(`[BayService] missing slot Bahia_{index}`)
			continue
		end
		local model = template:Clone()
		model.Name = string.format("Bahia_%02d", index)
		-- Rojo resolves PrimaryPart from the model's attributes only on a full sync, so the
		-- pivot (the Root's PivotOffset: the floor center of the open front) is set here.
		local root = model:FindFirstChild("Root")
		if model.PrimaryPart == nil and root and root:IsA("BasePart") then
			model.PrimaryPart = root
		end
		model:PivotTo(slot.CFrame)
		model.Parent = base
		local bay: Bay = { model = model, owner = nil, showcase = nil }
		bays[index] = bay
		nameBay(bay, index)
	end
end

function BayService.Init() end

function BayService.Start()
	buildBays()
	Players.PlayerAdded:Connect(assign)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(BayService.ATTRIBUTE) == nil then
			assign(player)
		end
	end
	DataService.ProfileLoaded:Connect(BayService.refreshShowcase)
	for _, player in Players:GetPlayers() do
		if DataService.isLoaded(player) then
			BayService.refreshShowcase(player)
		end
	end
end

return BayService
