-- InventoryWindow: grid of items on the left, the chosen item with its actions on the right.
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local Icons = require(Root.Icons)
local ItemIcon = require(Root.Components.ItemIcon)
local ItemStyle = require(Root.Components.ItemStyle)
local Layout = require(Root.Controllers.Layout)
local Equipment = require(Root.Controllers.Equipment)

local C = Config.Colors
local I = Config.Item
local T = Config.Text
local InventoryWindow = {}

local DETAILS = 232
local CELL_W, CELL_H, CELL_GAP = 92, 116, 9
local GRID_PAD = 7

function InventoryWindow.create(gui)
	local window = Kit.window(gui, "Inventory", T.backpack, "backpack")
	local body = window.body

	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8),
		CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = C.TextDim,
	}, body)
	Kit.make("UIPadding", {
		PaddingLeft = UDim.new(0, GRID_PAD), PaddingTop = UDim.new(0, GRID_PAD), PaddingRight = UDim.new(0, GRID_PAD), PaddingBottom = UDim.new(0, GRID_PAD),
	}, grid)
	Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(CELL_GAP, CELL_GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	local empty = Kit.make("Frame", {
		Name = "Empty", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false,
	}, body)
	local emptyIcon = Icons.new("backpack", 64, empty)
	emptyIcon.AnchorPoint = Vector2.new(0.5, 1)
	emptyIcon.Position = UDim2.new(0.5, 0, 0.5, -6)
	Kit.label(empty, {
		Text = T.inventoryEmpty, TextSize = 18, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 8),
		Size = UDim2.new(1, -40, 0, 22), TextXAlignment = Enum.TextXAlignment.Center,
	})
	Kit.label(empty, {
		Text = T.inventoryEmptyHint, TextSize = 14, TextColor3 = C.TextDim, Font = Config.Font.Regular,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 34), Size = UDim2.new(1, -40, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	-- ---------------------------------------------------------------- the chosen item
	local card = Kit.make("Frame", { Name = "Details", AnchorPoint = Vector2.new(1, 0) }, body)
	Kit.corner(card, 13)
	ItemStyle.gradient(card, Color3.fromRGB(38, 43, 60), Color3.fromRGB(19, 21, 31))
	Kit.stroke(card, 0, I.Outline, 2)

	local picture = Kit.make("Frame", { Name = "Picture" }, card)
	Kit.corner(picture, 11)
	local pictureColor = ItemStyle.gradient(picture, I.Top, I.Bottom)
	local pictureLine = Kit.stroke(picture, 0, I.Selected, 2)
	-- soft light behind the weapon
	for _, part in ipairs({ 0.96, 0.74, 0.5 }) do
		local light = Kit.make("Frame", {
			Name = "Light", BackgroundTransparency = 0.9, BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(part, part), SizeConstraint = Enum.SizeConstraint.RelativeYY,
		}, picture)
		Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, light)
	end
	local pictureBox = Kit.make("Frame", {
		Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), ZIndex = 2,
	}, picture)
	local handsMark = ItemStyle.check(picture, UDim2.new(1, -7, 0, 7))

	local nameLabel = ItemStyle.text(card, { Name = "ItemName", TextWrapped = true, Text = "" })
	local stateLabel = Kit.label(card, {
		Name = "State", TextSize = 12, TextColor3 = I.Equip, Text = "", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -106),
		Size = UDim2.fromOffset(74, 14), TextXAlignment = Enum.TextXAlignment.Right,
	})
	local about = Kit.label(card, {
		Name = "About", TextSize = 13, TextWrapped = true, TextColor3 = Color3.fromRGB(190, 198, 218), Font = Config.Font.Regular,
		TextYAlignment = Enum.TextYAlignment.Top, Text = "",
	})

	local chosen = nil
	local showDetails
	local slotTitle = Kit.label(card, {
		Name = "SlotTitle", Text = T.slot, TextSize = 12, TextColor3 = C.TextDim,
	})
	local slotRow = Kit.make("Frame", {
		Name = "Slots", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 9, 1, -66),
		Size = UDim2.new(1, -18, 0, 35),
	}, card)
	local slotButtons = {}
	for i = 1, Config.HotbarSlots do
		local holder = Kit.make("Frame", {
			Name = "Slot" .. i, BackgroundTransparency = 1, Position = UDim2.new((i - 1) / Config.HotbarSlots, 3, 0, 0),
			Size = UDim2.new(1 / Config.HotbarSlots, -6, 1, 0),
		}, slotRow)
		local button = Kit.make("TextButton", {
			Name = "Button", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
		}, holder)
		Kit.corner(button, 8)
		local color = ItemStyle.gradient(button, I.Top, I.Bottom)
		Kit.stroke(button, 0, I.Outline, 2)
		local label = Kit.label(button, {
			Name = "Label", Text = tostring(i), TextSize = 15, Font = Config.Font.Heavy, Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Kit.feedback(button)
		button.Activated:Connect(function()
			if chosen then
				Equipment.bindSlot(i, chosen)
			end
		end)
		slotButtons[i] = { color = color, label = label }
	end
	local action = ItemStyle.button(card, {
		name = "Equip", text = T.equip, color = I.Equip,
		holder = { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -11), Size = UDim2.new(1, -24, 0, 46) },
		onClick = function()
			if chosen then
				Equipment.toggle(chosen)
			end
		end,
	})

	-- ---------------------------------------------------------------- the grid
	local cells = {}                   -- item key -> cell
	local blanks = {}
	local columns, visibleRows, pictureSize = 1, 1, 120
	local shown = nil                  -- what the big picture shows now

	showDetails = function()
		local item = chosen and Equipment.find(chosen)
		for key, cell in pairs(cells) do
			local on = key == chosen
			if cell.on ~= on then
				cell.on = on
				cell.line.Color = on and I.Selected or I.Outline
				cell.line.Thickness = on and 3 or 2
				cell.glow(on)
			end
		end
		if not item then
			return
		end
		local mark = item.key .. "/" .. item.version .. "/" .. pictureSize
		if shown ~= mark then
			shown = mark
			pictureBox:ClearAllChildren()
			local pop = Kit.make("UIScale", { Scale = 0.82 }, pictureBox)
			local icon = ItemIcon(item.tool, pictureSize, pictureBox)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			Kit.tween(pop, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
			local accent = ItemStyle.accent(item.tool)
			pictureColor.Color = ColorSequence.new(I.Top:Lerp(accent, 0.3), I.Bottom:Lerp(accent, 0.68))
			pictureLine.Color = accent
		end
		handsMark.Visible = item.equipped
		nameLabel.Text = item.name
		stateLabel.Text = item.equipped and T.inHands or ""
		about.Text = item.tool.ToolTip
		action.label.Text = item.equipped and T.unequip or T.equip
		action.setColor(item.equipped and I.Unequip or I.Equip)
		local slot = Equipment.slotOf(item.key)
		slotTitle.Text = slot and string.format(T.inSlot, slot) or T.noSlot
		for i, b in ipairs(slotButtons) do
			local on = i == slot
			b.color.Color = on and ColorSequence.new(Color3.fromRGB(255, 226, 122), Color3.fromRGB(244, 176, 52)) or ColorSequence.new(I.Top, I.Bottom)
			b.label.TextColor3 = on and I.Outline or C.TextDim
		end
	end

	local function makeCell(item, index)
		local root = Kit.make("Frame", { Name = "Item" .. index, BackgroundTransparency = 1, LayoutOrder = index }, grid)
		local glow = ItemStyle.glow(root, 12)
		local button = Kit.make("TextButton", {
			Name = "Button", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		}, root)
		Kit.corner(button, 12)
		local color = ItemStyle.gradient(button, I.Top, I.Bottom)
		color.Color = ItemStyle.cellColors(ItemStyle.accent(item.tool))
		local line = Kit.stroke(button, 0, I.Outline, 2)
		local icon = ItemIcon(item.tool, 78, button)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 4)
		icon.ZIndex = 2
		local plate = Kit.make("Frame", {
			Name = "Plate", BackgroundColor3 = I.Plate, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -8, 0, 30),
		}, button)
		Kit.corner(plate, 9)
		Kit.label(plate, {
			Name = "ItemName", Text = item.name, TextSize = 11, TextWrapped = true, Position = UDim2.fromOffset(3, 0),
			Size = UDim2.new(1, -6, 1, 0), TextXAlignment = Enum.TextXAlignment.Center,
		})
		local badge, number = ItemStyle.badge(button, UDim2.fromOffset(5, 5))
		local mark = ItemStyle.check(button, UDim2.new(1, -5, 0, 61))
		Kit.feedback(button)
		button.Activated:Connect(function()
			chosen = item.key
			showDetails()
		end)
		return { root = root, line = line, glow = glow, badge = badge, number = number, mark = mark, on = false }
	end

	-- empty cells fill the visible part of the grid
	local function fillBlanks(count)
		local wanted = math.max(math.ceil(count / columns), visibleRows) * columns - count
		while #blanks > wanted do
			table.remove(blanks):Destroy()
		end
		while #blanks < wanted do
			local blank = Kit.make("Frame", { Name = "Blank", BackgroundTransparency = 1, LayoutOrder = 10000 + #blanks }, grid)
			local face = Kit.make("Frame", {
				Name = "Face", BackgroundColor3 = I.Empty, BackgroundTransparency = 0.1, Size = UDim2.fromScale(1, 1),
			}, blank)
			Kit.corner(face, 12)
			Kit.stroke(face, 0.3, I.Outline, 2)
			table.insert(blanks, blank)
		end
		local rows = math.ceil((count + wanted) / columns)
		grid.CanvasSize = UDim2.fromOffset(0, rows * (CELL_H + CELL_GAP) - CELL_GAP + GRID_PAD * 2)
	end

	local signature = nil
	local function update()
		local items = Equipment.items()
		local list = {}
		for i, item in ipairs(items) do
			list[i] = item.key .. "/" .. item.version
		end
		local now = table.concat(list, "|")
		if now ~= signature then                          -- the set of items has changed: new cells
			signature = now
			shown = nil
			for _, cell in pairs(cells) do
				cell.root:Destroy()
			end
			cells = {}
			for i, item in ipairs(items) do
				cells[item.key] = makeCell(item, i)
			end
		end
		for _, item in ipairs(items) do
			local cell, slot = cells[item.key], Equipment.slotOf(item.key)
			cell.badge.Visible = slot ~= nil
			cell.number.Text = slot and tostring(slot) or ""
			cell.mark.Visible = item.equipped
		end
		if not (chosen and Equipment.find(chosen)) then
			local first = Equipment.equipped() or items[1]
			chosen = first and first.key or nil
		end
		local none = #items == 0
		empty.Visible = none
		card.Visible = not none
		grid.Visible = not none
		window.title.Text = none and T.backpack or string.format("%s · %d", T.backpack, #items)
		fillBlanks(#items)
		showDetails()
	end

	-- nothing is rebuilt while the window is closed
	Equipment.onChanged(function()
		if window.isOpen then
			update()
		end
	end)
	window.onOpen = update

	-- compact: small picture on the left of the name (phones), otherwise a big picture on top
	local function layoutCard(compact)
		pictureSize = compact and 74 or 126
		picture.Position = UDim2.fromOffset(12, 12)
		picture.Size = compact and UDim2.fromOffset(74, 74) or UDim2.new(1, -24, 0, 130)
		nameLabel.TextSize = compact and 15 or 17
		nameLabel.Position = compact and UDim2.fromOffset(96, 14) or UDim2.fromOffset(12, 147)
		nameLabel.Size = compact and UDim2.new(1, -106, 0, 38) or UDim2.new(1, -24, 0, 38)
		stateLabel.Visible = not compact                    -- the green mark on the picture says the same
		slotTitle.AnchorPoint = Vector2.new(0, compact and 0 or 1)
		slotTitle.Position = compact and UDim2.fromOffset(96, 57) or UDim2.new(0, 12, 1, -106)
		slotTitle.Size = compact and UDim2.new(1, -102, 0, 14) or UDim2.new(1, -100, 0, 14)
		about.Position = compact and UDim2.fromOffset(12, 91) or UDim2.fromOffset(12, 189)
		about.Size = compact and UDim2.new(1, -24, 1, -195) or UDim2.new(1, -24, 1, -315)
		about.TextSize = compact and 12 or 13
	end

	Layout.bind(function(info)
		local w = math.min(696, info.width / info.scale - 20)
		local h = math.min(454, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		local gridW, gridH
		local upright = info.narrow and w < 480
		if upright then
			-- a phone held upright: details under the grid
			gridW, gridH = w - 24, h - 52 - 262
			card.AnchorPoint = Vector2.new(0, 1)
			card.Position = UDim2.new(0, 12, 1, -12)
			card.Size = UDim2.new(1, -24, 0, 236)
		else
			gridW, gridH = w - DETAILS - 36, h - 52 - 16
			card.AnchorPoint = Vector2.new(1, 0)
			card.Position = UDim2.new(1, -12, 0, 12)
			card.Size = UDim2.new(0, DETAILS, 1, -24)
		end
		grid.Size = UDim2.fromOffset(gridW, gridH)
		columns = math.max(1, math.floor((gridW - GRID_PAD * 2 + CELL_GAP) / (CELL_W + CELL_GAP)))
		visibleRows = math.max(1, math.floor((gridH - GRID_PAD * 2 + CELL_GAP) / (CELL_H + CELL_GAP)))
		layoutCard(upright or h < 430)
		if window.isOpen then
			update()
		end
	end)
	return window
end

return InventoryWindow
