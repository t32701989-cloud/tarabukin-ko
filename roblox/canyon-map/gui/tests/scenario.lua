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
-- the three real weapons on a computer: icons are made from the models
function SCENARIO.weapons()
	start(1280, 720, false, 20, { ITEMS[1], ITEMS[2], ITEMS[3] })
	local hot = hud().Hotbar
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
		eq(body.Grid["Item" .. i].Button.Face.InHands.Visible, true, "mark of the item in the hands")
	end
	eq(body.Grid.Item1, before, "cards are not rebuilt when the weapon changes")
	-- the parts of a Tool may come later than the Tool
	M.lateParts = 0.3
	M.spawnCharacter(20, {})
	M.step(0.2)
	task.spawn(M.tool, "Арбалет")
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
local GOODS = { "Лук", "Арбалет", "Снежкомёт", "Дробовик", "Огнемёт" }
local GUN = { "Рогатка", nil, "Стартовое оружие." }
local PLACES = {
	WeaponShop = Vector3.new(64, 4, -58), RopeShop = Vector3.new(102, 4, -68), BaitShop = Vector3.new(139, 4, -84),
	SellWeapons = Vector3.new(-64, 4, -58), SellPets = Vector3.new(-108, 4, -68),
}
local Shop, Config, Data
local function shopStart(w, h, touch, money, tools, z)
	Shop = M.create("Folder", "Shop", ReplicatedStorage)
	for _, name in ipairs({ "Config", "PetData", "PetParts1", "PetParts2", "PetParts3", "PetModel", "PlayHud", "ShopWindow", "IndexWindow", "PetsWindow", "SideButtons", "ZoneView", "Fx", "Show", "PetMoves", "PullUp", "Tug", "Aim", "DailyWindow", "RobuxWindow" }) do module(Shop, name, SOURCES["shop/" .. name]) end
	Config = require(Shop.Config)
	if TWEAK then TWEAK() end
	local items = M.create("Folder", "Items", Shop)
	for _, kind in ipairs({ "weapon", "rope", "bait" }) do for _, item in ipairs(Config.Goods[kind]) do M.itemTool(item.name, items) end end
	for _, item in ipairs(Config.Gifts) do M.itemTool(item.name, items) end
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
		local spot = part("Spot", M.create("Model", "Bar" .. i, gym), 5 + i * 15, 5.4, -102)
		M.create("ProximityPrompt", "Train", spot)
		M.create("TextLabel", "Hint", M.create("BillboardGui", "Title", spot))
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
	SOURCE_OF[M.create("ModuleScript", "PlayerData", ServerScriptService)] = SOURCES["shop/PlayerData"]
	task.spawn(SOURCES["shop/ShopServer"], nil)
	task.spawn(SOURCES["shop/GameServer"], nil)
	local camera = M.create("Camera", "Camera", workspace)
	M.rawSet(workspace, "CurrentCamera", camera)
	M.rawSet(camera, "FieldOfView", 70)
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
	go("WeaponShop")
	eq(win("Shop").Visible, true, "opens inside the circle")
	eq(text(win("Shop").Panel.Header.Title), "Магазин оружия", "title")
	eq(#shopCards(), 8, "eight weapons")
	eq(text(shopCards()[4].Face.ItemName), "Дробовик", "the shotgun")
	eq(cardText(1), "Купить", "enough for the first") eq(cardText(2), "Не хватает", "not enough for the second")
	eq(text(win("Shop").Panel.Header.Balance), "$250", "balance")
	M.click(shopCards()[2].Face.Act.Button) M.step(0.4)
	eq(money(), 250, "nothing is taken") eq(owned(GOODS[2]), 0, "nothing is given")
	M.click(shopCards()[1].Face.Act.Button) M.step(0.4)
	eq(money(), 150, "price is taken") eq(owned(GOODS[1]), 1, "bow is given") eq(cardText(1), "Куплено", "button of a bought bow")
	eq(stat("Money"), "$150", "money on the screen")
	M.click(shopCards()[1].Face.Act.Button) M.step(0.4)
	eq(money(), 150, "not sold twice") eq(owned(GOODS[1]), 1, "still one")
	M.player:SetAttribute("Money", 270300) M.step(0.5)
	eq(cardText(5), "Купить", "buttons follow the money")
	M.click(shopCards()[5].Face.Act.Button) M.step(0.4)
	shot("pc_shop_buy", "Магазин оружия")
	M.step(3)
	ok(string.find(text(boards.Money.Rows.List.Label), "1.  Игрок  10.3K", 1, true), "leader board: " .. text(boards.Money.Rows.List.Label))
	-- double click: one purchase
	M.player:SetAttribute("Money", 9500)
	local b = shopCards()[3].Face.Act.Button
	M.click(b) M.click(b) M.step(0.6)
	eq(money(), 500, "double click pays once")
	-- closing, the prompt opens again, walking away closes
	M.click(win("Shop").Panel.Header.Close.Button) M.step(0.4)
	eq(win("Shop").Visible, false, "close button")
	M.step(1) eq(win("Shop").Visible, false, "stays closed while standing here")
	shops.WeaponShop.Zone.Open.Triggered:Fire(M.player) M.step(0.4)
	eq(win("Shop").Visible, true, "prompt opens")
	go("none") eq(win("Shop").Visible, false, "closes on the way out")
	-- another window is not touched by walking away
	M.key("B") go("none", 20) eq(win("Inventory").Visible, true, "backpack stays") M.key("B") M.step(0.4)

	-- selling, also from the hands
	M.player.Character.Humanoid:EquipTool(M.player.Backpack[GOODS[5]]) M.step(0.2)
	go("SellWeapons")
	eq(text(win("Shop").Panel.Header.Title), "Продать оружие", "title 2")
	eq(#shopCards(), 3, "only bought weapons, no starter weapons")
	eq(text(shopCards()[3].Face.Price), "+$130K", "half of the price")
	shot("pc_shop_sell", "Продажа оружия")
	M.click(shopCards()[3].Face.Act.Button) M.step(0.4)
	eq(money(), 130500, "money for the weapon") eq(owned(GOODS[5]), 0, "it is gone") eq(#shopCards(), 2, "card is gone")

	-- respawn: bought weapons and the rope come back, sold ones do not
	M.spawnCharacter(-168, { GUN }) M.step(0.5)
	eq(owned(GOODS[1]), 1, "comes back") eq(owned(GOODS[3]), 1, "comes back 2") eq(owned(GOODS[5]), 0, "sold does not") eq(owned("Бечёвка"), 1, "rope comes back")
	eq(owned("Рогатка"), 1, "starter weapon is not doubled")
	M.leave() M.step(1)
	eq(M.shopWrites, 1, "saved on leaving") eq(M.shopSaved.money, 130500, "saved money") eq(table.concat(M.shopSaved.knives, ","), GOODS[1] .. "," .. GOODS[3], "saved weapons")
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
	go("SellWeapons") eq(#shopCards(), 0, "ropes and baits are not sold") eq(ask("sellWeapon", "Морковка"), false, "nor by a message")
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
	local good, why = ask("buy", GOODS[1])
	eq(good, false, "far away") eq(why, "far", "reason")
	go("SellWeapons")
	eq(ask("buy", GOODS[1]), false, "buying at the wrong stall")
	eq(ask("sellWeapon", GOODS[1]), false, "selling what is not bought")
	eq(ask("sellWeapon", "Рогатка"), false, "starter weapon")
	Data.setItem(M.player, "Хлопушка-конфетти", true) eq(ask("sellWeapon", "Хлопушка-конфетти"), false, "a present is not sold") Data.setItem(M.player, "Хлопушка-конфетти", nil)
	go("WeaponShop")
	for _, bad in ipairs({ "nope", 5, {}, 0 / 0 }) do eq(ask("buy", bad), false, "bad item") eq(ask(bad, GOODS[1]), false, "bad action") end
	eq(ask("buy", "Хлопушка-конфетти"), false, "a present is not in the shop")
	eq(ask("buy", nil), false, "nothing") eq(ask(nil, nil), false, "nothing 2")
	eq(money(), 1000000, "money is the same")
	-- leaderstats of the game are used when they exist
	local ls = M.create("Folder", "leaderstats")
	local v = M.create("IntValue", "Money", ls)
	v.Value = 9100
	ls.Parent = M.player
	M.step(0.2)
	eq(ask("buy", GOODS[3]), true, "pays from leaderstats") eq(v.Value, 100, "leaderstats") eq(money(), 1000000, "attribute untouched")
	-- the game closes
	M.close() M.step(0.5)
	eq(M.shopSaved.money, 100, "saved on closing")
end

-- a save of the previous version: only money and knives
function SCENARIO.shop_saved()
	M.shopSaved = { money = 777, knives = { GOODS[3], "Удалённый нож", GOODS[5], "Золотой нож", "Рогатка" } }
	M.shopDelay = 3
	shopStart(1280, 720, false, nil, nil)
	go("WeaponShop")
	eq(select(2, ask("buy", GOODS[1])), "wait", "not before the progress is loaded")
	M.step(3)
	eq(money(), 777 + 1800 + 400, "money is back, with the price of the knives that are gone") eq(owned(GOODS[3]), 1, "knife is back") eq(owned(GOODS[5]), 1, "knife is back 2")
	eq(M.player:GetAttribute("Strength"), 0, "strength starts at 0") eq(M.player:GetAttribute("Bars"), "", "no bars yet") eq(owned("Бечёвка"), 1, "rope for old players")
	M.step(125)
	eq(M.shopWrites, 1, "saved every two minutes") eq(table.concat(M.shopSaved.knives, ","), GOODS[3] .. "," .. GOODS[5], "the price comes back only once")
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
	go("WeaponShop")
	M.click(shopCards()[1].Face.Act.Button) M.step(0.4)
	eq(owned(GOODS[1]), 1, "buying works")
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
	gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.3)
	eq(M.player:GetAttribute("Training"), nil, "too far from the bar") M.step(0.3)
	moveTo(35, -106)
	gym.Bar2.Spot.Train.Triggered:Fire(M.player) M.step(0.3)
	eq(M.player:GetAttribute("Training"), nil, "no money for the second bar") eq(toast(), "На «Железный турник» нужно $1 200", "why") eq(money(), 40, "nothing is taken")
	local first = gym.Bar1.Spot
	eq(first.Train.ActionText, "Купить за $50", "price on the button") ok(first.Train.HoldDuration > 0.3, "not bought by accident") eq(text(first.Title.Hint), "$50 · +2 силы", "price on the sign")
	moveTo(20, -106)
	M.player.Character.Humanoid:EquipTool(M.player.Backpack["Рогатка"]) M.step(0.5)
	first.Train.Triggered:Fire(M.player) M.step(0.3) eq(M.player:GetAttribute("Training"), nil, "the first bar costs money too")
	M.player:SetAttribute("Money", 60) M.step(0.6)
	first.Train.Triggered:Fire(M.player) M.step(0.3)
	eq(money(), 10, "the bar is paid") eq(M.player:GetAttribute("Bars"), "1", "and bought") eq(toast(), "Куплено: Деревянный турник. Тренируйся!", "message")
	eq(first.Train.ActionText, "Тренироваться", "the button now") eq(first.Train.HoldDuration, 0, "without holding") eq(text(first.Title.Hint), "Твой турник · +2", "the sign now")
	local root = M.player.Character.HumanoidRootPart
	eq(M.player:GetAttribute("Training"), 1, "on the bar") eq(root.Anchored, true, "hangs") eq(owned("Рогатка"), 1, "weapon is kept") eq(mode(), "train", "panel")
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
	M.player:SetAttribute("Strength", 1000) M.player:SetAttribute("Money", 1300) M.step(0.6) moveTo(35, -106) gym.Bar2.Spot.Train.Triggered:Fire(M.player) M.step(0.4)
	eq(M.player:GetAttribute("Training"), 2, "the second bar") eq(money(), 100, "bought for its price") M.click(tapButton()) M.step(0.4) ok(strength() >= 1010, "gives more")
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
local function nearestWild(z0, z1, rarity)
	local best, at = nil, math.huge
	for _, p in ipairs(wildParts()) do
		local pet = Config.Pets[p:GetAttribute("Pet")]
		if p.Position.Z > z0 and p.Position.Z < z1 and p:GetAttribute("State") == "roam" and (not rarity or pet.rarity == rarity) and p.Position.Z < at then best, at = p, p.Position.Z end
	end
	return best
end
local function line() return workspace.CanyonPlay.Lines:FindFirstChild("Line") end
local function castAt(p)
	moveTo(math.clamp(p.X + 12, -40, 40), p.Z - 12) M.step(0.1)
	M.mouse.Hit = CFrame.new(p)
	local tool = M.player.Character:FindFirstChildOfClass("Tool")
	tool.Activated:Fire()                                  -- the scale of the throw
	if line() then return end
	M.step(AIM or 0.45)                                    -- the arrow is in the middle after a quarter of its period
	tool.Activated:Fire()
	M.step(0.3)
end
local function takeRope()
	M.player.Character.Humanoid:EquipTool(M.player.Backpack[M.player:GetAttribute("Rope")]) M.step(0.3)
end
local function untilHooked(z0, z1, rarity)
	for _ = 1, 40 do
		local w = nearestWild(z0, z1, rarity)
		if w then castAt(w.Position) else M.step(3) end
		for _ = 1, 280 do
			if not line() then break end
			if line():GetAttribute("State") == "reel" then return line() end
			M.step(0.1)
		end
	end
	ok(false, "nobody bites")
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
	shopStart(1280, 720, false, 0, { GUN }, 60)
	local Aim = require(Shop.Aim)
	eq(Aim.at(0), 0, "from the left") eq(Aim.at(0.9), 1, "to the right") ok(math.abs(Aim.at(1.35) - 0.5) < 1e-6 and math.abs(Aim.at(180.45) - 0.5) < 1e-6, "and back")
	eq(Aim.quality(0.5), 1, "the middle") eq(Aim.quality(0.56), 1, "all green is perfect") eq(Aim.quality(0), 0, "the edge") ok(Aim.quality(0.65) > Aim.quality(0.8) and Aim.quality(0.35) == Aim.quality(0.65), "less and less")
	eq(Aim.luck(1), 2.5, "best luck") eq(Aim.luck(0), 1, "a bad throw is not punished") for _, bad in ipairs({ 0 / 0, "1", {}, -5 }) do eq(Aim.clean(bad), 0, "broken number") end eq(Aim.clean(nil), 0, "no number") eq(Aim.clean(math.huge), 1, "not more than 1")
	takeRope()
	local tool, w = M.player.Character:FindFirstChildOfClass("Tool"), nearestWild(20, 230)
	moveTo(math.clamp(w.Position.X + 12, -40, 40), w.Position.Z - 12) M.mouse.Hit = CFrame.new(w.Position) M.step(0.2)
	local bar = panel().Panel.Aim
	eq(bar.Visible, false, "no scale yet")
	tool.Activated:Fire() M.step(0.15) eq(mode(), "aim", "the scale") eq(bar.Visible, true, "is seen") eq(line(), nil, "nothing is thrown yet") eq(panel().Panel.Tug.Visible, false, "the other scale is not") eq(text(bigButton().Face.Label), "БРОСАЙ!", "button") eq(text(panel().Panel.Note), Config.Text.aimHint, "hint")
	local a = bar.Arrow.Position.X.Scale tool.Activated:Fire() M.step(0.1) eq(line(), nil, "a double click does not throw") ok(bar.Arrow.Position.X.Scale > a, "the arrow runs")
	shot("pc_play_aim", "Шкала броска")
	M.click(panel().Panel.Small.Button) M.step(0.2) eq(mode(), "world", "put away") eq(line(), nil, "no throw")
	-- a perfect throw with the button
	tool.Activated:Fire() M.step(0.45) M.click(bigButton()) M.step(0.2)
	ok(line() ~= nil, "thrown") eq(line():GetAttribute("Luck"), 2.5, "luck of the server") eq(mode(), "aim", "the result stays for a moment") eq(text(panel().Panel.Note), "ИДЕАЛЬНЫЙ БРОСОК!", "the word") eq(text(panel().Panel.Value), "Удача x2.5", "how much")
	shot("pc_play_aim_perfect", "Идеальный бросок")
	M.step(1) eq(mode(), line() and line():GetAttribute("State") or "world", "then the panel goes on") if mode() == "wait" then eq(text(panel().Panel.Title), "Удача x2.5", "luck of this throw") end
	Shop.Play:FireServer("cancel") M.step(0.6)
	-- a bad throw
	AIM = 0.88 castAt(w.Position) ok(line() ~= nil and line():GetAttribute("Luck") < 1.1, "no luck at the edge") eq(text(panel().Panel.Note), "Слабый бросок", "the word 2") shot("pc_play_aim_bad", "Слабый бросок") AIM = nil
	M.step(1) Shop.Play:FireServer("cancel") M.step(0.6)
	-- the rope is put away while the arrow runs
	tool.Activated:Fire() M.step(0.2) eq(mode(), "aim", "again") M.player.Character.Humanoid:UnequipTools() M.step(0.3) eq(mode(), "world", "no rope, no scale")
	takeRope() tool = M.player.Character:FindFirstChildOfClass("Tool") tool.Activated:Fire() M.step(0.2) eq(mode(), "aim", "once more") Shop.Play:FireServer("home") M.step(0.5) eq(mode(), "base", "not at home") M.player.Character.Humanoid:UnequipTools()
	-- not at the spawn, and not with a full pen
	takeRope() moveTo(0, -100) M.step(0.2) tool = M.player.Character:FindFirstChildOfClass("Tool") tool.Activated:Fire() M.step(0.2) eq(mode(), "base", "no scale at the spawn") eq(toast(), Config.Text.notHere, "reason")
	-- messages by hand
	moveTo(0, 50) M.step(0.6) for _, q in ipairs({ 99, 0 / 0, "x", {} }) do Shop.Play:FireServer("cast", Vector3.new(0, 0, 54), q) M.step(0.6) ok(line() ~= nil and line():GetAttribute("Luck") <= 2.5, "limited") Shop.Play:FireServer("cancel") M.step(0.6) end
	-- a client of the older version sends no number
	Shop.Play:FireServer("cast", Vector3.new(0, 0, 54)) M.step(0.3) eq(line():GetAttribute("Luck"), 1, "without a number")
end

-- rare pets really bite more often after a good throw
function SCENARIO.play_luck()
	shopStart(1280, 720, false, 0, { GUN }, 60)
	M.player:SetAttribute("Strength", 1e6)
	local Play, share = Shop.Play, {}
	takeRope()
	for _, q in ipairs({ 0, 1 }) do
		local rare, all = 0, 0
		for i = 1, 110 do
			local at = Vector3.new(0, 0, ({ 54, 124, 196 })[i % 3 + 1])
			moveTo(0, at.Z - 12) Play:FireServer("cast", at, q)
			for _ = 1, 60 do
				M.step(0.5) local l = line()
				if not l then break end
				if l:GetAttribute("State") == "reel" then all += 1 rare += Config.Pets[l:GetAttribute("Pet")].rarity > 1 and 1 or 0 break end
			end
			Play:FireServer("cancel") M.step(1)
		end
		share[q] = rare / math.max(1, all)
	end
	print(string.format("BALANCE rare share: bad throw %.2f, perfect throw %.2f", share[0], share[1])) ok(share[1] > share[0] + 0.05, "a perfect throw is better: " .. share[0] .. " " .. share[1])
end

-- the shop for Robux is only a picture; the stand with the time of the update
function SCENARIO.robux()
	shopStart(1280, 720, false, 1000, { GUN })
	local grid = win("Robux").Panel.Body.Grid
	eq(#Config.Robux, 10, "ten offers") for i, o in ipairs(Config.Robux) do ok(o.price > 0 and grid:FindFirstChild("Offer" .. i) ~= nil, "card " .. i) if o.kind == "weapon" then ok(Config.weapons[o.name] ~= nil and #grid["Offer" .. i].Face.Picture:GetChildren() > 0, "weapon " .. o.name) end end
	shot("pc_shop_robuxhud", "Кнопка Робуксы и x2 денег")
	M.click(hud().Side.Robux.Button) M.step(0.4) eq(win("Robux").Visible, true, "opens") shot("pc_shop_robux", "Магазин за Робуксы")
	local gear = M.player:GetAttribute("Gear")
	for i = 1, 10 do M.click(grid["Offer" .. i].Face.Buy.Button) M.step(0.2) eq(toast(), Config.Text.robuxSoon, "message") end
	ok(money() >= 1000 and money() < 1010, "nothing is given " .. money()) eq(M.player:GetAttribute("Gear"), gear, "no weapons")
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
	shopStart(1280, 720, false, 0, { GUN }, 60)
	local pets = function() return #M.player.Pets:GetChildren() end
	takeRope() M.player:SetAttribute("Strength", 12)
	local tug = panel().Panel.Tug
	local l = untilHooked(14, 232, 1)
	M.step(0.2) eq(mode(), "reel", "a pet is on the rope") ok(tug.Visible and panel().Panel.Way.Visible, "the scale is seen") ok(not panel().Panel.Track.Visible, "the old bar is not")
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
	M.step(3) l = untilHooked(14, 232, 1)
	local a, far = l:GetAttribute("Length"), 0
	for _ = 1, 600 do if line() ~= l then break end far = math.max(far, l:GetAttribute("Length")) M.step(0.1) end
	ok(far > a + 5, "without clicks the pet runs away: " .. a .. " " .. far) eq(line(), nil, "and is gone") M.step(0.2) ok(string.find(toast(), "сорвался", 1, true) ~= nil, toast()) eq(pets(), 0, "nobody is caught 2")
	-- a good player with enough strength catches ordinary pets
	local good, all = 0, 0
	for _ = 1, 6 do
		M.step(1) l = untilHooked(14, 232, 1) if not l then break end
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
	shopStart(1280, 720, false, 0, { GUN }, 60)
	eq(#wildParts(), 15 * 3 * Config.PetsInGlade, "pets in all worlds") eq(mode(), "world", "panel in a world") eq(text(panel().Panel.Note), Config.Text.hintCast, "hint")
	for _, p in ipairs(wildParts()) do
		local world = MapConfig.worldAt(p.Position)
		eq(Config.Pets[p:GetAttribute("Pet")].world, world.id, "every pet lives in its world") eq(p.Position.Y, world.floorY, "on the ground") local near = math.huge
		for _, z in ipairs(Config.Glades.centers) do near = math.min(near, (p.Position - Vector3.new(0, world.floorY, world.startZ + z)).Magnitude) end
		ok(near <= Config.Glades.radius, "on a glade " .. near)
	end
	takeRope() eq(text(panel().Panel.Note), Config.Text.hintThrow, "hint with the rope")
	shot("pc_play_world", "В мире каньона")
	M.player:SetAttribute("Strength", 20)
	local w = nearestWild(20, 230)
	castAt(w.Position) M.step(0.7)
	eq(mode(), "wait", "the bait is thrown") ok(line() ~= nil, "a rope is there") eq(line():GetAttribute("Bait"), "Хлебная корочка", "bait")
	shot("pc_play_wait", "Приманка брошена")
	castAt(w.Position) eq(#workspace.CanyonPlay.Lines:GetChildren(), 1, "only one rope")
	M.click(panel().Panel.Small.Button) M.step(0.4) eq(line(), nil, "rolled up") eq(mode(), "world", "panel again")
	local caught, guests = false, 0
	for _ = 1, 25 do
		local l = untilHooked(14, 232)
		if not l then break end
		M.step(0.3) eq(mode(), "reel", "a pet is on the rope")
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
	M.step(8) eq(#wildParts(), 15 * 3 * Config.PetsInGlade, "another pet comes instead")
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
	shopStart(1280, 720, false, 0, { GUN }, -168)
	M.player:SetAttribute("World", 11) moveTo(0, 2500) M.step(0.4)
	takeRope()
	local l = untilHooked(2412, 2620)
	if l then
		local pet = Config.Pets[l:GetAttribute("Pet")]
		M.step(2) eq(line(), nil, "the rope breaks at once") ok(string.find(toast(), "Трос порвался", 1, true), toast()) eq(#M.player.Pets:GetChildren(), 0, "nothing is caught")
		ok(string.find(toast(), pet.name, 1, true), "name in the message")
	end
	-- a full pen
	for _ = 1, 18 do Data.addPet(M.player, Config.Pets[1]) end
	castAt(nearestWild(2412, 2620).Position) eq(line(), nil, "no place, no throw") eq(toast(), Config.Text.penFull, "reason")
end

function SCENARIO.play_hit()
	TWEAK = function() Config.PetsInGlade = 1 end           -- one pet on a glade: nobody else is hit
	shopStart(1280, 720, false, 0, { GUN }, 100)
	-- a pet with nobody around: a weapon hits the nearest one in front
	local function alone()
		for _ = 1, 200 do
			for _, p in ipairs(wildParts()) do
				local free = p.Position.Z > 45 and p.Position.Z < 220 and p:GetAttribute("State") == "roam" and p:GetAttribute("Energy") == 1 and Config.Pets[p:GetAttribute("Pet")].rarity == 1
				for _, q in ipairs(wildParts()) do free = free and (q == p or (q.Position - p.Position).Magnitude > 30) end
				if free then return p end
			end
			M.step(1)
		end
		error("no lonely pet")
	end
	local w = alone()
	local function strike(dx, dz)
		moveTo(w.Position.X + dx, w.Position.Z + dz) M.step(0.05)
		M.mouse.Hit = CFrame.new(w.Position)
		M.player.Character:FindFirstChildOfClass("Tool").Activated:Fire() M.step(0.15)
	end
	M.player.Character.Humanoid:EquipTool(M.player.Backpack["Рогатка"]) M.step(0.2)
	strike(0, -48) eq(w:GetAttribute("Energy"), 1, "too far") M.step(1)
	strike(0, -8) ok(math.abs(w:GetAttribute("Energy") - 0.7) < 1e-6, "one hit weakens: " .. w:GetAttribute("Energy")) eq(w:GetAttribute("State"), "stun", "and stuns")
	strike(0, -8) ok(math.abs(w:GetAttribute("Energy") - 0.7) < 1e-6, "not faster than the weapon")
	for _ = 1, 5 do M.step(1) strike(0, -8) end
	eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "Рогатка", "still in the hands")
	eq(w:GetAttribute("Energy"), Config.MinEnergy, "not below the limit")
	M.step(45) ok(w.Parent == nil or w:GetAttribute("Energy") == 1, "strong again after a rest")
	-- the shotgun hits up to three pets in front, far away
	Data.setItem(M.player, "Дробовик", true) Data.giveTools(M.player)
	M.player.Character.Humanoid:EquipTool(M.player.Backpack["Дробовик"]) M.step(0.2)
	w = alone()
	strike(0, -25) eq(w:GetAttribute("Energy"), 0.65, "shot from far")
	local n = 0
	for _ = 1, 30 do M.step(1.2) local x = nearestWild(10, 230) w = x strike(0, -20) local hits = 0 for _, p in ipairs(wildParts()) do hits += p:GetAttribute("Energy") < 1 and 1 or 0 end n = math.max(n, hits) end
	ok(n >= 2, "pets are hit: " .. n)
	-- the present takes a part of the power of any pet
	Data.setItem(M.player, "Хлопушка-конфетти", true) Data.giveTools(M.player) M.step(1.2)
	M.player.Character.Humanoid:EquipTool(M.player.Backpack["Хлопушка-конфетти"]) M.step(0.2)
	w = alone() strike(0, -25) ok(math.abs(w:GetAttribute("Energy") - 0.88) < 1e-6, "confetti: " .. w:GetAttribute("Energy")) shot("pc_play_confetti", "Хлопушка-конфетти")
	-- somebody is hit in another world: nothing
	M.mouse.Hit = CFrame.new(0, 0, 0) moveTo(0, -100) M.step(1.5) M.player.Character:FindFirstChildOfClass("Tool").Activated:Fire() M.step(0.3)
end

function SCENARIO.play_cheat()
	shopStart(1280, 720, false, 0, { GUN }, 60)
	local Play = Shop.Play
	local w = nearestWild(14, 230)
	Play:FireServer("cast", w.Position) M.step(0.7) eq(line(), nil, "no rope in the hands")
	takeRope()
	for _, bad in ipairs({ "x", 5, {}, 0 / 0, Vector3.new(0 / 0, 0, 0), Vector3.new(1e30, 0, 0) }) do
		Play:FireServer("cast", bad) Play:FireServer("hit", bad) Play:FireServer("bar", bad) Play:FireServer(bad, bad) M.step(0.6)
	end
	Play:FireServer("cast", nil) Play:FireServer(nil) M.step(0.6)
	eq(line(), nil, "bad places") eq(M.player:GetAttribute("Training"), nil, "bad bars")
	Play:FireServer("tap") Play:FireServer("rep") Play:FireServer("off") M.step(0.4) eq(strength(), 0, "no pull-ups without a bar")
	moveTo(0, 60) M.step(0.1)
	Play:FireServer("cast", Vector3.new(0, 0, 3000)) M.step(0.3)
	ok(line() and math.abs(line().Position.Z - 96) < 0.01, "not farther than the rope") Play:FireServer("cancel") M.step(0.5)
	moveTo(0, -100) Play:FireServer("cast", Vector3.new(0, 0, -90)) M.step(0.3) eq(line(), nil, "not at the spawn") eq(toast(), Config.Text.notHere, "reason")
	-- a flood of taps is not faster than fingers
	M.step(0.6) moveTo(0, 60)
	local l = untilHooked(14, 232)
	if l then
		M.player:SetAttribute("Strength", 1e6)
		local a = l:GetAttribute("Length")
		for _ = 1, 200 do Play:FireServer("tap") end M.step(0.3)
		if line() == l then ok(a - l:GetAttribute("Length") < 9, "flood: " .. a - l:GetAttribute("Length")) end
	end
	-- bars and rewards by messages
	moveTo(20, -106) M.step(0.6) Play:FireServer("cancel") M.player:SetAttribute("Money", 49) Play:FireServer("bar", 1) M.step(0.7) eq(M.player:GetAttribute("Bars"), "", "49 is not 50") eq(money(), 49, "nothing is taken")
	moveTo(0, 60) M.step(0.6) untilHooked(14, 232)
	-- leaving with a rope in the air
	M.step(0.5) M.leave() M.step(0.5) eq(line(), nil, "rope is removed")
end

-- how the game goes for a new player and at the end: seconds to pull a common pet with 5 clicks a second
function SCENARIO.play_balance()
	shopStart(1280, 720, false, 0, nil, 60)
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
	for _, kind in ipairs({ "weapon", "rope", "bait" }) do
		for i, item in ipairs(Config.Goods[kind]) do
			if i > 1 then local b = Config.Goods[kind][i - 1] ok(item.price > b.price and item.power > b.power, "better and dearer: " .. item.name) end
			ok(Shop.Items:FindFirstChild(item.name) ~= nil, "model of " .. item.name)
		end
		eq(#Config.Goods[kind], kind == "weapon" and 8 or 10, "number of " .. kind)
	end
	ok(Config.Pets[120].power * Config.MinEnergy < 15000000, "the strongest pet can be caught")
	print("BALANCE first " .. Config.Pets[1].power .. " $" .. Config.Pets[1].income .. "/s, last " .. Config.Pets[120].power .. " $" .. Config.Pets[120].income .. "/s price " .. Config.Pets[120].price)
end

-- quests, closed worlds, boards with pets
function SCENARIO.play_quest()
	shopStart(1280, 720, false, 0, { GUN }, 60)
	local zones = map.CatchZones
	local function field(i) return zones[string.format("World%02d", i)].Barrier.Field end
	local function closed(i) return field(i).Wall.CanCollide end
	local function board(i) return text(field(i).Board.Quest.Text.Label) end
	local root = function() return M.player.Character.HumanoidRootPart.Position end
	M.step(0.5)
	eq(M.player:GetAttribute("World"), 1, "the first world") eq(closed(2), true, "world 2 is closed") eq(closed(3), true, "world 3 is closed")
	eq(board(2), "Поймай питомцев: 6  ·  0 из 6", "what to do") eq(board(3), "Закрыто: сначала выполни задание мира 2", "later")
	-- the board with pets of the world
	local album = M.playerGui.Album1
	eq(album.Adornee, zones.World01.Album.Frame.Grid, "on the board") ok(M.playerGui:FindFirstChild("Album5") == nil, "far boards are not drawn")
	for i = 1, 8 do eq(text(album["Pet" .. i].PetName), Config.Pets[i].name, "name on the board") eq(album["Pet" .. i].InHands.Visible, false, "not caught yet") end
	-- into the closed world past the barrier
	moveTo(0, 262) M.step(0.4) ok(root().Z < 240, "sent back: " .. root().Z) ok(string.find(toast(), "Мир 2 закрыт", 1, true), toast())
	moveTo(0, 1000) M.step(0.4) ok(root().Z < 240, "sent back from far away")
	takeRope() moveTo(0, 225) M.step(0.6) M.mouse.Hit = CFrame.new(0, -2, 250) for _ = 1, 2 do M.player.Character:FindFirstChildOfClass("Tool").Activated:Fire() M.step(0.4) end
	eq(line(), nil, "no throwing over the barrier") ok(string.find(toast(), "Мир 2 закрыт", 1, true), toast())
	-- six pets
	ok(M.playerGui:FindFirstChild("Album1") == nil, "a far board is removed") moveTo(0, 60) M.step(0.6) album = M.playerGui.Album1
	local before = money()
	eq(Data.caught(M.player, Config.Pets[20]), nil, "a pet of another world") eq(M.player:GetAttribute("Quest"), 0, "does not count")
	for i = 1, 5 do eq(Data.caught(M.player, Config.Pets[1]), nil, "not yet") M.step(0.2) eq(board(2), "Поймай питомцев: 6  ·  " .. i .. " из 6", "the board follows") end
	eq(album.Pet1.InHands.Visible, true, "caught: marked") eq(album.Pet2.InHands.Visible, false, "the other is not")
	eq(Data.caught(M.player, Config.Pets[2]), 1, "world 1 is finished") Shop.Play:FireClient(M.player, "finished", 1) M.step(0.9)
	eq(text(big("WorldDone").Title), "МИР 1 ПРОЙДЕН!", "the banner") eq(text(big("WorldDone").Line1), "Открыт мир 2: Ягодная роща", "what is next") eq(text(big("WorldDone").Line2), "Награда: +$200", "reward on the banner") ok(big("Paper").Visible, "confetti")
	shot("pc_play_worlddone", "Мир пройден") M.step(0.9)
	eq(M.player:GetAttribute("World"), 2, "world 2 is open") eq(money() - before, Config.Quests[1].reward, "reward") eq(M.player:GetAttribute("Quest"), 0, "a new quest")
	eq(closed(2), false, "the barrier is open") eq(field(2).Light.Curtain.Transparency, 1, "and not seen") eq(field(2).Board.Quest.Text.Enabled, false, "text too") eq(closed(3), true, "the next one is closed")
	eq(text(panel().Panel.Title), "Поймай разных видов: 6", "the new quest on the panel") eq(text(panel().Panel.Note), "Задание — в мире 2", "where")
	shot("pc_play_quest", "Новое задание")
	M.step(2.5) eq(big("WorldDone"), nil, "the banner is gone") eq(big("Paper").Visible, false, "confetti too")
	moveTo(0, 262) M.step(0.4) eq(root().Z, 262, "world 2 lets in") M.step(0.8) eq(text(big("WorldTitle").WorldName), "Ягодная роща", "name of the world") shot("pc_play_worldtitle", "Вход в мир") M.step(2.5) eq(big("WorldTitle"), nil, "not for long")
	-- different kinds count once
	for _ = 1, 3 do Data.caught(M.player, Config.Pets[9]) end eq(M.player:GetAttribute("Quest"), 1, "the same kind counts once")
	-- home and back
	M.step(2) M.click(panel().Panel.Small.Button) M.step(0.5) ok(root().Z < 0, "home") eq(text(panel().Panel.Small.Button.Face.Label), "В мир 2", "the way back")
	M.step(2) M.click(panel().Panel.Small.Button) M.step(0.5) eq(root().Z, 250, "at the entrance of world 2") eq(mode(), "world", "in the world")
	-- everything to the end
	local guard = 0
	while (M.player:GetAttribute("World") or 1) <= 15 and guard < 400 do
		local w = M.player:GetAttribute("World")
		guard += 1 Data.caught(M.player, Config.petsOfWorld[w][guard % 8 + 1])
	end
	M.step(1.5)
	eq(M.player:GetAttribute("World"), 16, "all quests are done") for i = 2, 15 do eq(closed(i), false, "open " .. i) end
	eq(text(panel().Panel.Title), Config.Text.allDone, "the end") moveTo(0, 3500) M.step(0.5) eq(root().Z, 3500, "the last world")
	M.step(2) M.click(panel().Panel.Small.Button) M.step(0.5) shot("pc_play_done", "Все миры пройдены") eq(text(panel().Panel.Small.Button.Face.Label), "В мир 15", "the last world again")
	eq(Data.caught(M.player, Config.Pets[120]), nil, "nothing more to finish")
	M.leave() M.step(1) eq(M.shopSaved.world, 16, "saved world") ok(#M.shopSaved.album >= 60, "saved album " .. #M.shopSaved.album)
end

-- the big buttons, the index and the window of own pets
function SCENARIO.play_buttons()
	shopStart(1280, 720, false, 0, { GUN }, 60)
	local side, right = hud().Side, hud().Right
	local at = function() return M.player.Character.HumanoidRootPart.Position end
	eq(side.Shop.Alert.Visible, false, "no money, no mark") eq(text(hud().Stats.Strength.Line.Extra), "(+5)", "power of the rope")
	M.player:SetAttribute("Money", 100) M.step(0.2) eq(side.Shop.Alert.Visible, true, "money for a bow")
	M.click(side.Shop.Button) M.step(0.5)
	eq(at().Z, -94, "at the stalls") eq(win("Shop").Visible, false, "outside of the circles")
	for _, name in ipairs({ "WeaponShop", "RopeShop" }) do local d = at() - PLACES[name] local flat = math.sqrt(d.X * d.X + d.Z * d.Z) ok(flat > Config.Circle + 3 and flat < 60, name .. " " .. flat) end
	-- plus: the best bar of the player
	M.click(hud().Stats.Strength.IconBox.Plus) M.step(0.5)
	local spot = map["00_FarmSpawn"].Gym.Bar1.Spot.Position eq(at().X, spot.X, "at the first bar") ok((at() - spot).Magnitude < Config.BarReach, "near enough")
	map["00_FarmSpawn"].Gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.4) eq(M.player:GetAttribute("Training"), 1, "can train there")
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
	shopStart(1280, 720, false, 0, { GUN })
	eq(#Config.Daily, 10, "ten rewards") for i, r in ipairs(Config.Daily) do eq(r.minutes, DAILY[i], "minutes " .. i) if i > 1 then ok(r.money > Config.Daily[i - 1].money, "more money " .. i) end end
	eq(Config.Daily[10].weapon, "Хлопушка-конфетти", "a weapon at the end")
	local button = hud().Right.Daily
	eq(button.Alert.Visible, false, "nothing to take yet") ok(string.match(text(hud().Right.DailyText), "^4:5%d$") ~= nil, "time on the button: " .. text(hud().Right.DailyText))
	M.click(button.Button) M.step(0.4)
	eq(win("Daily").Visible, true, "the window") ok(string.match(rewardText(1), "^4:5%d$") ~= nil, "countdown " .. rewardText(1)) ok(string.match(rewardText(10), "^1:59:") ~= nil, rewardText(10)) eq(text(reward(1).Amount), "$100", "how much") eq(text(reward(10).Amount), "Хлопушка-\nконфетти", "what")
	shot("pc_daily_start", "Награды: начало")
	M.click(reward(1).Take.Button) M.step(0.4) eq(money(), 0, "too early") eq(ask("daily", 1), false, "too early by a message")
	M.click(win("Daily").Panel.Header.Close.Button)
	M.step(297) eq(button.Alert.Visible, true, "after five minutes") eq(text(hud().Right.DailyText), "Забрать!", "text") eq(toast(), "Награда готова! Забери её", "message")
	shot("pc_daily_ready", "Награда готова")
	M.click(button.Button) M.step(0.4) eq(rewardText(1), "Забрать", "button")
	M.click(reward(1).Take.Button) M.click(reward(1).Take.Button) M.step(0.5)
	eq(money(), 100, "taken once") eq(rewardText(1), "Получено", "marked") eq(reward(1).InHands.Visible, true, "check") eq(M.player:GetAttribute("DailyTaken"), "1", "for the clients")
	eq(toast(), "Награда: +$100", "the message") eq(win("Daily").Visible, true, "the window stays") M.step(0.1) shot("pc_daily_prize", "Награда получена")
	eq(ask("daily", 1), false, "not twice")
	for _, bad in ipairs({ 0, 11, 1.5, "1", {}, 0 / 0, -1 }) do eq(ask("daily", bad), false, "bad number") end eq(ask("daily", nil), false, "nothing")
	-- later everything can be taken in any order
	M.serverTime += 40 * 60 M.step(1) shot("pc_daily", "Ежедневные награды")
	eq(ask("daily", 4), true, "the fourth") eq(ask("daily", 2), true, "the second") eq(ask("daily", 6), false, "the sixth is closed") eq(money(), 100 + 500 + 200, "money")
	M.player:SetAttribute("World", 3) M.step(0.6) eq(text(reward(3).Amount), "$" .. require(GameGui.NumberFormat).short(Config.dailyMoney(3, 3)), "more in the third world") ok(Config.dailyMoney(3, 3) > 1000, "much more")
	M.serverTime += 80 * 60 M.step(4) eq(rewardText(10), "Забрать", "the last one")
	M.click(reward(10).Take.Button) M.step(0.9)
	eq(owned("Хлопушка-конфетти"), 1, "the weapon is given") eq(text(big("Prize").What), "Хлопушка-конфетти", "its card") ok(big("Prize"):FindFirstChild("Icon") ~= nil, "picture") eq(win("Daily").Visible, false, "the window does not hide the card") shot("pc_daily_weapon", "Оружие в подарок")
	M.step(4) M.click(button.Button) M.step(0.4) eq(text(reward(10).Amount), "Хлопушка-\nконфетти", "stays on the card")
	-- the time counts over visits of one day
	local m, played = money(), workspace:GetServerTimeNow() - M.player:GetAttribute("DailyFrom")
	M.leave() M.step(1) eq(table.concat(M.shopSaved.daily.taken, ","), "1,2,4,10", "saved") ok(math.abs(M.shopSaved.daily.seconds - played) < 3, "saved time") ok(table.find(M.shopSaved.knives, "Хлопушка-конфетти") ~= nil, "saved weapon")
	M.serverTime += 3600 M.join() M.step(1) M.spawnCharacter(-168, { GUN }) M.step(0.5)
	ok(math.abs(workspace:GetServerTimeNow() - M.player:GetAttribute("DailyFrom") - played) < 4, "the hour outside does not count") eq(ask("daily", 1), false, "not again after coming back") eq(ask("daily", 3), true, "the rest is there") eq(owned("Хлопушка-конфетти"), 1, "weapon is back")
	ok(money() > m, "money for the third")
	-- a new day while playing
	M.serverTime += 86400 M.step(2) eq(M.player:GetAttribute("DailyTaken"), "", "a new day") eq(ask("daily", 1), false, "the time starts again")
	M.serverTime += 121 * 60 M.step(1) m = money() eq(ask("daily", 10), true, "the last one again") eq(money() - m, Config.dailyMoney(10, 3), "money instead of the second weapon") eq(owned("Хлопушка-конфетти"), 1, "one weapon")
	M.leave() M.step(1) M.serverTime += 2 * 86400 M.join() M.step(1) eq(M.player:GetAttribute("DailyTaken"), "", "another day after coming back") ok(workspace:GetServerTimeNow() - M.player:GetAttribute("DailyFrom") < 3, "from zero")
	M.leave() M.step(1)
	for _, bad in ipairs({ 7, { day = "x" }, { day = 20003, seconds = 0 / 0, taken = "no" }, { day = 20003, seconds = -50, taken = { 99, "a", 2 } }, { day = 20003, seconds = 1e300 } }) do
		M.serverTime = 20003 * 86400 + 500 M.shopSaved.daily = bad M.join() M.step(1)
		local s = workspace:GetServerTimeNow() - M.player:GetAttribute("DailyFrom") ok(s >= 0 and s <= 86410, "broken save: " .. s) M.leave() M.step(1)
	end
end

local function shopTour(name, w, h)
	shopStart(w, h, true, 3000, { GUN })
	shot(name .. "_play_base", "Задание на спавне")
	go("WeaponShop")
	shot(name .. "_shop", "Магазин оружия")
	local grid = win("Shop").Panel.Body.Grid
	grid.CanvasPosition = Vector2.new(0, 10000)
	local g, c = M.box(grid), M.box(shopCards()[8])
	ok(c.y + c.h <= g.y + g.h + 1, name .. ": the last weapon is reachable")
	ok(c.x >= g.x and c.x + c.w <= g.x + g.w, name .. ": cards fit the width")
	grid.CanvasPosition = Vector2.new(0, 0)
	M.click(shopCards()[1].Face.Act.Button) M.step(0.4)
	eq(owned(GOODS[1]), 1, name .. ": buying by finger")
	go("BaitShop") shot(name .. "_shopbait", "Магазин приманок")
	go("SellWeapons") shot(name .. "_shopsell", "Продажа оружия")
	M.click(shopCards()[1].Face.Act.Button) M.step(0.4)
	eq(money(), 2950, name .. ": selling by finger")
	eq(win("Shop").Panel.Body.Empty.Visible, true, "nothing left")
	shot(name .. "_shopempty", "Продавать нечего")
	-- windows of the big buttons
	go("none") M.step(0.3)
	M.click(hud().Right.Pets.Button) shot(name .. "_play_nopets", "Питомцев нет") M.click(win("Pets").Panel.Header.Close.Button)
	for i = 1, 5 do Data.addPet(M.player, Config.Pets[i * 9]) Data.caught(M.player, Config.Pets[i]) end M.step(0.3)
	M.click(hud().Right.Pets.Button) shot(name .. "_play_pets", "Мои питомцы") M.click(win("Pets").Panel.Header.Close.Button)
	M.click(hud().Side.Index.Button) shot(name .. "_play_index", "Индекс") M.click(win("Index").Panel.Header.Close.Button)
	for _, p in ipairs(M.player.Pets:GetChildren()) do p:Destroy() end
	M.step(1) M.click(hud().Side.Shop.Button) M.step(0.5) eq(M.player.Character.HumanoidRootPart.Position.Z, -94, name .. ": to the stalls by finger")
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
	go("none") moveTo(20, -106)
	map["00_FarmSpawn"].Gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.4)
	M.click(tapButton()) M.step(0.3) ok(strength() >= 2, name .. ": training by finger")
	shot(name .. "_play_train", "Тренировка")
	M.click(panel().Panel.Small.Button) M.step(0.4) eq(M.player:GetAttribute("Training"), nil, name .. ": gets off")
	M.player:SetAttribute("Strength", 30)
	moveTo(0, 60) M.step(0.4) takeRope()
	shot(name .. "_play_world", "В мире каньона")
	M.player.Character:FindFirstChildOfClass("Tool").Activated:Fire() M.step(0.3) eq(mode(), "aim", name .. ": the scale of the throw") shot(name .. "_play_aim", "Шкала броска") M.click(panel().Panel.Small.Button) M.step(0.2)
	castAt(nearestWild(14, 230).Position) M.step(1) shot(name .. "_play_wait", "Приманка брошена")
	Shop.Play:FireServer("cancel") M.step(0.6)
	local l = untilHooked(14, 232)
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
	go("none") moveTo(20, -106) map["00_FarmSpawn"].Gym.Bar1.Spot.Train.Triggered:Fire(M.player) M.step(0.4)
	M.player:SetAttribute("Strength", 125) M.step(0.3) M.click(tapButton()) M.step(0.5) inside("LevelUp") shot(name .. "_play_level", "Новый уровень")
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
