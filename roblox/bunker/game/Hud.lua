--!strict
-- The screen of the story: day and clock, money, health, hunger, thirst, weapons, backpack, messages. ReplicatedStorage.Bunker.Hud
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local folder = script.Parent
local Config = require(folder:WaitForChild("Config")) :: any
local Goods = require(folder:WaitForChild("Goods")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any
local Picture = require(folder:WaitForChild("Picture")) :: any

local Hud = {}
local player: Player, state: Instance
local send: (...any) -> ()
local gui: ScreenGui, over: ScreenGui
local LEFT = Enum.TextXAlignment.Left

type Bar = { fill: Frame, text: TextLabel, w: number }
local clock: Frame, day: TextLabel, phase: TextLabel, place: TextLabel, track: Frame, boss: Frame, bossFill: Frame
local stats: Frame, money: TextLabel, power: TextLabel, gate: TextLabel
local bars: { [string]: Bar } = {}
local hot: Frame, ammo: TextLabel, note: Frame, noteText: TextLabel, card: Frame, fire: TextButton, side: Frame
local red: Frame
local scales: { UIScale } = {}
local shownBag, shownGuns = "?", "?"
local open: number? = nil                                         -- the place of the backpack whose card is open

local function panel(name: string, w: number, h: number, parent: Instance): Frame
	local f = Kit.frame(name, 0, 0, w, h, Kit.Back, parent)
	f.BackgroundTransparency = 0.18
	Kit.round(f, 12)
	Kit.stroke(f, Kit.Line, 2)
	table.insert(scales, Kit.make("UIScale", {}, f))
	return f
end

local function bar(name: string, y: number, color: Color3, mark: string)
	local back = Kit.frame(name, 12, y, 226, 22, Kit.Ink, stats)
	Kit.round(back, 6)
	local fill = Kit.frame("Fill", 0, 0, 226, 22, color, back)
	Kit.round(fill, 6)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 170, 170)) }, fill)
	Kit.text("Mark", mark, 15, 8, 0, 120, 22, Kit.White, back, false, LEFT)
	local text = Kit.text("Text", "", 16, 126, 0, 92, 22, Kit.White, back, true, Enum.TextXAlignment.Right)
	bars[name] = { fill = fill, text = text, w = 226 }
end

local function set(name: string, value: number, max: number)
	local b = bars[name]
	b.fill.Size = UDim2.fromOffset(math.max(0, math.min(1, value / max)) * b.w, 22)
	b.text.Text = tostring(math.ceil(value))
end

local function fit()
	local area = gui.AbsoluteSize
	if area.X < 1 then
		return
	end
	local upright = area.X < area.Y
	local k = upright and math.clamp(area.X / 560, 0.55, 1) or math.clamp(math.min(area.X / 1280, area.Y / 662), 0.6, 1.15)
	for _, s in ipairs(scales) do
		s.Scale = k
	end
	clock.Position = UDim2.new(0.5, 0, 0, upright and 178 * k + 14 or 6)
	boss.Position = UDim2.new(0.5, 0, 0, (upright and 178 * k + 14 or 6) + 92 * k)
	note.Position = UDim2.new(0.5, 0, 0, (upright and 178 * k + 14 or 6) + 134 * k)
	hot.Position = UDim2.new(0.5, 0, 1, upright and -150 or -8)
	side.Position = UDim2.new(1, -10, 0, 8)
	local small = math.min(area.X, area.Y) < 500
	fire.Position = UDim2.new(1, small and -184 or -230, 1, small and -96 or -330)
	fire.Size = UDim2.fromOffset(small and 74 or 104, small and 74 or 104)
	fire.TextSize = small and 18 or 26
	fire.Visible = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

-- ---------------------------------------------------------------- backpack and weapons
local EFFECT = { food = "Еда", water = "Вода", hp = "Здоровье" }
function Hud.effect(info: any): string
	local out = {}
	for _, key in ipairs({ "food", "water", "hp" }) do
		if info[key] then
			table.insert(out, EFFECT[key] .. " " .. (info[key] > 0 and "+" or "") .. info[key])
		end
	end
	if info.run then
		table.insert(out, "Скорость " .. info.run .. " с")
	end
	if info.kind == "fuel" then
		table.insert(out, "Для генератора")
	end
	return #out > 0 and table.concat(out, " · ") or "Можно продать"
