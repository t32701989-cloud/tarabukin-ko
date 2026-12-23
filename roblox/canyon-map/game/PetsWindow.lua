-- PetsWindow: pets that live in the pen of the player and what they earn together. A click on a pet: it runs beside the player.
-- From here open the exchange, the decorations of the pen and the rebirth.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P = Config.Text, Look.Paint
local short = NumberFormat.short
local CELL_W, CELL_H, GAP = 118, 146, 9

local PetsWindow = {}

-- on: trade(), decor(), rebirth(), follow(object)
function PetsWindow.create(gui, on)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Pets", "", "paw", Look.Paint.Orange)
	local body = window.body

	local banner = Kit.box(body, { Name = "Banner", Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, 34) }, 3, 5)
	local income = ItemStyle.text(banner, {
		Name = "Income", Text = "", TextSize = 16, TextColor3 = Color3.fromRGB(140, 255, 60), Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local more = {}
	for i, b in ipairs({ { "Trade", T.tradeButton, "swap", P.Blue, on.trade }, { "Decor", T.decorButton, "fence", P.Green, on.decor }, { "Rebirth", T.rebirthButton, "star", P.Purple, on.rebirth } }) do
		more[i] = Kit.button(body, { name = b[1], text = b[2], textSize = 15, icon = b[3], iconSize = 26, iconLeft = 7, gap = 5, paint = b[4], holder = {}, onClick = b[5] })
	end
	local ready = ItemStyle.text(more[3].holder, {
		Name = "Alert", Text = "!", TextSize = 26, TextColor3 = Color3.fromRGB(255, 222, 60), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(20, 28),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Visible = false,
	}, 3)
	local hint = ItemStyle.text(body, { Name = "FollowHint", Text = T.petsHint, TextSize = 13, Font = Look.Font.Bold, Position = UDim2.fromOffset(20, 97), Size = UDim2.new(1, -40, 0, 18), TextXAlignment = Enum.TextXAlignment.Center })
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 118), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	local empty = Kit.make("Frame", { Name = "Empty", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 1, -56), Visible = false }, body)
	local icon = Icons.new("paw", 76, empty, nil, 4)
	icon.AnchorPoint = Vector2.new(0.5, 1)
	icon.Position = UDim2.new(0.5, 0, 0.5, -10)
	ItemStyle.text(empty, {
		Name = "Title", Text = T.petsNone, TextSize = 18, Position = UDim2.new(0, 20, 0.5, 0), Size = UDim2.new(1, -40, 0, 26), TextXAlignment = Enum.TextXAlignment.Center,
	})
	ItemStyle.text(empty, {
		Name = "Hint", Text = T.petsNoneHint, TextSize = 14, Font = Look.Font.Bold, TextWrapped = true, Position = UDim2.new(0, 24, 0.5, 30), Size = UDim2.new(1, -48, 0, 54),
		TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top,
	})

	local cards = {}                                         -- object in player.Pets -> card
	local columns, low, bannerWidth = 4, false, 400

	local function update()
		if not window.isOpen then
			return
		end
		local folder = player:FindFirstChild("Pets")
		local list, present = {}, {}
		local gives = { Money = 0, Strength = 0 }
		for _, object in ipairs(folder and folder:GetChildren() or {}) do
			local pet = Config.petByName[object.Name]
			if pet then
				table.insert(list, { object = object, pet = pet })
				present[object] = true
				gives[pet.gives] = gives[pet.gives] + pet.income
			end
		end
		table.sort(list, function(a, b)                      -- the strongest first
			if a.pet.power ~= b.pet.power or a.pet.income ~= b.pet.income then
				return Config.better(a.pet, b.pet)
			end
			return (a.object:GetAttribute("Slot") or 0) < (b.object:GetAttribute("Slot") or 0)
		end)
		for object, c in pairs(cards) do
			if not present[object] then
				c.frame:Destroy()
				cards[object] = nil
			end
		end
		for i, entry in ipairs(list) do
			local c = cards[entry.object]
			if not c then
				local pet = entry.pet
				local tool = PetModel.tool(pet)
				c = ItemStyle.card(grid, {
					tool = tool, size = 88, name = pet.name, nameSize = ItemStyle.fit(pet.name, CELL_W - 14, 13), nameHeight = 30, info = Config.income(pet, short),
					props = { Name = "Pet" }, class = "TextButton",
				})
				tool:Destroy()
				if pet.shiny > 0 then
					c.name.TextColor3 = Config.petColor(pet)
				end
				c.near = ItemStyle.text(c.face, {
					Name = "Near", Text = T.followMark, TextSize = 12, TextColor3 = Color3.fromRGB(140, 255, 60), Position = UDim2.fromOffset(5, 3), Size = UDim2.new(1, -30, 0, 16), ZIndex = 4, Visible = false,
				}, 2.5)
				local object = entry.object
				c.frame.Activated:Connect(function() on.follow(object) end)
				cards[entry.object] = c
			end
			c.frame.LayoutOrder = i
			local near = entry.object:GetAttribute("Slot") == player:GetAttribute("Follow")
			c.near.Visible = near
			c.select(near)
		end
		local parts = {}
		local now = Workspace:GetServerTimeNow()
		gives.Money, gives.Strength = gives.Money * Config.boost(player, "Money", now), gives.Strength * Config.boost(player, "Strength", now)
		if gives.Money > 0 then
			table.insert(parts, string.format(T.incomeMoney, short(gives.Money)))
		end
		if gives.Strength > 0 then
			table.insert(parts, string.format(T.incomeStrength, short(gives.Strength)))
		end
		window.title.Text = string.format(T.petsTitle, #list, Config.PenPlaces)
		local why = {}
		if (player:GetAttribute("Rebirths") or 0) > 0 then
			table.insert(why, string.format(T.petsAll, player:GetAttribute("Rebirths") + 1))
		end
		if Config.friends(player) > 1 then
			table.insert(why, string.format(T.petsFriends, math.floor(Config.friends(player) * 100 - 99.5)))
		end
		income.Text = string.format(T.petsIncome, table.concat(parts, "   ")) .. (#why > 0 and "  (" .. table.concat(why, ", ") .. ")" or "")
		income.TextSize = ItemStyle.fit(income.Text, bannerWidth - 24, 16, true)
		ready.Visible = (player:GetAttribute("World") or 1) > #Config.Quests
		empty.Visible = #list == 0
		grid.Visible, banner.Visible, hint.Visible = #list > 0, #list > 0, #list > 0 and not low
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#list / columns) * (CELL_H + GAP) - GAP + 10)
	end
	window.onOpen = update
	for _, name in ipairs({ "Follow", "Rebirths", "Friends", "World", "BoostMoney", "BoostStrength" }) do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	task.spawn(function()
		local folder = player:WaitForChild("Pets", 30)
		if folder then
			folder.ChildAdded:Connect(update)
			folder.ChildRemoved:Connect(update)
		end
	end)
	Layout.bind(function(info)
		local w = math.min(548, info.width / info.scale - 16)
		local h = math.min(506, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		low, bannerWidth = h < 380, w - 40
		local top = low and 98 or 118
		grid.Position = UDim2.fromOffset(12, top)
		grid.Size = UDim2.fromOffset(w - 24, h - 56 - top - 10)
		local slim = w < 430
		local one = (w - 40 - 16) / 3
		local x = 20
		for i, b in ipairs(more) do
			local wide = slim and one + ({ -18, -8, 26 })[i] or one
			b.holder.Position, b.holder.Size = UDim2.fromOffset(x, 50), UDim2.fromOffset(wide, 44)
			b.icon.Visible = not slim
			b.label.Position, b.label.Size = UDim2.fromOffset(slim and 3 or 37, 0), UDim2.new(1, slim and -6 or -40, 1, 0)
			b.label.TextXAlignment = slim and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
			b.label.TextSize = slim and 13 or 14
			x = x + wide + 8
		end
		columns = ItemStyle.columns(padding, w - 24, CELL_W, GAP)
		window.title.TextSize = w < 430 and 15 or 21
		update()
	end)
	return window
end

return PetsWindow
