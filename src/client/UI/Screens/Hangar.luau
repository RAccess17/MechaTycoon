--!strict
-- The Hangar (docs/ui-ux.md, "Hangar"), in the base's theme: the whole Frame in the middle of the
-- screen (HangarView), its slots on the left and on the right
-- the chosen slot's parts, what the one on view would change and the one thing to do with it:
-- FABRICAR, held instead of confirmed in a window, or MONTAR. The Frame wears the part on view,
-- owned or not. The chosen slot's part is outlined and joined to its button by a line; the one under
-- the pointer, on the Frame or in the list, is filled, and a click on it chooses it. Below it, the loadouts; the last entry on the left is the paint.
-- The server decides (HangarService); this shows the same rules (Logic/Crafting, Logic/Build,
-- Logic/Loadouts) so a button never offers what will be refused.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Data.Abilities)
local Build = require(ReplicatedStorage.Shared.Logic.Build)
local BuildRules = require(ReplicatedStorage.Shared.Data.BuildRules)
local Button = require(script.Parent.Parent.Components.Button)
local Crafting = require(ReplicatedStorage.Shared.Logic.Crafting)
local Economy = require(ReplicatedStorage.Shared.Data.Economy)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local HangarFraming = require(ReplicatedStorage.Shared.Logic.HangarFraming)
local Loadouts = require(ReplicatedStorage.Shared.Logic.Loadouts)
local Locomotion = require(ReplicatedStorage.Shared.Data.Locomotion)
local MechaParts = require(ReplicatedStorage.Shared.Data.MechaParts)
local Movement = require(ReplicatedStorage.Shared.Logic.Movement)
local Paint = require(ReplicatedStorage.Shared.Data.Paint)
local ProfileState = require(script.Parent.Parent.State.ProfileState)
local React = require(ReplicatedStorage.Packages.React)
local ReactorMeter = require(script.Parent.Parent.Components.ReactorMeter)
local Screen = require(script.Parent.Parent.Components.Screen)
local Shield = require(ReplicatedStorage.Shared.Logic.Shield)
local ShieldData = require(ReplicatedStorage.Shared.Data.Shield)
local Shortcut = require(script.Parent.Parent.Components.Shortcut)
local Systems = require(ReplicatedStorage.Shared.Data.Systems)
local Themes = require(script.Parent.Parent.Styles.Themes)
local Tokens = require(script.Parent.Parent.Styles.Tokens)
local Tuning = require(ReplicatedStorage.Shared.Data.HangarTuning)
local Weapons = require(ReplicatedStorage.Shared.Data.Weapons)
local useClock = require(script.Parent.Parent.Hooks.useClock)

local e = React.createElement
local space = Tokens.space

export type Props = {
	profile: ProfileState.Profile,
	pending: boolean, -- waiting for the server's answer
	onCraft: (partId: string) -> (),
	onMount: (partId: string) -> (),
	onUnmount: (slot: string) -> (), -- of an optional slot
	onSelect: (loadout: number) -> (), -- the number after the last makes a new one
	onBuySlot: (loadout: number) -> (),
	onPaint: (zone: string, color: number) -> (),
	onClose: () -> (),
	-- The view behind (HangarView): what the Frame wears, the room left for it, a drag to turn it,
	-- and where a slot's part is on the screen, in real pixels.
	onView: (slots: Build.Slots, paint: { [string]: number }) -> (),
	onMark: (chosen: string?, hovered: string?) -> (), -- slots to outline and to fill
	onFree: (area: HangarFraming.Area) -> (),
	onDrag: (pixels: number) -> (),
	pointOf: (slot: string) -> Vector2?,
	slotAt: (point: Vector2) -> string?, -- the slot whose part is there, from an InputObject's position
	section: string?, -- shown first: a slot, or PAINT
	input: Enum.PreferredInput?, -- stories force one
}

local PANEL_WIDTH = 440 -- at most; PANEL_SHARE of a narrow screen
local PANEL_SHARE = 0.42
local SLOTS_WIDTH = 200
local ROW_HEIGHT = 60 -- 48 real pixels at the smallest scale
local HOLD = 0.6 -- seconds
local THREATS = { "I", "II", "III" }
local PAINT = "Paint"
local SWATCHES_PER_ROW = 5

