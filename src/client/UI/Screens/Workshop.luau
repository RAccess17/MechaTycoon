--!strict
-- The Workshop (docs/ui-ux.md, "Taller"), in the base's theme: a side panel with every part by
-- slot, and the chosen one's cost and what it would do to the current build. FABRICAR is held
-- instead of confirmed in a window. The server decides (WorkshopService); this shows the same rules
-- (Logic/Crafting, Logic/Build) so a button never offers what will be refused.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(ReplicatedStorage.Shared.Logic.Build)
local BuildRules = require(ReplicatedStorage.Shared.Data.BuildRules)
local Button = require(script.Parent.Parent.Components.Button)
local Crafting = require(ReplicatedStorage.Shared.Logic.Crafting)
local Economy = require(ReplicatedStorage.Shared.Data.Economy)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Locomotion = require(ReplicatedStorage.Shared.Data.Locomotion)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Movement = require(ReplicatedStorage.Shared.Logic.Movement)
local ProfileState = require(script.Parent.Parent.State.ProfileState)
local React = require(ReplicatedStorage.Packages.React)
local Screen = require(script.Parent.Parent.Components.Screen)
local Shortcut = require(script.Parent.Parent.Components.Shortcut)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)

local e = React.createElement
local space = Tokens.space

export type Props = {
	profile: ProfileState.Profile,
	pending: boolean, -- waiting for the server's answer
	onCraft: (partId: string) -> (),
	onMount: (partId: string) -> (),
	onClose: () -> (),
	chosen: string?, -- the part shown first
	input: Enum.PreferredInput?, -- stories force one
}

local WIDTH = 680
local HEIGHT = 560
local LIST_WIDTH = 264
local ROW_HEIGHT = 60 -- 48 real pixels at the smallest scale
local HOLD = 0.6 -- seconds
local THREATS = { "I", "II", "III" }

local SLOTS = {
	{ id = "Weapon", name = "ARMA" },
	{ id = "Chassis", name = "CHASIS" },
	{ id = "Legs", name = "PIERNAS" },
	{ id = "Tactical", name = "TÁCTICO" },
	{ id = "Shoulder", name = "HOMBRO" },
}

local function label(order: number?, tags: string, text: string, over: { [string]: any }?)
	local properties: { [any]: any } = {
		[React.Tag] = tags,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = text,
	}
	for key, value in over or {} do
		properties[key] = value
	end
	return e("TextLabel", properties)
end

local function statusText(status: Crafting.Status, mounted: boolean): string
	if mounted then
		return "MONTADA"
	elseif status == "Owned" then
		return "FABRICADA"
	elseif status == "Locked" then
		return "SIN PLANO"
	end
	return "PLANO LISTO"
end

-- Top speed running with these parts, or nil if they do not make a Frame.
local function runSpeed(slots: Build.Slots): number?
	local legs, chassis = MechaParts[slots.Legs], MechaParts[slots.Chassis]
	if legs == nil or chassis == nil or legs.legsType == nil or chassis.chassisClass == nil then
		return nil
	end
	local weight = Build.totals(slots, MechaParts).weight
	return Movement.stats(Locomotion.Legs[legs.legsType], Locomotion.Chassis[chassis.chassisClass], weight).runSpeed
end

-- A statistic now and with the part: the arrow says which way it goes, the color whether it is good.
local function comparison(order: number, name: string, now: number, new: number, lowerIsBetter: boolean, unit: string)
	local changed = math.abs(new - now) >= 0.05
	local function shown(value: number): string
		if value == math.floor(value) then
			return tostring(value)
		end
		return (string.gsub(string.format("%.1f", value), "%.", ",")) -- Spanish decimal comma
	end
	local text = `{shown(now)}{unit}`
	local tags = "Number"
	if changed then
		text = `{shown(now)} {if new > now then "▲" else "▼"} {shown(new)}{unit}`
		tags = if (new < now) == lowerIsBetter then "Number Good" else "Number Alarm"
	end
	return e("Frame", {
		[React.Tag] = "Clear",
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, space.s24),
	}, {
		Name = label(nil, "Tag", name, { Size = UDim2.fromScale(0.5, 1), AutomaticSize = Enum.AutomaticSize.None }),
		Value = label(nil, tags, text, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.6, 1),
			AutomaticSize = Enum.AutomaticSize.None,
			TextXAlignment = Enum.TextXAlignment.Right,
		}),
	})