end

local function closeCard()
	open = nil
	card.Visible = false
end

local function openCard(i: number, id: string)
	if open == i then
		closeCard()
		return
	end
	open = i
	local info = Goods.Items[id]
	for _, o in ipairs(card:GetChildren()) do
		if o:IsA("GuiObject") then
			o:Destroy()
		end
	end
	Kit.text("Name", info.name, 24, 14, 6, 270, 30, Kit.White, card, true, LEFT)
	Kit.text("Effect", Hud.effect(info), 17, 14, 36, 272, 24, Kit.Grey, card, false, LEFT)
	local use = info.food or info.water or info.hp or info.run
	if use then
		Kit.button("Use", info.kind == "food" and "СЪЕСТЬ" or info.kind == "drink" and "ВЫПИТЬ" or "ЛЕЧИТЬСЯ", 20, 14, 66, 132, 44, Kit.Green, Kit.Ink, card, function()
			send("use", i)
			closeCard()
		end)
	end
	Kit.button("Drop", "ВЫБРОСИТЬ", 20, use and 154 or 14, 66, use and 132 or 272, 44, Kit.Slot, Kit.White, card, function()
		send("drop", i)
		closeCard()
	end)
	card.Visible = true
end

local function slots()
	local bag, guns = player:GetAttribute("Bag") or "", player:GetAttribute("Guns") or ""
	local n = state:GetAttribute("Slots") or 3
	local most = gui.AbsoluteSize.X < gui.AbsoluteSize.Y and 6 or 11             -- places in one row
	local key = bag .. "/" .. n .. "/" .. most
	local kinds = (string.gsub(guns, ":%d+", "")) .. "/" .. tostring(player:GetAttribute("Held"))
	if key == shownBag and kinds == shownGuns then
		return
	end
	shownBag, shownGuns = key, kinds
	closeCard()
	for _, o in ipairs(hot:GetChildren()) do
		if o:IsA("GuiObject") and o.Name ~= "AmmoText" then
			o:Destroy()
		end
	end
	local columns = math.min(n, most)
	local rows = math.ceil(n / most)
	local w = 180 + columns * 58
	hot.Size = UDim2.fromOffset(w, 84 + math.max(0, rows - 1) * 58)
	local top = hot.Position.Y.Offset - hot.Size.Y.Offset * scales[1].Scale      -- what stands above the backpack
	card.Position = UDim2.new(0.5, 0, 1, top - 46 * scales[1].Scale)
	if most == 6 then
		fire.Position = UDim2.new(1, -90, 1, top - fire.Size.Y.Offset - 14)
	else
		local x, y, size = fire.Position.X.Offset, -96, fire.Size.X.Offset
		if size < 100 then                                   -- a phone: a long backpack pushes the button up
			local free = gui.AbsoluteSize.X / 2 + x - w / 2 * scales[1].Scale
			fire.Position = UDim2.new(1, x, 1, free < 6 and top - size - 8 or y)
		end
	end
	local base = (rows - 1) * 58
	for i, one in ipairs(Kit.list(guns)) do
		local id = string.match(one, "[%w_]+")
		local on = player:GetAttribute("Held") == i and one ~= "-"
		local b = Kit.button("Gun" .. i, "", 14, 4 + (i - 1) * 86, base + 2, 80, 80, on and Color3.fromRGB(92, 78, 30) or Kit.Back, Kit.White, hot, function()
			send("hold", i)
		end)
		b.BackgroundTransparency = 0.1
		Kit.stroke(b, on and Kit.Yellow or Kit.Line, on and 3 or 2)
		if one ~= "-" and id then
			Picture.item(id, 4, 6, 72, 56, b)
			Kit.text("Name", Goods.Items[id].name, 13, 0, 62, 80, 16, Kit.White, b)
		end
		Kit.text("Key", tostring(i), 14, 5, 1, 14, 16, Kit.Yellow, b, true, LEFT)
	end
	local list = Kit.list(bag)
	for i = 1, n do
		local x, y = 182 + (i - 1) % most * 58, base + 28 - (i - 1) // most * 58
		local id = list[i]
		local b = Kit.button("Bag" .. i, "", 12, x, y, 54, 54, Kit.Back, Kit.White, hot, function()
			if id then
				openCard(i, id)
			end
		end)
		b.BackgroundTransparency = 0.18
		Kit.stroke(b, id and Kit.Grey or Kit.Line, 2)
		if id then
			Picture.item(id, 3, 3, 48, 48, b)
		end
	end
