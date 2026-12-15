--!strict
-- The combat InputContext (docs/combate-controles.md, "Controles en PC, mando y táctil").
-- The server clones one under each Player so the engine knows who owns it; the
-- simulation reads it on both sides with InputAction:GetState().
-- Touch bindings need on-screen buttons and arrive with the HUD (Phase 1). The gamepad
-- run toggle on L3 is a hold for now.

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
	{ name = "Run", type = BOOL, bindings = { { keyCode = Key.LeftShift }, { keyCode = Key.ButtonL3 } } },
	{ name = "Fire", type = BOOL, bindings = { { keyCode = Key.MouseLeftButton }, { keyCode = Key.ButtonR2 } } },
	-- PC keys decided by RAccess17 on 2026-12-14: right click zooms, the Tactical moves to Q and
	-- the Shoulder to F (docs/combate-controles.md, "Esquema de controles").
	{ name = "Tactical", type = BOOL, bindings = { { keyCode = Key.Q }, { keyCode = Key.ButtonL2 } } },
	{ name = "Shoulder", type = BOOL, bindings = { { keyCode = Key.F }, { keyCode = Key.ButtonL1 } } },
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

-- Reads a Bool action; false if the action is missing.
function CombatInputs.isDown(context: Instance, name: string): boolean
	local action = context:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		return action:GetState() == true
	end
	return false
end

-- Reads a Direction2D action; zero if the action is missing.
function CombatInputs.direction(context: Instance, name: string): Vector2
	local action = context:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		local state = action:GetState()
		if typeof(state) == "Vector2" then
			return state
		end
	end
	return Vector2.zero
end

return CombatInputs
