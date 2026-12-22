--!strict
-- What weapons and abilities sound like (Data/Sounds), on every Frame, read from the simulation's
-- attributes on its Root. The own ones play at once, predicted, in the pilot's ears; the others' come
-- from where they stand. What a projectile does is heard where it is drawn (RocketController).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Destruction = require(ReplicatedStorage.Shared.Data.Destruction)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local Frames = require(ReplicatedStorage.Shared.Frames)
local Pilots = require(ReplicatedStorage.Shared.Pilots)
local SoundController = require(script.Parent.SoundController)
local Sounds = require(ReplicatedStorage.Shared.Data.Sounds)

type Pilot = Pilots.Pilot
type Heard = {
	shots: number,
	repulses: number,
	reloading: boolean,
	charging: boolean,
	cloaked: boolean,
	guarding: boolean,
	motor: Sound?,
	hum: Sound?,
}

local CombatSoundController = {}

local Attr = FrameSimulation.Attr
local player = Players.LocalPlayer

local heard: { [BasePart]: Heard } = {}

local function number(root: BasePart, name: string): number
	local value = root:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function partId(root: BasePart, name: string): string
	local value = root:GetAttribute(name)
	return if type(value) == "string" then value else ""
end

local function silence(entry: Heard)
	if entry.motor then
		entry.motor:Destroy()
		entry.motor = nil
	end
	if entry.hum then
		entry.hum:Destroy()
		entry.hum = nil
	end
end

local function listen(pilot: Pilot, root: BasePart)
	local own = pilot == player
	local function sound(spec: Sounds.Sound?, rollOff: Sounds.RollOff)
		if spec == nil then
			return
		elseif own then
			SoundController.play(spec, Sounds.OWN_VOLUME)
		else
			SoundController.playAt(spec, root.Position, rollOff)
		end
	end

	local shots = number(root, Attr.Shots)
	local repulses = number(root, Attr.TacUses)
	local reloading = number(root, Attr.Reload) > 0
	local charging = number(root, Attr.ShoCharge) > 0
	local cloaked = number(root, Attr.Cloak) > 0
	local guarding = FrameSimulation.guardOf(root) ~= nil and FrameSimulation.guarding(root)
	local entry = heard[root]
	if entry == nil then
		-- Just come into sight: what it did before is not news.
		heard[root] = {
			shots = shots,
			repulses = repulses,
			reloading = reloading,
			charging = charging,
			cloaked = cloaked,
			guarding = false,
			motor = nil,
			hum = nil,
		}
		return
	end

	-- A correction may take predicted uses back: the count goes down and nothing sounds. Shots that
	-- arrive together sound as one.
	if shots > entry.shots then
		sound(Sounds.FIRE[partId(root, Attr.Weapon)], Sounds.FAR)
	end
	entry.shots = shots
	local tactical = Abilities[partId(root, Attr.Tactical)]
	if repulses > entry.repulses and tactical and tactical.repulse then
		sound(Sounds.REPULSE, Sounds.FAR)
	end
	entry.repulses = repulses

	if reloading ~= entry.reloading then
		entry.reloading = reloading
		local opens = Sounds.RELOAD[partId(root, Attr.Weapon)] or Sounds.RELOAD_START
		sound(if reloading then opens else Sounds.RELOAD_END, Sounds.NEAR)
	end
	if charging ~= entry.charging then
		entry.charging = charging
		if charging then
			sound(Sounds.CHARGE[partId(root, Attr.Shoulder)], Sounds.FAR)
		end
	end
	if cloaked ~= entry.cloaked then
		entry.cloaked = cloaked
		sound(if cloaked then Sounds.CLOAK_ON else Sounds.CLOAK_OFF, Sounds.CLOAK_ROLL_OFF)
	end

	if guarding ~= entry.guarding then
		entry.guarding = guarding
		if guarding then
			sound(Sounds.GUARD_UP, Sounds.FAR)
		else
			local left = pilot:GetAttribute(FrameSimulation.GUARD)
			local broken = type(left) == "number" and left <= 0
			sound(if broken then Sounds.GUARD_BREAK else Sounds.GUARD_DOWN, Sounds.FAR)
		end
	end
	local holder: Instance? = if own then nil else root
	if guarding and entry.hum == nil then
		entry.hum = SoundController.loop(Sounds.GUARD_HUM, holder, Sounds.NEAR)
	elseif not guarding and entry.hum then
		entry.hum:Destroy()
		entry.hum = nil
	end

	-- The barrels' motor: its pitch and volume follow their speed.
	local spin = math.clamp(number(root, Attr.Spin), 0, 1)
	if spin > 0 then
		local motor = entry.motor or SoundController.loop(Sounds.SPIN, holder, Sounds.NEAR)
		entry.motor = motor
		local pitch = Sounds.SPIN.pitch
		motor.PlaybackSpeed = pitch.min + (pitch.max - pitch.min) * spin
		motor.Volume = Sounds.SPIN.volume * spin * (if own then Sounds.OWN_VOLUME else 1)
	elseif entry.motor then
		entry.motor:Destroy()
		entry.motor = nil
	end
end

local function update()
	local seen: { [BasePart]: boolean } = {}
	for _, pilot in Pilots.all() do
		local frame = Frames.of(pilot)
		local root = frame and frame.PrimaryPart
		if root and pilot:GetAttribute(Destruction.DOWN) ~= true then
			seen[root] = true
			listen(pilot, root)
		end
	end
	for root, entry in heard do
		if not seen[root] then
			silence(entry)
			heard[root] = nil
		end
	end
end

function CombatSoundController.Init() end

function CombatSoundController.Start()
	RunService:BindToRenderStep(
		"CombatSound",
		Enum.RenderPriority.Camera.Value + 6,
		FrameBudget.wrap("CombatSound", update)
	)
end

return CombatSoundController
