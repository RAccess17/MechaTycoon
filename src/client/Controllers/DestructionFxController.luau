--!strict
-- Draws Frame destruction (Data/Destruction): sparks over a shut-down Frame for SHUTDOWN_TIME
-- while it collapses (LegsController sinks its hip and pitches its torso, MechaFxController
-- hangs its arms, both from `collapse`), then its blast in two beats with debris when the
-- server says it exploded (FrameExploded), and the wreck: darkened, dull and smoking until it
-- deploys again. When the server says who destroyed whom (FrameDestroyed), the victim gets an
-- ALERTA line and the destruction camera (CameraController, while UI/State/CombatFeedback.down
-- is set) and the killer a SYS line and the kill marker. The Llegada comes in Phase 1.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatFeedback = require(script.Parent.Parent.UI.State.CombatFeedback)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local RocketController = require(script.Parent.RocketController)

local DestructionFxController = {}

local SPARK_COLOR = Color3.fromHex("D9A43A")
local DEBRIS_HOT = Color3.fromHex("FF8A3D")
local SPARK_EVERY = 0.07 -- seconds between sparks on one Frame
local SPARK_TIME = 0.08
local SPARK_SIZE = 0.6
local GRAVITY = 196.2

-- Frames shut down: since when (for the collapse and the sparks), the last spark and the last
-- smoke block, and whether the wreck has been darkened.
type Down = { frame: Model, since: number, lastSpark: number, lastSmoke: number, wrecked: boolean }
local downed: { [Player]: Down } = {}

type Piece = { part: BasePart, born: number, life: number, update: (Piece, number) -> () }
local pieces: { Piece } = {}

local function block(size: number, color: Color3, material: Enum.Material, at: CFrame): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = Vector3.one * size
	part.CFrame = at
	part.Parent = Workspace
	return part
end

local function chassisBox(frame: Model): (CFrame, Vector3)
	local chassis = frame:FindFirstChild("Chassis")
	local target = if chassis and chassis:IsA("Model") then chassis else frame
	return target:GetBoundingBox()
end

local function spark(frame: Model)
	local cframe, size = chassisBox(frame)
	local offset =
		Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.5) * size.Y, (math.random() - 0.5) * size.Z)
	local part = block(SPARK_SIZE, SPARK_COLOR, Enum.Material.Neon, cframe * CFrame.new(offset))
	task.delay(SPARK_TIME, part.Destroy, part)
end

local function between(range: { min: number, max: number }): number
	return range.min + math.random() * (range.max - range.min)
end

-- Blocks thrown up and out of the blast; they fall and vanish.
local function debris(at: Vector3)
	local d = Destruction.DEBRIS
	for i = 1, d.count do
		local angle = math.random() * 2 * math.pi
		local up = 0.5 + math.random() * 0.8
		local velocity = Vector3.new(math.cos(angle), up, math.sin(angle)).Unit * between(d.speed)
		local hot = i % 3 == 0
		local part = block(
			between(d.size),
			if hot then DEBRIS_HOT else Destruction.WRECK_COLOR,
			if hot then Enum.Material.Neon else Enum.Material.Metal,
			CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		)
		local spin = CFrame.Angles(math.random() * 0.3, math.random() * 0.3, math.random() * 0.3)
		table.insert(pieces, {
			part = part,
			born = os.clock(),
			life = d.time,
			update = function(_: Piece, age: number)
				local position = at + velocity * age - Vector3.new(0, GRAVITY * age * age / 2, 0)
				part.CFrame = CFrame.new(position) * part.CFrame.Rotation * spin
			end,
		})
	end
end

local function smoke(frame: Model)
	local s = Destruction.SMOKE
	local cframe, size = chassisBox(frame)
	local from = cframe.Position + Vector3.new((math.random() - 0.5) * size.X * 0.6, size.Y / 2, 0)
	local part = block(s.size, s.color, Enum.Material.SmoothPlastic, CFrame.new(from))
	local angle = math.random() * 2 * math.pi
	local drift = Vector3.new(math.cos(angle), 0, math.sin(angle)) * s.drift * math.random()
	table.insert(pieces, {
		part = part,
		born = os.clock(),
		life = s.time,
		update = function(_: Piece, age: number)
			local t = age / s.time
			part.Size = Vector3.one * math.max(s.size * (1 - t), 0.05)
			part.CFrame = CFrame.new(from + Vector3.new(0, s.rise * t, 0) + drift * t) * CFrame.Angles(0, t * 2, t)
		end,
	})
