-- Runs the real GUI code in the mock and uses it like a player. SHOTS = also print pictures for the preview.
local checks, failed = 0, 0
local function ok(condition, text)
	checks += 1
	if not condition then
		failed += 1
		print("FAIL " .. text)
	end
end
local function eq(a, b, text) ok(a == b, string.format("%s: %s, expected %s", text, tostring(a), tostring(b))) end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local loaded = {}
function require(module)
	if loaded[module] == nil then loaded[module] = SOURCE_OF[module](module) end
	return loaded[module]
end
SOURCE_OF = {}
local function module(parent, name, source)
	local m = M.create("ModuleScript", name, parent)
	SOURCE_OF[m] = source
	return m
end
local GameGui = M.create("Folder", "GameGui", ReplicatedStorage)
local folders = { [""] = GameGui, Components = M.create("Folder", "Components", GameGui), Controllers = M.create("Folder", "Controllers", GameGui) }
for path, source in pairs(SOURCES) do
	local dir, name = string.match(path, "^(.-)/?([^/]+)$")
	if folders[dir] then module(folders[dir], name, source) end
end
M.remotes(M.create("Folder", "Remotes", GameGui))
module(ReplicatedStorage, "MapConfig", SOURCES["map/MapConfig"])
local MapConfig = require(ReplicatedStorage.MapConfig)
local map = M.create("Folder", "CanyonMap", workspace)
for _, w in ipairs(MapConfig.Worlds) do
	local f = M.create("Folder", w.folder, map)
	M.create("Folder", "Terrain", f)
	M.create("Folder", "Decorations", f)
end
local function decorated()
	local s = ""
	for _, w in ipairs(MapConfig.Worlds) do s ..= map[w.folder]:FindFirstChild("Decorations") and "1" or "0" end
	return s
end

local function start(w, h, touch, z, tools, saved)
	M.device(w, h, touch)
	if saved then M.saved.p1 = saved end
	SOURCES["server/GuiServer"](nil)
	M.join()
	M.step(0.1)
	M.spawnCharacter(z or 20, tools)
	SOURCES["client/GuiClient"](nil)
	M.step(1.5)
end
local function shot(name, note)
	if SHOTS then print("DUMP " .. name .. "\t" .. (note or "") .. "\t" .. M.screen.w .. "\t" .. M.screen.h .. "\t" .. tostring(M.touch) .. "\t" .. M.dump()) end
end
local function hud() return M.playerGui.GameHud end
local function win(name) return M.playerGui.GameWindows[name] end
local function text(o) return M.get(o, "Text") end

local ITEMS = {
	{ "Деревянный меч", "sword", "Простой меч для первых боёв." }, { "Нож", "knife", "Лёгкий и быстрый." },
	{ "Молот", "hammer", "Медленный, но тяжёлый." }, { "Ящик", nil, nil }, { "Нож", "knife", "Второй нож с таким же названием." },
	{ "Очень длинное название предмета", "sword", "Проверка длинного названия и длинного описания: текст должен переноситься и не вылезать за карточку." },
	{ "Стальной меч", "sword", "Острее деревянного." },
}

local SCENARIO = {}