-- From the top of the Frame down, so their lines cross as little as they can.
local SLOTS = {
	{ id = "Shoulder", name = "HOMBRO" },
	{ id = "Chassis", name = "CHASIS" },
	{ id = "Tactical", name = "TÁCTICO" },
	{ id = "Weapon", name = "ARMA" },
	{ id = "System", name = "SISTEMA" },
}
local ZONES: { [string]: string } =
	{ Primario = "PRIMARIO", Secundario = "SECUNDARIO", Acento = "ACENTO", Luz = "LUCES" }

local function loadoutOf(profile: ProfileState.Profile): ProfileState.Loadout
	return profile.loadouts[profile.active] or { slots = {}, paint = {} }
end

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

-- How a Frame with these parts moves, or nil if they do not make one.
local function movement(slots: Build.Slots): Movement.Stats?
	local chassis = MechaParts[slots.Chassis]
	if chassis == nil or chassis.chassisClass == nil then
		return nil
	end
	local weight = Build.totals(slots, MechaParts).weight
	return Movement.stats(Locomotion.Chassis[chassis.chassisClass], weight, Systems.of(slots.System))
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

-- The parts of a slot, only those the mounted chassis can carry where its catalog says which.
local function partsOf(slot: string, profile: ProfileState.Profile): { string }
	local chassis = MechaParts[loadoutOf(profile).slots.Chassis]
	local catalog = if table.find(BuildRules.CHASSIS_FILTERED_SLOTS, slot)
		then (chassis and chassis.allowed or {})[slot] or {}
		else nil
	local ids: { string } = {}
	for partId, part in MechaParts do
		if part.slot == slot and (catalog == nil or table.find(catalog, partId)) then
			table.insert(ids, partId)
		end
	end
	table.sort(ids)
	return ids
end

-- A part of the slot ready to fabricate, if any: what an Operator most likely came for.
local function craftable(slot: string, profile: ProfileState.Profile): string?
	for _, partId in partsOf(slot, profile) do
		if Crafting.status(partId, MechaParts[partId], profile) == "Craftable" then
			return partId
		end
	end
	return nil
end

local function row(order: number, chosen: boolean, onAction: () -> (), children: { [string]: any }, over: any?)
	local properties: { [any]: any } = {
		[React.Tag] = if chosen then "Row Chosen" else "Row",
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		SelectionImageObject = Themes.selection("Base"),
		[React.Event.Activated] = onAction,
	}
	for key, value in over or {} do
		properties[key] = value
	end
	children.Padding = padding(space.s8)
	children.Layout = column(space.s4)
	return e("TextButton", properties, children)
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
		merged.key = partId .. status .. (merged.text or "")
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
	elseif loadoutOf(profile).slots[part.slot] == partId then
		if table.find(BuildRules.OPTIONAL_SLOTS, part.slot) then
			return button({
				text = "QUITAR",
				primary = false,
				onAction = function()
					props.onUnmount(part.slot)
				end,
			})
		end
		return button({ text = "MONTADA", disabled = true })
	end
	local slots = Build.mount(loadoutOf(profile).slots, partId, MechaParts)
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

