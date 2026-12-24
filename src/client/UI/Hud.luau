--!strict
-- Cockpit HUD root (docs/ui-ux.md, "HUD de cabina"). Phase 0 holds the reticle with its hit
-- marker, the damage direction, the Integrity panel, the dash charges, the abilities and the
-- Micro-rockets' lock, the Armament panel and,
-- while the player uses touch, the touch controls: the pieces of the mock-up
-- (docs/mockups/hud-cabina.html) that already have real data. The rest comes in Phase 1. Laid
-- out in Offset at the 1920 x 1080 reference inside one root UIScale.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AbilityBoxes = require(script.Parent.Components.AbilityBoxes)
local ArmamentPanel = require(script.Parent.Components.ArmamentPanel)
local BaseHud = require(script.Parent.Components.BaseHud)
local BaseStatus = require(script.Parent.State.BaseStatus)
local CockpitScreens = require(script.Parent.State.CockpitScreens)
local CombatFeedback = require(script.Parent.State.CombatFeedback)
local CriticalGlass = require(script.Parent.Components.CriticalGlass)
local DamageDirection = require(script.Parent.Components.DamageDirection)
local DashCharges = require(script.Parent.Components.DashCharges)
local FrameStatus = require(script.Parent.State.FrameStatus)
local Frames = require(ReplicatedStorage.Shared.Frames)
local GameFeel = require(ReplicatedStorage.Shared.Data.GameFeel)
local HintPanel = require(script.Parent.Components.HintPanel)
local IntegrityPanel = require(script.Parent.Components.IntegrityPanel)
local LockMark = require(script.Parent.Components.LockMark)
local LockState = require(script.Parent.State.LockState)
local MenuState = require(script.Parent.State.MenuState)
local MenuTag = require(script.Parent.Components.MenuTag)
local Minimap = require(script.Parent.Components.Minimap)
local MissionPanel = require(script.Parent.Components.MissionPanel)
local MissionStatus = require(script.Parent.State.MissionStatus)
local ModuleList = require(script.Parent.Components.ModuleList)
local ModuleOffer = require(script.Parent.Components.ModuleOffer)
local ModuleState = require(script.Parent.State.ModuleState)
local Modules = require(ReplicatedStorage.Shared.Logic.Modules)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local Reticle = require(script.Parent.Components.Reticle)
local ScreenGlass = require(script.Parent.Components.ScreenGlass)
local ScreenShade = require(script.Parent.Components.ScreenShade)
local ScreenStatic = require(script.Parent.Components.ScreenStatic)
local SensorOverlay = require(script.Parent.Components.SensorOverlay)
local SettingsState = require(script.Parent.State.SettingsState)
local StationPrompt = require(script.Parent.Components.StationPrompt)
local SystemLog = require(script.Parent.Components.SystemLog)
local Tokens = require(script.Parent.Styles.Tokens)
local TouchControls = require(script.Parent.Components.TouchControls)
local TutorialState = require(script.Parent.State.TutorialState)
local ZoneState = require(script.Parent.State.ZoneState)
local ZoneTag = require(script.Parent.Components.ZoneTag)
local Zones = require(ReplicatedStorage.Shared.Data.Zones)
local useAtom = require(script.Parent.Hooks.useAtom)
local useClock = require(script.Parent.Hooks.useClock)
local usePreferredInput = require(script.Parent.Hooks.usePreferredInput)
local useViewport = require(script.Parent.Hooks.useViewport)

-- What the touch controls report to (HudController passes InputController and CameraController).
export type Props = {
	bindButton: (action: string, button: GuiButton?) -> (),
	onStick: (direction: Vector2) -> (),
	onLook: (delta: Vector2) -> (),
	onPromptPress: () -> (),
	onPromptRelease: () -> (),
	onZonePanel: () -> (),
	onModule: (index: number) -> (),
	onMenu: () -> (),
}

local e = React.createElement

