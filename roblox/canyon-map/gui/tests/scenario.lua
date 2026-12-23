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
local function text_(o) return M.get(o, "Text") end
local function topbar() return M.playerGui.GameTopBar.TopBar end
local function stat(name) return text_(hud().Stats[name].Line.Value) end
local function win(name) return M.playerGui.GameWindows[name] end
local function text(o) return M.get(o, "Text") end

local ITEMS = {
	{ "Рогатка", "sword", "Простой меч для первых боёв." }, { "Лук", "knife", "Лёгкий и быстрый." },
	{ "Арбалет", "hammer", "Медленный, но тяжёлый." }, { "Ящик", nil, nil }, { "Лук", "knife", "Второй нож с таким же названием." },
	{ "Очень длинное название предмета", "sword", "Проверка длинного названия и длинного описания: текст должен переноситься и не вылезать за карточку." },
	{ "Стальной меч", "sword", "Острее деревянного." },
}

local SCENARIO = {}

-- every button on a computer
function SCENARIO.desktop()
	start(1280, 720, false, 20, nil)
	local bar, stats, hot = topbar(), hud().Stats, hud().Hotbar
	eq(M.core.Backpack, false, "standard backpack bar is off")
	eq(stat("Money"), "$0", "money starts at 0") eq(M.player:GetAttribute("Coins"), 0, "server made Coins") eq(stats:FindFirstChild("Coins"), nil, "coins are only in the menu")
	eq(M.player:GetAttribute("Strength"), 0, "server made Strength")
	shot("pc_start", "Старт: предметов ещё нет, числа 0")

	-- numbers move smoothly to the new value
	M.player:SetAttribute("Coins", 12345)
	M.player:SetAttribute("Money", 12345)
	M.step(0.1)
	local middle = stat("Money")
	M.step(0.6)
	ok(middle ~= "$0" and middle ~= "$12.3K", "smooth transition, got " .. middle)
	eq(stat("Money"), "$12.3K", "money short") eq(text(stats.Money.Line.Extra), "+$12.3K", "what was added")
	M.player:SetAttribute("Strength", 987)
	M.player:SetAttribute("Money", 4500000)
	M.step(0.6)
	eq(stat("Money"), "$4.5M", "money short") eq(stat("Strength"), "987", "strength")
	M.step(3) eq(text(stats.Money.Line.Extra), "", "the green text goes away")
	M.player:SetAttribute("Money", 4400000) M.step(0.6) eq(text(stats.Money.Line.Extra), "", "nothing green when money is spent") eq(stat("Money"), "$4.4M", "less money")
	eq(M.chatWindow.Enabled, true, "the chat of Roblox is left on")

	-- friends
	M.click(bar.Settings.Button)
	local links = win("Settings").Panel.Body.List.Links
	M.click(links.Friends.Button)
	M.step(0.4)
	eq(win("Toast").Visible, true, "message when invites do not work")
	eq(M.invites, 0, "no invite window")
	M.canInvite = true
	M.click(links.Friends.Button)
	M.step(0.4)
	eq(M.invites, 1, "invite window")
	M.step(4)
	eq(win("Toast").Visible, false, "message is gone")
	M.click(links.Menu.Button)
	eq(win("Menu").Visible, true, "menu from the settings") eq(win("Settings").Visible, false, "one window")
	M.click(win("Menu").Panel.Header.Close.Button)

	-- empty inventory
	M.click(bar.Backpack.Button)
	eq(win("Inventory").Visible, true, "inventory opens")
	eq(win("Inventory").Panel.Body.Empty.Visible, true, "empty state")
	shot("pc_inventory_empty", "Пустой рюкзак")
	M.click(win("Inventory").Panel.Header.Close.Button)
	eq(win("Inventory").Visible, false, "close button")
	eq(win("Dimmer").Visible, false, "dimmer is gone")

	-- weapons appear
	for _, t in ipairs(ITEMS) do M.tool(t[1], t[2], t[3]) end
	M.step(0.4)
	M.key("One")
	local character = M.player.Character
	eq(character:FindFirstChildOfClass("Tool").Name, "Рогатка", "key 1 equips")
	eq(M.get(hot.Slot1.Button.UIStroke, "Transparency"), 0, "the slot is marked") eq(text(hot.Slot1.Button.ItemName), "Рогатка", "name in the slot")
	shot("pc_hotbar", "Оружие в панели (тестовые предметы)")
	M.key("Three")
	eq(character:FindFirstChildOfClass("Tool").Name, "Арбалет", "key 3 switches")
	M.key("Three")
	eq(character:FindFirstChildOfClass("Tool"), nil, "key 3 again puts away")
	M.click(hot.Slot2.Button)
	eq(character:FindFirstChildOfClass("Tool").Name, "Лук", "click equips")
	M.click(hot.Slot4.Button)
	eq(character:FindFirstChildOfClass("Tool").Name, "Ящик", "click switches")
	M.key("Five", true)
	eq(character:FindFirstChildOfClass("Tool").Name, "Ящик", "keys do nothing while typing")
	M.bumper("x", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.ButtonR1 })
	M.step(0.2)
	eq(character:FindFirstChildOfClass("Tool").Name, "Лук", "gamepad bumper")
	local held = 0
	for _, child in ipairs(character:GetChildren()) do held += child:IsA("Tool") and 1 or 0 end
	eq(held, 1, "only one tool in the hands")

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
	eq(character:FindFirstChildOfClass("Tool").Name, "Арбалет", "items changed places")
	-- item removed by the game
	M.player.Backpack["Стальной меч"]:Destroy()
	M.step(0.2)
	M.key("One")
	ok(M.player.Character:FindFirstChildOfClass("Tool").Name ~= "Арбалет", "an item from the backpack takes the free slot")
	for _, t in ipairs(M.player.Backpack:GetChildren()) do t:Destroy() end
	M.step(0.2)
	eq(#hot.Slot3.Button.IconBox:GetChildren(), 0, "slot of a removed item is empty") eq(hot.Slot3.Visible, false, "and hidden")
	-- respawn: slots stay
	M.spawnCharacter(300, { ITEMS[1], ITEMS[2], ITEMS[3], ITEMS[4] })
	M.step(0.5)
	M.key("Two")
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Арбалет", "slots survive the respawn")
	M.player.Character.Humanoid.Health = 0
	M.key("Three")
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Арбалет", "nothing changes after death")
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
	M.key("M")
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
	local coins = M.create("IntValue", "Money", ls)
	coins.Value = 77
	ls.Parent = M.player
	M.step(0.6)
	eq(stat("Money"), "$77", "leaderstats used")
	coins.Value = 78
	M.step(0.6)
	eq(stat("Money"), "$78", "leaderstats update")
end

-- settings: every control, saving, coming back
function SCENARIO.settings()
	start(1280, 720, false, 1700, nil)
	local SoundService = game:GetService("SoundService")
	local bar = topbar()
	local song = M.create("Sound", "Song", SoundService)
	local hit = M.create("Sound", "Hit", workspace)
	M.step(0.1)
	song.Looped = true
	local music2 = M.create("Sound", "MenuMusic", workspace)
	M.step(0.1)
	eq(hit.SoundGroup, SoundService.SFX, "effect goes to SFX")
	eq(music2.SoundGroup, SoundService.Music, "music goes to Music")
	M.click(bar.Settings.Button)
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
	M.click(rows[3].Segmented.Option1.Button)
	M.step(1)
	eq(decorated(), "000000111000000", "low: worlds 7-9")
	M.data[M.player.Character.HumanoidRootPart].p.Position = Vector3.new(0, 3, 20)
	M.step(3)
	eq(decorated(), "110000000000000", "low: follows the player")
	M.click(rows[3].Segmented.Option2.Button)
	M.step(1)
	eq(decorated(), "111100000000000", "medium")
	M.click(rows[3].Segmented.Option3.Button)
	M.step(1)
	eq(decorated(), "111111111111111", "high again")
	M.click(rows[3].Segmented.Option2.Button)

	-- interface
	M.click(rows[5].Switch)
	eq(hud().Stats.Visible, false, "stats hidden")
	M.click(rows[6].Switch)
	eq(hud().Hotbar.Visible, false, "bar hidden")
	M.click(rows[6].Switch)
	M.click(rows[4].Switch)
	eq(hud().Hotbar.Visible, false, "everything hidden")
	eq(bar.Backpack.Visible, false, "buttons hidden")
	eq(bar.Settings.Visible, true, "gear stays")
	M.click(win("Settings").Panel.Header.Close.Button)
	shot("pc_hidden", "Интерфейс выключен: остаётся только шестерёнка")
	M.click(bar.Settings.Button)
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
	M.click(topbar().Settings.Button)
	eq(text(win("Settings").Panel.Body.Note), "Сохранение недоступно: действует до выхода", "honest note")
	M.leave() M.step(1)
end

-- a change made before the saved settings arrive does not erase the others
function SCENARIO.slowStore()
	M.storeDelay = 4
	start(1280, 720, false, 20, nil, { music = 0.1, sfx = 0.2, graphics = 2, showInterface = true, showStats = true, showHotbar = true })
	M.click(topbar().Settings.Button)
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
	eq(M.core.ChatActive, false, "chat closed on touch screens")
	local hot = hud().Hotbar
	M.click(hot.Slot1.Button)
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Рогатка", name .. ": tap equips")
	eq(hot.Slot1.Button.Key.Visible, false, "no key hints")
	shot(name .. "_hud", "HUD")
	M.click(topbar().Backpack.Button)
	M.click(win("Inventory").Panel.Body.Grid.Item2.Button)
	shot(name .. "_inventory", "Рюкзак")
	M.click(win("Inventory").Panel.Body.Details.Equip.Button)
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Лук", name .. ": equip in the window")
	M.click(win("Inventory").Panel.Header.Close.Button)
	M.click(topbar().Settings.Button) M.click(win("Settings").Panel.Body.List.Links.Menu.Button)
	shot(name .. "_menu", "Меню")
	M.click(win("Menu").Panel.Body.Continue.Button)
	M.click(topbar().Settings.Button)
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
-- ropes have drawn pictures (ItemPictures), a tool that is not known there is shown by its model
function SCENARIO.pictures()
	local pictures = require(GameGui.ItemPictures)
	for name in pairs(WEAPONS) do ok(pictures[name] ~= nil, "a picture of " .. name) end
	local ITEMS = { { "Бечёвка" }, { "Стальной трос" }, { "Драконий ус" } }
	start(1280, 720, false, 20, ITEMS)
	local hot = hud().Hotbar
	for i = 1, 3 do
		local box = hot["Slot" .. i].Button.IconBox
		ok(box:FindFirstChild("Icon") ~= nil and #box.Icon:GetDescendants() > 10, "icon " .. i .. " is drawn")
		for _, o in ipairs(box:GetDescendants()) do ok(not o:IsA("ViewportFrame"), "no rough model") end
	end
	shot("ropes_hud", "")
	local character = M.player.Character
	for i, key in ipairs({ "One", "Two", "Three" }) do
		M.key(key)
		eq(character:FindFirstChildOfClass("Tool").Name, ITEMS[i][1], "equip")
		shot("ropes_hot" .. i, "")
	end
	M.key("B")
	local body = win("Inventory").Panel.Body
	local before = body.Grid.Item1
	for i = 1, 3 do
		M.click(body.Grid["Item" .. i].Button)
		eq(text(body.Details.ItemName), ITEMS[i][1], "name")
		eq(text(body.Details.About), WEAPONS[ITEMS[i][1]].tip, "description")
		eq(text(body.Details.SlotTitle), "Слот на панели: " .. i, "slot")
		shot("ropes_bag" .. i, "")
		M.click(body.Details.Equip.Button)
		eq(character:FindFirstChildOfClass("Tool") and character:FindFirstChildOfClass("Tool").Name, i < 3 and ITEMS[i][1] or ITEMS[3][1], "button")
		eq(body.Grid["Item" .. i].Button.Face.InHands.Visible, true, "mark of the item in the hands")
	end
	eq(body.Grid.Item1, before, "cards are not rebuilt when the tool changes")
	-- the parts of a Tool may come later than the Tool
	M.lateParts = 0.3
	M.spawnCharacter(20, {})
	M.step(0.2)
	WEAPONS["Чужой трос"] = WEAPONS["Бечёвка"] task.spawn(M.tool, "Чужой трос")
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
		M.create("Tool", "Лук", M.create("Folder", "StarterPack", box))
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

-- ---------------------------------------------------------------- the game (../game): shops
local GUN = { "Фонарик", nil, "Чужая вещь: игра её не трогает." }
local PLACES = { RopeShop = Vector3.new(74, 4, -62), BaitShop = Vector3.new(120, 4, -76), SellPets = Vector3.new(-74, 4, -62) }
local Shop, Config, Data
local function shopStart(w, h, touch, money, tools, z)
	Shop = M.create("Folder", "Shop", ReplicatedStorage)
	for _, name in ipairs({ "Config", "PetData", "PetParts1", "PetParts2", "PetParts3", "PetModel", "PlayHud", "ShopWindow", "IndexWindow", "PetsWindow", "SideButtons", "ZoneView", "Fx", "Show", "PetMoves", "PullUp", "Tug", "Aim", "Rope", "Sprint", "DailyWindow", "RobuxWindow", "WheelWindow", "Music", "Tutorial", "Sfx", "Company", "Boss", "Decor", "DecorWindow", "RebirthWindow", "AwayWindow", "TradeWindow", "Prizes", "Buy", "SeasonWindow", "CoinWindow", "CodeWindow" }) do module(Shop, name, SOURCES["shop/" .. name]) end
	Config = require(Shop.Config)
	if TWEAK then TWEAK() end
	local items = M.create("Folder", "Items", Shop)
	for _, kind in ipairs({ "rope", "bait" }) do for _, item in ipairs(Config.Goods[kind]) do M.itemTool(item.name, items) end end
	M.action(Shop) M.play(Shop)
	local place = M.create("Folder", "00_FarmSpawn", map)
	local shops, boards, gym, pens = M.create("Folder", "Shops", place), M.create("Folder", "Leaderboards", place), M.create("Folder", "Gym", place), M.create("Folder", "Pens", place)
	local function part(name, parent, x, y, z) local p = M.create("Part", name, parent) M.rawSet(p, "Position", Vector3.new(x, y, z)) return p end
	for name, p in pairs(PLACES) do M.create("ProximityPrompt", "Open", part("Zone", M.create("Model", name, shops), p.X, p.Y, p.Z)) end
	for _, name in ipairs({ "Money", "Coins", "Strength" }) do
		local rows = M.create("Part", "Rows", M.create("Model", name, boards))
		M.create("TextLabel", "Label", M.create("SurfaceGui", "List", rows))
	end
	for i = 1, 6 do
		local bar = M.create("Model", "Bar" .. i, gym)
		M.create("ProximityPrompt", "Train", part("Spot", bar, 5 + i * 15, 5.4, -102))
		local pad, sign = M.create("Model", "Pad", bar), M.create("Model", "Sign", bar)
		part("Plate", pad, 5 + i * 15, 0.3, -116) part("Rim", pad, 5 + i * 15, 0.2, -116)
		for _, name in ipairs({ "Name", "Price" }) do
			local plate = part(name, sign, 5 + i * 15, 9, -109)
			for _, side in ipairs({ "TextFront", "TextBack" }) do M.create("TextLabel", "Label", M.create("SurfaceGui", side, plate)) end
		end
		M.create("BillboardGui", "Alert", part("Mark", bar, 5 + i * 15, 15, -109)).Enabled = false
	end
	for i = 1, 6 do
		local pen = M.create("Model", "Pen" .. i, pens)
		local area = part("Area", pen, i % 2 == 1 and 103 or -103, 4.1, -92 - math.ceil(i / 2) * 58)
		M.rawSet(area, "Size", Vector3.new(82, 8, 36))
		M.create("TextLabel", "Label", M.create("SurfaceGui", "Text", part("Board", M.create("Model", "Sign", pen), 0, 0, 0)))
	end
	part("SpawnLocation", M.create("Folder", "Spawn", place), 0, 0.2, -168)
	local stand = M.create("Model", "Stand", M.create("Folder", "UpdateStand", place))
	for _, name in ipairs({ "Title", "Time", "Sub" }) do M.create("TextLabel", "Label", M.create("SurfaceGui", "Text", part(name, stand, -31, 11, -120))) end
	local zones = M.create("Folder", "CatchZones", map)       -- the same names as in tools/zones.py
	for i, world in ipairs(MapConfig.Worlds) do
		local f = M.create("Folder", string.format("World%02d", i), zones)
		local grid = part("Grid", M.create("Model", "Frame", M.create("Model", "Album", f)), 21, world.floorY + 7, world.startZ + 20)
		M.rawSet(grid, "Size", Vector3.new(16.2, 9.2, 1.5))
		if i > 1 then
			local field = M.create("Model", "Field", M.create("Model", "Barrier", f))
			local wall = part("Wall", field, 0, world.floorY + 43, world.startZ - 1.6) wall.Transparency = 1 wall.CanCollide = true
			local light = part("Curtain", M.create("Model", "Light", field), 0, 10, world.startZ - 1.6) light.Transparency = 0.6 light.CanCollide = false
			M.create("TextLabel", "Label", M.create("SurfaceGui", "Text", part("Quest", M.create("Model", "Board", field), 0, 24, world.startZ - 2.6)))
		end
	end
	local ServerScriptService = game:GetService("ServerScriptService")
	Data = nil
	for _, name in ipairs({ "PlayerData", "Trade", "BossFight", "Purchases", "TopBoard", "Codes" }) do SOURCE_OF[M.create("ModuleScript", name, ServerScriptService)] = SOURCES["shop/" .. name] end
	task.spawn(SOURCES["shop/ShopServer"], nil)
	task.spawn(SOURCES["shop/GameServer"], nil)
	local camera = M.create("Camera", "Camera", workspace)
	M.rawSet(workspace, "CurrentCamera", camera)
	M.rawSet(camera, "FieldOfView", 70) M.rawSet(camera, "CameraType", Enum.CameraType.Custom)
	start(w, h, touch, z or -168, tools)
	Data = require(ServerScriptService.PlayerData)
	task.spawn(SOURCES["shop/ShopClient"], nil)
	task.spawn(SOURCES["shop/PlayClient"], nil)
	task.spawn(function()                             -- frames
		local run = game:GetService("RunService")
		while true do
			local dt = task.wait(1 / 30)
			local root = M.player and M.player.Character and M.player.Character:FindFirstChild("HumanoidRootPart")
			if root and M.get(camera, "CameraType") ~= Enum.CameraType.Scriptable then M.rawSet(camera, "CFrame", CFrame.new(root.Position + Vector3.new(0, 8, -12))) end
			run.Stepped:Fire(0, dt)
			if root then M.solve(M.player.Character) end
			run.RenderStepped:Fire(dt)
		end
	end)
	M.step(0.5)
	if not TUTOR then M.player:SetAttribute("Tutor", nil) M.step(0.2) end          -- only the scenarios of the lesson show it
	if money then M.player:SetAttribute("Money", money) M.step(0.6) end
	return shops, boards
end
local function moveTo(x, z)
	local root = M.player.Character.HumanoidRootPart
	M.rawSet(root, "Position", Vector3.new(x, 3, z))
	M.solve(M.player.Character)
end
local function go(name, dz)
	local p = PLACES[name] or Vector3.new(0, 4, -168)
	moveTo(p.X, p.Z - (dz or 9))
	M.step(0.6)
end
local function money() return M.player:GetAttribute("Money") end
local function shopCards()
	local out = {}
	for _, c in ipairs(win("Shop").Panel.Body.Grid:GetChildren()) do if c.Name == "Card" then table.insert(out, c) end end
	table.sort(out, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	return out
end
local function cardText(i) return text(shopCards()[i].Face.Act.Button.Face.Label) end
local function owned(name)
	local n = 0
	for _, box in ipairs({ M.player.Backpack, M.player.Character }) do for _, t in ipairs(box:GetChildren()) do n += t.Name == name and 1 or 0 end end
	return n
end
local function ask(...)
	local r = nil
	local args = { ... }
	task.spawn(function() r = table.pack(Shop.Action:InvokeServer(unpack(args))) end)
	M.step(0.3)
	return r[1], r[2]
end
local function toast() return text(win("Toast").TextLabel) end

function SCENARIO.shop()
	local shops, boards = shopStart(1280, 720, false, nil, { GUN })
	eq(money(), 250, "money of a new player")
	eq(win("Shop").Visible, false, "closed far from the stalls")
	eq(owned("Бечёвка"), 1, "the first rope is given")
	go("RopeShop")
	eq(win("Shop").Visible, true, "opens inside the circle")
	eq(text(win("Shop").Panel.Header.Title), "Магазин тросов", "title")
	eq(cardText(2), "Купить", "enough for the second") eq(cardText(3), "Не хватает", "not enough for the third")
	eq(text(win("Shop").Panel.Header.Balance), "$250", "balance")
	M.click(shopCards()[3].Face.Act.Button) M.step(0.4)
	eq(money(), 250, "nothing is taken") eq(owned("Морской канат"), 0, "nothing is given")
	M.click(shopCards()[2].Face.Act.Button) M.step(0.4)
	eq(money(), 100, "price is taken") eq(owned("Верёвка"), 1, "the rope is given") eq(cardText(2), "Выбрано", "button of a bought rope")
	eq(stat("Money"), "$100", "money on the screen")
	M.click(shopCards()[2].Face.Act.Button) M.step(0.4)
	eq(money(), 100, "not sold twice") eq(owned("Верёвка"), 1, "still one")
	M.player:SetAttribute("Money", 35300) M.step(0.5)
	eq(cardText(5), "Купить", "buttons follow the money")
	M.click(shopCards()[5].Face.Act.Button) M.step(0.4)
	M.step(3)
	ok(string.find(text(boards.Money.Rows.List.Label), "ЗА ВСЁ ВРЕМЯ\n1.  Игрок  35.3K", 1, true), "leader board: " .. text(boards.Money.Rows.List.Label))
	-- double click: one purchase
	M.player:SetAttribute("Money", 7500)
	local b = shopCards()[4].Face.Act.Button
	M.click(b) M.click(b) M.step(0.6)
	eq(money(), 500, "double click pays once")
	-- closing, the prompt opens again, walking away closes
	M.click(win("Shop").Panel.Header.Close.Button) M.step(0.4)
	eq(win("Shop").Visible, false, "close button")
	M.step(1) eq(win("Shop").Visible, false, "stays closed while standing here")
	shops.RopeShop.Zone.Open.Triggered:Fire(M.player) M.step(0.4)
	eq(win("Shop").Visible, true, "prompt opens")
	go("none") eq(win("Shop").Visible, false, "closes on the way out")
	-- another window is not touched by walking away
	M.key("B") go("none", 20) eq(win("Inventory").Visible, true, "backpack stays") M.key("B") M.step(0.4)
	-- respawn: the chosen rope comes back, things of others are not touched
	M.spawnCharacter(-168, { GUN }) M.step(0.5)
	eq(owned("Живая лиана"), 1, "rope comes back") eq(owned("Бечёвка") + owned("Верёвка"), 0, "one rope at a time") eq(owned(GUN[1]), 1, "a thing of the place itself stays")
	M.leave() M.step(1)
	eq(M.shopWrites, 1, "saved on leaving") eq(M.shopSaved.money, 500, "saved money") eq(M.shopSaved.rope, "Живая лиана", "saved rope")
end

function SCENARIO.shop_gear()
	shopStart(1280, 720, false, 2000, nil)
	go("RopeShop")
	eq(text(win("Shop").Panel.Header.Title), "Магазин тросов", "title") eq(#shopCards(), 10, "ten ropes")
	eq(cardText(1), "Выбрано", "the first rope is chosen") eq(text(shopCards()[1].Face.Price), "Бесплатно", "free") eq(text(shopCards()[2].Face.Info), "Сила +20", "strength of a rope")
	M.click(shopCards()[3].Face.Act.Button) M.step(0.4)
	eq(money(), 500, "paid") eq(M.player:GetAttribute("Rope"), "Морской канат", "chosen at once") eq(owned("Морской канат"), 1, "given") eq(owned("Бечёвка"), 0, "one rope at a time")
	eq(cardText(1), "Выбрать", "the old one can be chosen") eq(cardText(3), "Выбрано", "button")
	shot("pc_shop_ropes", "Магазин тросов")
	M.click(shopCards()[1].Face.Act.Button) M.step(0.4)
	eq(money(), 500, "choosing is free") eq(owned("Бечёвка"), 1, "back to the first") eq(owned("Морской канат"), 0, "put away")
	eq(ask("buy", "Морковка"), false, "bait at the rope stall")
	go("BaitShop")
	eq(#shopCards(), 10, "ten baits") eq(text(shopCards()[2].Face.Info), "Сила 27 · удача x1.3", "numbers of a bait")
	M.click(shopCards()[2].Face.Act.Button) M.step(0.4)
	eq(money(), 380, "paid 2") eq(M.player:GetAttribute("Bait"), "Морковка", "bait is chosen") eq(owned("Морковка"), 0, "a bait is not a tool")
	shot("pc_shop_baits", "Магазин приманок")
	eq(ask("sellWeapon", "Морковка"), false, "nothing but pets can be sold")
	M.leave() M.step(1)
	eq(table.concat(M.shopSaved.gear, ","), "Бечёвка,Морской канат,Хлебная корочка,Морковка", "saved gear") eq(M.shopSaved.rope .. M.shopSaved.bait, "БечёвкаМорковка", "saved choice")
end

function SCENARIO.shop_pets()
	shopStart(1280, 720, false, 0, nil)
	go("SellPets")
	eq(text(win("Shop").Panel.Header.Title), "Продать питомцев", "title")
	eq(win("Shop").Panel.Body.Empty.Visible, true, "no pets yet")
	shot("pc_shop_pets", "Питомцев пока нет")
	for _, i in ipairs({ 1, 4, 48, 38, 100, 120 }) do eq(Data.addPet(M.player, Config.Pets[i]), true, "pet " .. i) end
	M.create("Folder", "Чужой", M.player.Pets)
	M.step(0.3)
	eq(#shopCards(), 6, "pets appear at once") eq(text(shopCards()[1].Face.ItemName), "Золотой дракон", "the dearest first") local epic = nil
	for _, c in ipairs(shopCards()) do if text(c.Face.ItemName) == Config.Pets[38].name then epic = c end end
	eq(epic and text(epic.Face.Info), "+" .. Config.Pets[38].income .. " силы/с", "gives strength")
	shot("pc_shop_pets2", "Продажа питомцев")
	M.player:SetAttribute("Money", 0)
	M.click(shopCards()[6].Face.Act.Button) M.step(0.15)
	ok(M.player.Pets:FindFirstChild("Щенок") == nil, "pet is gone")
	M.step(0.4) ok(money() >= 45, "money for the pet: " .. money())
	eq(ask("sellPet", M.player.Pets["Чужой"]), false, "unknown pets are not sold")
	eq(ask("sellPet", M.player.Character), false, "only pets can be sold") eq(ask("sellPet", nil), false, "nothing")
	for _ = 1, 30 do Data.addPet(M.player, Config.Pets[2]) end
	ok(#M.player.Pets:GetChildren() <= Config.PenPlaces, "the pen has a limit")
	local taken = {}
	for _, o in ipairs(M.player.Pets:GetChildren()) do local slot = o:GetAttribute("Slot") if slot then ok(not taken[slot] and slot <= Config.PenPlaces, "own place") taken[slot] = true end end
end

-- messages that the window would never send
function SCENARIO.shop_cheat()
	shopStart(1280, 720, false, 1000000, nil)
	local good, why = ask("buy", "Верёвка")
	eq(good, false, "far away") eq(why, "far", "reason")
	go("BaitShop")
	eq(ask("buy", "Верёвка"), false, "buying at the wrong stall")
	eq(ask("sellWeapon", "Верёвка"), false, "no selling of things")
	go("RopeShop")
	for _, bad in ipairs({ "nope", 5, {}, 0 / 0, "Лук", "Драконья пушка", "Хлопушка-конфетти" }) do eq(ask("buy", bad), false, "bad item") eq(ask(bad, "Верёвка"), false, "bad action") end
	eq(ask("buy", nil), false, "nothing") eq(ask(nil, nil), false, "nothing 2")
	eq(money(), 1000000, "money is the same")
	-- leaderstats of the game are used when they exist
	local ls = M.create("Folder", "leaderstats")
	local v = M.create("IntValue", "Money", ls)
	v.Value = 1600
	ls.Parent = M.player
	M.step(0.2)
	eq(ask("buy", "Морской канат"), true, "pays from leaderstats") eq(v.Value, 100, "leaderstats") eq(money(), 1000000, "attribute untouched")
	-- the game closes
	M.close() M.step(0.5)
	eq(M.shopSaved.money, 100, "saved on closing")
end

-- a save of an older version with weapons: they are gone, every price comes back once
function SCENARIO.shop_saved()
	M.shopSaved = { money = 777, knives = { "Снежкомёт", "Удалённый нож", "Огнемёт", "Золотой нож", "Рогатка", "Хлопушка-конфетти" } }
	M.shopDelay = 3
	shopStart(1280, 720, false, nil, nil)
	go("RopeShop")
	eq(select(2, ask("buy", "Верёвка")), "wait", "not before the progress is loaded")
	M.step(3)
	local all = 777 + 9000 + 260000 + 1800 + 400
	eq(money(), all, "money is back, with the price of the weapons") eq(owned("Снежкомёт") + owned("Огнемёт"), 0, "no weapons any more")
	eq(M.player:GetAttribute("Strength"), 0, "strength starts at 0") eq(M.player:GetAttribute("Bars"), "", "no bars yet") eq(owned("Бечёвка"), 1, "rope for old players")
	M.step(125)
	eq(M.shopWrites, 1, "saved every two minutes") ok(M.shopSaved.knives == nil or #M.shopSaved.knives == 0, "the weapons are not in the new save")
	M.leave() M.step(1) M.join() M.step(4) eq(money(), all, "the price comes back only once")
end

function SCENARIO.shop_saved2()
	M.shopSaved = {
		money = 10, strength = 1234, knives = {}, gear = { "Бечёвка", "Верёвка", "Сыр", 5 }, rope = "Верёвка", bait = "Драконий ус", pets = { "Щенок", "Хаски", "Нет такого", "Хаски", false },
	}
	shopStart(1280, 720, false, nil, nil)
	eq(M.player:GetAttribute("Strength"), 1234, "strength") eq(M.player:GetAttribute("Bars"), "1|2", "bars that this strength had opened stay") eq(owned("Верёвка"), 1, "chosen rope") eq(M.player:GetAttribute("Bait"), "Хлебная корочка", "a choice that is not possible")
	eq(#M.player.Pets:GetChildren(), 3, "pets are back")
	local before = money()
	M.step(5)
	local perSecond = Config.petByName["Щенок"].income + 2 * Config.petByName["Хаски"].income
	ok(math.abs(money() - before - 5 * perSecond) <= perSecond, "income: " .. money() - before .. " in 5 s, " .. perSecond .. " a second")
	eq(M.player:GetAttribute("World"), 6, "old progress: the worlds of the pets are open") ok(Config.inAlbum(M.player:GetAttribute("Album"), "Хаски"), "and they are in the album")
	eq(#workspace.PlayModels:GetChildren() >= 3, true, "pets are drawn in the pen")
	M.leave() M.step(1)
	eq(#M.shopSaved.pets, 3, "saved pets") eq(M.shopSaved.strength, 1234, "saved strength") eq(table.concat(M.shopSaved.bars, ","), "1,2", "saved bars")
end

-- no access to the store: the game works, the old progress is not overwritten
function SCENARIO.shop_noStore()
	M.shopDown = true
	shopStart(1280, 720, false, nil, nil)
	M.step(8)
	eq(money(), 250, "start money")
	go("RopeShop")
	M.click(shopCards()[2].Face.Act.Button) M.step(0.4)
	eq(owned("Верёвка"), 1, "buying works")
	M.shopDown = false
	M.leave() M.step(1)
	eq(M.shopWrites, 0, "nothing is written after a failed load")
end

-- ---------------------------------------------------------------- the game: training
local function strength() return M.player:GetAttribute("Strength") end
local function panel() return hud().Play end
local function mode() return panel():GetAttribute("Mode") end
local function bigButton() return panel().Panel.Big.Button end
local function tapButton() return hud().Tap.Button end
local function big(name) return M.playerGui.GameShow:FindFirstChild(name) end
-- hands on the crossbar and the way of the body during one pull-up
local function lookAtBody(bar, clicks)
	local c, low, high, miss = M.player.Character, math.huge, -math.huge, 0
	for i = 1, 40 do
		if clicks and i % 10 == 1 then Shop.Play:FireServer("rep") end
		M.step(1 / 30)
		if M.player:GetAttribute("Training") then
			low, high = math.min(low, c.Head.Position.Y), math.max(high, c.Head.Position.Y)
			for _, name in ipairs({ "RightHand", "LeftHand" }) do
				local d = c[name].Position - bar
				miss = math.max(miss, math.sqrt(d.Y ^ 2 + d.Z ^ 2))
			end
		end
	end
	return low - bar.Y, high - bar.Y, miss
end

function SCENARIO.play_train()
	shopStart(1280, 720, false, 40, { GUN })
	eq(mode(), "base", "quest at the spawn") eq(text(panel().Panel.Title), "Поймай питомцев: 6", "quest") eq(text(panel().Panel.Track.Count), "0 / 6", "nothing is done yet")
	shot("pc_play_base", "Задание на спавне")
	local gym = map["00_FarmSpawn"].Gym
	local first = gym.Bar1
	local function sign(bar, name) eq(text(bar.Sign[name].TextFront.Label), text(bar.Sign[name].TextBack.Label), "both sides") return text(bar.Sign[name].TextFront.Label) end
	first.Spot.Train.Triggered:Fire(M.player) M.step(0.3)
	eq(M.player:GetAttribute("Training"), nil, "too far from the bar") M.step(0.3)
	eq(first.Spot.Train.ActionText, "Купить за $50", "price on the button") ok(first.Spot.Train.HoldDuration > 0.3, "not bought by accident") eq(sign(first, "Price"), "$50", "price on the sign") eq(sign(gym.Bar6, "Price"), "$25M", "price on the last sign")
	eq(first.Mark.Alert.Enabled, false, "no mark: not enough money")
	-- the pad: a step on it buys the bar
	moveTo(35, -116) M.step(0.4)
	eq(M.player:GetAttribute("Bars"), "", "no money for the second bar") eq(toast(), "Не хватает $1 160: «Железный турник»", "why") eq(money(), 40, "nothing is taken")
	local sent = M.wishes.bar M.step(2) eq(M.wishes.bar, sent, "one wish for one step") moveTo(20, -124) M.step(0.4) eq(M.wishes.bar, sent, "nothing beside the pad")
	M.player.Character.Humanoid:EquipTool(M.player.Backpack[GUN[1]]) M.step(0.5)
	moveTo(20, -116) M.step(0.4) eq(M.player:GetAttribute("Bars"), "", "the first bar costs money too") eq(toast(), "Не хватает $10: «Деревянный турник»", "how much is missing") shot("pc_play_pad", "Плита: не хватает денег")
	M.player:SetAttribute("Money", 60) M.step(0.7)
	eq(money(), 10, "money comes while standing on the pad: the bar is paid") eq(M.player:GetAttribute("Bars"), "1", "and bought") eq(toast(), "Куплено: Деревянный турник. Тренируйся!", "message") eq(M.player:GetAttribute("Training"), nil, "not on the bar yet")
	shot("pc_play_padbought", "Турник куплен")
	eq(first.Spot.Train.ActionText, "Тренироваться", "the button now") eq(first.Spot.Train.HoldDuration, 0, "without holding") eq(sign(first, "Price"), "КУПЛЕНО", "the sign now") eq(first.Mark.Alert.Enabled, false, "no mark on an own bar")
	M.player:SetAttribute("Money", 1500) M.step(0.1) eq(gym.Bar2.Mark.Alert.Enabled, true, "mark: enough for the second") M.player:SetAttribute("Money", 10)
	moveTo(20, -106) M.step(0.6) first.Spot.Train.Triggered:Fire(M.player) M.step(0.3)
	local root = M.player.Character.HumanoidRootPart
	eq(M.player:GetAttribute("Training"), 1, "on the bar") eq(root.Anchored, true, "hangs") eq(owned(GUN[1]), 1, "the thing in the hands is kept") eq(mode(), "train", "panel")
	eq(M.player.Character:FindFirstChildOfClass("Tool"), nil, "hands are free")
	eq(panel().Panel.Big.Visible, false, "no green button any more")
	local camera = workspace.CurrentCamera
	M.step(0.4) eq(camera.CameraType, Enum.CameraType.Scriptable, "the camera is behind the back") ok(math.abs(camera.CFrame.Position.Z + 112) < 0.5 and camera.CFrame.LookVector.Z > 0.9, "looks at the bar")
	M.click(tapButton())
	ok(strength() >= 2 and strength() <= 4, "one pull-up by a click: " .. strength())
	local texts = 0
	for i = 1, 9 do if big("Gain" .. i).Visible then texts += 1 eq(text(big("Gain" .. i)), "+2 силы", "what flies away") end end
	ok(texts >= 1, "strength near the body")
	local low, high, miss = lookAtBody(gym.Bar1.Spot.Position + Vector3.new(0, 3.3, 0), true)
	ok(miss < 0.05, "the hands stay on the bar: " .. miss) ok(low < -0.4, "hangs under the bar: " .. low) ok(high > 0.6 and high < 1.2, "the chin is over the bar: " .. high)
	M.player:SetAttribute("Strength", 2) M.step(0.05)
	Shop.Play:FireServer("rep") M.step(0.25)
	shot("pc_play_train", "Тренировка")
	M.player:SetAttribute("Strength", 2) M.step(5) ok(strength() >= 8 and strength() <= 12, "slowly by itself: " .. strength())
	M.player:SetAttribute("Strength", 23) M.step(1.3) ok(big("LevelUp") ~= nil, "a new level is shown") eq(text(big("LevelUp").Level), "Уровень " .. Config.level(25), "its number")
	shot("pc_play_level", "Новый уровень") M.step(2.4)
	local s = strength()
	for _ = 1, 60 do Shop.Play:FireServer("rep") end M.step(0.3)
	ok(strength() - s <= 4, "a flood of messages counts once: " .. strength() - s)
	-- no limit of strength
	M.player:SetAttribute("Strength", 5e6) M.step(1.5)
	ok(strength() > 5e6, "a strong player trains on the first bar too") eq(M.player:GetAttribute("Training"), 1, "stays") M.click(panel().Panel.Small.Button) M.step(0.4)
	eq(M.player:GetAttribute("Training"), nil, "gets off") eq(root.Anchored, false, "free")
	eq(camera.CameraType, Enum.CameraType.Custom, "the camera is free") eq(camera.FieldOfView, 70, "as before") eq(hud().Tap.Visible, false, "no button") eq(M.player.Character.RightUpperArm.RightShoulder.Transform.LookVector, Vector3.new(0, 0, -1), "the arms are free")
	eq(workspace.PlayModels:FindFirstChild("BarGlow"), nil, "the bar does not shine")
	M.player:SetAttribute("Strength", 1000) M.player:SetAttribute("Money", 1300) M.step(0.6) moveTo(35, -106) gym.Bar2.Spot.Train.Triggered:Fire(M.player) M.step(0.6) eq(money(), 100, "the button of the bar buys too") eq(M.player:GetAttribute("Training"), nil, "only bought") gym.Bar2.Spot.Train.Triggered:Fire(M.player) M.step(0.4)
	eq(M.player:GetAttribute("Training"), 2, "the second bar") M.click(tapButton()) M.step(0.4) ok(strength() >= 1010, "gives more")
	game:GetService("UserInputService").JumpRequest:Fire() M.step(0.4)
	eq(M.player:GetAttribute("Training"), nil, "jump gets off")
	-- respawn on the bar
	gym.Bar2.Spot.Train.Triggered:Fire(M.player) M.step(0.5) eq(M.player:GetAttribute("Training"), 2, "again") eq(money(), 100, "paid only once")
	M.spawnCharacter(-168, {}) M.step(0.6)
	eq(M.player:GetAttribute("Training"), nil, "a new character is free") eq(camera.CameraType, Enum.CameraType.Custom, "its camera too") eq(M.player.Character.HumanoidRootPart.Anchored == true, false, "and can walk")
	-- the old body of six parts
	M.r6 = true M.spawnCharacter(-168, {}) M.step(0.5) moveTo(35, -106) gym.Bar2.Spot.Train.Triggered:Fire(M.player) M.step(0.5) eq(M.player:GetAttribute("Training"), 2, "R6")
	local bar, c, r6low, r6high, r6miss = gym.Bar2.Spot.Position + Vector3.new(0, 3.3, 0), M.player.Character, math.huge, -math.huge, 0
	for i = 1, 40 do
		if i % 10 == 1 then Shop.Play:FireServer("rep") end
		M.step(1 / 30) r6low, r6high = math.min(r6low, c.Head.Position.Y - bar.Y), math.max(r6high, c.Head.Position.Y - bar.Y)
		local d = c["Right Arm"].CFrame * Vector3.new(0, -0.9, 0) - bar r6miss = math.max(r6miss, math.abs(d.Y))
	end
	ok(r6miss < 0.12, "R6 hands on the bar: " .. r6miss) ok(r6high - r6low > 0.7, "R6 goes up: " .. r6low .. " " .. r6high)
	eq(Config.level(0), 1, "level 1") eq(Config.level(10), 2, "level 2") for i = 1, 40 do ok(Config.level(10 * 1.25 ^ i + 1e-3) == i + 2, "level " .. i) end
	for i, bar in ipairs(Config.Bars) do ok(i == 1 or (bar.gain > Config.Bars[i - 1].gain and bar.price > Config.Bars[i - 1].price), "bars go up " .. i) end
	M.leave() M.step(1) eq(table.concat(M.shopSaved.bars, ","), "1,2", "bars are saved")
	M.shopSaved.strength = 0 M.join() M.step(1) eq(M.player:GetAttribute("Bars"), "1|2", "and come back without strength")
end

-- ---------------------------------------------------------------- the game: catching
local function wildParts() return workspace.CanyonPlay.Wild:GetChildren() end
local function line() return workspace.CanyonPlay.Lines:FindFirstChild("Line") end
local function root() return M.player.Character.HumanoidRootPart end
local function worldName() return text(panel().Panel.Picker.World.WorldName) end
local function takeRope()
	M.player.Character.Humanoid:EquipTool(M.player.Backpack[M.player:GetAttribute("Rope")]) M.step(0.3)
end
-- throws from the edge like a player: chooses the world with the arrows, starts the scale and stops it. AIM: seconds, 0.45 = the middle
local function throwTo(world)
	if not Config.atEdge(root().Position) then moveTo(0, -6) M.step(0.2) end
	if world then
		for _ = 1, 16 do
			if string.find(worldName(), "Мир " .. world .. " ", 1, true) then break end
			M.click(panel().Panel.Picker.Next.Button)
		end
	end
	local tool = M.player.Character:FindFirstChildOfClass("Tool")
	if tool then tool.Activated:Fire() else M.click(bigButton()) end
	M.step(AIM or 0.45)
	if mode() == "aim" and M.player.Character:FindFirstChildOfClass("Tool") then M.player.Character:FindFirstChildOfClass("Tool").Activated:Fire() end
	M.step(0.3)
end
local function untilHooked(world, rarity)
	local lines, tail, hooked, before = 0, "", "", AIM
	for try = 1, 60 do
		if rarity and try > 1 then AIM = 0.3 + math.random() * 0.5 end         -- another glade: on one there may be no such pet
		throwTo(world)
		AIM = before
		if line() then lines += 1 end
		tail = tostring(mode()) .. " / " .. tostring(toast()) .. " / " .. tostring(worldName())       -- what stops the throws
		for _ = 1, 320 do
			local l = line()
			if not l then break end
			if l:GetAttribute("State") == "reel" then
				if not rarity or Config.Pets[l:GetAttribute("Pet")].rarity == rarity then return l end
				hooked = hooked .. " " .. Config.Pets[l:GetAttribute("Pet")].rarity
				Shop.Play:FireServer("cancel") M.step(1)
				break
			end
			M.step(0.1)
		end
		M.step(0.6)
	end
	ok(false, "nobody bites: " .. lines .. " ropes, " .. tail .. " / hooked:" .. hooked)
	return nil
end

-- a click like a good player does it: only while the arrow is left of the middle and the pet does not jerk
local function pullWell(l)
	if mode() ~= "reel" then return end
	local middle = (l:GetAttribute("Low") + l:GetAttribute("High")) / 2
	if l:GetAttribute("Tension") < middle and not l:GetAttribute("Jerk") then Shop.Play:FireServer("tap") end
end

-- the scale before the throw: the better the arrow is stopped, the more luck
function SCENARIO.play_aim()
	shopStart(1280, 720, false, 0, {}, -6)
	local Aim = require(Shop.Aim)
	eq(Aim.at(0), 0, "from the left") eq(Aim.at(0.9), 1, "to the right") ok(math.abs(Aim.at(1.35) - 0.5) < 1e-6 and math.abs(Aim.at(180.45) - 0.5) < 1e-6, "and back")
	eq(Aim.quality(0.5), 1, "the middle") eq(Aim.quality(0.56), 1, "all green is perfect") eq(Aim.quality(0), 0, "the edge") ok(Aim.quality(0.65) > Aim.quality(0.8) and Aim.quality(0.35) == Aim.quality(0.65), "less and less")
	eq(Aim.luck(1), 2.5, "best luck") eq(Aim.luck(0), 1, "a bad throw is not punished") for _, bad in ipairs({ 0 / 0, "1", {}, -5 }) do eq(Aim.clean(bad), 0, "broken number") end eq(Aim.clean(nil), 0, "no number") eq(Aim.clean(math.huge), 1, "not more than 1")
	for w = 1, 15 do ok(Aim.flight(w) > 1 and Aim.flight(w) < 4, "a flight is not long") end
	eq(Aim.landing(0), 1, "a bad throw: the near glade") eq(Aim.landing(0.5), 2, "the middle one") eq(Aim.landing(1), 3, "the far one") for q = 0, 1, 0.01 do ok(math.abs(select(2, Aim.landing(q))) <= 9.01, "falls on the glade") end
	eq(mode(), "edge", "the panel on the edge") eq(text(bigButton().Face.Label), "БРОСИТЬ", "button") eq(worldName(), "Мир 1 · " .. MapConfig.Worlds[1].name, "the first world") shot("pc_play_edge", "У обрыва")
	M.click(panel().Panel.Picker.Next.Button) eq(worldName(), "Мир 1 · " .. MapConfig.Worlds[1].name, "nothing else to choose")
	local bar = panel().Panel.Aim
	eq(bar.Visible, false, "no scale yet")
	-- the button takes the rope into the hands itself
	eq(M.player.Character:FindFirstChildOfClass("Tool"), nil, "hands are empty") M.click(bigButton())
	local tool = M.player.Character:FindFirstChildOfClass("Tool") eq(tool and tool.Name, "Бечёвка", "the rope is in the hands")
	eq(mode(), "aim", "the scale") eq(bar.Visible, true, "is seen") eq(line(), nil, "nothing is thrown yet") eq(panel().Panel.Tug.Visible, false, "the other scale is not") eq(text(bigButton().Face.Label), "БРОСАЙ!", "button") eq(text(panel().Panel.Note), Config.Text.aimHint, "hint") eq(text(panel().Panel.Title), "Бросок в мир 1", "where")
	ok(workspace.PlayModels:FindFirstChild("Lasso") ~= nil, "the rope turns over the head") ok(M.player.Character.RightUpperArm.RightShoulder.Transform.LookVector.Y ~= 0, "the arm is up")
	M.click(panel().Panel.Small.Button) M.step(0.2) eq(mode(), "edge", "put away") eq(line(), nil, "no throw") eq(workspace.PlayModels:FindFirstChild("Lasso"), nil, "no lasso") eq(M.player.Character.RightUpperArm.RightShoulder.Transform.LookVector, Vector3.new(0, 0, -1), "the arm is free")
	tool.Activated:Fire() M.step(0.15) local a = bar.Arrow.Position.X.Scale tool.Activated:Fire() M.step(0.1) eq(line(), nil, "a double click does not throw") ok(bar.Arrow.Position.X.Scale > a, "the arrow runs")
	shot("pc_play_aim", "Шкала броска") M.click(panel().Panel.Small.Button) M.step(0.2)
	-- a perfect throw with the button
	local camera = workspace.CurrentCamera
	tool.Activated:Fire() M.step(0.45) M.click(bigButton()) M.step(0.2)
	ok(line() ~= nil, "thrown") eq(line():GetAttribute("Luck"), 2.5, "luck of the server") eq(line():GetAttribute("Glade"), 3, "the far glade") eq(line():GetAttribute("World"), 1, "world 1") eq(mode(), "aim", "the result stays for a moment") eq(text(panel().Panel.Note), "ИДЕАЛЬНЫЙ БРОСОК!  Дальняя поляна", "the word") eq(text(panel().Panel.Value), "Удача x2.5", "how much")
	shot("pc_play_aim_perfect", "Идеальный бросок")
	eq(root().Anchored, true, "the player stands still") eq(camera.CameraType, Enum.CameraType.Scriptable, "the camera flies") ok(workspace.PlayModels:FindFirstChild("Rope") ~= nil, "the rope is drawn")
	M.step(0.35) if mode() == "wait" then eq(text(panel().Panel.Title), "Трос летит: мир 1", "while it flies") end
	M.step(1.6) ok(camera.CFrame.Position.Z > 120, "the camera is in the world: " .. camera.CFrame.Position.Z) if mode() == "wait" then eq(text(panel().Panel.Title), "Дальняя поляна", "where the bait lies") shot("pc_play_wait", "Приманка брошена") end
	Shop.Play:FireServer("cancel") M.step(1.2) eq(root().Anchored, false, "free again") eq(camera.CameraType, Enum.CameraType.Custom, "the camera comes back") eq(camera.FieldOfView, 70, "as before") eq(workspace.PlayModels:FindFirstChild("Rope"), nil, "the rope is gone") eq(root().Position.Z, -6, "in the same place")
	-- a bad throw
	AIM = 0.88 throwTo() ok(line() ~= nil and line():GetAttribute("Luck") < 1.1, "no luck at the edge") eq(line():GetAttribute("Glade"), 1, "the near glade") eq(text(panel().Panel.Note), "Слабый бросок  Ближняя поляна", "the word 2") shot("pc_play_aim_bad", "Слабый бросок") AIM = nil
	M.step(1) Shop.Play:FireServer("cancel") M.step(1.2)
	-- the rope is put away while the arrow runs, the key E, walking away
	tool.Activated:Fire() M.step(0.2) eq(mode(), "aim", "again") M.player.Character.Humanoid:UnequipTools() M.step(0.5) eq(mode(), "edge", "no rope, no scale")
	M.key("E") eq(mode(), "aim", "the key E") M.key("E") M.step(0.2) ok(line() ~= nil, "and throws") M.step(1.5) Shop.Play:FireServer("cancel") M.step(1.2)
	tool.Activated:Fire() M.step(0.2) eq(mode(), "aim", "once more") Shop.Play:FireServer("home") M.step(0.5) eq(mode(), "base", "not at home")
	-- only from the edge
	tool.Activated:Fire() M.step(0.2) eq(mode(), "base", "no scale at the spawn") eq(toast(), Config.Text.notHere, "reason") eq(text(panel().Panel.Small.Button.Face.Label), "К обрыву", "the way there")
	M.step(2) M.click(panel().Panel.Small.Button) M.step(0.4) eq(root().Position.Z, -6, "on the edge") eq(mode(), "edge", "and can throw")
	-- another open world
	M.player:SetAttribute("World", 4) M.step(0.2) eq(worldName(), "Мир 4 · " .. MapConfig.Worlds[4].name, "a new world is chosen at once") shot("pc_play_edge4", "Выбор мира")
	M.click(panel().Panel.Picker.Next.Button) eq(worldName(), "Мир 1 · " .. MapConfig.Worlds[1].name, "round") M.click(panel().Panel.Picker.Previous.Button) M.click(panel().Panel.Picker.Previous.Button) eq(worldName(), "Мир 3 · " .. MapConfig.Worlds[3].name, "back")
	throwTo(3) eq(line():GetAttribute("World"), 3, "flies there") eq(MapConfig.worldAt(line().Position).id, 3, "and falls there") eq(M.player:GetAttribute("ViewWorld"), 3, "the graphics know where the camera is") ok(M.get(M.player, "ReplicationFocus") == line(), "the far world is loaded") M.step(0.8) shot("pc_play_worldtitle", "Название мира в полёте") M.step(2) Shop.Play:FireServer("cancel") M.step(1.5) eq(M.player:GetAttribute("ViewWorld"), nil, "at home again") eq(M.get(M.player, "ReplicationFocus"), nil, "loads around the player")
	-- the lowest graphics: the world where the rope flies has its decorations
	require(GameGui.Controllers.SettingsStore).set("graphics", 1) M.step(1.5) eq(decorated(), "110000000000000", "low graphics at home") M.player:SetAttribute("World", 12) M.step(0.2) throwTo(12) M.step(1.2) eq(string.sub(decorated(), 11, 13), "111", "low graphics in world 12") M.step(2) Shop.Play:FireServer("cancel") M.step(2.5) eq(decorated(), "110000000000000", "home again")
	-- messages by hand
	for _, q in ipairs({ 99, 0 / 0, "x", {} }) do Shop.Play:FireServer("cast", 1, q) M.step(0.6) ok(line() ~= nil and line():GetAttribute("Luck") <= 2.5, "limited") Shop.Play:FireServer("cancel") M.step(0.6) end
	Shop.Play:FireServer("cast", 1) M.step(0.3) eq(line():GetAttribute("Luck"), 1, "without a number")
end

-- rare pets really bite more often after a good throw
function SCENARIO.play_luck()
	shopStart(1280, 720, false, 0, {}, -6)
	M.player:SetAttribute("Strength", 1e6)
	local Play, share = Shop.Play, {}
	takeRope()
	for _, q in ipairs({ 0, 1 }) do
		local rare, all = 0, 0
		for i = 1, 110 do
			Play:FireServer("cast", 1, q)
			for _ = 1, 60 do
				M.step(0.5) local l = line()
				if not l then break end
				if l:GetAttribute("State") == "reel" then all += 1 rare += Config.Pets[l:GetAttribute("Pet")].rarity > 1 and 1 or 0 break end
			end
			Play:FireServer("cancel") M.step(1)
		end
		share[q] = rare / math.max(1, all)
	end
	print(string.format("BALANCE rare share: bad throw %.2f, perfect throw %.2f", share[0], share[1])) ok(share[1] > share[0] + 0.1, "a perfect throw is better: " .. share[0] .. " " .. share[1])
end

-- the shop for Robux is only a picture; the stand with the time of the update
function SCENARIO.robux()
	shopStart(1280, 720, false, 1000, {})
	local grid = win("Robux").Panel.Body.Grid
	eq(#Config.Robux, 10, "ten offers") for i, o in ipairs(Config.Robux) do ok(o.price > 0 and grid:FindFirstChild("Offer" .. i) ~= nil, "card " .. i) if o.kind == "rope" then ok(Config.find(o.name) ~= nil and #grid["Offer" .. i].Face.Picture:GetChildren() > 0, "rope " .. o.name) end end
	shot("pc_shop_robuxhud", "Кнопка Робуксы и x2 денег")
	M.click(hud().Side.Robux.Button) M.step(0.4) eq(win("Robux").Visible, true, "opens") shot("pc_shop_robux", "Магазин за Робуксы")
	local gear = M.player:GetAttribute("Gear")
	for i = 1, 10 do M.click(grid["Offer" .. i].Face.Buy.Button) M.step(0.2) eq(toast(), Config.Text.robuxSoon, "message") end
	ok(money() >= 1000 and money() < 1010, "nothing is given " .. money()) eq(M.player:GetAttribute("Gear"), gear, "no ropes")
	shot("pc_shop_robuxsoon", "Покупка пока не работает")
	M.click(win("Robux").Panel.Header.Close.Button) M.step(0.4)
	eq(hud().Boost.Visible, true, "plate x2") M.click(hud().Boost) M.step(0.4) eq(win("Robux").Visible, true, "opens from the plate") M.click(win("Robux").Panel.Header.Close.Button) M.step(0.4)
	M.click(hud().Stats.Money.IconBox.Plus) M.step(0.4) eq(win("Robux").Visible, true, "opens from the plus") M.click(win("Robux").Panel.Header.Close.Button) M.step(0.4)
	-- the stand
	local stand = map["00_FarmSpawn"].UpdateStand.Stand
	local function says(name) return text(stand[name].Text.Label) end
	eq(says("Time"), "00:00:00", "no date yet") eq(says("Title"), "ОБНОВЛЕНИЕ ЧЕРЕЗ", "title") eq(says("Sub"), Config.Update.hint, "hint")
	local d = os.date("!*t", os.time() + 2 * 86400 + 3 * 3600 + 4 * 60 + 30) Config.Update.date = { year = d.year, month = d.month, day = d.day, hour = d.hour, min = d.min, sec = d.sec } M.step(1.2)
	ok(string.match(says("Time"), "^2 д 03:04:%d%d$") ~= nil, "days: " .. says("Time"))
	d = os.date("!*t", os.time() + 3661) Config.Update.date = { year = d.year, month = d.month, day = d.day, hour = d.hour, min = d.min, sec = d.sec } M.step(1.2) ok(string.match(says("Time"), "^01:0[01]:%d%d$") ~= nil, "hours: " .. says("Time"))
	Config.Update.date = { year = 2020, month = 1, day = 1, hour = 0 } M.step(1.2) eq(says("Time"), "00:00:00", "the time is over")
end

-- the scale of the rope: clicking all the time breaks the rope, no clicks at all lets the pet run away
function SCENARIO.play_tug()
	shopStart(1280, 720, false, 0, {}, -6)
	local pets = function() return #M.player.Pets:GetChildren() end
	takeRope() M.player:SetAttribute("Strength", 12)
	local tug = panel().Panel.Tug
	local l = untilHooked(1, 1)
	M.step(0.5) eq(mode(), "reel", "a pet is on the rope") ok(tug.Visible and panel().Panel.Way.Visible, "the scale is seen") ok(not panel().Panel.Track.Visible, "the old bar is not")
	ok(math.abs(tug.Good.Position.X.Scale - l:GetAttribute("Low")) < 0.04 and math.abs(tug.Good.Size.X.Scale - (l:GetAttribute("High") - l:GetAttribute("Low"))) < 0.06, "green zone of the server")
	ok(math.abs(tug.Arrow.Position.X.Scale - 0.015 - 0.97 * l:GetAttribute("Tension")) < 0.12, "arrow of the server")
	local sent = M.wishes.tap or 0 M.click(bigButton()) eq((M.wishes.tap or 0) - sent, 1, "one click is one message")
	local red, label = false, nil
	for _ = 1, 150 do
		if line() ~= l then break end
		Shop.Play:FireServer("tap") M.step(0.1)
		if line() == l and l:GetAttribute("Mood") == "high" then red = true label = text(bigButton().Face.Label) end
	end
	ok(red, "gets into the red zone") eq(label, "НЕ ЖМИ!", "the button warns") eq(line(), nil, "the rope is broken") M.step(0.3) eq(toast(), Config.Text.snapped, "message") eq(pets(), 0, "nobody is caught")
	M.step(3) l = untilHooked(1, 1)
	local a, far = l:GetAttribute("Length"), 0
	for _ = 1, 600 do if line() ~= l then break end far = math.max(far, l:GetAttribute("Length")) M.step(0.1) end
	ok(far > a + 5, "without clicks the pet runs away: " .. a .. " " .. far) eq(line(), nil, "and is gone") M.step(0.2) ok(string.find(toast(), "сорвался", 1, true) ~= nil, toast()) eq(pets(), 0, "nobody is caught 2")
	-- a good player with enough strength catches ordinary pets
	local good, all = 0, 0
	for _ = 1, 6 do
		M.step(1) l = untilHooked(1, 1) if not l then break end
		all += 1 local n = pets()
		for _ = 1, 500 do if line() ~= l then break end pullWell(l) M.step(0.12) end
		M.step(0.3) good += pets() > n and 1 or 0
	end
	ok(good >= all - 1, "a good player catches: " .. good .. " of " .. all)
	for r = 2, 4 do local x, y = Config.Tug.kinds[r - 1], Config.Tug.kinds[r] ok(y.width < x.width and y.fall > x.fall and y.hold < x.hold and y.move > x.move, "rare pets are harder " .. r) end
	-- the arithmetic never leaves the scale
	local Tug, random = require(Shop.Tug), Random.new(5)
	for rarity = 1, 4 do for _, ratio in ipairs({ 0.2, 1, 50 }) do
		local t = Tug.new(rarity, ratio, random)
		for i = 1, 400 do
			local closer, mood = Tug.step(t, ratio, i % 7, i % 50 < 10, 0.1)
			ok(closer == closer and math.abs(closer) < 2 and t.value >= 0 and t.value <= 1 and t.strain >= 0 and t.strain <= 1 and t.low > 0.05 and t.high < 0.95 and (mood == "low" or mood == "good" or mood == "high"), "scale " .. rarity)
		end
	end end
end

function SCENARIO.play_catch()
	shopStart(1280, 720, false, 0, {}, -6)
	eq(#wildParts(), 15 * 3 * Config.PetsInGlade, "pets in all worlds") eq(mode(), "edge", "panel on the edge")
	for _, p in ipairs(wildParts()) do
		local world = MapConfig.worldAt(p.Position)
		eq(Config.Pets[p:GetAttribute("Pet")].world, world.id, "every pet lives in its world") eq(p.Position.Y, world.floorY, "on the ground") local near = math.huge
		for _, z in ipairs(Config.Glades.centers) do near = math.min(near, (p.Position - Vector3.new(0, world.floorY, world.startZ + z)).Magnitude) end
		ok(near <= Config.Glades.radius, "on a glade " .. near)
	end
	takeRope()
	M.player:SetAttribute("Strength", 20)
	throwTo() eq(line():GetAttribute("Bait"), "Хлебная корочка", "bait") M.step(0.8)
	local sent = #workspace.CanyonPlay.Lines:GetChildren() Shop.Play:FireServer("cast", 1, 1) M.step(0.4) eq(sent, 1, "one rope") ok(#workspace.CanyonPlay.Lines:GetChildren() <= 1, "only one rope")
	if mode() == "wait" then M.click(panel().Panel.Small.Button) else Shop.Play:FireServer("cancel") end M.step(1.2) eq(line(), nil, "rolled up") eq(mode(), "edge", "panel again")
	local caught, guests = false, 0
	for _ = 1, 25 do
		local l = untilHooked(1)
		if not l then break end
		M.step(0.3) ok(workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable, "the camera is with the pet") eq(mode(), "reel", "a pet is on the rope")
		if not SHOWN then SHOWN = true shot("pc_play_reel", "Питомец клюнул") end
		local pet = Config.Pets[l:GetAttribute("Pet")]
		local first = l:GetAttribute("Length")
		local shots = {}
		for i = 1, 400 do
			if line() ~= l then break end
			pullWell(l) M.step(0.15)
			if line() == l and not SHOTS_REEL then
				local mood = l:GetAttribute("Jerk") and "jerk" or l:GetAttribute("Mood")
				if i > 3 and not shots[mood] then shots[mood] = true shot("pc_play_reel_" .. mood, "Шкала: " .. mood) end
			end
			if i == 24 and line() == l and pet.power <= 25 then ok(l:GetAttribute("Length") < first, "the rope gets shorter little by little") ok(l:GetAttribute("Length") > first * 0.3, "but not at once") end
		end
		if M.player.Pets:FindFirstChild(pet.name) then caught = pet break end
	end
	M.step(0.3)                                       -- the message needs time to come
	ok(caught, "caught a pet")
	eq(line(), nil, "the rope is free")
	local card = big("Caught")
	eq(text(card.Title), "НОВЫЙ ПИТОМЕЦ!", "the card") eq(text(card.PetName), caught.name, "who") ok(string.find(text(card.Info), Config.Rarity[caught.rarity].name, 1, true), "rarity") ok(card:FindFirstChild("Icon") ~= nil, "picture")
	ok(#workspace.PlayModels.Effects:GetChildren() > 10, "sparks") shot("pc_play_caught", "Питомец пойман")
	M.step(3.5) eq(big("Caught"), nil, "the card is gone")
	local pets = M.player.Pets:GetChildren() eq(#pets, 1, "one pet") eq(pets[1]:GetAttribute("Slot"), 1, "first place")
	ok(Config.inAlbum(M.player:GetAttribute("Album"), pets[1].Name), "in the album") eq(M.player:GetAttribute("Quest"), 1, "counts for the quest") eq(text(panel().Panel.Track.Count), "1 / 6", "on the panel")
	local m, s = money(), strength() M.step(4) ok(money() > m or strength() > s, "the pet earns")
	M.step(8) eq(#wildParts(), 15 * 3 * Config.PetsInGlade, "another pet comes instead") eq(workspace.CurrentCamera.CameraType, Enum.CameraType.Custom, "the camera is back") eq(root().Anchored, false, "and the player is free")
	-- home
	M.click(panel().Panel.Small.Button) M.step(0.5)
	local at = M.player.Character.HumanoidRootPart.Position
	eq(at.Z, -150, "at the own pen") ok(at.X > 40 and at.X < 56, "in front of the gate " .. at.X) eq(M.player:GetAttribute("Pen"), 1, "pen") eq(text(map["00_FarmSpawn"].Pens.Pen1.Sign.Board.Text.Label), "Игрок", "name on the pen")
	eq(mode(), "base", "quest again")
	-- the new pet has jumped into the pen; joints of all pets move
	M.step(0.6) local home = workspace.PlayModels:FindFirstChild(caught.name) ok(home ~= nil, "in the pen")
	M.step(1.5) local y = home and M.get(home.Root, "CFrame").Position.Y or 99 ok(y < 4.2, "has landed: " .. y)
	M.leave() M.step(0.3) eq(text(map["00_FarmSpawn"].Pens.Pen1.Sign.Board.Text.Label), "ЗАГОН 1", "the pen is free")
end

function SCENARIO.play_strong()
	shopStart(1280, 720, false, 0, {}, -6)
	M.player:SetAttribute("World", 11) M.step(0.4)
	takeRope()
	local l = untilHooked(11)
	if l then
		local pet = Config.Pets[l:GetAttribute("Pet")]
		M.step(2) eq(line(), nil, "the rope breaks at once") ok(string.find(toast(), "Трос порвался", 1, true), toast()) eq(#M.player.Pets:GetChildren(), 0, "nothing is caught")
		ok(string.find(toast(), pet.name, 1, true), "name in the message")
	end
	-- a full pen
	for _ = 1, 18 do Data.addPet(M.player, Config.Pets[1]) end
	M.step(1.5) throwTo() eq(mode(), "edge", "no scale") eq(line(), nil, "no place, no throw") eq(toast(), Config.Text.penFull, "reason")
end

function SCENARIO.play_cheat()
	shopStart(1280, 720, false, 0, {}, -6)
	local Play = Shop.Play
	Play:FireServer("cast", 1, 1) M.step(0.7) eq(line(), nil, "no rope in the hands")
	takeRope()
	for _, bad in ipairs({ "x", 5, {}, 0 / 0, 0, -1, 1.5, 16, 1e30, Vector3.new(0, 0, 54) }) do
		Play:FireServer("cast", bad, 1) Play:FireServer("hit", bad) Play:FireServer("bar", bad) Play:FireServer(bad, bad) M.step(0.6)
	end
	Play:FireServer("cast", nil) Play:FireServer(nil) M.step(0.6)
	eq(line(), nil, "bad worlds") eq(M.player:GetAttribute("Training"), nil, "bad bars")
	Play:FireServer("tap") Play:FireServer("rep") Play:FireServer("off") M.step(0.4) eq(strength(), 0, "no pull-ups without a bar")
	Play:FireServer("cast", 2, 1) M.step(0.3) eq(line(), nil, "a closed world") ok(string.find(toast(), "Мир 2 закрыт", 1, true), toast()) M.step(0.4)
	moveTo(0, -100) Play:FireServer("cast", 1, 1) M.step(0.3) eq(line(), nil, "not from the spawn") eq(toast(), Config.Text.notHere, "reason")
	moveTo(60, -6) M.step(0.6) Play:FireServer("cast", 1, 1) M.step(0.3) eq(line(), nil, "not beside the strip")
	-- nobody walks into the worlds
	for _, z in ipairs({ 30, 1000, 3500 }) do moveTo(0, z) M.step(0.4) eq(root().Position.Z, -6, "back to the edge") end
	-- a flood of taps is not faster than fingers
	M.step(0.6)
	local l = untilHooked(1)
	if l then
		M.player:SetAttribute("Strength", 1e6)
		local a = l:GetAttribute("Length")
		for _ = 1, 200 do Play:FireServer("tap") end M.step(0.3)
		if line() == l then ok(a - l:GetAttribute("Length") < 9, "flood: " .. a - l:GetAttribute("Length")) end
		-- while the rope is out: no bar, but home rolls it up
		Play:FireServer("home") M.step(1.2) eq(line(), nil, "home rolls the rope up") eq(root().Anchored, false, "not anchored any more") ok(root().Position.Z < -100, "at home")
	end
	-- bars and rewards by messages
	moveTo(20, -116) M.step(0.6) Play:FireServer("cancel") M.player:SetAttribute("Money", 49) Play:FireServer("bar", 1) M.step(0.7) eq(M.player:GetAttribute("Bars"), "", "49 is not 50") eq(money(), 49, "nothing is taken")
	M.player:SetAttribute("Strength", 0) M.step(0.6) untilHooked(1)
	-- leaving with a rope in the air
	M.step(0.5) M.leave() M.step(0.5) eq(line(), nil, "rope is removed")
end

-- how the game goes for a new player and at the end: seconds to pull a common pet with 5 clicks a second
function SCENARIO.play_balance()
	shopStart(1280, 720, false, 0, nil, -6)
	eq(#Config.Pets, 120, "pets")
	for w = 1, 15 do
		eq(#Config.petsOfWorld[w], 8, "eight pets in world " .. w)
		local n = { 0, 0, 0, 0 }
		for _, pet in ipairs(Config.petsOfWorld[w]) do n[pet.rarity] += 1 end
		eq(table.concat(n, ","), "3,2,2,1", "rarities of world " .. w)
		local quest, good = Config.Quests[w], 0
		for _, pet in ipairs(Config.petsOfWorld[w]) do good += Config.questCounts(w, pet) and 1 or 0 end
		ok(good > 0 and (quest.kind ~= "kinds" or quest.need <= good), "the quest can be done " .. w) ok(#Config.questText(w) > 5, "text of the quest")
		if w > 1 then ok(quest.reward > Config.Quests[w - 1].reward, "bigger reward") end
	end
	for i, pet in ipairs(Config.Pets) do
		if i > 8 then local before = Config.Pets[i - 8] ok(pet.power > before.power and pet.price > before.price, "stronger than in the world before: " .. pet.name) end
	end
	for _, kind in ipairs({ "rope", "bait" }) do
		for i, item in ipairs(Config.Goods[kind]) do
			if i > 1 then local b = Config.Goods[kind][i - 1] ok(item.price > b.price and item.power > b.power, "better and dearer: " .. item.name) end
			ok(Shop.Items:FindFirstChild(item.name) ~= nil, "model of " .. item.name)
		end
		eq(#Config.Goods[kind], 10, "number of " .. kind)
	end
	ok(Config.Pets[120].power * Config.Catch.weak < 15000000, "the strongest pet can be caught")
	print("BALANCE first " .. Config.Pets[1].power .. " $" .. Config.Pets[1].income .. "/s, last " .. Config.Pets[120].power .. " $" .. Config.Pets[120].income .. "/s price " .. Config.Pets[120].price)
end

-- quests, closed worlds, boards with pets
function SCENARIO.play_quest()
	shopStart(1280, 720, false, 0, {}, -6)
	local zones = map.CatchZones
	local function field(i) return zones[string.format("World%02d", i)].Barrier.Field end
	local function closed(i) return field(i).Wall.CanCollide end
	local function board(i) return text(field(i).Board.Quest.Text.Label) end
	local root = function() return M.player.Character.HumanoidRootPart.Position end
	M.step(0.5)
	-- the board of world 1 is seen from the edge
	eq(M.player:GetAttribute("World"), 1, "the first world") eq(closed(2), true, "world 2 is closed") eq(closed(3), true, "world 3 is closed")
	eq(board(2), "Поймай питомцев: 6  ·  0 из 6", "what to do") eq(board(3), "Закрыто: сначала выполни задание мира 2", "later")
	-- the board with pets of the world
	local album = M.playerGui.Album1
	eq(album.Adornee, zones.World01.Album.Frame.Grid, "on the board") ok(M.playerGui:FindFirstChild("Album5") == nil, "far boards are not drawn")
	for i = 1, 8 do eq(text(album["Pet" .. i].PetName), Config.Pets[i].name, "name on the board") eq(album["Pet" .. i].InHands.Visible, false, "not caught yet") end
	eq(worldName(), "Мир 1 · " .. MapConfig.Worlds[1].name, "only world 1 can be chosen")
	Shop.Play:FireServer("cast", 2, 1) takeRope() Shop.Play:FireServer("cast", 2, 1) M.step(0.4) eq(line(), nil, "no throwing into a closed world") ok(string.find(toast(), "Мир 2 закрыт", 1, true), toast())
	local before = money()
	eq(Data.caught(M.player, Config.Pets[20]), nil, "a pet of another world") eq(M.player:GetAttribute("Quest"), 0, "does not count")
	for i = 1, 5 do eq(Data.caught(M.player, Config.Pets[1]), nil, "not yet") M.step(0.2) eq(board(2), "Поймай питомцев: 6  ·  " .. i .. " из 6", "the board follows") end
	eq(album.Pet1.InHands.Visible, true, "caught: marked") eq(album.Pet2.InHands.Visible, false, "the other is not")
	eq(Data.caught(M.player, Config.Pets[2]), 1, "world 1 is finished") Shop.Play:FireClient(M.player, "finished", 1) M.step(0.9)
	eq(text(big("WorldDone").Title), "МИР 1 ПРОЙДЕН!", "the banner") eq(text(big("WorldDone").Line1), "Открыт мир 2: Ягодная роща", "what is next") eq(text(big("WorldDone").Line2), "Награда: +$200  ·  монет +20", "reward on the banner") ok(big("Paper").Visible, "confetti")
	shot("pc_play_worlddone", "Мир пройден") M.step(0.9)
	eq(M.player:GetAttribute("World"), 2, "world 2 is open") eq(money() - before, Config.Quests[1].reward, "reward") eq(M.player:GetAttribute("Quest"), 0, "a new quest")
	eq(closed(2), false, "the barrier is open") eq(field(2).Light.Curtain.Transparency, 1, "and not seen") eq(field(2).Board.Quest.Text.Enabled, false, "text too") eq(closed(3), true, "the next one is closed")
	eq(text(panel().Panel.Title), "Поймай разных видов: 6", "the new quest on the panel") eq(worldName(), "Мир 2 · Ягодная роща", "the new world is chosen")
	shot("pc_play_quest", "Новое задание")
	M.step(2.5) eq(big("WorldDone"), nil, "the banner is gone") eq(big("Paper").Visible, false, "confetti too")
	throwTo() eq(line():GetAttribute("World"), 2, "flies into world 2") M.step(1.5) eq(big("WorldTitle") and text(big("WorldTitle").WorldName), "Ягодная роща", "name of the world") M.step(3) eq(big("WorldTitle"), nil, "not for long") Shop.Play:FireServer("cancel") M.step(1.5)
	-- different kinds count once
	for _ = 1, 3 do Data.caught(M.player, Config.Pets[9]) end eq(M.player:GetAttribute("Quest"), 1, "the same kind counts once")
	-- home and back
	M.step(2) M.click(panel().Panel.Small.Button) M.step(0.5) ok(root().Z < 0, "home") eq(text(panel().Panel.Note), "Задание мира 2", "whose quest") eq(text(panel().Panel.Small.Button.Face.Label), "К обрыву", "the way back")
	M.step(2) M.click(panel().Panel.Small.Button) M.step(0.5) eq(root().Z, -6, "on the edge") eq(mode(), "edge", "can throw")
	-- everything to the end
	local guard = 0
	while (M.player:GetAttribute("World") or 1) <= 15 and guard < 400 do
		local w = M.player:GetAttribute("World")
		guard += 1 Data.caught(M.player, Config.petsOfWorld[w][guard % 8 + 1])
	end
	M.step(1.5)
	eq(M.player:GetAttribute("World"), 16, "all quests are done") for i = 2, 15 do eq(closed(i), false, "open " .. i) end
	eq(text(panel().Panel.Title), Config.Text.allDone, "the end") throwTo(15) eq(line():GetAttribute("World"), 15, "the last world") eq(MapConfig.worldAt(line().Position).id, 15, "is far away") M.step(4) Shop.Play:FireServer("cancel") M.step(1.5)
	M.step(2) M.click(panel().Panel.Small.Button) M.step(0.5) shot("pc_play_done", "Все миры пройдены")
	eq(Data.caught(M.player, Config.Pets[120]), nil, "nothing more to finish")
	M.leave() M.step(1) eq(M.shopSaved.world, 16, "saved world") ok(#M.shopSaved.album >= 60, "saved album " .. #M.shopSaved.album)
end

-- the big buttons, the index and the window of own pets
function SCENARIO.play_buttons()
	shopStart(1280, 720, false, 0, {}, -6)
	local side, right = hud().Side, hud().Right
	local at = function() return M.player.Character.HumanoidRootPart.Position end
	eq(side.Shop.Alert.Visible, false, "no money, no mark") eq(text(hud().Stats.Strength.Line.Extra), "(+5)", "power of the rope")
	M.player:SetAttribute("Money", 150) M.step(0.2) eq(side.Shop.Alert.Visible, true, "money for a bait or a rope")
	M.click(side.Shop.Button) M.step(0.5)
	eq(at().Z, -92, "at the stalls") eq(win("Shop").Visible, false, "outside of the circles")
	for _, name in ipairs({ "BaitShop", "RopeShop" }) do local d = at() - PLACES[name] local flat = math.sqrt(d.X * d.X + d.Z * d.Z) ok(flat > Config.Circle + 3 and flat < 60, name .. " " .. flat) end
	-- plus: the best bar of the player
	M.click(hud().Stats.Strength.IconBox.Plus) M.step(0.5)
	local spot = map["00_FarmSpawn"].Gym.Bar1.Spot.Position eq(at().X, spot.X, "at the first bar") ok(at().Z < -116 - Config.BarPad.radius, "in front of the pad, not on it") eq(M.player:GetAttribute("Bars"), "", "nothing is bought by accident")
	moveTo(20, -116) M.step(0.8) eq(M.player:GetAttribute("Bars"), "1", "a step onto the pad") moveTo(20, -106) M.step(0.4) map["00_FarmSpawn"].Gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.4) eq(M.player:GetAttribute("Training"), 1, "can train there")
	M.step(2) M.click(side.Shop.Button) M.step(0.4) ok(at().X < 60, "not away from the bar while training")
	Shop.Play:FireServer("off") M.step(0.4)
	for i = 1, 5 do
		Data.addBar(M.player, i + 1) M.step(2) M.click(hud().Stats.Strength.IconBox.Plus) M.step(0.5)
		eq(at().X, map["00_FarmSpawn"].Gym["Bar" .. i + 1].Spot.Position.X, "bar " .. i + 1)
	end
	-- own pets
	M.click(right.Pets.Button) M.step(0.3)
	local pets = win("Pets").Panel
	eq(pets.Body.Empty.Visible, true, "nobody yet") eq(text(pets.Header.Title), "Мои питомцы · 0 из 18", "title") shot("pc_play_nopets", "Питомцев нет")
	for _, i in ipairs({ 1, 6, 73, 80, 24, 3 }) do Data.addPet(M.player, Config.Pets[i]) end M.step(0.4)
	eq(text(pets.Header.Title), "Мои питомцы · 6 из 18", "title follows")
	local list = {} for _, c in ipairs(pets.Body.Grid:GetChildren()) do if c.Name == "Pet" then table.insert(list, c) end end
	table.sort(list, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	eq(#list, 6, "cards") eq(text(list[1].Face.ItemName), Config.Pets[80].name, "the strongest first") ok(string.find(text(pets.Body.Banner.Income), "+$", 1, true), "income")
	shot("pc_play_pets", "Мои питомцы")
	M.player.Pets[Config.Pets[80].name]:Destroy() M.step(0.3) eq(text(pets.Header.Title), "Мои питомцы · 5 из 18", "sold")
	M.click(right.Pets.Button == nil and right or pets.Header.Close.Button) eq(win("Pets").Visible, false, "closed")
	-- index
	Data.caught(M.player, Config.Pets[1]) Data.caught(M.player, Config.Pets[8]) M.step(0.2)
	M.click(side.Index.Button) M.step(0.3)
	local index = win("Index").Panel
	eq(text(index.Header.Title), "Индекс · 2 из 120", "all") eq(text(index.Body.World.WorldName), "Мир 1 · " .. MapConfig.Worlds[1].name, "world") eq(text(index.Body.World.Count), "2 / 8", "of the world")
	local function cell(i) return index.Body.Grid["Pet" .. i].Face end
	for i = 1, 8 do eq(text(cell(i).ItemName), Config.Pets[i].name, "pet") eq(cell(i).InHands.Visible, i == 1 or i == 8, "mark " .. i) end
	shot("pc_play_index", "Индекс")
	M.click(index.Body.World.Back.Button) eq(text(index.Body.World.WorldName), "Мир 15 · " .. MapConfig.Worlds[15].name, "round to the last world") eq(text(cell(1).ItemName), Config.Pets[113].name, "its pets")
	M.click(index.Body.World.Next.Button) M.click(index.Body.World.Next.Button) eq(text(cell(1).ItemName), Config.Pets[9].name, "world 2")
	Data.caught(M.player, Config.Pets[9]) M.step(0.2) eq(cell(1).InHands.Visible, true, "marked at once")
	M.click(index.Header.Close.Button)
	M.device(1920, 1080, false) M.player:SetAttribute("Strength", 645.5e3) M.player:SetAttribute("Money", 1.2e6) M.step(1) M.player:SetAttribute("Money", 1.2699e6) M.step(0.6) shot("pc_shop_hud", "HUD 1920 x 1080")
	M.leave() M.step(0.5)
end

function SCENARIO.play_questSaved()
	M.shopSaved = { money = 5, strength = 7, knives = {}, gear = {}, pets = {}, world = 3, quest = 4, album = { "", "Щенок", "Грибочек", "Нет такого", "" } }
	shopStart(1280, 720, false, nil, nil)
	eq(M.player:GetAttribute("World"), 3, "world") eq(M.player:GetAttribute("Quest"), 4, "progress") eq(M.player:GetAttribute("Album"), "|Щенок|Грибочек|", "album")
	M.leave() M.step(1) eq(M.shopSaved.quest, 4, "saved again")
	for _, bad in ipairs({ { world = -5, quest = 0 / 0 }, { world = 1e9, quest = 1e9 }, { world = "x", quest = {}, album = 7 } }) do
		M.shopSaved = bad
		M.join() M.step(1)
		local w, q = M.player:GetAttribute("World"), M.player:GetAttribute("Quest")
		ok(w >= 1 and w <= 16 and w % 1 == 0 and q == 0, "broken save: " .. tostring(w) .. " " .. tostring(q))
		M.leave() M.step(1)
	end
end

-- ---------------------------------------------------------------- daily rewards
local DAILY = { 5, 15, 25, 35, 45, 60, 75, 90, 105, 120 }
local function reward(i) return win("Daily").Panel.Body.Grid["Reward" .. i].Face end
local function rewardText(i) return text(reward(i).Take.Button.Face.Label) end

function SCENARIO.daily()
	shopStart(1280, 720, false, 0, {})
	eq(#Config.Daily, 10, "ten rewards") for i, r in ipairs(Config.Daily) do eq(r.minutes, DAILY[i], "minutes " .. i) if i > 1 then ok(r.money > Config.Daily[i - 1].money, "more money " .. i) end end
	local button = hud().Right.Daily
	eq(button.Alert.Visible, false, "nothing to take yet") ok(string.match(text(hud().Right.DailyText), "^4:5%d$") ~= nil, "time on the button: " .. text(hud().Right.DailyText))
	M.click(button.Button) M.step(0.4)
	eq(win("Daily").Visible, true, "the window") ok(string.match(rewardText(1), "^4:5%d$") ~= nil, "countdown " .. rewardText(1)) ok(string.match(rewardText(10), "^1:59:") ~= nil, rewardText(10)) eq(text(reward(1).Amount), "$100", "how much") eq(text(reward(10).Amount), "$10K", "the last one")
	shot("pc_daily_start", "Награды: начало")
	M.click(reward(1).Take.Button) M.step(0.4) eq(money(), 0, "too early") eq(ask("daily", 1), false, "too early by a message")
	M.click(win("Daily").Panel.Header.Close.Button)
	M.step(297) eq(button.Alert.Visible, true, "after five minutes") eq(text(hud().Right.DailyText), "Забрать!", "text") eq(toast(), "Награда готова! Забери её", "message")
	shot("pc_daily_ready", "Награда готова")
	M.click(button.Button) M.step(0.4) eq(rewardText(1), "Забрать", "button")
	M.click(reward(1).Take.Button) M.click(reward(1).Take.Button) M.step(0.5)
	eq(money(), 100, "taken once") eq(rewardText(1), "Получено", "marked") eq(reward(1).InHands.Visible, true, "check") eq(M.player:GetAttribute("DailyTaken"), "1", "for the clients")
	eq(toast(), "Награда: +$100  ·  монет +2", "the message") eq(win("Daily").Visible, true, "the window stays") M.step(0.1) shot("pc_daily_prize", "Награда получена")
	eq(ask("daily", 1), false, "not twice")
	for _, bad in ipairs({ 0, 11, 1.5, "1", {}, 0 / 0, -1 }) do eq(ask("daily", bad), false, "bad number") end eq(ask("daily", nil), false, "nothing")
	-- later everything can be taken in any order
	M.serverTime += 40 * 60 M.step(1) shot("pc_daily", "Ежедневные награды")
	eq(ask("daily", 4), true, "the fourth") eq(ask("daily", 2), true, "the second") eq(ask("daily", 6), false, "the sixth is closed") eq(money(), 100 + 500 + 200, "money")
	M.player:SetAttribute("World", 3) M.step(0.6) eq(text(reward(3).Amount), "$" .. require(GameGui.NumberFormat).short(Config.dailyMoney(3, 3)), "more in the third world") ok(Config.dailyMoney(3, 3) > 1000, "much more")
	M.serverTime += 80 * 60 M.step(4) eq(rewardText(10), "Забрать", "the last one")
	local m = money() M.click(reward(10).Take.Button) M.step(0.5) eq(money() - m, Config.dailyMoney(10, 3), "the big one") shot("pc_daily_last", "Последняя награда")
	-- the time counts over visits of one day
	local played = nil m, played = money(), workspace:GetServerTimeNow() - M.player:GetAttribute("DailyFrom")
	M.leave() M.step(1) eq(table.concat(M.shopSaved.daily.taken, ","), "1,2,4,10", "saved") ok(math.abs(M.shopSaved.daily.seconds - played) < 3, "saved time")
	M.serverTime += 3600 M.join() M.step(1) M.spawnCharacter(-168, { GUN }) M.step(0.5)
	ok(math.abs(workspace:GetServerTimeNow() - M.player:GetAttribute("DailyFrom") - played) < 4, "the hour outside does not count") eq(ask("daily", 1), false, "not again after coming back") eq(ask("daily", 3), true, "the rest is there")
	ok(money() > m, "money for the third")
	-- a new day while playing
	M.serverTime += 86400 M.step(2) eq(M.player:GetAttribute("DailyTaken"), "", "a new day") eq(ask("daily", 1), false, "the time starts again")
	M.serverTime += 121 * 60 M.step(1) m = money() eq(ask("daily", 10), true, "the last one again") eq(money() - m, Config.dailyMoney(10, 3), "the same money")
	M.leave() M.step(1) M.serverTime += 2 * 86400 M.join() M.step(1) eq(M.player:GetAttribute("DailyTaken"), "", "another day after coming back") ok(workspace:GetServerTimeNow() - M.player:GetAttribute("DailyFrom") < 3, "from zero")
	M.leave() M.step(1)
	for _, bad in ipairs({ 7, { day = "x" }, { day = 20003, seconds = 0 / 0, taken = "no" }, { day = 20003, seconds = -50, taken = { 99, "a", 2 } }, { day = 20003, seconds = 1e300 } }) do
		M.serverTime = 20003 * 86400 + 500 M.shopSaved.daily = bad M.join() M.step(1)
		local s = workspace:GetServerTimeNow() - M.player:GetAttribute("DailyFrom") ok(s >= 0 and s <= 86410, "broken save: " .. s) M.leave() M.step(1)
	end
end

local function shopTour(name, w, h)
	shopStart(w, h, true, 3000, {})
	shot(name .. "_play_base", "Задание на спавне")
	go("RopeShop")
	shot(name .. "_shop", "Магазин тросов")
	local grid = win("Shop").Panel.Body.Grid
	grid.CanvasPosition = Vector2.new(0, 10000)
	local g, c = M.box(grid), M.box(shopCards()[10])
	ok(c.y + c.h <= g.y + g.h + 1, name .. ": the last rope is reachable")
	ok(c.x >= g.x and c.x + c.w <= g.x + g.w, name .. ": cards fit the width")
	grid.CanvasPosition = Vector2.new(0, 0)
	M.click(shopCards()[2].Face.Act.Button) M.step(0.4)
	eq(owned("Верёвка"), 1, name .. ": buying by finger")
	go("BaitShop") shot(name .. "_shopbait", "Магазин приманок")
	go("SellPets") eq(win("Shop").Panel.Body.Empty.Visible, true, "nothing to sell")
	shot(name .. "_shopempty", "Продавать некого")
	-- windows of the big buttons
	go("none") M.step(0.3)
	M.click(hud().Right.Pets.Button) shot(name .. "_play_nopets", "Питомцев нет") M.click(win("Pets").Panel.Header.Close.Button)
	for i = 1, 5 do Data.addPet(M.player, Config.Pets[i * 9]) Data.caught(M.player, Config.Pets[i]) end M.step(0.3)
	M.click(hud().Right.Pets.Button) shot(name .. "_play_pets", "Мои питомцы") M.click(win("Pets").Panel.Header.Close.Button)
	M.click(hud().Side.Index.Button) shot(name .. "_play_index", "Индекс") M.click(win("Index").Panel.Header.Close.Button)
	for _, p in ipairs(M.player.Pets:GetChildren()) do p:Destroy() end
	M.step(1) M.click(hud().Side.Shop.Button) M.step(0.5) eq(M.player.Character.HumanoidRootPart.Position.Z, -92, name .. ": to the stalls by finger")
	-- the shop for Robux
	go("none") M.step(0.4)
	eq(hud().Side.Robux.Visible, false, name .. ": the big one is only for computers") M.click(hud().Right.Robux.Button) M.step(0.4) eq(win("Robux").Visible, true, name .. ": Robux by finger") shot(name .. "_robux", "Магазин за Робуксы")
	do
		local g3 = win("Robux").Panel.Body.Grid
		g3.CanvasPosition = Vector2.new(0, 10000)
		local a3, b3 = M.box(g3), M.box(g3.Offer10)
		ok(b3.y + b3.h <= a3.y + a3.h + 1 and b3.x + b3.w <= a3.x + a3.w and b3.x >= a3.x, name .. ": the last offer is reachable")
		M.click(win("Robux").Panel.Header.Close.Button) M.step(0.4) eq(hud().Boost.Visible, false, name .. ": no plate on a touch screen")
	end
	-- daily rewards
	local from = M.player:GetAttribute("DailyFrom") M.serverTime += 26 * 60 M.step(1) ok(hud().Right.Daily.Alert.Visible, name .. ": mark on the gift") shot(name .. "_daily_ready", "Награда готова")
	M.click(hud().Right.Daily.Button) M.step(0.4) eq(win("Daily").Visible, true, name .. ": rewards by finger") shot(name .. "_daily", "Ежедневные награды")
	do
		local before, body = money(), win("Daily").Panel.Body
		M.click(body.Grid.Reward1.Face.Take.Button) M.step(0.5) eq(money(), before + 100, name .. ": the first reward") ok(from ~= nil, "time is counted")
		body.Grid.CanvasPosition = Vector2.new(0, 10000)
		local g2, c2 = M.box(body.Grid), M.box(body.Grid.Reward10)
		ok(c2.y + c2.h <= g2.y + g2.h + 1 and c2.x + c2.w <= g2.x + g2.w and c2.x >= g2.x, name .. ": the last reward is reachable") shot(name .. "_daily_end", "Последняя награда")
		M.click(win("Daily").Panel.Header.Close.Button) M.step(3)
	end
	-- the panel of the game
	go("none") moveTo(20, -116) M.step(0.6) eq(M.player:GetAttribute("Bars"), "1", name .. ": bought by a step on the pad") moveTo(20, -106)
	map["00_FarmSpawn"].Gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.4)
	M.click(tapButton()) M.step(0.3) ok(strength() >= 2, name .. ": training by finger")
	shot(name .. "_play_train", "Тренировка")
	M.click(panel().Panel.Small.Button) M.step(0.4) eq(M.player:GetAttribute("Training"), nil, name .. ": gets off")
	M.player:SetAttribute("Strength", 30)
	M.player:SetAttribute("World", 6) moveTo(0, -6) M.step(0.4)
	shot(name .. "_play_edge", "У обрыва")
	M.click(panel().Panel.Picker.Next.Button) eq(worldName(), "Мир 1 · " .. MapConfig.Worlds[1].name, name .. ": the world by finger")
	M.click(bigButton()) eq(mode(), "aim", name .. ": the scale of the throw") shot(name .. "_play_aim", "Шкала броска") M.click(panel().Panel.Small.Button) M.step(0.2)
	throwTo(1) M.step(1) shot(name .. "_play_fly", "Трос летит") M.step(1) shot(name .. "_play_wait", "Приманка брошена")
	Shop.Play:FireServer("cancel") M.step(0.6)
	local l = untilHooked(1)
	if l then for _ = 1, 7 do if line() == l then pullWell(l) M.step(0.15) end end shot(name .. "_play_reel", "Питомец клюнул") end
	-- the big pictures and texts stay inside of the screen
	Shop.Play:FireServer("cancel") M.step(6)
	local function inside(what)
		for _, o in ipairs(big(what):GetDescendants()) do
			if o:IsA("TextLabel") then
				local b = M.box(o)
				local letters = utf8.len(o.Text) * o.TextSize * 0.62 * (b.h / o.Size.Y.Offset)      -- the label is wider than its text
				local x = b.x + b.w / 2
				ok(x - letters / 2 >= 0 and x + letters / 2 <= w and b.y >= 0 and b.y + b.h <= h, name .. ": " .. what .. "." .. o.Name .. " fits: " .. letters .. " of " .. w)
			end
		end
	end
	Shop.Play:FireClient(M.player, "caught", 120) M.step(0.9) inside("Caught") shot(name .. "_play_caught", "Питомец пойман") M.step(4)
	Shop.Play:FireClient(M.player, "finished", 14) M.step(1.2) inside("WorldDone") shot(name .. "_play_worlddone", "Мир пройден") M.step(4)
	go("none") moveTo(20, -106) M.step(1) map["00_FarmSpawn"].Gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.4)
	M.player:SetAttribute("Strength", 125) M.step(0.3) M.click(tapButton()) M.step(0.5) inside("LevelUp") shot(name .. "_play_level", "Новый уровень")
end
-- ---------------------------------------------------------------- the wheel of fortune, the lesson for new players, music
local function wheelBody() return win("Wheel").Panel.Body end
local function openWheel() M.click(hud().Right.Wheel.Button) M.step(0.4) end
local function serverNow() return workspace:GetServerTimeNow() end
-- the server will choose this field
local function nextField(index)
	for i, field in ipairs(Config.Wheel) do field.chance = i == index and 100 or 0 end
end
function SCENARIO.wheel()
	shopStart(1280, 720, false, 0, {})
	local sum = 0 for _, f in ipairs(Config.Wheel) do sum += f.chance ok(f.chance > 0, "every field can be won") end eq(sum, 100, "100 percent together")
	for w = 1, 15 do for rarity = 2, 4 do local n = 0 for _, pet in ipairs(Config.petsOfWorld[w]) do n += pet.rarity == rarity and 1 or 0 end ok(n > 0, "world " .. w .. " has pets of rarity " .. rarity) end end
	eq(text(hud().Right.WheelText), "Крути!", "ready for a new player") eq(hud().Right.Wheel.Alert.Visible, true, "mark")
	openWheel() eq(win("Wheel").Visible, true, "the window") eq(text(wheelBody().Banner.Status), "Бесплатный прокрут готов!", "free")
	eq(text(wheelBody().Chances.Row1.Chance), "27%", "the chances are shown") eq(text(wheelBody().Chances.Row10.Chance), "1%", "also the smallest") eq(text(wheelBody().Chances.Row1.Prize), "$400", "how much") M.step(0.5)
	shot("pc_wheel", "Колесо удачи")
	-- the first turn
	nextField(4)
	M.click(wheelBody().Spin.Button) M.click(wheelBody().Spin.Button) M.step(1)
	eq(text(wheelBody().Spin.Button.Face.Label), "КРУТИТСЯ…", "turns") eq(strength(), 0, "nothing is told before the wheel stands") ok(wheelBody().Stand.Disc.Rotation ~= 0, "the wheel moves") shot("pc_wheel_turns", "Колесо крутится")
	M.step(5) eq(strength(), 200, "a hundred pull-ups") eq(wheelBody().Prize.Visible, true, "the prize") eq(text(wheelBody().Prize.Card.What), "+200 силы", "its name") shot("pc_wheel_strength", "Приз: сила")
	local rest = (wheelBody().Stand.Disc.Rotation + 3 * 36 + 18) % 360 ok(rest > 0 and rest < 36, "the pointer stands on the field: " .. rest)
	M.click(wheelBody().Prize.Card.Take.Button) M.step(0.3) eq(wheelBody().Prize.Visible, false, "taken")
	eq(ask("spin"), false, "one free turn a day") M.click(wheelBody().Spin.Button) M.step(0.3) eq(toast(), "Бесплатный прокрут ещё не готов", "message") ok(string.match(text(wheelBody().Banner.Status), "^Бесплатно через 23:59:") ~= nil, text(wheelBody().Banner.Status))
	eq(text(hud().Right.WheelText), "23 ч", "time on the button") eq(hud().Right.Wheel.Alert.Visible, false, "no mark")
	M.step(2) shot("pc_wheel_wait", "Следующий прокрут через сутки")
	M.click(win("Wheel").Panel.Header.Close.Button)
	-- twenty-four hours, also outside of the game
	M.serverTime += 86400 - 60 M.step(1) eq(ask("spin"), false, "not a minute earlier") M.serverTime += 62 M.step(1) eq(toast(), "Можно бесплатно крутить колесо!", "message on the next day") eq(text(hud().Right.WheelText), "Крути!", "ready again")
	-- every prize
	local function turn(index)
		nextField(index) M.serverTime += 86401 M.step(0.5)
		local good, info = ask("spin") eq(good, true, "turn " .. index) eq(info.index, index, "field") M.step(5.2)
		return info.prize
	end
	local before = money() turn(1) eq(money(), before + 400, "money")
	M.player:SetAttribute("World", 4) before = money() eq(turn(6).amount, 11000, "more money in the fourth world") eq(money(), before + 11000, "given")
	eq(turn(5).name, "Морковка", "the next bait") M.step(1) eq(M.player:GetAttribute("Bait"), "Морковка", "chosen") ok(Config.has(M.player:GetAttribute("Gear"), "Морковка"), "bought")
	eq(turn(9).name, "Верёвка", "the next rope") M.step(1) eq(M.player:GetAttribute("Rope"), "Верёвка", "chosen") eq(owned("Верёвка"), 1, "in the backpack")
	for index, rarity in pairs({ [3] = 2, [7] = 3, [10] = 4 }) do
		local n = #M.player.Pets:GetChildren()
		local pet = turn(index) eq(Config.petByName[pet.name].rarity, rarity, "rarity") eq(Config.petByName[pet.name].world, 4, "of the last open world") eq(#M.player.Pets:GetChildren(), n + 1, "in the pen") ok(Config.inAlbum(M.player:GetAttribute("Album"), pet.name), "in the album")
	end
	for _ = 1, 20 do Data.addPet(M.player, Config.Pets[1]) end
	local full = turn(3) eq(full.kind, "money", "no place in the pen: money") eq(#M.player.Pets:GetChildren(), Config.PenPlaces, "not more pets")
	for _, p in ipairs(M.player.Pets:GetChildren()) do p:Destroy() end
	-- bonuses
	turn(8) eq(Config.boost(M.player, "Money", serverNow()), 2, "x2") eq(Config.boost(M.player, "Strength", serverNow()), 1, "only money")
	Data.addPet(M.player, Config.Pets[1]) before = money() M.step(4) ok(math.abs(money() - before - 4 * 2 * Config.Pets[1].income) <= 2 * Config.Pets[1].income, "double income: " .. money() - before) ok(string.match(text(hud().Boost.Label), "^x2 14:") ~= nil, "time on the plate: " .. text(hud().Boost.Label))
	before = money() Data.add(M.player, "Money", 1000) ok(money() - before < 1100, "a sale is not doubled")
	turn(2) M.step(1) ok(string.find(text(hud().Stats.Strength.Line.Extra), "x2 1", 1, true) ~= nil, "time next to the strength") shot("pc_wheel_boost", "Бонусы работают")
	M.player:SetAttribute("Bars", "1") moveTo(20, -106) M.step(0.4) map["00_FarmSpawn"].Gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.4) before = strength() Shop.Play:FireServer("rep") M.step(0.2) eq(strength() - before, 4, "double strength") Shop.Play:FireServer("off") M.step(0.3)
	M.serverTime += 700 M.step(1.5) ok(Config.boost(M.player, "Strength", serverNow()) == 2, "still on") M.serverTime += 300 M.step(1.5) eq(Config.boost(M.player, "Strength", serverNow()), 1, "it ends") eq(text(hud().Boost.Label), "x2 ДЕНЕГ", "the plate is off again")
	turn(2) M.leave() M.step(0.5) eq(M.shopSaved.strength, strength(), "saved") local seconds = M.player:GetAttribute("BoostStrength") - serverNow() M.serverTime += 5000 M.join() M.step(1) ok(math.abs(M.player:GetAttribute("BoostStrength") - serverNow() - seconds) < 5, "the bonus waits while the player is away")
	M.serverTime += 86400
	-- leaving while the wheel turns: the prize is not lost
	nextField(1) before = money() eq(ask("spin"), true, "turn") eq(ask("spin"), false, "one at a time") M.leave() M.step(0.5) ok(M.shopSaved.money >= before + Config.wheelPrize(1, M.player).amount, "given on leaving")
	-- broken saves
	for _, bad in ipairs({ 7, { next = "x", spins = "y" }, { next = 1e300, spins = -4 }, { next = 0 / 0, spins = 2.5 } }) do
		M.shopSaved.wheel = bad M.shopSaved.boosts = bad M.shopSaved.receipts = bad M.join() M.step(1)
		ok(M.player:GetAttribute("WheelNext") <= serverNow() + 86400 and M.player:GetAttribute("Spins") >= 0, "broken save") M.leave() M.step(0.6)
	end
end

function SCENARIO.wheel_buy()
	shopStart(1280, 720, false, 0, {})
	local decide = function(id, product, who) local r = nil task.spawn(function() r = M.data[M.market].invoke({ PlayerId = who or 1, ProductId = product, PurchaseId = id }) end) M.step(0.5) return r and r.Name end
	openWheel() M.click(wheelBody().Packs.Pack1.Button) M.step(0.3) eq(#M.prompts, 0, "no purchase without a product") eq(toast(), "Покупки за Робуксы скоро откроются!", "message")
	eq(decide("a", 0), "NotProcessedYet", "0 is not a product") eq(M.player:GetAttribute("Spins"), 0, "nothing is given") M.leave() M.step(1)
	Config.Spins[2].product = 111 M.shopSaved.wheel.next = serverNow() + 5000 M.join() M.step(1)
	eq(decide("p1", 111), "PurchaseGranted", "paid") eq(M.player:GetAttribute("Spins"), 5, "five turns") eq(M.shopSaved.wheel.spins, 5, "saved at once") eq(M.shopSaved.receipts[1], "p1", "the purchase is written down")
	eq(decide("p1", 111), "PurchaseGranted", "Roblox asks again") eq(M.player:GetAttribute("Spins"), 5, "given once")
	eq(decide("p2", 222), "NotProcessedYet", "an unknown product") eq(decide("p3", 111, 77), "NotProcessedYet", "the player is not here")
	M.shopDown = true eq(decide("p4", 111), "NotProcessedYet", "not saved: Roblox will ask again") M.shopDown = false eq(decide("p4", 111), "PurchaseGranted", "saved now") eq(M.player:GetAttribute("Spins"), 10, "and not twice") M.log = {}
	nextField(1) eq(ask("spin"), true, "a bought turn") eq(M.player:GetAttribute("Spins"), 9, "one less") M.step(5.2) M.leave() M.step(1) eq(M.shopSaved.wheel.spins, 9, "saved")
	M.join() M.step(1) eq(decide("p1", 111), "PurchaseGranted", "an old purchase after coming back") eq(M.player:GetAttribute("Spins"), 9, "is not given again")
end
-- in some countries random prizes must not be sold
function SCENARIO.wheel_policy()
	M.policy = true
	shopStart(1280, 720, false, 0, {})
	openWheel() eq(wheelBody().Packs.Pack1.Visible, false, "no buttons") eq(wheelBody().Packs.Closed.Visible, true, "a text instead") shot("pc_wheel_closed", "Покупка закрыта") nextField(1) eq(ask("spin"), true, "the free turn works")
end
function SCENARIO.wheel_policyDown()
	M.policyDown = true
	shopStart(1280, 720, false, 0, {}) M.step(15)
	openWheel() eq(wheelBody().Packs.Pack1.Visible, false, "not sold when Roblox does not answer")
end
-- a product with a number: the window of Roblox opens, the price comes from the page of the game
function SCENARIO.wheel_product()
	TWEAK = function() Config.Spins[2].product = 111 end
	shopStart(1280, 720, false, 0, {}) TWEAK = nil
	openWheel() eq(text(wheelBody().Packs.Pack2.Button.Face.Price), "25", "the real price") M.click(wheelBody().Packs.Pack2.Button) M.step(0.2) eq(M.prompts[1], 111, "the window of Roblox")
	nextField(10) M.click(wheelBody().Spin.Button) M.step(5.8) eq(wheelBody().Prize.Visible, true, "a pet") shot("pc_wheel_pet", "Приз: легендарный питомец")
	-- closing the window while the wheel turns
	M.click(wheelBody().Prize.Card.Take.Button) M.leave() M.step(0.5) M.shopSaved.wheel.next = 0
end
local function wheelTour(name, w, h)
	shopStart(w, h, true, 3000, {})
	shot(name .. "_wheel_hud", "Кнопка колеса")
	openWheel() eq(win("Wheel").Visible, true, name .. ": the wheel by finger") M.step(0.4) shot(name .. "_wheel", "Колесо удачи")
	local panelBox = M.box(win("Wheel").Panel)
	for _, part in ipairs({ wheelBody().Stand, wheelBody().Spin, wheelBody().Packs, wheelBody().Banner }) do local b = M.box(part) ok(b.x >= panelBox.x and b.y >= panelBox.y and b.x + b.w <= panelBox.x + panelBox.w and b.y + b.h <= panelBox.y + panelBox.h, name .. ": inside the window: " .. part.Name) end
	ok(M.box(wheelBody().Chances).h > 60, name .. ": place for the chances")
	nextField(7) M.click(wheelBody().Spin.Button) M.step(5.8) eq(wheelBody().Prize.Visible, true, name .. ": prize") shot(name .. "_wheel_prize", "Приз")
	local c, b = M.box(wheelBody().Prize.Card), M.box(wheelBody().Prize) ok(c.y >= b.y and c.y + c.h <= b.y + b.h, name .. ": the card fits")
	M.click(wheelBody().Prize.Card.Take.Button) M.step(0.2) M.click(win("Wheel").Panel.Header.Close.Button) M.step(0.4)
	M.player:SetAttribute("BoostMoney", serverNow() + 899) M.player:SetAttribute("BoostStrength", serverNow() + 899) M.step(1.2) shot(name .. "_wheel_boost", "Бонусы")
end
function SCENARIO.wheel_phone_small() wheelTour("phone_small", 640, 360) end
function SCENARIO.wheel_phone() wheelTour("phone", 844, 390) end
function SCENARIO.wheel_upright() wheelTour("phone_upright", 390, 844) end
function SCENARIO.wheel_tablet() wheelTour("tablet", 1024, 768) end

-- a new player goes through the whole lesson
local function card() return hud().Tutorial end
local function lesson(name, w, h, touch)
	TUTOR = true
	shopStart(w, h, touch, nil, {})
	local function step(n, part, what) M.step(0.3) eq(card():GetAttribute("Step"), n, name .. ": step " .. what) ok(string.find(text(card().Card.Text), part, 1, true) ~= nil, name .. ": " .. what .. ": " .. text(card().Card.Text)) shot(name .. "_tutor" .. n .. what, "Обучение, шаг " .. n) end
	local function arrows() local n = 0 for _, p in ipairs(workspace.PlayModels.Tutorial:GetChildren()) do n += p.Position.Y > -100 and 1 or 0 end return n end
	eq(M.player:GetAttribute("Tutor"), true, "for a new player")
	step(1, "жёлтую плиту", "a") ok(arrows() > 5, "arrows on the ground: " .. arrows())
	eq(ask("tutor", "done"), false, "no reward without the steps") eq(money(), 250, "no money")
	moveTo(20, -116) M.step(0.4) step(2, "начни тренировку", "a") moveTo(20, -106) map["00_FarmSpawn"].Gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.3) step(2, "Сила 0 из 30", "b") eq(arrows(), 0, "no arrows while training")
	for _ = 1, 15 do Shop.Play:FireServer("rep") M.step(0.3) end
	step(3, "Слезь", "a") Shop.Play:FireServer("off") step(3, "к обрыву", "b") moveTo(0, -6) step(3, "БРОСИТЬ", "c")
	throwTo(1) step(3, "Жди", "d") for _ = 1, 400 do if card():GetAttribute("Step") ~= 3 then break end M.step(0.1) if not line() then throwTo(1) end end
	step(4, "ТЯНИ", "a") Shop.Play:FireServer("cancel") M.step(1.5) step(4, "БРОСИТЬ", "b")
	Data.addPet(M.player, Config.Pets[1]) Data.caught(M.player, Config.Pets[1]) step(5, "в загоне", "a") moveTo(50, -150) step(6, "Купи", "a")
	M.player:SetAttribute("Money", 20) step(6, "Накопи ещё $", "b") M.player:SetAttribute("Money", 200) go("BaitShop") M.click(shopCards()[2].Face.Act.Button) M.step(0.4) M.click(win("Shop").Panel.Header.Close.Button) go("none")
	step(7, "колесо", "a") eq(hud().Right.Wheel.Point.Visible, true, "the button blinks")
	nextField(4) local before = money() M.click(hud().Right.Wheel.Button) M.step(0.4) M.click(wheelBody().Spin.Button) M.step(1)
	eq(M.player:GetAttribute("Tutor"), nil, "the lesson is over") ok(money() >= before + 300 and money() < before + 340, "the reward: " .. money() - before) eq(card().Visible, false, "the card is gone") eq(hud().Right.Wheel.Point.Visible, false, "no blinking") eq(workspace.PlayModels:FindFirstChild("Tutorial"), nil, "no arrows")
	eq(ask("tutor", "done"), false, "one reward") M.step(6) M.leave() M.step(1) eq(M.shopSaved.tutor, "off", "saved") M.join() M.step(1) eq(M.player:GetAttribute("Tutor"), nil, "not again")
end
function SCENARIO.tutor_pc() lesson("pc", 1280, 720, false) end
function SCENARIO.tutor_phone() lesson("phone", 844, 390, true) end
function SCENARIO.tutor_upright() lesson("phone_upright", 390, 844, true) end
function SCENARIO.tutor_small() lesson("phone_small", 640, 360, true) end
function SCENARIO.tutor_skip()
	TUTOR = true
	shopStart(1280, 720, false, nil, {})
	M.leave() M.step(1) eq(M.shopSaved.tutor, "on", "saved in the middle") M.join() M.step(1) M.spawnCharacter(-168, {}) M.step(0.5) eq(M.player:GetAttribute("Tutor"), true, "goes on")
	M.leave() M.step(1) M.shopSaved = { money = 10 } M.join() M.step(1) eq(M.player:GetAttribute("Tutor"), nil, "an old player does not need it")
end
function SCENARIO.tutor_skip2()
	TUTOR = true
	shopStart(1280, 720, false, nil, {})
	M.click(card().Skip.Button) M.step(0.5) eq(card().Visible, false, "skipped") eq(money(), 250, "no reward") eq(M.player:GetAttribute("Tutor"), nil, "off")
end

function SCENARIO.music()
	local Sounds = game:GetService("SoundService")
	TWEAK = function() M.badSounds[Config.Music.tracks[2].id] = true end
	shopStart(1280, 720, false, 0, {}) TWEAK = nil
	M.step(5) local sound = Sounds.GameMusic eq(sound.SoundGroup, Sounds.Music, "the slider works for it") M.step(20) ok(math.abs(sound.Volume - Config.Music.volume) < 0.01, "quiet: " .. sound.Volume)
	M.step(700) local heard = {} for i, id in ipairs(M.played) do heard[id] = true ok(id ~= M.played[i - 1], "not the same twice") end
	local n = 0 for _ in pairs(heard) do n += 1 end eq(n, #Config.Music.tracks - 1, "all tracks that load") eq(heard[Config.Music.tracks[2].id], nil, "the broken one is skipped")
end

-- fast running: the key, the button and the scale
function SCENARIO.sprint()
	shopStart(1280, 720, false, 0, nil)
	local human, box, camera = M.player.Character.Humanoid, hud().Sprint, workspace.CurrentCamera
	local function speed() return M.get(human, "WalkSpeed") end
	local function left() return box.Track.Fill.Size.X.Scale end
	local function walk(on) M.rawSet(human, "MoveDirection", on and Vector3.new(0, 0, 1) or Vector3.zero) end
	M.rawSet(human, "WalkSpeed", 16) M.step(0.2)
	eq(left(), 1, "full") eq(box:GetAttribute("State"), "off", "walks")
	M.hold("LeftShift", true) M.step(0.3) eq(speed(), 16, "standing still costs nothing") eq(left(), 1, "still full")
	walk(true) M.step(0.5) eq(speed(), Config.Sprint.speed, "runs") ok(left() < 0.97, "the scale goes down") ok(camera.FieldOfView > 75, "wider view") eq(box:GetAttribute("State"), "run", "green")
	shot("pc_play_sprint", "Быстрый бег") M.hold("LeftShift", false) M.step(1) eq(speed(), 16, "walks again") ok(math.abs(camera.FieldOfView - 70) < 0.5, "the view is as before: " .. camera.FieldOfView)
	M.step(3) eq(left(), 1, "full again")
	-- the button switches it on; the empty scale switches it off
	M.click(box.Run.Button) M.step(0.2) eq(speed(), Config.Sprint.speed, "by the button") M.step(4) eq(speed(), Config.Sprint.speed, "still runs") M.step(Config.Sprint.seconds - 4) eq(speed(), 16, "out of breath") ok(left() < 0.2, "empty") shot("pc_play_sprintempty", "Шкала бега пустая")
	M.hold("LeftShift", true) M.step(0.2) eq(speed(), 16, "not at once") M.step(2) eq(speed(), Config.Sprint.speed, "after a short rest") M.hold("LeftShift", false) M.step(6)
	M.click(box.Run.Button) M.step(0.2) M.click(box.Run.Button) M.step(0.2) eq(speed(), 16, "the second click switches it off")
	-- on the edge the own camera takes over: the view does not stay wide
	M.click(box.Run.Button) M.step(0.4) moveTo(0, -6) M.step(0.2) walk(false) throwTo() M.step(3) eq(speed(), 16, "stands") Shop.Play:FireServer("cancel") M.step(2) ok(math.abs(camera.FieldOfView - 70) < 0.5, "the view after a throw: " .. camera.FieldOfView)
	-- a new character
	M.spawnCharacter(-168, {}) human = M.player.Character.Humanoid M.rawSet(human, "WalkSpeed", 16) walk(true) M.step(0.5) ok(speed() == 16 or speed() == Config.Sprint.speed, "works after a respawn " .. speed())
	M.leave() M.step(0.5)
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

-- ---------------------------------------------------------------- more players, rebirth, decorations, the boss
local function other(name, id, z, x)
	local p = M.addPlayer(name, id, z)
	M.rawSet(p.Character.HumanoidRootPart, "Position", Vector3.new(x or 6, 3, z or -168)) M.solve(p.Character)
	M.step(0.8)
	return p
end
local function told(p, name) for i = #M.told, 1, -1 do local t = M.told[i] if t[1] == p and t[2] == name then return t end end end
local function givePets(p, list) for _, i in ipairs(list) do Data.addPet(p, Config.Pets[i]) end end
local function played(name) local n = 0 for _, s in ipairs(game:GetService("SoundService"):GetChildren()) do if s.Name == "Fx" .. name then n += 1 end end return n end
local function models(name) local n = 0 for _, m in ipairs(workspace.PlayModels:GetChildren()) do if m.Name == name then n += 1 end end return n end
local function openPets() for _, n in ipairs({ "Rebirth", "Decor", "Trade", "Away" }) do if win(n).Visible then M.click(win(n).Panel.Header.Close.Button) M.step(0.4) end end if not win("Pets").Visible then M.click(hud().Right.Pets.Button) M.step(0.3) end return win("Pets").Panel.Body end
local function inside(box, part, what) local a, b = M.box(box), M.box(part) ok(b.x >= a.x - 0.5 and b.y >= a.y - 0.5 and b.x + b.w <= a.x + a.w + 0.5 and b.y + b.h <= a.y + a.h + 0.5, what .. " inside: " .. part.Name) end

function SCENARIO.new_rebirth()
	shopStart(1280, 720, false, 5000, {})
	givePets(M.player, { 1, 9 }) Data.caught(M.player, Config.Pets[2]) Data.setItem(M.player, "Морской канат", true) Data.addBar(M.player, 1) M.player:SetAttribute("Strength", 900) M.step(0.3)
	local body = openPets() eq(body.Rebirth.Alert.Visible, false, "not yet") M.click(body.Rebirth.Button) M.step(0.4)
	local b = win("Rebirth").Panel.Body
	eq(win("Rebirth").Visible, true, "the window") eq(win("Pets").Visible, false, "instead of the pets") eq(text(b.Do.Button.Face.Label), "Сначала пройди все миры: 0 из 15", "too early") shot("pc_new_rebirth_early", "Перерождение: рано")
	M.click(b.Do.Button) M.step(0.5) eq(M.player:GetAttribute("Rebirths"), 0, "nothing") local _, why = ask("rebirth") eq(why, "rebirthEarly", "the server says no")
	M.player:SetAttribute("World", 16) M.step(0.4) eq(hud().Right.Pets.Alert.Visible, true, "the mark") eq(text(b.Do.Button.Face.Label), "ПЕРЕРОДИТЬСЯ", "now") eq(text(b.Gain.Now), "Сейчас x1", "now") eq(text(b.Gain.Then), "Станет x2", "then")
	ok(string.find(text(b.Lose.List), "Тросы", 1, true) and not string.find(text(b.Keep.List), "Тросы", 1, true), "ropes are lost") shot("pc_new_rebirth", "Перерождение")
	M.click(b.Do.Button) M.step(0.3) eq(M.player:GetAttribute("Rebirths"), 0, "one press is not enough") eq(text(b.Do.Button.Face.Label), "ТОЧНО? НАЖМИ ЕЩЁ РАЗ", "asks") shot("pc_new_rebirth_sure", "Точно?")
	M.step(4.5) eq(text(b.Do.Button.Face.Label), "ПЕРЕРОДИТЬСЯ", "forgotten") M.click(b.Do.Button) M.step(0.2) M.click(b.Do.Button) M.step(0.5)
	eq(M.player:GetAttribute("Rebirths"), 1, "reborn") eq(M.player:GetAttribute("World"), 1, "from the first world") ok(money() < 300, "money " .. money()) ok(strength() < 40, "strength " .. strength()) eq(M.player:GetAttribute("Bars"), "", "bars") eq(M.player:GetAttribute("Rope"), "Бечёвка", "rope") eq(owned("Морской канат"), 0, "no old rope")
	eq(#M.player.Pets:GetChildren(), 2, "pets stay") ok(Config.inAlbum(M.player:GetAttribute("Album"), Config.Pets[2].name), "the index stays") eq(M.player:GetAttribute("Quest"), 0, "the quest is new") eq(win("Rebirth").Visible, false, "closed") M.step(0.5) shot("pc_new_reborn", "Перерождение!")
	eq(text(big("WorldDone").Title), "ПЕРЕРОЖДЕНИЕ!", "banner") ok(M.player.Character.Head:FindFirstChild("Title") ~= nil, "the title") eq(text(M.player.Character.Head.Title.Label), "Следопыт  x2", "over the head")
	M.step(5) local function pure() local m = 0 for _, o in ipairs(M.player.Pets:GetChildren()) do local p = Config.petByName[o.Name] if p.gives == "Money" then m += p.income end end return m end
	local m = money() M.step(10) local got = money() - m ok(pure() > 0 and got >= pure() * 2 * 9 - 1 and got <= pure() * 2 * 11 + 1, "twice as much: " .. got .. " of " .. pure())
	openPets() ok(string.find(text(win("Pets").Panel.Body.Banner.Income), "x2 ко всему", 1, true), "why so much: " .. text(win("Pets").Panel.Body.Banner.Income))
	local _, again = ask("rebirth") eq(again, "rebirthEarly", "not twice")
	M.leave() M.step(1) eq(M.shopSaved.rebirths, 1, "saved") local saved = M.shopSaved.life ok(type(saved) == "table", "life is saved")
	M.join() M.spawnCharacter(-168, {}) M.step(1.5) eq(M.player:GetAttribute("Rebirths"), 1, "loaded") eq(M.player:GetAttribute("Life"), "|" .. table.concat(saved, "|"):gsub("^|", ""):gsub("|$", "") .. (#table.concat(saved, "") > 0 and "|" or ""), "life") M.leave() M.step(0.5)
end

function SCENARIO.new_away()
	local income, pets = 0, {}
	TWEAK = function() for _, i in ipairs({ 1, 9, 17, 2 }) do table.insert(pets, Config.Pets[i].name) end end
	M.shopSaved = { money = 100, strength = 7, gear = {}, pets = pets, world = 3, quest = 0, album = {}, seen = M.serverTime - 3 * 3600 - 120, rebirths = 2, life = {}, follow = "auto", decor = { "Белый забор", "Нет такого" }, fence = "Белый забор", floor = "Золотой пол", fountain = 7 }
	shopStart(1280, 720, false, nil, {}) M.step(2.2)
	for _, n in ipairs(pets) do local p = Config.petByName[n] income += p.gives == "Money" and p.income or 0 end
	eq(win("Away").Visible, true, "the window") local want = M.player:GetAttribute("AwayMoney") ok(math.abs(want - income * 10920 * 0.25 * 3) < income * 10, "sum " .. want .. " / " .. income) ok(money() >= 100 + want, "already there")
	eq(text(win("Away").Panel.Body.Time), "Тебя не было 3 ч 2 мин", "how long") shot("pc_new_away", "Пока тебя не было")
	for _, part in ipairs(win("Away").Panel.Body:GetChildren()) do if part:IsA("GuiObject") then inside(win("Away").Panel, part, "away") end end
	M.click(win("Away").Panel.Body.Take.Button) M.step(0.4) eq(win("Away").Visible, false, "closed")
	eq(M.player:GetAttribute("DecorFence"), "Белый забор", "fence") eq(M.player:GetAttribute("DecorFloor"), "Зелёная трава", "a floor that was not bought") eq(M.player:GetAttribute("DecorFountain"), "Без фонтана", "broken") eq(M.player:GetAttribute("Decor"), "Белый забор", "list")
	M.leave() M.step(1) M.join() M.spawnCharacter(-168, {}) M.step(3) eq(M.player:GetAttribute("AwayMoney"), nil, "a short pause does not count") M.leave() M.step(1)
	M.serverTime += 86400 * 5 M.join() M.spawnCharacter(-168, {}) M.step(1.5) ok(math.abs(M.player:GetAttribute("AwayMoney") - income * 8 * 3600 * 0.25 * 3) < 2, "not more than eight hours") M.leave() M.step(1)
	for _, bad in ipairs({ { seen = "x", rebirths = "y", life = 5, decor = 5, follow = 3 }, { seen = 0 / 0, rebirths = -4 }, { seen = 1e18, rebirths = 1.5, pets = { "Щенок" } } }) do M.shopSaved = bad M.join() M.step(1) ok(M.player:GetAttribute("Rebirths") >= 0 and M.player:GetAttribute("Rebirths") % 1 == 0, "broken save") ok(money() == money() and money() < 1e6, "money " .. money()) M.leave() M.step(1) end
end

function SCENARIO.new_company()
	shopStart(1280, 720, false, 0, {})
	eq(M.player:GetAttribute("Follow"), nil, "nobody yet") givePets(M.player, { 1, 80, 3 }) M.step(1)
	local best, first = Config.Pets[80].name, Config.Pets[1].name
	local function slotOf(name) return M.player.Pets[name]:GetAttribute("Slot") end
	eq(M.player:GetAttribute("Follow"), slotOf(best), "the best one") eq(models(best), 1, "drawn once") local at = M.get(workspace.PlayModels[best].Root, "CFrame").Position local me = M.player.Character.HumanoidRootPart.Position
	ok((at - me).Magnitude < 12, "beside the player") M.step(6) shot("pc_new_follow_hud", "Питомец рядом")
	moveTo(20, -100) M.step(0.3) local v = M.get(workspace.PlayModels[best].Root, "CFrame").Position moveTo(26, -80) for _ = 1, 12 do M.step(0.25) end v = M.get(workspace.PlayModels[best].Root, "CFrame").Position ok((v - Vector3.new(26, v.Y, -80)).Magnitude < 11, "runs after him " .. tostring((v - Vector3.new(26, v.Y, -80)).Magnitude))
	local grid = openPets().Grid
	local function card(name) for _, c in ipairs(grid:GetChildren()) do if c.Name == "Pet" and text(c.Face.ItemName) == name then return c end end end
	eq(card(best).Face.Near.Visible, true, "the mark") shot("pc_new_pets", "Мои питомцы: кто рядом")
	M.click(card(first)) M.step(0.5) eq(M.player:GetAttribute("Follow"), slotOf(first), "another one") eq(toast(), first .. " бежит за тобой", "message") eq(card(best).Face.Near.Visible, false, "not the old one")
	M.click(card(first)) M.step(0.5) eq(M.player:GetAttribute("Follow"), nil, "goes home") eq(toast(), first .. " вернулся в загон", "message 2") M.step(0.6) givePets(M.player, { 100 }) M.step(0.2) eq(M.player:GetAttribute("Follow"), nil, "a new pet does not change it")
	M.click(card(first)) M.step(0.5) M.player.Pets[first]:Destroy() M.step(0.3) eq(M.player:GetAttribute("Follow"), slotOf(Config.Pets[100].name), "sold: the best one comes")
	-- another player: his pet and title are seen too
	local anna = other("Аня", 2, -150, 10) givePets(anna, { 97 }) anna:SetAttribute("Rebirths", 7) M.step(1) eq(models(Config.Pets[97].name), 1, "her pet") eq(text(anna.Character.Head.Title.Label), "Легенда каньона  x8", "her title")
	eq(M.ask(anna, "follow", M.player.Pets[best]), false, "not somebody else's pet") eq(M.ask(anna, "follow", "x"), false, "nonsense") eq(M.ask(anna, "follow", workspace), false, "nonsense 2")
	M.removePlayer(anna) M.step(0.5) eq(models(Config.Pets[97].name), 0, "she has left") M.leave() M.step(1) eq(M.shopSaved.follow, "auto" == M.shopSaved.follow and "auto" or first, "saved choice")
end

function SCENARIO.new_friends()
	M.friends["1-2"] = true
	shopStart(1280, 720, false, 0, {}) givePets(M.player, { 1, 9 }) M.step(0.5)
	eq(M.player:GetAttribute("Friends") or 0, 0, "alone") local anna = other("Аня", 2) eq(M.player:GetAttribute("Friends"), 1, "a friend") eq(anna:GetAttribute("Friends"), 1, "both") eq(toast(), "Друг Аня в игре! Доход +10%", "message") ok(told(anna, "friend") ~= nil, "she knows it too")
	local boris = other("Борис", 3) eq(M.player:GetAttribute("Friends"), 1, "not a friend") eq(Config.boost(M.player, "Money", 0), 1.1, "more money") eq(Config.boost(M.player, "Strength", 0), 1, "not more strength") openPets() ok(string.find(text(win("Pets").Panel.Body.Banner.Income), "друзья +10%", 1, true), "in the window: " .. text(win("Pets").Panel.Body.Banner.Income))
	M.removePlayer(anna) M.step(0.4) eq(M.player:GetAttribute("Friends"), 0, "she has left") M.friendsDown = true local again = other("Аня", 2) eq(M.player:GetAttribute("Friends"), 0, "Roblox does not answer") M.friendsDown = false M.step(185) eq(M.player:GetAttribute("Friends"), 1, "asked again later") M.removePlayer(boris) M.leave() M.step(0.5)
end

function SCENARIO.new_decor()
	shopStart(1280, 720, false, 3000, {}, -168)
	M.step(1) local pen = M.player:GetAttribute("Pen") if not pen then Shop.Play:FireServer("home") M.step(1) pen = M.player:GetAttribute("Pen") end ok(pen ~= nil, "has a pen")
	local post = M.create("Part", "Post", map["00_FarmSpawn"].Pens["Pen" .. pen]) M.rawSet(post, "Color", Color3.fromRGB(1, 2, 3)) M.rawSet(post, "Material", Enum.Material.SmoothPlastic) local cap = M.create("Part", "PostCap", map["00_FarmSpawn"].Pens["Pen" .. pen]) M.rawSet(cap, "Color", Color3.fromRGB(1, 2, 3)) M.rawSet(cap, "Material", Enum.Material.SmoothPlastic) M.rawSet(cap, "Position", Vector3.new(60, 5, -150))
	M.click(openPets().Decor.Button) M.step(0.4) local b = win("Decor").Panel.Body eq(win("Decor").Visible, true, "the window")
	local function cards() local out = {} for _, c in ipairs(b.Grid:GetChildren()) do if c.Name == "Card" and c.Visible then table.insert(out, c) end end table.sort(out, function(x, y) return x.LayoutOrder < y.LayoutOrder end) return out end
	local function button(i) return cards()[i].Face.Act.Button end
	eq(#cards(), 6, "fences") eq(text(button(1).Face.Label), "Выбрано", "the first is chosen") eq(text(button(2).Face.Label), "Купить", "enough") eq(text(button(3).Face.Label), "Не хватает", "not enough") shot("pc_new_decor_fence", "Заборы")
	M.click(button(3)) M.step(0.3) eq(money(), 3000, "not bought") M.click(button(2)) M.click(button(2)) M.step(0.9) eq(money(), 500, "paid once") eq(M.player:GetAttribute("DecorFence"), "Белый забор", "chosen") ok(post.Color ~= Color3.fromRGB(1, 2, 3) and post.Color.R > 0.8, "a white fence") ok(workspace.PlayModels:FindFirstChild("Pen" .. pen .. "fence") ~= nil, "ornaments")
	M.click(button(1)) M.step(0.9) eq(M.player:GetAttribute("DecorFence"), "Деревянный забор", "back") eq(post.Color.R, 1 / 255, "the old colours") eq(#workspace.PlayModels["Pen" .. pen .. "fence"]:GetChildren(), 0, "no ornaments") eq(text(button(2).Face.Label), "Выбрать", "still own")
	local tabs = {} for i = 1, 3 do tabs[i] = b.Tabs["Option" .. i].Button end
	M.player:SetAttribute("Money", 1e9) eq(#tabs, 3, "tabs") M.click(tabs[2]) M.step(0.5) eq(#cards(), 6, "floors") shot("pc_new_decor_floor", "Полы") for i = 2, 6 do eq(ask("decor", Config.Decor.floor[i].name), true, "bought") M.step(0.7) ok(#workspace.PlayModels["Pen" .. pen .. "floor"]:GetChildren() >= 5, "floor " .. i) end
	M.click(tabs[3]) M.step(0.5) eq(#cards(), 6, "fountains") shot("pc_new_decor_fountain", "Фонтаны") for i = 2, 6 do eq(ask("decor", Config.Decor.fountain[i].name), true, "bought") M.step(0.7) ok(#workspace.PlayModels["Pen" .. pen .. "fountain"]:GetChildren() > 15, "fountain " .. i) end M.click(button(1)) M.step(0.9) eq(#workspace.PlayModels["Pen" .. pen .. "fountain"]:GetChildren(), 0, "no fountain")
	eq(ask("decor", "Нет такого"), false, "nonsense") eq(ask("decor", 5), false, "nonsense 2") ask("decor", "Золотой фонтан") M.step(0.5) local m = money() eq(ask("decor", "Золотой фонтан"), true, "again") eq(money() >= m, true, "free the second time")
	M.leave() M.step(1) eq(M.shopSaved.fountain, "Золотой фонтан", "saved") eq(#M.shopSaved.decor, 11, "bought ones") eq(workspace.PlayModels:FindFirstChild("Pen" .. pen .. "fountain"), nil, "the pen is empty again")
end

local function tradeBody() return win("Trade").Panel.Body end
local function ownCell(name) for _, c in ipairs(tradeBody().Deal.Mine:GetChildren()) do if c.Name == "Own" and text(c.Face.PetName) == name then return c end end end
local function setup(w, h, touch)
	shopStart(w or 1280, h or 720, touch or false, 0, {})
	local anna = other("Аня", 2) givePets(M.player, { 1, 9, 17, 48 }) givePets(anna, { 80, 2 }) M.step(0.4)
	return anna
end
function SCENARIO.new_trade()
	shopStart(1280, 720, false, 0, {}) M.click(openPets().Trade.Button) M.step(0.4) eq(tradeBody().Lobby.Alone.Visible, true, "alone") shot("pc_new_trade_alone", "Обмен: никого нет") M.canInvite = true M.click(tradeBody().Lobby.Alone.Invite.Button) M.step(0.4) eq(M.invites, 1, "invites")
	local anna = other("Аня", 2) givePets(M.player, { 1, 9, 17, 48 }) givePets(anna, { 80, 2 }) M.step(0.6) eq(tradeBody().Lobby.Alone.Visible, false, "somebody is here") eq(text(tradeBody().Lobby.List.Row.PlayerName), "Аня", "her name") shot("pc_new_trade_list", "Обмен: с кем")
	M.click(tradeBody().Lobby.List.Row.Ask.Button) M.step(0.3) ok(told(anna, "tradeAsk") ~= nil, "she is asked") eq(text(tradeBody().Lobby.List.Row.Ask.Button.Face.Label), "Ждём ответа", "waits") local _, soon = ask("trade", { op = "ask", to = 2 }) eq(soon, "wait", "not too often")
	eq(M.ask(anna, "trade", { op = "answer", to = 1, yes = false }), true, "no") M.step(0.4) eq(toast(), "Аня сейчас не хочет меняться", "refused") eq(M.ask(anna, "trade", { op = "answer", to = 1, yes = true }), false, "no question any more") M.step(8.2)
	M.click(tradeBody().Lobby.List.Row.Ask.Button) M.step(0.3) eq(M.ask(anna, "trade", { op = "answer", to = 1, yes = true }), true, "yes") M.step(0.4) eq(tradeBody().Deal.Visible, true, "the exchange") eq(text(win("Trade").Panel.Header.Title), "Обмен: Аня", "with whom")
	local a, b = Config.Pets[48].name, Config.Pets[80].name
	ownCell(a) M.click(ownCell(a)) M.step(0.4) ok(tradeBody().Deal.You.Places:FindFirstChild("Pet1") ~= nil, "in the offer") ok(told(anna, "trade")[3].theirs ~= "", "she sees it") shot("pc_new_trade_gift", "Обмен: пока ничего взамен")
	M.click(tradeBody().Deal.Ready.Button) M.step(0.3) eq(told(anna, "trade")[3].their, false, "not ready during the wait")
	eq(M.ask(anna, "trade", { op = "pet", pet = anna.Pets[b] }), true, "she gives") M.step(3.4) eq(M.ask(anna, "trade", { op = "pet", pet = M.player.Pets[a] }), false, "not somebody else's pet")
	shot("pc_new_trade_deal", "Обмен") M.click(tradeBody().Deal.Ready.Button) M.step(0.4) eq(told(anna, "trade")[3].their, true, "ready") eq(text(tradeBody().Deal.Status), "Готов только ты. Ждём ответа", "status")
	local number = told(anna, "trade")[3].number
	-- she changes the offer at the last moment: my "ready" is gone and the old number is refused
	M.ask(anna, "trade", { op = "pet", pet = anna.Pets[b] }) M.step(0.3) eq(told(anna, "trade")[3].their, false, "my ready is taken away") eq(M.ask(anna, "trade", { op = "ready", on = true, number = number }), false, "the old exchange") M.ask(anna, "trade", { op = "pet", pet = anna.Pets[b] }) M.step(3.3)
	number = told(anna, "trade")[3].number eq(M.ask(anna, "trade", { op = "ready", on = true, number = number }), true, "she is ready") M.step(0.3) M.click(tradeBody().Deal.Ready.Button) M.step(0.4) ok(string.find(text(tradeBody().Deal.Status), "Обмен через", 1, true), "countdown: " .. text(tradeBody().Deal.Status)) shot("pc_new_trade_soon", "Обмен через 3…") ok(M.player.Pets:FindFirstChild(a) ~= nil, "not yet")
	M.click(tradeBody().Deal.Ready.Button) M.step(3.5) ok(M.player.Pets:FindFirstChild(a) ~= nil, "stopped in time") M.ask(anna, "trade", { op = "ready", on = true, number = number }) M.click(tradeBody().Deal.Ready.Button) M.step(3.6)
	eq(M.player.Pets:FindFirstChild(a), nil, "given") ok(M.player.Pets:FindFirstChild(b) ~= nil, "received") ok(anna.Pets:FindFirstChild(a) ~= nil and anna.Pets:FindFirstChild(b) == nil, "both ways") eq(#M.player.Pets:GetChildren() + #anna.Pets:GetChildren(), 6, "nothing is doubled or lost") ok(Config.inAlbum(M.player:GetAttribute("Album"), b), "in the index")
	M.step(0.5) ok(table.find(M.shopSaved.pets, b) ~= nil and table.find(M.savedOf.p2.pets, a) ~= nil and table.find(M.savedOf.p2.pets, b) == nil, "both are saved at once") eq(win("Trade").Visible, false, "closed") eq(toast(), "Обмен состоялся!", "message")
	M.removePlayer(anna) M.leave() M.step(0.5)
end
function SCENARIO.new_trade_cheat()
	local anna = setup() local boris = other("Борис", 3) givePets(boris, { 3 })
	for _, what in ipairs({ 5, "x", {}, { op = 7 }, { op = "x" }, { op = "ask" }, { op = "ask", to = "2" }, { op = "ask", to = 1 }, { op = "ask", to = 99 }, { op = "answer", to = 2, yes = true }, { op = "pet", pet = M.player.Pets:GetChildren()[1] }, { op = "ready", on = true, number = 1 }, { op = "ask", to = 0 / 0 } }) do eq((ask("trade", what)), false, "refused " .. _) end
	eq(M.ask(anna, "trade", { op = "ask", to = 1 }), true, "she asks") M.step(0.3) eq(M.playerGui.GameWindows.TradeAsk.Visible, true, "the question") shot("pc_new_trade_ask", "Тебя зовут меняться") M.click(M.playerGui.GameWindows.TradeAsk.Yes.Button) M.step(0.5) eq(win("Trade").Visible, true, "begins")
	local _, busy = M.ask(boris, "trade", { op = "ask", to = 1 }) eq(busy, "tradeBusy", "busy")
	-- limit, selling, full pen
	givePets(M.player, { 2, 3, 4 }) M.step(0.3) local n = 0 for _, o in ipairs(M.player.Pets:GetChildren()) do local r, why = ask("trade", { op = "pet", pet = o }) n += r and 1 or 0 if not r then eq(why, "tradeLimit", "too many") end end eq(n, 6, "six at most") M.step(0.3) shot("pc_new_trade_six", "Обмен: шесть питомцев")
	M.player.Pets:FindFirstChild(Config.Pets[1].name):Destroy() M.step(0.3) local _, slots = string.gsub(told(anna, "trade")[3].theirs, "%d+", "") eq(slots, 5, "a sold pet leaves the offer")
	while #anna.Pets:GetChildren() < 18 do givePets(anna, { 5 }) end M.step(3.3) local _, full = M.ask(anna, "trade", { op = "ready", on = true, number = told(anna, "trade")[3].number }) eq(full, "tradeFull", "no place")
	-- one leaves
	M.removePlayer(anna) M.step(0.4) eq(win("Trade").Visible, false, "closed") eq(toast(), "Обмен отменён", "message") eq(#M.player.Pets:GetChildren(), 6, "all pets are here")
	-- the cross
	M.ask(boris, "trade", { op = "ask", to = 1 }) ask("trade", { op = "ask", to = 3 }) M.step(0.4) eq(win("Trade").Visible, true, "both asked each other") M.click(win("Trade").Panel.Header.Close.Button) M.step(0.5) ok(told(boris, "tradeEnd") ~= nil, "the cross ends it") eq(win("Trade").Visible, false, "closed 2")
	-- nobody may save: nobody may exchange
	M.step(9) M.ask(boris, "trade", { op = "ask", to = 1 }) M.step(0.3) M.step(23) eq(M.playerGui.GameWindows.TradeAsk.Visible, false, "the question goes away") eq((ask("trade", { op = "answer", to = 3, yes = true })), false, "too late")
	M.leave() M.step(0.5)
end
function SCENARIO.new_trade_policy()
	M.noTrade = true shopStart(1280, 720, false, 0, {}) other("Аня", 2) local _, why = ask("trade", { op = "ask", to = 2 }) eq(why, "tradeClosed", "not allowed in this country") M.leave() M.step(0.5)
end
function SCENARIO.new_trade_policyDown() M.policyDown = true shopStart(1280, 720, false, 0, {}) other("Аня", 2) local _, why = ask("trade", { op = "ask", to = 2 }) eq(why, "tradeClosed", "unknown: not allowed") M.leave() M.step(0.5) end
function SCENARIO.new_trade_noStore() M.shopDown = true shopStart(1280, 720, false, 0, {}) M.step(8) M.player:SetAttribute("TradeOpen", true) local anna = other("Аня", 2) M.step(8) anna:SetAttribute("TradeOpen", true) local _, why = ask("trade", { op = "ask", to = 2 }) eq(why, "tradeNoSave", "no progress, no exchange") end

local function toBoss(before) local now = serverNow() M.serverTime += Config.Boss.every - now % Config.Boss.every - before M.step(0.4) end
local function part() return workspace.CanyonPlay:FindFirstChild("Boss") end
function SCENARIO.new_boss()
	shopStart(1280, 720, false, 0, {}, -6) local clock = workspace.PlayModels.BossClock.Clock
	eq(part(), nil, "not yet") ok(string.find(text(clock.Time), ":", 1, true), "the clock " .. text(clock.Time)) eq(text(clock.Title), "БОСС ЧЕРЕЗ", "soon") takeRope()
	local anna = other("Аня", 2, -6, 8)
	toBoss(75) M.step(3) toBoss(58) M.step(0.6) eq(toast(), "Через минуту придёт босс! Беги к обрыву", "a minute before") toBoss(1) M.step(1.6) ok(part() ~= nil, "he comes") eq(part():GetAttribute("State"), "come", "first the message") M.step(0.4) eq(text(big("Shout").Title), "БОСС ИДЁТ!", "message") eq(mode(), "boss", "panel") eq(text(panel().Panel.Big.Button.Face.Label), "ГОТОВЬСЯ…", "wait") shot("pc_new_boss_come", "Босс идёт")
	M.click(bigButton()) M.step(0.2) eq(M.player:GetAttribute("BossPull"), nil, "too early") M.step(8.6) eq(part():GetAttribute("State"), "fight", "fight") local boss = Config.Pets[part():GetAttribute("Pet")] eq(boss.rarity, 4, "a legendary one") eq(models(boss.name) >= 1, true, "the giant") M.step(1.2)
	local model for _, m in ipairs(workspace.PlayModels:GetChildren()) do if m.Name == boss.name and (m:GetAttribute("Height") or 0) > 20 then model = m end end ok(model ~= nil, "big") local y = M.get(model.Root, "CFrame").Position.Y ok(math.abs(y - MapConfig.Worlds[1].floorY) < 12, "on the ground " .. y)
	local calm = 0 while part():GetAttribute("Jerk") and calm < 40 do M.step(0.1) calm += 1 end
	M.click(bigButton()) M.step(0.3) eq(M.player:GetAttribute("BossPull"), true, "on the rope") eq(M.wishes.boss, 1, "one click") ok(workspace.PlayModels:FindFirstChild("BossRope") ~= nil, "the rope is seen") eq(part():GetAttribute("Health") < 1, true, "pulls: " .. part():GetAttribute("Health")) shot("pc_new_boss_fight", "Босс: тянем")
	-- the server does not count faster clicks
	local h = part():GetAttribute("Health") for _ = 1, 60 do Shop.Play:FireServer("boss") end M.step(0.5) ok(h - part():GetAttribute("Health") < 0.02, "a clicker program does not help " .. h - part():GetAttribute("Health"))
	for _ = 1, 200 do if part():GetAttribute("Jerk") then break end M.step(0.1) end eq(part():GetAttribute("Jerk"), true, "a jerk") M.step(0.35) eq(text(panel().Panel.Big.Button.Face.Label), text(bigButton().Face.Label), "button") eq(text(panel().Panel.Note), "РЫВОК! НЕ ЖМИ!", "do not") shot("pc_new_boss_jerk", "Босс: рывок") h = part():GetAttribute("Health") Shop.Play:FireServer("boss") M.step(0.3) eq(part():GetAttribute("Health"), h, "a click in the jerk is nothing")
	-- both pull until the end; Anna does less
	local m = money() local pets = #M.player.Pets:GetChildren() local i = 0
	while part():GetAttribute("State") == "fight" and i < 1200 do i += 1 if not part():GetAttribute("Jerk") then Shop.Play:FireServer("boss") if i % 2 == 0 then M.wish(anna, "boss") end end M.step(0.1) end
	eq(part():GetAttribute("State"), "won", "won after " .. i / 10 .. " s") M.step(0.6) ok(money() - m >= Config.Boss.reward, "money " .. money() - m) ok(told(anna, "bossPrize") ~= nil and told(anna, "bossPrize")[3].place == 2, "Anna is second") eq(text(big("WorldDone").Title), "БОСС ПОВЕРЖЕН!", "banner") shot("pc_new_boss_won", "Босс повержен")
	M.step(9) eq(part(), nil, "gone") eq(mode(), "edge", "fishing again") eq(M.player:GetAttribute("BossPull"), nil, "clean") eq(workspace.PlayModels:FindFirstChild("BossRope"), nil, "no rope") M.step(3) ok(#wildParts() > 0, "wild pets") for _, x in ipairs(workspace.PlayModels:GetChildren()) do ok((x:GetAttribute("Height") or 0) < 20, "no giant any more") end
	eq(#M.player.Pets:GetChildren() <= pets + 1, true, "one pet at most")
	-- the next one: nobody pulls, he leaves
	toBoss(1) M.step(1.5) ok(part() ~= nil, "the next one") moveTo(0, -168) M.step(0.5) eq(mode(), "base", "far away") eq(text(panel().Panel.Title), "Босс в каньоне!", "come") shot("pc_new_boss_far", "Босс: ты далеко") m = money() Shop.Play:FireServer("boss") M.step(0.3) eq(M.player:GetAttribute("BossPull"), nil, "only at the edge") M.step(140) eq(part(), nil, "he has left") eq(money(), m, "nothing for nothing")
	M.leave() M.step(0.5)
end
function SCENARIO.new_boss_leave()          -- somebody leaves in the middle, another one pulls alone; the strong and the weak
	shopStart(1280, 720, false, 0, {}, -6) local anna = other("Аня", 2, -6, 8) M.player:SetAttribute("Strength", 1e6) toBoss(1) M.step(12.5) eq(part():GetAttribute("State"), "fight", "fight") for i = 1, 40 do M.wish(anna, "boss") Shop.Play:FireServer("boss") M.step(0.1) end M.removePlayer(anna) M.step(0.4) local i = 0
	while part():GetAttribute("State") == "fight" and i < 1200 do i += 1 if not part():GetAttribute("Jerk") then Shop.Play:FireServer("boss") end M.step(0.1) end eq(part():GetAttribute("State"), "won", "alone in " .. i / 10) M.leave() M.step(10) eq(part(), nil, "cleaned up")
end

function SCENARIO.new_sounds()
	shopStart(1280, 720, false, 0, {}, -6) for name in pairs(Config.Sounds) do ok(played(name) >= 1, "ready: " .. name) end
	local function count(name) local n = 0 for _, s in ipairs(game:GetService("SoundService"):GetChildren()) do if s.Name == "Fx" .. name and s.Playing then n += 1 end end return n end
	takeRope() M.player:SetAttribute("Strength", 500) throwTo() M.step(0.3) ok(count("Throw") + count("throw") > 0, "the rope whistles") M.leave() M.step(0.3)
end

local function newTour(name, w, h)
	local anna = setup(w, h, true) M.step(1) shot(name .. "_new_hud", "HUD") local b = openPets() for _, n in ipairs({ "Trade", "Decor", "Rebirth" }) do inside(win("Pets").Panel, b[n], name) end shot(name .. "_new_pets", "Мои питомцы")
	M.click(b.Rebirth.Button) M.step(0.4) M.player:SetAttribute("World", 16) M.step(0.3) shot(name .. "_new_rebirth", "Перерождение") inside(win("Rebirth").Panel, win("Rebirth").Panel.Body.Do, name) M.player:SetAttribute("World", 1)
	M.click(openPets().Decor.Button) M.step(0.4) shot(name .. "_new_decor", "Украшение загона")
	M.click(openPets().Trade.Button) M.step(0.4) shot(name .. "_new_trade_list", "Обмен: с кем") M.click(win("Trade").Panel.Header.Close.Button) M.step(0.4)
	M.ask(anna, "trade", { op = "ask", to = 1 }) M.step(0.3) shot(name .. "_new_trade_ask", "Тебя зовут меняться") M.click(M.playerGui.GameWindows.TradeAsk.Yes.Button) M.step(0.5) ask("trade", { op = "pet", pet = M.player.Pets:GetChildren()[4] }) M.ask(anna, "trade", { op = "pet", pet = anna.Pets:GetChildren()[1] }) M.step(0.4) shot(name .. "_new_trade", "Обмен")
	for _, n in ipairs({ "You", "They", "Status", "Mine", "Ready", "Stop" }) do inside(win("Trade").Panel, tradeBody().Deal[n], name) end ok(M.box(tradeBody().Deal.Mine).h > 55, name .. ": place for own pets " .. M.box(tradeBody().Deal.Mine).h) M.click(tradeBody().Deal.Stop.Button) M.step(0.5)
	M.player:SetAttribute("AwayMoney", 123456) M.player:SetAttribute("AwaySeconds", 30000)
	moveTo(0, -6) toBoss(1) M.step(2) shot(name .. "_new_boss_come", "Босс идёт") M.step(11.5) eq(mode(), "boss", name .. ": boss") M.click(bigButton()) M.step(0.3) eq(M.player:GetAttribute("BossPull"), true, name .. ": by finger") shot(name .. "_new_boss", "Босс") M.leave() M.step(0.5)
end
function SCENARIO.new_phone_small() newTour("phone_small", 640, 360) end
function SCENARIO.new_phone() newTour("phone", 844, 390) end
function SCENARIO.new_upright() newTour("phone_upright", 390, 844) end
function SCENARIO.new_tablet() newTour("tablet", 1024, 768) end

-- ---------------------------------------------------------------- shining pets, the season, coins, purchases, the world top, codes
local function att(name) return M.player:GetAttribute(name) end
local function seasonBody() return win("Season").Panel.Body end
local function openSeason() local b = M.touch and hud().Right.Season or hud().Side.Season if not win("Season").Visible then M.click(b.Button) M.step(0.4) end return seasonBody() end
local function level(n) return seasonBody().List["Level" .. n] end
local function toLevel(n) local sum = 0 for i = 1, n do sum += Config.Season.first + Config.Season.more * (i - 1) end Data.points(M.player, sum - (att("SeasonPoints") or 0)) M.step(0.3) end
local function slowAsk(...) M.step(1.6) return ask(...) end
local function shiny(p, i, k) Data.receivePet(p, Config.variant(Config.Pets[i], k)) end

function SCENARIO.plus_shiny()
	shopStart(1280, 720, false, 0, {}, -6)
	-- the list of kinds
	for _, pet in ipairs(Config.Pets) do for k, s in ipairs(Config.Shiny) do local v = Config.variant(pet, k) ok(v.kind == pet.name and v.index == pet.index and v.shiny == k and v.power == pet.power and v.income == pet.income * s.income, "variant " .. v.name) eq(Config.variant(v, 0), pet, "and back") end end
	for w = 1, 15 do for r = 2, 4 do ok(Config.prizePet(r, 1, w) ~= nil and Config.prizePet(r, 1, w).world == w, "prize pet " .. w .. "/" .. r) end end
	Data.receivePet(M.player, Config.Pets[1]) shiny(M.player, 1, 1) shiny(M.player, 1, 2) shiny(M.player, 1, 3) M.step(1.5)
	local base = Config.Pets[1]
	eq(#M.player.Pets:GetChildren(), 4, "four") eq(att("Album"), "|" .. base.name .. "|", "one kind") ok(Config.inAlbum(att("Shinies"), "★ " .. base.name) and Config.inAlbum(att("Shinies"), "★★ " .. base.name) and Config.inAlbum(att("Shinies"), "❄ " .. base.name) and not Config.inAlbum(att("Shinies"), base.name), "the list of shining ones " .. att("Shinies"))
	-- the best one runs beside the player: the rainbow one
	local follow for _, o in ipairs(M.player.Pets:GetChildren()) do if o:GetAttribute("Slot") == att("Follow") then follow = o.Name end end eq(follow, "★★ " .. base.name, "follows")
	local body = openPets() shot("pc_plus_pets", "Блестящие питомцы в загоне") local first for _, c in ipairs(body.Grid:GetChildren()) do if c.Name == "Pet" and c.LayoutOrder == 1 then first = c end end eq(text(first.Face.ItemName), "★★ " .. base.name, "the best is first") M.click(win("Pets").Panel.Header.Close.Button) M.step(0.4)
	M.click(hud().Side.Index.Button) M.step(0.4) local card = win("Index").Panel.Body.Grid.Pet1.Face eq(card.Shiny1.Visible and card.Shiny2.Visible and card.Shiny3.Visible, true, "marks") eq(win("Index").Panel.Body.Grid.Pet2.Face.Shiny1.Visible, false, "not for others") shot("pc_plus_index", "Значки блестящих") M.click(win("Index").Panel.Header.Close.Button) M.step(0.4)
	-- the income is that of the variant
	local gives = base.gives local before = Data.stat(M.player, gives) M.step(3) local got = Data.stat(M.player, gives) - before ok(got >= base.income * 29 * 2 - 0.01, "income of " .. got)
	-- caught in the canyon: a golden one of the wanted kind counts for the quest
	local coins, points, quest = att("Coins"), att("SeasonPoints"), att("Quest") or 0
	Config.Shiny[1].chance = 1 M.step(75) local golden = 0 for _, part in ipairs(wildParts()) do golden += part:GetAttribute("Shiny") == 1 and 1 or 0 end ok(golden > 5, "golden ones in the canyon " .. golden) Config.Shiny[1].chance = 0.02
	local drawn = 0 for _, m in ipairs(workspace.PlayModels:GetChildren()) do drawn += m:FindFirstChild("Sparkle") and 1 or 0 end ok(drawn >= 1, "sparkles " .. drawn)
	Data.caught(M.player, Config.variant(base, 1)) M.step(0.2) eq(att("Coins") - coins, Config.Coins.shiny, "coins for a shining one") eq(att("SeasonPoints") - points, 30, "three times more points")
	Data.caught(M.player, Config.variant(Config.petsOfWorld[1][8], 2)) M.step(0.2) eq(att("SeasonPoints") - points, 30 + Config.catchPoints(Config.variant(Config.petsOfWorld[1][8], 2)), "rainbow")
	for i, pet in ipairs({ Config.variant(base, 1), Config.variant(Config.Pets[8], 2), Config.variant(Config.Pets[5], 3) }) do
		Shop.Play:FireClient(M.player, "caught", pet.index, pet.shiny) M.step(0.9) eq(text(big("Caught").Title), Config.Text.shinyCaught[i], "title " .. i) eq(text(big("Caught").PetName), pet.name, "name") shot("pc_plus_caught" .. i, "Пойман блестящий питомец") M.step(3.4)
	end
	Shop.Play:FireClient(M.player, "shiny", "Аня", 8, 2) M.step(0.4) eq(toast(), "Аня ловит питомца: ★★ " .. Config.Pets[8].name .. "!", "news")
	-- sold for its own price, saved
	go("SellPets") local m, object = money(), M.player.Pets:FindFirstChild("★ " .. base.name) local done, price = ask("sellPet", object) eq(done, true, "sold") eq(price, base.price * 5, "price")
	M.leave() M.step(1) ok(Config.has(table.concat(M.shopSaved.pets, "|"), "★★ " .. base.name), "saved") M.join() M.step(1) eq(#M.player.Pets:GetChildren(), 3, "they are back") ok(Config.inAlbum(att("Shinies"), "❄ " .. base.name), "and the list")
	Config.Shiny[1].chance, Config.Shiny[2].chance = 0.02, 0.003
end
-- one is caught with a rope: the server gives the shining one
function SCENARIO.plus_catch()
	TWEAK = function() Config.Shiny[1].chance, Config.Shiny[2].chance = 0, 1 end
	shopStart(1280, 720, false, 0, {}, -6) TWEAK = nil M.player:SetAttribute("Strength", 1e7) local anna = other("Аня", 2) takeRope()
	local tries = 0 while #M.player.Pets:GetChildren() == 0 and tries < 12 do
		tries += 1 local l, i = untilHooked(1), 0
		while l and l.Parent and l:GetAttribute("State") == "reel" and i < 900 do i += 1 if (l:GetAttribute("Tension") or 0) < ((l:GetAttribute("Low") or 0) + (l:GetAttribute("High") or 1)) / 2 then Shop.Play:FireServer("tap") end M.step(0.05) end M.step(0.6)
	end
	local pet = M.player.Pets:GetChildren()[1] ok(pet ~= nil, "caught after " .. tries) if pet then eq(string.sub(pet.Name, 1, #"★★ "), "★★ ", "a rainbow one: " .. pet.Name) ok(told(anna, "shiny") ~= nil and told(anna, "shiny")[5] == 2, "others hear about it") end
end

function SCENARIO.plus_season()
	shopStart(1280, 720, false, 0, {})
	eq(att("SeasonPoints"), 0, "no points") eq(hud().Side.Season.Alert.Visible, false, "nothing waits")
	local b = openSeason() eq(text(b.Banner.Level), "Уровень 0 из 20", "level") eq(text(b.Banner.Points), "0 / 100 очков", "points") shot("pc_plus_season", "Сезон в начале") eq(text(b.Pass.Button.Face.What), "Золотой пропуск", "the pass")
	M.click(level(1).Free) eq(toast(), "Нужен уровень 1", "too early") local _, why = ask("season", { level = 1 }) eq(why, "wait", "the server too")
	M.click(level(1).Gold) M.step(0.3) eq(toast(), "Покупки за Робуксы скоро откроются!", "no number of the pass yet") eq(att("SeasonGold"), nil, "nothing is given") eq(#M.prompts, 0, "nothing opens")
	-- points for a pet; a new level is told
	Data.caught(M.player, Config.Pets[1]) M.step(0.2) eq(att("SeasonPoints"), 10, "an usual pet") eq(text(b.Banner.Points), "10 / 100 очков", "shown at once") toLevel(1) M.step(0.4) eq(toast(), "Сезон: уровень 1! Забери награду", "level up") eq(hud().Side.Season.Alert.Visible, true, "the mark")
	eq(text(level(1).Free.Face.State), "Забрать!", "ready") local m = money() M.click(level(1).Free) M.step(0.3) eq(money() - m, 300, "the prize") eq(att("SeasonFree"), "1", "written down") eq(hud().Side.Season.Alert.Visible, false, "no mark")
	M.click(level(1).Free) eq(toast(), "Эта награда уже у тебя", "once") _, why = ask("season", { level = 1 }) eq(why, "seasonTaken", "the server too") eq(money() - m, 300, "nothing more") _, why = ask("season", { level = 1, gold = true }) eq(why, "seasonNeedGold", "gold needs the pass")
	for _, bad in ipairs({ 7, "x", { level = 0 }, { level = 21 }, { level = 1.5 }, { level = "1" }, {}, { all = 1 }, { level = 0 / 0 } }) do local done = ask("season", bad) eq(done, false, "a bad wish") end eq(ask("season"), false, "nothing")
	-- everything at once; a pet that has no place stays
	toLevel(10) shot("pc_plus_season_ready", "Награды ждут") local coins, spins = att("Coins"), att("Spins") givePets(M.player, { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }) M.step(0.2)
	M.click(b.All.Button) M.step(0.4) eq(toast(), "Получено наград: 8", "all but the pet") eq(att("SeasonFree"), "1|2|3|4|5|6|7|8|9", "nine") eq(att("Coins") - coins, 25, "coins") eq(att("Spins") - spins, 1, "a spin") ok(att("BoostMoney") > serverNow() + 800, "a bonus") eq(hud().Side.Season.Alert.Visible, true, "the pet still waits")
	_, why = ask("season", { level = 10 }) eq(why, "penFull", "no place") _, why = ask("season", { all = true }) eq(why, "penFull", "and all") M.player.Pets:GetChildren()[1]:Destroy() M.step(0.2) eq(ask("season", { level = 10 }), true, "now") ok(M.player.Pets:FindFirstChild(Config.prizePet(2, 1, 1).name) ~= nil, "a golden pet") M.click(b.All.Button) M.step(0.3) eq(toast(), "Пока забирать нечего", "empty")
	-- the golden pass
	for _, o in ipairs(M.player.Pets:GetChildren()) do o:Destroy() end M.player:SetAttribute("SeasonGold", true) M.step(0.4) eq(text(b.Pass.Button.Face.What), "Золотой пропуск: Есть", "owner") eq(hud().Side.Season.Alert.Visible, true, "golden prizes wait") b.List.CanvasPosition = Vector2.new(0, 230) M.step(0.2) shot("pc_plus_season_gold", "Золотой пропуск") coins, spins = att("Coins"), att("Spins")
	M.click(b.All.Button) M.step(0.4) eq(toast(), "Получено наград: 10", "ten") eq(att("SeasonPaid"), "1|2|3|4|5|6|7|8|9|10", "written down") eq(att("Coins"), coins, "no coins for Robux") eq(att("Spins"), spins, "and no spins") ok(M.player.Pets:FindFirstChild(Config.prizePet(3, 3, 1).name) ~= nil, "a snow pet")
	for i, l in ipairs(Config.Season.levels) do ok(l.gold.kind ~= "coins" and l.gold.kind ~= "spins" and l.gold.kind ~= "rush" and Config.realPrize(l.gold, M.player) and Config.realPrize(l.free, M.player), "level " .. i) end
	toLevel(20) eq(text(b.Banner.Points), "Все уровни открыты!", "the end") Data.points(M.player, 5000) M.step(0.2) eq(Config.seasonLevel(att("SeasonPoints")), 20, "not more") M.step(0.3)
	-- saved; a new season starts from 0 but the coins stay
	local all = att("SeasonPoints") M.leave() M.step(1) eq(M.shopSaved.season.points, all, "saved") eq(#M.shopSaved.seasonPaid, 10, "and the prizes") M.join() M.step(1) eq(att("SeasonPoints"), all, "back") eq(att("SeasonPaid"), "1|2|3|4|5|6|7|8|9|10", "back") eq(att("SeasonGold"), nil, "a tried pass is not saved") M.leave() M.step(1)
	Config.Season.number = 2 M.join() M.step(1) eq(att("SeasonPoints"), 0, "a new season") eq(att("SeasonFree"), "", "nothing is taken") eq(att("Coins"), coins, "coins stay") Config.Season.number = 1
end
-- the season with an end
function SCENARIO.plus_season_end()
	TWEAK = function() local t = os.date("!*t", serverNow() + 90000) Config.Season.ends = { year = t.year, month = t.month, day = t.day, hour = t.hour, min = t.min } end
	shopStart(1280, 720, false, 0, {}) TWEAK = nil openSeason() ok(string.find(text(seasonBody().Hint), "До конца: ", 1, true), text(seasonBody().Hint)) toLevel(2) M.serverTime += 100000 M.click(win("Season").Panel.Header.Close.Button) M.step(0.5) openSeason() eq(text(seasonBody().Hint), "Сезон закончился. Забери награды!", "over")
	local p = att("SeasonPoints") Data.caught(M.player, Config.Pets[1]) M.step(0.2) eq(att("SeasonPoints"), p, "no more points") eq(ask("season", { level = 2 }), true, "prizes can be taken") Config.Season.ends = nil
end

function SCENARIO.plus_coins()
	shopStart(1280, 720, false, 0, {})
	eq(att("Coins"), 0, "none") M.click(openSeason().Coins.Button) M.step(0.4) eq(win("Season").Visible, false, "instead of the season") local b = win("Coins").Panel.Body eq(text(b.Banner.Balance), "Монет: 0", "balance") M.click(b.Grid.Offer1.Face.Buy.Button) M.step(0.3) eq(toast(), "Не хватает монет", "too poor") eq(att("BoostMoney") or 0, 0, "nothing")
	Data.add(M.player, "Coins", 1000) M.step(0.2) shot("pc_plus_coins", "Лавка монет") M.click(b.Grid.Offer1.Face.Buy.Button) M.step(0.3) eq(att("Coins"), 980, "paid") ok(att("BoostMoney") > serverNow() + 880, "x2") eq(toast(), "Получено: x2 доход на 15 мин", "message")
	M.click(b.Grid.Offer3.Face.Buy.Button) M.step(0.3) eq(att("Spins"), 1, "a spin") local pet = Config.prizePet(2, 1, 1) eq(text(b.Grid.Offer5.Face.What), pet.name, "which pet is shown") M.click(b.Grid.Offer5.Face.Buy.Button) M.step(0.3) ok(M.player.Pets:FindFirstChild(pet.name) ~= nil, "exactly this one comes") eq(att("Coins"), 740, "paid")
	local anna = other("Аня", 2) M.click(b.Grid.Offer4.Face.Buy.Button) M.step(0.5) ok(string.find(toast(), "золотой час", 1, true), toast()) ok(told(anna, "rush") ~= nil, "for everybody") local till = workspace.CanyonPlay:GetAttribute("RushUntil") ok(till > serverNow() + 590, "ten minutes") local rush = workspace.PlayModels.BossClock.Rush M.step(0.4) eq(rush.Enabled, true, "the clock") ok(string.find(text(rush.Time), "ЗОЛОТОЙ ЧАС", 1, true), text(rush.Time))
	local golden = {} for _, part in ipairs(wildParts()) do if part:GetAttribute("Shiny") == 1 then golden[part:GetAttribute("Pet")] = true end end local n = 0 for _ in pairs(golden) do n += 1 end ok(n >= 8, "golden ones at once: " .. n) M.click(b.Grid.Offer4.Face.Buy.Button) M.step(0.4) ok(workspace.CanyonPlay:GetAttribute("RushUntil") > till + 590, "a second one is added")
	givePets(M.player, { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }) M.step(0.2) local c = att("Coins") M.click(b.Grid.Offer6.Face.Buy.Button) M.step(0.3) eq(att("Coins"), c, "a full pen costs nothing") eq(toast(), Config.Text.penFull, "why")
	for _, bad in ipairs({ 0, 7, 1.5, "1", {}, -1, 0 / 0 }) do eq(ask("coins", bad), false, "a bad wish") end eq(att("Coins"), c, "nothing is taken")
	-- coins of the worlds; they stay after a rebirth and are saved
	M.player:SetAttribute("World", 16) M.step(0.2) eq(ask("rebirth"), true, "born again") eq(att("Coins"), c, "coins stay") M.leave() M.step(1) eq(M.shopSaved.coins, c, "saved") M.join() M.step(1) eq(att("Coins"), c, "back")
end

function SCENARIO.plus_buy()
	-- published, no numbers: nothing is given even to somebody who asks the server
	shopStart(1280, 720, false, 0, {}) for i in ipairs(Config.Robux) do local done, why = ask("try", { list = "Robux", index = i }) eq(done, false, "no " .. i) eq(why, "robuxSoon", "soon") end eq(ask("try", { list = "Season" }), false, "nor the pass") eq(money(), 0, "no money") eq(att("PassMoney"), nil, "no pass") for _, bad in ipairs({ 5, "Robux", {}, { list = "Goods", index = "rope" }, { list = "Robux", index = "1" }, { list = "Text", index = 1 } }) do local done, why = ask("try", bad) eq(done, false, "bad") eq(why, "gone", "bad") end
end
function SCENARIO.plus_buy_studio()
	M.studio = true shopStart(1280, 720, false, 0, {}) M.click(hud().Side.Robux.Button) M.step(0.4) local g = win("Robux").Panel.Body.Grid
	M.click(g.Offer1.Face.Buy.Button) M.step(0.4) eq(toast(), "Проверка в Studio: получено бесплатно", "a try") eq(att("PassMoney"), true, "the pass") eq(text(g.Offer1.Face.Buy.Button.Face.Label), "Есть", "owned") M.step(1) eq(text(hud().Boost.Off.State), "ВКЛ", "the plate") shot("pc_plus_robux", "Магазин: проверка в Studio")
	eq(Config.boost(M.player, "Money", serverNow()), 2, "twice the money") eq(Config.boost(M.player, "Strength", serverNow()), 1, "not the strength")
	M.click(g.Offer2.Face.Buy.Button) M.step(0.3) eq(att("PassLuck"), true, "luck") M.click(g.Offer3.Face.Buy.Button) M.step(1) eq(att("Paid"), Config.Robux[3].name, "a rope") eq(att("Rope"), Config.Robux[3].name, "in the hands") eq(owned(Config.Robux[3].name), 1, "one") M.click(g.Offer3.Face.Buy.Button) M.step(0.3) eq(toast(), "Есть", "not twice")
	local m = money() M.click(g.Offer6.Face.Buy.Button) M.step(0.3) eq(money() - m, 5000, "money") eq(#M.prompts, 0, "nothing opens")
	M.player:SetAttribute("World", 16) M.step(0.2) eq(ask("rebirth"), true, "born again") M.step(0.4) eq(att("Rope"), Config.Robux[3].name, "a paid rope stays") eq(owned(Config.Robux[3].name), 1, "still one") eq(money(), 250, "money does not")
	M.leave() M.step(1) eq(M.shopSaved.paid[1], Config.Robux[3].name, "saved") M.join() M.step(1) eq(att("Paid"), Config.Robux[3].name, "back") eq(att("PassMoney"), nil, "a tried pass is not") ok(Config.has(att("Gear"), Config.Robux[3].name), "among the things")
end
function SCENARIO.plus_buy_real()
	M.passIds = { [501] = 199, [502] = 249, [503] = 299 } M.studio = true
	TWEAK = function() Config.Robux[1].gamepass, Config.Robux[2].gamepass, Config.SeasonPass.gamepass = 501, 502, 503 Config.Robux[4].product, Config.Robux[7].product = 111, 112 end
	M.passes["1/501"] = true M.passFails = 1 shopStart(1280, 720, false, 0, {}) TWEAK = nil M.step(4) eq(att("PassMoney"), true, "asked again after an error") eq(att("PassLuck"), nil, "not bought") local tries = M.passAsked
	local g = win("Robux").Panel.Body.Grid M.click(hud().Side.Robux.Button) M.step(0.4) eq(text(g.Offer1.Face.Buy.Button.Face.Label), "Есть", "owned") M.click(g.Offer2.Face.Buy.Button) M.step(0.2) eq(M.prompts[1], 502, "the window of Roblox for a pass") M.click(g.Offer4.Face.Buy.Button) M.step(0.2) eq(M.prompts[2], 111, "for a product") eq(text(g.Offer4.Face.Buy.Button.Face.Label), "25", "the real price") eq(att("PassLuck"), nil, "nothing before it is paid") eq(ask("try", { list = "Robux", index = 2 }), false, "a real one cannot be tried, not even in Studio")
	M.market.PromptGamePassPurchaseFinished:Fire(M.player, 502, false) M.step(0.2) eq(att("PassLuck"), nil, "he said no") M.market.PromptGamePassPurchaseFinished:Fire(M.player, 502, true) M.step(0.3) eq(att("PassLuck"), true, "bought") eq(toast(), "Спасибо за покупку!", "thanks") M.market.PromptGamePassPurchaseFinished:Fire(M.player, 503, true) M.step(0.2) eq(att("SeasonGold"), true, "the season")
	local decide = function(id, product) local r = nil task.spawn(function() r = M.data[M.market].invoke({ PlayerId = 1, ProductId = product, PurchaseId = id }) end) M.step(0.6) return r and r.Name end
	eq(decide("r1", 111), "PurchaseGranted", "a rope") eq(decide("r1", 111), "PurchaseGranted", "again") eq(M.shopSaved.paid[1], Config.Robux[4].name, "saved at once") eq(money(), 0, "given once") eq(decide("r2", 111), "PurchaseGranted", "bought a second time") eq(money(), Config.find(Config.Robux[4].name).price, "its price in money") local m = money() eq(decide("m1", 112), "PurchaseGranted", "money") eq(money() - m, 50000, "money") eq(decide("m1", 112), "PurchaseGranted", "again") eq(money() - m, 50000, "once")
	-- luck: the throw is twice as good
	M.click(win("Robux").Panel.Header.Close.Button) M.step(0.4) moveTo(0, -6) takeRope() throwTo() M.step(0.3) local line = workspace.CanyonPlay.Lines:FindFirstChild("Line") ok(line and line:GetAttribute("Luck") >= 2, "luck " .. tostring(line and line:GetAttribute("Luck")))
end
function SCENARIO.plus_buy_policy() M.policy = true shopStart(1280, 720, false, 0, {}) M.step(0.5) M.click(hud().Side.Robux.Button) M.step(0.4) M.click(win("Robux").Panel.Body.Grid.Offer2.Face.Buy.Button) M.step(0.3) eq(toast(), "В твоей стране эта покупка закрыта", "luck is closed") M.click(win("Robux").Panel.Body.Grid.Offer1.Face.Buy.Button) M.step(0.3) eq(toast(), "Покупки за Робуксы скоро откроются!", "others are not") end

function SCENARIO.plus_top()
	M.accounts = { [70] = "Старый_Чемпион", [71] = "Второй" } M.top.Top_Money_1 = { ["70"] = 5e6, ["71"] = 900, ["72"] = 40 }
	local _, boards = shopStart(1280, 720, false, 1000, {}) M.step(5) local function board(name) return text(boards[name].Rows.List.Label) end
	eq(string.split(board("Money"), "\n")[2], "1.  Старый_Чемпион  5M", "the champion is not here") eq(string.split(board("Money"), "\n")[3], "2.  Игрок  1 000", "this player among them") eq(string.split(board("Money"), "\n")[4], "3.  Второй  900", "the next") eq(string.split(board("Money"), "\n")[5], "4.  Игрок  40", "a name that Roblox does not tell") eq(#string.split(board("Money"), "\n"), 9, "eight rows and a title")
	M.step(125) eq(M.top.Top_Money_1["1"], 1000, "written") local n = M.topWrites M.step(125) eq(M.topWrites, n, "not again without a change") M.player:SetAttribute("Money", 20) M.step(125) eq(M.top.Top_Money_1["1"], 1000, "a record does not become smaller") eq(string.split(board("Money"), "\n")[3], "2.  Игрок  1 000", "nor on the board")
	M.player:SetAttribute("Money", 7e6 + 0.5) M.step(4) eq(string.split(board("Money"), "\n")[2], "1.  Игрок  7M", "a new record is seen at once") M.leave() M.step(1) eq(M.top.Top_Money_1["1"], 7e6, "written when he goes") eq(M.shopSaved.best.Money, 7e6, "and in his progress") M.step(65) eq(string.split(board("Money"), "\n")[2], "1.  Игрок  7M", "he stays on the board") local asked = M.namesAsked M.step(200) ok(M.namesAsked - asked <= 8, "names are asked once: " .. M.namesAsked - asked)
	M.join() M.step(4) M.player:SetAttribute("Money", 1e30) M.step(125) ok(M.top.Top_Money_1["1"] <= 9e18, "the biggest number")
end
function SCENARIO.plus_top_down() M.topDown = true local _, boards = shopStart(1280, 720, false, 1000, {}) M.step(130) eq(string.split(text(boards.Money.Rows.List.Label), "\n")[2], "1.  Игрок  1 000", "the players of this server") M.topDown = false M.step(130) eq(M.top.Top_Money_1["1"], 1000, "written later") end
function SCENARIO.plus_top_never() M.topDown = "always" local _, boards = shopStart(1280, 720, false, 1000, {}) M.step(130) eq(string.split(text(boards.Money.Rows.List.Label), "\n")[2], "1.  Игрок  1 000", "the players of this server") M.leave() M.step(1) end

function SCENARIO.plus_codes()
	shopStart(1280, 720, false, 0, {}) M.click(openSeason().Code.Button) M.step(0.4) local b = win("Code").Panel.Body local field = b.Field.Input shot("pc_plus_code", "Промокод")
	M.click(b.Take.Button) M.step(0.2) eq(toast(), "Введи код и нажми «Получить»", "empty") M.rawSet(field, "Text", " каньон ") M.click(b.Take.Button) M.step(0.3) eq(money(), 1000, "money") eq(att("Coins"), 20, "coins") eq(toast(), "Код принят! $1 000, +20 монет", "message") eq(text(field), "", "the field is empty") M.step(2.5)
	local _, why = slowAsk("code", "КАНЬОН") eq(why, "codeUsed", "once") _, why = ask("code", "НОВЫЙГОД") eq(why, "wait", "not too fast") _, why = slowAsk("code", "нет такого") eq(why, "codeWrong", "wrong") for _, bad in ipairs({ 5, {}, "", string.rep("Я", 500), "\255\254", "clean" }) do local done, w = slowAsk("code", bad) eq(done, false, "bad") eq(w, "codeWrong", "bad") end
	M.step(1.6) M.rawSet(field, "Text", "Новый Год") field.FocusLost:Fire(true) M.step(0.4) eq(att("Spins"), 1, "with Enter, small letters and a space") eq(money(), 1000, "no more money") M.leave() M.step(1) eq(#M.shopSaved.codes, 2, "saved") M.join() M.step(1) _, why = slowAsk("code", "каньон") eq(why, "codeUsed", "still used")
	local codes = require(game:GetService("ServerScriptService").Codes) eq(codes("БОСС"), "БОСС", "capital") eq(codes("босс"), "БОСС", "small")
	ok(not Shop:FindFirstChild("Codes"), "clients cannot see the codes")
end

local function plusTour(name, w, h)
	shopStart(w, h, true, 5000, {}, -100) M.step(1) shot(name .. "_plus_hud", "Кнопка сезона") for _, a in ipairs({ "Season", "Robux", "Wheel", "Daily", "Pets" }) do for _, c in ipairs({ "Season", "Robux", "Wheel", "Daily", "Pets" }) do if a < c then local x, y = M.box(hud().Right[a]), M.box(hud().Right[c]) ok(x.x + x.w <= y.x + 0.5 or y.x + y.w <= x.x + 0.5 or x.y + x.h <= y.y + 0.5 or y.y + y.h <= x.y + 0.5, name .. ": " .. a .. " and " .. c) end end end
	toLevel(6) givePets(M.player, { 1 }) M.step(3) local b = openSeason() shot(name .. "_plus_season", "Сезон") for _, n in ipairs({ "Banner", "Free", "Pass", "List", "All", "Coins", "Code" }) do inside(win("Season").Panel, b[n], name) end ok(M.box(b.List).h >= 70, name .. ": place for levels " .. M.box(b.List).h) M.click(b.All.Button) M.step(0.4) ok(string.find(toast(), "Получено наград", 1, true), toast()) M.step(3)
	M.click(b.Coins.Button) M.step(0.4) Data.add(M.player, "Coins", 300) M.step(0.2) shot(name .. "_plus_coins", "Лавка монет") inside(win("Coins").Panel, win("Coins").Panel.Body.Grid, name) M.click(win("Coins").Panel.Header.Close.Button) M.step(0.4)
	M.click(openSeason().Code.Button) M.step(0.4) shot(name .. "_plus_code", "Промокод") inside(win("Code").Panel, win("Code").Panel.Body.Take, name)
	Shop.Play:FireClient(M.player, "caught", 8, 1) M.click(win("Code").Panel.Header.Close.Button) M.step(0.8) shot(name .. "_plus_caught", "Золотой питомец")
end
function SCENARIO.plus_phone_small() plusTour("phone_small", 640, 360) end
function SCENARIO.plus_phone() plusTour("phone", 844, 390) end
function SCENARIO.plus_upright() plusTour("phone_upright", 390, 844) end
function SCENARIO.plus_tablet() plusTour("tablet", 1024, 768) end

M.deferred = DEFERRED
SCENARIO[NAME]()
M.step(0.5)
for _, l in ipairs(M.log) do
	failed += 1
	print("LOG " .. l)
end
print(string.format("%s%s: %d checks, %d failed", NAME, DEFERRED and " (deferred signals)" or "", checks, failed))