-- The panel's body for a slot: its parts, the one on view against the mounted one, the Reactor and
-- the action.
local function slotBody(props: Props, slot: string, partId: string, choose: (string) -> ()): { [string]: any }
	local profile = props.profile
	local part = MechaParts[partId]
	local now = loadoutOf(profile).slots
	local new = Build.mount(now, partId, MechaParts)
	local before, after = Build.totals(now, MechaParts), Build.totals(new, MechaParts)
	local rows: { [string]: any } = { Layout = column(space.s8) }
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	for _, id in partsOf(slot, profile) do
		local status = Crafting.status(id, MechaParts[id], profile)
		rows[id] = row(nextOrder(), id == partId, function()
			choose(id)
		end, {
			Name = label(1, "Body", MechaParts[id].displayName),
			Status = label(2, "Tag", statusText(status, now[slot] == id)),
		})
	end
	rows.Trait = label(nextOrder(), "Body", part.trait)
	-- A chassis also changes what it cannot carry.
	local swaps: { string } = {}
	for _, other in SLOTS do
		if other.id ~= slot and new[other.id] ~= now[other.id] then
			local swapped = MechaParts[new[other.id]]
			table.insert(swaps, `{other.name}: {if swapped then swapped.displayName else "VACÍO"}`)
		end
	end
	if #swaps > 0 then
		rows.Swaps = label(nextOrder(), "Tag", `TAMBIÉN CAMBIA · {table.concat(swaps, " · ")}`)
	end
	rows.Rule = e("Frame", { [React.Tag] = "Line", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 1) })
	local function stat(name: string, old: number, value: number, lowerIsBetter: boolean, unit: string)
		rows[name] = comparison(nextOrder(), name, old, value, lowerIsBetter, unit)
	end
	local function length(name: string, old: number, value: number)
		stat(name, Format.meters(old), Format.meters(value), false, " m")
	end
	-- A weapon compares with the one mounted now.
	local mounted, weapon = Weapons[now.Weapon], Weapons[partId]
	if mounted and weapon then
		local function blast(of: Weapons.Weapon): number
			return if of.rocket then of.rocket.radius else 0
		end
		stat(
			"DAÑO POR DISPARO",
			mounted.damage * (mounted.pellets or 1),
			weapon.damage * (weapon.pellets or 1),
			false,
			""
		)
		stat("CADENCIA", mounted.fireRate, weapon.fireRate, false, " /s")
		stat("CARGADOR", mounted.magazine, weapon.magazine, false, "")
		length("RADIO DE EXPLOSIÓN", blast(mounted), blast(weapon))
		if mounted.spin or weapon.spin then
			local function windup(of: Weapons.Weapon): number
				return if of.spin then of.spin.up else 0
			end
			stat("ESPERA DEL GIRO", windup(mounted), windup(weapon), true, " s")
		end
	end
	-- So does an ability: 0 where one of the two has no such thing.
	local worn, shown = Abilities[now[slot]], Abilities[partId]
	if worn and shown then
		stat("RECARGA", worn.cooldown, shown.cooldown, true, " s")
		if worn.charge > 0 or shown.charge > 0 then
			stat("CARGA", worn.charge, shown.charge, true, " s")
		end
		if worn.salvo or shown.salvo then
			local function salvo(of: Abilities.Ability, read: (salvo: Abilities.Salvo) -> number): number
				return if of.salvo then read(of.salvo) else 0
			end
			local function both(read: (salvo: Abilities.Salvo) -> number): (number, number)
				return salvo(worn, read), salvo(shown, read)
			end
			local a, b = both(function(s)
				return s.count * s.projectile.damage
			end)
			stat("DAÑO TOTAL", a, b, false, "")
			a, b = both(function(s)
				return s.count
			end)
			stat("PROYECTILES", a, b, false, "")
			a, b = both(function(s)
				return s.projectile.rocket.radius
			end)
			length("RADIO DE EXPLOSIÓN", a, b)
			a, b = both(function(s)
				local arc = s.projectile.arc
				return if arc then arc.reach else s.projectile.range
			end)
			length("ALCANCE", a, b)
		end
		if worn.repulse and shown.repulse then
			length("ALCANCE", worn.repulse.range, shown.repulse.range)
			length("EMPUJE", worn.repulse.push.distance, shown.repulse.push.distance)
		end
	end
	local oldChassis, newChassis = MechaParts[now.Chassis], MechaParts[new.Chassis]
	local old, moved = movement(now), movement(new)
	if oldChassis and newChassis and old and moved then
		local oldSystem, newSystem = Systems.of(now.System), Systems.of(new.System)
		local oldShield, oldHull =
			Shield.split(oldChassis.integrity or 0, oldChassis.shieldShare or ShieldData.SHARE, oldSystem.shield)
		local newShield, newHull =
			Shield.split(newChassis.integrity or 0, newChassis.shieldShare or ShieldData.SHARE, newSystem.shield)
		stat("INTEGRIDAD", oldShield + oldHull, newShield + newHull, false, "")
		if slot == "System" or slot == "Chassis" then
			local delay = ShieldData.DELAY
			stat("ESCUDO", oldShield, newShield, false, "")
			stat("BLINDAJE", oldHull, newHull, false, "")
			stat("ESPERA DEL ESCUDO", delay * oldSystem.shieldDelay, delay * newSystem.shieldDelay, true, " s")
		end
		local tactical, shoulder = Abilities[now.Tactical], Abilities[now.Shoulder]
		if slot == "System" and tactical and shoulder then
			local a, b = oldSystem.cooldown, newSystem.cooldown
			stat("RECARGA DEL TÁCTICO", tactical.cooldown * a, tactical.cooldown * b, true, " s")
			stat("RECARGA DEL HOMBRO", shoulder.cooldown * a, shoulder.cooldown * b, true, " s")
		end
		stat("VELOCIDAD", Format.meters(old.walkSpeed), Format.meters(moved.walkSpeed), false, " m/s")
		stat("CARRERA", Format.meters(old.runSpeed), Format.meters(moved.runSpeed), false, " m/s")
		stat("CARGAS DE DASH", old.dashCharges, moved.dashCharges, false, "")
		stat("RECARGA DE DASH", old.dashRecharge, moved.dashRecharge, true, " s")
		local class = newChassis.chassisClass
		local carry = if class then Locomotion.Chassis[class].carryCapacity else 0
		stat(`PESO (CARGA {carry})`, before.weight, after.weight, true, "")
	end
	local foot = ROW_HEIGHT + space.s32 + space.s8 * 2
	return {
		Info = e("ScrollingFrame", {
			Selectable = false, -- its buttons are: never the stock selection box around the list
			Size = UDim2.new(1, 0, 1, -foot),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, {
			Rows = e("Frame", {
				[React.Tag] = "Clear",
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, {
				Edge = e("UIPadding", {
					-- Room for the 1 px outline of the chosen row.
					PaddingTop = UDim.new(0, 1),
					PaddingLeft = UDim.new(0, 1),
					PaddingRight = UDim.new(0, space.s8),
				}),
				List = e("Frame", {
					[React.Tag] = "Clear",
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
				}, rows),
			}),
		}),
		Foot = e("Frame", {
			[React.Tag] = "Clear",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, foot - space.s8),
		}, {
			Reactor = e(ReactorMeter, { now = before.cr, new = after.cr, max = BuildRules.REACTOR_CAPACITY }),
			Action = e("Frame", {
				[React.Tag] = "Clear",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			}, { Button = action(props, partId) }),
		}),
	}
end

-- The panel's body for the paint: the zones, then the palette for the chosen one. A color is put on
-- and saved at once: it is free and undone with another press.
local function paintBody(props: Props, zone: string, chooseZone: (string) -> ()): { [string]: any }
	local paint = loadoutOf(props.profile).paint
	local zones: { [string]: any } = {
		Layout = e("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			CellSize = UDim2.new(0.5, -space.s4, 0, ROW_HEIGHT),
			CellPadding = UDim2.fromOffset(space.s8, space.s8),
		}),
	}
	for index, id in Paint.ZONES do
		local color = Paint.COLORS[paint[id] or Loadouts.FACTORY]
		zones[id] = row(index, id == zone, function()
			chooseZone(id)
		end, {
			Name = label(1, "Body", ZONES[id] or id),
			Color = label(2, "Tag", if color then color.name else "DE FÁBRICA"),
		})
	end
	local current = paint[zone] or Loadouts.FACTORY
	local swatches: { [string]: any } = {
		Layout = e("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			CellSize = UDim2.new(1 / SWATCHES_PER_ROW, -space.s8, 0, ROW_HEIGHT),
			CellPadding = UDim2.fromOffset(space.s8, space.s8),
		}),
		Factory = e("TextButton", {
			[React.Tag] = if current == Loadouts.FACTORY then "Button Swatch SwatchChosen" else "Button Swatch",
			LayoutOrder = Loadouts.FACTORY,
			Text = "FÁB.",
			SelectionImageObject = Themes.selection("Base"),
			[React.Event.Activated] = function()
				props.onPaint(zone, Loadouts.FACTORY)
			end,
		}),
	}
	for index, color in Paint.COLORS do
		swatches["Color" .. index] = e("TextButton", {
			[React.Tag] = if current == index then "Swatch SwatchChosen" else "Swatch",
			LayoutOrder = index,
			BackgroundColor3 = color.color,
			Text = "",
			SelectionImageObject = Themes.selection("Base"),
			[React.Event.Activated] = function()
				props.onPaint(zone, index)
			end,
		})
	end
	return {
		Info = e("ScrollingFrame", {
			Selectable = false, -- its buttons are: never the stock selection box around the list
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, {
			Edge = e("UIPadding", {
				PaddingTop = UDim.new(0, 2),
				PaddingBottom = UDim.new(0, 2),
				PaddingLeft = UDim.new(0, 2),
				PaddingRight = UDim.new(0, space.s8),
			}),
			Layout = column(space.s16),
			Zones = e("Frame", {
				[React.Tag] = "Clear",
				LayoutOrder = 1,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, zones),
			Rule = e("Frame", { [React.Tag] = "Line", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 1) }),
			Swatches = e("Frame", {
				[React.Tag] = "Clear",
				LayoutOrder = 3,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, swatches),
		}),
	}
end

-- The loadouts, one key each: the one worn, the others, an empty place, and the next one for sale.
local function loadoutKeys(props: Props)
	local profile = props.profile
	local keys: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Wraps = true,
			Padding = UDim.new(0, space.s8),
		}),
	}
	local count = #profile.loadouts
	for index = 1, math.min(count + 1, profile.loadoutSlots) do
		keys["Loadout" .. index] = e("TextButton", {
			[React.Tag] = if index == profile.active then "Button Chosen" else "Button",
			LayoutOrder = index,
			Size = UDim2.fromOffset(ROW_HEIGHT, ROW_HEIGHT),
			Text = if index > count then "+" else tostring(index),
			SelectionImageObject = Themes.selection("Base"),
			[React.Event.Activated] = function()
				if index ~= profile.active then
					props.onSelect(index)
				end
			end,
		})
	end
	local cost = Loadouts.nextSlotCost(profile.loadoutSlots)
	if cost and count == profile.loadoutSlots then
		local index = profile.loadoutSlots + 1
		keys.Buy = e(Button, {
			key = "Buy" .. index,
			theme = "Base" :: "Base",
			order = index,
			text = `+ · {Format.thousands(cost)} CRÉD.`,
			size = UDim2.fromOffset(ROW_HEIGHT * 3, ROW_HEIGHT),
			disabled = props.pending or profile.credits < cost,
			hold = HOLD,
			onAction = function()
				props.onBuySlot(index)
			end,
		})
	end
	return keys
