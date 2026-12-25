--!strict
-- Cockpit HUD root (docs/ui-ux.md, "HUD de cabina"). Phase 0 holds the reticle with its hit
-- marker, the damage direction, the Integrity panel, the dash charges, the abilities and the
-- Micro-rockets' lock, the Armament panel and,
-- while the player uses touch, the touch controls: the pieces of the mock-up
-- (docs/mockups/hud-cabina.html) that already have real data. The rest comes in Phase 1. Laid
-- out in Offset at the 1920 x 1080 reference inside one root UIScale.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseHud = require(script.Parent.Components.BaseHud)
local BaseStatus = require(script.Parent.State.BaseStatus)
local CockpitScreens = require(script.Parent.State.CockpitScreens)
local CombatFeedback = require(script.Parent.State.CombatFeedback)
local CriticalGlass = require(script.Parent.Components.CriticalGlass)
local DamageDirection = require(script.Parent.Components.DamageDirection)
local DamageState = require(script.Parent.State.DamageState)
local FramePanels = require(script.Parent.Components.FramePanels)
local FrameSimulation = require(ReplicatedStorage.Shared.Simulation.FrameSimulation)
local FrameStatus = require(script.Parent.State.FrameStatus)
local Frames = require(ReplicatedStorage.Shared.Frames)
local HintPanel = require(script.Parent.Components.HintPanel)
local LockState = require(script.Parent.State.LockState)
local MatchStatus = require(script.Parent.State.MatchStatus)
local MenuState = require(script.Parent.State.MenuState)
local MenuTag = require(script.Parent.Components.MenuTag)
local Minimap = require(script.Parent.Components.Minimap)
local MissionStatus = require(script.Parent.State.MissionStatus)
local ModuleList = require(script.Parent.Components.ModuleList)
local ModuleOffer = require(script.Parent.Components.ModuleOffer)
local ModuleState = require(script.Parent.State.ModuleState)
local Modules = require(ReplicatedStorage.Shared.Logic.Modules)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local ScreenGlass = require(script.Parent.Components.ScreenGlass)
local ScreenShade = require(script.Parent.Components.ScreenShade)
local ScreenStatic = require(script.Parent.Components.ScreenStatic)
local SensorOverlay = require(script.Parent.Components.SensorOverlay)
local SettingsState = require(script.Parent.State.SettingsState)
local ShieldGlass = require(script.Parent.Components.ShieldGlass)
local StationPrompt = require(script.Parent.Components.StationPrompt)
local ThermiteGlass = require(script.Parent.Components.ThermiteGlass)
local Tokens = require(script.Parent.Styles.Tokens)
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
	moving: ScreenGui, -- under the HUD's own: what moves on every frame. One element that moves makes Roblox
	-- draw all of its ScreenGui again, so the panels stay out of it (2026-12-24)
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

-- HUD pixels from the center of the view to a direction `degrees` off it; by default, to the edge of the cone the
-- own weapon's next shot goes in, as firing has opened it.
local function reticleRadius(degrees: number?): number
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return 0
	end
	local angle = degrees
	if angle == nil then
		local frame = Frames.of(Players.LocalPlayer)
		local root = frame and frame.PrimaryPart
		angle = if root then FrameSimulation.coneNow(root) else 0
	end
	return math.tan(math.rad(angle :: number))
		* Tokens.REFERENCE_HEIGHT
		/ (2 * math.tan(math.rad(camera.FieldOfView) / 2))
end

-- All the HUD's layout needs of the mission: its panel reads the rest (FramePanels.Mission).
local function missionThreat(): number?
	local mission = MissionStatus.status()
	return mission and mission.threat
end
local function missionOut(): boolean
	local mission = MissionStatus.status()
	return mission ~= nil and mission.out
end

local function matchOn(): boolean
	return MatchStatus.status() ~= nil
end

