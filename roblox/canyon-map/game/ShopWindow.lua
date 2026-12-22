-- ShopWindow: one window for all stalls: buying weapons, ropes and baits, selling weapons and pets. It uses the same windows, buttons and item pictures as the rest of the
-- interface (ReplicatedStorage.GameGui).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local StatSource = require(Gui.Controllers:WaitForChild("StatSource"))

local T = Config.Text
local I = Look.Item
local CELL_W, CELL_H, GAP = 128, 204, 10
local BANNER = 46                -- line with the hint of the stall; small screens do not show it
local P = Look.Paint
local GREEN, RED = Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 120, 104)

local ShopWindow = {}

function ShopWindow.create(gui)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Shop", "", "cart", P.Green)
	local body = window.body
	local mode, kind = "buy", nil
	local money = 0
	local waiting = false

	local balance = ItemStyle.text(window.header, {
		Name = "Balance", Text = "", TextSize = 17, TextColor3 = GREEN, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -60, 0, 0), Size = UDim2.new(0, 150, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
	}, 2.5)

	-- a line with a hint and the number of bought goods
	local banner = Kit.box(body, { Name = "Banner", Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, BANNER - 12) }, 3, 5)
	local hint = ItemStyle.text(banner, {
		Name = "Hint", Text = "", TextSize = 14, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -112, 1, 0),
	})
	local counter = ItemStyle.text(banner, {
		Name = "Count", Text = "", TextSize = 16, TextColor3 = I.Selected, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 84, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 1, -16),
		CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	local empty = Kit.make("Frame", { Name = "Empty", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
	local emptyIcon = Icons.new("box", 60, empty)
	emptyIcon.AnchorPoint = Vector2.new(0.5, 1)
	emptyIcon.Position = UDim2.new(0.5, 0, 0.5, -14)
	local emptyTitle = Kit.label(empty, {
		Name = "Title", Text = "", TextSize = 18, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -40, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local emptyHint = Kit.label(empty, {
		Name = "Hint", Text = "", TextSize = 14, TextColor3 = Look.Colors.TextDim, Font = Look.Font.Regular, TextWrapped = true,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 28), Size = UDim2.new(1, -60, 0, 52),
		TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top,
	})

	-- the server keeps the names of all bought things in one attribute
	local function has(name)
		return string.find("|" .. (player:GetAttribute("Gear") or "") .. "|", "|" .. name .. "|", 1, true) ~= nil
	end

	local function info(item)
		if item.kind == "weapon" then
			return string.format(T.weaponInfo, NumberFormat.short(item.power))
		elseif item.kind == "rope" then
			return string.format(T.ropeInfo, NumberFormat.short(item.power))
		end
		return string.format(T.baitInfo, NumberFormat.short(item.power), tostring(item.luck))
	end

	local update

	local function act(what)
		if waiting then
			return
		end
		waiting = true
		local name = typeof(what) == "Instance" and what.Name or what
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer(mode, what)
		end)
		waiting = false
		if ok and done then
			Kit.toast(type(info) == "string" and string.format(T[info], name) or string.format(T.sold, NumberFormat.short(info)))
		else
			Kit.toast(ok and T[info] or T.wait)
		end
		update()
	end

	local cards = {}            -- key -> { frame, button, price }

	-- what this stall shows now: { key, what, name, price, tool, info, state }
	local function entries()
		local list = {}
		if mode == "sellPet" then
			local pets = player:FindFirstChild("Pets")
			for _, object in ipairs(pets and pets:GetChildren() or {}) do
				local pet = Config.petByName[object.Name]
				if pet then
					table.insert(list, { key = object, what = object, name = pet.name, price = pet.price, pet = pet, info = Config.income(pet, NumberFormat.short) })
				end
			end
			table.sort(list, function(a, b)
				if a.price ~= b.price then
					return a.price > b.price
				end
				return (a.key:GetAttribute("Slot") or 0) < (b.key:GetAttribute("Slot") or 0)
			end)
			return list
		end
		for _, item in ipairs(Config.Goods[mode == "buy" and kind or "weapon"]) do
			local tool = Shop.Items:FindFirstChild(item.name)
			local owned = has(item.name)
			if tool and (mode == "buy" or owned) then
				local entry = { key = item.name, what = item.name, name = item.name, tool = tool, info = info(item), owned = owned, order = item.order }
				entry.price = mode == "buy" and item.price or Config.sellPrice(item)
				entry.free = item.price == 0
				if owned and item.kind ~= "weapon" then
					entry.chosen = player:GetAttribute(item.kind == "rope" and "Rope" or "Bait") == item.name
				end
				table.insert(list, entry)
			end
		end
		return list
	end

	local function card(entry)
		local tool = entry.tool or PetModel.tool(entry.pet)
		local c = ItemStyle.card(grid, {
			tool = tool, size = 70, name = entry.name, nameSize = ItemStyle.fit(entry.name, CELL_W - 14, 13), nameHeight = 30, info = entry.info, props = { Name = "Card" },
		})
		c.info.TextSize = 11
		c.info.TextColor3 = Look.Colors.Text
		if entry.order then
			ItemStyle.badge(c.face, UDim2.fromOffset(6, 4)).Text = tostring(entry.order)
		end
		c.price = ItemStyle.text(c.face, {
			Name = "Price", Text = "", TextSize = 21, Position = UDim2.fromOffset(2, 121), Size = UDim2.new(1, -4, 0, 24), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
		}, 3)
		c.button = Kit.button(c.face, {
			name = "Act", text = "", textSize = 15, paint = I.Equip,
			holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -12, 0, 44), ZIndex = 3 },
			onClick = function()
				act(entry.what)
			end,
		})
		return c
	end

	update = function()
		balance.Text = string.format(T.money, NumberFormat.short(money))
		if not window.isOpen then
			return
		end
		local list = entries()
		local present = {}
		for i, entry in ipairs(list) do
			present[entry.key] = true
			local c = cards[entry.key]
			if not c then
				c = card(entry)
				cards[entry.key] = c
			end
			c.frame.LayoutOrder = i
			c.price.Text = entry.free and T.free or (mode == "buy" and "$" or "+$") .. NumberFormat.short(entry.price)
			c.price.TextSize = ItemStyle.fit(c.price.Text, CELL_W - 14, 21, true)
			c.price.TextColor3 = mode == "buy" and not entry.owned and money < entry.price and RED or GREEN
			local mine = entry.chosen or mode == "buy" and entry.owned and entry.chosen == nil
			c.check.Visible = mine == true
			c.select(entry.chosen == true)
			local text, color = T.sell, P.Orange
			if mode == "buy" then
				if entry.chosen then
					text, color = T.taken, P.Gray
				elseif entry.chosen == false then
					text, color = T.take, P.Blue
				elseif entry.owned then
					text, color = T.owned, P.Gray
				elseif money < entry.price then
					text, color = T.expensive, I.Unequip
				else
					text, color = T.buy, I.Equip
				end
			end
			c.button.label.Text = text
			c.button.setColor(color)
		end
		for key, c in pairs(cards) do
			if not present[key] then
				c.frame:Destroy()
				cards[key] = nil
			end
		end
		local bought = 0
		for _, entry in ipairs(list) do
			bought = bought + (entry.owned and 1 or 0)
		end
		counter.Text = mode == "buy" and bought .. " / " .. #list or mode == "sellPet" and #list .. " / " .. Config.PenPlaces or tostring(#list)
		empty.Visible = #list == 0
		grid.Visible = #list > 0
		emptyTitle.Text = mode == "sellPet" and T.noPets or T.noWeapons
		emptyHint.Text = mode == "sellPet" and T.noPetsHint or T.noWeaponsHint
		local columns = ItemStyle.columns(padding, grid.Size.X.Offset, CELL_W, GAP)
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#list / columns) * (CELL_H + GAP) - GAP + 10)
	end

	local titleWidth = 200
	local function fitTitle()
		window.title.TextSize = ItemStyle.fit(window.title.Text, titleWidth, 21, true)
	end
	function window.show(stall)
		if mode ~= stall.mode or kind ~= stall.kind then
			for key, c in pairs(cards) do
				c.frame:Destroy()
				cards[key] = nil
			end
		end
		mode, kind = stall.mode, stall.kind
		window.title.Text = stall.title
		fitTitle()
		hint.Text = stall.hint
		window.setPaint(P[stall.paint])
		window.setIcon(stall.icon)
		window.open()
		update()
	end
	window.onOpen = update

	for _, name in ipairs({ "Gear", "Rope", "Bait" }) do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	StatSource.watch(player, "Money", function(value)
		money = value or 0
		update()
	end)
	task.spawn(function()
		local pets = player:WaitForChild("Pets", 30)
		if pets then
			pets.ChildAdded:Connect(update)
			pets.ChildRemoved:Connect(update)
		end
	end)
	Layout.bind(function(info)
		local w = math.min(462, info.width / info.scale - 16)
		local h = math.min(522, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		banner.Visible = h > 430
		local top = banner.Visible and BANNER or 0
		grid.Position = UDim2.fromOffset(12, 8 + top)
		grid.Size = UDim2.fromOffset(w - 24, h - 56 - 20 - top)
		local narrow = w < 430
		hint.TextSize = narrow and 11 or 14
		hint.Size = UDim2.new(1, narrow and -72 or -112, 1, 0)
		balance.Size = UDim2.new(0, narrow and 64 or 98, 1, 0)
		balance.TextSize = narrow and 14 or 17
		window.title.Size = UDim2.new(1, narrow and -184 or -222, 1, 0)
		titleWidth = w - (narrow and 184 or 222)
		fitTitle()
		update()
	end)
	return window
end

return ShopWindow
