--!strict
-- The choice of a mission Module (docs/pve-pvp.md, "Módulos de misión"), on the left of the cockpit's
-- HUD: three lines that never stop the fight, each with its key, and the time left as a bar that
-- empties. With touch each line is its own button.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local ModuleData = require(ReplicatedStorage.Shared.Data.Modules)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color, space = Tokens.color, Tokens.space

export type Props = {
	clock: any, -- binding of os.clock()
	options: { string }, -- ids in Data/Modules
	endsAt: number, -- os.clock()
	input: Enum.PreferredInput,
	onChoose: (index: number) -> (),
}

local WIDTH = 320
local ROW = 60 -- a touch target
local PAD_KEYS = { "◀", "▲", "▶" } -- the D-pad

local function label(order: number, text: string, tone: Color3, font: Font, size: number)
	return e("TextLabel", {
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = tone,
		TextStrokeColor3 = color.acero900,
		TextStrokeTransparency = 0.4,
		Text = text,
	})
end

local function ModuleOffer(props: Props)
	local rows: { [string]: any } = {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, space.s4) }),
		Title = label(
			0,
			"MÓDULO DE MISIÓN · ELIGE UNO",
			color.luzCabina,
			Tokens.font.etiqueta,
			Tokens.text.tEtiqueta
		),
		Time = e("Frame", {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(WIDTH, space.s4),
			BackgroundColor3 = color.hudVacio,
			BorderSizePixel = 0,
		}, {
			Left = e("Frame", {
				BackgroundColor3 = color.luzCabina,
				BorderSizePixel = 0,
				Size = props.clock:map(function(now: number)
					return UDim2.fromScale(math.clamp((props.endsAt - now) / ModuleData.TIME, 0, 1), 1)
				end),
			}),
		}),
	}
	for index, id in props.options do
		local module = ModuleData.LIST[id]
		local key = if props.input == Enum.PreferredInput.Touch
			then nil
			elseif props.input == Enum.PreferredInput.Gamepad then PAD_KEYS[index]
			else tostring(index)
		rows["Option" .. index] = e("TextButton", {
			LayoutOrder = index + 1,
			Size = UDim2.fromOffset(WIDTH, ROW),
			AutoButtonColor = false,
			BackgroundColor3 = color.acero900,
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			Text = "",
			Selectable = false, -- the D-pad chooses by itself
			[React.Event.Activated] = function()
				props.onChoose(index)
			end,
		}, {
			Stroke = e("UIStroke", {
				Color = color.luzCabinaTenue,
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			Key = if key
				then e("TextLabel", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, space.s12, 0.5, 0),
					Size = UDim2.fromOffset(space.s24, space.s24),
					BackgroundTransparency = 1,
					FontFace = Tokens.font.mono,
					TextSize = Tokens.text.tNumero,
					TextColor3 = color.luzCabina,
					Text = key,
				})
				else nil,
			Text = e("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, if key then space.s48 else space.s16, 0.5, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
			}, {
				Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
				Name = label(1, Format.upper(module.name), color.luzCabina, Tokens.font.titulo, Tokens.text.tCuerpo),
				Effect = label(2, module.effect, color.hudDanoReciente, Tokens.font.cuerpo, Tokens.text.tCuerpo),
			}),
		})
	end
	return e("Frame", { AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 1 }, rows)
end

return ModuleOffer
