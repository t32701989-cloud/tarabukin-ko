-- DecorWindow: fences, floors and fountains for the own pen. The first of every kind is free, a bought one stays for ever and can be
-- chosen again. The server keeps the money and the list (PlayerData.takeDecor), Decor draws the pens.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Decor = require(Shop:WaitForChild("Decor"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local StatSource = require(Gui.Controllers:WaitForChild("StatSource"))

local T, P, I = Config.Text, Look.Paint, Look.Item
local CELL_W, CELL_H, GAP = 134, 186, 10
local GREEN, RED = Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 120, 104)
local ACCENTS = { Color3.fromRGB(140, 160, 200), Color3.fromRGB(92, 200, 120), Color3.fromRGB(84, 170, 255), Color3.fromRGB(70, 206, 232), Color3.fromRGB(190, 110, 255), Color3.fromRGB(255, 190, 50) }

local DecorWindow = {}

-- changed(kind): something new stands in the pen
function DecorWindow.create(gui, changed)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Decor", T.decorTitle, "fence", P.Green)
	local body = window.body
	local kind = 1
	local money, waiting, update = 0, false, nil

	local balance = ItemStyle.text(window.header, {
		Name = "Balance", Text = "", TextSize = 17, TextColor3 = GREEN, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -60, 0, 0), Size = UDim2.new(0, 98, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
	}, 2.5)
	local titles = {}
	for i, name in ipairs(Config.DecorKinds) do
		titles[i] = T.decorTabs[name]
	end
	Kit.segmented(body, { Name = "Tabs", Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 42) }, titles, kind, function(i)
		kind = i
		update()
	end)
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 56), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", { CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder }, grid)

	local function act(item)
		if waiting then
			return
		end
		waiting = true
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer("decor", item.name)
		end)
		waiting = false
		if ok and done then
			Kit.toast(string.format(T[info], item.name))
			changed(item.kind, info == "bought")
		else
			Kit.toast(ok and T[info] or T.wait)
		end
		update()
	end

	local cards = {}
	local function card(item)
		local tool = Decor.tool(item)
		local c = ItemStyle.card(grid, {
			tool = tool, size = 74, name = item.name, nameSize = ItemStyle.fit(item.name, CELL_W - 12, 13), nameHeight = 30, props = { Name = "Card", LayoutOrder = item.order },
			paint = ItemStyle.cardPaint(ACCENTS[item.order]),
		})
		tool:Destroy()
		c.price = ItemStyle.text(c.face, { Name = "Price", Text = "", TextSize = 18, Position = UDim2.fromOffset(2, 114), Size = UDim2.new(1, -4, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 }, 3)
		c.button = Kit.button(c.face, {
			name = "Act", text = "", textSize = 14, paint = I.Equip, holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.new(1, -12, 0, 42), ZIndex = 3 },
			onClick = function() act(item) end,
		})
		return c
	end

	update = function()
		balance.Text = string.format(T.money, NumberFormat.short(money))
		if not window.isOpen then
			return
		end
		for i, name in ipairs(Config.DecorKinds) do
			for _, item in ipairs(Config.Decor[name]) do
				local c = cards[item.name]
				if not c and i == kind then
					c = card(item)
					cards[item.name] = c
				end
				if c then
					c.frame.Visible = i == kind
					local own = item.price == 0 or Config.has(player:GetAttribute("Decor"), item.name)
					local chosen = player:GetAttribute(Config.DecorAttribute[name]) == item.name
					c.price.Text = item.price == 0 and T.free or "$" .. NumberFormat.short(item.price)
					c.price.TextColor3 = not own and money < item.price and RED or GREEN
					c.check.Visible = chosen
					c.select(chosen)
					c.button.label.Text = chosen and T.taken or own and T.take or money < item.price and T.expensive or T.buy
					c.button.setColor(chosen and P.Gray or own and P.Blue or money < item.price and I.Unequip or I.Equip)
				end
			end
		end
	end
	window.onOpen = update
	for _, name in ipairs({ "Decor", "DecorFence", "DecorFloor", "DecorFountain" }) do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	StatSource.watch(player, "Money", function(value)
		money = value or 0
		update()
	end)
	Layout.bind(function(info)
		local w = math.min(3 * (CELL_W + GAP) + 44, info.width / info.scale - 16)
		local h = math.min(2 * (CELL_H + GAP) + 130, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		grid.Size = UDim2.fromOffset(w - 24, h - 56 - 56 - 10)
		local columns = ItemStyle.columns(padding, w - 24, CELL_W, GAP)
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#Config.Decor.fence / columns) * (CELL_H + GAP) - GAP + 10)
		window.title.Size = UDim2.new(1, -222, 1, 0)
		window.title.TextSize = ItemStyle.fit(T.decorTitle, w - 226, 21, true)
		update()
	end)
	return window
end

return DecorWindow