end

-- Darkens every visible part of the Frame and dulls its Neon: here only, never replicated.
local function wreck(frame: Model)
	for _, part in frame:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			part.Color = part.Color:Lerp(Destruction.WRECK_COLOR, Destruction.WRECK_SHADE)
			if part.Material == Enum.Material.Neon then
				part.Material = Enum.Material.Metal
			end
		end
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal(Destruction.DOWN):Connect(function()
		if player:GetAttribute(Destruction.DOWN) == true and player.Character then
			downed[player] = {
				frame = player.Character,
				since = os.clock(),
				lastSpark = 0,
				lastSmoke = 0,
				wrecked = false,
			}
		else
			downed[player] = nil
			if player == Players.LocalPlayer then
				CombatFeedback.setDown(nil) -- deployed again
			end
		end
	end)
end

-- How far `character` has collapsed, 0 (standing) to 1 (down), eased in like a falling weight.
function DestructionFxController.collapse(character: Model): number
	local player = Players:GetPlayerFromCharacter(character)
	local state = player and downed[player]
	if state == nil or state.frame ~= character then
		return 0
	end
	local t = math.clamp((os.clock() - state.since) / Destruction.SHUTDOWN_TIME, 0, 1)
	return t * t
end

local function update()
	local now = os.clock()
	for player, state in downed do
		local frame = state.frame
		if player.Character ~= frame or frame.Parent == nil then
			downed[player] = nil
		elseif not state.wrecked then
			if now - state.since <= Destruction.SHUTDOWN_TIME and now - state.lastSpark >= SPARK_EVERY then
				state.lastSpark = now
				spark(frame)
			end
		elseif now - state.lastSmoke >= Destruction.SMOKE.every then
			state.lastSmoke = now
			smoke(frame)
		end
	end
	for i = #pieces, 1, -1 do
		local piece = pieces[i]
		local age = now - piece.born
		if age >= piece.life then
			piece.part:Destroy()
			table.remove(pieces, i)
		else
			piece.update(piece, age)
		end
	end
end

local function onExploded(value: { Player: Player, At: Vector3, Radius: number })
	RocketController.blast(value.At, value.Radius)
	task.delay(Destruction.BLAST_SECOND_DELAY, function()
		RocketController.blast(value.At + Vector3.new(0, 2, 0), value.Radius * Destruction.BLAST_SECOND_SCALE)
		debris(value.At)
	end)
	local state = downed[value.Player]
	if state and not state.wrecked then
		state.wrecked = true
		wreck(state.frame)
	end
end

function DestructionFxController.Init() end

function DestructionFxController.Start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		downed[player] = nil
	end)
	Net.FrameDestroyed.On(function(value: { Victim: Player, By: Player })
		local me = Players.LocalPlayer
		if value.Victim == me then
			local now = os.clock()
			local by = if value.By ~= me then value.By.Name else nil
			CombatFeedback.setDown({ by = by, at = now, respawnAt = now + Destruction.RESPAWN_TIME })
			-- Usernames are ASCII, so string.upper is safe on them (not on "ó").
			local text = if by then `ARMAZÓN DESTRUIDO POR {string.upper(by)}` else "ARMAZÓN DESTRUIDO"
			CombatFeedback.addLine("ALERTA", text, true)
		elseif value.By == me then
			CombatFeedback.confirmKill()
			CombatFeedback.addLine("SYS", `OBJETIVO DESTRUIDO: {string.upper(value.Victim.Name)}`, false)
		end
	end)
	Net.FrameExploded.On(onExploded)
	RunService.Heartbeat:Connect(FrameBudget.wrap("DestructionFx", update))
end

return DestructionFxController
