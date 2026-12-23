-- SeasonWindow: the season pass. 20 levels, on the left the free prizes, on the right those of the golden pass; below are the ways to the
-- shop for coins and to the promo codes. Points, taken prizes and the pass are attributes of the player, the server counts them
-- (PlayerData.takeSeason). What is in the levels: Config.Season.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Buy = require(Shop:WaitForChild("Buy"))
local Prizes = require(Shop:WaitForChild("Prizes"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P, S = Config.Text, Look.Paint, Config.Season
local short = NumberFormat.short
local CENTER = Enum.TextXAlignment.Center
local WHITE, GREEN, YELLOW = Color3.new(1, 1, 1), Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 226, 80)
local ROW, TALL, GAP, MIDDLE = 66, 106, 7, 48     -- height of a level (TALL: on a narrow screen), between two of them, the place of its number
local FREE = { Color3.fromRGB(104, 178, 255), Color3.fromRGB(46, 92, 206) }
local GOLD = { Color3.fromRGB(255, 214, 84), Color3.fromRGB(228, 128, 20) }
local TAKEN = { Color3.fromRGB(120, 128, 150), Color3.fromRGB(74, 80, 100) }
local ICE = { Color3.fromRGB(126, 226, 255), Color3.fromRGB(40, 142, 232) }

local SeasonWindow = {}
SeasonWindow.PAINT = ICE

-- on: ready(shown) for the mark on the button, level(number) when a new level is reached, taken(prizes), coins(), code()
function SeasonWindow.create(gui, on)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Season", S.name, "snow", ICE)
	local body = window.body

	local banner = Kit.box(body, { Name = "Banner", Position = UDim2.fromOffset(16, 9), Size = UDim2.new(1, -32, 0, 30) }, 3, 5)
	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = WHITE, Size = UDim2.fromScale(0, 1) }, banner)
	Kit.corner(fill, 4)
	Kit.gradient(fill, Kit.paint(ICE))
	local levelText = ItemStyle.text(banner, { Name = "Level", Text = "", TextSize = 15, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.5, -10, 1, 0), ZIndex = 3 }, 2.5)
	local nextText = ItemStyle.text(banner, {
		Name = "Points", Text = "", TextSize = 14, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.new(0.5, -10, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3,
	}, 2.5)
	local hint = ItemStyle.text(body, { Name = "Hint", Text = "", TextSize = 12, Font = Look.Font.Bold, Position = UDim2.fromOffset(16, 41), Size = UDim2.new(1, -32, 0, 17), TextXAlignment = CENTER }, 1.5)

	-- the heads of the two columns; the right one is the button of the golden pass
	local freeHead = ItemStyle.text(body, { Name = "Free", Text = T.seasonFree, TextSize = 17, Position = UDim2.fromOffset(16, 60), Size = UDim2.new(0.5, -42, 0, 42), TextXAlignment = CENTER }, 2.5)
	local pass = Kit.button(body, {
		name = "Pass", text = "", paint = P.Yellow, holder = { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 60), Size = UDim2.new(0.5, -42, 0, 42) }, onClick = function() Buy.ask("Season") end,
	})
	local passName = ItemStyle.text(pass.face, { Name = "What", Text = T.seasonGold, TextSize = 14, TextWrapped = true, Size = UDim2.new(1, -78, 1, 0), TextXAlignment = CENTER, ZIndex = 3 }, 2.5)
	local coin = Icons.new("robux", 20, pass.face, nil, 2)
	coin.AnchorPoint, coin.Position, coin.ZIndex = Vector2.new(1, 0.5), UDim2.new(1, -50, 0.5, 0), 3
	local price = ItemStyle.text(pass.face, { Name = "Price", Text = tostring(S.price), TextSize = 16, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 0), Size = UDim2.new(0, 41, 1, 0), ZIndex = 3 }, 2.5)
	Buy.price(Config.SeasonPass, price)

	local list = Kit.make("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 107), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)

	local waiting, update = false, nil
	local function take(what)
		if waiting then
			return
		end
		waiting = true
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer("season", what)
		end)
		waiting = false
		if ok and done then
			on.taken(info)
			Kit.toast(#info == 1 and string.format(T.seasonGot, Config.prizeText(info[1], short)) or string.format(T.seasonGotMany, #info))
		else
			Kit.toast(ok and T[info] or T.wait)
		end
		update()
	end

	-- what: "free" or "gold"
	local function cell(row, level, what)
		local c = { level = level, what = what, prize = S.levels[level][what] }
		local frame, face, setPaint = Kit.plate("TextButton", row, {
			Name = what == "gold" and "Gold" or "Free", AnchorPoint = Vector2.new(what == "gold" and 1 or 0, 0), Position = UDim2.new(what == "gold" and 1 or 0, what == "gold" and -12 or 4, 0, 0),
			Size = UDim2.new(0.5, -MIDDLE / 2 - 8, 1, 0),
		}, { paint = what == "gold" and GOLD or FREE, radius = 7 })
		c.setPaint, c.line = setPaint, Kit.stroke(frame, 1, Look.Item.Selected, 3)
		c.box = Kit.make("Frame", { Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 5, 0.5, 0), Size = UDim2.fromOffset(46, 46), ZIndex = 2 }, face)
		c.name = ItemStyle.text(face, { Name = "Prize", Text = "", TextSize = 14, TextWrapped = true, Position = UDim2.fromOffset(55, 3), Size = UDim2.new(1, -60, 0, 34), TextTruncate = Enum.TextTruncate.None, ZIndex = 3 }, 2)
		c.state = ItemStyle.text(face, { Name = "State", Text = "", TextSize = 13, Position = UDim2.fromOffset(55, 38), Size = UDim2.new(1, -60, 0, 18), ZIndex = 3 }, 2)
		c.check = ItemStyle.check(face, UDim2.new(1, -4, 0, 4))
		frame.Activated:Connect(function()
			if c.now == "gold" then
				Buy.ask("Season")
			elseif c.now == "ready" then
				take({ level = level, gold = what == "gold" })
			else
				Kit.toast(c.now == "taken" and T.seasonTaken or string.format(T.seasonLocked, level))
			end
		end)
		return c
	end

	-- on a narrow screen the picture stands over the words
	local cells, numbers, rows, seen = {}, {}, {}, nil
	local narrow = false
	local function place()
		local tall = narrow and TALL or ROW
		for i, row in ipairs(rows) do
			row.Position, row.Size = UDim2.fromOffset(0, 3 + (i - 1) * (tall + GAP)), UDim2.new(1, 0, 0, tall)
		end
		for _, c in ipairs(cells) do
			c.box.AnchorPoint = Vector2.new(narrow and 0.5 or 0, narrow and 0 or 0.5)
			c.box.Position = narrow and UDim2.new(0.5, 0, 0, 4) or UDim2.new(0, 5, 0.5, 0)
			c.name.Position, c.name.Size = UDim2.fromOffset(narrow and 2 or 55, narrow and 49 or 3), UDim2.new(1, narrow and -4 or -60, 0, narrow and 30 or 34)
			c.state.Position, c.state.Size = UDim2.fromOffset(narrow and 2 or 55, narrow and 79 or 38), UDim2.new(1, narrow and -4 or -60, 0, 18)
			c.name.TextSize, c.state.TextSize = narrow and 12 or 14, narrow and 12 or 13
			for _, label in ipairs({ c.name, c.state }) do
				label.TextXAlignment = narrow and CENTER or Enum.TextXAlignment.Left
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, #S.levels * (tall + GAP) + 6)
	end
	local function build()
		for level = 1, #S.levels do
			local row = Kit.make("Frame", { Name = "Level" .. level, BackgroundTransparency = 1 }, list)
			rows[level] = row
			if level < #S.levels then                          -- the way from number to number
				Kit.make("Frame", { Name = "Way", BackgroundColor3 = Look.Colors.Ink, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, -4, 0.5, 0), Size = UDim2.new(0, 8, 1, GAP), ZIndex = 1 }, row)
			end
			local disc = Kit.make("Frame", { Name = "Number", BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -4, 0.5, 0), Size = UDim2.fromOffset(38, 38), ZIndex = 3 }, row)
			Kit.corner(disc, 19)
			Kit.stroke(disc, 0, Look.Colors.Ink, 3)
			local color = Kit.gradient(disc, Kit.paint(P.Gray))
			ItemStyle.text(disc, { Name = "Text", Text = tostring(level), TextSize = 17, Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER, ZIndex = 4 }, 2.5)
			numbers[level] = color
			table.insert(cells, cell(row, level, "free"))
			table.insert(cells, cell(row, level, "gold"))
		end
		place()
	end

	local known, last = nil, nil
	update = function()
		local points = player:GetAttribute("SeasonPoints")
		if not points then
			return                                               -- the progress is not loaded yet
		end
		local level, have, need = Config.seasonLevel(points)
		local owner = player:GetAttribute("SeasonGold") == true
		local ready = nil                                        -- the first level with a prize that waits
		for i = 1, level do
			if not Config.has(player:GetAttribute("SeasonFree"), i) or owner and not Config.has(player:GetAttribute("SeasonPaid"), i) then
				ready = ready or i
			end
		end
		on.ready(ready ~= nil)
		if known and level > known then
			on.level(level)
		end
		known = level
		if not window.isOpen then
			return
		end
		if #cells == 0 then
			build()
		end
		local key = tostring(player:GetAttribute("World")) .. "/" .. tostring(player:GetAttribute("Bars"))
		for _, c in ipairs(cells) do
			if key ~= seen then                                  -- the prizes depend on the open worlds and on the best bar
				local prize = Config.realPrize(c.prize, player)
				local text = Config.prizeText(prize, short)
				if text ~= c.name.Text then
					c.name.Text = text
					Prizes.picture(prize, 46, c.box)
				end
			end
			local gold = c.what == "gold"
			local now = Config.has(player:GetAttribute(gold and "SeasonPaid" or "SeasonFree"), c.level) and "taken" or gold and not owner and "gold" or c.level <= level and "ready" or "closed"
			if now ~= c.now then
				c.now = now
				c.setPaint(now == "taken" and TAKEN or gold and GOLD or FREE)
				c.line.Transparency = now == "ready" and 0 or 1
				c.check.Visible = now == "taken"
				c.state.Text = now == "taken" and T.dailyTaken or now == "ready" and T.seasonNow or now == "gold" and T.seasonPass or string.format(T.seasonAt, c.level)
				c.state.TextColor3 = now == "ready" and GREEN or now == "gold" and YELLOW or WHITE
			end
		end
		seen = key
		for i, color in ipairs(numbers) do
			color.Color = Kit.paint(i <= level and P.Green or P.Gray)
		end
		levelText.Text = string.format(T.seasonLevel, level, #S.levels)
		nextText.Text = need and string.format(T.seasonNext, have, need) or T.seasonFull
		fill.Size = UDim2.fromScale(need and have / need or 1, 1)
		fill.Visible = not need or have > need * 0.02
		local left = Config.seasonLeft(Workspace:GetServerTimeNow())
		hint.Text = not left and T.seasonHow or left <= 0 and T.seasonOver or string.format(T.seasonEnds, string.format(T.seasonDays, math.floor(left / 86400), math.floor(left / 3600) % 24))
		price.Visible, coin.Visible = not owner, not owner
		passName.Text = owner and T.seasonGold .. ": " .. T.robuxMine or T.seasonGold
		passName.Size = UDim2.new(1, owner and 0 or -78, 1, 0)
		pass.setColor(owner and P.Green or P.Yellow)
		last = ready or math.min(level + 1, #S.levels)
	end

	-- the buttons below
	for i, b in ipairs({
		{ "All", T.seasonAll, P.Green, nil, function() take({ all = true }) end }, { "Coins", T.coinsButton, P.Yellow, "coin", on.coins }, { "Code", T.codeButton, P.Purple, "gift", on.code },
	}) do
		local wide = { 0.38, 0.33, 0.29 }
		local x = i == 1 and 0 or i == 2 and wide[1] or wide[1] + wide[2]
		b.button = Kit.button(body, {
			name = b[1], text = b[2], textSize = 15, icon = b[4], iconSize = 24, iconLeft = 7, gap = 4, paint = b[3],
			holder = { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(x, i == 1 and 16 or 5, 1, -9), Size = UDim2.new(wide[i], i == 2 and -10 or -21, 0, 46) }, onClick = b[5],
		})
		SeasonWindow[b[1]] = b.button
	end
	local buttons = { SeasonWindow.All, SeasonWindow.Coins, SeasonWindow.Code }

	window.onOpen = function()
		update()
		list.CanvasPosition = Vector2.new(0, math.max(0, ((last or 1) - 1) * ((narrow and TALL or ROW) + GAP)))
	end
	for _, name in ipairs({ "SeasonPoints", "SeasonFree", "SeasonPaid", "SeasonGold", "World", "Bars" }) do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	Layout.bind(function(info)
		local w = math.min(560, info.width / info.scale - 16)
		local h = math.min(520, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		local up = h < 400 and 16 or 0                          -- a low screen: no hint, more place for the levels
		hint.Visible = up == 0
		freeHead.Position, pass.holder.Position = UDim2.fromOffset(16, 60 - up), UDim2.new(1, -16, 0, 60 - up)
		list.Position = UDim2.fromOffset(12, 107 - up)
		list.Size = UDim2.fromOffset(w - 24, h - 56 - 107 + up - 62)
		narrow = w < 430
		place()
		window.title.TextSize = narrow and 17 or 23
		levelText.TextSize, nextText.TextSize, hint.TextSize = narrow and 12 or 15, narrow and 11 or 14, narrow and 9.5 or 12
		passName.TextSize, freeHead.TextSize = narrow and 10 or 14, narrow and 14 or 17
		for i, b in ipairs(buttons) do
			b.label.TextSize = narrow and (i == 1 and 11.5 or 10.5) or 15
			if b.icon then
				b.icon.Visible = not narrow
				b.label.Position, b.label.Size = UDim2.fromOffset(narrow and 3 or 35, 0), UDim2.new(1, narrow and -6 or -39, 1, 0)
				b.label.TextXAlignment = narrow and CENTER or Enum.TextXAlignment.Left
			end
		end
	end)
	update()
	return window
end

return SeasonWindow
