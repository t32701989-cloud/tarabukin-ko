--!strict
-- The windows: common stash, selling, the trader, the rack with weapons, the map. ReplicatedStorage.Bunker.Windows
local Players = game:GetService("Players")
local folder = script.Parent
local Goods = require(folder:WaitForChild("Goods")) :: any
local Foes = require(folder:WaitForChild("Foes")) :: any
local World = require(folder:WaitForChild("World")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any
local Picture = require(folder:WaitForChild("Picture")) :: any
local Swarm = require(folder:WaitForChild("Swarm")) :: any

local Windows = {}
Windows.name = nil :: string?
Windows.effect = function(_: any): string
	return ""
end

local player: Player, state: Instance
local send: (...any) -> ()
local gui: ScreenGui, window: Frame, scale: UIScale
local dirty = false
local scrolls: { [string]: number } = {}
local LEFT = Enum.TextXAlignment.Left
local dots: { any } = {}

local function a(key: string): any
	return state:GetAttribute(key)
end

local function bag(): { string }
	return Kit.list(player:GetAttribute("Bag"))
end

local function price(id: string): number                        -- the same as Bag.price on the server
	local _, _, pay = Foes.power(a("Day") or 1)
	return math.max(1, math.floor(Goods.Items[id].price * pay * 1.06 ^ (Kit.map(a("Levels")).price or 0) + 0.5))
end
Windows.price = price

-- ---------------------------------------------------------------- parts of a window
local function cells(name: string, x: number, y: number, w: number, h: number, count: number, cw: number, ch: number): ScrollingFrame
	local columns = math.max(1, math.floor((w - 8) / (cw + 8)))
	local s = Kit.make("ScrollingFrame", {
		Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Kit.Back, BackgroundTransparency = 0.3, ScrollBarThickness = 6,
		CanvasSize = UDim2.fromOffset(0, math.ceil(count / columns) * (ch + 8) + 8), CanvasPosition = Vector2.new(0, scrolls[name] or 0),
	}, window)
	Kit.make("UIGridLayout", { CellSize = UDim2.fromOffset(cw, ch), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 8), PaddingRight = UDim.new(0, 0), PaddingBottom = UDim.new(0, 0) }, s)
	s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		scrolls[name] = s.CanvasPosition.Y
	end)
	return s
end

type Act = { text: string, color: Color3, fn: () -> (), name: string }
local function cell(parent: Instance, name: string, id: string, order: number, w: number, line: string, acts: { Act })
	local info = Goods.Items[id]
	local f = Kit.make("Frame", { Name = name, LayoutOrder = order, BackgroundColor3 = Kit.Slot }, parent)
	Kit.round(f, 8)
	Picture.item(id, w / 2 - 34, 4, 68, 62, f)
	Kit.text("Name", info.name, 15, 4, 66, w - 8, 18, Kit.White, f)
	Kit.text("Line", line, 14, 4, 84, w - 8, 18, Kit.Yellow, f)
	local n = #acts
	for i, act in ipairs(acts) do
		Kit.button(act.name, act.text, n > 1 and 14 or 17, 6 + (i - 1) * (w - 8) / n, 106, (w - 8) / n - 4, 34, act.color, act.color == Kit.Slot and Kit.White or Kit.Ink, f, act.fn)
	end
end

local function head(title: string, w: number, h: number)
	window:ClearAllChildren()
	window.Size = UDim2.fromOffset(w, h)
	scale = Kit.make("UIScale", {}, window)
	Kit.round(window, 12)
	Kit.stroke(window, Kit.Yellow, 3)
	Kit.tape(window, 0, 52, w, 7)
	Kit.text("Title", title, 32, 20, 4, w - 100, 46, Kit.White, window, true, LEFT)
	Kit.button("Close", "X", 26, w - 58, 6, 48, 42, Kit.Red, Kit.White, window, function()
		Windows.close()
	end)
	local area = gui.AbsoluteSize
	scale.Scale = math.min(1.1, (area.X - 12) / w, (area.Y - 10) / h)
end

local function upright(): boolean
	return gui.AbsoluteSize.X < gui.AbsoluteSize.Y
end

local function sorted(map: { [string]: number }): { string }
	local list = {}
	for id in pairs(map) do
		if Goods.Items[id] then
			table.insert(list, id)
		end
	end
	table.sort(list, function(x, y)
		return Goods.Items[x].order < Goods.Items[y].order
	end)
	return list