local function Hud(props: Props)
	local clock = useClock()
	local input = usePreferredInput()
	local down = useAtom(CombatFeedback.down)
	-- While destroyed the camera is outside (CameraController): only the system lines stay.
	local outline = useAtom(FrameStatus.outline)
	local status = if down then nil else outline
	local critical = status ~= nil and status.critical
	local viewGlass = useAtom(CockpitScreens.view)
	local burn = useAtom(CombatFeedback.burn)
	local shieldBroke = useAtom(CombatFeedback.shieldBroke)
	local onFoot = useAtom(BaseStatus.onFoot)
	local wallet = useAtom(BaseStatus.wallet)
	local prompt = useAtom(BaseStatus.prompt)
	local threat = useAtom(missionThreat)
	local out = useAtom(missionOut)
	local inMatch = useAtom(matchOn)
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
	-- One place for both: nobody is in a mission and a match at once.
	local missionPanel = if threat
		then e(FramePanels.Mission, { clock = clock })
		elseif inMatch then e(FramePanels.Match, { clock = clock })
		else nil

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
		Moving = ReactRoblox.createPortal(
			e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(viewport.X / scale, Tokens.REFERENCE_HEIGHT),
				BackgroundTransparency = 1,
			}, {
				Scale = e("UIScale", { Scale = scale }),
				Shade = if screens then e(ScreenShade) else nil,
				Sensors = if down or onFoot
					then nil
					else e(SensorOverlay, { scale = scale, reduced = options.hudDensity == 2 }),
				Reticle = if down
						or onFoot
						or (status and status.atEase)
					then nil
					else e(
						FramePanels.Reticle,
						{ clock = clock, cone = status ~= nil and status.cone, radius = reticleRadius }
					),
				Damage = if down or onFoot then nil else e(DamageDirection, { ways = DamageState.ways }),
			}),
			props.moving
		),
		Critical = if critical and viewGlass
			then ReactRoblox.createPortal(
				e(CriticalGlass, { clock = clock, height = CockpitScreens.VIEW_HEIGHT }),
				viewGlass
			)
			else nil,
		Thermite = if burn
				and status
				and viewGlass
			then ReactRoblox.createPortal(
				e(ThermiteGlass, { clock = clock, at = burn.at, cooledAt = burn.cooledAt }),
				viewGlass
			)
			else nil,
		ShieldBroke = if shieldBroke
				and status
				and viewGlass
			then ReactRoblox.createPortal(e(ShieldGlass, { clock = clock, at = shieldBroke }), viewGlass)
			else nil,
		Static = if status then e(ScreenStatic, { shock = CockpitScreens.shock, bands = STATIC_BANDS }) else nil,
		MapGlass = screens
			and ReactRoblox.createPortal(glass(1, { Map = centered(e(Minimap, { bare = true })) }), screens.map),
		MissionGlass = screens and ReactRoblox.createPortal(
			glass(2, { Mission = missionPanel and centered(missionPanel) }),
			screens.mission
		),
		ModulesGlass = screens and ReactRoblox.createPortal(
			glass(3, {
				List = e(ModuleList, {
					ids = Modules.parse(status and status.modules),
					most = if threat then Modules.most(threat) else nil,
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
			}, { Map = e(Minimap, {}) })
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
		SystemLog = e(FramePanels.Log, { clock = clock, scale = scale, down = down, out = out }),
		Integrity = status and e("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, side, 1, -bottom),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Panel = e(FramePanels.Integrity, { critical = critical }),
		}),
		Dash = status and e("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -EDGE),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Charges = e(FramePanels.Dash),
		}),
		-- Over the dash charges. With touch the buttons themselves show it.
		Abilities = status and input ~= Enum.PreferredInput.Touch and e("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -EDGE - ABILITY_LIFT),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Boxes = e(FramePanels.Abilities),
		}),
		Lock = if status then e(FramePanels.Lock, { clock = clock, scale = scale, point = lockPoint }) else nil,
		Armament = status and e("Frame", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -side, 1, -bottom),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Panel = e(FramePanels.Armament, { scale = scale }),
		}),
		Mission = if missionPanel and screens == nil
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
				and threat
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
					match = inMatch,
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
				Panel = e(
					BaseHud,
					{ bay = wallet.bay, credits = wallet.credits, isotopes = wallet.isotopes, xp = wallet.xp }
				),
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
			then e(FramePanels.Touch, {
				scale = scale,
				bindButton = props.bindButton,
				onStick = props.onStick,
				onLook = props.onLook,
			})
			else nil,
	})
end

return Hud
