--!strict
-- The parts of the cockpit HUD that show numbers moving on almost every frame of a fight: Integrity and
-- shield, dash charges, abilities, Armament and the touch buttons' recharge. Each one reads
-- UI/State/FrameStatus by itself, so the shield coming back or a reload draws only its own panel and not
-- the whole HUD (Hud), and each passes on its numbers in the steps the eye can tell apart, so a panel is
-- drawn again only when it would look different.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbilityBoxes = require(script.Parent.AbilityBoxes)
local ArmamentPanel = require(script.Parent.ArmamentPanel)
local CombatFeedback = require(script.Parent.Parent.State.CombatFeedback)
local DashCharges = require(script.Parent.DashCharges)
local FrameStatus = require(script.Parent.Parent.State.FrameStatus)
local IntegrityPanel = require(script.Parent.IntegrityPanel)
local LockMark = require(script.Parent.LockMark)
local LockState = require(script.Parent.Parent.State.LockState)
local MatchPanel = require(script.Parent.MatchPanel)
local MatchStatus = require(script.Parent.Parent.State.MatchStatus)
local MissionPanel = require(script.Parent.MissionPanel)
local MissionStatus = require(script.Parent.Parent.State.MissionStatus)
local React = require(ReplicatedStorage.Packages.React)
local Reticle = require(script.Parent.Reticle)
local SystemLog = require(script.Parent.SystemLog)
local TouchControls = require(script.Parent.TouchControls)
local useAtom = require(script.Parent.Parent.Hooks.useAtom)

local e = React.createElement

local FramePanels = {}

local SHIELD_STEPS = 76 -- four to each segment of its bar
local DASH_STEPS = 32 -- as many as pixels in a segment

-- Whether two props are the same, looking also inside plain tables (an ability's box).
local function same(a: any, b: any): boolean
	if a == b then
		return true
	elseif type(a) ~= "table" or type(b) ~= "table" or getmetatable(a) ~= nil or getmetatable(b) ~= nil then
		return false
	end
	for key, value in a do
		if not same(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local Integrity: any = React.memo(IntegrityPanel :: any)
local Dash: any = React.memo(DashCharges :: any)
local Abilities: any = React.memo(AbilityBoxes :: any, same)
local Armament: any = React.memo(ArmamentPanel :: any)

-- `value` of `max` in `steps` steps. Rounded down, so it is full only when it really is.
local function stepped(value: number, max: number, steps: number): number
	return if max > 0 then math.floor(value / max * steps + 1e-6) / steps * max else value
end

function FramePanels.Integrity(props: { critical: boolean })
	local status = useAtom(FrameStatus.status)
	return status
		and e(Integrity, {
			integrity = status.integrity,
			max = status.integrityMax,
			shield = stepped(status.shield, status.shieldMax, SHIELD_STEPS),
			shieldMax = status.shieldMax,
			hit = CombatFeedback.zoneHit,
			critical = props.critical,
		})
end

function FramePanels.Dash()
	local status = useAtom(FrameStatus.status)
	return status
		and e(Dash, {
			charges = status.charges,
			max = status.chargesMax,
			recharge = stepped(status.recharge, status.rechargeTime, DASH_STEPS),
			rechargeTime = status.rechargeTime,
		})
end

function FramePanels.Abilities()
	local status = useAtom(FrameStatus.status)
	return status
		and e(Abilities, {
			tactical = {
				partId = status.tacticalId,
				ready = status.tacticalReady,
				active = status.tacticalActive,
				charging = false,
				blocked = status.tacticalBlocked,
			},
			shoulder = {
				partId = status.shoulderId,
				ready = status.shoulderReady,
				active = false,
				charging = status.shoulderCharging,
				blocked = false,
			},
		})
end

function FramePanels.Armament(props: { scale: number })
	local status = useAtom(FrameStatus.status)
	if status == nil then
		return nil
	end
	-- The meter lights whole rounds: how many the reload has put back, plus a hair so it never reads as done.
	local magazine = math.max(status.magazine, 1)
	local reload = status.reload
	if reload > 0 and status.reloadTime > 0 then
		local back = math.floor(magazine * (1 - reload / status.reloadTime))
		reload = math.max((1 - (back + 0.5) / magazine) * status.reloadTime, 1e-3)
	end
	return e(Armament, {
		scale = props.scale,
		name = status.weaponName,
		ammo = status.ammo,
		magazine = status.magazine,
		reload = reload,
		reloadTime = status.reloadTime,
	})
end

-- The touch controls, with each ability's recharge in its button.
local Touch: any = React.memo(TouchControls :: any, same)

function FramePanels.Touch(props: any)
	local status = useAtom(FrameStatus.status)
	return e(Touch, {
		scale = props.scale,
		bindButton = props.bindButton,
		onStick = props.onStick,
		onLook = props.onLook,
		ready = status and {
			Tactical = if status.tacticalBlocked then 0 else status.tacticalReady,
			Shoulder = if status.shoulderCharging then 0 else status.shoulderReady,
		},
	})
end

-- The reticle with this pilot's last hits, which come several a second.
function FramePanels.Reticle(props: { clock: any, cone: boolean, radius: (degrees: number?) -> number })
	return e(Reticle, {
		clock = props.clock,
		hit = useAtom(CombatFeedback.hitConfirm),
		kill = useAtom(CombatFeedback.killConfirm),
		pellets = useAtom(CombatFeedback.pellets),
		cone = props.cone,
		radius = props.radius,
	})
end

function FramePanels.Log(props: { clock: any, scale: number, down: CombatFeedback.Down?, out: boolean })
	return e(SystemLog, {
		clock = props.clock,
		scale = props.scale,
		lines = useAtom(CombatFeedback.systemLines),
		down = props.down,
		out = props.out,
	})
end

function FramePanels.Lock(props: {
	clock: any,
	scale: number,
	point: (lock: LockState.Lock, scale: number) -> (Vector2?, number),
})
	local lock = useAtom(LockState.lock)
	return lock
		and e(LockMark, {
			clock = props.clock,
			scale = props.scale,
			progress = lock.progress,
			kept = lock.kept,
			at = function()
				return props.point(lock, props.scale)
			end,
		})
end

-- The mission's panel: the Relay's bar moves with every shot on it.
function FramePanels.Mission(props: { clock: any })
	local mission = useAtom(MissionStatus.status)
	return mission
		and e(MissionPanel, {
			clock = props.clock,
			state = mission.state,
			wave = mission.wave,
			waves = mission.waves,
			relay = mission.relay,
			relayMax = mission.relayMax,
			deadline = mission.deadline,
			respawns = mission.respawns,
			linkLost = mission.linkLost,
			result = mission.result,
			threat = mission.threat,
		})
end

-- The arena match's.
function FramePanels.Match(props: { clock: any })
	local match = useAtom(MatchStatus.status)
	return match
		and e(MatchPanel, {
			clock = props.clock,
			state = match.state,
			deadline = match.deadline,
			operators = match.operators,
			kills = match.kills,
			bots = match.bots,
			place = match.place,
			best = match.best,
		})
end

return FramePanels
