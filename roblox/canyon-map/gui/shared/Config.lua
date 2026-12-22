-- Config: everything you may want to tweak in the interface (texts, colors, keys, slots, settings).
local Config = {}

Config.Colors = {
	Ink = Color3.fromRGB(20, 20, 24),         -- thick outline of buttons, windows and letters
	Window = Color3.fromRGB(24, 27, 36),
	Track = Color3.fromRGB(0, 0, 0),          -- see-through dark boxes: switches, sliders, equipment slots
	Border = Color3.fromRGB(255, 255, 255),
	Text = Color3.fromRGB(255, 255, 255),
	TextDim = Color3.fromRGB(208, 214, 230),
	Shadow = Color3.fromRGB(0, 0, 0),
	TopBar = Color3.fromRGB(18, 18, 21),      -- round buttons next to the Roblox ones
}
Config.TrackTransparency = 0.5

-- Paints of buttons and headers: { color at the top, color at the bottom }
Config.Paint = {
	Green = { Color3.fromRGB(206, 247, 12), Color3.fromRGB(66, 238, 4) },
	Blue = { Color3.fromRGB(12, 246, 252), Color3.fromRGB(6, 156, 255) },
	Red = { Color3.fromRGB(255, 58, 48), Color3.fromRGB(186, 10, 8) },
	Orange = { Color3.fromRGB(240, 160, 92), Color3.fromRGB(222, 136, 70) },
	Yellow = { Color3.fromRGB(255, 214, 40), Color3.fromRGB(250, 168, 8) },
	Purple = { Color3.fromRGB(214, 132, 255), Color3.fromRGB(138, 66, 240) },
	Gray = { Color3.fromRGB(150, 158, 176), Color3.fromRGB(98, 106, 126) },
}

-- Look of the item cards. The color of an item itself is a Color3Value "GuiColor" inside the Tool.
Config.Item = {
	Accent = Color3.fromRGB(122, 140, 186),   -- items without their own color
	Empty = Color3.fromRGB(0, 0, 0),
	Outline = Config.Colors.Ink,
	Selected = Color3.fromRGB(255, 222, 60),
	Equip = Config.Paint.Green,
	Unequip = Config.Paint.Red,
}

local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
Config.Font = {
	Regular = Enum.Font.GothamMedium,
	Bold = Enum.Font.GothamBold,
	Heavy = Enum.Font.GothamBlack,
	Numbers = Font.new(GOTHAM, Enum.FontWeight.Heavy, Enum.FontStyle.Italic),      -- strength and money on the screen
}

-- Player statistics. `name` is looked up as leaderstats.<name> first, then as a player attribute.
-- hud = false: only in the menu window. paint: letters from top to bottom.
Config.Stats = {
	{ name = "Strength", title = "Сила", icon = "dumbbell", color = Color3.fromRGB(150, 190, 255), hud = true,
		paint = { Color3.fromRGB(206, 222, 255), Color3.fromRGB(112, 148, 232) }, extraColor = Color3.fromRGB(62, 255, 72) },
	{ name = "Money", title = "Деньги", icon = "cash", color = Color3.fromRGB(150, 246, 60), hud = true, prefix = "$",
		paint = { Color3.fromRGB(190, 255, 20), Color3.fromRGB(64, 226, 4) }, extraColor = Color3.fromRGB(104, 226, 62) },
	{ name = "Coins", title = "Монеты", icon = "coin", color = Color3.fromRGB(255, 204, 82), hud = false },
}

Config.HotbarSlots = 5
Config.SlotKeys = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five,
}
Config.BackpackKey = Enum.KeyCode.B
Config.MenuKey = Enum.KeyCode.M

-- How many worlds of decorations are drawn before and behind the player.
Config.Graphics = {
	{ title = "Низкая", radius = 1 },
	{ title = "Средняя", radius = 3 },
	{ title = "Высокая", radius = math.huge },
}

Config.DefaultSettings = {
	music = 0.7,
	sfx = 0.8,
	graphics = 3,
	showInterface = true,
	showStats = true,
	showHotbar = true,
}

Config.Text = {
	menu = "Меню",
	backpack = "Рюкзак",
	settings = "Настройки",
	openMenu = "Меню игрока",
	links = "Игра",
	invite = "Пригласить друзей",
	inviteShort = "Друзья",
	continue = "Продолжить",
	equip = "Взять в руки",
	unequip = "Убрать",
	inHands = "В руках",
	slot = "Слот на панели",
	inSlot = "Слот на панели: %d",
	noSlot = "Слот не выбран",
	inventoryEmpty = "Рюкзак пуст",
	inventoryEmptyHint = "Полученное оружие и предметы появятся здесь",
	pickItem = "Выбери предмет",
	sound = "Звук",
	music = "Музыка",
	sfx = "Эффекты",
	graphics = "Графика",
	graphicsHint = "Сколько миров с декором видно вокруг",
	interface = "Интерфейс",
	showInterface = "Показывать интерфейс",
	showStats = "Статистика",
	showHotbar = "Панель оружия",
	saved = "Настройки сохраняются автоматически",
	notSaved = "Сохранение недоступно: действует до выхода",
	inviteFailed = "Приглашения сейчас недоступны",
	world = "Мир %d · %s",
	field = "Поле %d из %d",
	keys = "%s — рюкзак    %s — меню    1–%d — оружие",
}

-- Settings from the network or the data store are never used as they are: unknown keys are dropped,
-- wrong types and out-of-range numbers are replaced. Used by the server and by the client.
function Config.cleanSettings(raw)
	local out = {}
	for key, default in pairs(Config.DefaultSettings) do
		local value = nil
		if type(raw) == "table" then
			value = raw[key]
		end
		if type(value) ~= type(default) then
			value = default
		end
		if type(value) == "number" then
			if value ~= value then
				value = default
			end
			if key == "graphics" then
				value = math.clamp(math.floor(value), 1, #Config.Graphics)
			else
				value = math.floor(math.clamp(value, 0, 1) * 100 + 0.5) / 100
			end
		end
		out[key] = value
	end
	return out
end

return Config
