-- RobuxWindow: the shop for Robux: x2 money, x2 catch, weapons and packs of money (Config.Robux).
-- ONLY A PICTURE for now: a button shows a message, no purchase is opened, nothing is charged and nothing is given. For real
-- purchases every row needs a game pass or a developer product from the page of the game, MarketplaceService and
-- ProcessReceipt on the server.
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
local StatModel = require(Gui.Components:WaitForChild("StatModel"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P = Config.Text, Look.Paint
local short = NumberFormat.short
local CELL_W, CELL_H, GAP = 128, 178, 9
local YELLOW, GREEN = Color3.fromRGB(255, 222, 60), Color3.fromRGB(140, 255, 60)
local PAINT = {
	pass = { Color3.fromRGB(255, 214, 84), Color3.fromRGB(236, 128, 24) },
	weapon = { Color3.fromRGB(110, 176, 255), Color3.fromRGB(44, 88, 206) },
	money = { Color3.fromRGB(116, 222, 110), Color3.fromRGB(30, 138, 66) },
}

local RobuxWindow = {}

function RobuxWindow.create(gui)
	local window = Kit.window(gui, "Robux", T.robuxTitle, "robux", P.Yellow)
	local body = window.body
	local banner = Kit.box(body, { Name = "Banner", Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, 34) }, 3, 5)
	local hint = ItemStyle.text(banner, {
		Name = "Hint", Text = T.robuxHint, TextSize = 15, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center,
	}, 2.5)
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 52), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	local pack = 0
	for i, offer in ipairs(Config.Robux) do
		local _, face = Kit.plate("Frame", grid, { Name = "Offer" .. i, LayoutOrder = i }, { paint = PAINT[offer.kind], radius = 8 })
		local name = offer.name or "$" .. short(offer.money)
		ItemStyle.text(face, {
			Name = "What", Text = name, TextSize = offer.kind == "weapon" and 13 or 21, TextColor3 = offer.kind == "money" and GREEN or offer.kind == "pass" and YELLOW or Color3.new(1, 1, 1),
			TextWrapped = true, Position = UDim2.fromOffset(3, 5), Size = UDim2.new(1, -6, 0, 32), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
		}, 2.5)
		local box = Kit.make("Frame", {
			Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 38), Size = UDim2.fromOffset(66, 66), ZIndex = 2,
		}, face)
		local note = offer.note
		if offer.kind == "weapon" then
			local tool = Shop.Items:FindFirstChild(offer.name)
			if tool then
				ItemIcon(tool, 66, box)
			end
			note = string.format(T.robuxWeapon, short(Config.weapons[offer.name].power))
		elseif offer.kind == "money" then                         -- more money: a bigger picture
			pack = pack + 1
			local size = 40 + pack * 5
			local cash = Kit.make("Frame", { Name = "Cash", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size) }, box)
			StatModel("cash", size, cash)
			note = T.robuxMoney
		elseif offer.icon == "cash" then
			StatModel("cash", 66, box)
		else
			local icon = Icons.new(offer.icon, 60, box, nil, 3)
			icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		end
		ItemStyle.text(face, {
			Name = "Note", Text = note, TextSize = 13, Position = UDim2.fromOffset(3, 105), Size = UDim2.new(1, -6, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
		}, 2)
		if offer.hit then
			local tag = Kit.box(face, { Name = "Hit", BackgroundColor3 = Color3.fromRGB(232, 40, 60), BackgroundTransparency = 0, Position = UDim2.fromOffset(5, 40), Size = UDim2.fromOffset(38, 19), Rotation = -10, ZIndex = 4 }, 2.5, 5)
			ItemStyle.text(tag, { Name = "Text", Text = T.robuxHit, TextSize = 12, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 }, 1.5)
		end
		Kit.button(face, {
			name = "Buy", icon = "robux", iconSize = 24, iconLeft = 20, gap = 6, text = tostring(offer.price), textSize = 19, paint = P.Green,
			holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.new(1, -10, 0, 44), ZIndex = 3 },
			onClick = function()
				Kit.toast(T.robuxSoon)
			end,
		})
	end

	Layout.bind(function(info)
		local w = math.min(5 * (CELL_W + GAP) + 40, info.width / info.scale - 16)
		local h = math.min(2 * (CELL_H + GAP) + 130, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		grid.Size = UDim2.fromOffset(w - 24, h - 56 - 52 - 10)
		local columns = ItemStyle.columns(padding, w - 24, CELL_W, GAP)
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#Config.Robux / columns) * (CELL_H + GAP) - GAP + 10)
		window.title.TextSize = w < 430 and 16 or 23
		hint.TextSize = w < 430 and 12 or 15
	end)
	return window
end

return RobuxWindow
