--!strict
-- Cockpit HUD root (docs/ui-ux.md, "HUD de cabina"). Phase 0 holds only the reticle with its hit
-- marker, the damage direction and, while the player uses touch, the touch controls; the rest of the mock-up (docs/mockups/hud-cabina.html) comes
-- in Phase 1. Laid out in Offset at the 1920 x 1080 reference inside one root UIScale.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatFeedback = require(script.Parent.State.CombatFeedback)
local DamageDirection = require(script.Parent.Components.DamageDirection)
local React = require(ReplicatedStorage.Packages.React)
local Reticle = require(script.Parent.Components.Reticle)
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
}

local e = React.createElement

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
	local viewport = useViewport()
	local scale = viewport.Y / Tokens.REFERENCE_HEIGHT
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(viewport.X / scale, Tokens.REFERENCE_HEIGHT),
		BackgroundTransparency = 1,
	}, {
		Scale = e("UIScale", { Scale = scale }),
		DamageDirection = e(DamageDirection, { clock = clock, marks = marks, forward = cameraForward }),
		Reticle = e(Reticle, { clock = clock, hit = hit }),
		Touch = if input == Enum.PreferredInput.Touch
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