-- every button on a computer
function SCENARIO.desktop()
	start(1280, 720, false, 20, nil)
	local bar, stats, hot = hud().TopBar, hud().Stats, hud().Hotbar
	eq(M.core.Backpack, false, "standard backpack bar is off")
	eq(text(stats.Coins.Panel.Value), "0", "coins start at 0")
	eq(M.player:GetAttribute("Strength"), 0, "server made Strength")
	shot("pc_start", "Старт: предметов ещё нет, числа 0")

	-- numbers move smoothly to the new value
	M.player:SetAttribute("Coins", 12345)
	M.step(0.1)
	local middle = text(stats.Coins.Panel.Value)
	M.step(0.6)
	ok(middle ~= "0" and middle ~= "12.3K", "smooth transition, got " .. middle)
	eq(text(stats.Coins.Panel.Value), "12.3K", "coins short")
	M.player:SetAttribute("Strength", 987)
	M.player:SetAttribute("Money", 4500000)
	M.step(0.6)
	eq(text(stats.Money.Panel.Value), "4.5M", "money short")
	M.click(stats.Details.Button)
	eq(text(stats.Coins.Panel.Value), "12 345", "exact number")
	shot("pc_details", "Точные числа по стрелке")
	M.click(stats.Details.Button)
	eq(text(stats.Coins.Panel.Value), "12.3K", "short again")

	-- chat
	eq(M.chatWindow.Enabled, true, "chat open on a computer")
	M.click(bar.Main.Panel.Buttons.Chat.Button)
	eq(M.chatWindow.Enabled, false, "chat closed")
	eq(M.chatInput.Enabled, false, "chat input closed")
	M.click(bar.Main.Panel.Buttons.Chat.Button)
	eq(M.chatWindow.Enabled, true, "chat opened again")

	-- friends
	M.click(bar.Main.Panel.Buttons.Friends.Button)
	M.step(0.4)
	eq(win("Toast").Visible, true, "message when invites do not work")
	eq(M.invites, 0, "no invite window")
	M.canInvite = true
	M.click(bar.Main.Panel.Buttons.Friends.Button)
	M.step(0.4)
	eq(M.invites, 1, "invite window")
	M.step(4)
	eq(win("Toast").Visible, false, "message is gone")

	-- empty inventory
	M.click(bar.Bag.Panel.Buttons.Backpack.Button)
	eq(win("Inventory").Visible, true, "inventory opens")
	eq(win("Inventory").Panel.Body.Empty.Visible, true, "empty state")
	shot("pc_inventory_empty", "Пустой рюкзак")
	M.click(win("Inventory").Panel.Header.Close.Button)
	eq(win("Inventory").Visible, false, "close button")
	eq(win("Dimmer").Visible, false, "dimmer is gone")

	-- weapons appear
	for _, t in ipairs(ITEMS) do M.tool(t[1], t[2], t[3]) end
	M.step(0.4)
	local count = bar.Bag.Panel.Buttons.Backpack.Count
	eq(text(count.TextLabel), "7", "count on the backpack")
	M.key("One")
	local character = M.player.Character
	eq(character:FindFirstChildOfClass("Tool").Name, "Деревянный меч", "key 1 equips")
	eq(hot.Equipped.Visible, true, "name above the bar")
	shot("pc_hotbar", "Оружие в панели (тестовые предметы)")
	M.key("Three")
	eq(character:FindFirstChildOfClass("Tool").Name, "Молот", "key 3 switches")
	M.key("Three")
	eq(character:FindFirstChildOfClass("Tool"), nil, "key 3 again puts away")
	M.click(hot.Panel.Slot2.Button)
	eq(character:FindFirstChildOfClass("Tool").Name, "Нож", "click equips")
	M.click(hot.Panel.Slot4.Button)
	eq(character:FindFirstChildOfClass("Tool").Name, "Ящик", "click switches")
	M.key("Five", true)
	eq(character:FindFirstChildOfClass("Tool").Name, "Ящик", "keys do nothing while typing")
	M.bumper("x", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.ButtonR1 })
	M.step(0.2)
	eq(character:FindFirstChildOfClass("Tool").Name, "Нож", "gamepad bumper")
	eq(#character:GetChildren(), 3, "only one tool in the hands")

	-- inventory with items
	M.key("B")
	local inv = win("Inventory").Panel
	eq(text(inv.Header.Title), "Рюкзак · 7", "title with the count")
	local grid, card = inv.Body.Grid, inv.Body.Details
	M.click(grid.Item7.Button)
	eq(text(card.ItemName), "Стальной меч", "item chosen")
	eq(text(card.Equip.Button.Face.Label), "Взять в руки", "button text")
	M.click(card.Equip.Button)
	eq(character:FindFirstChildOfClass("Tool").Name, "Стальной меч", "equip from the inventory")
	eq(text(card.Equip.Button.Face.Label), "Убрать", "button text changed")
	eq(text(card.State), "В руках", "state")
	M.click(card.Slots.Slot1.Button)
	shot("pc_inventory", "Рюкзак (тестовые предметы)")
	M.click(card.Equip.Button)
	eq(character:FindFirstChildOfClass("Tool"), nil, "unequip from the inventory")
	M.click(grid.Item2.Button)
	M.click(card.Slots.Slot3.Button)
	M.click(grid.Item6.Button)
	shot("pc_inventory_long", "Длинные тексты")
	-- click past the window closes it
	local p = M.press(30, 400) M.release(p, 30, 400) M.step(0.4)
	eq(win("Inventory").Visible, false, "click outside closes")
	M.key("One")
	eq(character:FindFirstChildOfClass("Tool").Name, "Стальной меч", "item moved to slot 1")
	M.key("Two")
	eq(character:FindFirstChildOfClass("Tool").Name, "Молот", "items changed places")
	-- item removed by the game
	M.player.Backpack["Стальной меч"]:Destroy()
	M.step(0.2)
	M.key("One")
	ok(M.player.Character:FindFirstChildOfClass("Tool").Name ~= "Молот", "an item from the backpack takes the free slot")
	for _, t in ipairs(M.player.Backpack:GetChildren()) do t:Destroy() end
	M.step(0.2)
	eq(#hot.Panel.Slot3.Button.IconBox:GetChildren(), 0, "slot of a removed item is empty")
	-- respawn: slots stay
	M.spawnCharacter(300, { ITEMS[1], ITEMS[2], ITEMS[3], ITEMS[4] })
	M.step(0.5)
	M.key("Two")
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Молот", "slots survive the respawn")
	M.player.Character.Humanoid.Health = 0
	M.key("Three")
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Молот", "nothing changes after death")
	M.player.Character.Humanoid.Health = 100

	-- menu
	M.key("M")
	local menu = win("Menu").Panel.Body
	eq(text(menu.Player.Place), "Мир 2 · Ягодная роща  ·  Поле 1 из 3", "world from MapConfig")
	eq(text(menu.Stats.Coins.Value), "12 345", "exact coins in the menu")
	shot("pc_menu", "Меню")
	M.click(menu.Buttons.Settings.Button)
	eq(win("Menu").Visible, false, "menu closed by another window")
	eq(win("Settings").Visible, true, "settings from the menu")
	M.click(win("Settings").Panel.Header.Close.Button)
	M.click(bar.Main.Panel.Buttons.Menu.Button)
	M.click(menu.Buttons.Backpack.Button)
	eq(win("Inventory").Visible, true, "inventory from the menu")
	eq(win("Dimmer").Visible, true, "dimmer stays")
	M.key("M")
	M.click(menu.Buttons.Friends.Button)
	M.step(0.3)
	eq(M.invites, 2, "friends from the menu")
	M.click(menu.Continue.Button)
	eq(win("Menu").Visible, false, "continue closes the menu")

	-- fast opening and closing
	for _ = 1, 5 do M.key("B") M.key("M") end
	M.key("M") M.step(1)
	local visible = 0
	for _, n in ipairs({ "Menu", "Inventory", "Settings" }) do visible += win(n).Visible and 1 or 0 end
	ok(visible <= 1, "at most one window")
	if win("Dimmer").Visible then M.key("M") M.step(1) end
	if win("Dimmer").Visible then M.key("M") M.step(1) end
	eq(win("Dimmer").Visible, false, "nothing stays on the screen")

	-- leaderstats have priority over attributes
	local ls = M.create("Folder", "leaderstats")
	local coins = M.create("IntValue", "Coins", ls)
	coins.Value = 77
	ls.Parent = M.player
	M.step(0.6)
	eq(text(stats.Coins.Panel.Value), "77", "leaderstats used")
	coins.Value = 78
	M.step(0.6)
	eq(text(stats.Coins.Panel.Value), "78", "leaderstats update")
end

-- settings: every control, saving, coming back
function SCENARIO.settings()
	start(1280, 720, false, 1700, nil)
	local SoundService = game:GetService("SoundService")
	local bar = hud().TopBar
	local song = M.create("Sound", "Song", SoundService)
	local hit = M.create("Sound", "Hit", workspace)
	M.step(0.1)
	song.Looped = true
	local music2 = M.create("Sound", "MenuMusic", workspace)
	M.step(0.1)
	eq(hit.SoundGroup, SoundService.SFX, "effect goes to SFX")
	eq(music2.SoundGroup, SoundService.Music, "music goes to Music")
	M.click(bar.Gear.Panel.Buttons.Settings.Button)
	local list = win("Settings").Panel.Body.List
	eq(text(win("Settings").Panel.Body.Note), "Настройки сохраняются автоматически", "note")
	local rows = {}
	for _, r in ipairs(list:GetChildren()) do if r.Name == "Row" then table.insert(rows, r) end end
	eq(#rows, 6, "rows")
	eq(SoundService.Music.Volume, 0.7, "default music volume")
	shot("pc_settings", "Настройки")

	-- drag the music slider
	local track = rows[1].Slider.Track
	local b = M.box(track)
	local y = b.y + b.h / 2
	local p = M.press(b.x + b.w * 0.7, y)
	M.drag(p, b.x + b.w * 0.3, y)
	eq(SoundService.Music.Volume, 0.3, "volume while dragging")
	M.drag(p, b.x - 200, y)
	eq(SoundService.Music.Volume, 0, "volume 0 past the edge")
	M.drag(p, b.x + b.w * 0.25, y)
	M.release(p, b.x + b.w * 0.25, y)
	M.drag(p, b.x + b.w, y)
	eq(SoundService.Music.Volume, 0.25, "nothing moves after release")
	eq(text(rows[1].Percent), "25%", "percent")
	b = M.box(rows[2].Slider.Track)
	p = M.press(b.x + b.w, b.y + b.h / 2) M.release(p, b.x + b.w, b.y + b.h / 2)
	eq(SoundService.SFX.Volume, 1, "effects volume by click")

	-- graphics; the player stands in world 8
	eq(decorated(), "111111111111111", "high: everything visible")
	M.click(rows[3].Segmented.Option1)
	M.step(1)
	eq(decorated(), "000000111000000", "low: worlds 7-9")
	M.data[M.player.Character.HumanoidRootPart].p.Position = Vector3.new(0, 3, 20)
	M.step(3)
	eq(decorated(), "110000000000000", "low: follows the player")
	M.click(rows[3].Segmented.Option2)
	M.step(1)
	eq(decorated(), "111100000000000", "medium")
	M.click(rows[3].Segmented.Option3)
	M.step(1)
	eq(decorated(), "111111111111111", "high again")
	M.click(rows[3].Segmented.Option2)

	-- interface
	M.click(rows[5].Switch)
	eq(hud().Stats.Visible, false, "stats hidden")
	M.click(rows[6].Switch)
	eq(hud().Hotbar.Visible, false, "bar hidden")
	M.click(rows[6].Switch)
	M.click(rows[4].Switch)
	eq(hud().Hotbar.Visible, false, "everything hidden")
	eq(bar.Main.Visible, false, "buttons hidden")
	eq(bar.Gear.Visible, true, "gear stays")
	M.click(win("Settings").Panel.Header.Close.Button)
	shot("pc_hidden", "Интерфейс выключен: остаётся только шестерёнка")
	M.click(bar.Gear.Panel.Buttons.Settings.Button)
	M.click(rows[4].Switch)
	eq(hud().Hotbar.Visible, true, "everything back")
	eq(hud().Stats.Visible, false, "stats still hidden")
	M.step(1)
	ok(M.sent <= 14, "few messages to the server: " .. M.sent)
	eq(M.storeWrites, 0, "nothing written while playing")
	M.leave()
	M.step(1)
	eq(M.storeWrites, 1, "written once on leaving")
	local s = M.saved.p1
	eq(s.music, 0.25, "saved music") eq(s.sfx, 1, "saved effects") eq(s.graphics, 2, "saved graphics")
	eq(s.showStats, false, "saved switch") eq(s.showInterface, true, "saved switch 2")
end

-- saved settings come back; bad data and bad messages do no harm
function SCENARIO.restore()
	start(1280, 720, false, 20, nil, { music = 5, sfx = "loud", graphics = 1, showStats = false, hack = true })
	local SoundService = game:GetService("SoundService")
	eq(SoundService.Music.Volume, 1, "too big number is limited")
	eq(SoundService.SFX.Volume, 0.8, "wrong type becomes default")
	eq(hud().Stats.Visible, false, "switch restored")
	M.step(1)
	eq(decorated(), "110000000000000", "graphics restored")
	local ev = GameGui.Remotes.SaveSettings
	for _, bad in { 5, "x", { music = 0 / 0, graphics = 99, sfx = -3, showStats = 1, extra = string.rep("a", 1000) } } do
		ev:FireServer(bad)
	end
	M.step(0.5)
	M.leave() M.step(1)
	local s = M.saved.p1
	eq(s.music, 0.7, "NaN replaced") eq(s.graphics, 3, "graphics limited") eq(s.sfx, 0, "effects limited")
	eq(s.extra, nil, "unknown keys dropped") eq(s.showStats, true, "wrong type replaced")
end

-- the data store does not answer (Studio without API access)
function SCENARIO.noStore()
	M.storeDown = true
	start(1280, 720, false, 20, nil)
	M.click(hud().TopBar.Gear.Panel.Buttons.Settings.Button)
	eq(text(win("Settings").Panel.Body.Note), "Сохранение недоступно: действует до выхода", "honest note")
	M.leave() M.step(1)
end

-- a change made before the saved settings arrive does not erase the others
function SCENARIO.slowStore()
	M.storeDelay = 4
	start(1280, 720, false, 20, nil, { music = 0.1, sfx = 0.2, graphics = 2, showInterface = true, showStats = true, showHotbar = true })
	M.click(hud().TopBar.Gear.Panel.Buttons.Settings.Button)
	local rows = {}
	for _, r in ipairs(win("Settings").Panel.Body.List:GetChildren()) do if r.Name == "Row" then table.insert(rows, r) end end
	M.click(rows[5].Switch)
	M.step(6)
	M.close() M.step(1)
	local s = M.saved.p1
	eq(s.showStats, false, "early change kept") eq(s.music, 0.1, "other settings kept") eq(s.sfx, 0.2, "other settings kept 2")
end

-- touch: every size, taps, sliding, the movement controls stay free
local function touchTour(name, w, h)
	start(w, h, true, 1000, { ITEMS[1], ITEMS[2], ITEMS[3] })
	M.player:SetAttribute("Coins", 12345) M.player:SetAttribute("Money", 4500000) M.player:SetAttribute("Strength", 987)
	M.step(0.6)
	eq(M.chatWindow.Enabled, false, "chat closed on touch screens")
	local hot = hud().Hotbar
	M.click(hot.Panel.Slot1.Button)
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Деревянный меч", name .. ": tap equips")
	eq(hot.Panel.Slot1.Button.Key.Visible, false, "no key hints")
	shot(name .. "_hud", "HUD")
	M.click(hud().TopBar.Bag.Panel.Buttons.Backpack.Button)
	M.click(win("Inventory").Panel.Body.Grid.Item2.Button)
	shot(name .. "_inventory", "Рюкзак")
	M.click(win("Inventory").Panel.Body.Details.Equip.Button)
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Нож", name .. ": equip in the window")
	M.click(win("Inventory").Panel.Header.Close.Button)
	M.click(hud().TopBar.Main.Panel.Buttons.Menu.Button)
	shot(name .. "_menu", "Меню")
	M.click(win("Menu").Panel.Body.Continue.Button)
	M.click(hud().TopBar.Gear.Panel.Buttons.Settings.Button)
	local list = win("Settings").Panel.Body.List
	shot(name .. "_settings", "Настройки")
	local b = M.box(list.Row.Slider.Track)
	local p = M.press(b.x + b.w * 0.7, b.y + b.h / 2)
	eq(list.ScrollingEnabled, false, "page does not scroll while sliding")
	M.drag(p, b.x + b.w * 0.5, b.y + 30)
	M.release(p, b.x + b.w * 0.5, b.y + 30)
	eq(game:GetService("SoundService").Music.Volume, 0.5, name .. ": slider by finger")
	eq(list.ScrollingEnabled, true, "page scrolls again")
	-- the last row can be reached by scrolling
	local lb = M.box(list)
	list.CanvasPosition = Vector2.new(0, 10000)
	local rows = {}
	for _, r in ipairs(list:GetChildren()) do if r.Name == "Row" then table.insert(rows, r) end end
	local last = M.box(rows[#rows])
	ok(last.y + last.h <= lb.y + lb.h + 1, name .. ": last setting is reachable")
	M.click(rows[#rows].Switch)
	eq(hot.Visible, false, name .. ": switch by finger")
end
function SCENARIO.phone_small() touchTour("phone_small", 640, 360) end
function SCENARIO.phone() touchTour("phone", 844, 390) end
function SCENARIO.phone_upright() touchTour("phone_upright", 390, 844) end
function SCENARIO.tablet() touchTour("tablet", 1024, 768) end
-- the three real weapons on a computer: icons are made from the models
function SCENARIO.weapons()
	start(1280, 720, false, 20, { ITEMS[1], ITEMS[2], ITEMS[3] })
	local hot = hud().Hotbar.Panel
	for i = 1, 3 do
		local icon = hot["Slot" .. i].Button.IconBox:FindFirstChildOfClass("ViewportFrame")
		ok(icon ~= nil and icon.CurrentCamera ~= nil, "icon " .. i .. " shows the model")
		for _, o in ipairs(icon:GetDescendants()) do ok(o:IsA("BasePart") or o:IsA("Camera"), "only parts in the icon") end
	end
	shot("weapons_hud", "")
	local character = M.player.Character
	for i, key in ipairs({ "One", "Two", "Three" }) do
		M.key(key)
		eq(character:FindFirstChildOfClass("Tool").Name, ITEMS[i][1], "equip")
		shot("weapons_hot" .. i, "")
	end
	M.key("B")
	local body = win("Inventory").Panel.Body
	local before = body.Grid.Item1
	for i = 1, 3 do
		M.click(body.Grid["Item" .. i].Button)
		eq(text(body.Details.ItemName), ITEMS[i][1], "name")
		eq(text(body.Details.About), WEAPONS[ITEMS[i][1]].tip, "description")
		eq(text(body.Details.SlotTitle), "Слот на панели: " .. i, "slot")
		shot("weapons_bag" .. i, "")
		M.click(body.Details.Equip.Button)
		eq(character:FindFirstChildOfClass("Tool") and character:FindFirstChildOfClass("Tool").Name, i < 3 and ITEMS[i][1] or ITEMS[3][1], "button")
		eq(body.Grid["Item" .. i].Button.InHands.Visible, true, "mark of the item in the hands")
	end
	eq(body.Grid.Item1, before, "cards are not rebuilt when the weapon changes")
	-- the parts of a Tool may come later than the Tool
	M.lateParts = 0.3
	M.spawnCharacter(20, {})
	M.step(0.2)
	task.spawn(M.tool, "Молот")
	M.step(0.1)
	M.step(1)
	local found = 0
	for i = 1, 5 do found += hot["Slot" .. i].Button.IconBox:FindFirstChildOfClass("ViewportFrame") and 1 or 0 end
	eq(found, 1, "icon appears when the model has arrived")
end

function SCENARIO.fullhd()
	start(1920, 1080, false, 2200, ITEMS)
	M.player:SetAttribute("Coins", 12345) M.player:SetAttribute("Money", 4500000) M.player:SetAttribute("Strength", 987)
	M.key("One")
	M.step(0.6)
	shot("fullhd_hud", "Full HD")
	M.device(1000, 600, false)
	M.step(0.5)
	shot("window_small", "Окно игры уменьшили до 1000x600")
end

-- the Command Bar line that puts GameGui.rbxmx in its places, twice (an update replaces the old version)
function SCENARIO.install()
	local pack = game:GetService("StarterPlayer")
	M.create("StarterPlayerScripts", "StarterPlayerScripts", pack)
	for _ = 1, 2 do
		local box = M.create("Folder", "GameGui_Install", workspace)
		M.create("Folder", "GameGui", M.create("Folder", "ReplicatedStorage", box))
		M.create("Script", "GuiServer", M.create("Folder", "ServerScriptService", box)).Enabled = false
		M.create("LocalScript", "GuiClient", M.create("Folder", "StarterPlayerScripts", box)).Enabled = false
		M.create("Tool", "Нож", M.create("Folder", "StarterPack", box))
		if _ == 1 then M.create("Tool", "Тестовый меч", game:GetService("StarterPack")) M.create("Tool", "Мой лук", game:GetService("StarterPack")) end
		INSTALL()
		eq(#game:GetService("StarterPack"):GetChildren(), 2, "one knife, the player's own item stays, the sample is gone")
		eq(workspace:FindFirstChild("GameGui_Install"), nil, "box removed")
		eq(#pack.StarterPlayerScripts:GetChildren(), 1, "one client script")
		eq(pack.StarterPlayerScripts.GuiClient.Enabled, true, "client script on")
		eq(game:GetService("ServerScriptService").GuiServer.Enabled, true, "server script on")
		eq(#ReplicatedStorage:GetChildren(), 2, "one GameGui")
	end
end

function SCENARIO.numbers()
	local F = require(GameGui.NumberFormat)
	for _, t in { { 0, "0" }, { 999, "999" }, { 9999, "9 999" }, { 10000, "10K" }, { 12399, "12.3K" }, { 999999, "999K" }, { 1000000, "1M" },
		{ 1.25e9, "1.2B" }, { -15000, "-15K" }, { 3e15, "3Qa" }, { 0 / 0, "0" }, { math.huge, "0" } } do eq(F.short(t[1]), t[2], "short " .. t[1]) end
	eq(F.full(1234567), "1 234 567", "full") eq(F.full(-1000), "-1 000", "full negative") eq(F.full(100), "100", "full 100")
	M.device(1280, 720, false)
end

-- ---------------------------------------------------------------- the shops (../shop)
local GOODS = { "Каменный нож", "Золотой нож", "Ледяной кинжал", "Огненный клинок", "Звёздный нож" }
local PLACES = { KnifeShop = Vector3.new(64, 4, -58), SellKnives = Vector3.new(-64, 4, -58), SellPets = Vector3.new(-108, 4, -68) }
local function shopStart(w, h, touch, money, tools)
	local Shop = M.create("Folder", "Shop", ReplicatedStorage)
	module(Shop, "Config", SOURCES["shop/Config"])
	module(Shop, "ShopWindow", SOURCES["shop/ShopWindow"])
	local items = M.create("Folder", "Items", Shop)
	for _, name in ipairs(GOODS) do M.itemTool(name, items) end
	M.action(Shop)
	local place = M.create("Folder", "00_FarmSpawn", map)
	local shops, boards = M.create("Folder", "Shops", place), M.create("Folder", "Leaderboards", place)
	for name, p in pairs(PLACES) do
		local zone = M.create("Part", "Zone", M.create("Model", name, shops))
		M.rawSet(zone, "Position", p)
		M.create("ProximityPrompt", "Open", zone)
	end
	for _, name in ipairs({ "Money", "Coins", "Strength" }) do
		local rows = M.create("Part", "Rows", M.create("Model", name, boards))
		M.create("TextLabel", "Label", M.create("SurfaceGui", "List", rows))
	end
	task.spawn(SOURCES["shop/ShopServer"], nil)
	start(w, h, touch, -168, tools)
	task.spawn(SOURCES["shop/ShopClient"], nil)
	M.step(0.5)
	if money then M.player:SetAttribute("Money", money) M.step(0.6) end
	return shops, boards
end
local function go(name, dz)
	local p = PLACES[name] or Vector3.new(0, 4, -168)
	M.data[M.player.Character.HumanoidRootPart].p.Position = Vector3.new(p.X, 3, p.Z - (dz or 9))
	M.step(0.6)
end
local function money() return M.player:GetAttribute("Money") end
local function shopCards()
	local out = {}
	for _, c in ipairs(win("Shop").Panel.Body.Grid:GetChildren()) do if c.Name == "Card" then table.insert(out, c) end end
	table.sort(out, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	return out
end
local function cardText(i) return text(shopCards()[i].Act.Button.Face.Label) end
local function owned(name)
	local n = 0
	for _, box in ipairs({ M.player.Backpack, M.player.Character }) do for _, t in ipairs(box:GetChildren()) do n += t.Name == name and 1 or 0 end end
	return n
end
local function ask(...)
	local r = nil
	local args = { ... }
	task.spawn(function() r = table.pack(ReplicatedStorage.Shop.Action:InvokeServer(unpack(args))) end)
	M.step(0.3)
	return r[1], r[2]
end

function SCENARIO.shop()
	local shops, boards = shopStart(1280, 720, false, nil, { ITEMS[1], ITEMS[2], ITEMS[3] })
	eq(money(), 250, "money of a new player")
	eq(win("Shop").Visible, false, "closed far from the stalls")
	go("KnifeShop")
	eq(win("Shop").Visible, true, "opens inside the circle")
	eq(text(win("Shop").Panel.Header.Title), "Магазин ножей", "title")
	eq(#shopCards(), 5, "five knives")
	eq(cardText(1), "Купить", "enough for the first") eq(cardText(2), "Не хватает", "not enough for the second")
	eq(text(win("Shop").Panel.Header.Balance), "Деньги: 250", "balance")
	M.click(shopCards()[2].Act.Button) M.step(0.4)
	eq(money(), 250, "nothing is taken") eq(owned(GOODS[2]), 0, "nothing is given")
	M.click(shopCards()[1].Act.Button) M.step(0.4)
	eq(money(), 150, "price is taken") eq(owned(GOODS[1]), 1, "knife is given") eq(cardText(1), "Куплено", "button of a bought knife")
	eq(text(hud().Stats.Money.Panel.Value), "150", "money on the screen")
	M.click(shopCards()[1].Act.Button) M.step(0.4)
	eq(money(), 150, "not sold twice") eq(owned(GOODS[1]), 1, "still one")
	M.player:SetAttribute("Money", 12800) M.step(0.5)
	eq(cardText(4), "Купить", "buttons follow the money")
	M.click(shopCards()[3].Act.Button) M.step(0.4)
	shot("pc_shop_buy", "Магазин ножей")
	M.step(3)
	ok(string.find(text(boards.Money.Rows.List.Label), "1.  Игрок  10.3K", 1, true), "leader board: " .. text(boards.Money.Rows.List.Label))
	-- double click: one purchase
	M.player:SetAttribute("Money", 1200)
	local b = shopCards()[2].Act.Button
	M.click(b) M.click(b) M.step(0.6)
	eq(money(), 700, "double click pays once")
	-- closing, the prompt opens again, walking away closes
	M.click(win("Shop").Panel.Header.Close.Button) M.step(0.4)
	eq(win("Shop").Visible, false, "close button")
	M.step(1) eq(win("Shop").Visible, false, "stays closed while standing here")
	shops.KnifeShop.Zone.Open.Triggered:Fire(M.player) M.step(0.4)
	eq(win("Shop").Visible, true, "prompt opens")
	go("none") eq(win("Shop").Visible, false, "closes on the way out")
	-- another window is not touched by walking away
	M.key("B") go("none", 20) eq(win("Inventory").Visible, true, "backpack stays") M.key("B") M.step(0.4)

	-- selling, also from the hands
	M.player.Character.Humanoid:EquipTool(M.player.Backpack[GOODS[3]]) M.step(0.2)
	go("SellKnives")
	eq(text(win("Shop").Panel.Header.Title), "Продать ножи", "title 2")
	eq(#shopCards(), 3, "only bought knives, no starter weapons")
	eq(text(shopCards()[3].Price), "+$1 250", "half of the price")
	shot("pc_shop_sell", "Продажа ножей")
	M.click(shopCards()[3].Act.Button) M.step(0.4)
	eq(money(), 1950, "money for the knife") eq(owned(GOODS[3]), 0, "knife is gone") eq(#shopCards(), 2, "card is gone")

	-- respawn: bought knives come back, sold ones do not
	M.spawnCharacter(-168, { ITEMS[1], ITEMS[2], ITEMS[3] }) M.step(0.5)
	eq(owned(GOODS[1]), 1, "comes back") eq(owned(GOODS[2]), 1, "comes back 2") eq(owned(GOODS[3]), 0, "sold does not")
	eq(owned("Нож"), 1, "starter weapon is not doubled")
	M.leave() M.step(1)
	eq(M.shopWrites, 1, "saved on leaving") eq(M.shopSaved.money, 1950, "saved money") eq(table.concat(M.shopSaved.knives, ","), GOODS[1] .. "," .. GOODS[2], "saved knives")
end

function SCENARIO.shop_pets()
	shopStart(1280, 720, false, 0, nil)
	go("SellPets")
	eq(text(win("Shop").Panel.Header.Title), "Продать питомцев", "title")
	eq(win("Shop").Panel.Body.Empty.Visible, true, "no pets yet")
	shot("pc_shop_pets", "Питомцев пока нет")
	local cat = M.create("Folder", "Кот")
	cat:SetAttribute("SellPrice", 300.7)
	cat.Parent = M.player.Pets
	M.create("Folder", "Без цены", M.player.Pets)
	M.step(0.3)
	eq(#shopCards(), 1, "a pet with a price appears at once")
	M.click(shopCards()[1].Act.Button) M.step(0.5)
	eq(money(), 300, "money for the pet") eq(#M.player.Pets:GetChildren(), 1, "pet is gone") eq(win("Shop").Panel.Body.Empty.Visible, true, "empty again")
	eq(ask("sellPet", M.player.Pets["Без цены"]), false, "no price, no sale")
	eq(ask("sellPet", M.player.Character), false, "only pets can be sold")
end

-- messages that the window would never send
function SCENARIO.shop_cheat()
	shopStart(1280, 720, false, 1000000, nil)
	local good, why = ask("buy", GOODS[1])
	eq(good, false, "far away") eq(why, "far", "reason")
	go("SellKnives")
	eq(ask("buy", GOODS[1]), false, "buying at the wrong stall")
	eq(ask("sellKnife", GOODS[1]), false, "selling what is not bought")
	eq(ask("sellKnife", "Нож"), false, "starter weapon")
	go("KnifeShop")
	for _, bad in ipairs({ "nope", 5, {}, 0 / 0 }) do eq(ask("buy", bad), false, "bad item") eq(ask(bad, GOODS[1]), false, "bad action") end
	eq(ask("buy", nil), false, "nothing") eq(ask(nil, nil), false, "nothing 2")
	eq(money(), 1000000, "money is the same")
	-- leaderstats of the game are used when they exist
	local ls = M.create("Folder", "leaderstats")
	local v = M.create("IntValue", "Money", ls)
	v.Value = 600
	ls.Parent = M.player
	M.step(0.2)
	eq(ask("buy", GOODS[2]), true, "pays from leaderstats") eq(v.Value, 100, "leaderstats") eq(money(), 1000000, "attribute untouched")
	-- the game closes
	M.close() M.step(0.5)
	eq(M.shopSaved.money, 100, "saved on closing")
end

function SCENARIO.shop_saved()
	M.shopSaved = { money = 777, knives = { GOODS[2], "Удалённый нож", GOODS[5] } }
	M.shopDelay = 3
	shopStart(1280, 720, false, nil, nil)
	go("KnifeShop")
	eq(select(2, ask("buy", GOODS[1])), "wait", "not before the progress is loaded")
	M.step(3)
	eq(money(), 777, "money is back") eq(owned(GOODS[2]), 1, "knife is back") eq(owned(GOODS[5]), 1, "knife is back 2")
	M.step(125)
	eq(M.shopWrites, 1, "saved every two minutes")
end

-- no access to the store: the game works, the old progress is not overwritten
function SCENARIO.shop_noStore()
	M.shopDown = true
	shopStart(1280, 720, false, nil, nil)
	M.step(8)
	eq(money(), 250, "start money")
	go("KnifeShop")
	M.click(shopCards()[1].Act.Button) M.step(0.4)
	eq(owned(GOODS[1]), 1, "buying works")
	M.shopDown = false
	M.leave() M.step(1)
	eq(M.shopWrites, 0, "nothing is written after a failed load")
end

local function shopTour(name, w, h)
	shopStart(w, h, true, 3000, { ITEMS[1], ITEMS[2], ITEMS[3] })
	go("KnifeShop")
	shot(name .. "_shop", "Магазин ножей")
	local grid = win("Shop").Panel.Body.Grid
	grid.CanvasPosition = Vector2.new(0, 10000)
	local g, c = M.box(grid), M.box(shopCards()[5])
	ok(c.y + c.h <= g.y + g.h + 1, name .. ": the last knife is reachable")
	ok(c.x >= g.x and c.x + c.w <= g.x + g.w, name .. ": cards fit the width")
	grid.CanvasPosition = Vector2.new(0, 0)
	M.click(shopCards()[1].Act.Button) M.step(0.4)
	eq(owned(GOODS[1]), 1, name .. ": buying by finger")
	go("SellKnives") shot(name .. "_shopsell", "Продажа ножей")
	M.click(shopCards()[1].Act.Button) M.step(0.4)
	eq(money(), 2950, name .. ": selling by finger")
	eq(win("Shop").Panel.Body.Empty.Visible, true, "nothing left")
	shot(name .. "_shopempty", "Продавать нечего")
end
function SCENARIO.shop_phone_small() shopTour("phone_small", 640, 360) end
function SCENARIO.shop_phone() shopTour("phone", 844, 390) end
function SCENARIO.shop_upright() shopTour("phone_upright", 390, 844) end
function SCENARIO.shop_tablet() shopTour("tablet", 1024, 768) end

function SCENARIO.winter()
	M.device(1280, 720, false)
	local camera = M.create("Camera", "Camera", workspace)
	M.rawSet(workspace, "CurrentCamera", camera)
	SOURCES["shop/WinterClient"](nil)
	local beat = game:GetService("RunService").Heartbeat
	local cloud = workspace.SnowCloud
	for _, t in ipairs({ { -168, true }, { 100, false }, { 5, true }, { 3000, false } }) do
		camera.CFrame = CFrame.new(0, 15, t[1]) * CFrame.Angles(0, math.pi, 0)
		beat:Fire(1 / 60) M.step(0.1)
		eq(cloud.Snow.Enabled, t[2], "snow at z = " .. t[1])
		if t[2] then ok(cloud.CFrame.Position.Z + 65 <= 12.01 and cloud.CFrame.Position.Y == 49, "cloud above, not over the canyon") end
	end
end

M.deferred = DEFERRED
SCENARIO[NAME]()
M.step(0.5)
for _, l in ipairs(M.log) do
	failed += 1
	print("LOG " .. l)
end
print(string.format("%s%s: %d checks, %d failed", NAME, DEFERRED and " (deferred signals)" or "", checks, failed))