end

local function edible(info: any): boolean
	return info.food or info.water or info.hp or info.run
end

local draw: { [string]: () -> () } = {}

function draw.stash()
	local tall = upright()
	local w, h = tall and 560 or 900, tall and 860 or 540
	head("ОБЩИЙ СКЛАД", w, h)
	local mine, all = bag(), Kit.map(a("Stash"))
	local n = 0
	for _, c in pairs(all) do
		n += c
	end
	Kit.text("Mine", "РЮКЗАК " .. #mine .. "/" .. (a("Slots") or 3), 20, 20, 64, 250, 28, Kit.Grey, window, false, LEFT)
	local lw, lh = tall and w - 40 or 292, tall and 250 or h - 172
	local left = cells("Left", 20, 94, lw, lh, #mine, 124, 144)
	for i, id in ipairs(mine) do
		cell(left, "Bag" .. i, id, i, 124, "", { { name = "Keep", text = "НА СКЛАД", color = Kit.Green, fn = function()
			send("keep", i)
		end } })
	end
	Kit.button("All", "ВСЁ НА СКЛАД", 21, 20, 94 + lh + 10, lw, 52, Kit.Green, Kit.Ink, window, function()
		send("keep", "all")
	end)
	local x, y = tall and 20 or 330, tall and 426 or 64
	Kit.text("Common", "СКЛАД " .. n .. "/" .. (a("Room") or 20), 20, x, y, 300, 28, n >= (a("Room") or 20) and Kit.Red or Kit.Grey, window, false, LEFT)
	local ids = sorted(all)
	local right = cells("Right", x, y + 30, w - x - 20, h - y - 48, #ids, 124, 144)
	for i, id in ipairs(ids) do
		local acts: { Act } = { { name = "Back", text = "ВЗЯТЬ", color = Kit.Yellow, fn = function()
			send("back", id)
		end } }
		if edible(Goods.Items[id]) then
			table.insert(acts, 1, { name = "Eat", text = Goods.Items[id].kind == "food" and "СЪЕСТЬ" or Goods.Items[id].kind == "drink" and "ПИТЬ" or "ЛЕЧИТЬ", color = Kit.Green, fn = function()
				send("usestash", id)
			end })
		end
		cell(right, "Thing_" .. id, id, i, 124, "×" .. all[id], acts)
	end
	if #ids == 0 then
		Kit.text("Empty", "Здесь пока пусто", 22, x, y + 90, w - x - 20, 40, Kit.Grey, window)
	end
end

function draw.sell()
	local tall = upright()
	local w, h = tall and 560 or 900, tall and 860 or 540
	head("АВТОМАТ: ПРОДАЖА", w, h)
	local mine, all = bag(), Kit.map(a("Stash"))
	local rows: { any } = {}
	local sum = 0
	for i, id in ipairs(mine) do
		table.insert(rows, { id = id, key = i, line = "в рюкзаке" })
		sum += Goods.Items[id].kind == "loot" and price(id) or 0
	end
	for _, id in ipairs(sorted(all)) do
		table.insert(rows, { id = id, key = id, line = "склад ×" .. all[id] })
		sum += Goods.Items[id].kind == "loot" and price(id) * all[id] or 0
	end
	local list = cells("Sell", 20, 72, w - 40, h - 152, #rows, 128, 144)
	for i, r in ipairs(rows) do
		cell(list, "Row" .. i, r.id, i, 128, r.line, { { name = "Sell", text = "+" .. Kit.number(price(r.id)), color = Goods.Items[r.id].kind == "loot" and Kit.Green or Kit.Slot, fn = function()
			send("sell", r.key)
		end } })
	end
	if #rows == 0 then
		Kit.text("Empty", "Нечего продать. Сходи на улицу", 24, 20, 200, w - 40, 40, Kit.Grey, window)
	end
	Kit.button("All", sum > 0 and "ПРОДАТЬ ВСЁ ЦЕННОЕ: +" .. Kit.number(sum) or "ЦЕННЫХ ВЕЩЕЙ НЕТ", 25, 20, h - 70, w - 40, 56, sum > 0 and Kit.Green or Kit.Slot, sum > 0 and Kit.Ink or Kit.Grey, window, function()
		if sum > 0 then
			send("sell", "all")
		end
	end)
end

local function shopRows(list: ScrollingFrame, text: any, word: string)
	for i, one in ipairs(Kit.list(text)) do
		local id, cost, left = string.match(one, "([%w_]+):(%d+):(%d+)")
		if id then
			local info = Goods.Items[id]
			local n = tonumber(left) :: number
			local can = n > 0 and (a("Money") or 0) >= (tonumber(cost) :: number)
			cell(list, "Offer_" .. id, id, i, 128, n == 0 and "продано" or info.kind == "gun" and "урон " .. info.damage or info.kind == "ammo" and info.n .. " шт." or "осталось " .. n,
				{ { name = "Buy", text = Kit.number(tonumber(cost) :: number), color = can and Kit.Green or Kit.Slot, fn = function()
					send(word, id)
				end } })
		end
	end
end

function draw.trader()
	local tall = upright()
	local w, h = tall and 560 or 960, tall and 880 or 560
	head("СКУПЩИК", w, h)
	local pw = tall and 150 or 220
	Picture.figure("trader", 20, 70, pw, tall and 180 or 300, window, Color3.fromRGB(58, 52, 40))
	local words = Kit.text("Words", "«Хорошие вещи по хорошей цене. До ночи я уйду.»", 17, tall and 184 or 20, tall and 70 or 376, tall and w - 204 or pw, 74, Kit.Grey, window, false, LEFT)
	words.TextYAlignment = Enum.TextYAlignment.Top
	local give, count, get = string.match(a("Swap") or "", "([%w_]+):(%d+):([%w_]+)")
	if give then
		local bx, by, bw = tall and 184 or 20, tall and 146 or 452, tall and w - 204 or pw
		local b = Kit.button("Swap", "", 10, bx, by, bw, 94, Kit.Slot, Kit.White, window, function()
			send("swap", 1)
		end)
		Kit.stroke(b, Kit.Yellow, 2)
		Kit.text("T", "ОБМЕН", 15, 0, 2, bw, 18, Kit.Yellow, b, true)
		Picture.item(give, 8, 22, 62, 50, b)
		Picture.item(get, bw - 70, 22, 62, 50, b)
		Kit.text("Arrow", "×" .. count .. "  →", 24, 68, 26, bw - 136, 40, Kit.White, b, true)
		Kit.text("N", Goods.Items[give].name .. " → " .. Goods.Items[get].name, 13, 2, 73, bw - 4, 18, Kit.White, b)
	end
	local x, y = tall and 20 or 256, tall and 262 or 66
	local half = tall and 290 or 236
	Kit.text("BuyT", "КУПИТЬ", 19, x, y, 200, 24, Kit.Grey, window, false, LEFT)
	local offers = Kit.list(a("Offers"))
	shopRows(cells("Buy", x, y + 26, w - x - 20, half - 30, #offers, 128, 144), a("Offers"), "buy")
	local mine = bag()
	Kit.text("SellT", "ПРОДАТЬ ИЗ РЮКЗАКА (дороже, чем в автомате)", 19, x, y + half + 4, w - x - 20, 24, Kit.Grey, window, false, LEFT)
	local list = cells("Deal", x, y + half + 30, w - x - 20, h - y - half - 48, #mine, 128, 144)
	local rate = Kit.map(a("Have")).station and a("Power") and 1.68 or 1.4
	for i, id in ipairs(mine) do
		cell(list, "Bag" .. i, id, i, 128, "", { { name = "Sell", text = "+" .. Kit.number(math.floor(price(id) * rate + 0.5)), color = Kit.Green, fn = function()
			send("deal", i)
		end } })
	end
end

function draw.shop()
	local tall = upright()
	local w, h = tall and 560 or 860, tall and 760 or 480
	head("ОРУЖЕЙНАЯ", w, h)
	local rows = Kit.list(a("Rack"))
	shopRows(cells("Rack", 20, 72, w - 40, h - 92, #rows, 128, 144), a("Rack"), "rack")
end

-- ---------------------------------------------------------------- the map
local MX, MY, MW, MH = 0, 0, 0, 0
local LEFT_, TOP_, LOW_ = World.Left, World.Top, -44           -- the edges of the paper in studs
local function onMap(x: number, z: number): (number, number)     -- the bunker is at the bottom; for one who goes out of it +X is on the left
	return MX + (LEFT_ - x) / (2 * LEFT_) * MW, MY + (TOP_ - z) / (TOP_ - LOW_) * MH
end
local KINDS = { home = Color3.fromRGB(198, 132, 92), flat = Color3.fromRGB(150, 142, 132), centre = Color3.fromRGB(112, 128, 150), shop = Color3.fromRGB(204, 92, 70), work = Color3.fromRGB(150, 128, 88) }
local AREAS = { army = Color3.fromRGB(150, 146, 104), green = Color3.fromRGB(132, 164, 100), shop = Color3.fromRGB(214, 200, 176), home = Color3.fromRGB(182, 190, 134), work = Color3.fromRGB(194, 184, 158),
	flat = Color3.fromRGB(186, 190, 160), centre = Color3.fromRGB(204, 200, 192) }

function draw.map()
	local have = Kit.map(a("Have")).map
	local tall = upright()
	local w, h = tall and 560 or 776, tall and 860 or 580
	head("КАРТА · " .. (a("Place") or ""), w, h)
	table.clear(dots)
	if not have then
		Kit.text("No", "Карты ещё нет", 34, 20, h / 2 - 80, w - 40, 50, Kit.White, window, true)
		Kit.text("How", "Купи её в убежище: плита «Карта местности» справа, если войти с улицы", 21, 40, h / 2 - 20, w - 80, 70, Kit.Grey, window)
		return
	end
	MH = tall and 640 or h - 76
	MW = MH * 2 * LEFT_ / (TOP_ - LOW_)
	if tall and MW > w - 40 then
		MW = w - 40
		MH = MW * (TOP_ - LOW_) / (2 * LEFT_)
	end
	MX, MY = 20, 66
	local paper = Kit.frame("Paper", MX, MY, MW, MH, Color3.fromRGB(196, 186, 150), window)
	Kit.stroke(paper, Color3.fromRGB(96, 84, 56), 3)
	local plan = World.plan(a("Seed"), a("Day"))
	local g = plan.theme.ground
	paper.BackgroundColor3 = Color3.fromRGB(g[1], g[2], g[3]):Lerp(Color3.fromRGB(214, 204, 168), 0.5)
	local function rect(name: string, x: number, z: number, sx: number, sz: number, color: Color3): Frame
		local px, py = onMap(x, z)
		local pw, ph = sx / (2 * LEFT_) * MW, sz / (TOP_ - LOW_) * MH
		return Kit.frame(name, px - MX - pw / 2, py - MY - ph / 2, pw, ph, color, paper)
	end
	local grey = Color3.fromRGB(104, 104, 106)
	local Town = World.Town
	for i, d in ipairs(Town.Districts) do
		Kit.round(rect("Area" .. i, (d[3] + d[4]) / 2, (d[5] + d[6]) / 2, d[4] - d[3], d[6] - d[5], AREAS[d[2]]), 3)
	end
	for i, r in ipairs(Town.Roads) do
		rect("Road" .. i, (r[1] + r[2]) / 2, (r[3] + r[4]) / 2, r[2] - r[1], r[4] - r[3], grey)
	end
	rect("Rails", 0, 677, 2 * LEFT_, 5, Color3.fromRGB(92, 76, 62))
	rect("Bunker", 0, -20, 64, 36, Color3.fromRGB(56, 62, 60))
	for i, q in ipairs(Town.Houses) do
		local f = rect("House" .. i, (q[1] + q[2]) / 2, (q[3] + q[4]) / 2, q[2] - q[1], q[4] - q[3], KINDS[q[5]])
		Kit.stroke(f, Color3.fromRGB(70, 62, 52), 1)
	end
	for i, lot in ipairs(plan.lots) do
		local c = World.Colors[lot.name]
		local f = rect("Lot" .. i, lot.x, lot.z, 38, 36, Color3.fromRGB(c[1], c[2], c[3]))
		Kit.round(f, 6)
		Kit.stroke(f, Kit.Ink, 1)
	end
	for i, d in ipairs(Town.Districts) do
		if d[1] ~= "БУНКЕР" then
			local x, y = onMap((d[3] + d[4]) / 2, (d[5] + d[6]) / 2)
			local wide = math.max(96, (d[4] - d[3]) / (2 * LEFT_) * MW)
			local t = Kit.text("Area", d[1], 14, x - MX - wide / 2, y - MY - 9, wide, 18, Kit.White, paper, true)
			t.ZIndex = 3
		end
	end
	local bx, by = onMap(0, 26)
	Kit.text("B", "БУНКЕР", 15, bx - MX - 50, by - MY - 10, 100, 20, Kit.Yellow, paper, true)
	-- what is what
	local lx, ly = tall and 20 or MX + MW + 24, tall and MY + MH + 10 or 70
	local lw = tall and w - 40 or w - lx - 20
	local rows = { { "Ты и друзья", Kit.Green }, { "Скупщик (каждый 7-й день)", Kit.Yellow }, { "Дроп (дни 5, 12, 19...)", Kit.Red } }
	if Kit.map(a("Have")).cameras then
		table.insert(rows, { "Зомби", Color3.fromRGB(120, 30, 90) })
	end
	for i, r in ipairs(rows) do
		local d = Kit.frame("Dot", lx, ly + (i - 1) * 32 + 4, 18, 18, r[2], window)
		Kit.round(d, 9)
		Kit.text("Row" .. i, r[1], 18, lx + 28, ly + (i - 1) * 32, lw - 28, 26, Kit.White, window, false, LEFT)
	end
	local rest = World.Days - ((a("Day") or 1) - 1) % World.Days
	local drop = a("Drop")
	local info = Kit.text("Info", "Погода и находки сменятся через " .. rest .. " дн.\nСкупщик " .. (a("Trader") and "уже здесь" or "через " .. (7 - (a("Day") or 1) % 7) .. " дн.") .. "\n" .. (drop and "ДРОП УПАЛ! Ищи красный дым" or "Дроп через " .. ((5 - (a("Day") or 1)) % 7) .. " дн."), 19,
		lx, tall and ly or ly + 150, lw, 110, Kit.Grey, window, false, tall and Enum.TextXAlignment.Right or LEFT)
	info.TextYAlignment = Enum.TextYAlignment.Top
end

local function dot(i: number, x: number, z: number, color: Color3, size: number)
	local paper = window:FindFirstChild("Paper")
	if not paper then
		return
	end
	local d = dots[i]
	if not d or d.Parent ~= paper then
		d = Kit.make("Frame", { Name = "Mark", AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5 }, paper)
		Kit.round(d, 12)
		Kit.stroke(d, Kit.Ink, 2)
		dots[i] = d
	end
	local px, py = onMap(math.clamp(x, -LEFT_, LEFT_), math.clamp(z, LOW_, TOP_))
	d.Position, d.Size, d.BackgroundColor3, d.Visible = UDim2.fromOffset(px - MX, py - MY), UDim2.fromOffset(size, size), color, true
end

local function marks()
	local n = 0
	local function next_(x: number, z: number, color: Color3, size: number)
		n += 1
		dot(n, x, z, color, size)
	end
	if Kit.map(a("Have")).cameras and a("Power") then
		for _, one in pairs(Swarm.all) do
			if not one.fall then
				next_(one.x, one.z, Color3.fromRGB(120, 30, 90), 9)
			end
		end
	end
	if a("Trader") then
		next_(21, 23, Kit.Yellow, 16)
	end
	local x, z = string.match(a("Drop") or "", "(-?%d+),(-?%d+)")
	if x then
		next_(tonumber(x) :: number, tonumber(z) :: number, Kit.Red, 18)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			next_(root.Position.X, root.Position.Z, p == player and Kit.Green or Color3.fromRGB(80, 170, 240), 15)
		end
	end
	for i = n + 1, #dots do
		dots[i].Visible = false
	end
end

-- ----------------------------------------------------------------
function Windows.open(name: string)
	if not draw[name] then
		return
	end
	Windows.name = name
	gui.Enabled = true
	draw[name]()
end

function Windows.close()
	Windows.name = nil
	gui.Enabled = false
	window:ClearAllChildren()
end

function Windows.touch()                                        -- something has changed
	dirty = true
end

local slow = 0
function Windows.step(dt: number)
	local name = Windows.name
	if not name then
		dirty = false
		return
	end
	if dirty then
		dirty = false
		if name ~= "map" then
			draw[name]()
		end
	end
	if name == "map" then
		slow += dt
		if slow > 0.15 then
			slow = 0
			marks()
		end
	elseif name == "trader" and not a("Trader") then
		Windows.close()
	end
end

function Windows.start(me: Player, st: Instance, fire: (...any) -> ())
	player, state, send = me, st, fire
	gui = Kit.screen("Windows", 6, me)
	gui.Enabled = false
	window = Kit.make("Frame", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Kit.Panel, Active = true }, gui)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if Windows.name then
			draw[Windows.name]()
		end
	end)
end

return Windows