end

-- The line from the chosen slot's button to its part on the Frame, redrawn every frame as it turns.
local function callout(
	clock: any,
	root: { current: GuiObject? },
	button: () -> GuiObject?,
	point: () -> Vector2?,
	width: number -- of the screen, in scaled pixels
)
	local tag = "Callout"
	local function ends(): (Vector2?, Vector2?)
		local frame, from, to = root.current, button(), point()
		if frame == nil or from == nil or to == nil then
			return nil, nil
		end
		local start = from.AbsolutePosition + Vector2.new(from.AbsoluteSize.X, from.AbsoluteSize.Y / 2)
		local scale = frame.AbsoluteSize.X / width
		return (start - frame.AbsolutePosition) / scale, to / scale
	end
	return {
		Line = e("Frame", {
			[React.Tag] = tag,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = clock:map(function()
				local from, to = ends()
				return if from and to
					then UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
					else UDim2.fromScale(-1, -1)
			end),
			Size = clock:map(function()
				local from, to = ends()
				return UDim2.fromOffset(if from and to then (to - from).Magnitude else 0, 2)
			end),
			Rotation = clock:map(function()
				local from, to = ends()
				return if from and to then math.deg(math.atan2(to.Y - from.Y, to.X - from.X)) else 0
			end),
		}),
		Mark = e("Frame", {
			[React.Tag] = tag,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = clock:map(function()
				local _, to = ends()
				return if to then UDim2.fromOffset(to.X, to.Y) else UDim2.fromScale(-1, -1)
			end),
			Size = UDim2.fromOffset(space.s8, space.s8),
		}),
	}
