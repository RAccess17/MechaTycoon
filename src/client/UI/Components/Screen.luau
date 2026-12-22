--!strict
-- Root of a menu screen: links its theme's StyleSheet and scales its content from the 1920 x 1080
-- reference, never under MIN_PANEL_SCALE so a phone can still read it. Children lay out in Offset
-- inside `size`, the screen in scaled pixels, which `render` receives with the height Roblox's top
-- bar covers.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local useViewport = require(script.Parent.Parent.Hooks.useViewport)

local e = React.createElement

export type Props = {
	theme: Themes.Name,
	render: (size: Vector2, top: number) -> any,
}

local function Screen(props: Props)
	local viewport = useViewport()
	local scale = math.clamp(viewport.Y / Tokens.REFERENCE_HEIGHT, Tokens.MIN_PANEL_SCALE, Tokens.MAX_PANEL_SCALE)
	local size = viewport / scale
	return e("Frame", {
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
	}, {
		Theme = e("StyleLink", { StyleSheet = Themes.sheet(props.theme) }),
		Scale = e("UIScale", { Scale = scale }),
		Content = props.render(size, GuiService.TopbarInset.Max.Y / scale),
	})
end

return Screen
