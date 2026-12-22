-- PetsWindow: pets that live in the pen of the player and what they earn together.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local T = Config.Text
local short = NumberFormat.short
local CELL_W, CELL_H, GAP = 118, 146, 9

local PetsWindow = {}

function PetsWindow.create(gui)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Pets", "", "paw", Look.Paint.Orange)
	local body = window.body

	local banner = Kit.box(body, { Name = "Banner", Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, 34) }, 3, 5)
	local income = ItemStyle.text(banner, {
		Name = "Income", Text = "", TextSize = 16, TextColor3 = Color3.fromRGB(140, 255, 60), Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 52), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	local empty = Kit.make("Frame", { Name = "Empty", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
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
	local columns = 4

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
			if a.pet.power ~= b.pet.power then
				return a.pet.power > b.pet.power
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
					props = { Name = "Pet" },
				})
				tool:Destroy()
				cards[entry.object] = c
			end
			c.frame.LayoutOrder = i
		end
		local parts = {}
		if gives.Money > 0 then
			table.insert(parts, string.format(T.incomeMoney, short(gives.Money)))
		end
		if gives.Strength > 0 then
			table.insert(parts, string.format(T.incomeStrength, short(gives.Strength)))
		end
		window.title.Text = string.format(T.petsTitle, #list, Config.PenPlaces)
		income.Text = string.format(T.petsIncome, table.concat(parts, "   "))
		empty.Visible = #list == 0
		grid.Visible, banner.Visible = #list > 0, #list > 0
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#list / columns) * (CELL_H + GAP) - GAP + 10)
	end
	window.onOpen = update
	task.spawn(function()
		local folder = player:WaitForChild("Pets", 30)
		if folder then
			folder.ChildAdded:Connect(update)
			folder.ChildRemoved:Connect(update)
		end
	end)
	Layout.bind(function(info)
		local w = math.min(548, info.width / info.scale - 16)
		local h = math.min(446, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		grid.Size = UDim2.fromOffset(w - 24, h - 56 - 52 - 10)
		columns = ItemStyle.columns(padding, w - 24, CELL_W, GAP)
		window.title.TextSize = w < 430 and 15 or 21
		update()
	end)
	return window
end

return PetsWindow
