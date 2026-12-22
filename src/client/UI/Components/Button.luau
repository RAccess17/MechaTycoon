--!strict
-- A menu button (docs/ui-ux.md, "Catálogo inicial"). `primary` is the screen's one accent. With
-- `hold`, it acts after being pressed that many seconds: used instead of a confirmation window. A
-- bar along its bottom, there from the start, says so: it fills meanwhile and drains if let go. Works with the mouse, touch and a gamepad's A when selected.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement

export type Props = {
	theme: Themes.Name,
	text: string,
	onAction: () -> (),
	primary: boolean?,
	chosen: boolean?, -- the one in use among its neighbors: outlined in the accent
	icon: boolean?, -- `text` is one symbol, drawn bigger
	disabled: boolean?,
	hold: number?, -- seconds
	order: number?,
	size: UDim2?,
	focus: boolean?, -- takes the gamepad's selection when it appears
	children: any?,
}

local HEIGHT = Tokens.space.s48 + Tokens.space.s12 -- 60: over 48 real pixels
local HOLD_BAR = Tokens.space.s8

local function pressed(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.ButtonA
end

local function Button(props: Props)
	local progress, setProgress = React.useBinding(0)
	local held = React.useRef(nil :: RBXScriptConnection?)
	local pressing = React.useRef(false)
	local button = React.useRef(nil :: TextButton?)

	local function stop()
		if held.current then
			held.current:Disconnect()
			held.current = nil
		end
		pressing.current = false
		setProgress(0)
	end
	-- Let go too soon: the bar drains, so a short click still shows that it takes holding.
	local function release()
		if not pressing.current then
			return
		end
		pressing.current = false
		if held.current then
			held.current:Disconnect()
		end
		held.current = RunService.RenderStepped:Connect(function(dt: number)
			local left = progress:getValue() - dt / Tokens.motion.mBase
			if left <= 0 then
				stop()
			else
				setProgress(left)
			end
		end)
	end
	React.useEffect(function()
		if props.focus and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = button.current
		end
		return stop
	end, {})
	React.useEffect(function()
		if props.disabled then
			stop()
		end
	end, { props.disabled })

	local hold = props.hold
	local children: { [string]: any } = { Content = props.children }
	if hold then
		children.Hold = e("Frame", {
			[React.Tag] = "HoldTrack",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, HOLD_BAR),
		}, {
			Fill = e("Frame", {
				[React.Tag] = "Meter",
				Size = progress:map(function(value: number)
					return UDim2.fromScale(value, 1)
				end),
			}),
		})
	end
	local tags = "Button"
	if props.disabled then
		tags ..= " Disabled"
	elseif props.primary then
		tags ..= " Primary"
	end
	if props.chosen then
		tags ..= " Chosen"
	end
	if props.icon then
		tags ..= " Icon"
	end
	return e("TextButton", {
		[React.Tag] = tags,
		ref = button,
		LayoutOrder = props.order,
		Size = props.size or UDim2.new(1, 0, 0, HEIGHT),
		Text = props.text,
		SelectionImageObject = Themes.selection(props.theme),
		Active = not props.disabled,
		Selectable = not props.disabled,
		[React.Event.Activated] = if hold or props.disabled then nil else props.onAction,
		[React.Event.InputBegan] = if hold and not props.disabled
			then function(_: TextButton, input: InputObject)
				if not pressed(input) or pressing.current then
					return
				end
				stop()
				pressing.current = true
				local began = os.clock()
				held.current = RunService.RenderStepped:Connect(function()
					local share = (os.clock() - began) / hold
					setProgress(math.min(share, 1))
					if share >= 1 then
						stop()
						props.onAction()
					end
				end)
			end
			else nil,
		[React.Event.InputEnded] = if hold
			then function(_: TextButton, input: InputObject)
				if pressed(input) or input.UserInputType == Enum.UserInputType.MouseMovement then
					release()
				end
			end
			else nil,
	}, children)
end

return Button