end

-- ---------------------------------------------------------------- messages
local turn = 0
function Hud.note(text: string, color: Color3?)
	turn += 1
	local mine = turn
	noteText.Text = text
	local line = note:FindFirstChildOfClass("UIStroke") :: UIStroke
	line.Color = color or Kit.Orange
	note.Visible = true
	task.delay(math.max(3, utf8.len(text) :: number * 0.075), function()
		if turn == mine then
			note.Visible = false
		end
	end)
end

-- large words over the whole screen
function Hud.banner(title: string, line: string, color: Color3, time: number)
	local old = over:FindFirstChild("Banner")
	if old then
		old:Destroy()
	end
	local small = over.AbsoluteSize.X < 900
	local f = Kit.make("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.new(1, 0, 0, small and 130 or 190), BackgroundColor3 = Kit.Ink, BackgroundTransparency = 0.25 }, over)
	Kit.make("Frame", { Name = "Top", Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = color }, f)
	Kit.make("Frame", { Name = "Low", Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 1, -4), BackgroundColor3 = color }, f)
	local a = Kit.text("Title", title, small and 44 or 76, 0, 0, 0, 0, color, f, true)
	a.Position, a.Size = UDim2.new(0, 10, 0, 8), UDim2.new(1, -20, 0.56, 0)
	local b = Kit.text("Line", line, small and 16 or 24, 0, 0, 0, 0, Kit.White, f)
	b.Position, b.Size = UDim2.new(0, 14, 0.56, 4), UDim2.new(1, -28, 0.42, -12)
	task.delay(time, function()
		if f.Parent then
			Kit.tween(f, 0.5, { BackgroundTransparency = 1 })
			Kit.tween(a, 0.5, { TextTransparency = 1 })
			Kit.tween(b, 0.5, { TextTransparency = 1 })
			task.wait(0.55)
			f:Destroy()
		end
	end)
end

function Hud.ouch()
	red.BackgroundTransparency = 0.62
	Kit.tween(red, 0.5, { BackgroundTransparency = 1 })
end

-- a number that flies up from a zombie or a coin line next to the money
function Hud.pop(at: BasePart?, text: string, color: Color3, size: number)
	if not at then
		return
	end
	local b = Kit.make("BillboardGui", { Name = "Pop", Adornee = at, Size = UDim2.fromOffset(120, 40), StudsOffsetWorldSpace = Vector3.new(math.random(-10, 10) / 10, 1.5, 0), AlwaysOnTop = true, MaxDistance = 160 }, gui)
	local t = Kit.text("Text", text, size, 0, 0, 120, 40, color, b, true)
	Kit.make("UIStroke", { Color = Kit.Ink, Thickness = 2 }, t)
	Kit.tween(b, 0.7, { StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0) })
	Kit.tween(t, 0.7, { TextTransparency = 1 })
	task.delay(0.72, function()
		b:Destroy()
	end)
end

function Hud.gain(n: number)
	local t = Kit.text("Gain", (n > 0 and "+" or "") .. Kit.number(math.abs(n)), 22, 150, 8, 92, 28, n > 0 and Kit.Green or Kit.Red, stats, true, Enum.TextXAlignment.Right)
	Kit.tween(t, 1, { Position = UDim2.fromOffset(150, -20), TextTransparency = 1 })
	task.delay(1.05, function()
		t:Destroy()
	end)
end

-- the last screen
function Hud.final(info: any)
	local f = Kit.make("Frame", { Name = "Final", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.Ink, BackgroundTransparency = 1, Active = true }, over)
	Kit.tween(f, 1.5, { BackgroundTransparency = 0.08 })
	local small = over.AbsoluteSize.Y < 500 or over.AbsoluteSize.X < 700
	local rows = { { "ТЫ ВЫЖИЛ!", small and 52 or 92, Kit.Green, true }, { "365 дней в бункере позади", small and 20 or 30, Kit.White, false }, { "Убито зомби: " .. Kit.number(info.kills or 0), small and 18 or 26, Kit.Grey, false },
		{ "Построено: " .. Kit.number(info.built or 0), small and 18 or 26, Kit.Grey, false }, { "Продано на " .. Kit.number(info.sold or 0) .. " монет", small and 18 or 26, Kit.Grey, false }, { "Побегов: " .. (info.wins or 1), small and 20 or 30, Kit.Yellow, false } }
	for i, r in ipairs(rows) do
		local t = Kit.text("Row" .. i, r[1], r[2], 0, 0, 0, 0, r[3], f, r[4])
		t.AnchorPoint, t.Position, t.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.12 + (i > 1 and 0.12 or 0) + i * 0.09, 0), UDim2.new(1, -20, i == 1 and 0.2 or 0.09, 0)
	end