end

-- The slot shown first: one with something to fabricate, if any.
local function firstSection(props: Props): string
	if props.section then
		return props.section
	end
	for _, slot in SLOTS do
		if craftable(slot.id, props.profile) then
			return slot.id
		end
	end
	return "Weapon"
end

type Picked = { part: string?, active: number }

local function Layout(props: Props & { screen: Vector2, top: number })
	local size, top, profile = props.screen, props.top + space.s16, props.profile
	local section: string, setSection = React.useState(firstSection(props))
	-- The part on view, chosen while wearing `active`: another loadout shows its own parts. It starts
	-- on what there is to fabricate and stays there once made, so MONTAR comes next.
	local picked: Picked, setPicked = React.useState({ part = craftable(section, profile), active = profile.active })
	local function pick(part: string?)
		setPicked({ part = part, active = profile.active })
	end
	local zone, setZone = React.useState(Paint.ZONES[1])
	local clock = useClock()
	local root = React.useRef(nil :: GuiObject?)
	local buttons = React.useRef({} :: { [string]: GuiObject })
	-- What the pointer is on: a button of the list, or a part of the Frame.
	local listed: string?, hoverList = React.useState(nil :: string?)
	local pointed: string?, hoverFrame = React.useState(nil :: string?)
	local hovered = listed or pointed
	local drag = React.useRef(nil :: { input: InputObject, x: number, moved: number }?)

	local worn = loadoutOf(profile)
	local viewed = (if picked.active == profile.active then picked.part else nil) or worn.slots[section]
	-- An empty slot shows its first part in the panel, and nothing on the Frame until it is picked.
	local partId = viewed or partsOf(section, profile)[1]
	local slots = if section ~= PAINT and viewed
		then Build.mount(worn.slots, viewed, MechaParts)
		else table.clone(worn.slots)
	React.useEffect(function()
		props.onView(slots, worn.paint)
		props.onMark(section, hovered)
	end)
	local width = math.min(PANEL_WIDTH, size.X * PANEL_SHARE)
	local edge = if size.X > 1200 then space.s48 else space.s12
	local keysTop = size.Y - space.s16 - ROW_HEIGHT
	React.useEffect(function()
		props.onFree({
			left = (edge + SLOTS_WIDTH) / size.X,
			right = (size.X - edge - width) / size.X,
			top = top / size.Y,
			bottom = keysTop / size.Y,
		})
	end, { size, top, width, edge, keysTop } :: { any })

	local function choose(id: string)
		setSection(id)
		pick(craftable(id, profile))
	end
	local entries: { [string]: any } = { Layout = column(space.s4) }
	local lines: { [string]: any } = {}
	local function entry(order: number, id: string, name: string, value: string)
		-- The pointer may enter the next button before it leaves this one.
		local function leave()
			hoverList(function(current: string?): string?
				return if current == id then nil else current
			end)
		end
		entries[id] = row(order, id == section, function()
			choose(id)
		end, {
			Name = label(1, "Tag", name),
			Value = label(2, "Body", value, { TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false }),
		}, {
			ref = function(button: GuiObject)
				buttons.current[id] = button
			end,
			[React.Event.MouseEnter] = function()
				hoverList(id)
			end,
			[React.Event.MouseLeave] = leave,
			[React.Event.SelectionGained] = function()
				hoverList(id)
			end,
			[React.Event.SelectionLost] = leave,
		})
	end
	for order, slot in SLOTS do
		local part = MechaParts[slots[slot.id]]
		entry(order, slot.id, slot.name, if part then part.displayName else "VACÍO")
	end
	-- Only the chosen slot has its line, so nothing else crosses the Frame.
	if section ~= PAINT then
		lines.Chosen = e(
			React.Fragment,
			nil,
			callout(clock, root, function()
				return buttons.current[section]
			end, function()
				return props.pointOf(section)
			end, size.X)
		)
	end
	entry(#SLOTS + 1, PAINT, "PINTURA", `{#Paint.ZONES} zonas`)

	local title = "PINTURA"
	for _, slot in SLOTS do
		if slot.id == section then
			title = slot.name
		end
	end
	local body: { [string]: any }
	if section == PAINT then
		body = paintBody(props, zone, setZone)
	elseif partId then
		body = slotBody(props, section, partId, pick)
	else
		body = {}
	end
	body.Padding = padding(space.s16)

	return e("Frame", { [React.Tag] = "Clear", Size = UDim2.fromScale(1, 1), ref = root }, {
		-- Under everything: a drag on the Frame turns it.
		Turn = e("TextButton", {
			[React.Tag] = "Clear",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 0,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			[React.Event.InputBegan] = function(_, input: InputObject)
				local kind = input.UserInputType
				if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
					drag.current = { input = input, x = input.Position.X, moved = 0 }
				end
			end,
			[React.Event.InputChanged] = function(_, input: InputObject)
				local held = drag.current
				if held and (input == held.input or input.UserInputType == Enum.UserInputType.MouseMovement) then
					props.onDrag(input.Position.X - held.x)
					held.moved += math.abs(input.Position.X - held.x)
					held.x = input.Position.X
				elseif input.UserInputType == Enum.UserInputType.MouseMovement then
					hoverFrame(props.slotAt(Vector2.new(input.Position.X, input.Position.Y)))
				end
			end,
			[React.Event.InputEnded] = function(_, input: InputObject)
				local held = drag.current
				if held == nil or input ~= held.input then
					return
				end
				drag.current = nil
				local slot = if held.moved <= Tuning.CLICK_SLOP
					then props.slotAt(Vector2.new(input.Position.X, input.Position.Y))
					else nil
				if slot then
					choose(slot)
				end
			end,
			[React.Event.MouseLeave] = function()
				hoverFrame(nil)
			end,
		}),
		Lines = e("Frame", { [React.Tag] = "Clear", Size = UDim2.fromScale(1, 1) }, lines),
		Slots = e("ScrollingFrame", {
			Selectable = false, -- its buttons are: never the stock selection box around the list
			Position = UDim2.fromOffset(edge, top),
			Size = UDim2.fromOffset(SLOTS_WIDTH + space.s8, size.Y - top - space.s16),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, {
			Edge = e("UIPadding", {
				-- Room for the chosen row's outline.
				PaddingTop = UDim.new(0, 1),
				PaddingLeft = UDim.new(0, 1),
				PaddingRight = UDim.new(0, space.s8),
			}),
			List = e("Frame", {
				[React.Tag] = "Clear",
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, entries),
		}),
		Loadouts = e("Frame", {
			[React.Tag] = "Clear",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(edge + SLOTS_WIDTH + space.s8, size.Y - space.s16),
			Size = UDim2.fromOffset(size.X - edge * 2 - SLOTS_WIDTH - width - space.s16, ROW_HEIGHT),
		}, loadoutKeys(props)),
		Panel = e("Frame", {
			[React.Tag] = "Panel",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -edge, 0, top),
			Size = UDim2.fromOffset(width, size.Y - top - space.s16),
		}, {
			Header = e("Frame", { [React.Tag] = "Clear", Size = UDim2.new(1, 0, 0, ROW_HEIGHT) }, {
				Title = label(nil, "Title", title, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, space.s16, 0.5, 0),
					Size = UDim2.new(0.42, -space.s16, 0, 0),
				}),
				Credits = label(nil, "Number", `{Format.thousands(profile.credits)} CRÉD.`, {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -(space.s48 * 2 + space.s24), 0.5, 0),
					Size = UDim2.fromScale(0.36, 0),
					TextWrapped = false,
					TextXAlignment = Enum.TextXAlignment.Right,
				}),
				Close = e("Frame", {
					[React.Tag] = "Clear",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromOffset(space.s48 * 2 + space.s12, ROW_HEIGHT),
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
							Key = e(Shortcut, { keyboard = "RETR.", pad = Enum.KeyCode.ButtonB, input = props.input }),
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
			}, body),
		}),
	})
end

local function Hangar(props: Props)
	return e(Screen, {
		theme = "Base" :: "Base",
		render = function(size: Vector2, top: number)
			local all: any = table.clone(props :: any)
			all.screen = size
			all.top = top
			return e(Layout, all)
		end,
	})
end

return Hangar
