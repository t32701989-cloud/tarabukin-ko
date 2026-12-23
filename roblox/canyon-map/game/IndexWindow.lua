-- IndexWindow: all pets of the canyon, eight on a page, a page for every world. Caught pets are bright and marked, others
-- are dark. The list of caught kinds is the attribute Album, it belongs to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T = Config.Text
local CELL_W, CELL_H, GAP = 118, 146, 9
local WORLDS = #Config.petsOfWorld

local IndexWindow = {}

function IndexWindow.create(gui)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Index", "", "book", Look.Paint.Blue)
	local body = window.body
	local page = 1

	local bar = Kit.make("Frame", { Name = "World", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 44) }, body)
	local name = ItemStyle.text(bar, {
		Name = "WorldName", Text = "", TextSize = 18, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -174, 1, 0),
	}, 2.5)
	local count = ItemStyle.text(bar, {
		Name = "Count", Text = "", TextSize = 18, TextColor3 = Look.Item.Selected, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -54, 0, 0),
		Size = UDim2.new(0, 64, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
	}, 2.5)
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 56), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	local nameWidth = 300
	local cards = {}
	local drawn = nil                                        -- the page whose cards exist now

	local function update()
		if not window.isOpen then
			return
		end
		if drawn ~= page then
			drawn = page
			for _, c in ipairs(cards) do
				c.frame:Destroy()
			end
			cards = {}
			for i, pet in ipairs(Config.petsOfWorld[page]) do
				local tool = PetModel.tool(pet)
				local c = ItemStyle.card(grid, {
					tool = tool, size = 88, name = pet.name, nameSize = ItemStyle.fit(pet.name, CELL_W - 14, 13), nameHeight = 30,
					info = string.format(T.petInfo, NumberFormat.short(pet.power)), props = { Name = "Pet" .. i, LayoutOrder = i },
				})
				tool:Destroy()
				c.shiny = {}
				for k, shine in ipairs(Config.Shiny) do            -- which shining ones of this kind the player has had
					c.shiny[k] = ItemStyle.text(c.face, {
						Name = "Shiny" .. k, Text = shine.mark, TextSize = 15, TextColor3 = shine.color, Position = UDim2.fromOffset(5, 3 + (k - 1) * 17), Size = UDim2.fromOffset(40, 18), ZIndex = 4, Visible = false,
					}, 2.5)
				end
				c.pet, c.paint = pet, ItemStyle.cardPaint(Config.Rarity[pet.rarity].color)
				cards[i] = c
			end
		end
		local album = player:GetAttribute("Album")
		for _, c in ipairs(cards) do
			local caught = Config.inAlbum(album, c.pet.name)
			c.check.Visible = caught
			for k, star in ipairs(c.shiny) do
				star.Visible = Config.inAlbum(player:GetAttribute("Shinies"), Config.variant(c.pet, k).name)
			end
			c.icon.ImageColor3 = caught and Color3.new(1, 1, 1) or Color3.fromRGB(30, 32, 44)
			c.setPaint(c.paint, caught and 0 or -0.45)
			c.name.TextColor3 = caught and Look.Colors.Text or Color3.fromRGB(176, 182, 200)
		end
		local all = 0
		for world = 1, WORLDS do
			all = all + Config.kindsCaught(album, world)
		end
		window.title.Text = string.format(T.indexTitle, all, #Config.Pets)
		name.Text = string.format(T.indexWorld, page, MapConfig.Worlds[page].name)
		name.TextSize = ItemStyle.fit(name.Text, nameWidth, 18, true)
		count.Text = string.format(T.indexCount, Config.kindsCaught(album, page), #Config.petsOfWorld[page])
	end

	local function turn(step)
		page = (page - 1 + step) % WORLDS + 1
		grid.CanvasPosition = Vector2.new(0, 0)
		update()
	end
	Kit.button(bar, {
		name = "Back", icon = "left", iconSize = 24, paint = Look.Paint.Orange, onClick = function() turn(-1) end,
		holder = { Size = UDim2.fromOffset(44, 44) },
	})
	Kit.button(bar, {
		name = "Next", icon = "right", iconSize = 24, paint = Look.Paint.Orange, onClick = function() turn(1) end,
		holder = { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(44, 44) },
	})

	window.onOpen = function()                               -- starts with the world of the quest
		page = math.min(player:GetAttribute("World") or 1, WORLDS)
		update()
	end
	player:GetAttributeChangedSignal("Album"):Connect(update)
	player:GetAttributeChangedSignal("Shinies"):Connect(update)
	Layout.bind(function(info)
		local w = math.min(548, info.width / info.scale - 16)
		local h = math.min(446, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		grid.Size = UDim2.fromOffset(w - 24, h - 56 - 56 - 10)
		local columns = ItemStyle.columns(padding, w - 24, CELL_W, GAP)
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(8 / columns) * (CELL_H + GAP) - GAP + 10)
		nameWidth = w - 32 - 174
		update()
	end)
	return window
end

return IndexWindow