end

-- ----------------------------------------------------------------
local lastMoney: number? = nil
function Hud.refresh()
	local a = function(key: string): any
		return state:GetAttribute(key)
	end
	local m = a("Money") or 0
	money.Text = Kit.number(m)
	if lastMoney and m ~= lastMoney then
		Hud.gain(m - lastMoney)
	end
	lastMoney = m
	day.Text = "ДЕНЬ " .. (a("Day") or 1)
	place.Text = a("Phase") == "night" and "Осталось зомби: " .. (a("Left") or 0) or a("Place") or ""
	local give, use = a("Give") or 0, a("Use") or 0
	power.Text = give == 0 and use == 0 and "Энергии нет" or string.format("Энергия %d/%d · топливо %d%%", use, give, math.floor((a("Fuel") or 0) / (a("FuelMax") or 100) * 100))
	power.TextColor3 = (give < use or give > 0 and not a("Power")) and Kit.Red or Kit.Grey
	local hp = (a("Gate") or 1) / (a("GateMax") or 1)
	gate.Text = a("Broken") and "ВОРОТА СЛОМАНЫ" or (a("Closed") and "Ворота закрыты " or "Ворота открыты ") .. math.ceil(hp * 100) .. "%"
	gate.TextColor3 = (a("Broken") or hp < 0.3) and Kit.Red or a("Closed") and Kit.Green or Kit.Orange
	local b = a("Boss")
	boss.Visible = b ~= nil
	if b then
		bossFill.Size = UDim2.fromScale(b / 100, 1)
	end
	slots()
end

