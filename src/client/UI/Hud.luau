--!strict
-- Cockpit HUD root (docs/ui-ux.md, "HUD de cabina"). Phase 0 holds the reticle with its hit
-- marker, the damage direction, the Integrity panel, the dash charges, the Armament panel and,
-- while the player uses touch, the touch controls: the pieces of the mock-up
-- (docs/mockups/hud-cabina.html) that already have real data. The rest comes in Phase 1. Laid
-- out in Offset at the 1920 x 1080 reference inside one root UIScale.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ArmamentPanel = require(script.Parent.Components.ArmamentPanel)
local BaseHud = require(script.Parent.Components.BaseHud)
local BaseStatus = require(script.Parent.State.BaseStatus)
local CombatFeedback = require(script.Parent.State.CombatFeedback)
local DamageDirection = require(script.Parent.Components.DamageDirection)
local DashCharges = require(script.Parent.Components.DashCharges)
local FrameStatus = require(script.Parent.State.FrameStatus)
local IntegrityPanel = require(script.Parent.Components.IntegrityPanel)
local MissionPanel = require(script.Parent.Components.MissionPanel)
local MissionStatus = require(script.Parent.State.MissionStatus)
local React = require(ReplicatedStorage.Packages.React)
local Reticle = require(script.Parent.Components.Reticle)
local StationPrompt = require(script.Parent.Components.StationPrompt)
local SystemLog = require(script.Parent.Components.SystemLog)
local Tokens = require(script.Parent.Styles.Tokens)
local TouchControls = require(script.Parent.Components.TouchControls)
local useAtom = require(script.Parent.Hooks.useAtom)
local useClock = require(script.Parent.Hooks.useClock)
local usePreferredInput = require(script.Parent.Hooks.usePreferredInput)

-- What the touch controls report to (HudController passes InputController and CameraController).
export type Props = {
	bindButton: (action: string, button: GuiButton?) -> (),
	onStick: (direction: Vector2) -> (),
	onLook: (delta: Vector2) -> (),
	onPromptPress: () -> (),
	onPromptRelease: () -> (),
}

local e = React.createElement

-- Margins of the floating panels from the screen's bottom corners. With touch they rise above
-- the stick and the button arc (docs/ui-ux.md, "Táctil": nothing important under the thumbs).
local EDGE = Tokens.space.s48
local TOUCH_LIFT = 544
-- The station prompt sits low in the middle, above Roblox's own touch controls on foot.
local PROMPT_LIFT = 192

local function cameraForward(): (number, number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return 0, -1
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		-- Looking straight up or down: the camera's up vector still says which way it faces.
		local up = camera.CFrame.UpVector * (if look.Y > 0 then -1 else 1)
		flat = Vector3.new(up.X, 0, up.Z)
	end
	flat = flat.Unit
	return flat.X, flat.Z
end

local function useViewport(): Vector2
	local camera = Workspace.CurrentCamera
	local size, setSize = React.useState(if camera then camera.ViewportSize else Vector2.new(1920, 1080))
	React.useEffect(function()
		local connection = camera
			and camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				setSize(camera.ViewportSize)
			end)
		return function()
			if connection then
				connection:Disconnect()
			end
		end
	end, { camera })
	return size
end

local function Hud(props: Props)
	local clock = useClock()
	local input = usePreferredInput()
	local hit = useAtom(CombatFeedback.hitConfirm)
	local marks = useAtom(CombatFeedback.damageMarks)
	local zoneHit = useAtom(CombatFeedback.zoneHit)
	local kill = useAtom(CombatFeedback.killConfirm)
	local lines = useAtom(CombatFeedback.systemLines)
	local down = useAtom(CombatFeedback.down)
	-- While destroyed the camera is outside (CameraController): only the system lines stay.
	local frameStatus = useAtom(FrameStatus.status)
	local status = if down then nil else frameStatus
	local onFoot = useAtom(BaseStatus.onFoot)
	local wallet = useAtom(BaseStatus.wallet)
	local prompt = useAtom(BaseStatus.prompt)
	local mission = useAtom(MissionStatus.status)
	local viewport = useViewport()
	local scale = viewport.Y / Tokens.REFERENCE_HEIGHT
	-- On a small screen the base and mission panels stop shrinking with the rest.
	local grow = math.max(1, Tokens.MIN_PANEL_SCALE / scale)
	-- The base panel hangs below Roblox's top bar, whose buttons sit in that corner.
	local top = math.max(EDGE, GuiService.TopbarInset.Max.Y / scale + Tokens.space.s8)
	local bottom = if input == Enum.PreferredInput.Touch then TOUCH_LIFT else EDGE
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(viewport.X / scale, Tokens.REFERENCE_HEIGHT),
		BackgroundTransparency = 1,
	}, {
		Scale = e("UIScale", { Scale = scale }),
		DamageDirection = if down or onFoot
			then nil
			else e(DamageDirection, { clock = clock, marks = marks, forward = cameraForward }),
		Reticle = if down or onFoot then nil else e(Reticle, { clock = clock, hit = hit, kill = kill }),
		SystemLog = e(
			SystemLog,
			{ clock = clock, scale = scale, lines = lines, down = down, out = mission ~= nil and mission.out }
		),
		Integrity = status and e("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, EDGE, 1, -bottom),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Panel = e(IntegrityPanel, {
				clock = clock,
				integrity = status.integrity,
				max = status.integrityMax,
				shield = status.shield,
				shieldMax = status.shieldMax,
				hit = zoneHit,
			}),
		}),
		Dash = status and e("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -EDGE),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Charges = e(DashCharges, {
				charges = status.charges,
				max = status.chargesMax,
				recharge = status.recharge,
				rechargeTime = status.rechargeTime,
			}),
		}),
		Armament = status and e("Frame", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -EDGE, 1, -bottom),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Panel = e(ArmamentPanel, {
				scale = scale,
				name = status.weaponName,
				ammo = status.ammo,
				magazine = status.magazine,
				reload = status.reload,
				reloadTime = status.reloadTime,
			}),
		}),
		Mission = if mission
			then e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, EDGE),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Panel = e(MissionPanel, {
					clock = clock,
					state = mission.state,
					wave = mission.wave,
					waves = mission.waves,
					relay = mission.relay,
					relayMax = mission.relayMax,
					deadline = mission.deadline,
					respawns = mission.respawns,
					result = mission.result,
				}),
			})
			else nil,
		Base = if onFoot
			then e("Frame", {
				Position = UDim2.fromOffset(EDGE, top),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Panel = e(BaseHud, { bay = wallet.bay, credits = wallet.credits, isotopes = wallet.isotopes }),
			})
			else nil,
		Prompt = if onFoot and prompt
			then e("Frame", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -PROMPT_LIFT),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Tag = e(StationPrompt, {
					objectText = prompt.objectText,
					actionText = prompt.actionText,
					keyLabel = prompt.keyLabel,
					progress = clock:map(function(now: number)
						local started = prompt.holdStartedAt
						if started == nil or prompt.holdDuration <= 0 then
							return 0
						end
						return (now - started) / prompt.holdDuration
					end),
					onPress = props.onPromptPress,
					onRelease = props.onPromptRelease,
				}),
			})
			else nil,
		Touch = if input == Enum.PreferredInput.Touch
				and not down
				and not onFoot
			then e(TouchControls, {
				scale = scale,
				bindButton = props.bindButton,
				onStick = props.onStick,
				onLook = props.onLook,
			})
			else nil,
	})
end

return Hud
