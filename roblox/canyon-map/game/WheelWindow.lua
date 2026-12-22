-- WheelWindow: the wheel of fortune. The server chooses the prize (PlayerData.spin), the window only turns the wheel to it.
-- Next to the wheel stand the time of the next free spin, the packs of spins for Robux and the chance of every field: players
-- have to see the chances before they pay.
-- The wheel is drawn from Frames: a field is five bars from the middle to the rim, their edges are covered by thin lines.
local MarketplaceService = game:GetService("MarketplaceService")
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
local ItemIcon = require(Gui:WaitForChild("Components"):WaitForChild("ItemIcon"))
local ItemStyle = require(Gui.Components:WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P = Config.Text, Look.Paint
local short = NumberFormat.short
local CENTER = Enum.TextXAlignment.Center
local WHITE, INK = Color3.new(1, 1, 1), Look.Colors.Ink
local GREEN, YELLOW = Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 222, 60)
local GOLD, GOLD_DARK = Color3.fromRGB(255, 204, 72), Color3.fromRGB(196, 118, 22)

local SIZE = 400                 -- the wheel is drawn in this size and scaled as a whole
local RADIUS = 178
local FIELDS = #Config.Wheel
local STEP = 360 / FIELDS
local TURNS = 6

local WheelWindow = {}

-- 65 -> "1:05", 3700 -> "1:01:40"
local function clock(seconds)
	seconds = math.max(0, math.ceil(seconds))
	local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
	return h > 0 and string.format("%d:%02d:%02d", h, m, s) or string.format("%d:%02d", m, s)
end

-- a place on the wheel: angle in degrees from the top, clockwise; far from the middle, aside of this line
local function spot(angle, far, aside)
	local a = math.rad(angle)
	return UDim2.fromOffset(SIZE / 2 + math.sin(a) * far + math.cos(a) * (aside or 0), SIZE / 2 - math.cos(a) * far + math.sin(a) * (aside or 0))
end

local function bar(parent, name, color, angle, from, to, width, aside, order)
	local f = Kit.make("Frame", {
		Name = name, BackgroundColor3 = color, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = spot(angle, (from + to) / 2, aside),
		Size = UDim2.fromOffset(width, to - from), Rotation = angle, ZIndex = order,
	}, parent)
	Kit.corner(f, 2)
	return f
end

local function disc(parent, name, size, color, order)
	local f = Kit.make("Frame", {
		Name = name, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = order,
	}, parent)
	Kit.corner(f, size)
	return f
end

local function drawIcon(name, size, box, ink)
	local icon = Icons.new(name, size, box, nil, ink)
	icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
end

-- the picture of a prize fills this box
local function picture(prize, size, box)
	box:ClearAllChildren()
	if prize.kind == "money" then
		drawIcon("cash", size, box, size / 16)
	elseif prize.kind == "strength" then
		drawIcon("dumbbell", size, box, size / 16)
	elseif prize.kind == "boost" then
		drawIcon(prize.stat == "Money" and "coins" or "bolt", size * 0.94, box, size / 16)
	elseif prize.kind == "pet" then
		local pet = Config.petByName[prize.name]
		if pet then
			local tool = PetModel.tool(pet)
			ItemIcon(tool, size, box)
			tool:Destroy()
		end
	else
		local tool = Shop.Items:FindFirstChild(prize.name)
		if tool then
			ItemIcon(tool, size, box)
		end
	end
end