function Hud.step(now: number)
	local left = math.max(0, (state:GetAttribute("Ends") or 0) - now)
	local what = state:GetAttribute("Phase")
	local whole = what == "night" and Config.Story.Night or what == "end" and Config.Story.Escape or state:GetAttribute("Day") == 1 and Config.Story.FirstDay or Config.Story.Day
	phase.Text = (what == "night" and "ДО УТРА " or what == "end" and "УЛЕТАЕМ " or "ДО НОЧИ ") .. string.format("%d:%02d", left // 60, left % 60)
	local color = what == "night" and Kit.Red or left < 25 and Kit.Orange or Kit.Yellow
	phase.TextColor3, track.BackgroundColor3 = color, color
	track.Size = UDim2.fromScale(math.clamp(left / whole, 0, 1), 1)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	set("Health", humanoid and humanoid.Health or 0, humanoid and humanoid.MaxHealth or 100)
	set("Food", player:GetAttribute("Food") or 0, 100)
	set("Water", player:GetAttribute("Water") or 0, 100)
	-- rounds
	local held = player:GetAttribute("Held") or 0
	local gun = Kit.list(player:GetAttribute("Guns"))[held]
	local id, mag = string.match(gun or "", "([%w_]+):(%d+)")
	local info = id and Goods.Items[id]
	local reload = player:GetAttribute("Reload")
	if info and info.mag then
		local rest = Kit.list(player:GetAttribute("Ammo"))[table.find(Goods.AmmoKinds, info.ammo) :: number]
		ammo.Text = reload and string.format("ПЕРЕЗАРЯДКА %.1f", math.max(0, reload - now)) or mag .. " / " .. (rest or 0) .. "  ·  " .. Goods.AmmoNames[info.ammo]
		ammo.TextColor3 = reload and Kit.Yellow or tonumber(mag) == 0 and Kit.Red or Kit.White
	else
		ammo.Text = ""
	end
end

function Hud.start(me: Player, st: Instance, fire_: (...any) -> (), openMap: () -> (), home: () -> (), hold: (boolean) -> ())
	player, state, send = me, st, fire_
	gui, over = Kit.screen("Hud", 3, me), Kit.screen("Over", 15, me)
	over.IgnoreGuiInset = true
	red = Kit.make("Frame", { Name = "Red", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(190, 20, 16), BackgroundTransparency = 1 }, over)

	clock = panel("Clock", 380, 86, gui)
	clock.AnchorPoint = Vector2.new(0.5, 0)
	day = Kit.text("Day", "", 38, 16, 4, 190, 46, Kit.White, clock, true, LEFT)
	phase = Kit.text("Phase", "", 23, 180, 8, 186, 38, Kit.Yellow, clock, true, Enum.TextXAlignment.Right)
	place = Kit.text("Place", "", 17, 16, 48, 348, 20, Kit.Grey, clock, false, LEFT)
	local back = Kit.frame("Track", 16, 71, 348, 7, Kit.Ink, clock)
	track = Kit.make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.Yellow }, back)

	boss = panel("Boss", 560, 38, gui)
	boss.AnchorPoint, boss.Visible = Vector2.new(0.5, 0), false
	local inner = Kit.frame("Track", 6, 6, 548, 26, Kit.Ink, boss)
	bossFill = Kit.make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.Red }, inner)
	Kit.text("Name", "ХОЗЯИН ГОРОДА", 20, 0, 0, 548, 26, Kit.White, inner, true)

	stats = panel("Stats", 250, 174, gui)
	stats.Position = UDim2.fromOffset(10, 6)
	local coin = Kit.frame("Coin", 12, 10, 26, 26, Kit.Yellow, stats)
	Kit.round(coin, 13)
	Kit.stroke(coin, Color3.fromRGB(150, 100, 20), 2)
	Kit.text("Mark", "₽", 17, 0, 0, 26, 26, Color3.fromRGB(110, 70, 10), coin, true)
	money = Kit.text("Money", "", 27, 46, 6, 190, 34, Kit.Yellow, stats, true, LEFT)
	bar("Health", 44, Color3.fromRGB(206, 52, 44), "Здоровье")
	bar("Food", 70, Color3.fromRGB(214, 138, 40), "Еда")
	bar("Water", 96, Color3.fromRGB(52, 132, 206), "Вода")
	gate = Kit.text("Gate", "", 16, 12, 122, 230, 22, Kit.Green, stats, false, LEFT)
	power = Kit.text("Power", "", 15, 12, 145, 234, 22, Kit.Grey, stats, false, LEFT)

	side = Kit.frame("Side", 0, 0, 116, 104, nil, gui)
	side.AnchorPoint = Vector2.new(1, 0)
	table.insert(scales, Kit.make("UIScale", {}, side))
	Kit.button("Map", "КАРТА", 24, 0, 0, 116, 52, Kit.Yellow, Kit.Ink, side, openMap)
	Kit.button("Home", "В ЛОББИ", 18, 0, 60, 116, 40, Kit.Slot, Kit.White, side, home)

	hot = Kit.frame("Hot", 0, 0, 400, 84, nil, gui)
	hot.AnchorPoint = Vector2.new(0.5, 1)
	table.insert(scales, Kit.make("UIScale", {}, hot))
	ammo = Kit.text("AmmoText", "", 22, 0, 0, 260, 24, Kit.White, hot, true, LEFT)
	ammo.Position, ammo.AnchorPoint = UDim2.fromOffset(6, -2), Vector2.new(0, 1)
	Kit.make("UIStroke", { Color = Kit.Ink, Thickness = 2 }, ammo)
	card = panel("Card", 300, 122, gui)
	card.AnchorPoint, card.Visible = Vector2.new(0.5, 1), false

	note = panel("Note", 560, 46, gui)
	note.AnchorPoint, note.Visible = Vector2.new(0.5, 0), false
	noteText = Kit.text("Text", "", 20, 10, 0, 540, 46, Kit.White, note)

	fire = Kit.make("TextButton", { Name = "Fire", Text = "ОГОНЬ", BackgroundColor3 = Kit.Red, BackgroundTransparency = 0.25, TextColor3 = Kit.White, FontFace = money.FontFace }, gui)
	Kit.round(fire, 60)
	Kit.stroke(fire, Kit.White, 3)
	fire.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			hold(true)
		end
	end)
	fire.InputEnded:Connect(function()
		hold(false)
	end)
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit()
		shownBag = "?"
		slots()
	end)
end

return Hud
