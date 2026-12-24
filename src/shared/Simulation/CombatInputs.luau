--!strict
-- The combat InputContext (docs/combate-controles.md, "Controles en PC, mando y táctil").
-- The server clones one under each Player so the engine knows who owns it; the
-- simulation reads it on both sides with InputAction:GetState().
-- Touch and the gamepad run toggle are wired on the client (Controllers/InputController): the
-- touch buttons add InputBindings with UIButton, and the touch stick and the L3 toggle drive
-- Scriptable bindings with Fire(). The action state replicates like any other input.

local CombatInputs = {}

CombatInputs.CONTEXT_NAME = "Combat"
-- Above the default PlayerScripts contexts, and sinking their keys (WASD, Space), so the
-- default character controls never see them.
CombatInputs.PRIORITY = 2000

type Binding = {
	keyCode: Enum.KeyCode?,
	up: Enum.KeyCode?,
	down: Enum.KeyCode?,
	left: Enum.KeyCode?,
	right: Enum.KeyCode?,
}

type ActionSpec = {
	name: string,
	type: Enum.InputActionType,
	bindings: { Binding },
}

local BOOL = Enum.InputActionType.Bool
local DIRECTION_2D = Enum.InputActionType.Direction2D
local Key = Enum.KeyCode

local ACTIONS: { ActionSpec } = {
	{
		name = "Move",
		type = DIRECTION_2D,
		bindings = { { up = Key.W, down = Key.S, left = Key.A, right = Key.D }, { keyCode = Key.Thumbstick1 } },
	},
	-- Camera input is read by the camera on the client only; the simulation reads the
	-- camera itself through Player:GetCameraState(). The mouse is read by the camera with
	-- UserInputService:GetMouseDelta() (see CameraController).
	{ name = "LookStick", type = DIRECTION_2D, bindings = { { keyCode = Key.Thumbstick2 } } },
	-- L3 toggles instead of holding: InputController drives a Scriptable binding from it.
	{ name = "Run", type = BOOL, bindings = { { keyCode = Key.LeftShift } } },
	{ name = "Fire", type = BOOL, bindings = { { keyCode = Key.MouseLeftButton }, { keyCode = Key.ButtonR2 } } },
	-- PC keys decided by RAccess17 on 2026-12-14: right click zooms, the Tactical moves to Q and
	-- the Shoulder to F (docs/combate-controles.md, "Esquema de controles").
	{ name = "Tactical", type = BOOL, bindings = { { keyCode = Key.Q }, { keyCode = Key.ButtonL2 } } },
	{ name = "Shoulder", type = BOOL, bindings = { { keyCode = Key.F }, { keyCode = Key.ButtonL1 } } },
	-- C is free under the left index finger, V waits for the Core; B is the pad's free face button.
	{ name = "Melee", type = BOOL, bindings = { { keyCode = Key.C }, { keyCode = Key.ButtonB } } },
	{ name = "Dash", type = BOOL, bindings = { { keyCode = Key.E }, { keyCode = Key.ButtonR1 } } },
	{ name = "Jump", type = BOOL, bindings = { { keyCode = Key.Space }, { keyCode = Key.ButtonA } } },
	{ name = "Zoom", type = BOOL, bindings = { { keyCode = Key.MouseRightButton }, { keyCode = Key.ButtonR3 } } },
	{ name = "Reload", type = BOOL, bindings = { { keyCode = Key.R }, { keyCode = Key.ButtonX } } },
}

local function makeBinding(spec: Binding): InputBinding
	local binding = Instance.new("InputBinding")
	if spec.keyCode then
		binding.KeyCode = spec.keyCode
		binding.Name = spec.keyCode.Name
	else
		binding.Name = "Keys"
		binding.Up = spec.up :: Enum.KeyCode
		binding.Down = spec.down :: Enum.KeyCode
		binding.Left = spec.left :: Enum.KeyCode
		binding.Right = spec.right :: Enum.KeyCode
	end
	return binding
end

-- Every key and button the combat context binds, so the menu context can sink them all.
function CombatInputs.keyCodes(): { Enum.KeyCode }
	local keys = {}
	for _, spec in ACTIONS do
		for _, binding in spec.bindings do
			for _, key in { binding.keyCode, binding.up, binding.down, binding.left, binding.right } do
				if key and not table.find(keys, key) then
					table.insert(keys, key)
				end
			end
		end
	end
	return keys
end

-- Builds a new, unparented combat context.
function CombatInputs.create(): InputContext
	local context = Instance.new("InputContext")
	context.Name = CombatInputs.CONTEXT_NAME
	context.Priority = CombatInputs.PRIORITY
	context.Sink = true
	for _, spec in ACTIONS do
		local action = Instance.new("InputAction")
		action.Name = spec.name
		action.Type = spec.type
		for _, bindingSpec in spec.bindings do
			makeBinding(bindingSpec).Parent = action
		end
		action.Parent = context
	end
	return context
end

-- A bot's hands (Shared/Pilots): what it holds down and where it pushes and looks, written by its
-- brain and read by the simulation exactly as a player's actions and camera are.
export type Virtual = {
	down: { [string]: boolean }, -- by action name
	move: Vector2, -- relative to where it looks, Y ahead
	look: CFrame,
}

-- Reads a Bool action; false if the action is missing.
function CombatInputs.isDown(source: Instance | Virtual, name: string): boolean
	if type(source) == "table" then
		return source.down[name] == true
	end
	local action = source:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		return action:GetState() == true
	end
	return false
end

-- Reads a Direction2D action; zero if the action is missing.
function CombatInputs.direction(source: Instance | Virtual, name: string): Vector2
	if type(source) == "table" then
		return if name == "Move" then source.move else Vector2.zero
	end
	local action = source:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		local state = action:GetState()
		if typeof(state) == "Vector2" then
			return state
		end
	end
	return Vector2.zero
end

return CombatInputs
