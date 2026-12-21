-- Config: everything you may want to tweak in the interface (texts, colors, keys, slots, settings).
local Config = {}

Config.Colors = {
	Panel = Color3.fromRGB(20, 23, 31),       -- HUD panels (semi-transparent)
	Window = Color3.fromRGB(24, 27, 36),      -- windows
	Raised = Color3.fromRGB(38, 43, 56),      -- cards, slots, buttons inside windows
	RaisedHover = Color3.fromRGB(52, 58, 75),
	Track = Color3.fromRGB(13, 15, 21),       -- slider and switch tracks
	Border = Color3.fromRGB(255, 255, 255),   -- always used with high transparency
	Text = Color3.fromRGB(245, 247, 252),
	TextDim = Color3.fromRGB(166, 174, 194),
	Accent = Color3.fromRGB(88, 160, 255),    -- selection, switches, main buttons
	AccentDark = Color3.fromRGB(47, 109, 214),
	Danger = Color3.fromRGB(232, 88, 92),
	Shadow = Color3.fromRGB(0, 0, 0),
}
Config.PanelTransparency = 0.22

-- Look of the item cards and of the equipment bar. The color of an item itself is a Color3Value "GuiColor"
-- inside the Tool.
Config.Item = {
	Accent = Color3.fromRGB(122, 140, 186),   -- items without their own color
	Top = Color3.fromRGB(66, 74, 100),        -- background of a cell, from top to bottom
	Bottom = Color3.fromRGB(36, 41, 57),
	Empty = Color3.fromRGB(30, 34, 47),
	Plate = Color3.fromRGB(18, 20, 29),       -- name plates and badges
	Outline = Color3.fromRGB(11, 12, 18),
	Selected = Color3.fromRGB(255, 211, 84),
	Equip = Color3.fromRGB(86, 200, 92),
	Unequip = Color3.fromRGB(232, 92, 84),
}

Config.Font = {
	Regular = Enum.Font.GothamMedium,
	Bold = Enum.Font.GothamBold,
	Heavy = Enum.Font.GothamBlack,
}

-- Player statistics. `name` is looked up as leaderstats.<name> first, then as a player attribute.
Config.Stats = {
	{ name = "Strength", title = "Сила", icon = "dumbbell", color = Color3.fromRGB(255, 122, 104) },
	{ name = "Coins", title = "Монеты", icon = "coin", color = Color3.fromRGB(255, 204, 82) },
	{ name = "Money", title = "Деньги", icon = "cash", color = Color3.fromRGB(104, 218, 138) },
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
	chatFailed = "Чат недоступен",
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