-- on: button(text, ready) for the button on the screen, ready() when the free spin has come, spun() when the wheel stands still, tick() when a line passes the pointer
function WheelWindow.create(gui, on)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Wheel", T.wheelTitle, "wheel", P.Yellow)
	local body = window.body

	-- ---------------------------------------------------------------- the wheel
	local stand = Kit.make("Frame", { Name = "Stand", BackgroundTransparency = 1 }, body)
	local standScale = Kit.make("UIScale", {}, stand)
	stand.Size = UDim2.fromOffset(SIZE, SIZE)
	disc(stand, "Shadow", 396, INK, 1)
	disc(stand, "Rim", 386, GOLD_DARK, 2)
	Kit.gradient(disc(stand, "RimLight", 376, WHITE, 3), ColorSequence.new(Color3.fromRGB(255, 232, 130), Color3.fromRGB(240, 156, 36)))
	disc(stand, "Edge", RADIUS * 2 + 3, INK, 4)
	local wheel = Kit.make("Frame", { Name = "Disc", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, stand)
	local pictures, labels = {}, {}
	for i, field in ipairs(Config.Wheel) do
		local angle, half = (i - 1) * STEP, STEP / 2
		for _, b in ipairs({ { -half, 40, 14 }, { half, 40, -14 }, { 0, 48, 0 }, { -7, 73, 0 }, { 7, 73, 0 } }) do
			bar(wheel, "Field" .. i, field.color, angle + b[1], b[2], RADIUS, 28, b[3], 1)
		end
		bar(wheel, "Line" .. i, INK, angle + half, 30, RADIUS, 4, 0, 3)
		local box = Kit.make("Frame", {
			Name = "Picture" .. i, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = spot(angle, 105), Size = UDim2.fromOffset(56, 56), Rotation = angle, ZIndex = 4,
		}, wheel)
		pictures[i] = box
		labels[i] = ItemStyle.text(wheel, {
			Name = "Label" .. i, Text = "", TextSize = 19, AnchorPoint = Vector2.new(0.5, 0.5), Position = spot(angle, 150), Size = UDim2.fromOffset(110, 24), Rotation = angle, TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = CENTER, ZIndex = 5,
		}, 2.5)
	end
	local bulbs = {}
	for i = 1, 20 do
		local b = disc(stand, "Bulb", 9, WHITE, 6)
		b.Position = spot((i - 0.5) * 18, 185.5)
		bulbs[i] = b
	end
	disc(stand, "Hub", 88, INK, 7)
	Kit.gradient(disc(stand, "HubRim", 80, WHITE, 8), ColorSequence.new(Color3.fromRGB(255, 232, 130), Color3.fromRGB(236, 150, 34)))
	Kit.gradient(disc(stand, "HubFace", 62, WHITE, 9), ColorSequence.new(Color3.fromRGB(255, 92, 84), Color3.fromRGB(196, 26, 40)))
	drawIcon("clover", 40, disc(stand, "HubIcon", 40, INK, 10), 3)
	stand.HubIcon.BackgroundTransparency = 1
	-- the pointer turns around its upper end
	local pointer = Kit.make("Frame", { Name = "Pointer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(SIZE / 2, 3), Size = UDim2.fromOffset(80, 80), ZIndex = 11 }, stand)
	for _, s in ipairs({ { INK, 33, 12, 1 }, { INK, 40, 0, 2 }, { WHITE, 23, 12, 3 }, { WHITE, 29, 0, 4 } }) do
		local tip = s[3] > 0
		local f = Kit.make("Frame", {
			Name = tip and "Tip" or "Head", BackgroundColor3 = s[1], AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, s[3]), Size = UDim2.fromOffset(s[2], s[2]),
			Rotation = tip and 45 or 0, ZIndex = s[4],
		}, pointer)
		Kit.corner(f, tip and 5 or 30)
		if s[1] == WHITE then
			f.BackgroundColor3 = Color3.fromRGB(240, 52, 56)
		end
	end
	Kit.corner(Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.fromRGB(255, 176, 160), Position = UDim2.fromOffset(32, 31), Size = UDim2.fromOffset(9, 7), ZIndex = 5 }, pointer), 4)

	-- ---------------------------------------------------------------- the column next to it
	local banner = Kit.box(body, { Name = "Banner" }, 3, 5)
	local status = ItemStyle.text(banner, { Name = "Status", Text = "", TextSize = 15, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), TextXAlignment = CENTER, ZIndex = 3 }, 2.5)
	local start = nil
	local spinButton = Kit.button(body, {
		name = "Spin", text = T.wheelSpin, textSize = 25, textInk = 3.5, paint = P.Green, holder = {}, onClick = function()
			start()
		end,
	})
	local packs = Kit.make("Frame", { Name = "Packs", BackgroundTransparency = 1 }, body)
	local closed = ItemStyle.text(packs, { Name = "Closed", Text = T.wheelNoBuy, TextSize = 13, TextWrapped = true, Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER, Visible = false }, 2)
	local packButtons = {}
	for i, pack in ipairs(Config.Spins) do
		local b = Kit.button(packs, {
			name = "Pack" .. i, text = "", paint = P.Yellow,
			holder = { Position = UDim2.new((i - 1) / #Config.Spins, i == 1 and 0 or 4, 0, 0), Size = UDim2.new(1 / #Config.Spins, i == 1 and -4 or i == #Config.Spins and -4 or -8, 1, 0) },
			onClick = function()
				if pack.product == 0 then
					Kit.toast(T.robuxSoon)
				else
					MarketplaceService:PromptProductPurchase(player, pack.product)
				end
			end,
		})
		ItemStyle.text(b.face, { Name = "Count", Text = "+" .. pack.spins, TextSize = 20, TextTruncate = Enum.TextTruncate.None, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.43, 0), Size = UDim2.fromScale(0.43, 1), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 }, 3)
		local coin = Icons.new("robux", 19, b.face, nil, 2)
		coin.AnchorPoint, coin.Position, coin.ZIndex = Vector2.new(0, 0.5), UDim2.new(0.43, 5, 0.5, 0), 3
		local price = ItemStyle.text(b.face, { Name = "Price", Text = tostring(pack.price), TextSize = 15, TextTruncate = Enum.TextTruncate.None, Position = UDim2.new(0.43, 26, 0, 0), Size = UDim2.new(0.57, -26, 1, 0), ZIndex = 3 }, 2.5)
		packButtons[i] = b
		if pack.product ~= 0 then
			task.spawn(function()                             -- the real price from the page of the game
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfo(pack.product, Enum.InfoType.Product)
				end)
				if ok and info and info.PriceInRobux then
					price.Text = tostring(info.PriceInRobux)
				end
			end)
		end
	end
	local list = Kit.make("ScrollingFrame", {
		Name = "Chances", BackgroundTransparency = 1, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local rows = {}
	for i, field in ipairs(Config.Wheel) do
		local row = Kit.make("Frame", { Name = "Row" .. i, BackgroundTransparency = 1 }, list)
		local dot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = field.color, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(11, 11) }, row)
		Kit.corner(dot, 6)
		Kit.stroke(dot, 0, INK, 2)
		local name = ItemStyle.text(row, { Name = "Prize", Text = "", TextSize = 13, Position = UDim2.fromOffset(21, 0), Size = UDim2.new(1, -56, 1, 0), TextTruncate = Enum.TextTruncate.None }, 2)
		ItemStyle.text(row, {
			Name = "Chance", Text = field.chance .. "%", TextSize = 13, TextColor3 = YELLOW, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0), Size = UDim2.fromOffset(38, 18),
			TextXAlignment = Enum.TextXAlignment.Right,
		}, 2)
		rows[i] = { frame = row, name = name }
	end

	-- ---------------------------------------------------------------- the prize over everything
	local prizeBox = Kit.make("TextButton", { Name = "Prize", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(10, 10, 22), BackgroundTransparency = 0.18, Position = UDim2.fromOffset(5, 1), Size = UDim2.new(1, -10, 1, -6), Visible = false, ZIndex = 20 }, body)
	Kit.corner(prizeBox, 5)
	local paper = {}
	for i = 1, 26 do
		local colors = { P.Red[1], YELLOW, GREEN, Color3.fromRGB(84, 190, 255), Color3.fromRGB(214, 132, 255) }
		local f = Kit.make("Frame", { Name = "Paper", BackgroundColor3 = colors[i % 5 + 1], Size = UDim2.fromOffset(9, 14), ZIndex = 1 }, prizeBox)
		Kit.corner(f, 2)
		paper[i] = { frame = f, x = (i * 0.381966) % 1, late = (i * 0.6180) % 1, speed = 0.34 + (i % 5) * 0.05, turn = 120 + i * 17 }
	end
	local card = Kit.make("Frame", { Name = "Card", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 236), ZIndex = 2 }, prizeBox)
	local cardScale = Kit.make("UIScale", {}, card)
	ItemStyle.text(card, { Name = "Title", Text = T.wheelPrize, TextSize = 27, TextColor3 = YELLOW, Size = UDim2.new(1, 0, 0, 34), TextXAlignment = CENTER }, 3.5)
	local cardBox = Kit.make("Frame", { Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 38), Size = UDim2.fromOffset(92, 92) }, card)
	local cardName = ItemStyle.text(card, { Name = "What", Text = "", TextSize = 24, Position = UDim2.fromOffset(-20, 134), Size = UDim2.new(1, 40, 0, 30), TextXAlignment = CENTER }, 3)
	local cardNote = ItemStyle.text(card, { Name = "Note", Text = "", TextSize = 13, Position = UDim2.fromOffset(-20, 162), Size = UDim2.new(1, 40, 0, 20), TextXAlignment = CENTER }, 2)
	local shownAt = 0
	local update = nil
	local function hidePrize()
		prizeBox.Visible = false
		update()
	end
	Kit.button(card, {
		name = "Take", text = T.wheelTake, textSize = 20, paint = P.Green, holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(180, 48) },
		onClick = hidePrize,
	})

	-- ---------------------------------------------------------------- numbers
	local spinning = nil                                     -- { from, to, start, info } while the wheel turns
	local asking = false
	local angle = 0
	local seen = nil                                         -- what the prizes depend on
	local slim = false                                       -- the rows have no place for long names
	local function drawPrizes()
		local key = table.concat({ tostring(slim), tostring(player:GetAttribute("World")), tostring(player:GetAttribute("Bars")), tostring(player:GetAttribute("Gear")) }, "/")
		if key == seen then
			return
		end
		seen = key
		for i in ipairs(Config.Wheel) do
			local prize = Config.wheelPrize(i, player)
			local label = prize.kind == "money" and "$" .. short(prize.amount) or prize.kind == "strength" and "+" .. short(prize.amount) or prize.kind == "boost" and T.prizeBoost[prize.stat]
				or prize.kind == "pet" and T.prizePet[prize.rarity] or T.prizeShort[prize.kind]
			labels[i].Text = label
			labels[i].TextSize = math.min(19, math.floor(92 / utf8.len(label) / 0.72))
			rows[i].name.Text = slim and T.prizeShort[prize.kind] or T.prizeThing[prize.kind] or slim and (prize.kind == "pet" and T.prizePet[prize.rarity] or prize.kind == "boost" and string.format(T.prizeSlim, T.prizeBoost[prize.stat], prize.minutes))
				or Config.prizeText(prize, short)
			rows[i].name.TextSize = slim and 11.5 or 13
			if prize.kind == "pet" then                      -- one of them as an example
				for _, pet in ipairs(Config.petsOfWorld[math.clamp(player:GetAttribute("World") or 1, 1, #Config.Quests)]) do
					if pet.rarity == prize.rarity then
						prize.name = pet.name
						break
					end
				end
			end
			picture(prize, 56, pictures[i])
		end
	end

	local wasReady = nil
	update = function()
		local next = player:GetAttribute("WheelNext")
		if not next then
			return                                               -- the progress is not loaded yet
		end
		local left, spins = next - Workspace:GetServerTimeNow(), player:GetAttribute("Spins") or 0
		local free = left <= 0
		local can = (free or spins > 0) and not (spinning or asking)
		on.button((free or spins > 0) and T.wheelNow or left >= 3600 and string.format(T.wheelHours, math.floor(left / 3600)) or clock(left), free or spins > 0)
		if wasReady == false and free and not window.isOpen then
			on.ready()
		end
		wasReady = free
		if not window.isOpen then
			return
		end
		local text = free and T.wheelFree or string.format(T.wheelNext, clock(left))
		status.Text = spins > 0 and text .. "  ·  " .. string.format(T.wheelHave, spins) or text
		status.TextColor3 = free and GREEN or WHITE
		status.TextSize = math.min(15, math.floor(banner.AbsoluteSize.X / window.base / math.max(1, utf8.len(status.Text)) / 0.66))
		spinButton.label.Text = (spinning or asking) and T.wheelTurns or T.wheelSpin
		spinButton.setColor(can and P.Green or P.Gray)
		local open = player:GetAttribute("SpinShop") == true
		closed.Visible = not open
		for _, b in ipairs(packButtons) do
			b.holder.Visible = open
		end
		if not (spinning or asking) then
			drawPrizes()
		end
	end

	local function finish()
		local info = spinning.info
		angle = spinning.to % 360
		wheel.Rotation, pointer.Rotation = angle, 0
		spinning = nil
		local prize = info.prize
		local text = Config.prizeText(prize, short)
		if window.isOpen then
			picture(prize, 92, cardBox)
			cardName.Text = text
			cardName.TextSize = math.min(24, math.floor(330 / utf8.len(text) / 0.68))
			cardName.TextColor3 = prize.kind == "pet" and Config.Rarity[prize.rarity].color or prize.kind == "money" and GREEN or WHITE
			cardNote.Text = info.full and T.wheelFull or prize.kind == "pet" and T.wheelHome or prize.kind == "boost" and T.wheelBoost or T.prizeThing[prize.kind] and T.wheelTool or ""
			prizeBox.Visible = true
			shownAt = os.clock()
			cardScale.Scale = 0.5
			Kit.tween(cardScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		else
			Kit.toast(string.format(T.wheelWon, text))
		end
		update()
		on.spun()
	end

	start = function()
		if spinning or asking or prizeBox.Visible then
			return
		end
		local next = player:GetAttribute("WheelNext")
		if not next or next > Workspace:GetServerTimeNow() and (player:GetAttribute("Spins") or 0) == 0 then
			Kit.toast(next and T.wheelWait or T.wait)
			return
		end
		asking = true
		update()
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer("spin")
		end)
		asking = false
		if ok and done then
			-- the middle of the field comes under the pointer, or a little aside
			local to = -(info.index - 1) * STEP + (math.random() - 0.5) * STEP * 0.66
			spinning = { from = angle, to = angle + (to - angle) % 360 + 360 * TURNS, start = os.clock(), info = info }
		else
			Kit.toast(ok and info == "wheelWait" and T.wheelWait or T.wait)
		end
		update()
	end

	-- every frame
	local lit, field, tickAt = nil, nil, 0
	function window.step(now)
		if spinning then
			local k = math.clamp((now - spinning.start) / (Config.WheelTime - 0.2), 0, 1)
			local before = angle
			angle = spinning.from + (spinning.to - spinning.from) * (1 - (1 - k) ^ 3.4)
			if k >= 1 or not window.isOpen then
				finish()
			else
				wheel.Rotation = angle % 360
				local over = math.floor((angle + STEP / 2) / STEP)
				if over ~= field and now >= tickAt then
					field, tickAt = over, now + 0.06
					on.tick()
				end
				-- the lines between the fields push the pointer aside, more when the wheel is slow
				local near = ((angle + STEP / 2) % STEP) / STEP
				local fast = math.clamp((angle - before) / STEP, 0, 1)
				pointer.Rotation = -(near < 0.35 and (1 - near / 0.35) * 22 or 0) * (1 - fast) - fast * 12
			end
		end
		if not window.isOpen then
			return
		end
		local phase = math.floor(now * (spinning and 9 or 2)) % 2
		if phase ~= lit then
			lit = phase
			for i, b in ipairs(bulbs) do
				b.BackgroundColor3 = i % 2 == phase and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 120, 60)
			end
		end
		if prizeBox.Visible then
			for _, p in ipairs(paper) do
				local y = (now - shownAt) * p.speed * 1.4 - p.late * 0.9
				p.frame.Visible = y > -0.05 and y < 1
				p.frame.Position = UDim2.fromScale(p.x + math.sin(now * 2 + p.late * 6) * 0.02, y)
				p.frame.Rotation = now * p.turn % 360
			end
		end
	end

	window.onOpen = function()
		prizeBox.Visible = false
		update()
	end
	local lastSpins = nil
	player:GetAttributeChangedSignal("Spins"):Connect(function()
		local spins = player:GetAttribute("Spins") or 0
		if lastSpins and spins > lastSpins then
			Kit.toast(string.format(T.wheelBought, spins - lastSpins))
		end
		lastSpins = spins
		update()
	end)
	lastSpins = player:GetAttribute("Spins")
	for _, name in ipairs({ "WheelNext", "SpinShop", "World", "Bars", "Gear" }) do
		player:GetAttributeChangedSignal(name):Connect(function()
			update()
		end)
	end
	task.spawn(function()
		while true do
			update()
			task.wait(0.5)
		end
	end)

	Layout.bind(function(info)
		local w, h = math.min(740, info.width / info.scale - 16), math.min(462, info.height / info.scale - 14)
		local tall = w < 480
		if tall then
			h = math.min(700, info.height / info.scale - 14)
		end
		window.layout(w, h, info.scale)
		local bodyH = h - 56
		local d = tall and math.min(w - 40, bodyH - 290) or math.min(bodyH - 20, w * 0.49)
		standScale.Scale = d / SIZE
		stand.Position = tall and UDim2.fromOffset((w - d) / 2, 10) or UDim2.fromOffset(12, (bodyH - d) / 2 + 1)
		local x, y = tall and 14 or d + 26, tall and d + 18 or 10
		local width = w - x - 14
		local low = bodyH < 300                                 -- a phone: the buttons are lower, the chances in two columns
		local gap = low and 6 or 9
		banner.Position, banner.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(width, low and 26 or 32)
		y = y + (low and 26 or 32) + gap
		local spinH, packH = low and 46 or 56, 44
		spinButton.holder.Position, spinButton.holder.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(width, spinH)
		y = y + spinH + gap
		packs.Position, packs.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(width, packH)
		y = y + packH + gap
		local space = bodyH - y - 8
		local columns = (low or tall) and width >= 280 and 2 or 1
		local count = math.ceil(FIELDS / columns)
		local rowH = math.clamp(math.floor(space / count), 18, 24)
		slim = width / columns < 215
		list.Position, list.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(width, space)
		list.CanvasSize = UDim2.fromOffset(0, count * rowH)
		for i, row in ipairs(rows) do
			local column = math.floor((i - 1) / count)
			row.frame.Position = UDim2.fromOffset(column * (width - 6) / columns, (i - 1) % count * rowH)
			row.frame.Size = UDim2.fromOffset((width - 6) / columns - 4, rowH)
		end
		update()
	end)
	return window
end

return WheelWindow