-- Margins of the floating panels from the screen's bottom corners. With touch they rise above
-- the stick and the button arc (docs/ui-ux.md, "Táctil": nothing important under the thumbs).
local EDGE = Tokens.space.s48
local ABILITY_LIFT = Tokens.space.s24 -- from the dash charges' foot to the ability boxes'
local TOUCH_LIFT = 544
-- The station prompt sits low in the middle, above Roblox's own touch controls on foot.
local PROMPT_LIFT = 192
-- The tutorial's hints: over the dashboard, and on foot over the station prompt.
local HINT_LIFT = 272
local HINT_LIFT_BASE = 304
local MENU_ASIDE = 148 -- from the middle of the screen: past half the mission's panel
-- With the cockpit's monitors on (UI/State/CockpitScreens): the lower panels stand inside its frame, and
-- what hangs from the top or the left hangs under a monitor.
local SCREEN_EDGE = 64
local SCREEN_EDGE_TOUCH = 112 -- raised over the thumbs, they meet the posts
local SCREEN_MENU_ASIDE = 208
local UNDER_MONITOR = 212
local STATIC_BANDS = 10 -- of interference on the view, at a heavy blow
local MODULES_AT, MODULES_AT_SCREEN = 0.42, 0.48 -- of the screen's height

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

-- Where the lock's target is on the HUD and half its size there, or nil out of view. One kept with the
-- aim off its target goes around the crosshair.
local FRAME_HALF, ENEMY_HALF = 11, 3.5 -- studs
local KEPT_HALF = 24 -- HUD pixels, around the crosshair
local function lockPoint(lock: LockState.Lock, scale: number): (Vector2?, number)
	local camera = Workspace.CurrentCamera
	if camera and lock.kept > 0 then
		return camera.ViewportSize / 2 / scale, KEPT_HALF
	end
	local at: Vector3? = nil
	local half = FRAME_HALF
	if lock.enemy then
		local enemies = Workspace:FindFirstChild("Enemies") -- EnemyService
		local model = enemies and enemies:FindFirstChild(`Enemy{lock.enemy}`)
		at = if model and model:IsA("Model") then model:GetPivot().Position else nil
		half = ENEMY_HALF
	else
		local frame = lock.player and Frames.of(lock.player)
		at = frame and frame.PrimaryPart and Frames.chest(frame.PrimaryPart)
	end
	if camera == nil or at == nil then
		return nil, 0
	end
	local point = camera:WorldToViewportPoint(at :: Vector3)
	if point.Z <= 0 then
		return nil, 0
	end
	local perStud = camera.ViewportSize.Y / (2 * point.Z * math.tan(math.rad(camera.FieldOfView) / 2))
	return Vector2.new(point.X, point.Y) / scale, half * perStud / scale
end

-- HUD pixels from the center of the view for a direction whose tangent off it is 1.
local function perTangent(scale: number): number
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return 0
	end
	return camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2)) / scale
end

