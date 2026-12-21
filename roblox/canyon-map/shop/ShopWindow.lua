-- ShopWindow: one window for all stalls. It uses the same windows, buttons and item pictures as the rest of the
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
local Equipment = require(Gui.Controllers:WaitForChild("Equipment"))
local StatSource = require(Gui.Controllers:WaitForChild("StatSource"))

local T = Config.Text
local I = Look.Item
local CELL_W, CELL_H, GAP = 128, 178, 10
local GRAY = Color3.fromRGB(104, 112, 134)
local SELL = Color3.fromRGB(246, 160, 52)

local ShopWindow = {}

function ShopWindow.create(gui)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Shop", "", "cash")
	local body = window.body
	local mode = "buy"
	local money = 0
	local waiting = false
	local moneyText = T.money

	local balance = ItemStyle.text(window.header, {
		Name = "Balance", Text = "", TextSize = 15, TextColor3 = Color3.fromRGB(124, 232, 150), AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -58, 0, 0), Size = UDim2.new(0, 150, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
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

	local function has(name)
		for _, item in ipairs(Equipment.items()) do
			if item.name == name then
				return true
			end
		end
		return false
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
			Kit.toast(info and string.format(T.sold, NumberFormat.short(info)) or string.format(T.bought, name))
		else
			Kit.toast(ok and T[info] or T.wait)
		end
		update()
	end

	local cards = {}            -- key -> { frame, button, price }

	-- what this stall shows now: { key, what, name, price, tool, state }
	local function entries()
		local list = {}
		if mode == "sellPet" then
			local pets = player:FindFirstChild("Pets")
			for _, pet in ipairs(pets and pets:GetChildren() or {}) do
				local price = Config.petPrice(pet)
				if price then
					table.insert(list, { key = pet, what = pet, name = pet.Name, price = price })
				end
			end
			return list
		end
		for _, item in ipairs(Config.Goods) do
			local tool = Shop.Items:FindFirstChild(item.name)
			if mode == "buy" and tool then
				table.insert(list, { key = item.name, what = item.name, name = item.name, price = item.price, tool = tool, owned = has(item.name) })
			elseif mode == "sellKnife" and has(item.name) then
				table.insert(list, { key = item.name, what = item.name, name = item.name, price = Config.sellPrice(item), tool = tool })
			end
		end
		return list
	end

	local function card(entry)
		local frame = Kit.make("Frame", { Name = "Card" }, grid)
		Kit.corner(frame, 13)
		local color = ItemStyle.gradient(frame, I.Top, I.Bottom)
		color.Color = ItemStyle.cellColors(ItemStyle.accent(entry.tool))
		Kit.stroke(frame, 0, I.Outline, 2)
		local box = Kit.make("Frame", {
			Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(78, 78),
		}, frame)
		if entry.tool then
			ItemIcon(entry.tool, 78, box)
		else
			local icon = Icons.new("box", 56, box)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
		end
		ItemStyle.text(frame, {
			Name = "ItemName", Text = entry.name, TextSize = 12, Position = UDim2.fromOffset(2, 85), Size = UDim2.new(1, -4, 0, 17),
			TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local price = ItemStyle.text(frame, {
			Name = "Price", Text = "", TextSize = 16, Position = UDim2.fromOffset(5, 104), Size = UDim2.new(1, -10, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local button = ItemStyle.button(frame, {
			name = "Act", text = "", textSize = 14, color = I.Equip,
			holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -16, 0, 44) },
			onClick = function()
				act(entry.what)
			end,
		})
		return { frame = frame, price = price, button = button }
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
			c.price.Text = (mode == "buy" and "$" or "+$") .. NumberFormat.short(entry.price)
			c.price.TextColor3 = Color3.fromRGB(255, 226, 120)
			local text, color = T.sell, SELL
			if mode == "buy" then
				if entry.owned then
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
		empty.Visible = #list == 0
		grid.Visible = #list > 0
		emptyTitle.Text = mode == "sellPet" and T.noPets or T.noKnives
		emptyHint.Text = mode == "sellPet" and T.noPetsHint or T.noKnivesHint
		local columns = math.max(1, math.floor((grid.Size.X.Offset - 14 + GAP) / (CELL_W + GAP)))
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#list / columns) * (CELL_H + GAP) - GAP + 10)
	end

	function window.show(stall)
		if mode ~= stall.mode then
			for key, c in pairs(cards) do
				c.frame:Destroy()
				cards[key] = nil
			end
		end
		mode = stall.mode
		window.title.Text = stall.title
		window.open()
		update()
	end
	window.onOpen = update

	Equipment.onChanged(update)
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
		local h = math.min(454, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		grid.Size = UDim2.fromOffset(w - 24, h - 52 - 16)
		local narrow = w < 430
		moneyText = narrow and T.moneyShort or T.money
		balance.Size = UDim2.new(0, narrow and 76 or 150, 1, 0)
		window.title.Size = UDim2.new(1, narrow and -190 or -264, 1, 0)
		window.title.TextSize = narrow and 17 or 19
		update()
	end)
	return window
end

return ShopWindow