end

local function padding(size: number)
	return e("UIPadding", {
		PaddingTop = UDim.new(0, size),
		PaddingBottom = UDim.new(0, size),
		PaddingLeft = UDim.new(0, size),
		PaddingRight = UDim.new(0, size),
	})
end

local function column(gap: number)
	return e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap) })
end

-- The parts of every slot, one row each.
local function list(props: Props, chosen: string, choose: (string) -> ())
	local profile = props.profile
	local rows: { [string]: any } = { Layout = column(space.s4), Padding = padding(space.s8) }
	local order = 0
	for _, slot in SLOTS do
		local ids: { string } = {}
		for partId, part in MechaParts do
			if part.slot == slot.id then
				table.insert(ids, partId)
			end
		end
		table.sort(ids)
		order += 1
		rows["Slot" .. slot.id] = label(order, "Tag", slot.name)
		for _, partId in ids do
			local part = MechaParts[partId]
			local status = Crafting.status(partId, part, profile)
			order += 1
			rows[partId] = e("TextButton", {
				[React.Tag] = if partId == chosen then "Row Chosen" else "Row",
				LayoutOrder = order,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				AutoButtonColor = false,
				BorderSizePixel = 0,
				Text = "",
				SelectionImageObject = Themes.selection("Base"),
				[React.Event.Activated] = function()
					choose(partId)
				end,
			}, {
				Padding = padding(space.s8),
				Layout = column(space.s4),
				Name = label(1, "Body", part.displayName),
				Status = label(2, "Tag", statusText(status, profile.slots[slot.id] == partId)),
			})
		end
	end
	return e("ScrollingFrame", {
		Size = UDim2.new(0, LIST_WIDTH, 1, 0),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, rows)
end

-- The one thing the chosen part offers now.
local function action(props: Props, partId: string)
	local part = MechaParts[partId]
	local profile = props.profile
	local status = Crafting.status(partId, part, profile)
	local base = { theme = "Base" :: "Base", primary = true, focus = true, onAction = function() end }
	local function button(over: { [string]: any })
		local merged: any = table.clone(base)
		for key, value in over do
			merged[key] = value
		end
		-- A new button for each state, so a hold never carries over from FABRICAR to MONTAR.
		merged.key = partId .. status
		return e(Button, merged)
	end
	if props.pending then
		return button({ text = "PROCESANDO", disabled = true })
	elseif status == "Craftable" then
		return button({
			text = `FABRICAR · {Format.thousands(Crafting.cost(part))} CRÉD.`,
			hold = HOLD,
			onAction = function()
				props.onCraft(partId)
			end,
		})
	elseif status == "Expensive" then
		return button({
			text = `FALTAN {Format.thousands(Crafting.cost(part) - profile.credits)} CRÉD.`,
			disabled = true,
		})
	elseif status == "Locked" then
		return button({ text = `PLANO EN AMENAZA {THREATS[Economy.THREAT[part.rarity]] or "I"}`, disabled = true })
	elseif profile.slots[part.slot] == partId then
		return button({ text = "MONTADA", disabled = true })
	end
	local slots = table.clone(profile.slots)
	slots[part.slot] = partId
	if Build.validate(slots, profile.parts, MechaParts) then
		return button({ text = "NO CABE EN TU BUILD", disabled = true })
	end
	return button({
		text = "MONTAR",
		onAction = function()
			props.onMount(partId)
		end,
	})
end

local function detail(props: Props, partId: string)
	local part = MechaParts[partId]
	local now = props.profile.slots
	local new = table.clone(now)
	new[part.slot] = partId
	local before, after = Build.totals(now, MechaParts), Build.totals(new, MechaParts)
	local speed = runSpeed(now) or 0
	local rows: { [string]: any } = {
		Layout = column(space.s8),
		Name = label(1, "Title", Format.upper(part.displayName)),
		Trait = label(2, "Body", part.trait),
		Rule = e("Frame", { [React.Tag] = "Line", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 1) }),
		Reactor = comparison(4, `REACTOR (MÁX. {BuildRules.REACTOR_CAPACITY})`, before.cr, after.cr, true, ""),
		Weight = comparison(5, "PESO", before.weight, after.weight, true, ""),
		Speed = comparison(6, "CARRERA", speed, runSpeed(new) or speed, false, " st/s"),
	}
	-- A weapon also compares with the one mounted now.
	local mounted, weapon = Weapons[now.Weapon], Weapons[partId]
	if mounted and weapon then
		local function blast(of: Weapons.Weapon): number
			return if of.rocket then of.rocket.radius else 0
		end
		rows.Damage = comparison(7, "DAÑO POR DISPARO", mounted.damage, weapon.damage, false, "")
		rows.Rate = comparison(8, "CADENCIA", mounted.fireRate, weapon.fireRate, false, " /s")
		rows.Magazine = comparison(9, "CARGADOR", mounted.magazine, weapon.magazine, false, "")
		rows.Blast = comparison(10, "RADIO DE EXPLOSIÓN", blast(mounted), blast(weapon), false, " st")
	end
	return e("Frame", {
		[React.Tag] = "Clear",
		Position = UDim2.fromOffset(LIST_WIDTH, 0),
		Size = UDim2.new(1, -LIST_WIDTH, 1, 0),
	}, {
		Padding = padding(space.s16),
		Info = e("ScrollingFrame", {
			Size = UDim2.new(1, 0, 1, -ROW_HEIGHT - space.s16),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, rows),
		Action = e("Frame", {
			[React.Tag] = "Clear",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		}, { Button = action(props, partId) }),
	})
end

local function Workshop(props: Props)
	local chosen, choose = React.useState(props.chosen or Economy.FIRST_BLUEPRINT)
	return e(Screen, {
		theme = "Base" :: "Base",
		render = function(size: Vector2, top: number)
			local room = size.Y - top - space.s16 * 2
			return e("Frame", {
				[React.Tag] = "Panel",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -space.s48, 0, top + space.s16),
				Size = UDim2.fromOffset(math.min(WIDTH, size.X - space.s48 * 2), math.min(HEIGHT, room)),
			}, {
				Header = e("Frame", { [React.Tag] = "Clear", Size = UDim2.new(1, 0, 0, ROW_HEIGHT) }, {
					Title = label(nil, "Title", "TLR-01 · TALLER", {
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, space.s16, 0.5, 0),
						Size = UDim2.fromScale(0.4, 0),
					}),
					Credits = label(nil, "Number", `{Format.thousands(props.profile.credits)} CRÉD.`, {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -(space.s48 * 3 + space.s24), 0.5, 0),
						Size = UDim2.fromScale(0.35, 0),
						TextXAlignment = Enum.TextXAlignment.Right,
					}),
					Close = e("Frame", {
						[React.Tag] = "Clear",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.fromScale(1, 0),
						Size = UDim2.fromOffset(space.s48 * 3, ROW_HEIGHT),
					}, {
						Button = e(Button, {
							theme = "Base" :: "Base",
							text = "×",
							icon = true,
							onAction = props.onClose,
							size = UDim2.fromScale(1, 1),
							children = e("Frame", {
								[React.Tag] = "Clear",
								AnchorPoint = Vector2.new(1, 0.5),
								Position = UDim2.new(1, -space.s4, 0.5, 0),
								AutomaticSize = Enum.AutomaticSize.XY,
							}, {
								Key = e(
									Shortcut,
									{ keyboard = "RETR.", pad = Enum.KeyCode.ButtonB, input = props.input }
								),
							}),
						}),
					}),
				}),
				Rule = e("Frame", {
					[React.Tag] = "Line",
					Position = UDim2.fromOffset(0, ROW_HEIGHT),
					Size = UDim2.new(1, 0, 0, 1),
				}),
				Body = e("Frame", {
					[React.Tag] = "Clear",
					Position = UDim2.fromOffset(0, ROW_HEIGHT + 1),
					Size = UDim2.new(1, 0, 1, -ROW_HEIGHT - 1),
				}, {
					List = list(props, chosen, choose),
					Rule = e("Frame", {
						[React.Tag] = "Line",
						Position = UDim2.fromOffset(LIST_WIDTH, 0),
						Size = UDim2.new(0, 1, 1, 0),
					}),
					Detail = detail(props, chosen),
				}),
			})
		end,
	})
end

return Workshop
