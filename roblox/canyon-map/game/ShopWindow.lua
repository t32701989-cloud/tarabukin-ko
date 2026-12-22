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
local ItemIcon = require(Gui:WaitForChild("Components"):WaitForChild("ItemIcon"))
local ItemStyle = require(Gui.Components:WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local StatSource = require(Gui.Controllers:WaitForChild("StatSource"))

local T = Config.Text
local I = Look.Item
local CELL_W, CELL_H, GAP = 128, 204, 10
local BANNER = 46                -- line with the hint of the stall; small screens do not show it
local YELLOW, RED = Color3.fromRGB(255, 226, 120), Color3.fromRGB(255, 142, 130)
local GRAY = Color3.fromRGB(104, 112, 134)
local TAKE = Color3.fromRGB(70, 146, 246)
local SELL = Color3.fromRGB(246, 160, 52)

local ShopWindow = {}

function ShopWindow.create(gui)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Shop", "", "cash")
	local body = window.body
	local mode, kind = "buy", nil
	local money = 0
	local waiting = false
	local moneyText = T.money

	local balance = ItemStyle.text(window.header, {
		Name = "Balance", Text = "", TextSize = 15, TextColor3 = Color3.fromRGB(124, 232, 150), AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -58, 0, 0), Size = UDim2.new(0, 150, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- the color of the stall: a strip under the title and a line with a hint and the picture of the best goods
	local strip = Kit.make("Frame", { Name = "Strip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4) }, window.header)
	local banner = Kit.make("Frame", { Name = "Banner", Position = UDim2.fromOffset(17, 10), Size = UDim2.new(1, -34, 0, BANNER - 8) }, body)
	Kit.corner(banner, 11)
	Kit.stroke(banner, 0, I.Outline, 2)
	local bannerColor = ItemStyle.gradient(banner, GRAY, GRAY)
	local hint = ItemStyle.text(banner, {
		Name = "Hint", Text = "", TextSize = 14, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -112, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local counter = ItemStyle.text(banner, {
		Name = "Count", Text = "", TextSize = 15, TextColor3 = YELLOW, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 84, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 1, -16),
		CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = Look.Colors.TextDim,
	}, body)
	Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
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
		local frame = Kit.make("Frame", { Name = "Card" }, grid)
		local tool = entry.tool or PetModel.tool(entry.pet)
		Kit.corner(frame, 13)
		local color = ItemStyle.gradient(frame, I.Top, I.Bottom)
		color.Color = ItemStyle.cellColors(ItemStyle.accent(tool))
		local edge = Kit.stroke(frame, 0, I.Outline, 2)
		local accent = ItemStyle.accent(tool)
		for i, d in ipairs({ 84, 64 }) do                      -- soft light behind the picture
			local light = Kit.make("Frame", {
				Name = "Light", BackgroundColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.35 * i), BackgroundTransparency = 0.76, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, 46), Size = UDim2.fromOffset(d, d),
			}, frame)
			Kit.corner(light, d / 2)
		end
		local box = Kit.make("Frame", {
			Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(78, 78),
		}, frame)
		ItemIcon(tool, 78, box)
		ItemStyle.text(frame, {
			Name = "ItemName", Text = entry.name, TextSize = utf8.len(entry.name) > 15 and 10 or 12, Position = UDim2.fromOffset(2, 85), Size = UDim2.new(1, -4, 0, 17),
			TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		Kit.label(frame, {
			Name = "Info", Text = entry.info, TextSize = 11, TextColor3 = Color3.fromRGB(206, 214, 236), Position = UDim2.fromOffset(2, 102),
			Size = UDim2.new(1, -4, 0, 14), TextXAlignment = Enum.TextXAlignment.Center,
		})
		if entry.order then
			local plate, number = ItemStyle.badge(frame, UDim2.fromOffset(6, 6))
			plate.Size = UDim2.fromOffset(22, 20)
			number.Text = tostring(entry.order)
			number.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.45)
		end
		local check = ItemStyle.check(frame, UDim2.new(1, -6, 0, 6))
		local pill = Kit.make("Frame", {
			Name = "Pill", BackgroundColor3 = I.Outline, BackgroundTransparency = 0.45, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120),
			Size = UDim2.new(1, -22, 0, 24),
		}, frame)
		Kit.corner(pill, 12)
		local price = ItemStyle.text(pill, {
			Name = "Price", Text = "", TextSize = 16, Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local button = ItemStyle.button(frame, {
			name = "Act", text = "", textSize = 14, color = I.Equip,
			holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -16, 0, 44) },
			onClick = function()
				act(entry.what)
			end,
		})
		return { frame = frame, price = price, button = button, check = check, edge = edge }
	end

	update = function()
		balance.Text = string.format(moneyText, NumberFormat.short(money))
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
			c.price.TextColor3 = mode == "buy" and not entry.owned and money < entry.price and RED or YELLOW
			local mine = entry.chosen or mode == "buy" and entry.owned and entry.chosen == nil
			c.check.Visible = mine == true
			c.edge.Color = entry.chosen and I.Equip or I.Outline
			local text, color = T.sell, SELL
			if mode == "buy" then
				if entry.chosen then
					text, color = T.taken, GRAY
				elseif entry.chosen == false then
					text, color = T.take, TAKE
				elseif entry.owned then
					text, color = T.owned, GRAY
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
		local columns = math.max(1, math.floor((grid.Size.X.Offset - 14 + GAP) / (CELL_W + GAP)))
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#list / columns) * (CELL_H + GAP) - GAP + 10)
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
		hint.Text = stall.hint
		strip.BackgroundColor3 = stall.color
		bannerColor.Color = ColorSequence.new(stall.color:Lerp(Color3.new(1, 1, 1), 0.12), stall.color:Lerp(Color3.new(0, 0, 0), 0.28))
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
		local w = math.min(456, info.width / info.scale - 16)
		local h = math.min(510, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		banner.Visible = h > 430
		local top = banner.Visible and BANNER or 0
		grid.Position = UDim2.fromOffset(12, 8 + top)
		grid.Size = UDim2.fromOffset(w - 24, h - 52 - 16 - top)
		local narrow = w < 430
		moneyText = narrow and T.moneyShort or T.money
		hint.TextSize = narrow and 11 or 14
		hint.Size = UDim2.new(1, narrow and -72 or -112, 1, 0)
		balance.Size = UDim2.new(0, narrow and 76 or 150, 1, 0)
		window.title.Size = UDim2.new(1, narrow and -190 or -264, 1, 0)
		window.title.TextSize = narrow and 15 or 19
		update()
	end)
	return window
end

return ShopWindow
