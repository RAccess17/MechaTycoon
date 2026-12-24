--!strict
-- Touch combat controls (docs/ui-ux.md, "Táctil"; docs/combate-controles.md, "Controles en PC,
-- mando y táctil"). Shown only while PreferredInput is Touch.
--
-- - Left: a floating stick that starts where the thumb lands. Past InputTuning.RUN_THRESHOLD of
--   its travel the Frame runs, and the ring at that edge lights up.
-- - Right: an arc of five buttons around the largest, Arma (dash, salto, Táctico, Hombro), and a
--   small zoom toggle above. Reload is automatic.
-- - Dragging a free finger, or the fire button, turns the camera.
--
-- The component only draws and reports: each button goes to `bindButton` (InputController binds
-- it to its combat action), the stick to `onStick` and finger travel to `onLook`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local InputTuning = require(ReplicatedStorage.Shared.Data.InputTuning)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color = Tokens.color

export type Props = {
	scale: number, -- the HUD's UIScale: real pixels per HUD pixel
	bindButton: (action: string, button: GuiButton?) -> (),
	onStick: (direction: Vector2) -> (),
	onLook: (delta: Vector2) -> (),
	-- How ready each ability is, by action: 0 just used to 1. Its button fills from the bottom, in place
	-- of the ability boxes the thumbs would hide (docs/ui-ux.md, "Táctil").
	ready: { [string]: number }?,
	-- Story only: draw the stick pushed this far (up to 1) and these buttons pressed.
	preview: { stick: Vector2?, pressed: { [string]: boolean }? }?,
}

type ButtonSpec = { action: string, label: string, x: number, y: number, size: number }

-- From the bottom-right corner, at the 1920 x 1080 reference. The arc sits around the fire button
-- at ARC_RADIUS, from above it (Hombro) to below-left (salto), where the thumb rests; 40° apart,
-- so neighboring squares never touch, even corner to corner.
local FIRE_X, FIRE_Y = -224, -260
local ARC_RADIUS = 204
local FIRE_SIZE = 152
local ARC_SIZE = 96
local ZOOM_SIZE = 72

local function onArc(degrees: number): (number, number)
	local a = math.rad(degrees)
	return FIRE_X + ARC_RADIUS * math.cos(a), FIRE_Y - ARC_RADIUS * math.sin(a)
end

local BUTTONS: { ButtonSpec } = (function()
	local list: { ButtonSpec } = { { action = "Fire", label = "ARMA", x = FIRE_X, y = FIRE_Y, size = FIRE_SIZE } }
	for _, spec in
		{
			{ action = "Shoulder", label = "HOMBRO", angle = 95 },
			{ action = "Tactical", label = "TÁCTICO", angle = 135 },
			{ action = "Dash", label = "DASH", angle = 175 },
			{ action = "Jump", label = "SALTO", angle = 215 },
		}
	do
		local x, y = onArc(spec.angle)
		table.insert(list, { action = spec.action, label = spec.label, x = x, y = y, size = ARC_SIZE })
	end
	table.insert(list, { action = "Zoom", label = "ZOOM", x = -80, y = -456, size = ZOOM_SIZE })
	-- Between the zoom and the trigger, where the thumb slides up.
	table.insert(list, { action = "Melee", label = "GOLPE", x = -80, y = -368, size = ZOOM_SIZE })
	return list
end)()

-- The stick rests here (from the bottom-left corner) and starts wherever the thumb lands inside
-- the left STICK_AREA of the screen.
local STICK_REST_X, STICK_REST_Y = 264, -264
local STICK_AREA_WIDTH = 0.4 -- of the screen width
local STICK_AREA_HEIGHT = 0.75 -- of the screen height, from the bottom
local KNOB_SIZE = 88
local STICK_TRAVEL = InputTuning.STICK_RADIUS

-- The layout keeps one real size on every screen: scaled by one factor so its smallest button is
-- exactly InputTuning.MIN_TOUCH_TARGET real pixels (points, about the same physical size on any
-- device). A small phone grows it; a tablet shrinks it to the phone's size, near the corners
-- under the thumbs, instead of spreading it with the screen (RAccess17's tablet test,
-- 2026-12-21: "tamaño físico fijo").
local SMALLEST = ZOOM_SIZE

-- `line` is one real pixel in HUD pixels, so borders never thin out under a small UIScale.
local function stroke(c: Color3, line: number)
	return e("UIStroke", { Color = c, Thickness = line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function label(text: string, c: Color3, size: number)
	return e("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = c,
		FontFace = Tokens.font.etiqueta,
		TextSize = size,
	})
end

local function TouchButton(
	props: {
		spec: ButtonSpec,
		grow: number,
		textSize: number,
		line: number,
		forced: boolean?,
		ready: number?, -- nil for a button that does not recharge
		bindButton: (string, GuiButton?) -> (),
		onPress: ((InputObject) -> ())?,
	}
)
	local pressed, setPressed = React.useState(false)
	local ref = React.useRef(nil :: GuiButton?)
	local spec = props.spec
	React.useEffect(function()
		props.bindButton(spec.action, ref.current)
		return function()
			props.bindButton(spec.action, nil)
		end
	end, {})
	local lit = pressed or props.forced == true
	local ready = props.ready
	local waiting = ready ~= nil and ready < 1
	return e("TextButton", {
		ref = ref,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, spec.x * props.grow, 1, spec.y * props.grow),
		Size = UDim2.fromOffset(spec.size * props.grow, spec.size * props.grow),
		BackgroundColor3 = if lit then color.luzCabinaTenue else color.acero900,
		BackgroundTransparency = Tokens.HUD_CONTROL_TRANSPARENCY,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 3,
		[React.Event.InputBegan] = function(_, input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				setPressed(true)
				if props.onPress then
					props.onPress(input)
				end
			end
		end,
		[React.Event.InputEnded] = function(_, input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				setPressed(false)
			end
		end,
	}, {
		Stroke = stroke(
			if lit or (ready and not waiting)
				then color.luzCabina
				else if waiting then color.acero500 else color.luzCabinaTenue,
			props.line
		),
		Ready = if ready
			then e("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, math.clamp(ready, 0, 1)),
				BackgroundColor3 = color.luzCabina,
				BackgroundTransparency = Tokens.HUD_FILL_TRANSPARENCY,
				BorderSizePixel = 0,
			})
			else nil,
		Label = label(spec.label, if waiting then color.hudContorno else color.luzCabina, props.textSize),
	})
end

type Tracked = { kind: "stick" | "look", last: Vector3 }

local function TouchControls(props: Props)
	local scale = math.max(props.scale, 1e-3)
	local grow = InputTuning.MIN_TOUCH_TARGET / (SMALLEST * scale)
	local travel = STICK_TRAVEL * grow
	local line = math.max(1, 1 / scale)
	local preview = props.preview
	-- Where the stick is centered (HUD pixels from the bottom-left) and how far it is pushed.
	local center, setCenter = React.useState(nil :: Vector2?)
	local push, setPush = React.useBinding(if preview and preview.stick then preview.stick else Vector2.zero)
	local tracked = React.useRef({} :: { [InputObject]: Tracked })
	local stickInput = React.useRef(nil :: InputObject?)
	local stickOrigin = React.useRef(Vector3.zero)
	local area = React.useRef(nil :: Frame?)

	local function releaseStick()
		stickInput.current = nil
		setCenter(nil)
		setPush(Vector2.zero)
		props.onStick(Vector2.zero)
	end

	React.useEffect(function()
		local moved = UserInputService.TouchMoved:Connect(function(input: InputObject)
			local entry = tracked.current[input]
			if entry == nil then
				return
			end
			if entry.kind == "stick" then
				local offset = (input.Position - stickOrigin.current) / scale
				local direction = Vector2.new(offset.X, -offset.Y) / travel
				if direction.Magnitude > 1 then
					direction = direction.Unit
				end
				setPush(direction)
				props.onStick(direction)
			else
				local delta = (input.Position - entry.last) / scale
				props.onLook(Vector2.new(delta.X, delta.Y))
			end
			entry.last = input.Position
		end)
		local ended = UserInputService.TouchEnded:Connect(function(input: InputObject)
			local entry = tracked.current[input]
			tracked.current[input] = nil
			if entry and entry.kind == "stick" and stickInput.current == input then
				releaseStick()
			end
		end)
		return function()
			moved:Disconnect()
			ended:Disconnect()
			props.onStick(Vector2.zero)
		end
	end, { scale })

	local function track(input: InputObject, kind: "stick" | "look")
		tracked.current[input] = { kind = kind, last = input.Position }
	end

	local function beginStick(_, input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch or stickInput.current then
			return
		end
		local frame = area.current
		if frame == nil then
			return
		end
		stickInput.current = input
		stickOrigin.current = input.Position
		track(input, "stick")
		-- From the bottom-left corner of the HUD, in HUD pixels.
		local local_ = (Vector2.new(input.Position.X, input.Position.Y) - frame.AbsolutePosition) / scale
		local height = frame.AbsoluteSize.Y / scale
		setCenter(Vector2.new(local_.X, local_.Y - height))
	end

	local function beginLook(_, input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			track(input, "look")
		end
	end

	local children: { [string]: any } = {}

	-- The free area behind everything turns the camera.
	children.LookArea = e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 1,
		[React.Event.InputBegan] = beginLook,
	})

	local at = center or Vector2.new(STICK_REST_X, STICK_REST_Y) * grow
	local running = push:map(function(value: Vector2)
		return value.Magnitude >= InputTuning.RUN_THRESHOLD
	end)
	local ringSize = 2 * travel * InputTuning.RUN_THRESHOLD
	children.StickArea = e("Frame", {
		ref = area,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(STICK_AREA_WIDTH, STICK_AREA_HEIGHT),
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 2,
		[React.Event.InputBegan] = beginStick,
	}, {
		Base = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, at.X, 1, at.Y),
			Size = UDim2.fromOffset(2 * travel, 2 * travel),
			BackgroundColor3 = color.acero900,
			BackgroundTransparency = Tokens.HUD_CONTROL_TRANSPARENCY,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			Stroke = stroke(color.luzCabinaTenue, line),
			-- The run edge: past this square's reach the Frame runs.
			RunRing = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(ringSize, ringSize),
				BackgroundTransparency = 1,
				ZIndex = 2,
			}, {
				Stroke = e("UIStroke", {
					Color = running:map(function(on: boolean)
						return if on then color.luzCabina else color.luzCabinaTenue
					end),
					Thickness = running:map(function(on: boolean)
						return if on then 3 * line else line
					end),
				}),
			}),
			Knob = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = push:map(function(value: Vector2)
					return UDim2.new(0.5, value.X * travel, 0.5, -value.Y * travel)
				end),
				Size = UDim2.fromOffset(KNOB_SIZE * grow, KNOB_SIZE * grow),
				BackgroundColor3 = color.luzCabinaTenue,
				BackgroundTransparency = Tokens.HUD_CONTROL_TRANSPARENCY,
				BorderSizePixel = 0,
				ZIndex = 3,
			}, { Stroke = stroke(color.luzCabina, line) }),
		}),
	})

	local textSize = math.max(Tokens.text.tEtiqueta * grow, Tokens.MIN_TEXT_REAL / scale)
	local pressed = preview and preview.pressed or {}
	for _, spec in BUTTONS do
		children[spec.action] = e(TouchButton, {
			spec = spec,
			grow = grow,
			textSize = textSize,
			line = line,
			forced = pressed[spec.action],
			ready = props.ready and props.ready[spec.action],
			bindButton = props.bindButton,
			-- Holding and dragging the fire button aims.
			onPress = if spec.action == "Fire"
				then function(input: InputObject)
					track(input, "look")
				end
				else nil,
		})
	end

	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

return TouchControls
