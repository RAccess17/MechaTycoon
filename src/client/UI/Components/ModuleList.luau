--!strict
-- The mission Modules this pilot carries (docs/pve-pvp.md, "Módulos de misión"), on the cockpit's third
-- monitor while there is no streak to show (Phase 2, PvP). Repeated ones share a line.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local ModuleData = require(ReplicatedStorage.Shared.Data.Modules)
local React = require(ReplicatedStorage.Packages.React)
local Tokens = require(script.Parent.Parent.Styles.Tokens)

local e = React.createElement
local color, space = Tokens.color, Tokens.space

export type Props = {
	ids: { string }, -- in Data/Modules, in the order they came
	most: number?, -- how many this mission offers; nil outside one
}

local ROWS = 5 -- in each column
local ROW = 24
local TOP = 40

local function label(text: string, font: Font, size: number, tone: Color3, position: UDim2, width: UDim)
	return e("TextLabel", {
		Position = position,
		Size = UDim2.new(width.Scale, width.Offset, 0, ROW),
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = tone,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = text,
	})
end

local function ModuleList(props: Props)
	local count: { [string]: number } = {}
	local order: { string } = {}
	for _, id in props.ids do
		if count[id] == nil then
			table.insert(order, id)
		end
		count[id] = (count[id] or 0) + 1
	end
	local columns = if #order > ROWS then 2 else 1
	local size = if columns == 1 then Tokens.text.tCuerpo else Tokens.text.etiquetaHud
	local children: { [string]: any } = {
		Title = label(
			if props.most then `MÓDULOS {#props.ids}/{props.most}` else "SIN MISIÓN",
			Tokens.font.titulo,
			Tokens.text.tNumero,
			color.luzCabina,
			UDim2.fromOffset(space.s12, space.s8),
			UDim.new(1, -space.s24)
		),
	}
	for index, id in order do
		local module = ModuleData.LIST[id]
		local column, row = math.floor((index - 1) / ROWS), (index - 1) % ROWS
		local times = if count[id] > 1 then ` ×{count[id]}` else ""
		children[id] = label(
			Format.upper(module.name) .. times,
			Tokens.font.etiqueta,
			size,
			color.cristalTexto,
			UDim2.new(column / columns, if column == 0 then space.s12 else space.s4, 0, TOP + row * ROW),
			UDim.new(1 / columns, -space.s16)
		)
	end
	return e(React.Fragment, nil, children)
end

return ModuleList