local function Hud(props: Props)
	local clock = useClock()
	local input = usePreferredInput()
	local hit = useAtom(CombatFeedback.hitConfirm)
	local pellets = useAtom(CombatFeedback.pellets)
	local marks = useAtom(CombatFeedback.damageMarks)
	local zoneHit = useAtom(CombatFeedback.zoneHit)
	local kill = useAtom(CombatFeedback.killConfirm)
	local lines = useAtom(CombatFeedback.systemLines)
	local down = useAtom(CombatFeedback.down)
	-- While destroyed the camera is outside (CameraController): only the system lines stay.
	local frameStatus = useAtom(FrameStatus.status)
	local status = if down then nil else frameStatus
	local critical = status ~= nil
		and status.integrity > 0
		and status.integrity <= status.integrityMax * GameFeel.CRITICAL_SHARE
	local viewGlass = useAtom(CockpitScreens.view)
	local lock = useAtom(LockState.lock)
	local onFoot = useAtom(BaseStatus.onFoot)
	local wallet = useAtom(BaseStatus.wallet)
	local prompt = useAtom(BaseStatus.prompt)
	local mission = useAtom(MissionStatus.status)
	local offer = useAtom(ModuleState.offer)
	local menu = useAtom(MenuState.open)
	local options = useAtom(SettingsState.values)
	local hint = useAtom(TutorialState.hint)
	local zoneName = useAtom(ZoneState.zone)
	local practice = useAtom(ZoneState.practice)
	local zone = zoneName and Zones.ZONES[zoneName]
	local viewport = useViewport()
	local scale = viewport.Y / Tokens.REFERENCE_HEIGHT
	-- On a small screen the base and mission panels stop shrinking with the rest.
	local grow = math.max(1, Tokens.MIN_PANEL_SCALE / scale)
	-- The base panel hangs below Roblox's top bar, whose buttons sit in that corner.
	local top = math.max(EDGE, GuiService.TopbarInset.Max.Y / scale + Tokens.space.s8)
	local screens = useAtom(CockpitScreens.shown)
	local touch = input == Enum.PreferredInput.Touch
	local side = if screens == nil then EDGE elseif touch then SCREEN_EDGE_TOUCH else SCREEN_EDGE
	local bottom = if touch then TOUCH_LIFT else EDGE
	local missionPanel = mission
		and e(MissionPanel, {
			clock = clock,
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
	-- What a monitor shows, in the middle of its glass.
	local function glass(id: number, content: any): any
		return e(ScreenGlass, {
			cold = screens ~= nil and screens.cold,
			height = CockpitScreens.CANVAS[id].y,
			clock = clock,
			shock = CockpitScreens.shock,
			critical = critical,
		}, content)
	end
	local function centered(content: any): any
		return e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, { Content = content })
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(viewport.X / scale, Tokens.REFERENCE_HEIGHT),
		BackgroundTransparency = 1,
	}, {
		Scale = e("UIScale", { Scale = scale }),
		Sensors = if down or onFoot
			then nil
			else e(SensorOverlay, { clock = clock, scale = scale, reduced = options.hudDensity == 2 }),
		Shade = if screens then e(ScreenShade) else nil,
		Critical = if critical and viewGlass
			then ReactRoblox.createPortal(
				e(CriticalGlass, { clock = clock, height = CockpitScreens.VIEW_HEIGHT }),
				viewGlass
			)
			else nil,
		Static = if status
			then e(ScreenStatic, { clock = clock, shock = CockpitScreens.shock, bands = STATIC_BANDS })
			else nil,
		MapGlass = screens and ReactRoblox.createPortal(
			glass(1, { Map = centered(e(Minimap, { clock = clock, bare = true })) }),
			screens.map
		),
		MissionGlass = screens and ReactRoblox.createPortal(
			glass(2, { Mission = missionPanel and centered(missionPanel) }),
			screens.mission
		),
		ModulesGlass = screens and ReactRoblox.createPortal(
			glass(3, {
				List = e(ModuleList, {
					ids = Modules.parse(status and status.modules),
					most = if mission then Modules.most(mission.threat) else nil,
				}),
			}),
			screens.modules
		),
		Map = if status
				and menu == nil
				and screens == nil
			then e("Frame", {
				Position = UDim2.fromOffset(EDGE, top),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, { Map = e(Minimap, { clock = clock }) })
			else nil,
		Menu = if menu == nil and (onFoot or input == Enum.PreferredInput.Touch)
			then e("Frame", {
				AnchorPoint = Vector2.new(1, 0),
				-- In the cockpit the zoom button has that corner: it goes beside the mission's panel.
				Position = if onFoot
					then UDim2.new(1, -EDGE, 0, top)
					else UDim2.new(
						0.5,
						-(if screens then SCREEN_MENU_ASIDE else MENU_ASIDE) * grow,
						0,
						Tokens.space.s16
					),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				ZIndex = 2, -- over the touch area that turns the view
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Tag = e(MenuTag, {
					theme = (if onFoot then "Base" else "Cockpit") :: any,
					touch = input == Enum.PreferredInput.Touch,
					onOpen = props.onMenu,
				}),
			})
			else nil,
		DamageDirection = if down or onFoot
			then nil
			else e(
				DamageDirection,
				{ clock = clock, marks = marks, forward = cameraForward, clear = if screens then UNDER_MONITOR else 0 }
			),
		Reticle = if down or onFoot
			then nil
			else e(Reticle, {
				clock = clock,
				hit = hit,
				kill = kill,
				spread = if status then status.spread else 0,
				cone = status ~= nil and status.cone,
				pellets = pellets,
				perTangent = perTangent(scale),
			}),
		SystemLog = e(
			SystemLog,
			{ clock = clock, scale = scale, lines = lines, down = down, out = mission ~= nil and mission.out }
		),
		Integrity = status and e("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, side, 1, -bottom),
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
				critical = critical,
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
		-- Over the dash charges. With touch the buttons themselves show it.
		Abilities = status and input ~= Enum.PreferredInput.Touch and e("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -EDGE - ABILITY_LIFT),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Boxes = e(AbilityBoxes, {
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
				melee = {
					partId = "melee",
					ready = status.meleeReady,
					active = false,
					charging = false,
					blocked = status.tacticalBlocked,
				},
			}),
		}),
		Lock = if status and lock
			then e(LockMark, {
				clock = clock,
				scale = scale,
				progress = lock.progress,
				kept = lock.kept,
				at = function()
					return lockPoint(lock, scale)
				end,
			})
			else nil,
		Armament = status and e("Frame", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -side, 1, -bottom),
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
		Mission = if mission and screens == nil
			then e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, EDGE),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Panel = missionPanel,
			})
			else nil,
		Modules = if offer
				and mission
				and menu == nil
			then e("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, side, if screens then MODULES_AT_SCREEN else MODULES_AT, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				ZIndex = 2, -- over the touch area that turns the view
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Offer = e(ModuleOffer, {
					clock = clock,
					options = offer.options,
					endsAt = offer.endsAt,
					input = input,
					onChoose = props.onModule,
				}),
			})
			else nil,
		Hint = if hint
				and menu == nil
				and not down
			then e("Frame", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, if onFoot then -HINT_LIFT_BASE else -HINT_LIFT),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Panel = e(HintPanel, {
					hint = hint,
					theme = (if onFoot then "Base" else "Cockpit") :: any,
					input = input,
				}),
			})
			else nil,
		Zone = if zone
				and status
				and menu == nil
			then e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, if screens then UNDER_MONITOR * grow else EDGE),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				ZIndex = 2, -- over the touch area that turns the view
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Tag = e(ZoneTag, { title = zone.title, practice = practice, onOpen = props.onZonePanel }),
			})
			else nil,
		-- The Hangar has the Credits on its own panel, and its slots stand where this one hangs.
		Base = if onFoot and (menu == nil or menu == "Deploy")
			then e("Frame", {
				Position = UDim2.fromOffset(EDGE, top),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, {
				Scale = e("UIScale", { Scale = grow }),
				Panel = e(BaseHud, { bay = wallet.bay, credits = wallet.credits, isotopes = wallet.isotopes }),
			})
			else nil,
		Prompt = if onFoot
				and prompt
				and menu == nil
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
					progress = if prompt.holdDuration <= 0
						then nil
						else clock:map(function(now: number)
							local started = prompt.holdStartedAt
							if started == nil then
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
				and menu == nil
			then e(TouchControls, {
				scale = scale,
				bindButton = props.bindButton,
				onStick = props.onStick,
				onLook = props.onLook,
				ready = status and {
					Tactical = if status.tacticalBlocked then 0 else status.tacticalReady,
					Shoulder = if status.shoulderCharging then 0 else status.shoulderReady,
					Melee = if status.tacticalBlocked then 0 else status.meleeReady,
				},
			})
			else nil,
	})
end

return Hud
