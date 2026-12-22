--!strict
-- The client side of the zones (ZoneService): keeps UI/State/ZoneState from the server's attributes,
-- sends what the panel asks for, and draws the development room's two local aids: every Frame's
-- hitboxes, and a system line for each hit this pilot gives or takes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BotBrain = require(ReplicatedStorage.Shared.Logic.BotBrain)
local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Frames = require(ReplicatedStorage.Shared.Frames)
local HitZones = require(ReplicatedStorage.Shared.Data.HitZones)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local WeaponController = require(script.Parent.WeaponController)
local ZoneState = require(script.Parent.Parent.UI.State.ZoneState)
local Zones = require(ReplicatedStorage.Shared.Data.Zones)

local ZoneController = {}

local player = Players.LocalPlayer

local BOX_TRANSPARENCY = 0.65
local BOX_COLORS: { [HitZones.Zone]: Color3 } = {
	Cockpit = Color3.fromHex("E5484D"),
	Core = Color3.fromHex("E5484D"),
	Front = Color3.fromHex("D9A43A"),
	ArmR = Color3.fromHex("9FD3EE"),
	ArmL = Color3.fromHex("9FD3EE"),
	Legs = Color3.fromHex("7FB069"),
}
local ZONE_NAMES: { [HitZones.Zone]: string } = {
	Cockpit = "CABINA",
	Core = "NÚCLEO",
	Front = "TORSO",
	ArmR = "BRAZO DERECHO",
	ArmL = "BRAZO IZQUIERDO",
	Legs = "PIERNAS",
}

local boxesDrawn = false

local function read()
	local zone = player:GetAttribute(Zones.ATTRIBUTE)
	local name = if type(zone) == "string" then zone else nil
	if ZoneState.zone() ~= name then
		ZoneState.zone(name)
		if name ~= "DevRoom" then
			ZoneState.boxes(false)
			ZoneState.log(false)
		end
		ZoneState.practice(nil)
	end
	if name ~= "DevRoom" then
		return
	end
	local folder = Pilots.folder()
	local mode = folder and folder:GetAttribute("Mode") -- BotService
	local new: ZoneState.Room = {
		bots = #Pilots.bots(),
		mode = if table.find(BotBrain.MODES, mode :: any) then mode :: BotBrain.Mode else "Still",
		invulnerable = player:GetAttribute("DevInvulnerable") == true, -- CombatService
		noCooldown = player:GetAttribute("DevNoCooldown") == true, -- FrameSimulation
		botsInvulnerable = folder ~= nil and folder:GetAttribute("DevInvulnerable") == true,
	}
	local old = ZoneState.room()
	for key, value in new :: any do
		if (old :: any)[key] ~= value then
			ZoneState.room(new)
			return
		end
	end
end

local function drawBoxes(on: boolean)
	for _, pilot in Pilots.all() do
		local shown = on and pilot:GetAttribute(Destruction.DOWN) ~= true
		local frame = Frames.of(pilot)
		local chassis = frame and frame:FindFirstChild("Chassis")
		local hitbox = chassis and chassis:FindFirstChild("Hitbox")
		for _, box in if hitbox then hitbox:GetChildren() else {} do
			local zone = HitZones.zoneOf(box.Name)
			if box:IsA("BasePart") and zone then
				box.Transparency = if shown then BOX_TRANSPARENCY else 1
				box.Color = BOX_COLORS[zone]
			end
		end
	end
end

local function update()
	read()
	local on = ZoneState.boxes()
	if on or boxesDrawn then
		drawBoxes(on)
		boxesDrawn = on
	end
end

export type Request = "AddBot" | "ClearBots" | "Mode" | "Equip" | "Invulnerable" | "NoCooldown" | "BotsInvulnerable"

-- Asks the development room for something, with the panel's current picks.
function ZoneController.ask(action: Request, mode: string?, on: boolean?)
	Net.DevRequest.Fire({
		Action = action,
		Mode = mode or "",
		Chassis = ZoneState.chassis(),
		Weapon = ZoneState.weapon(),
		Shoulder = ZoneState.shoulder(),
		System = ZoneState.system(),
		On = on == true,
	})
end

-- A burst goes on while its hits come less than BURST_GAP seconds apart.
local BURST_GAP = 2.5
local burstFrom, burstLast, burstTotal = 0, -math.huge, 0
local function countHit(damage: number)
	local now = os.clock()
	if now - burstLast > BURST_GAP then
		burstFrom, burstTotal = now, 0
	end
	burstLast = now
	burstTotal += damage
	-- Under a second there is no rate to speak of yet.
	local rate = burstTotal / math.max(now - burstFrom, 1)
	ZoneState.practice({ dps = math.floor(rate + 0.5), last = math.floor(damage + 0.5) })
end

function ZoneController.leave()
	Net.LeaveZone.Fire(0)
end

function ZoneController.Init() end

function ZoneController.Start()
	RunService.Heartbeat:Connect(FrameBudget.wrap("Zone", update))
	WeaponController.HitSeen:Connect(function(shooter: Instance, victim: Instance, zone: HitZones.Zone, damage: number)
		if shooter == player and (ZoneState.zone() == "Range" or ZoneState.zone() == "DevRoom") then
			countHit(damage)
		end
		if ZoneState.log() and (shooter == player or victim == player) then
			CombatFeedback.addLine(
				"DBG",
				`{string.upper(shooter.Name)} > {string.upper(victim.Name)} · {ZONE_NAMES[zone]} · {damage}`,
				victim == player
			)
		end
	end)
end

return ZoneController
