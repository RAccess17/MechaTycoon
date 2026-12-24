--!strict
-- Client side of the input contexts (docs/combate-controles.md, "Controles en PC, mando y
-- táctil" and "Contextos"):
--
-- - Touch: the on-screen buttons (UI/Components/TouchControls) are bound to their combat actions
--   with InputBindings whose UIButton is the button; the touch stick drives Move and, past
--   InputTuning.RUN_THRESHOLD, Run, through Scriptable bindings and Fire().
-- - Gamepad: L3 toggles the run (a client action, CombatClient) and letting the stick go cuts it.
-- - Menu: a context above combat that sinks every combat key while a menu is open (Phase 1
--   screens call setMenuOpen). Base: the on-foot context, on only out of the Frame (Phase 1).
--
-- The bindings added here exist only on this client, under the server's combat context; the
-- engine still replicates the actions' state, which is all the simulation reads.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatInputs = require(ReplicatedStorage.Shared.Simulation.CombatInputs)
local FrameBudget = require(script.Parent.Parent.FrameBudget)
local InputTuning = require(ReplicatedStorage.Shared.Data.InputTuning)

local InputController = {}

local player = Players.LocalPlayer
local Key = Enum.KeyCode

-- The combat context's actions the touch buttons drive.
InputController.TOUCH_ACTIONS = table.freeze({ "Fire", "Dash", "Jump", "Tactical", "Shoulder", "Melee", "Zoom" })

local combat: InputContext? = nil
local touchStick: InputBinding? = nil -- Move
local touchRun: InputBinding? = nil -- Run, from the stick's edge
local padRun: InputBinding? = nil -- Run, from the L3 toggle
local buttons: { [string]: GuiButton } = {}
local buttonBindings: { [string]: InputBinding } = {}

local clientContext: InputContext? = nil
local menuContext: InputContext? = nil
local baseContext: InputContext? = nil
local padRunning = false
local menuTurn: InputAction? = nil
local menuActions = Instance.new("BindableEvent")
local panelKey = Instance.new("BindableEvent")
-- Fires when the key of the zone's panel is let go, in a Frame (MenuController).
InputController.PanelKey = panelKey.Event
local globalKey = Instance.new("BindableEvent")
-- Fires when the global menu's key is let go (MenuController).
InputController.GlobalKey = globalKey.Event
local moduleKey = Instance.new("BindableEvent")
-- Fires (1 | 2 | 3) when the key of a mission Module goes down, in a Frame (ModuleController).
InputController.ModuleKey = moduleKey.Event

-- Fires ("Back" | "Confirm" | "Previous" | "Next") while a menu is open.
InputController.MenuAction = menuActions.Event

local function scriptable(action: Instance, name: string): InputBinding
	local binding = Instance.new("InputBinding")
	binding.Name = name
	binding.Type = Enum.InputBindingType.Scriptable
	binding.Parent = action
	return binding
end

local function action(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local new = Instance.new("InputAction")
	new.Name = name
	new.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = new
	end
	new.Parent = context
	return new
end

local function context(name: string, priority: number, sink: boolean, enabled: boolean): InputContext
	local new = Instance.new("InputContext")
	new.Name = name
	new.Priority = priority
	new.Sink = sink
	new.Enabled = enabled
	new.Parent = player
	return new
end

local function bindButton(name: string)
	local old = buttonBindings[name]
	if old then
		old:Destroy()
		buttonBindings[name] = nil
	end
	local button = buttons[name]
	local target = combat and combat:FindFirstChild(name)
	if button == nil or target == nil then
		return
	end
	local binding = Instance.new("InputBinding")
	binding.Name = "Touch"
	binding.UIButton = button
	binding.Parent = target
	buttonBindings[name] = binding
end

-- The server gives the combat context once per player; wire it when it arrives.
local function attach(found: InputContext)
	combat = found
	local move = found:WaitForChild("Move")
	local run = found:WaitForChild("Run")
	touchStick = scriptable(move, "TouchStick")
	touchRun = scriptable(run, "TouchRun")
	padRun = scriptable(run, "PadToggle")
	for name in buttons do
		bindButton(name)
	end
end

-- A touch button mounted or unmounted (nil): bind it to its combat action.
function InputController.setButton(name: string, button: GuiButton?)
	buttons[name] = button
	bindButton(name)
end

-- The touch stick: `direction` up to length 1 (Y forward), zero when released.
function InputController.setStick(direction: Vector2)
	local magnitude = direction.Magnitude
	local value = if magnitude <= InputTuning.STICK_DEADZONE then Vector2.zero else direction
	if touchStick then
		touchStick:Fire(value)
	end
	if touchRun then
		touchRun:Fire(magnitude >= InputTuning.RUN_THRESHOLD)
	end
end

-- Opens or closes a menu: while open, combat sees none of its keys.
function InputController.setMenuOpen(open: boolean)
	if menuContext then
		menuContext.Enabled = open
	end
end

-- Whether a menu is open: the cockpit camera lets go of the mouse (CameraController).
function InputController.menuOpen(): boolean
	return menuContext ~= nil and menuContext.Enabled
end

-- How far the right stick is pushed sideways while a menu is open, -1 to 1.
function InputController.menuTurn(): number
	local value = menuTurn and menuTurn:GetState()
	return if typeof(value) == "Vector2" and value.Magnitude > InputTuning.STICK_DEADZONE then value.X else 0
end

-- Out of the Frame, on foot in the base (FrameController; Roblox's own touch controls are on).
function InputController.setOnFoot(onFoot: boolean)
	if baseContext then
		baseContext.Enabled = onFoot
	end
	if clientContext then
		clientContext.Enabled = not onFoot
	end
end

local function setPadRun(running: boolean)
	if running == padRunning then
		return
	end
	padRunning = running
	if padRun then
		padRun:Fire(running)
	end
end

local function update()
	local current = combat
	if not padRunning or current == nil then
		return
	end
	-- The toggle holds while the stick is pushed; letting it go cuts the run.
	if CombatInputs.direction(current, "Move").Magnitude < InputTuning.RUN_TOGGLE_RELEASE then
		setPadRun(false)
	end
end

function InputController.Init()
	clientContext = context("CombatClient", InputTuning.CLIENT_COMBAT_PRIORITY, false, true)
	local toggle = action(clientContext :: InputContext, "RunToggle", { Key.ButtonL3 })
	toggle.Pressed:Connect(function()
		setPadRun(not padRunning)
	end)
	action(clientContext :: InputContext, "ZonePanel", { Key.G, Key.DPadDown }).Released:Connect(function()
		panelKey:Fire()
	end)
	-- Choosing a mission Module: the number keys, or the D-pad's left, up and right.
	for index, keys in { { Key.One, Key.DPadLeft }, { Key.Two, Key.DPadUp }, { Key.Three, Key.DPadRight } } do
		action(clientContext :: InputContext, "Module" .. index, keys).Pressed:Connect(function()
			moduleKey:Fire(index)
		end)
	end

	menuContext = context("Menu", InputTuning.MENU_PRIORITY, true, false)
	local menuKeys: { [string]: { Enum.KeyCode } } = {
		Back = { Key.ButtonB, Key.Backspace },
		Confirm = { Key.Return, Key.ButtonY },
		Previous = { Key.ButtonL1 },
		Next = { Key.ButtonR1 },
	}
	for name, keys in menuKeys do
		-- On release: acting on the press closes the menu, and so its context, before the key comes
		-- up. The action then stayed pressed and closed the next menu as it opened.
		action(menuContext :: InputContext, name, keys).Released:Connect(function()
			menuActions:Fire(name)
		end)
	end
	-- The right stick, for a screen that turns something (the Hangar's Frame).
	local turn = Instance.new("InputAction")
	turn.Name = "Turn"
	turn.Type = Enum.InputActionType.Direction2D
	local stick = Instance.new("InputBinding")
	stick.Name = "Stick"
	stick.KeyCode = Key.Thumbstick2
	stick.Parent = turn
	turn.Parent = menuContext
	menuTurn = turn
	-- One action holding every combat key: with Sink on, none of them reaches combat.
	action(menuContext :: InputContext, "BlockCombat", CombatInputs.keyCodes())

	baseContext = context("Base", InputTuning.BASE_PRIORITY, false, false)
	-- Tab opens the global menu, on foot and in the cockpit (docs/combate-controles.md, "Contextos").
	for _, where in { baseContext, clientContext } do
		action(where :: InputContext, "GlobalMenu", { Key.Tab, Key.ButtonSelect }).Released:Connect(function()
			globalKey:Fire()
		end)
	end
end

function InputController.Start()
	local found = player:FindFirstChild(CombatInputs.CONTEXT_NAME)
	if found and found:IsA("InputContext") then
		task.spawn(attach, found)
	else
		player.ChildAdded:Connect(function(child)
			if combat == nil and child.Name == CombatInputs.CONTEXT_NAME and child:IsA("InputContext") then
				attach(child)
			end
		end)
	end
	RunService.Heartbeat:Connect(FrameBudget.wrap("Input", update))
end

return InputController
