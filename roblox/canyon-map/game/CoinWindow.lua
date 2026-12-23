-- CoinWindow: the shop for coins (Config.CoinShop): bonuses, a spin, a golden hour for the whole server, golden pets. Coins cannot be bought.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Prizes = require(Shop:WaitForChild("Prizes"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P = Config.Text, Look.Paint
local short = NumberFormat.short
local CENTER = Enum.TextXAlignment.Center
local CELL_W, CELL_H, GAP = 134, 186, 9
local PAINT = {
	boost = { Color3.fromRGB(116, 222, 110), Color3.fromRGB(30, 138, 66) },
	spins = { Color3.fromRGB(110, 176, 255), Color3.fromRGB(44, 88, 206) },
	rush = { Color3.fromRGB(255, 140, 214), Color3.fromRGB(190, 48, 150) },
	pet = { Color3.fromRGB(178, 132, 255), Color3.fromRGB(98, 52, 196) },
}

local CoinWindow = {}

-- onBought(prize)
function CoinWindow.create(gui, onBought)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Coins", T.coinsTitle, "coin", P.Yellow)
	local body = window.body
	local banner = Kit.box(body, { Name = "Banner", Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, 42) }, 3, 5)
	local balance = ItemStyle.text(banner, { Name = "Balance", Text = "", TextSize = 17, TextColor3 = Color3.fromRGB(255, 222, 60), Position = UDim2.fromOffset(8, 2), Size = UDim2.new(1, -16, 0, 21), TextXAlignment = CENTER }, 2.5)
	local hint = ItemStyle.text(banner, { Name = "Hint", Text = T.coinsHint, TextSize = 12, Font = Look.Font.Bold, Position = UDim2.fromOffset(4, 23), Size = UDim2.new(1, -8, 0, 16), TextXAlignment = CENTER }, 1.5)
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 60), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", { CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder }, grid)

	local waiting = false
	local function buy(index)
		if waiting then
			return
		end
		waiting = true
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer("coins", index)
		end)
		waiting = false
		if ok and done then
			onBought(info)
			if info.kind ~= "rush" then                        -- the golden hour is told to everybody
				Kit.toast(string.format(T.seasonGot, Config.prizeText(info, short)))
			end
		else
			Kit.toast(ok and T[info] or T.wait)
		end
	end

	local cards = {}
	for i, item in ipairs(Config.CoinShop) do
		local _, face = Kit.plate("Frame", grid, { Name = "Offer" .. i, LayoutOrder = i }, { paint = PAINT[item.kind], radius = 8 })
		local c = { item = item }
		c.name = ItemStyle.text(face, { Name = "What", Text = "", TextSize = 15, TextWrapped = true, Position = UDim2.fromOffset(3, 4), Size = UDim2.new(1, -6, 0, 36), TextXAlignment = CENTER, ZIndex = 3 }, 2.5)
		c.box = Kit.make("Frame", { Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 41), Size = UDim2.fromOffset(68, 68), ZIndex = 2 }, face)
		ItemStyle.text(face, { Name = "Note", Text = T.coinNotes[item.kind], TextSize = 10, TextWrapped = true, Position = UDim2.fromOffset(3, 109), Size = UDim2.new(1, -6, 0, 26), TextXAlignment = CENTER, ZIndex = 3 }, 1.8)
		c.button = Kit.button(face, {
			name = "Buy", icon = "coin", iconSize = 25, iconLeft = 29, gap = 6, text = tostring(item.price), textSize = 19, paint = P.Gray,
			holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.new(1, -10, 0, 44), ZIndex = 3 }, onClick = function() buy(i) end,
		})
		cards[i] = c
	end

	local function update()
		if not window.isOpen then
			return
		end
		local coins = player:GetAttribute("Coins") or 0
		balance.Text = string.format(T.coinsWord, short(coins))
		for _, c in ipairs(cards) do
			local prize = Config.realPrize(c.item, player)
			local text = string.gsub(string.gsub(Config.prizeText(prize, short), " на (%d+ мин)", "\n%1"), ": (%d+ мин)", "\n%1")      -- the time on its own line
			if text ~= c.name.Text then
				c.name.Text = text
				Prizes.picture(prize, 68, c.box)
			end
			c.button.setColor(coins >= c.item.price and P.Green or P.Gray)
		end
	end
	window.onOpen = update
	for _, name in ipairs({ "Coins", "World" }) do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	Layout.bind(function(info)
		local w = math.min(3 * (CELL_W + GAP) + 44, info.width / info.scale - 16)
		local h = math.min(2 * (CELL_H + GAP) + 140, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		grid.Size = UDim2.fromOffset(w - 24, h - 56 - 60 - 10)
		local columns = ItemStyle.columns(padding, w - 24, CELL_W, GAP)
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#Config.CoinShop / columns) * (CELL_H + GAP) - GAP + 10)
		hint.TextSize = w < 430 and 8.5 or 12
	end)
	return window
end

return CoinWindow
