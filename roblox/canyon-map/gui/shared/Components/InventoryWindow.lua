-- InventoryWindow: grid of items on the left, the chosen item with its actions on the right.
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local Icons = require(Root.Icons)
local ItemIcon = require(Root.Components.ItemIcon)
local Layout = require(Root.Controllers.Layout)
local Equipment = require(Root.Controllers.Equipment)

local C = Config.Colors
local T = Config.Text
local InventoryWindow = {}

local DETAILS = 208
local CELL_W, CELL_H, CELL_GAP = 88, 96, 8

function InventoryWindow.create(gui)
	local window = Kit.window(gui, "Inventory", T.backpack, "backpack")
	local body = window.body

	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -DETAILS - 36, 1, -22), CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = C.TextDim,
	}, body)
	Kit.make("UIPadding", {
		PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingRight = UDim.new(0, 7), PaddingBottom = UDim.new(0, 3),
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

	-- details of the chosen item
	local card = Kit.make("Frame", {
		Name = "Details", BackgroundColor3 = C.Track, BackgroundTransparency = 0.35, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12), Size = UDim2.new(0, DETAILS, 1, -24),
	}, body)
	Kit.corner(card, 11)
	local picture = Kit.make("Frame", {
		Name = "Picture", BackgroundColor3 = C.Raised, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(52, 52),
	}, card)
	Kit.corner(picture, 10)
	local pictureBox = Kit.make("Frame", { Name = "IconBox", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, picture)
	local nameLabel = Kit.label(card, {
		Name = "ItemName", Position = UDim2.fromOffset(72, 10), Size = UDim2.new(1, -78, 0, 34), TextSize = 14, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Center, Text = "",
	})
	local stateLabel = Kit.label(card, {
		Name = "State", Position = UDim2.fromOffset(72, 45), Size = UDim2.new(1, -82, 0, 16), TextSize = 12,
		TextColor3 = C.Accent, Text = "",
	})
	local about = Kit.label(card, {
		Name = "About", Position = UDim2.fromOffset(12, 70), Size = UDim2.new(1, -24, 1, -190), TextSize = 13, TextWrapped = true,
		TextColor3 = C.TextDim, Font = Config.Font.Regular, TextYAlignment = Enum.TextYAlignment.Top, Text = "",
	})

	local chosen = nil
	local showDetails
	Kit.label(card, {
		Name = "SlotTitle", Text = T.slot, TextSize = 12, TextColor3 = C.TextDim, Font = Config.Font.Regular,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -100), Size = UDim2.new(1, -24, 0, 14),
	})
	local slotRow = Kit.make("Frame", {
		Name = "Slots", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -62),
		Size = UDim2.new(1, -20, 0, 34),
	}, card)
	local slotButtons = {}
	for i = 1, Config.HotbarSlots do
		slotButtons[i] = Kit.button(slotRow, {
			name = "Slot" .. i, text = tostring(i), textSize = 14, style = "raised", corner = 8,
			holder = {
				Position = UDim2.new((i - 1) / Config.HotbarSlots, 2, 0, 0), Size = UDim2.new(1 / Config.HotbarSlots, -4, 1, 0),
			},
			onClick = function()
				if chosen then
					Equipment.bindSlot(i, chosen)
				end
			end,
		})
		slotButtons[i].label.Position = UDim2.new()
		slotButtons[i].label.Size = UDim2.fromScale(1, 1)
	end
	local action = Kit.button(card, {
		name = "Equip", text = T.equip, style = "accent", corner = 10,
		holder = { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.new(1, -20, 0, 44) },
		onClick = function()
			if chosen then
				Equipment.toggle(chosen)
			end
		end,
	})

	local cells = {}
	local columns = 1
	local function fitCanvas()
		local rows = math.ceil(#Equipment.items() / columns)
		grid.CanvasSize = UDim2.fromOffset(0, rows * (CELL_H + CELL_GAP) - CELL_GAP + 6)
	end
	showDetails = function()
		local item = chosen and Equipment.find(chosen)
		pictureBox:ClearAllChildren()
		for key, cell in pairs(cells) do
			local on = key == chosen
			cell.stroke.Color = on and C.Accent or C.Border
			cell.stroke.Transparency = on and 0 or 0.92
			cell.stroke.Thickness = on and 2 or 1
		end
		if not item then
			return
		end
		local icon = ItemIcon(item.tool, 38, pictureBox)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		nameLabel.Text = item.name
		stateLabel.Text = item.equipped and T.inHands or ""
		about.Text = item.tool.ToolTip
		action.label.Text = item.equipped and T.unequip or T.equip
		local slot = Equipment.slotOf(item.key)
		for i, b in ipairs(slotButtons) do
			b.button.UIStroke.Color = i == slot and C.Accent or C.Border
			b.button.UIStroke.Transparency = i == slot and 0 or 0.92
			b.label.TextColor3 = i == slot and C.Text or C.TextDim
		end
	end

	local function rebuild()
		local items = Equipment.items()
		for _, cell in pairs(cells) do
			cell.root:Destroy()
		end
		cells = {}
		for i, item in ipairs(items) do
			local root = Kit.make("Frame", { Name = "Item" .. i, BackgroundTransparency = 1, LayoutOrder = i }, grid)
			local button = Kit.make("TextButton", {
				Name = "Button", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Raised, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
			}, root)
			Kit.corner(button, 10)
			local stroke = Kit.stroke(button, 0.92)
			local icon = ItemIcon(item.tool, 42, button)
			icon.AnchorPoint = Vector2.new(0.5, 0)
			icon.Position = UDim2.new(0.5, 0, 0, 11)
			Kit.label(button, {
				Name = "ItemName", Text = item.name, TextSize = 11, TextWrapped = true, AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 4, 1, -6), Size = UDim2.new(1, -8, 0, 30), TextXAlignment = Enum.TextXAlignment.Center,
			})
			local slot = Equipment.slotOf(item.key)
			if slot then
				Kit.label(button, {
					Name = "Slot", Text = tostring(slot), TextSize = 11, TextColor3 = C.TextDim,
					Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(16, 12),
				})
			end
			if item.equipped then
				local dot = Kit.make("Frame", {
					Name = "InHands", BackgroundColor3 = C.Accent, AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(9, 9),
				}, button)
				Kit.corner(dot, 5)
			end
			Kit.feedback(button, function(hover)
				Kit.tween(button, 0.12, { BackgroundColor3 = hover and C.RaisedHover or C.Raised })
			end)
			button.Activated:Connect(function()
				chosen = item.key
				showDetails()
			end)
			cells[item.key] = { root = root, stroke = stroke }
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
		fitCanvas()
		showDetails()
	end

	-- nothing is rebuilt while the window is closed
	local stale = true
	Equipment.onChanged(function()
		if window.isOpen then
			rebuild()
		else
			stale = true
		end
	end)
	window.onOpen = function()
		if stale then
			stale = false
			rebuild()
		end
	end
	window.onClose = function()
		stale = true
	end

	Layout.bind(function(info)
		local w = math.min(640, info.width / info.scale - 20)
		local h = math.min(440, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		if info.narrow and not (w >= 480) then
			-- a phone held upright: details under the grid
			grid.Size = UDim2.new(1, -24, 1, -246)
			card.AnchorPoint = Vector2.new(0, 1)
			card.Position = UDim2.new(0, 12, 1, -12)
			card.Size = UDim2.new(1, -24, 0, 214)
			columns = math.max(1, math.floor((w - 24 - 10 + CELL_GAP) / (CELL_W + CELL_GAP)))
		else
			grid.Size = UDim2.new(1, -DETAILS - 36, 1, -22)
			card.AnchorPoint = Vector2.new(1, 0)
			card.Position = UDim2.new(1, -12, 0, 12)
			card.Size = UDim2.new(0, DETAILS, 1, -24)
			columns = math.max(1, math.floor((w - DETAILS - 36 - 10 + CELL_GAP) / (CELL_W + CELL_GAP)))
		end
		fitCanvas()
	end)
	return window
end

return InventoryWindow
