--[[
	«ЯЙЦЕЛОМ» — версия 16 (сервер)
	Куда положить: ServerScriptService → Script.
	Вторая часть: EggGameUI.client.lua → StarterPlayer → StarterPlayerScripts → LocalScript.

	Сервер строит компактную закрытую карту и ведёт логику.
	Все анимации (питомцы, яйца, Страж, раскрытие, эффекты) рисует клиентский скрипт.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

---------------------------------------------------------------------
-- НАСТРОЙКИ
---------------------------------------------------------------------
local BASE_HALF_X = 82          -- база: x от -82 до 82
local BASE_BACK_Z = -70         -- задняя стена базы
local GATE_Z = 66               -- линия безопасной зоны (ворота леса); между базами и входом — площадка со стендами
local FOREST_HALF = 33          -- половина ширины прохода-каньона
local FOREST_END = 360          -- конец прохода
local CLEARING_Z = FOREST_END - 66  -- начало розовой поляны с яйцами
local LANE_HALF = 40            -- центральная площадь между базами
local CARRY_TIME = 50
local REVEAL_TIME = 5.8
local WAKE_DELAY = 0.8          -- Страж «просыпается» перед погоней
local HIT_RANGE = 13
local HIT_COOLDOWN = 0.3
local BASE_WALKSPEED = 24       -- скорость у всех одинаковая (беговых дорожек больше нет)
-- ЛОКАЦИЯ В НИЗИНЕ: от входа спускается широкий склон, дальше пол на DROP ниже спавна
local DROP = 12
local RAMP_START = GATE_Z + 8
local RAMP_END = GATE_Z + 44
local function floorY(z)
	if z <= RAMP_START then return 0 end
	if z >= RAMP_END then return -DROP end
	return -DROP * (z - RAMP_START) / (RAMP_END - RAMP_START)
end
local GUARD_HOME = Vector3.new(0, 0.4 - DROP, FOREST_END - 14)
local LASSO_RANGE = 46          -- дальность броска троса
local TRAIN_COOLDOWN = 1.1      -- как часто можно кидать трос в чучело
local STUN_TIME = 12            -- сколько секунд оглушённый питомец лежит
local BAIT_TIME = 25            -- сколько секунд лежит приманка
local MAX_WILD = 14
local CATCH_RADIUS = 7

local RARITIES = {
	{ name = "Обычный", color = Color3.fromRGB(210, 210, 210) },
	{ name = "Необычный", color = Color3.fromRGB(110, 230, 110) },
	{ name = "Редкий", color = Color3.fromRGB(80, 170, 255) },
	{ name = "Эпический", color = Color3.fromRGB(190, 100, 255) },
	{ name = "Легендарный", color = Color3.fromRGB(255, 170, 40) },
	{ name = "Мифический", color = Color3.fromRGB(255, 80, 170) },
	{ name = "БЕСКОНЕЧНЫЙ", color = Color3.fromRGB(80, 255, 230) },
}

local function C(r, g, b) return Color3.fromRGB(r, g, b) end
-- Каталог яиц. 1–5 — яйца локаций (меняются вместе с локацией), 6 — Золотое яйцо (есть всегда).
local EGGS = {
	{
		name = "Летнее яйцо", hp = 25, respawn = 6, guardianSpeed = 20, color = C(130, 210, 100), spot = C(255, 255, 255),
		pets = {
			{ name = "Зайчик", chance = 2, rarity = 1, income = 1, body = C(245, 245, 245), accent = C(255, 170, 195), style = "long" },
			{ name = "Лисёнок", chance = 4, rarity = 2, income = 3, body = C(255, 140, 50), accent = C(255, 255, 255), style = "pointy" },
			{ name = "Лягушонок", chance = 6, rarity = 2, income = 5, body = C(110, 210, 80), accent = C(255, 230, 120), style = "frog" },
			{ name = "Ёжик", chance = 10, rarity = 3, income = 8, body = C(125, 90, 65), accent = C(235, 205, 170), style = "spikes" },
			{ name = "Совёнок", chance = 20, rarity = 3, income = 14, body = C(175, 125, 80), accent = C(255, 190, 60), style = "beak" },
			{ name = "Олень", chance = 40, rarity = 4, income = 25, body = C(175, 115, 65), accent = C(245, 230, 200), style = "antlers" },
			{ name = "Енот", chance = 100, rarity = 4, income = 60, body = C(140, 140, 150), accent = C(45, 45, 55), style = "cat", pattern = "stripes" },
			{ name = "Единорог", chance = 250, rarity = 5, income = 150, body = C(255, 255, 255), accent = C(255, 120, 220), style = "horn" },
			{ name = "Лесной дух", chance = 2000, rarity = 6, income = 1500, body = C(120, 255, 170), accent = C(255, 255, 255), style = "wings", glow = true },
		},
	},
	{
		name = "Снежное яйцо", hp = 200, respawn = 8, guardianSpeed = 22, color = C(200, 235, 255), spot = C(120, 190, 255),
		pets = {
			{ name = "Пингвин", chance = 2, rarity = 1, income = 5, body = C(40, 42, 55), accent = C(255, 180, 40), style = "beak" },
			{ name = "Снежный лис", chance = 4, rarity = 2, income = 15, body = C(245, 248, 255), accent = C(170, 215, 255), style = "pointy" },
			{ name = "Тюлень", chance = 6, rarity = 2, income = 25, body = C(190, 200, 215), accent = C(90, 95, 110), style = "round", pattern = "spots" },
			{ name = "Белый мишка", chance = 10, rarity = 3, income = 40, body = C(250, 250, 250), accent = C(200, 220, 240), style = "round" },
			{ name = "Снежная сова", chance = 20, rarity = 3, income = 70, body = C(250, 252, 255), accent = C(255, 200, 60), style = "beak", pattern = "spots" },
			{ name = "Ледяной олень", chance = 40, rarity = 4, income = 120, body = C(200, 230, 255), accent = C(120, 200, 255), style = "antlers" },
			{ name = "Морж", chance = 100, rarity = 4, income = 300, body = C(150, 110, 90), accent = C(250, 245, 230), style = "tusk" },
			{ name = "Снежный барс", chance = 250, rarity = 5, income = 700, body = C(235, 235, 242), accent = C(70, 70, 85), style = "cat", pattern = "spots" },
			{ name = "Ледяной дракон", chance = 2000, rarity = 6, income = 7000, body = C(150, 220, 255), accent = C(255, 255, 255), style = "dragon", glow = true },
		},
	},
	{
		name = "Яйцо джунглей", hp = 1500, respawn = 10, guardianSpeed = 24, color = C(60, 170, 70), spot = C(255, 210, 50),
		pets = {
			{ name = "Обезьянка", chance = 2, rarity = 1, income = 30, body = C(140, 90, 50), accent = C(235, 195, 150), style = "round" },
			{ name = "Попугай", chance = 4, rarity = 2, income = 90, body = C(255, 60, 60), accent = C(60, 140, 255), style = "beak" },
			{ name = "Лягушка-дротик", chance = 6, rarity = 2, income = 150, body = C(40, 120, 255), accent = C(20, 20, 30), style = "frog", pattern = "spots" },
			{ name = "Хамелеон", chance = 10, rarity = 3, income = 250, body = C(90, 200, 60), accent = C(255, 220, 60), style = "spikes" },
			{ name = "Тукан", chance = 20, rarity = 3, income = 450, body = C(30, 30, 40), accent = C(255, 150, 30), style = "beak" },
			{ name = "Тигр", chance = 40, rarity = 4, income = 800, body = C(255, 140, 30), accent = C(35, 35, 35), style = "cat", pattern = "stripes" },
			{ name = "Летучая мышь", chance = 100, rarity = 4, income = 2500, body = C(90, 70, 110), accent = C(200, 120, 255), style = "bat" },
			{ name = "Ягуар-дух", chance = 250, rarity = 5, income = 5000, body = C(40, 40, 45), accent = C(255, 220, 60), style = "cat", pattern = "spots", glow = true },
			{ name = "Змей Кетцаль", chance = 2000, rarity = 6, income = 50000, body = C(40, 200, 120), accent = C(255, 80, 200), style = "dragon", glow = true },
		},
	},
	{
		name = "Лавовое яйцо", hp = 12000, respawn = 14, guardianSpeed = 27, color = C(255, 100, 30), spot = C(60, 30, 30),
		pets = {
			{ name = "Лавовый слайм", chance = 2, rarity = 1, income = 200, body = C(255, 110, 30), accent = C(255, 220, 60), style = "round" },
			{ name = "Магма-черепаха", chance = 4, rarity = 2, income = 600, body = C(80, 60, 60), accent = C(255, 120, 30), style = "shell" },
			{ name = "Огненная мышь", chance = 6, rarity = 2, income = 1000, body = C(60, 35, 35), accent = C(255, 90, 20), style = "bat" },
			{ name = "Огненный лис", chance = 10, rarity = 3, income = 2000, body = C(255, 90, 30), accent = C(255, 220, 80), style = "pointy" },
			{ name = "Саламандра", chance = 20, rarity = 3, income = 3500, body = C(255, 70, 40), accent = C(255, 230, 60), style = "frog", pattern = "spots" },
			{ name = "Адская гончая", chance = 40, rarity = 4, income = 7000, body = C(40, 30, 30), accent = C(255, 60, 20), style = "spikes", glow = true },
			{ name = "Магма-бык", chance = 100, rarity = 4, income = 20000, body = C(70, 40, 35), accent = C(255, 150, 40), style = "tusk", glow = true },
			{ name = "Лавовый голем", chance = 250, rarity = 5, income = 40000, body = C(70, 50, 50), accent = C(255, 120, 20), style = "round", pattern = "stripes", glow = true },
			{ name = "Феникс", chance = 2000, rarity = 6, income = 400000, body = C(255, 90, 40), accent = C(255, 220, 60), style = "wings", glow = true },
		},
	},
	{
		name = "Космическое яйцо", hp = 90000, respawn = 18, guardianSpeed = 30, color = C(120, 80, 255), spot = C(150, 240, 255),
		pets = {
			{ name = "Инопланетянин", chance = 2, rarity = 1, income = 1500, body = C(120, 230, 120), accent = C(40, 40, 60), style = "antlers" },
			{ name = "Лунный кролик", chance = 4, rarity = 2, income = 5000, body = C(230, 230, 255), accent = C(180, 180, 255), style = "long" },
			{ name = "Робо-пёс", chance = 6, rarity = 2, income = 9000, body = C(190, 195, 210), accent = C(80, 200, 255), style = "pointy", pattern = "stripes" },
			{ name = "Астро-кот", chance = 10, rarity = 3, income = 18000, body = C(80, 80, 140), accent = C(120, 240, 255), style = "cat" },
			{ name = "Космо-сова", chance = 20, rarity = 3, income = 30000, body = C(70, 60, 130), accent = C(255, 200, 80), style = "beak", pattern = "spots" },
			{ name = "Метеор-ёж", chance = 40, rarity = 4, income = 60000, body = C(90, 70, 140), accent = C(255, 140, 60), style = "spikes", glow = true },
			{ name = "Звёздная мышь", chance = 100, rarity = 4, income = 120000, body = C(40, 30, 80), accent = C(120, 220, 255), style = "bat", glow = true },
			{ name = "Звёздный кит", chance = 250, rarity = 5, income = 250000, body = C(60, 80, 200), accent = C(200, 240, 255), style = "round", pattern = "spots", glow = true },
			{ name = "Галактический дракон", chance = 5000, rarity = 7, income = 5000000, body = C(30, 20, 60), accent = C(255, 120, 255), style = "dragon", glow = true },
		},
	},
	{
		name = "Золотое яйцо", hp = 3000, respawn = 25, guardianSpeed = 28, color = C(255, 200, 40), spot = C(255, 250, 200),
		pets = {
			{ name = "Золотой котик", chance = 3, rarity = 3, income = 40, body = C(255, 210, 70), accent = C(255, 255, 255), style = "cat" },
			{ name = "Золотая лягушка", chance = 5, rarity = 3, income = 70, body = C(255, 200, 40), accent = C(255, 120, 40), style = "frog" },
			{ name = "Солнечный лев", chance = 8, rarity = 4, income = 120, body = C(255, 190, 90), accent = C(230, 110, 30), style = "mane" },
			{ name = "Медовый мишка", chance = 25, rarity = 5, income = 400, body = C(200, 130, 50), accent = C(255, 220, 90), style = "round" },
			{ name = "Золотая сова", chance = 60, rarity = 5, income = 900, body = C(255, 215, 90), accent = C(255, 140, 40), style = "beak", glow = true },
			{ name = "Золотой феникс", chance = 150, rarity = 6, income = 2500, body = C(255, 200, 60), accent = C(255, 120, 40), style = "wings", glow = true },
			{ name = "Король-кот", chance = 600, rarity = 6, income = 8000, body = C(255, 230, 150), accent = C(255, 190, 30), style = "crown", glow = true },
			{ name = "Звёздный дракон", chance = 2000, rarity = 6, income = 30000, body = C(40, 40, 110), accent = C(120, 200, 255), style = "dragon", glow = true },
			{ name = "Бесконечный дракон", chance = 50000, rarity = 7, income = 1000000, body = C(20, 20, 30), accent = C(80, 255, 230), style = "dragon", glow = true },
		},
	},
	{
		name = "Пустынное яйцо", hp = 4000, respawn = 12, guardianSpeed = 25, color = C(235, 195, 110), spot = C(200, 120, 60),
		pets = {
			{ name = "Фенек", chance = 2, rarity = 1, income = 80, body = C(240, 200, 140), accent = C(255, 245, 225), style = "pointy" },
			{ name = "Тушканчик", chance = 4, rarity = 2, income = 250, body = C(215, 170, 110), accent = C(255, 230, 200), style = "long" },
			{ name = "Ящерица", chance = 6, rarity = 2, income = 400, body = C(200, 160, 70), accent = C(120, 90, 40), style = "frog", pattern = "spots" },
			{ name = "Пустынная черепаха", chance = 10, rarity = 3, income = 700, body = C(180, 150, 100), accent = C(140, 100, 60), style = "shell" },
			{ name = "Скорпион", chance = 20, rarity = 3, income = 1200, body = C(60, 45, 40), accent = C(255, 140, 40), style = "spikes" },
			{ name = "Гиена", chance = 40, rarity = 4, income = 2500, body = C(200, 170, 120), accent = C(90, 70, 50), style = "cat", pattern = "spots" },
			{ name = "Верблюжонок", chance = 100, rarity = 4, income = 6000, body = C(215, 165, 100), accent = C(160, 110, 60), style = "mane" },
			{ name = "Кот-сфинкс", chance = 250, rarity = 5, income = 14000, body = C(240, 200, 150), accent = C(255, 200, 40), style = "crown", glow = true },
			{ name = "Песчаный змей", chance = 2000, rarity = 6, income = 120000, body = C(230, 180, 90), accent = C(255, 230, 120), style = "dragon", glow = true },
		},
	},
	{
		name = "Морское яйцо", hp = 8000, respawn = 13, guardianSpeed = 26, color = C(60, 170, 230), spot = C(255, 255, 255),
		pets = {
			{ name = "Рыбка-клоун", chance = 2, rarity = 1, income = 120, body = C(255, 130, 30), accent = C(255, 255, 255), style = "round", pattern = "stripes" },
			{ name = "Краб", chance = 4, rarity = 2, income = 400, body = C(230, 70, 50), accent = C(255, 200, 180), style = "spikes" },
			{ name = "Черепашка", chance = 6, rarity = 2, income = 650, body = C(110, 200, 120), accent = C(70, 140, 90), style = "shell" },
			{ name = "Осьминог", chance = 10, rarity = 3, income = 1100, body = C(200, 90, 200), accent = C(255, 180, 240), style = "round", pattern = "spots" },
			{ name = "Морской конёк", chance = 20, rarity = 3, income = 2000, body = C(255, 200, 60), accent = C(255, 120, 60), style = "horn" },
			{ name = "Акула", chance = 40, rarity = 4, income = 4000, body = C(120, 140, 165), accent = C(240, 245, 250), style = "pointy" },
			{ name = "Дельфин", chance = 100, rarity = 4, income = 10000, body = C(100, 160, 220), accent = C(220, 240, 255), style = "wings" },
			{ name = "Нарвал", chance = 250, rarity = 5, income = 22000, body = C(170, 200, 230), accent = C(120, 240, 255), style = "horn", glow = true },
			{ name = "Левиафан", chance = 2000, rarity = 6, income = 200000, body = C(20, 70, 120), accent = C(80, 255, 230), style = "dragon", glow = true },
		},
	},
	{
		name = "Конфетное яйцо", hp = 30000, respawn = 15, guardianSpeed = 28, color = C(255, 140, 200), spot = C(255, 255, 255),
		pets = {
			{ name = "Мармеладный мишка", chance = 2, rarity = 1, income = 400, body = C(255, 80, 90), accent = C(255, 200, 200), style = "round" },
			{ name = "Зефирный зайка", chance = 4, rarity = 2, income = 1200, body = C(255, 230, 240), accent = C(255, 150, 200), style = "long" },
			{ name = "Леденцовый лис", chance = 6, rarity = 2, income = 2000, body = C(255, 255, 255), accent = C(230, 40, 60), style = "pointy", pattern = "stripes" },
			{ name = "Пончик-кот", chance = 10, rarity = 3, income = 3500, body = C(220, 160, 100), accent = C(255, 120, 200), style = "cat", pattern = "spots" },
			{ name = "Карамельная сова", chance = 20, rarity = 3, income = 6000, body = C(210, 140, 60), accent = C(255, 230, 150), style = "beak", pattern = "stripes" },
			{ name = "Шоколадный олень", chance = 40, rarity = 4, income = 12000, body = C(110, 65, 40), accent = C(255, 240, 220), style = "antlers" },
			{ name = "Жвачный дракончик", chance = 100, rarity = 4, income = 30000, body = C(255, 150, 220), accent = C(150, 230, 255), style = "wings" },
			{ name = "Сахарный единорог", chance = 250, rarity = 5, income = 70000, body = C(255, 245, 255), accent = C(255, 100, 200), style = "horn", glow = true },
			{ name = "Королева сладостей", chance = 2000, rarity = 6, income = 700000, body = C(255, 190, 230), accent = C(255, 230, 80), style = "crown", glow = true },
		},
	},
	{
		name = "Жуткое яйцо", hp = 55000, respawn = 16, guardianSpeed = 29, color = C(110, 60, 150), spot = C(255, 140, 30),
		pets = {
			{ name = "Тыквенный кот", chance = 2, rarity = 1, income = 800, body = C(255, 130, 30), accent = C(60, 120, 40), style = "cat" },
			{ name = "Летучая мышка", chance = 4, rarity = 2, income = 2500, body = C(60, 50, 70), accent = C(255, 140, 40), style = "bat" },
			{ name = "Скелет-пёс", chance = 6, rarity = 2, income = 4000, body = C(40, 40, 45), accent = C(245, 240, 230), style = "pointy", pattern = "stripes" },
			{ name = "Паучок", chance = 10, rarity = 3, income = 7000, body = C(35, 30, 40), accent = C(200, 60, 255), style = "spikes" },
			{ name = "Сова ведьмы", chance = 20, rarity = 3, income = 12000, body = C(90, 70, 110), accent = C(150, 255, 90), style = "beak", pattern = "spots" },
			{ name = "Оборотень", chance = 40, rarity = 4, income = 25000, body = C(110, 100, 105), accent = C(70, 60, 65), style = "mane" },
			{ name = "Призрак", chance = 100, rarity = 4, income = 60000, body = C(240, 245, 255), accent = C(170, 255, 230), style = "wings", glow = true },
			{ name = "Граф Вампир", chance = 250, rarity = 5, income = 140000, body = C(50, 40, 60), accent = C(255, 40, 60), style = "bat", glow = true },
			{ name = "Тыквенный дракон", chance = 2000, rarity = 6, income = 1500000, body = C(255, 120, 20), accent = C(140, 255, 60), style = "dragon", glow = true },
		},
	},
	{
		name = "Небесное яйцо", hp = 70000, respawn = 20, guardianSpeed = 31, color = C(190, 230, 255), spot = C(255, 230, 120),
		pets = {
			{ name = "Облачный барашек", chance = 2, rarity = 1, income = 3000, body = C(250, 250, 255), accent = C(200, 220, 255), style = "round" },
			{ name = "Голубок", chance = 4, rarity = 2, income = 9000, body = C(200, 210, 230), accent = C(255, 200, 80), style = "beak" },
			{ name = "Облачный лис", chance = 6, rarity = 2, income = 15000, body = C(220, 235, 255), accent = C(150, 200, 255), style = "pointy" },
			{ name = "Радужная белка", chance = 10, rarity = 3, income = 30000, body = C(255, 170, 120), accent = C(120, 200, 255), style = "long", pattern = "stripes" },
			{ name = "Солнечная птица", chance = 20, rarity = 3, income = 50000, body = C(255, 210, 70), accent = C(255, 120, 40), style = "beak", glow = true },
			{ name = "Пегас", chance = 40, rarity = 4, income = 100000, body = C(255, 255, 255), accent = C(170, 220, 255), style = "wings" },
			{ name = "Грифон", chance = 100, rarity = 4, income = 220000, body = C(200, 150, 80), accent = C(255, 255, 255), style = "mane", pattern = "spots" },
			{ name = "Ангел-кот", chance = 250, rarity = 5, income = 450000, body = C(255, 250, 240), accent = C(255, 220, 90), style = "crown", glow = true },
			{ name = "Небесный дракон", chance = 5000, rarity = 7, income = 10000000, body = C(240, 250, 255), accent = C(255, 200, 80), style = "dragon", glow = true },
		},
	},
}
local GOLDEN_EGG = 6

-- Локации меняются по кругу каждые BIOME_TIME секунд: вид коридора, частицы, яйцо и его питомцы
local BIOME_TIME = 300
-- 10 локаций сменяют друг друга по кругу. egg — номер яйца в EGGS, decor — номер набора декораций
local BIOMES = {
	{ name = "Лето", egg = 1, decor = 1, icon = "☀️",
		floor = { C(110, 220, 70), C(95, 205, 58) }, clear = { C(255, 150, 215), C(245, 130, 200) }, dirt = { C(150, 100, 60), C(125, 82, 50) },
		top = { C(110, 220, 70), C(95, 205, 58) }, topMat = Enum.Material.Grass, path = { C(235, 205, 150), C(225, 195, 140) },
		leaves = { C(105, 200, 60), C(85, 178, 48), C(130, 210, 70), C(95, 190, 55), C(255, 160, 205), C(118, 205, 64) }, leafMat = Enum.Material.Grass, trunk = C(110, 75, 45),
		water = C(120, 200, 255), waterMat = Enum.Material.Neon, crystals = { C(120, 230, 255), C(255, 130, 220), C(180, 140, 255) },
		flowers = { C(255, 90, 120), C(255, 220, 60), C(160, 120, 255), C(255, 255, 255) }, tuft = C(80, 170, 60), bloom = C(255, 170, 210),
		particle = "leaves" },
	{ name = "Зима", egg = 2, decor = 2, icon = "❄️",
		floor = { C(242, 247, 255), C(226, 236, 250) }, clear = { C(205, 232, 255), C(188, 220, 250) }, dirt = { C(130, 100, 80), C(110, 85, 70) },
		top = { C(250, 252, 255), C(235, 242, 252) }, topMat = Enum.Material.Snow, path = { C(205, 220, 238), C(195, 210, 230) },
		leaves = { C(40, 115, 75), C(55, 135, 88), C(245, 250, 255), C(35, 100, 65) }, leafMat = Enum.Material.Grass, trunk = C(90, 65, 50),
		water = C(175, 228, 255), waterMat = Enum.Material.Ice, crystals = { C(210, 245, 255), C(150, 210, 255) },
		flowers = { C(255, 255, 255), C(185, 225, 255) }, tuft = C(235, 242, 252), bloom = C(235, 245, 255),
		particle = "snow" },
	{ name = "Джунгли", egg = 3, decor = 3, icon = "🌴",
		floor = { C(70, 190, 60), C(58, 168, 50) }, clear = { C(150, 220, 95), C(132, 205, 82) }, dirt = { C(115, 80, 45), C(95, 65, 38) },
		top = { C(55, 175, 45), C(45, 155, 40) }, topMat = Enum.Material.Grass, path = { C(155, 118, 72), C(140, 105, 65) },
		leaves = { C(30, 140, 50), C(70, 190, 45), C(20, 115, 40), C(120, 210, 60) }, leafMat = Enum.Material.Grass, trunk = C(90, 60, 35),
		water = C(40, 205, 175), waterMat = Enum.Material.Neon, crystals = { C(255, 200, 40), C(255, 120, 40) },
		flowers = { C(255, 60, 90), C(255, 160, 0), C(200, 60, 255) }, tuft = C(40, 150, 40), bloom = C(255, 120, 60),
		particle = "leaves" },
	{ name = "Пустыня", egg = 7, decor = 4, icon = "🏜️",
		floor = { C(240, 210, 145), C(228, 196, 130) }, clear = { C(250, 225, 160), C(240, 212, 148) }, dirt = { C(205, 150, 90), C(185, 132, 78) },
		top = { C(245, 215, 150), C(232, 200, 135) }, topMat = Enum.Material.Sand, path = { C(210, 170, 110), C(200, 160, 102) },
		leaves = { C(90, 170, 70), C(120, 190, 80), C(230, 200, 120), C(80, 150, 60) }, leafMat = Enum.Material.Grass, trunk = C(150, 105, 60),
		water = C(70, 200, 220), waterMat = Enum.Material.Glass, crystals = { C(255, 210, 60), C(255, 150, 60) },
		flowers = { C(255, 110, 170), C(255, 200, 60) }, tuft = C(200, 175, 100), bloom = C(255, 160, 80),
		particle = "sand" },
	{ name = "Океан", egg = 8, decor = 5, icon = "🌊",
		floor = { C(235, 220, 170), C(222, 206, 156) }, clear = { C(120, 210, 230), C(100, 195, 220) }, dirt = { C(60, 120, 170), C(45, 100, 150) },
		top = { C(80, 200, 190), C(60, 180, 175) }, topMat = Enum.Material.SmoothPlastic, path = { C(250, 240, 210), C(240, 228, 196) },
		leaves = { C(60, 180, 120), C(255, 120, 160), C(90, 210, 160), C(255, 170, 90) }, leafMat = Enum.Material.Grass, trunk = C(70, 110, 120),
		water = C(60, 190, 255), waterMat = Enum.Material.Glass, crystals = { C(120, 240, 255), C(255, 160, 210) },
		flowers = { C(255, 120, 170), C(255, 220, 100), C(120, 220, 255) }, tuft = C(60, 170, 120), bloom = C(255, 140, 180),
		particle = "bubbles" },
	{ name = "Лава", egg = 4, decor = 6, icon = "🌋",
		floor = { C(150, 110, 95), C(135, 98, 85) }, clear = { C(200, 95, 60), C(185, 85, 55) }, dirt = { C(110, 80, 70), C(95, 68, 60) },
		top = { C(255, 95, 20), C(255, 130, 30) }, topMat = Enum.Material.Neon, path = { C(180, 150, 130), C(170, 140, 120) },
		leaves = { C(160, 132, 120), C(255, 140, 50), C(140, 115, 105), C(255, 100, 40) }, leafMat = Enum.Material.Slate, trunk = C(85, 65, 60),
		water = C(255, 110, 20), waterMat = Enum.Material.Neon, crystals = { C(255, 60, 30), C(255, 160, 40) },
		flowers = { C(255, 80, 20), C(255, 200, 40) }, tuft = C(150, 115, 100), bloom = C(255, 100, 30),
		particle = "embers" },
	{ name = "Конфетная страна", egg = 9, decor = 7, icon = "🍭",
		floor = { C(255, 205, 230), C(255, 190, 220) }, clear = { C(255, 250, 240), C(250, 238, 228) }, dirt = { C(150, 90, 60), C(130, 75, 50) },
		top = { C(255, 150, 200), C(255, 255, 255) }, topMat = Enum.Material.SmoothPlastic, path = { C(255, 240, 190), C(250, 230, 175) },
		leaves = { C(255, 140, 200), C(150, 230, 255), C(255, 230, 120), C(170, 255, 170) }, leafMat = Enum.Material.SmoothPlastic, trunk = C(255, 255, 255),
		water = C(255, 120, 190), waterMat = Enum.Material.Glass, crystals = { C(255, 120, 200), C(120, 220, 255), C(255, 230, 90) },
		flowers = { C(255, 80, 120), C(255, 230, 90), C(120, 220, 255) }, tuft = C(255, 180, 220), bloom = C(255, 220, 240),
		particle = "candy" },
	{ name = "Жуткий лес", egg = 10, decor = 8, icon = "🎃",
		floor = { C(150, 140, 170), C(136, 126, 156) }, clear = { C(155, 125, 185), C(140, 112, 170) }, dirt = { C(115, 100, 115), C(100, 88, 102) },
		top = { C(120, 160, 95), C(105, 145, 85) }, topMat = Enum.Material.Grass, path = { C(175, 165, 160), C(165, 155, 150) },
		leaves = { C(95, 85, 110), C(255, 150, 50), C(140, 110, 170), C(190, 110, 60) }, leafMat = Enum.Material.Grass, trunk = C(95, 80, 90),
		water = C(120, 255, 90), waterMat = Enum.Material.Neon, crystals = { C(180, 80, 255), C(120, 255, 90) },
		flowers = { C(255, 130, 30), C(180, 80, 255) }, tuft = C(110, 140, 90), bloom = C(255, 140, 40),
		particle = "spooky" },
	{ name = "Небесные острова", egg = 11, decor = 10, icon = "☁️",
		floor = { C(245, 250, 255), C(230, 240, 255) }, clear = { C(255, 245, 200), C(250, 235, 185) }, dirt = { C(200, 215, 240), C(185, 200, 230) },
		top = { C(255, 255, 255), C(240, 246, 255) }, topMat = Enum.Material.SmoothPlastic, path = { C(255, 230, 140), C(250, 220, 125) },
		leaves = { C(255, 200, 230), C(200, 240, 255), C(255, 245, 190), C(220, 210, 255) }, leafMat = Enum.Material.SmoothPlastic, trunk = C(220, 200, 170),
		water = C(160, 220, 255), waterMat = Enum.Material.Neon, crystals = { C(255, 230, 120), C(200, 240, 255) },
		flowers = { C(255, 200, 230), C(255, 240, 150), C(190, 230, 255) }, tuft = C(235, 242, 255), bloom = C(255, 230, 245),
		particle = "clouds" },
	{ name = "Космос", egg = 5, decor = 9, icon = "🌌",
		floor = { C(120, 105, 200), C(105, 92, 182) }, clear = { C(170, 130, 235), C(155, 115, 220) }, dirt = { C(110, 100, 175), C(98, 88, 160) },
		top = { C(150, 100, 255), C(110, 200, 255) }, topMat = Enum.Material.Neon, path = { C(165, 165, 215), C(150, 150, 200) },
		leaves = { C(120, 230, 255), C(255, 120, 230), C(180, 140, 255), C(255, 255, 255) }, leafMat = Enum.Material.Neon, trunk = C(120, 120, 170),
		water = C(200, 230, 255), waterMat = Enum.Material.Neon, crystals = { C(120, 240, 255), C(255, 140, 240) },
		flowers = { C(255, 255, 255), C(150, 230, 255) }, tuft = C(170, 150, 240), bloom = C(150, 120, 255),
		particle = "stars" },
}

-- ОРУЖИЕ продаётся в магазине оружия. Урон = урон надетого оружия: им бьют яйца и диких питомцев.
local WEAPONS = {
	{ name = "Деревянный меч", power = 1, price = 0, color = C(170, 120, 75), mat = Enum.Material.Wood },
	{ name = "Каменный меч", power = 3, price = 100, color = C(150, 150, 160), mat = Enum.Material.Slate },
	{ name = "Медный меч", power = 6, price = 400, color = C(215, 125, 70), mat = Enum.Material.Metal },
	{ name = "Железный меч", power = 12, price = 1200, color = C(215, 220, 230), mat = Enum.Material.Metal },
	{ name = "Золотой меч", power = 25, price = 4000, color = C(255, 200, 40), mat = Enum.Material.Foil },
	{ name = "Изумрудный клинок", power = 50, price = 12000, color = C(60, 220, 120), mat = Enum.Material.Glass, gem = true },
	{ name = "Алмазный клинок", power = 100, price = 40000, color = C(110, 230, 255), mat = Enum.Material.Glass, gem = true },
	{ name = "Аметистовый клинок", power = 250, price = 150000, color = C(180, 90, 255), mat = Enum.Material.Glass, gem = true },
	{ name = "Рубиновый клинок", power = 600, price = 600000, color = C(255, 60, 110), mat = Enum.Material.Neon, gem = true },
	{ name = "Лавовый клинок", power = 1500, price = 3000000, color = C(255, 110, 20), mat = Enum.Material.Neon, gem = true, fire = true },
	{ name = "Космический клинок", power = 4000, price = 15000000, color = C(150, 110, 255), mat = Enum.Material.Neon, gem = true, stars = true },
	{ name = "Радужный клинок", power = 10000, price = 80000000, color = C(255, 120, 220), mat = Enum.Material.Neon, gem = true, rainbow = true },
}
-- ТРОСЫ: прочность — самая большая сила броска и рывка, которую трос выдержит. Сильнее — трос рвётся.
-- train — сколько силы даёт один бросок в чучело на базе
local ROPES = {
	{ name = "Верёвочка", limit = 20, price = 0, train = 1, color = C(215, 185, 130) },
	{ name = "Джутовый трос", limit = 45, price = 150, train = 2, color = C(190, 150, 90) },
	{ name = "Крепкий канат", limit = 100, price = 700, train = 3, color = C(160, 110, 60) },
	{ name = "Морской канат", limit = 220, price = 2500, train = 4, color = C(70, 130, 220) },
	{ name = "Стальной трос", limit = 450, price = 9000, train = 6, color = C(170, 180, 195), metal = true },
	{ name = "Золотой трос", limit = 900, price = 30000, train = 8, color = C(255, 205, 50), metal = true },
	{ name = "Алмазный трос", limit = 1600, price = 100000, train = 11, color = C(120, 235, 255), glow = true },
	{ name = "Лазерный трос", limit = 2600, price = 400000, train = 15, color = C(255, 60, 90), glow = true },
	{ name = "Космический трос", limit = 4000, price = 1500000, train = 20, color = C(150, 110, 255), glow = true },
	{ name = "Радужный трос", limit = 6000, price = 6000000, train = 30, color = C(255, 120, 220), glow = true, rainbow = true },
}
-- ПРИМАНКИ: кладёшь в локации — дикие питомцы сбегаются, а из кустов выбегает новый.
-- luck — удача: чем дороже приманка, тем чаще прибегают редкие. Продаются пачкой по 5 штук.
local BAITS = {
	{ name = "Хлебушек", icon = "🍞", price = 5, luck = 1, color = C(225, 170, 95) },
	{ name = "Морковка", icon = "🥕", price = 30, luck = 1.6, color = C(255, 130, 30) },
	{ name = "Яблоко", icon = "🍎", price = 150, luck = 2.3, color = C(230, 40, 50) },
	{ name = "Рыбка", icon = "🐟", price = 600, luck = 3.3, color = C(90, 170, 240) },
	{ name = "Сыр", icon = "🧀", price = 2500, luck = 4.8, color = C(255, 210, 60) },
	{ name = "Тортик", icon = "🍰", price = 10000, luck = 7, color = C(255, 160, 200) },
	{ name = "Золотое яблоко", icon = "🍏", price = 50000, luck = 10, color = C(255, 215, 60), glow = true },
	{ name = "Звёздная конфета", icon = "🍬", price = 250000, luck = 16, color = C(170, 120, 255), glow = true },
}
local BAIT_PACK = 5

for eggIndex, egg in ipairs(EGGS) do
	local total = 0
	for _, pet in ipairs(egg.pets) do total = total + 1 / pet.chance end
	egg.totalWeight = total
	for petIndex, pet in ipairs(egg.pets) do
		pet.weight = 1 / pet.chance
		pet.displayChance = math.max(1, math.floor(total / pet.weight + 0.5))
		pet.eggIndex = eggIndex
		pet.petIndex = petIndex
	end
end


local FONT = Enum.Font.GothamBlack   -- жирный шрифт с кириллицей (у FredokaOne её нет)

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx" }
local function fmt(n)
	n = math.floor(n)
	if n < 1000 then return tostring(n) end
	local i = 1
	while n >= 1000 and i < #SUFFIXES do
		n = n / 1000
		i = i + 1
	end
	local pattern = "%.2f%s"
	if n >= 100 then pattern = "%.0f%s" elseif n >= 10 then pattern = "%.1f%s" end
	return string.format(pattern, n, SUFFIXES[i])
end

---------------------------------------------------------------------
-- REMOTES
---------------------------------------------------------------------
local oldRemotes = ReplicatedStorage:FindFirstChild("EggRemotes")
if oldRemotes then oldRemotes:Destroy() end
local remoteFolder = Instance.new("Folder")
remoteFolder.Name = "EggRemotes"
local remotes = {}
for _, name in ipairs({ "Hit", "BuyPick", "EquipPick", "Drop", "Reveal", "Carry", "Notify", "EggHit", "EggBreak", "Gain", "Upgraded", "Built",
	"Lasso", "BuyRope", "EquipRope", "BuyBait", "SelectBait", "PetHit" }) do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remoteFolder
	remotes[name] = r
end
-- каталог (яйца, питомцы, оружие, тросы, приманки, локации) для меню клиента: JSON в StringValue
do
	local function col(c) return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) } end
	local cat = { eggs = {}, picks = {}, ropes = {}, baits = {}, biomes = {}, rarities = {}, biomeTime = BIOME_TIME, baitPack = BAIT_PACK }
	for _, egg in ipairs(EGGS) do
		local pets = {}
		for _, pet in ipairs(egg.pets) do
			table.insert(pets, { name = pet.name, rarity = pet.rarity, income = pet.income, chance = pet.displayChance,
				body = col(pet.body), accent = col(pet.accent), style = pet.style, pattern = pet.pattern, glow = pet.glow == true })
		end
		table.insert(cat.eggs, { name = egg.name, hp = egg.hp, guardianSpeed = egg.guardianSpeed, color = col(egg.color), pets = pets })
	end
	for _, pick in ipairs(WEAPONS) do
		table.insert(cat.picks, { name = pick.name, power = pick.power, price = pick.price, color = col(pick.color), neon = pick.mat == Enum.Material.Neon,
			mat = pick.mat.Name, gem = pick.gem == true, fire = pick.fire == true, stars = pick.stars == true, rainbow = pick.rainbow == true })
	end
	for _, r in ipairs(ROPES) do
		table.insert(cat.ropes, { name = r.name, limit = r.limit, price = r.price, train = r.train, color = col(r.color), glow = r.glow == true, rainbow = r.rainbow == true })
	end
	for _, b in ipairs(BAITS) do
		table.insert(cat.baits, { name = b.name, icon = b.icon, price = b.price, luck = b.luck, color = col(b.color) })
	end
	for _, b in ipairs(BIOMES) do
		table.insert(cat.biomes, { name = b.name, icon = b.icon, egg = b.egg, particle = b.particle, color = col(b.floor[1]), top = col(b.top[1]) })
	end
	for _, r in ipairs(RARITIES) do table.insert(cat.rarities, { name = r.name, color = col(r.color) }) end
	local value = Instance.new("StringValue")
	value.Name = "Catalog"
	value.Value = HttpService:JSONEncode(cat)
	value.Parent = remoteFolder
end
remoteFolder.Parent = ReplicatedStorage

local function notify(player, text, color)
	remotes.Notify:FireClient(player, text, color or Color3.new(1, 1, 1))
end

---------------------------------------------------------------------
-- ОСВЕЩЕНИЕ (яркий «мультяшный» вид)
---------------------------------------------------------------------
-- Светлая «солнечная» картинка: технология Future, мягкие тени, лёгкая дымка вдали,
-- настоящие облака, свечение и лучи солнца. У каждой локации свой светлый оттенок (LIGHTS ниже).
Lighting.ClockTime = 14
Lighting.GeographicLatitude = 30
Lighting.Brightness = 3.2
Lighting.ExposureCompensation = 0.25
Lighting.Ambient = Color3.fromRGB(120, 120, 130)
Lighting.OutdoorAmbient = Color3.fromRGB(165, 165, 175)
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.35
Lighting.EnvironmentDiffuseScale = 1
Lighting.EnvironmentSpecularScale = 0.8
for _, obj in ipairs(Lighting:GetChildren()) do
	if obj:IsA("PostEffect") or obj:IsA("Atmosphere") or obj:IsA("Sky") then obj:Destroy() end
end
local sky = Instance.new("Sky")
sky.SunAngularSize = 16
sky.MoonAngularSize = 9
sky.CelestialBodiesShown = true
sky.StarCount = 1500
sky.Parent = Lighting
local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.7
bloom.Size = 30
bloom.Threshold = 0.92
bloom.Parent = Lighting
local cc = Instance.new("ColorCorrectionEffect")
cc.Saturation = 0.25
cc.Contrast = 0.04
cc.Brightness = 0.04
cc.Parent = Lighting
local sunRays = Instance.new("SunRaysEffect")
sunRays.Intensity = 0.06
sunRays.Spread = 0.8
sunRays.Parent = Lighting
local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.26
atmosphere.Offset = 0.1
atmosphere.Haze = 0.6
atmosphere.Glare = 0.15
atmosphere.Color = Color3.fromRGB(205, 228, 255)
atmosphere.Decay = Color3.fromRGB(160, 200, 255)
atmosphere.Parent = Lighting
-- объёмные облака Roblox вокруг острова (если вдруг недоступны — просто пропускаем)
local skyClouds
pcall(function()
	local old = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if old then old:Destroy() end
	skyClouds = Instance.new("Clouds")
	skyClouds.Cover = 0.5
	skyClouds.Density = 0.6
	skyClouds.Color = Color3.new(1, 1, 1)
	skyClouds.Parent = workspace.Terrain
end)
-- свет каждой локации: всё остаётся светлым, меняется только оттенок дымки, облаков и время дня
local LIGHTS = {
	{ clock = 14, amb = C(165, 165, 175), atm = C(205, 228, 255), decay = C(160, 200, 255), dens = 0.26, haze = 0.61, cover = 0.5, cloud = C(255, 255, 255), sat = 0.2, bright = 0.04, tint = C(255, 255, 255) },   -- Лето
	{ clock = 13, amb = C(185, 190, 205), atm = C(230, 240, 255), decay = C(190, 215, 255), dens = 0.3, haze = 0.88, cover = 0.6, cloud = C(245, 250, 255), sat = 0.05, bright = 0.07, tint = C(242, 248, 255) },  -- Зима
	{ clock = 13.5, amb = C(160, 172, 158), atm = C(215, 240, 215), decay = C(150, 210, 170), dens = 0.32, haze = 0.77, cover = 0.55, cloud = C(255, 255, 255), sat = 0.25, bright = 0.04, tint = C(246, 255, 242) }, -- Джунгли
	{ clock = 15, amb = C(180, 170, 152), atm = C(255, 235, 200), decay = C(255, 205, 150), dens = 0.3, haze = 0.99, cover = 0.25, cloud = C(255, 245, 230), sat = 0.15, bright = 0.06, tint = C(255, 248, 236) }, -- Пустыня
	{ clock = 14, amb = C(165, 180, 195), atm = C(200, 235, 255), decay = C(140, 200, 255), dens = 0.28, haze = 0.66, cover = 0.45, cloud = C(255, 255, 255), sat = 0.2, bright = 0.05, tint = C(240, 250, 255) },   -- Океан
	{ clock = 16.5, amb = C(180, 152, 142), atm = C(255, 215, 190), decay = C(255, 150, 110), dens = 0.34, haze = 0.88, cover = 0.5, cloud = C(255, 225, 210), sat = 0.2, bright = 0.03, tint = C(255, 240, 232) }, -- Лава
	{ clock = 14, amb = C(185, 170, 185), atm = C(255, 225, 245), decay = C(255, 180, 225), dens = 0.3, haze = 0.83, cover = 0.55, cloud = C(255, 240, 250), sat = 0.22, bright = 0.07, tint = C(255, 245, 252) },  -- Конфетная страна
	{ clock = 17, amb = C(165, 156, 186), atm = C(225, 210, 245), decay = C(180, 150, 230), dens = 0.36, haze = 0.94, cover = 0.7, cloud = C(235, 225, 250), sat = 0.05, bright = 0.03, tint = C(245, 238, 255) },  -- Жуткий лес
	{ clock = 12.5, amb = C(190, 195, 210), atm = C(240, 245, 255), decay = C(200, 220, 255), dens = 0.32, haze = 1.1, cover = 0.75, cloud = C(255, 255, 255), sat = 0.12, bright = 0.09, tint = C(255, 255, 255) }, -- Небесные острова
	{ clock = 15, amb = C(170, 165, 195), atm = C(225, 215, 255), decay = C(170, 160, 255), dens = 0.3, haze = 0.72, cover = 0.35, cloud = C(235, 230, 255), sat = 0.2, bright = 0.04, tint = C(245, 240, 255) },   -- Космос
}
local function applyLight(i, instant)
	local L = LIGHTS[i] or LIGHTS[1]
	local info = TweenInfo.new(instant and 0 or 6, Enum.EasingStyle.Sine)
	game:GetService("TweenService"):Create(Lighting, info, { ClockTime = L.clock, OutdoorAmbient = L.amb }):Play()
	game:GetService("TweenService"):Create(atmosphere, info, { Color = L.atm, Decay = L.decay, Density = L.dens, Haze = L.haze }):Play()
	game:GetService("TweenService"):Create(cc, info, { Saturation = L.sat, Brightness = L.bright, TintColor = L.tint }):Play()
	if skyClouds then
		game:GetService("TweenService"):Create(skyClouds, info, { Cover = L.cover, Color = L.cloud }):Play()
	end
end

---------------------------------------------------------------------
-- ПОСТРОЕНИЕ КАРТЫ
---------------------------------------------------------------------
for _, name in ipairs({ "EggWorld", "Baseplate", "PetDisplays", "CarriedPets" }) do
	local old = workspace:FindFirstChild(name)
	if old then old:Destroy() end
end
for _, obj in ipairs(workspace:GetDescendants()) do
	if obj:IsA("SpawnLocation") then obj.Enabled = false end
end

local MAP = Instance.new("Folder")
MAP.Name = "EggWorld"
MAP.Parent = workspace
local DISPLAYS = Instance.new("Folder")
DISPLAYS.Name = "PetDisplays"
DISPLAYS.Parent = workspace
local CARRIED = Instance.new("Folder")
CARRIED.Name = "CarriedPets"
CARRIED.Parent = workspace

local BUILD_PARENT = nil     -- если задан, новые детали кладутся в эту модель (нужно, чтобы двигать постройку целиком)
local function newPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Plastic
	if props.Shape then p.Shape = props.Shape end
	for key, value in pairs(props) do
		if key ~= "Parent" and key ~= "Shape" then p[key] = value end
	end
	p.Parent = props.Parent or BUILD_PARENT or MAP
	return p
end

-- пол с «пупырышками» (студами), как на классических картах Roblox
local function studs(props)
	props.TopSurface = Enum.SurfaceType.Studs
	props.BottomSurface = Enum.SurfaceType.Inlet
	props.Material = Enum.Material.Plastic
	return newPart(props)
end

local function deco(props)          -- декор: сквозь него можно пройти
	props.CanCollide = false
	local p = newPart(props)
	p.CanTouch = false
	p.CanQuery = false
	return p
end

local function barrier(size, pos)   -- невидимая стена, через которую не вылезти
	local p = newPart({ Name = "Barrier", Size = size, Position = pos, Transparency = 1 })
	p.CanTouch = false
	return p
end

local function billboard(adornee, text, color, size, offset, maxDist)
	local gui = Instance.new("BillboardGui")
	gui.Size = size or UDim2.new(0, 260, 0, 50)
	gui.StudsOffset = offset or Vector3.new(0, 4, 0)
	gui.MaxDistance = maxDist or 150
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = FONT
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(20, 18, 30)
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 215))
	grad.Rotation = 90
	grad.Parent = label
	label.Parent = gui
	gui.Parent = adornee
	return label, gui
end

local rng = Random.new(7)

local GRASS_A = Color3.fromRGB(110, 220, 70)
local GRASS_B = Color3.fromRGB(95, 205, 58)
local DIRT = Color3.fromRGB(150, 100, 60)
local DIRT_DARK = Color3.fromRGB(125, 82, 50)
local BRICK = Color3.fromRGB(170, 95, 70)
local WOOD = Color3.fromRGB(150, 100, 60)


-- детали, которые перекрашиваются при смене локации
local biomeParts = {}
local function reg(role, part, k)
	table.insert(biomeParts, { role = role, part = part, k = k or rng:NextInteger(1, 12) })
	return part
end

-- СПАВН: яркая клетчатая трава со студами; в каждой локации своя (снег зимой, песок в пустыне…)
local plazaRows = math.floor((GATE_Z - BASE_BACK_Z) / 8)
for i = 0, (BASE_HALF_X * 2 + 4) / 8 - 1 do
	for j = 0, plazaRows - 1 do
		local k = ((i + j) % 2 == 0) and 1 or 2
		reg("floor", studs({ Name = "PlazaTile", Size = Vector3.new(8, 0.4, 8), Position = Vector3.new(-BASE_HALF_X - 2 + 8 * (i + 0.5), 0.2, BASE_BACK_Z + 8 * (j + 0.5)),
			Color = (k == 1) and GRASS_A or GRASS_B }), k)
	end
end
local plazaEnd = BASE_BACK_Z + plazaRows * 8
if GATE_Z - plazaEnd > 0.1 then
	reg("floor", studs({ Name = "PlazaApron", Size = Vector3.new(BASE_HALF_X * 2 + 4, 0.4, GATE_Z - plazaEnd), Position = Vector3.new(0, 0.2, (GATE_Z + plazaEnd) / 2), Color = GRASS_B }), 2)
end

-- ПАРЯЩИЙ ОСТРОВ: вся карта висит в небе. Вокруг площади — полоса травы с деревьями,
-- дальше край острова, под ним земляное «дно» уступами и облака
local ISLAND_X = BASE_HALF_X + 14
local ISLAND_BACK = BASE_BACK_Z - 14
local ISLAND_FRONT = FOREST_END + 12
local islandLen = ISLAND_FRONT - ISLAND_BACK
local islandMid = (ISLAND_FRONT + ISLAND_BACK) / 2
reg("top", newPart({ Name = "RimGrass", Size = Vector3.new(ISLAND_X * 2, 0.4, BASE_BACK_Z - ISLAND_BACK), Position = Vector3.new(0, 0.2, (BASE_BACK_Z + ISLAND_BACK) / 2), Color = GRASS_A, Material = Enum.Material.Grass }), 1)
for _, side in ipairs({ -1, 1 }) do
	reg("top", newPart({ Name = "RimGrass", Size = Vector3.new(ISLAND_X - BASE_HALF_X - 2, 0.4, GATE_Z - BASE_BACK_Z), Position = Vector3.new(side * (ISLAND_X + BASE_HALF_X + 2) / 2, 0.2, (GATE_Z + BASE_BACK_Z) / 2), Color = GRASS_A, Material = Enum.Material.Grass }), 1)
end
for layer, info in ipairs({ { inset = 0, h = 14 }, { inset = 12, h = 14 }, { inset = 30, h = 16 }, { inset = 56, h = 14 } }) do
	local top = 0
	for l = 1, layer - 1 do top = top - ({ 14, 14, 16 })[l] end
	if layer == 1 then
		-- верхний слой с вырезом под низину: сзади целиком, по бокам — две полосы, под проходом — тонкая плита
		local back = RAMP_START - ISLAND_BACK
		reg("dirt", newPart({ Name = "IslandBase", Size = Vector3.new(ISLAND_X * 2, info.h, back), Position = Vector3.new(0, top - info.h / 2, ISLAND_BACK + back / 2),
			Color = DIRT, Material = Enum.Material.Ground }), 1)
		local front = ISLAND_FRONT - RAMP_START
		for _, side in ipairs({ -1, 1 }) do
			reg("dirt", newPart({ Name = "IslandBase", Size = Vector3.new(ISLAND_X - FOREST_HALF, info.h, front), Position = Vector3.new(side * (ISLAND_X + FOREST_HALF) / 2, top - info.h / 2, RAMP_START + front / 2),
				Color = DIRT, Material = Enum.Material.Ground }), 1)
		end
		reg("dirt", newPart({ Name = "ValleyBed", Size = Vector3.new(FOREST_HALF * 2, info.h - DROP, front), Position = Vector3.new(0, -DROP - (info.h - DROP) / 2, RAMP_START + front / 2),
			Color = DIRT_DARK, Material = Enum.Material.Ground }), 2)
	else
		reg("dirt", newPart({ Name = "IslandBase", Size = Vector3.new(ISLAND_X * 2 - info.inset * 2, info.h, islandLen - info.inset * 2), Position = Vector3.new(0, top - info.h / 2, islandMid),
			Color = DIRT, Material = Enum.Material.Ground, CanCollide = false }), (layer % 2 == 1) and 1 or 2)
	end
end
-- свисающие камни и корни под островом
for _ = 1, 40 do
	local x = rng:NextNumber(-ISLAND_X + 20, ISLAND_X - 20)
	local z = rng:NextNumber(ISLAND_BACK + 20, ISLAND_FRONT - 20)
	local w = rng:NextNumber(6, 16)
	local h = rng:NextNumber(5, 14)
	reg("dirt", deco({ Name = "IslandRock", Size = Vector3.new(w, h, w * rng:NextNumber(0.7, 1.3)), Position = Vector3.new(x, -44 - h / 2 + 2, z), Color = DIRT_DARK, Material = Enum.Material.Ground }), 2)
end
-- край острова: трава свисает с обрыва зубчиками
local function edgeDrips(a, b, out)
	local len = (b - a).Magnitude
	local u = (b - a).Unit
	local d = 0
	while d < len do
		local w = rng:NextNumber(1.5, 3.5)
		local hang = rng:NextNumber(1, 3.5)
		local pos = a + u * (d + w / 2) + out * 0.3 + Vector3.new(0, -hang / 2 + 0.3, 0)
		local size = (math.abs(u.X) > 0.5) and Vector3.new(w, hang, 0.6) or Vector3.new(0.6, hang, w)
		reg("top", deco({ Name = "EdgeDrip", Size = size, Position = pos, Color = (rng:NextNumber() < 0.5) and GRASS_A or GRASS_B, Material = Enum.Material.Grass }), (rng:NextNumber() < 0.5) and 1 or 2)
		d = d + w + rng:NextNumber(0.3, 2)
	end
end
edgeDrips(Vector3.new(-ISLAND_X, 0, ISLAND_BACK), Vector3.new(ISLAND_X, 0, ISLAND_BACK), Vector3.new(0, 0, -1))
for _, side in ipairs({ -1, 1 }) do
	edgeDrips(Vector3.new(side * ISLAND_X, 0, ISLAND_BACK), Vector3.new(side * ISLAND_X, 0, ISLAND_FRONT), Vector3.new(side, 0, 0))
end
edgeDrips(Vector3.new(-ISLAND_X, 16, ISLAND_FRONT), Vector3.new(ISLAND_X, 16, ISLAND_FRONT), Vector3.new(0, 0, 1))
-- облака: ниже острова и вдали по кругу
local function cloud(pos, size)          -- мягкое облако из частиц дыма (без пластиковых шаров)
	size = math.min(size, 60)
	local holder = deco({ Name = "CloudPuff", Size = Vector3.new(size * 1.6, size * 0.3, size), Position = pos, Transparency = 1 })
	holder.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Name = "CloudPuffs"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.LightEmission = 0.25
	e.LightInfluence = 0.5
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.45), NumberSequenceKeypoint.new(1, size * 0.6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.2), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(18, 26)
	e.Rate = 0.45
	e.Speed = NumberRange.new(0.3, 0.8)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-2, 2)
	e.Parent = holder
end
for _ = 1, 26 do
	cloud(Vector3.new(rng:NextNumber(-320, 320), rng:NextNumber(-75, -45), rng:NextNumber(-250, 480)), rng:NextNumber(26, 48))
end
for a = 0, 330, 30 do
	local ang = math.rad(a + rng:NextNumber(-8, 8))
	cloud(Vector3.new(math.cos(ang) * 420, rng:NextNumber(-20, 25), islandMid + math.sin(ang) * 420), rng:NextNumber(34, 60))
end

-- ПЛАТО по бокам прохода в локацию: высокие земляные стены «каньона», сверху лес
local PLATEAU_TOP = 15.9
local plateauIn = FOREST_HALF + 18
for _, side in ipairs({ -1, 1 }) do
	local w = ISLAND_X - plateauIn
	reg("dirt", newPart({ Name = "Plateau", Size = Vector3.new(w, PLATEAU_TOP, ISLAND_FRONT - GATE_Z), Position = Vector3.new(side * (plateauIn + w / 2), PLATEAU_TOP / 2, (ISLAND_FRONT + GATE_Z) / 2),
		Color = DIRT, Material = Enum.Material.Ground }), 1)
	reg("top", newPart({ Name = "PlateauGrass", Size = Vector3.new(w + 0.2, 0.6, ISLAND_FRONT - GATE_Z + 0.2), Position = Vector3.new(side * (plateauIn + w / 2), PLATEAU_TOP + 0.3, (ISLAND_FRONT + GATE_Z) / 2),
		Color = GRASS_A, Material = Enum.Material.Grass }), 1)
	-- полоски земли потемнее на передней стене (слои грунта)
	for band = 1, 3 do
		reg("dirt", deco({ Name = "PlateauBand", Size = Vector3.new(w + 0.1, 1.2, 0.3), Position = Vector3.new(side * (plateauIn + w / 2), band * 4, GATE_Z - 0.1), Color = DIRT_DARK, Material = Enum.Material.Ground }), 2)
	end
	edgeDrips(Vector3.new(side * (FOREST_HALF + 0.5), PLATEAU_TOP + 0.6, GATE_Z), Vector3.new(side * ISLAND_X, PLATEAU_TOP + 0.6, GATE_Z), Vector3.new(0, 0, -1))
	barrier(Vector3.new(ISLAND_X - FOREST_HALF, 200, 1), Vector3.new(side * (FOREST_HALF + (ISLAND_X - FOREST_HALF) / 2), 100, GATE_Z - 0.5))
end

-- ограда спавна: деревянный заборчик по краю площади (дальше — трава и обрыв в облака)
local function spawnFence(a, b)
	local len = (b - a).Magnitude
	local n = math.max(1, math.floor(len / 6 + 0.5))
	for k = 0, n do
		local p = a:Lerp(b, k / n)
		newPart({ Name = "FencePost", Size = Vector3.new(1, 4, 1), Position = p + Vector3.new(0, 2.4, 0), Color = Color3.fromRGB(140, 92, 55), Material = Enum.Material.Wood })
		deco({ Name = "FenceCap", Size = Vector3.new(1.3, 0.4, 1.3), Position = p + Vector3.new(0, 4.6, 0), Color = Color3.fromRGB(110, 72, 45), Material = Enum.Material.Wood })
	end
	for _, y in ipairs({ 1.8, 3.6 }) do
		deco({ Name = "FenceRail", Size = Vector3.new(0.45, 0.7, len), CFrame = CFrame.lookAt((a + b) / 2 + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0)), Color = Color3.fromRGB(165, 112, 68), Material = Enum.Material.WoodPlanks })
	end
	barrier(Vector3.new(1, 200, len), Vector3.new(0, 0, 0)).CFrame = CFrame.lookAt((a + b) / 2 + Vector3.new(0, 100, 0), b + Vector3.new(0, 100, 0))
end
spawnFence(Vector3.new(-BASE_HALF_X - 2, 0.4, BASE_BACK_Z - 0.6), Vector3.new(BASE_HALF_X + 2, 0.4, BASE_BACK_Z - 0.6))
spawnFence(Vector3.new(-BASE_HALF_X - 2.6, 0.4, BASE_BACK_Z), Vector3.new(-BASE_HALF_X - 2.6, 0.4, GATE_Z))
spawnFence(Vector3.new(BASE_HALF_X + 2.6, 0.4, BASE_BACK_Z), Vector3.new(BASE_HALF_X + 2.6, 0.4, GATE_Z))

-- ДЕРЕВЬЯ ИЗ «ВОКСЕЛЕЙ»: крона собрана из кубиков, верхние слои светлее (на них солнце), нижние темнее.
-- Соседние кубики одного слоя склеиваются в крупные блоки, чтобы деталей было немного.
local CROWNS = { Color3.fromRGB(105, 200, 60), Color3.fromRGB(85, 178, 48), Color3.fromRGB(130, 210, 70), Color3.fromRGB(255, 160, 205), Color3.fromRGB(255, 180, 90) }
local function shadeColor(c, sh)
	if sh >= 0 then return c:Lerp(Color3.new(1, 1, 1), sh) end
	return c:Lerp(Color3.new(0, 0, 0), -sh)
end
local function leafPart(props, themed, k, sh)
	props.Name = "Leaves"
	props.Material = Enum.Material.Grass
	props.Color = shadeColor(props.Color, sh)
	local p = deco(props)
	if themed then table.insert(biomeParts, { role = "vleaf", part = p, k = k, shade = sh }) end
	return p
end
local function voxelBlob(center, V, rx, ry, rz, color, k, themed, bumps)
	for y = -ry, ry do
		local grid = {}
		for x = -rx, rx do
			for z = -rz, rz do
				if (x / (rx + 0.3)) ^ 2 + (y / (ry + 0.35)) ^ 2 + (z / (rz + 0.3)) ^ 2 <= 1 then grid[x * 100 + z] = true end
			end
		end
		local layerShade = (ry > 0) and (y / ry) * 0.14 or 0
		for z = -rz, rz do
			for x = -rx, rx do
				if grid[x * 100 + z] then
					local x2 = x
					while grid[(x2 + 1) * 100 + z] do x2 = x2 + 1 end
					local z2 = z
					local grow = true
					while grow do
						for xx = x, x2 do
							if not grid[xx * 100 + z2 + 1] then grow = false break end
						end
						if grow then z2 = z2 + 1 end
					end
					for xx = x, x2 do
						for zz = z, z2 do grid[xx * 100 + zz] = nil end
					end
					leafPart({ Size = Vector3.new((x2 - x + 1) * V, V, (z2 - z + 1) * V), Position = center + Vector3.new((x + x2) / 2 * V, y * V, (z + z2) / 2 * V), Color = color },
						themed, k, layerShade + rng:NextNumber(-0.04, 0.04))
				end
			end
		end
	end
	-- отдельные кубики торчат из кроны: так силуэт получается «пиксельным»
	for _ = 1, bumps or 0 do
		local th = rng:NextNumber(0, math.pi * 2)
		local ph = rng:NextNumber(-0.4, 1.2)
		local bx = math.floor(math.cos(th) * math.cos(ph) * (rx + 0.6) + 0.5)
		local by = math.floor(math.sin(ph) * (ry + 0.6) + 0.5)
		local bz = math.floor(math.sin(th) * math.cos(ph) * (rz + 0.6) + 0.5)
		local sh = (by > 0) and rng:NextNumber(0.14, 0.22) or rng:NextNumber(-0.14, 0.04)
		leafPart({ Size = Vector3.new(V, V, V), Position = center + Vector3.new(bx * V, by * V, bz * V), Color = color }, themed, k, sh)
	end
end
-- kind: "round" — круглая крона, "pine" — ёлка ступеньками, "dead" — сухое дерево с ветками
local function tree(pos, scale, themed, kind)
	scale = scale or 1
	local V = 1.25 * scale
	kind = kind or ((rng:NextNumber() < 0.3) and "pine" or "round")
	local k = rng:NextInteger(1, 12)
	local color = themed and GRASS_A or CROWNS[rng:NextInteger(1, #CROWNS)]
	local function trunkPart(size, cf, dark)
		local t = deco({ Name = "Trunk", Size = size, CFrame = cf, Color = dark and Color3.fromRGB(80, 62, 50) or Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood })
		if themed and not dark then reg("trunk", t) end
		return t
	end
	if kind == "dead" then
		trunkPart(Vector3.new(1.1 * V, 6 * V, 1.1 * V), CFrame.new(pos + Vector3.new(0, 3 * V, 0)), true)
		for br = 1, 3 do
			local len = rng:NextNumber(2, 3.2) * V
			trunkPart(Vector3.new(0.55 * V, 0.55 * V, len), CFrame.new(pos + Vector3.new(0, (2.5 + br * 1.1) * V, 0)) * CFrame.Angles(0, br * 2.1 + rng:NextNumber(-0.4, 0.4), 0)
				* CFrame.Angles(math.rad(35), 0, 0) * CFrame.new(0, 0, -len / 2), true)
		end
		return
	end
	local trunkH = (kind == "pine") and 3 * V or 4.5 * V
	trunkPart(Vector3.new(1.2 * V, trunkH, 1.2 * V), CFrame.new(pos + Vector3.new(0, trunkH / 2, 0)))
	for r = 1, 3 do          -- корни расходятся от ствола
		trunkPart(Vector3.new(0.6 * V, 0.7 * V, 1.5 * V), CFrame.new(pos + Vector3.new(0, 0.35 * V, 0)) * CFrame.Angles(0, r * 2.09 + rng:NextNumber(-0.5, 0.5), 0) * CFrame.new(0, 0, -0.9 * V))
	end
	if kind == "pine" then
		local y = trunkH - V
		for t, w in ipairs({ 7, 5, 5, 3, 3, 1 }) do
			leafPart({ Size = Vector3.new(w * V, V, w * V), Position = pos + Vector3.new(0, y + V / 2, 0), Color = color }, themed, k, -0.12 + t * 0.045)
			y = y + V
		end
		for _ = 1, 4 do
			local t = rng:NextInteger(1, 3)
			local w = ({ 7, 5, 5 })[t]
			local side = (rng:NextNumber() < 0.5) and -1 or 1
			local off = (rng:NextNumber() < 0.5) and Vector3.new(side * (w + 1) / 2 * V, 0, rng:NextInteger(-1, 1) * V) or Vector3.new(rng:NextInteger(-1, 1) * V, 0, side * (w + 1) / 2 * V)
			leafPart({ Size = Vector3.new(V, V, V), Position = pos + Vector3.new(0, trunkH - V + (t - 0.5) * V, 0) + off, Color = color }, themed, k, -0.08)
		end
	else
		voxelBlob(pos + Vector3.new(0, trunkH + 1.5 * V, 0), V, 3, 2, 3, color, k, themed, 9)
		if rng:NextNumber() < 0.5 then         -- боковая ветка с маленьким пучком листьев
			local a = rng:NextNumber(0, math.pi * 2)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			trunkPart(Vector3.new(0.6 * V, 0.6 * V, 2.6 * V), CFrame.lookAt(pos + Vector3.new(0, trunkH * 0.6, 0) + dir * 1.3 * V, pos + Vector3.new(0, trunkH * 0.6 + 1.2 * V, 0) + dir * 4 * V))
			voxelBlob(pos + Vector3.new(0, trunkH * 0.6 + 1.6 * V, 0) + dir * 3.6 * V, V, 1, 0, 1, color, k, themed, 2)
		end
	end
end
local function bush(pos, scale, themed)
	local V = 1.1 * (scale or 1)
	voxelBlob(pos + Vector3.new(0, V, 0), V, 1, 1, 1, themed and GRASS_A or CROWNS[1], rng:NextInteger(1, 12), themed, 3)
end
local function rockCluster(pos, sc)
	for _ = 1, rng:NextInteger(3, 4) do
		local w = rng:NextNumber(1.2, 2.6) * sc
		local h = rng:NextNumber(0.8, 2.2) * sc
		local g = rng:NextInteger(110, 155)
		deco({ Name = "Rock", Size = Vector3.new(w, h, w * rng:NextNumber(0.8, 1.3)), Position = pos + Vector3.new(rng:NextNumber(-1.4, 1.4) * sc, h / 2, rng:NextNumber(-1.4, 1.4) * sc),
			Color = Color3.fromRGB(g, g, g + 8), Material = Enum.Material.Slate })
	end
end
for x = -ISLAND_X + 6, ISLAND_X - 6, 13 do
	if math.abs(math.abs(x) - 30) > 6 then
		tree(Vector3.new(x + rng:NextNumber(-2, 2), 0.4, ISLAND_BACK + 4), rng:NextNumber(1.1, 1.5), true)
	end
end
for z = BASE_BACK_Z - 6, GATE_Z - 4, 13 do
	tree(Vector3.new(-ISLAND_X + 3.5, 0.4, z), rng:NextNumber(1, 1.4), true)
	tree(Vector3.new(ISLAND_X - 3.5, 0.4, z), rng:NextNumber(1, 1.4), true)
end
-- камни и кусты на траве за забором
for x = -ISLAND_X + 12, ISLAND_X - 12, 21 do
	if math.abs(math.abs(x) - 30) > 7 then
		if rng:NextNumber() < 0.5 then rockCluster(Vector3.new(x, 0.4, ISLAND_BACK + 2.5), rng:NextNumber(0.8, 1.2)) else bush(Vector3.new(x, 0.4, ISLAND_BACK + 2.5), rng:NextNumber(0.9, 1.2), true) end
	end
end
for z = BASE_BACK_Z + 2, GATE_Z - 6, 19 do
	for _, side in ipairs({ -1, 1 }) do
		if rng:NextNumber() < 0.5 then rockCluster(Vector3.new(side * (ISLAND_X - 1.8), 0.4, z), rng:NextNumber(0.7, 1)) else bush(Vector3.new(side * (ISLAND_X - 1.8), 0.4, z), 0.9, true) end
	end
end
-- лес на плато вдоль прохода: деревья, камни и кусты
for _, side in ipairs({ -1, 1 }) do
	for z = GATE_Z + 8, ISLAND_FRONT - 6, 15 do
		for _, x in ipairs({ plateauIn + 9, plateauIn + 25, plateauIn + 42 }) do
			local roll = rng:NextNumber()
			local tp = Vector3.new(side * (x + rng:NextNumber(-4, 4)), PLATEAU_TOP + 0.6, z + rng:NextNumber(-5, 5))
			if roll < 0.7 then
				tree(tp, rng:NextNumber(1.1, 1.6), true)
			elseif roll < 0.78 then
				tree(tp, rng:NextNumber(1, 1.3), true, "dead")
			else
				rockCluster(tp, rng:NextNumber(1.2, 1.9))
			end
			if rng:NextNumber() < 0.35 then bush(tp + Vector3.new(rng:NextNumber(-6, 6), 0, 7), rng:NextNumber(0.8, 1.1), true) end
		end
	end
end

-- ГИРЛЯНДЫ на двух нижних уступах: провисают между точками крепления, цвета лампочек берутся из локации
local function garland(p0, p1)
	local spans = math.max(1, math.floor((p1 - p0).Magnitude / 12 + 0.5))
	for s = 0, spans do          -- столбики с фонариком, между ними провисает гирлянда
		local pp = p0:Lerp(p1, s / spans)
		reg("trunk", newPart({ Name = "GarlandPost", Size = Vector3.new(0.7, pp.Y - 0.4, 0.7), Position = Vector3.new(pp.X, (pp.Y + 0.4) / 2, pp.Z), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood }))
		reg("bulb", deco({ Name = "GarlandBulb", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), Position = pp + Vector3.new(0, 0.5, 0), Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1) }), s)
	end
	for s = 0, spans - 1 do
		local a, b = p0:Lerp(p1, s / spans), p0:Lerp(p1, (s + 1) / spans)
		local prev
		for k = 0, 6 do
			local t = k / 6
			local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * 1.6, 0)
			if prev then
				deco({ Name = "GarlandCord", Size = Vector3.new(0.12, 0.12, (p - prev).Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p), Color = Color3.fromRGB(35, 55, 35) }).CastShadow = false
			end
			if k > 0 and k < 6 then
				local bulb = deco({ Name = "GarlandBulb", Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6), Position = p - Vector3.new(0, 0.32, 0), Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1) })
				bulb.CastShadow = false
				reg("bulb", bulb, s * 5 + k)
			end
			prev = p
		end
	end
end
do
	local bz, sx, gy = BASE_BACK_Z - 2.2, BASE_HALF_X + 4.2, 8
	garland(Vector3.new(-sx, gy, bz), Vector3.new(sx, gy, bz))
	garland(Vector3.new(-sx, gy, bz), Vector3.new(-sx, gy, GATE_Z - 2))
	garland(Vector3.new(sx, gy, bz), Vector3.new(sx, gy, GATE_Z - 2))
end

-- водопады: пруд у забора, ручей бежит к краю острова и срывается вниз, в облака
for _, wx in ipairs({ -30, 30 }) do
	reg("water", deco({ Name = "SpawnFallPool", Size = Vector3.new(7, 0.3, 2.4), Position = Vector3.new(wx, 0.5, BASE_BACK_Z + 1.3), Color = Color3.fromRGB(90, 180, 255), Material = Enum.Material.Glass, Transparency = 0.2 }))
	reg("water", deco({ Name = "SpawnStream", Size = Vector3.new(5, 0.3, BASE_BACK_Z - ISLAND_BACK + 0.6), Position = Vector3.new(wx, 0.5, (BASE_BACK_Z + ISLAND_BACK) / 2 - 0.3), Color = Color3.fromRGB(110, 195, 255), Material = Enum.Material.Glass, Transparency = 0.15 }))
	for _, sx in ipairs({ -3, 3 }) do
		reg("edge", deco({ Name = "StreamStone", Size = Vector3.new(1.2, 0.8, BASE_BACK_Z - ISLAND_BACK), Position = Vector3.new(wx + sx, 0.6, (BASE_BACK_Z + ISLAND_BACK) / 2), Color = Color3.fromRGB(150, 145, 140), Material = Enum.Material.Cobblestone }))
	end
	local fall = reg("water", deco({ Name = "SpawnFall", Size = Vector3.new(5, 48, 0.6), Position = Vector3.new(wx, 0.6 - 24, ISLAND_BACK - 0.4), Color = Color3.fromRGB(120, 200, 255), Material = Enum.Material.Neon, Transparency = 0.25 }))
	local mist = Instance.new("ParticleEmitter")
	mist.Color = ColorSequence.new(Color3.fromRGB(230, 245, 255))
	mist.Size = NumberSequence.new(2, 5)
	mist.Transparency = NumberSequence.new(0.3, 1)
	mist.Rate = 18
	mist.Lifetime = NumberRange.new(1, 1.8)
	mist.Speed = NumberRange.new(3, 6)
	mist.EmissionDirection = Enum.NormalId.Bottom
	mist.Parent = fall
end

-- ПЬЕДЕСТАЛ ТОП-3 перед таблицами лидеров (имена обновляются вместе с таблицами)
local podium = {}
for place, info in ipairs({ { x = 0, h = 4, c = Color3.fromRGB(255, 205, 50) }, { x = -6, h = 3, c = Color3.fromRGB(200, 205, 220) }, { x = 6, h = 2, c = Color3.fromRGB(215, 140, 80) } }) do
	local block = newPart({ Name = "Podium", Size = Vector3.new(5.4, info.h, 5), Position = Vector3.new(info.x, 0.4 + info.h / 2, BASE_BACK_Z + 12), Color = info.c, Material = Enum.Material.SmoothPlastic })
	deco({ Name = "PodiumTrim", Size = Vector3.new(5.6, 0.3, 5.2), Position = Vector3.new(info.x, 0.4 + info.h, BASE_BACK_Z + 12), Color = Color3.new(1, 1, 1) })
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.LightInfluence = 0
	g.Parent = block
	local num = Instance.new("TextLabel")
	num.BackgroundTransparency = 1
	num.Size = UDim2.new(1, 0, 1, 0)
	num.Text = tostring(place)
	num.TextColor3 = Color3.new(1, 1, 1)
	num.Font = FONT
	num.TextScaled = true
	local ns = Instance.new("UIStroke")
	ns.Thickness = 4
	ns.Parent = num
	num.Parent = g
	local star = deco({ Name = "PodiumStar", Size = Vector3.new(1.4, 1.4, 0.4), CFrame = CFrame.new(info.x, 0.4 + info.h + 2.2, BASE_BACK_Z + 12) * CFrame.Angles(0, 0, math.rad(45)), Color = info.c, Material = Enum.Material.Neon })
	podium[place] = billboard(star, place .. " место", Color3.new(1, 1, 1), UDim2.new(0, 200, 0, 40), Vector3.new(0, 2, 0), 90)
end

-- ДАЛЁКИЕ ПАРЯЩИЕ ОСТРОВКИ с деревьями и мельницей (видно со спавна и сверху)
for _, isl in ipairs({ { -230, -120, 40 }, { 210, -60, 34 }, { -170, 330, 46 }, { 250, 300, 30 }, { 0, -260, 52 } }) do
	local x, z, r = isl[1], isl[2], isl[3]
	for k = 0, 2 do
		local w = r * (1 - k * 0.3)
		newPart({ Name = "FarIsland", Size = Vector3.new(w, 9, w), Position = Vector3.new(x, 10.5 - k * 9, z), Color = Color3.fromRGB(165 - k * 15, 110 - k * 8, 60), Material = Enum.Material.Ground, CanCollide = false })
	end
	newPart({ Name = "FarIsland", Size = Vector3.new(r + 0.4, 1.2, r + 0.4), Position = Vector3.new(x, 15.6, z), Color = Color3.fromRGB(95, 200, 60), Material = Enum.Material.Grass, CanCollide = false })
	for t = 1, 4 do
		tree(Vector3.new(x + rng:NextNumber(-r * 0.3, r * 0.3), 16.2, z + rng:NextNumber(-r * 0.3, r * 0.3)), rng:NextNumber(1.3, 2))
	end
end
do -- мельница на ближнем острове
	local mx, mz, top = 210, -60, 16.2
	newPart({ Name = "Windmill", Size = Vector3.new(7, 16, 7), Position = Vector3.new(mx, top + 8, mz), Color = Color3.fromRGB(240, 235, 225), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	newPart({ Name = "WindmillRoof", Size = Vector3.new(8, 4, 8), CFrame = CFrame.new(mx, top + 18, mz) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(200, 60, 50), Material = Enum.Material.Slate, CanCollide = false })
	local hub = CFrame.new(mx - 4, top + 13, mz) * CFrame.Angles(0, math.pi / 2, 0)
	for k = 0, 3 do
		deco({ Name = "WindmillBlade", Size = Vector3.new(1.6, 12, 0.3), CFrame = hub * CFrame.Angles(0, 0, k * math.pi / 2 + 0.3) * CFrame.new(0, 6, 0), Color = Color3.fromRGB(150, 100, 60), Material = Enum.Material.WoodPlanks })
	end
end

-- декор спавна на уступах: свой для каждой локации, неактивные наборы ждут в ServerStorage (наполняется ниже)
local spawnDecor = {}

-- СТЕНДЫ РЕКОРДОВ у безопасной зоны: высокие щиты с цветной светящейся рамкой (3 справа и 3 слева от входа)
local boards = {}
local BOARD_COUNT = 6
do
	local defs = {
		{ "💰 Самые богатые", C(70, 200, 80), 46 }, { "💪 Самые сильные", C(60, 150, 255), 60 }, { "🪢 Поймано питомцев", C(240, 80, 70), 74 },
		{ "📖 Собрано питомцев", C(160, 90, 255), -46 }, { "💎 Самые редкие", C(255, 110, 180), -60 }, { "⏱ Время в игре", C(255, 165, 40), -74 },
	}
	for i, def in ipairs(defs) do
		local color = def[2]
		local base = CFrame.new(def[3], 0.4, GATE_Z - 3.5)
		newPart({ Name = "BoardBase", Size = Vector3.new(13, 1, 3), CFrame = base * CFrame.new(0, 0.5, 0.3), Color = C(125, 125, 135), Material = Enum.Material.Slate })
		for _, lx in ipairs({ -5.4, 5.4 }) do
			newPart({ Name = "BoardLeg", Size = Vector3.new(0.9, 4.2, 0.9), CFrame = base * CFrame.new(lx, 3, 0.4), Color = color:Lerp(Color3.new(0, 0, 0), 0.35), Material = Enum.Material.Metal })
		end
		newPart({ Name = "BoardFrame", Size = Vector3.new(12.6, 15, 0.8), CFrame = base * CFrame.new(0, 12, 0.45), Color = color, Material = Enum.Material.SmoothPlastic })
		deco({ Name = "BoardGlow", Size = Vector3.new(12.9, 0.5, 1), CFrame = base * CFrame.new(0, 19.7, 0.45), Color = color, Material = Enum.Material.Neon })
		deco({ Name = "BoardGlow", Size = Vector3.new(12.9, 0.5, 1), CFrame = base * CFrame.new(0, 4.3, 0.45), Color = color, Material = Enum.Material.Neon })
		local board = newPart({ Name = "Leaderboard", Size = Vector3.new(11.6, 13.8, 0.4), CFrame = base * CFrame.new(0, 12, 0), Color = C(30, 28, 48), Material = Enum.Material.SmoothPlastic })
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 14
		light.Brightness = 1.2
		light.Parent = board
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front           -- лицом к площади (-Z)
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 30
		g.LightInfluence = 0
		g.Parent = board
		local head = Instance.new("Frame")
		head.Size = UDim2.new(1, 0, 0.14, 0)
		head.BackgroundColor3 = color
		head.BorderSizePixel = 0
		head.Parent = g
		local ht = Instance.new("TextLabel")
		ht.BackgroundTransparency = 1
		ht.Size = UDim2.new(0.94, 0, 0.8, 0)
		ht.Position = UDim2.new(0.03, 0, 0.1, 0)
		ht.Text = def[1]
		ht.TextColor3 = Color3.new(1, 1, 1)
		ht.Font = FONT
		ht.TextScaled = true
		local hs = Instance.new("UIStroke")
		hs.Thickness = 3
		hs.Parent = ht
		ht.Parent = head
		local names, values = {}, {}
		for r = 1, 10 do
			local row = Instance.new("Frame")
			row.Position = UDim2.new(0.03, 0, 0.16 + (r - 1) * 0.083, 0)
			row.Size = UDim2.new(0.94, 0, 0.075, 0)
			row.BackgroundColor3 = (r <= 3) and ({ C(255, 205, 50), C(200, 205, 220), C(215, 140, 80) })[r] or Color3.new(1, 1, 1)
			row.BackgroundTransparency = (r <= 3) and 0.55 or ((r % 2 == 0) and 0.92 or 0.85)
			row.BorderSizePixel = 0
			row.Parent = g
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.3, 0)
			corner.Parent = row
			local function cell(x, w, align)
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency = 1
				t.Position = UDim2.new(x, 0, 0.08, 0)
				t.Size = UDim2.new(w, 0, 0.84, 0)
				t.TextXAlignment = align
				t.TextColor3 = Color3.new(1, 1, 1)
				t.Font = FONT
				t.TextScaled = true
				t.Text = ""
				local st = Instance.new("UIStroke")
				st.Thickness = 2
				st.Parent = t
				t.Parent = row
				return t
			end
			names[r] = cell(0.03, 0.55, Enum.TextXAlignment.Left)
			values[r] = cell(0.58, 0.39, Enum.TextXAlignment.Right)
			names[r].Text = r .. ". —"
		end
		boards[i] = { names = names, values = values }
	end
end

-- ИСКОРКИ над площадью и проходом: карта мерцает и «светится»
do
	local function sparkles(size, pos, rate)
		local holder = deco({ Name = "SparkleZone", Size = size, Position = pos, Transparency = 1 })
		local e = Instance.new("ParticleEmitter")
		e.Name = "Sparkles"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 250, 210))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 1.8), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(1.2, 2.4)
		e.Rate = rate
		e.Speed = NumberRange.new(0.2, 0.8)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-60, 60)
		e.Parent = holder
	end
	sparkles(Vector3.new(BASE_HALF_X * 2, 6, GATE_Z - BASE_BACK_Z), Vector3.new(0, 6, (GATE_Z + BASE_BACK_Z) / 2), 14)
	sparkles(Vector3.new(FOREST_HALF * 2, 8, FOREST_END - GATE_Z), Vector3.new(0, 7, (FOREST_END + GATE_Z) / 2), 16)
	for _, side in ipairs({ -1, 1 }) do
		sparkles(Vector3.new(ISLAND_X - FOREST_HALF - 18, 8, FOREST_END - GATE_Z), Vector3.new(side * (FOREST_HALF + 18 + (ISLAND_X - FOREST_HALF - 18) / 2), PLATEAU_TOP + 6, (FOREST_END + GATE_Z) / 2), 8)
	end
end

-- Точка появления (невидимая, игрока сразу переносит на его базу)
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(10, 0.5, 10)
spawn.Position = Vector3.new(0, 0.45, -22)
spawn.Transparency = 1
spawn.Neutral = true
spawn.Duration = 0
spawn.CanCollide = false
spawn.Parent = MAP

-- 3D-МОДЕЛИ ПРЕДМЕТОВ (v16): у каждого оружия, троса и приманки своя форма из деталей —
-- клинки с остриём, кристаллы, изогнутая катана, волнистый фламберг, лава, космос, радуга;
-- мотки тросов из витков с крюками и кристаллами; приманки с листиками, глазками, дырочками.
-- Данные ниже генерирует tools/item_art.py (по ним же рисуется превью).
-- ITEM_ART_BEGIN (generated by tools/item_art.py; do not edit by hand)
-- {shape, size xyz, pos xyz, angles xyz (degrees), colour rgb, material, transparency, name}
local ART = {}
ART.weapons = {
	{
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,110,70,40,"Wood",0,"Handle"},
		{"B",0.42,0.42,0.16,0,0,0.55,0,0,0,235,225,200,"Fabric",0},
		{"B",0.42,0.42,0.16,0,0,0.2,0,0,0,235,225,200,"Fabric",0},
		{"B",0.42,0.42,0.16,0,0,-0.15,0,0,0,235,225,200,"Fabric",0},
		{"B",0.42,0.42,0.16,0,0,-0.5,0,0,0,235,225,200,"Fabric",0},
		{"B",0.55,0.55,0.42,0,0,1.02,0,0,0,150,100,58,"Wood",0},
		{"B",1.9,0.44,0.46,0,0,-1,0,0,0,150,100,58,"WoodPlanks",0},
		{"S",0.15,0.15,0.15,-0.68,-0.23,-1,0,0,0,70,70,75,"Metal",0},
		{"S",0.15,0.15,0.15,-0.68,0.23,-1,0,0,0,70,70,75,"Metal",0},
		{"S",0.15,0.15,0.15,0.68,-0.23,-1,0,0,0,70,70,75,"Metal",0},
		{"S",0.15,0.15,0.15,0.68,0.23,-1,0,0,0,70,70,75,"Metal",0},
		{"B",0.82,0.26,3.9,0,0,-3.15,0,0,0,205,160,100,"Wood",0,"Blade"},
		{"C",0.26,0.82,0.82,0,0,-5.1,0,0,90,205,160,100,"Wood",0},
		{"B",0.06,0.28,3.7,0,0,-3.15,0,0,0,144,112,70,"Wood",0},
		{"B",0.12,0.28,0.5,0.2,0,-2.2,0,30,0,154,120,75,"Wood",0},
		{"S",0.13,0.13,0.13,-0.22,0.12,-1.7,0,0,0,70,70,75,"Metal",0},
		{"S",0.13,0.13,0.13,-0.22,-0.12,-1.7,0,0,0,70,70,75,"Metal",0},
	},
	{
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,95,62,38,"Wood",0,"Handle"},
		{"B",0.44,0.44,0.18,0,0,0.5,0,0,0,90,60,40,"Leather",0},
		{"B",0.44,0.44,0.18,0,0,0.05,0,0,0,90,60,40,"Leather",0},
		{"B",0.44,0.44,0.18,0,0,-0.4,0,0,0,90,60,40,"Leather",0},
		{"S",0.66,0.66,0.66,0,0,1.08,0,0,0,100,102,112,"Slate",0},
		{"B",2.1,0.6,0.62,0,0,-1,0,0,0,100,102,112,"Slate",0},
		{"B",0.62,0.62,0.62,-1.12,0,-1,20,35,15,140,142,152,"Slate",0},
		{"B",0.62,0.62,0.62,1.12,0,-1,20,35,15,140,142,152,"Slate",0},
		{"B",0.95,0.34,3.8,0,0,-3.1,0,0,0,140,142,152,"Slate",0,"Blade"},
		{"B",0.44,0.34,0.44,-0.47,0,-1.9,0,45,0,100,102,112,"Slate",0},
		{"B",0.44,0.34,0.44,0.47,0,-1.5,0,45,0,178,180,190,"Slate",0},
		{"B",0.44,0.34,0.44,-0.47,0,-2.75,0,45,0,178,180,190,"Slate",0},
		{"B",0.44,0.34,0.44,0.47,0,-2.35,0,45,0,100,102,112,"Slate",0},
		{"B",0.44,0.34,0.44,-0.47,0,-3.6,0,45,0,100,102,112,"Slate",0},
		{"B",0.44,0.34,0.44,0.47,0,-3.2,0,45,0,178,180,190,"Slate",0},
		{"B",0.44,0.34,0.44,-0.47,0,-4.45,0,45,0,178,180,190,"Slate",0},
		{"B",0.44,0.34,0.44,0.47,0,-4.05,0,45,0,100,102,112,"Slate",0},
		{"W",0.34,0.475,1,0.237,0,-5.5,0,0,-90,178,180,190,"Slate",0},
		{"W",0.34,0.475,1,-0.237,0,-5.5,0,0,90,178,180,190,"Slate",0},
		{"B",0.05,0.36,0.7,0.12,0,-2.4,0,28,0,60,60,68,"Slate",0},
		{"B",0.05,0.36,0.5,-0.1,0,-3.7,0,-35,0,60,60,68,"Slate",0},
	},
	{
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,85,52,32,"Wood",0,"Handle"},
		{"B",0.44,0.44,0.18,0,0,0.5,0,0,0,120,70,40,"Leather",0},
		{"B",0.44,0.44,0.18,0,0,0.05,0,0,0,120,70,40,"Leather",0},
		{"B",0.44,0.44,0.18,0,0,-0.4,0,0,0,120,70,40,"Leather",0},
		{"S",0.6,0.6,0.6,0,0,1.05,0,0,0,165,85,45,"Metal",0},
		{"B",2.2,0.38,0.44,0,0,-1,0,0,0,165,85,45,"Metal",0},
		{"S",0.52,0.52,0.52,-1.15,0,-1,0,0,0,215,125,70,"Metal",0},
		{"S",0.52,0.52,0.52,1.15,0,-1,0,0,0,215,125,70,"Metal",0},
		{"B",0.74,0.2,4.1,0,0,-3.25,0,0,0,215,125,70,"Metal",0,"Blade"},
		{"B",0.12,0.22,4,-0.37,0,-3.2,0,0,0,245,175,120,"Metal",0},
		{"B",0.12,0.22,4,0.37,0,-3.2,0,0,0,245,175,120,"Metal",0},
		{"B",0.14,0.24,3,0,0,-2.85,0,0,0,165,85,45,"Metal",0},
		{"W",0.2,0.49,1,0.245,0,-5.8,0,0,-90,245,175,120,"Metal",0},
		{"W",0.2,0.49,1,-0.245,0,-5.8,0,0,90,245,175,120,"Metal",0},
		{"S",0.16,0.16,0.16,-0.45,0.2,-1,0,0,0,255,220,150,"Metal",0},
		{"S",0.16,0.16,0.16,0.45,0.2,-1,0,0,0,255,220,150,"Metal",0},
	},
	{
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,55,45,45,"Leather",0,"Handle"},
		{"B",0.42,0.42,0.12,0,0,0.55,0,0,0,70,55,50,"Leather",0},
		{"B",0.2,0.43,0.2,0,0,0.72,0,45,0,135,125,122,"Leather",0},
		{"B",0.42,0.42,0.12,0,0,0.2,0,0,0,70,55,50,"Leather",0},
		{"B",0.2,0.43,0.2,0,0,0.37,0,45,0,135,125,122,"Leather",0},
		{"B",0.42,0.42,0.12,0,0,-0.15,0,0,0,70,55,50,"Leather",0},
		{"B",0.2,0.43,0.2,0,0,0.02,0,45,0,135,125,122,"Leather",0},
		{"B",0.42,0.42,0.12,0,0,-0.5,0,0,0,70,55,50,"Leather",0},
		{"B",0.2,0.43,0.2,0,0,-0.33,0,45,0,135,125,122,"Leather",0},
		{"B",0.5,0.5,0.5,0,0,1.08,0,45,0,130,135,150,"Metal",0},
		{"B",0.62,0.5,0.62,0,0,-1,0,0,0,130,135,150,"Metal",0},
		{"B",1.3,0.38,0.4,-0.85,0,-1.12,0,-15,0,130,135,150,"Metal",0},
		{"B",0.42,0.42,0.42,-1.5,0,-1.3,0,45,0,205,210,222,"Metal",0},
		{"B",1.3,0.38,0.4,0.85,0,-1.12,0,15,0,130,135,150,"Metal",0},
		{"B",0.42,0.42,0.42,1.5,0,-1.3,0,45,0,205,210,222,"Metal",0},
		{"B",1,0.22,4.3,0,0,-3.35,0,0,0,205,210,222,"Metal",0,"Blade"},
		{"B",0.18,0.24,4.2,-0.48,0,-3.3,0,0,0,240,245,255,"Metal",0},
		{"B",0.18,0.24,4.2,0.48,0,-3.3,0,0,0,240,245,255,"Metal",0},
		{"B",0.16,0.25,3.4,0,0,-2.95,0,0,0,130,135,150,"Metal",0},
		{"B",0.84,0.27,0.36,0,0,-1.42,0,0,0,130,135,150,"Metal",0},
		{"W",0.22,0.57,1.2,0.285,0,-6.1,0,0,-90,240,245,255,"Metal",0},
		{"W",0.22,0.57,1.2,-0.285,0,-6.1,0,0,90,240,245,255,"Metal",0},
	},
	{
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,170,30,45,"Fabric",0,"Handle"},
		{"B",0.42,0.42,0.14,0,0,0.55,0,0,0,255,200,40,"Foil",0},
		{"B",0.42,0.42,0.14,0,0,0.05,0,0,0,255,200,40,"Foil",0},
		{"B",0.42,0.42,0.14,0,0,-0.45,0,0,0,255,200,40,"Foil",0},
		{"C",0.2,0.6,0.6,0,0,0.98,0,90,0,215,150,20,"Foil",0},
		{"S",0.5,0.5,0.5,0,0,1.2,0,0,0,255,40,70,"Neon",0},
		{"B",0.72,0.56,0.72,0,0,-1,0,45,0,255,200,40,"Foil",0},
		{"B",0.95,0.38,0.42,-0.75,0,-1.05,0,-18,0,255,200,40,"Foil",0},
		{"B",0.7,0.32,0.36,-1.3,0,-1.42,0,-52,0,215,150,20,"Foil",0},
		{"S",0.42,0.42,0.42,-1.5,0,-1.78,0,0,0,255,236,150,"Foil",0},
		{"B",0.95,0.38,0.42,0.75,0,-1.05,0,18,0,255,200,40,"Foil",0},
		{"B",0.7,0.32,0.36,1.3,0,-1.42,0,52,0,215,150,20,"Foil",0},
		{"S",0.42,0.42,0.42,1.5,0,-1.78,0,0,0,255,236,150,"Foil",0},
		{"S",0.4,0.4,0.4,0,-0.29,-1,0,0,0,255,40,70,"Neon",0},
		{"S",0.4,0.4,0.4,0,0.29,-1,0,0,0,255,40,70,"Neon",0},
		{"B",0.88,0.22,4.4,0,0,-3.4,0,0,0,255,200,40,"Foil",0,"Blade"},
		{"B",0.16,0.24,4.3,-0.45,0,-3.35,0,0,0,255,236,150,"Foil",0},
		{"B",0.16,0.24,4.3,0.45,0,-3.35,0,0,0,255,236,150,"Foil",0},
		{"B",0.12,0.25,3.3,0,0,-3.05,0,0,0,215,150,20,"Foil",0},
		{"W",0.22,0.53,1.1,0.265,0,-6.15,0,0,-90,255,236,150,"Foil",0},
		{"W",0.22,0.53,1.1,-0.265,0,-6.15,0,0,90,255,236,150,"Foil",0},
		{"S",0.24,0.24,0.24,0,-0.12,-1.65,0,0,0,70,170,255,"Neon",0},
		{"S",0.24,0.24,0.24,0,0.12,-1.65,0,0,0,70,170,255,"Neon",0},
	},
	{ fx = "sparkle",
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,55,50,70,"Metal",0,"Handle"},
		{"B",0.44,0.44,0.18,0,0,0.5,0,0,0,36,97,66,"Fabric",0},
		{"B",0.44,0.44,0.18,0,0,0.05,0,0,0,36,97,66,"Fabric",0},
		{"B",0.44,0.44,0.18,0,0,-0.4,0,0,0,36,97,66,"Fabric",0},
		{"B",0.5,0.5,0.5,0,0,1.1,45,45,0,60,220,120,"Glass",0.15},
		{"B",1.9,0.36,0.4,0,0,-1,0,0,0,255,200,60,"Foil",0},
		{"B",0.55,0.55,0.55,0,0,-1,0,45,0,255,200,60,"Foil",0},
		{"B",0.34,0.34,0.8,-1.332,0,-1.103,0,70,45,60,220,120,"Glass",0.15},
		{"W",0.34,0.24,0.4,-1.855,0,-1.421,0,70,-90,170,255,190,"Neon",0},
		{"W",0.34,0.24,0.4,-1.937,0,-1.195,0,70,90,170,255,190,"Neon",0},
		{"B",0.34,0.34,0.8,1.332,0,-1.103,0,-70,45,60,220,120,"Glass",0.15},
		{"W",0.34,0.24,0.4,1.937,0,-1.195,0,-70,-90,170,255,190,"Neon",0},
		{"W",0.34,0.24,0.4,1.855,0,-1.421,0,-70,90,170,255,190,"Neon",0},
		{"B",0.64,0.64,4,0,0,-3.2,0,0,45,60,220,120,"Glass",0.15,"Blade"},
		{"B",0.2,0.2,3.9,0,0,-3.2,0,0,45,170,255,190,"Neon",0},
		{"W",0.3,0.45,1.1,0.225,0,-5.75,0,0,-90,60,220,120,"Glass",0.15},
		{"W",0.3,0.45,1.1,-0.225,0,-5.75,0,0,90,60,220,120,"Glass",0.15},
		{"W",0.3,0.45,1.1,0,0.225,-5.75,0,0,0,60,220,120,"Glass",0.15},
		{"W",0.3,0.45,1.1,0,-0.225,-5.75,0,0,180,60,220,120,"Glass",0.15},
		{"B",0.26,0.26,0.9,0.734,0,-2.501,0,-48,45,109,229,154,"Glass",0.1},
		{"W",0.22,0.18,0.32,1.248,0,-2.842,0,-48,-90,170,255,190,"Neon",0},
		{"W",0.22,0.18,0.32,1.128,0,-2.976,0,-48,90,170,255,190,"Neon",0},
		{"B",0.26,0.26,1,-0.772,0,-3.335,0,48,45,109,229,154,"Glass",0.1},
		{"W",0.22,0.18,0.32,-1.202,0,-3.843,0,48,-90,170,255,190,"Neon",0},
		{"W",0.22,0.18,0.32,-1.322,0,-3.709,0,48,90,170,255,190,"Neon",0},
		{"B",0.26,0.26,0.8,0.697,0,-4.068,0,-48,45,109,229,154,"Glass",0.1},
		{"W",0.22,0.18,0.32,1.174,0,-4.375,0,-48,-90,170,255,190,"Neon",0},
		{"W",0.22,0.18,0.32,1.053,0,-4.509,0,-48,90,170,255,190,"Neon",0},
		{"B",0.26,0.26,0.6,-0.623,0,-1.901,0,48,45,109,229,154,"Glass",0.1},
		{"W",0.22,0.18,0.32,-0.905,0,-2.275,0,48,-90,170,255,190,"Neon",0},
		{"W",0.22,0.18,0.32,-1.025,0,-2.142,0,48,90,170,255,190,"Neon",0},
	},
	{ fx = "sparkle",
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,55,50,70,"Metal",0,"Handle"},
		{"B",0.44,0.44,0.18,0,0,0.5,0,0,0,60,101,120,"Fabric",0},
		{"B",0.44,0.44,0.18,0,0,0.05,0,0,0,60,101,120,"Fabric",0},
		{"B",0.44,0.44,0.18,0,0,-0.4,0,0,0,60,101,120,"Fabric",0},
		{"B",0.5,0.5,0.5,0,0,1.1,45,45,0,120,230,255,"Glass",0.15},
		{"B",1.9,0.36,0.4,0,0,-1,0,0,0,225,235,250,"Metal",0},
		{"B",0.55,0.55,0.55,0,0,-1,0,45,0,225,235,250,"Metal",0},
		{"B",0.34,0.34,0.8,-1.332,0,-1.103,0,70,45,120,230,255,"Glass",0.15},
		{"W",0.34,0.24,0.4,-1.855,0,-1.421,0,70,-90,235,255,255,"Neon",0},
		{"W",0.34,0.24,0.4,-1.937,0,-1.195,0,70,90,235,255,255,"Neon",0},
		{"B",0.34,0.34,0.8,1.332,0,-1.103,0,-70,45,120,230,255,"Glass",0.15},
		{"W",0.34,0.24,0.4,1.937,0,-1.195,0,-70,-90,235,255,255,"Neon",0},
		{"W",0.34,0.24,0.4,1.855,0,-1.421,0,-70,90,235,255,255,"Neon",0},
		{"B",0.84,0.26,4.3,0,0,-3.35,0,0,0,120,230,255,"Glass",0.15,"Blade"},
		{"B",0.42,0.2,4.2,-0.2,0.06,-3.3,0,0,-16,181,241,255,"Glass",0.1},
		{"B",0.08,0.12,4.2,-0.45,0,-3.3,0,0,0,235,255,255,"Neon",0},
		{"B",0.42,0.2,4.2,0.2,0.06,-3.3,0,0,16,181,241,255,"Glass",0.1},
		{"B",0.08,0.12,4.2,0.45,0,-3.3,0,0,0,235,255,255,"Neon",0},
		{"W",0.26,0.49,1.4,0.245,0,-6.2,0,0,-90,120,230,255,"Glass",0.15},
		{"W",0.26,0.49,1.4,-0.245,0,-6.2,0,0,90,120,230,255,"Glass",0.15},
		{"B",0.08,0.3,3.6,0,0,-3.1,0,0,0,235,255,255,"Neon",0},
		{"B",0.26,0.26,1,0.772,0,-2.335,0,-48,45,154,236,255,"Glass",0.1},
		{"W",0.22,0.18,0.32,1.322,0,-2.709,0,-48,-90,235,255,255,"Neon",0},
		{"W",0.22,0.18,0.32,1.202,0,-2.843,0,-48,90,235,255,255,"Neon",0},
		{"B",0.26,0.26,1,-0.772,0,-2.335,0,48,45,154,236,255,"Glass",0.1},
		{"W",0.22,0.18,0.32,-1.202,0,-2.843,0,48,-90,235,255,255,"Neon",0},
		{"W",0.22,0.18,0.32,-1.322,0,-2.709,0,48,90,235,255,255,"Neon",0},
		{"B",0.26,0.26,0.8,0.697,0,-3.868,0,-48,45,154,236,255,"Glass",0.1},
		{"W",0.22,0.18,0.32,1.174,0,-4.175,0,-48,-90,235,255,255,"Neon",0},
		{"W",0.22,0.18,0.32,1.053,0,-4.309,0,-48,90,235,255,255,"Neon",0},
		{"B",0.26,0.26,0.8,-0.697,0,-3.868,0,48,45,154,236,255,"Glass",0.1},
		{"W",0.22,0.18,0.32,-1.053,0,-4.309,0,48,-90,235,255,255,"Neon",0},
		{"W",0.22,0.18,0.32,-1.174,0,-4.175,0,48,90,235,255,255,"Neon",0},
	},
	{ fx = "sparkle",
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,240,235,245,"Fabric",0,"Handle"},
		{"B",0.4,0.4,0.13,0,0,0.6,0,0,45,70,30,110,"Fabric",0},
		{"B",0.4,0.4,0.13,0,0,0.3,0,0,45,70,30,110,"Fabric",0},
		{"B",0.4,0.4,0.13,0,0,0,0,0,45,70,30,110,"Fabric",0},
		{"B",0.4,0.4,0.13,0,0,-0.3,0,0,45,70,30,110,"Fabric",0},
		{"B",0.4,0.4,0.13,0,0,-0.6,0,0,45,70,30,110,"Fabric",0},
		{"C",0.24,0.48,0.48,0,0,0.95,0,90,0,255,200,70,"Foil",0},
		{"C",0.22,1.35,1.35,0,0,-1,0,90,0,60,40,90,"Metal",0},
		{"C",0.24,1,1,0,0,-1,0,90,0,255,200,70,"Foil",0},
		{"B",0.66,0.28,0.3,0,0,-1.28,0,0,0,255,200,70,"Foil",0},
		{"B",0.6,0.18,0.64,0.024,0,-1.499,0,-4.5,0,175,90,255,"Glass",0.1},
		{"B",0.12,0.2,0.64,-0.295,0,-1.524,0,-4.5,0,225,180,255,"Neon",0},
		{"B",0.08,0.2,0.64,0.293,0,-1.478,0,-4.5,0,122,63,178,"Glass",0},
		{"B",0.6,0.18,0.64,0.094,0,-2.094,0,-9,0,175,90,255,"Glass",0.1},
		{"B",0.12,0.2,0.64,-0.222,0,-2.145,0,-9,0,225,180,255,"Neon",0},
		{"B",0.08,0.2,0.64,0.361,0,-2.052,0,-9,0,122,63,178,"Glass",0},
		{"B",0.6,0.18,0.64,0.211,0,-2.682,0,-13.5,0,175,90,255,"Glass",0.1},
		{"B",0.12,0.2,0.64,-0.1,0,-2.757,0,-13.5,0,225,180,255,"Neon",0},
		{"B",0.08,0.2,0.64,0.474,0,-2.619,0,-13.5,0,122,63,178,"Glass",0},
		{"B",0.6,0.18,0.64,0.374,0,-3.26,0,-18,0,175,90,255,"Glass",0.1,"Blade"},
		{"B",0.12,0.2,0.64,0.069,0,-3.358,0,-18,0,225,180,255,"Neon",0},
		{"B",0.08,0.2,0.64,0.63,0,-3.176,0,-18,0,122,63,178,"Glass",0},
		{"B",0.6,0.18,0.64,0.581,0,-3.822,0,-22.5,0,175,90,255,"Glass",0.1},
		{"B",0.12,0.2,0.64,0.286,0,-3.944,0,-22.5,0,225,180,255,"Neon",0},
		{"B",0.08,0.2,0.64,0.831,0,-3.719,0,-22.5,0,122,63,178,"Glass",0},
		{"B",0.6,0.18,0.64,0.832,0,-4.366,0,-27,0,175,90,255,"Glass",0.1},
		{"B",0.12,0.2,0.64,0.547,0,-4.512,0,-27,0,225,180,255,"Neon",0},
		{"B",0.08,0.2,0.64,1.073,0,-4.244,0,-27,0,122,63,178,"Glass",0},
		{"B",0.6,0.18,0.64,1.125,0,-4.89,0,-31.5,0,175,90,255,"Glass",0.1},
		{"B",0.12,0.2,0.64,0.852,0,-5.057,0,-31.5,0,225,180,255,"Neon",0},
		{"B",0.08,0.2,0.64,1.355,0,-4.748,0,-31.5,0,122,63,178,"Glass",0},
		{"W",0.18,0.72,0.9,1.584,0,-5.48,0,-39.5,-90,225,180,255,"Neon",0},
	},
	{ fx = "sparkle",
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,40,30,40,"Metal",0,"Handle"},
		{"B",0.44,0.44,0.18,0,0,0.5,0,0,0,150,20,40,"Fabric",0},
		{"B",0.44,0.44,0.18,0,0,0.05,0,0,0,150,20,40,"Fabric",0},
		{"B",0.44,0.44,0.18,0,0,-0.4,0,0,0,150,20,40,"Fabric",0},
		{"S",0.52,0.52,0.52,0,0,1.12,0,0,0,240,40,70,"Neon",0},
		{"B",0.12,0.12,0.42,0.24,0,1,0,0,0,255,195,60,"Foil",0},
		{"B",0.12,0.12,0.42,0,0.24,1,0,0,0,255,195,60,"Foil",0},
		{"B",0.12,0.12,0.42,-0.24,0,1,0,0,0,255,195,60,"Foil",0},
		{"B",0.12,0.12,0.42,0,-0.24,1,0,0,0,255,195,60,"Foil",0},
		{"B",0.66,0.52,0.66,0,0,-1,0,45,0,60,40,50,"Metal",0},
		{"B",0.8,0.38,0.4,-0.62,0,-1,0,-8,0,60,40,50,"Metal",0},
		{"B",0.6,0.34,0.36,-1.12,0,-1.25,0,-45,0,60,40,50,"Metal",0},
		{"W",0.3,0.18,0.6,-1.21,0,-1.75,0,0,-90,255,195,60,"Foil",0},
		{"W",0.3,0.18,0.6,-1.39,0,-1.75,0,0,90,255,195,60,"Foil",0},
		{"B",0.8,0.38,0.4,0.62,0,-1,0,8,0,60,40,50,"Metal",0},
		{"B",0.6,0.34,0.36,1.12,0,-1.25,0,45,0,60,40,50,"Metal",0},
		{"W",0.3,0.18,0.6,1.39,0,-1.75,0,0,-90,255,195,60,"Foil",0},
		{"W",0.3,0.18,0.6,1.21,0,-1.75,0,0,90,255,195,60,"Foil",0},
		{"S",0.36,0.36,0.36,0,0.22,-1,0,0,0,240,40,70,"Neon",0},
		{"B",0.82,0.22,0.6,0.08,0,-1.5,0,9,0,240,40,70,"Glass",0.1},
		{"B",0.82,0.22,0.6,-0.08,0,-2.02,0,-9,0,240,40,70,"Glass",0.1},
		{"B",0.82,0.22,0.6,0.08,0,-2.54,0,9,0,240,40,70,"Glass",0.1},
		{"B",0.82,0.22,0.6,-0.08,0,-3.06,0,-9,0,240,40,70,"Glass",0.1,"Blade"},
		{"B",0.82,0.22,0.6,0.08,0,-3.58,0,9,0,240,40,70,"Glass",0.1},
		{"B",0.82,0.22,0.6,-0.08,0,-4.1,0,-9,0,240,40,70,"Glass",0.1},
		{"B",0.82,0.22,0.6,0.08,0,-4.62,0,9,0,240,40,70,"Glass",0.1},
		{"B",0.82,0.22,0.6,-0.08,0,-5.14,0,-9,0,240,40,70,"Glass",0.1},
		{"B",0.12,0.25,4,0,0,-3.3,0,0,0,255,150,170,"Neon",0},
		{"W",0.22,0.4,1,0.2,0,-5.92,0,0,-90,240,40,70,"Glass",0.1},
		{"W",0.22,0.4,1,-0.2,0,-5.92,0,0,90,240,40,70,"Glass",0.1},
	},
	{ fx = "fire",
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,38,30,28,"Basalt",0,"Handle"},
		{"B",0.44,0.44,0.18,0,0,0.5,0,0,0,90,40,25,"Leather",0},
		{"B",0.44,0.44,0.18,0,0,0.05,0,0,0,90,40,25,"Leather",0},
		{"B",0.44,0.44,0.18,0,0,-0.4,0,0,0,90,40,25,"Leather",0},
		{"S",0.6,0.6,0.6,0,0,1.1,0,0,0,255,110,20,"Neon",0},
		{"B",2.2,0.56,0.6,0,0,-1,0,0,0,62,48,44,"Basalt",0},
		{"B",0.62,0.62,0.62,-1.2,0.05,-1.05,25,40,10,38,30,28,"Basalt",0},
		{"S",0.28,0.28,0.28,-0.6,0.27,-1,0,0,0,255,110,20,"Neon",0},
		{"B",0.62,0.62,0.62,1.2,0.05,-1.05,25,40,10,38,30,28,"Basalt",0},
		{"S",0.28,0.28,0.28,0.6,0.27,-1,0,0,0,255,110,20,"Neon",0},
		{"B",1.06,0.3,4.3,0,0,-3.35,0,0,0,62,48,44,"Basalt",0,"Blade"},
		{"B",0.07,0.32,4.1,-0.5,0,-3.3,0,0,0,255,110,20,"Neon",0},
		{"B",0.07,0.32,4.1,0.5,0,-3.3,0,0,0,255,110,20,"Neon",0},
		{"B",0.42,0.3,0.42,-0.56,0,-2.12,0,45,0,38,30,28,"Basalt",0},
		{"B",0.42,0.3,0.42,0.56,0,-1.68,0,45,0,38,30,28,"Basalt",0},
		{"B",0.42,0.3,0.42,-0.56,0,-3.02,0,45,0,62,48,44,"Basalt",0},
		{"B",0.42,0.3,0.42,0.56,0,-2.58,0,45,0,62,48,44,"Basalt",0},
		{"B",0.42,0.3,0.42,-0.56,0,-3.92,0,45,0,38,30,28,"Basalt",0},
		{"B",0.42,0.3,0.42,0.56,0,-3.48,0,45,0,38,30,28,"Basalt",0},
		{"B",0.42,0.3,0.42,-0.56,0,-4.82,0,45,0,62,48,44,"Basalt",0},
		{"B",0.42,0.3,0.42,0.56,0,-4.38,0,45,0,62,48,44,"Basalt",0},
		{"B",0.1,0.32,0.706,0.09,0,-1.8,0,-16.7,0,255,110,20,"Neon",0},
		{"B",0.1,0.32,0.854,0.015,0,-2.45,0,25.24,0,255,110,20,"Neon",0},
		{"B",0.1,0.32,0.846,0.005,0,-3.15,0,-23.89,0,255,110,20,"Neon",0},
		{"B",0.1,0.32,0.834,0.02,0,-3.85,0,21.8,0,255,210,90,"Neon",0},
		{"B",0.1,0.32,0.8,-0.035,0,-4.55,0,-13.65,0,255,210,90,"Neon",0},
		{"B",0.08,0.32,0.5,0.3,0,-2.4,0,-40,0,255,110,20,"Neon",0},
		{"B",0.08,0.32,0.45,-0.3,0,-3.9,0,40,0,255,110,20,"Neon",0},
		{"W",0.3,0.53,1.1,0.265,0,-6.05,0,0,-90,62,48,44,"Basalt",0},
		{"W",0.3,0.53,1.1,-0.265,0,-6.05,0,0,90,62,48,44,"Basalt",0},
		{"W",0.32,0.2,0.6,0.1,0,-5.8,0,0,-90,255,110,20,"Neon",0},
		{"W",0.32,0.2,0.6,-0.1,0,-5.8,0,0,90,255,110,20,"Neon",0},
	},
	{ fx = "stars",
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,35,30,70,"Metal",0,"Handle"},
		{"B",0.4,0.4,0.1,0,0,0.5,0,0,0,170,110,255,"Neon",0},
		{"B",0.4,0.4,0.1,0,0,0.05,0,0,0,170,110,255,"Neon",0},
		{"B",0.4,0.4,0.1,0,0,-0.4,0,0,0,170,110,255,"Neon",0},
		{"B",0.72,0.26,0.2,0,0,1.15,0,0,0,255,230,120,"Neon",0},
		{"B",0.72,0.26,0.2,0,0,1.15,0,60,0,255,230,120,"Neon",0},
		{"B",0.72,0.26,0.2,0,0,1.15,-180,60,-180,255,230,120,"Neon",0},
		{"B",0.48,0.36,0.3,-0.929,0,-1.752,0,-78,0,170,110,255,"Foil",0},
		{"B",0.48,0.36,0.3,-0.749,0,-1.365,0,-52,0,95,60,180,"Foil",0},
		{"B",0.48,0.36,0.3,-0.416,0,-1.096,0,-26,0,95,60,180,"Foil",0},
		{"B",0.48,0.36,0.3,0,0,-1,0,0,0,95,60,180,"Foil",0},
		{"B",0.48,0.36,0.3,0.416,0,-1.096,0,26,0,95,60,180,"Foil",0},
		{"B",0.48,0.36,0.3,0.749,0,-1.365,0,52,0,95,60,180,"Foil",0},
		{"B",0.48,0.36,0.3,0.929,0,-1.752,0,78,0,170,110,255,"Foil",0},
		{"S",0.5,0.5,0.5,0,0,-1,0,0,0,255,250,210,"Neon",0},
		{"B",0.9,0.24,4.3,0,0,-3.35,0,0,0,28,20,70,"SmoothPlastic",0,"Blade"},
		{"B",0.12,0.26,4.2,-0.46,0,-3.3,0,0,0,170,110,255,"Neon",0},
		{"B",0.12,0.26,4.2,0.46,0,-3.3,0,0,0,170,110,255,"Neon",0},
		{"W",0.22,0.52,1.3,0.26,0,-6.15,0,0,-90,170,110,255,"Neon",0},
		{"W",0.22,0.52,1.3,-0.26,0,-6.15,0,0,90,170,110,255,"Neon",0},
		{"W",0.26,0.36,0.9,0.18,0,-5.93,0,0,-90,28,20,70,"SmoothPlastic",0},
		{"W",0.26,0.36,0.9,-0.18,0,-5.93,0,0,90,28,20,70,"SmoothPlastic",0},
		{"S",0.16,0.16,0.16,0.18,-0.12,-1.7,0,0,0,255,250,210,"Neon",0},
		{"S",0.16,0.16,0.16,0.18,0.12,-1.7,0,0,0,255,250,210,"Neon",0},
		{"S",0.12,0.12,0.12,-0.2,-0.12,-2.3,0,0,0,255,250,210,"Neon",0},
		{"S",0.12,0.12,0.12,-0.2,0.12,-2.3,0,0,0,255,250,210,"Neon",0},
		{"S",0.2,0.2,0.2,0.05,-0.12,-2.9,0,0,0,255,250,210,"Neon",0},
		{"S",0.2,0.2,0.2,0.05,0.12,-2.9,0,0,0,255,250,210,"Neon",0},
		{"S",0.11,0.11,0.11,0.22,-0.12,-3.5,0,0,0,255,250,210,"Neon",0},
		{"S",0.11,0.11,0.11,0.22,0.12,-3.5,0,0,0,255,250,210,"Neon",0},
		{"S",0.15,0.15,0.15,-0.15,-0.12,-3.9,0,0,0,255,250,210,"Neon",0},
		{"S",0.15,0.15,0.15,-0.15,0.12,-3.9,0,0,0,255,250,210,"Neon",0},
		{"S",0.13,0.13,0.13,0.1,-0.12,-4.6,0,0,0,255,250,210,"Neon",0},
		{"S",0.13,0.13,0.13,0.1,0.12,-4.6,0,0,0,255,250,210,"Neon",0},
		{"S",0.1,0.1,0.1,-0.25,-0.12,-4.9,0,0,0,255,250,210,"Neon",0},
		{"S",0.1,0.1,0.1,-0.25,0.12,-4.9,0,0,0,255,250,210,"Neon",0},
		{"S",0.1,0.1,0.1,0,-0.12,-1.35,0,0,0,255,250,210,"Neon",0},
		{"S",0.1,0.1,0.1,0,0.12,-1.35,0,0,0,255,250,210,"Neon",0},
		{"E",0.36,0.02,0.6,-0.12,-0.122,-2.6,0,30,0,255,110,200,"Neon",0.35},
		{"E",0.36,0.02,0.6,-0.12,0.122,-2.6,0,30,0,255,110,200,"Neon",0.35},
		{"E",0.36,0.02,0.6,0.15,-0.122,-4.1,0,30,0,90,200,255,"Neon",0.35},
		{"E",0.36,0.02,0.6,0.15,0.122,-4.1,0,30,0,90,200,255,"Neon",0.35},
	},
	{ fx = "rainbow",
		{"B",0.36,0.36,1.7,0,0,0,0,0,0,250,250,255,"Foil",0,"Handle"},
		{"B",0.42,0.42,0.14,0,0,0.55,0,0,0,255,70,70,"Neon",0},
		{"B",0.42,0.42,0.14,0,0,0.15,0,0,0,255,160,40,"Neon",0},
		{"B",0.42,0.42,0.14,0,0,-0.25,0,0,0,255,230,60,"Neon",0},
		{"B",0.42,0.42,0.14,0,0,-0.6,0,0,0,80,230,100,"Neon",0},
		{"B",0.8,0.28,0.24,0,0,1.15,0,0,0,255,70,70,"Neon",0},
		{"B",0.8,0.28,0.24,0,0,1.15,0,60,0,255,230,60,"Neon",0},
		{"B",0.8,0.28,0.24,0,0,1.15,-180,60,-180,60,170,255,"Neon",0},
		{"S",0.6,0.6,0.6,0,0,-1,0,0,0,255,255,255,"Neon",0},
		{"B",1.25,0.24,0.32,-0.911,0,-0.892,0,10,0,255,160,40,"Neon",0},
		{"B",1.1,0.24,0.32,-0.789,0,-0.618,0,38,0,80,230,100,"Neon",0},
		{"B",0.95,0.24,0.32,-0.552,0,-0.434,0,66,0,150,90,255,"Neon",0},
		{"B",1.25,0.24,0.32,0.911,0,-0.892,0,-10,0,255,70,70,"Neon",0},
		{"B",1.1,0.24,0.32,0.789,0,-0.618,0,-38,0,255,230,60,"Neon",0},
		{"B",0.95,0.24,0.32,0.552,0,-0.434,0,-66,0,60,170,255,"Neon",0},
		{"B",0.9,0.24,0.72,0,0,-1.55,0,0,0,255,70,70,"Neon",0},
		{"B",0.9,0.24,0.72,0,0,-2.25,0,0,0,255,160,40,"Neon",0},
		{"B",0.9,0.24,0.72,0,0,-2.95,0,0,0,255,230,60,"Neon",0,"Blade"},
		{"B",0.9,0.24,0.72,0,0,-3.65,0,0,0,80,230,100,"Neon",0},
		{"B",0.9,0.24,0.72,0,0,-4.35,0,0,0,60,170,255,"Neon",0},
		{"B",0.9,0.24,0.72,0,0,-5.05,0,0,0,150,90,255,"Neon",0},
		{"B",0.12,0.26,4.3,-0.47,0,-3.3,0,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.26,4.3,0.47,0,-3.3,0,0,0,255,255,255,"Neon",0},
		{"W",0.24,0.53,1.25,0.265,0,-6.035,0,0,-90,255,255,255,"Neon",0},
		{"W",0.24,0.53,1.25,-0.265,0,-6.035,0,0,90,255,255,255,"Neon",0},
		{"W",0.26,0.3,0.7,0.15,0,-5.74,0,0,-90,150,90,255,"Neon",0},
		{"W",0.26,0.3,0.7,-0.15,0,-5.74,0,0,90,150,90,255,"Neon",0},
	},
}
ART.ropes = {
	{ outer = 1.61,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.352,0.21,0.21,-0.097,0.7,0,90,0,90,215,185,130,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,0.631,0.304,115.71,0,90,185,155,100,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,0.436,0.547,141.43,0,90,215,185,130,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,0.156,0.682,167.14,0,90,185,155,100,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,-0.156,0.682,-167.14,0,90,215,185,130,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,-0.436,0.547,-141.43,0,90,185,155,100,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,-0.631,0.304,-115.71,0,90,215,185,130,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,-0.7,0,-90,0,90,185,155,100,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,-0.631,-0.304,-64.29,0,90,215,185,130,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,-0.436,-0.547,-38.57,0,90,185,155,100,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,-0.156,-0.682,-12.86,0,90,215,185,130,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,0.156,-0.682,12.86,0,90,185,155,100,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,0.436,-0.547,38.57,0,90,215,185,130,"Fabric",0},
		{"C",0.352,0.21,0.21,-0.097,0.631,-0.304,64.29,0,90,185,155,100,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,0.697,0.154,99,0,90,215,185,130,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,0.587,0.429,124.71,0,90,185,155,100,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,0.368,0.628,150.43,0,90,215,185,130,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,0.085,0.713,176.14,0,90,185,155,100,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,-0.208,0.667,-158.14,0,90,215,185,130,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,-0.451,0.499,-132.43,0,90,185,155,100,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,-0.597,0.241,-106.71,0,90,215,185,130,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,-0.617,-0.054,-81,0,90,185,155,100,"Fabric",0,"Coil"},
		{"C",0.334,0.21,0.21,0.097,-0.507,-0.329,-55.29,0,90,215,185,130,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,-0.288,-0.528,-29.57,0,90,185,155,100,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,-0.005,-0.613,-3.86,0,90,215,185,130,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,0.288,-0.567,21.86,0,90,185,155,100,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,0.531,-0.399,47.57,0,90,215,185,130,"Fabric",0},
		{"C",0.334,0.21,0.21,0.097,0.677,-0.141,73.29,0,90,185,155,100,"Fabric",0},
		{"C",0.42,0.21,0.21,0.177,-0.775,0.1,0,0,78,215,185,130,"Fabric",0},
		{"C",0.42,0.21,0.21,0.257,-1.155,0.15,0,0,78,215,185,130,"Fabric",0},
		{"S",0.399,0.399,0.399,0.317,-1.275,0.15,0,0,0,185,155,100,"Fabric",0},
	},
	{ outer = 1.76,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.377,0.26,0.26,-0.239,0.75,0,90,0,90,190,150,90,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,0.676,0.325,115.71,0,90,150,112,60,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,0.468,0.586,141.43,0,90,190,150,90,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,0.167,0.731,167.14,0,90,150,112,60,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,-0.167,0.731,-167.14,0,90,190,150,90,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,-0.468,0.586,-141.43,0,90,150,112,60,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,-0.676,0.325,-115.71,0,90,190,150,90,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,-0.75,0,-90,0,90,150,112,60,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,-0.676,-0.325,-64.29,0,90,190,150,90,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,-0.468,-0.586,-38.57,0,90,150,112,60,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,-0.167,-0.731,-12.86,0,90,190,150,90,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,0.167,-0.731,12.86,0,90,150,112,60,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,0.468,-0.586,38.57,0,90,190,150,90,"Fabric",0},
		{"C",0.377,0.26,0.26,-0.239,0.676,-0.325,64.29,0,90,150,112,60,"Fabric",0},
		{"C",0.358,0.26,0.26,0,0.744,0.161,99,0,90,190,150,90,"Fabric",0},
		{"C",0.358,0.26,0.26,0,0.626,0.456,124.71,0,90,150,112,60,"Fabric",0},
		{"C",0.358,0.26,0.26,0,0.392,0.67,150.43,0,90,190,150,90,"Fabric",0},
		{"C",0.358,0.26,0.26,0,0.088,0.761,176.14,0,90,150,112,60,"Fabric",0},
		{"C",0.358,0.26,0.26,0,-0.225,0.711,-158.14,0,90,190,150,90,"Fabric",0},
		{"C",0.358,0.26,0.26,0,-0.486,0.531,-132.43,0,90,150,112,60,"Fabric",0},
		{"C",0.358,0.26,0.26,0,-0.642,0.255,-106.71,0,90,190,150,90,"Fabric",0},
		{"C",0.358,0.26,0.26,0,-0.664,-0.061,-81,0,90,150,112,60,"Fabric",0},
		{"C",0.358,0.26,0.26,0,-0.546,-0.356,-55.29,0,90,190,150,90,"Fabric",0},
		{"C",0.358,0.26,0.26,0,-0.312,-0.57,-29.57,0,90,150,112,60,"Fabric",0},
		{"C",0.358,0.26,0.26,0,-0.008,-0.661,-3.86,0,90,190,150,90,"Fabric",0},
		{"C",0.358,0.26,0.26,0,0.305,-0.611,21.86,0,90,150,112,60,"Fabric",0},
		{"C",0.358,0.26,0.26,0,0.566,-0.431,47.57,0,90,190,150,90,"Fabric",0},
		{"C",0.358,0.26,0.26,0,0.722,-0.155,73.29,0,90,150,112,60,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,0.562,0.309,108,0,90,190,150,90,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,0.408,0.566,133.71,0,90,150,112,60,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,0.157,0.732,159.43,0,90,190,150,90,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,-0.141,0.772,-174.86,0,90,150,112,60,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,-0.426,0.679,-149.14,0,90,190,150,90,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,-0.643,0.472,-123.43,0,90,150,112,60,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,-0.749,0.191,-97.71,0,90,190,150,90,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,-0.722,-0.109,-72,0,90,150,112,60,"Fabric",0,"Coil"},
		{"C",0.339,0.26,0.26,0.239,-0.568,-0.366,-46.29,0,90,190,150,90,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,-0.317,-0.532,-20.57,0,90,150,112,60,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,-0.019,-0.572,5.14,0,90,190,150,90,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,0.266,-0.479,30.86,0,90,150,112,60,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,0.483,-0.272,56.57,0,90,190,150,90,"Fabric",0},
		{"C",0.339,0.26,0.26,0.239,0.589,0.009,82.29,0,90,150,112,60,"Fabric",0},
		{"C",0.42,0.26,0.26,0.319,-0.745,0.1,0,0,78,190,150,90,"Fabric",0},
		{"C",0.42,0.26,0.26,0.399,-1.125,0.15,0,0,78,190,150,90,"Fabric",0},
		{"S",0.468,0.468,0.468,0.459,-1.245,0.15,0,0,0,150,112,60,"Fabric",0},
		{"C",0.838,0.377,0.377,0,0.73,0.05,0,0,0,170,50,40,"Fabric",0},
	},
	{ outer = 1.95,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.402,0.35,0.35,-0.322,0.8,0,90,0,90,205,160,100,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,0.721,0.347,115.71,0,90,150,105,55,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,0.499,0.625,141.43,0,90,205,160,100,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,0.178,0.78,167.14,0,90,150,105,55,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,-0.178,0.78,-167.14,0,90,205,160,100,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,-0.499,0.625,-141.43,0,90,150,105,55,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,-0.721,0.347,-115.71,0,90,205,160,100,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,-0.8,0,-90,0,90,150,105,55,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,-0.721,-0.347,-64.29,0,90,205,160,100,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,-0.499,-0.625,-38.57,0,90,150,105,55,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,-0.178,-0.78,-12.86,0,90,205,160,100,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,0.178,-0.78,12.86,0,90,150,105,55,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,0.499,-0.625,38.57,0,90,205,160,100,"Fabric",0},
		{"C",0.402,0.35,0.35,-0.322,0.721,-0.347,64.29,0,90,150,105,55,"Fabric",0},
		{"C",0.382,0.35,0.35,0,0.791,0.169,99,0,90,205,160,100,"Fabric",0},
		{"C",0.382,0.35,0.35,0,0.665,0.483,124.71,0,90,150,105,55,"Fabric",0},
		{"C",0.382,0.35,0.35,0,0.415,0.711,150.43,0,90,205,160,100,"Fabric",0},
		{"C",0.382,0.35,0.35,0,0.091,0.808,176.14,0,90,150,105,55,"Fabric",0},
		{"C",0.382,0.35,0.35,0,-0.243,0.755,-158.14,0,90,205,160,100,"Fabric",0},
		{"C",0.382,0.35,0.35,0,-0.521,0.563,-132.43,0,90,150,105,55,"Fabric",0},
		{"C",0.382,0.35,0.35,0,-0.688,0.269,-106.71,0,90,205,160,100,"Fabric",0},
		{"C",0.382,0.35,0.35,0,-0.711,-0.069,-81,0,90,150,105,55,"Fabric",0},
		{"C",0.382,0.35,0.35,0,-0.585,-0.383,-55.29,0,90,205,160,100,"Fabric",0},
		{"C",0.382,0.35,0.35,0,-0.335,-0.611,-29.57,0,90,150,105,55,"Fabric",0},
		{"C",0.382,0.35,0.35,0,-0.011,-0.708,-3.86,0,90,205,160,100,"Fabric",0},
		{"C",0.382,0.35,0.35,0,0.323,-0.655,21.86,0,90,150,105,55,"Fabric",0},
		{"C",0.382,0.35,0.35,0,0.601,-0.463,47.57,0,90,205,160,100,"Fabric",0},
		{"C",0.382,0.35,0.35,0,0.768,-0.169,73.29,0,90,150,105,55,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,0.605,0.322,108,0,90,205,160,100,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,0.44,0.598,133.71,0,90,150,105,55,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,0.173,0.774,159.43,0,90,205,160,100,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,-0.145,0.817,-174.86,0,90,150,105,55,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,-0.449,0.718,-149.14,0,90,205,160,100,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,-0.681,0.497,-123.43,0,90,150,105,55,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,-0.793,0.197,-97.71,0,90,205,160,100,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,-0.765,-0.122,-72,0,90,150,105,55,"Fabric",0,"Coil"},
		{"C",0.362,0.35,0.35,0.322,-0.6,-0.398,-46.29,0,90,205,160,100,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,-0.333,-0.574,-20.57,0,90,150,105,55,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,-0.015,-0.617,5.14,0,90,205,160,100,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,0.289,-0.518,30.86,0,90,150,105,55,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,0.521,-0.297,56.57,0,90,205,160,100,"Fabric",0},
		{"C",0.362,0.35,0.35,0.322,0.633,0.003,82.29,0,90,150,105,55,"Fabric",0},
		{"C",0.42,0.35,0.35,0.402,-0.79,0.1,0,0,78,205,160,100,"Fabric",0},
		{"C",0.42,0.35,0.35,0.482,-1.17,0.15,0,0,78,205,160,100,"Fabric",0},
		{"S",0.63,0.63,0.63,0.542,-1.29,0.15,0,0,0,150,105,55,"Fabric",0},
		{"C",1.086,0.507,0.507,0,0.78,0.05,0,0,0,170,50,40,"Fabric",0},
		{"C",1.086,0.507,0.507,0,-0.7,0.1,0,0,0,170,50,40,"Fabric",0},
	},
	{ outer = 1.91,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.402,0.31,0.31,-0.285,0.8,0,90,0,90,60,115,215,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,0.721,0.347,115.71,0,90,240,245,250,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,0.499,0.625,141.43,0,90,60,115,215,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,0.178,0.78,167.14,0,90,240,245,250,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,-0.178,0.78,-167.14,0,90,60,115,215,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,-0.499,0.625,-141.43,0,90,240,245,250,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,-0.721,0.347,-115.71,0,90,60,115,215,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,-0.8,0,-90,0,90,240,245,250,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,-0.721,-0.347,-64.29,0,90,60,115,215,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,-0.499,-0.625,-38.57,0,90,240,245,250,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,-0.178,-0.78,-12.86,0,90,60,115,215,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,0.178,-0.78,12.86,0,90,240,245,250,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,0.499,-0.625,38.57,0,90,60,115,215,"Fabric",0},
		{"C",0.402,0.31,0.31,-0.285,0.721,-0.347,64.29,0,90,240,245,250,"Fabric",0},
		{"C",0.382,0.31,0.31,0,0.791,0.169,99,0,90,60,115,215,"Fabric",0},
		{"C",0.382,0.31,0.31,0,0.665,0.483,124.71,0,90,240,245,250,"Fabric",0},
		{"C",0.382,0.31,0.31,0,0.415,0.711,150.43,0,90,60,115,215,"Fabric",0},
		{"C",0.382,0.31,0.31,0,0.091,0.808,176.14,0,90,240,245,250,"Fabric",0},
		{"C",0.382,0.31,0.31,0,-0.243,0.755,-158.14,0,90,60,115,215,"Fabric",0},
		{"C",0.382,0.31,0.31,0,-0.521,0.563,-132.43,0,90,240,245,250,"Fabric",0},
		{"C",0.382,0.31,0.31,0,-0.688,0.269,-106.71,0,90,60,115,215,"Fabric",0},
		{"C",0.382,0.31,0.31,0,-0.711,-0.069,-81,0,90,240,245,250,"Fabric",0},
		{"C",0.382,0.31,0.31,0,-0.585,-0.383,-55.29,0,90,60,115,215,"Fabric",0},
		{"C",0.382,0.31,0.31,0,-0.335,-0.611,-29.57,0,90,240,245,250,"Fabric",0},
		{"C",0.382,0.31,0.31,0,-0.011,-0.708,-3.86,0,90,60,115,215,"Fabric",0},
		{"C",0.382,0.31,0.31,0,0.323,-0.655,21.86,0,90,240,245,250,"Fabric",0},
		{"C",0.382,0.31,0.31,0,0.601,-0.463,47.57,0,90,60,115,215,"Fabric",0},
		{"C",0.382,0.31,0.31,0,0.768,-0.169,73.29,0,90,240,245,250,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,0.605,0.322,108,0,90,60,115,215,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,0.44,0.598,133.71,0,90,240,245,250,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,0.173,0.774,159.43,0,90,60,115,215,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,-0.145,0.817,-174.86,0,90,240,245,250,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,-0.449,0.718,-149.14,0,90,60,115,215,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,-0.681,0.497,-123.43,0,90,240,245,250,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,-0.793,0.197,-97.71,0,90,60,115,215,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,-0.765,-0.122,-72,0,90,240,245,250,"Fabric",0,"Coil"},
		{"C",0.362,0.31,0.31,0.285,-0.6,-0.398,-46.29,0,90,60,115,215,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,-0.333,-0.574,-20.57,0,90,240,245,250,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,-0.015,-0.617,5.14,0,90,60,115,215,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,0.289,-0.518,30.86,0,90,240,245,250,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,0.521,-0.297,56.57,0,90,60,115,215,"Fabric",0},
		{"C",0.362,0.31,0.31,0.285,0.633,0.003,82.29,0,90,240,245,250,"Fabric",0},
		{"C",0.42,0.31,0.31,0.365,-0.79,0.1,0,0,78,60,115,215,"Fabric",0},
		{"C",0.42,0.31,0.31,0.445,-1.17,0.15,0,0,78,60,115,215,"Fabric",0},
		{"C",0.2,0.08,0.08,0.505,-1.25,0.15,90,0,90,230,180,60,"Foil",0},
		{"C",0.2,0.08,0.08,0.505,-1.32,0.32,135,0,90,230,180,60,"Foil",0},
		{"C",0.2,0.08,0.08,0.505,-1.49,0.39,180,0,90,230,180,60,"Foil",0},
		{"C",0.2,0.08,0.08,0.505,-1.66,0.32,-135,0,90,230,180,60,"Foil",0},
		{"C",0.2,0.08,0.08,0.505,-1.73,0.15,-90,0,90,230,180,60,"Foil",0},
		{"C",0.2,0.08,0.08,0.505,-1.66,-0.02,-45,0,90,230,180,60,"Foil",0},
		{"C",0.2,0.08,0.08,0.505,-1.49,-0.09,0,0,90,230,180,60,"Foil",0},
		{"C",0.2,0.08,0.08,0.505,-1.32,-0.02,45,0,90,230,180,60,"Foil",0},
	},
	{ outer = 1.89,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.402,0.29,0.29,-0.267,0.8,0,90,0,90,175,182,196,"Metal",0},
		{"C",0.402,0.29,0.174,-0.267,0.721,0.347,115.71,0,90,120,126,140,"Metal",0},
		{"C",0.402,0.29,0.29,-0.267,0.499,0.625,141.43,0,90,175,182,196,"Metal",0},
		{"C",0.402,0.29,0.174,-0.267,0.178,0.78,167.14,0,90,120,126,140,"Metal",0},
		{"C",0.402,0.29,0.29,-0.267,-0.178,0.78,-167.14,0,90,175,182,196,"Metal",0},
		{"C",0.402,0.29,0.174,-0.267,-0.499,0.625,-141.43,0,90,120,126,140,"Metal",0},
		{"C",0.402,0.29,0.29,-0.267,-0.721,0.347,-115.71,0,90,175,182,196,"Metal",0},
		{"C",0.402,0.29,0.174,-0.267,-0.8,0,-90,0,90,120,126,140,"Metal",0},
		{"C",0.402,0.29,0.29,-0.267,-0.721,-0.347,-64.29,0,90,175,182,196,"Metal",0},
		{"C",0.402,0.29,0.174,-0.267,-0.499,-0.625,-38.57,0,90,120,126,140,"Metal",0},
		{"C",0.402,0.29,0.29,-0.267,-0.178,-0.78,-12.86,0,90,175,182,196,"Metal",0},
		{"C",0.402,0.29,0.174,-0.267,0.178,-0.78,12.86,0,90,120,126,140,"Metal",0},
		{"C",0.402,0.29,0.29,-0.267,0.499,-0.625,38.57,0,90,175,182,196,"Metal",0},
		{"C",0.402,0.29,0.174,-0.267,0.721,-0.347,64.29,0,90,120,126,140,"Metal",0},
		{"C",0.382,0.29,0.29,0,0.791,0.169,99,0,90,175,182,196,"Metal",0},
		{"C",0.382,0.29,0.174,0,0.665,0.483,124.71,0,90,120,126,140,"Metal",0},
		{"C",0.382,0.29,0.29,0,0.415,0.711,150.43,0,90,175,182,196,"Metal",0},
		{"C",0.382,0.29,0.174,0,0.091,0.808,176.14,0,90,120,126,140,"Metal",0},
		{"C",0.382,0.29,0.29,0,-0.243,0.755,-158.14,0,90,175,182,196,"Metal",0},
		{"C",0.382,0.29,0.174,0,-0.521,0.563,-132.43,0,90,120,126,140,"Metal",0},
		{"C",0.382,0.29,0.29,0,-0.688,0.269,-106.71,0,90,175,182,196,"Metal",0},
		{"C",0.382,0.29,0.174,0,-0.711,-0.069,-81,0,90,120,126,140,"Metal",0},
		{"C",0.382,0.29,0.29,0,-0.585,-0.383,-55.29,0,90,175,182,196,"Metal",0},
		{"C",0.382,0.29,0.174,0,-0.335,-0.611,-29.57,0,90,120,126,140,"Metal",0},
		{"C",0.382,0.29,0.29,0,-0.011,-0.708,-3.86,0,90,175,182,196,"Metal",0},
		{"C",0.382,0.29,0.174,0,0.323,-0.655,21.86,0,90,120,126,140,"Metal",0},
		{"C",0.382,0.29,0.29,0,0.601,-0.463,47.57,0,90,175,182,196,"Metal",0},
		{"C",0.382,0.29,0.174,0,0.768,-0.169,73.29,0,90,120,126,140,"Metal",0},
		{"C",0.362,0.29,0.29,0.267,0.605,0.322,108,0,90,175,182,196,"Metal",0},
		{"C",0.362,0.29,0.174,0.267,0.44,0.598,133.71,0,90,120,126,140,"Metal",0},
		{"C",0.362,0.29,0.29,0.267,0.173,0.774,159.43,0,90,175,182,196,"Metal",0},
		{"C",0.362,0.29,0.174,0.267,-0.145,0.817,-174.86,0,90,120,126,140,"Metal",0},
		{"C",0.362,0.29,0.29,0.267,-0.449,0.718,-149.14,0,90,175,182,196,"Metal",0},
		{"C",0.362,0.29,0.174,0.267,-0.681,0.497,-123.43,0,90,120,126,140,"Metal",0},
		{"C",0.362,0.29,0.29,0.267,-0.793,0.197,-97.71,0,90,175,182,196,"Metal",0},
		{"C",0.362,0.29,0.174,0.267,-0.765,-0.122,-72,0,90,120,126,140,"Metal",0,"Coil"},
		{"C",0.362,0.29,0.29,0.267,-0.6,-0.398,-46.29,0,90,175,182,196,"Metal",0},
		{"C",0.362,0.29,0.174,0.267,-0.333,-0.574,-20.57,0,90,120,126,140,"Metal",0},
		{"C",0.362,0.29,0.29,0.267,-0.015,-0.617,5.14,0,90,175,182,196,"Metal",0},
		{"C",0.362,0.29,0.174,0.267,0.289,-0.518,30.86,0,90,120,126,140,"Metal",0},
		{"C",0.362,0.29,0.29,0.267,0.521,-0.297,56.57,0,90,175,182,196,"Metal",0},
		{"C",0.362,0.29,0.174,0.267,0.633,0.003,82.29,0,90,120,126,140,"Metal",0},
		{"C",0.42,0.29,0.29,0.347,-0.79,0.1,0,0,78,175,182,196,"Metal",0},
		{"C",0.42,0.29,0.29,0.427,-1.17,0.15,0,0,78,175,182,196,"Metal",0},
		{"B",0.16,0.5,0.16,0.487,-1.39,0.15,0,0,0,110,115,130,"Metal",0},
		{"B",0.16,0.16,0.5,0.487,-1.64,-0.02,0,0,0,110,115,130,"Metal",0},
		{"B",0.16,0.32,0.16,0.487,-1.51,-0.22,0,0,0,110,115,130,"Metal",0},
		{"W",0.16,0.08,0.2,0.527,-1.51,-0.22,-90,0,-90,154,157,168,"Metal",0},
		{"W",0.16,0.08,0.2,0.447,-1.51,-0.22,-90,0,90,154,157,168,"Metal",0},
	},
	{ outer = 1.95,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.412,0.31,0.31,-0.285,0.82,0,90,0,90,255,200,45,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,0.739,0.356,115.71,0,90,255,236,150,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,0.511,0.641,141.43,0,90,255,200,45,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,0.182,0.799,167.14,0,90,255,236,150,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,-0.182,0.799,-167.14,0,90,255,200,45,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,-0.511,0.641,-141.43,0,90,255,236,150,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,-0.739,0.356,-115.71,0,90,255,200,45,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,-0.82,0,-90,0,90,255,236,150,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,-0.739,-0.356,-64.29,0,90,255,200,45,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,-0.511,-0.641,-38.57,0,90,255,236,150,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,-0.182,-0.799,-12.86,0,90,255,200,45,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,0.182,-0.799,12.86,0,90,255,236,150,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,0.511,-0.641,38.57,0,90,255,200,45,"Foil",0},
		{"C",0.412,0.31,0.31,-0.285,0.739,-0.356,64.29,0,90,255,236,150,"Foil",0},
		{"C",0.392,0.31,0.31,0,0.809,0.172,99,0,90,255,200,45,"Foil",0},
		{"C",0.392,0.31,0.31,0,0.68,0.494,124.71,0,90,255,236,150,"Foil",0},
		{"C",0.392,0.31,0.31,0,0.424,0.728,150.43,0,90,255,200,45,"Foil",0},
		{"C",0.392,0.31,0.31,0,0.092,0.827,176.14,0,90,255,236,150,"Foil",0},
		{"C",0.392,0.31,0.31,0,-0.25,0.773,-158.14,0,90,255,200,45,"Foil",0},
		{"C",0.392,0.31,0.31,0,-0.535,0.576,-132.43,0,90,255,236,150,"Foil",0},
		{"C",0.392,0.31,0.31,0,-0.706,0.274,-106.71,0,90,255,200,45,"Foil",0},
		{"C",0.392,0.31,0.31,0,-0.729,-0.072,-81,0,90,255,236,150,"Foil",0},
		{"C",0.392,0.31,0.31,0,-0.6,-0.394,-55.29,0,90,255,200,45,"Foil",0},
		{"C",0.392,0.31,0.31,0,-0.344,-0.628,-29.57,0,90,255,236,150,"Foil",0},
		{"C",0.392,0.31,0.31,0,-0.012,-0.727,-3.86,0,90,255,200,45,"Foil",0},
		{"C",0.392,0.31,0.31,0,0.33,-0.673,21.86,0,90,255,236,150,"Foil",0},
		{"C",0.392,0.31,0.31,0,0.615,-0.476,47.57,0,90,255,200,45,"Foil",0},
		{"C",0.392,0.31,0.31,0,0.786,-0.174,73.29,0,90,255,236,150,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,0.622,0.328,108,0,90,255,200,45,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,0.453,0.61,133.71,0,90,255,236,150,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,0.179,0.791,159.43,0,90,255,200,45,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,-0.146,0.835,-174.86,0,90,255,236,150,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,-0.459,0.734,-149.14,0,90,255,200,45,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,-0.696,0.507,-123.43,0,90,255,236,150,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,-0.811,0.199,-97.71,0,90,255,200,45,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,-0.782,-0.128,-72,0,90,255,236,150,"Foil",0,"Coil"},
		{"C",0.371,0.31,0.31,0.285,-0.613,-0.41,-46.29,0,90,255,200,45,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,-0.339,-0.591,-20.57,0,90,255,236,150,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,-0.014,-0.635,5.14,0,90,255,200,45,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,0.299,-0.534,30.86,0,90,255,236,150,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,0.536,-0.307,56.57,0,90,255,200,45,"Foil",0},
		{"C",0.371,0.31,0.31,0.285,0.651,0.001,82.29,0,90,255,236,150,"Foil",0},
		{"C",0.42,0.31,0.31,0.365,-0.808,0.1,0,0,78,255,200,45,"Foil",0},
		{"C",0.42,0.31,0.31,0.445,-1.188,0.15,0,0,78,255,200,45,"Foil",0},
		{"B",0.16,0.5,0.16,0.505,-1.408,0.15,0,0,0,255,215,80,"Foil",0},
		{"B",0.16,0.16,0.5,0.505,-1.658,-0.02,0,0,0,255,215,80,"Foil",0},
		{"B",0.16,0.32,0.16,0.505,-1.528,-0.22,0,0,0,255,215,80,"Foil",0},
		{"W",0.16,0.08,0.2,0.545,-1.528,-0.22,-90,0,-90,255,227,132,"Foil",0},
		{"W",0.16,0.08,0.2,0.465,-1.528,-0.22,-90,0,90,255,227,132,"Foil",0},
		{"S",0.26,0.26,0.26,0.505,-1.088,0.15,0,0,0,255,40,70,"Neon",0},
	},
	{ fx = "glow", outer = 1.95,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.412,0.31,0.31,-0.285,0.82,0,90,0,90,120,235,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,0.739,0.356,115.71,0,90,230,255,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,0.511,0.641,141.43,0,90,120,235,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,0.182,0.799,167.14,0,90,230,255,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,-0.182,0.799,-167.14,0,90,120,235,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,-0.511,0.641,-141.43,0,90,230,255,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,-0.739,0.356,-115.71,0,90,120,235,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,-0.82,0,-90,0,90,230,255,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,-0.739,-0.356,-64.29,0,90,120,235,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,-0.511,-0.641,-38.57,0,90,230,255,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,-0.182,-0.799,-12.86,0,90,120,235,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,0.182,-0.799,12.86,0,90,230,255,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,0.511,-0.641,38.57,0,90,120,235,255,"Glass",0.1},
		{"C",0.412,0.31,0.31,-0.285,0.739,-0.356,64.29,0,90,230,255,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,0.809,0.172,99,0,90,120,235,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,0.68,0.494,124.71,0,90,230,255,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,0.424,0.728,150.43,0,90,120,235,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,0.092,0.827,176.14,0,90,230,255,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,-0.25,0.773,-158.14,0,90,120,235,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,-0.535,0.576,-132.43,0,90,230,255,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,-0.706,0.274,-106.71,0,90,120,235,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,-0.729,-0.072,-81,0,90,230,255,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,-0.6,-0.394,-55.29,0,90,120,235,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,-0.344,-0.628,-29.57,0,90,230,255,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,-0.012,-0.727,-3.86,0,90,120,235,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,0.33,-0.673,21.86,0,90,230,255,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,0.615,-0.476,47.57,0,90,120,235,255,"Glass",0.1},
		{"C",0.392,0.31,0.31,0,0.786,-0.174,73.29,0,90,230,255,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,0.622,0.328,108,0,90,120,235,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,0.453,0.61,133.71,0,90,230,255,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,0.179,0.791,159.43,0,90,120,235,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,-0.146,0.835,-174.86,0,90,230,255,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,-0.459,0.734,-149.14,0,90,120,235,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,-0.696,0.507,-123.43,0,90,230,255,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,-0.811,0.199,-97.71,0,90,120,235,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,-0.782,-0.128,-72,0,90,230,255,255,"Glass",0.1,"Coil"},
		{"C",0.371,0.31,0.31,0.285,-0.613,-0.41,-46.29,0,90,120,235,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,-0.339,-0.591,-20.57,0,90,230,255,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,-0.014,-0.635,5.14,0,90,120,235,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,0.299,-0.534,30.86,0,90,230,255,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,0.536,-0.307,56.57,0,90,120,235,255,"Glass",0.1},
		{"C",0.371,0.31,0.31,0.285,0.651,0.001,82.29,0,90,230,255,255,"Glass",0.1},
		{"C",0.42,0.31,0.31,0.365,-0.808,0.1,0,0,78,120,235,255,"Glass",0},
		{"C",0.42,0.31,0.31,0.445,-1.188,0.15,0,0,78,120,235,255,"Glass",0},
		{"B",0.38,0.38,0.38,0.505,-1.458,0.15,45,0,45,190,250,255,"Neon",0},
		{"B",0.5,0.5,0.5,0.505,-1.458,0.15,45,0,45,120,235,255,"Glass",0.4},
	},
	{ fx = "glow", outer = 1.9,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.412,0.13,0.13,-0.12,0.82,0,90,0,90,255,50,80,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,0.82,0,90,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,0.739,0.356,115.71,0,90,255,235,240,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,0.739,0.356,115.71,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,0.511,0.641,141.43,0,90,255,50,80,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,0.511,0.641,141.43,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,0.182,0.799,167.14,0,90,255,235,240,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,0.182,0.799,167.14,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,-0.182,0.799,-167.14,0,90,255,50,80,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,-0.182,0.799,-167.14,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,-0.511,0.641,-141.43,0,90,255,235,240,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,-0.511,0.641,-141.43,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,-0.739,0.356,-115.71,0,90,255,50,80,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,-0.739,0.356,-115.71,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,-0.82,0,-90,0,90,255,235,240,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,-0.82,0,-90,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,-0.739,-0.356,-64.29,0,90,255,50,80,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,-0.739,-0.356,-64.29,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,-0.511,-0.641,-38.57,0,90,255,235,240,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,-0.511,-0.641,-38.57,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,-0.182,-0.799,-12.86,0,90,255,50,80,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,-0.182,-0.799,-12.86,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,0.182,-0.799,12.86,0,90,255,235,240,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,0.182,-0.799,12.86,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,0.511,-0.641,38.57,0,90,255,50,80,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,0.511,-0.641,38.57,0,90,255,50,80,"Glass",0.55},
		{"C",0.412,0.13,0.13,-0.12,0.739,-0.356,64.29,0,90,255,235,240,"Neon",0},
		{"C",0.412,0.26,0.26,-0.12,0.739,-0.356,64.29,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,0.809,0.172,99,0,90,255,50,80,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,0.809,0.172,99,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,0.68,0.494,124.71,0,90,255,235,240,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,0.68,0.494,124.71,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,0.424,0.728,150.43,0,90,255,50,80,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,0.424,0.728,150.43,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,0.092,0.827,176.14,0,90,255,235,240,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,0.092,0.827,176.14,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,-0.25,0.773,-158.14,0,90,255,50,80,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,-0.25,0.773,-158.14,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,-0.535,0.576,-132.43,0,90,255,235,240,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,-0.535,0.576,-132.43,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,-0.706,0.274,-106.71,0,90,255,50,80,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,-0.706,0.274,-106.71,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,-0.729,-0.072,-81,0,90,255,235,240,"Neon",0,"Coil"},
		{"C",0.392,0.26,0.26,0.12,-0.729,-0.072,-81,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,-0.6,-0.394,-55.29,0,90,255,50,80,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,-0.6,-0.394,-55.29,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,-0.344,-0.628,-29.57,0,90,255,235,240,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,-0.344,-0.628,-29.57,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,-0.012,-0.727,-3.86,0,90,255,50,80,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,-0.012,-0.727,-3.86,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,0.33,-0.673,21.86,0,90,255,235,240,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,0.33,-0.673,21.86,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,0.615,-0.476,47.57,0,90,255,50,80,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,0.615,-0.476,47.57,0,90,255,50,80,"Glass",0.55},
		{"C",0.392,0.13,0.13,0.12,0.786,-0.174,73.29,0,90,255,235,240,"Neon",0},
		{"C",0.392,0.26,0.26,0.12,0.786,-0.174,73.29,0,90,255,50,80,"Glass",0.55},
		{"C",0.42,0.26,0.26,0.2,-0.889,0.1,0,0,78,255,50,80,"Neon",0},
		{"C",0.42,0.26,0.26,0.28,-1.269,0.15,0,0,78,255,50,80,"Neon",0},
		{"C",0.5,0.36,0.36,0.34,-1.439,0.15,0,0,90,90,95,110,"Metal",0},
		{"C",0.1,0.3,0.3,0.34,-1.739,0.15,0,0,90,255,220,230,"Neon",0},
	},
	{ fx = "glow", outer = 2.01,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.427,0.31,0.31,-0.285,0.85,0,90,0,90,170,110,255,"Neon",0},
		{"C",0.427,0.31,0.31,-0.285,0.766,0.369,115.71,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.427,0.31,0.31,-0.285,0.53,0.665,141.43,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.427,0.31,0.31,-0.285,0.189,0.829,167.14,0,90,170,110,255,"Neon",0},
		{"C",0.427,0.31,0.31,-0.285,-0.189,0.829,-167.14,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.427,0.31,0.31,-0.285,-0.53,0.665,-141.43,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.427,0.31,0.31,-0.285,-0.766,0.369,-115.71,0,90,170,110,255,"Neon",0},
		{"C",0.427,0.31,0.31,-0.285,-0.85,0,-90,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.427,0.31,0.31,-0.285,-0.766,-0.369,-64.29,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.427,0.31,0.31,-0.285,-0.53,-0.665,-38.57,0,90,170,110,255,"Neon",0},
		{"C",0.427,0.31,0.31,-0.285,-0.189,-0.829,-12.86,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.427,0.31,0.31,-0.285,0.189,-0.829,12.86,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.427,0.31,0.31,-0.285,0.53,-0.665,38.57,0,90,170,110,255,"Neon",0},
		{"C",0.427,0.31,0.31,-0.285,0.766,-0.369,64.29,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,0.838,0.176,99,0,90,170,110,255,"Neon",0},
		{"C",0.406,0.31,0.31,0,0.704,0.51,124.71,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,0.439,0.752,150.43,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,0.094,0.856,176.14,0,90,170,110,255,"Neon",0},
		{"C",0.406,0.31,0.31,0,-0.261,0.799,-158.14,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,-0.556,0.595,-132.43,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,-0.733,0.282,-106.71,0,90,170,110,255,"Neon",0},
		{"C",0.406,0.31,0.31,0,-0.758,-0.076,-81,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,-0.624,-0.41,-55.29,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,-0.359,-0.652,-29.57,0,90,170,110,255,"Neon",0},
		{"C",0.406,0.31,0.31,0,-0.014,-0.756,-3.86,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,0.341,-0.699,21.86,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.406,0.31,0.31,0,0.636,-0.495,47.57,0,90,170,110,255,"Neon",0},
		{"C",0.406,0.31,0.31,0,0.813,-0.182,73.29,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.385,0.31,0.31,0.285,0.648,0.336,108,0,90,170,110,255,"Neon",0},
		{"C",0.385,0.31,0.31,0.285,0.473,0.629,133.71,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.385,0.31,0.31,0.285,0.189,0.816,159.43,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.385,0.31,0.31,0.285,-0.149,0.862,-174.86,0,90,170,110,255,"Neon",0},
		{"C",0.385,0.31,0.31,0.285,-0.472,0.757,-149.14,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.385,0.31,0.31,0.285,-0.718,0.521,-123.43,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.385,0.31,0.31,0.285,-0.838,0.203,-97.71,0,90,170,110,255,"Neon",0},
		{"C",0.385,0.31,0.31,0.285,-0.808,-0.136,-72,0,90,55,30,120,"SmoothPlastic",0,"Coil"},
		{"C",0.385,0.31,0.31,0.285,-0.633,-0.429,-46.29,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.385,0.31,0.31,0.285,-0.349,-0.616,-20.57,0,90,170,110,255,"Neon",0},
		{"C",0.385,0.31,0.31,0.285,-0.011,-0.662,5.14,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.385,0.31,0.31,0.285,0.312,-0.557,30.86,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.385,0.31,0.31,0.285,0.558,-0.321,56.57,0,90,170,110,255,"Neon",0},
		{"C",0.385,0.31,0.31,0.285,0.678,-0.003,82.29,0,90,55,30,120,"SmoothPlastic",0},
		{"C",0.42,0.31,0.31,0.365,-0.835,0.1,0,0,78,55,30,120,"SmoothPlastic",0},
		{"C",0.42,0.31,0.31,0.445,-1.215,0.15,0,0,78,55,30,120,"SmoothPlastic",0},
		{"B",0.6,0.18,0.12,0.505,-1.485,0.15,0,0,0,255,235,120,"Neon",0},
		{"B",0.6,0.18,0.12,0.505,-1.485,0.15,0,0,60,255,235,120,"Neon",0},
		{"B",0.6,0.18,0.12,0.505,-1.485,0.15,0,0,120,255,235,120,"Neon",0},
		{"S",0.22,0.22,0.22,0.505,-1.485,0.15,0,0,0,255,255,255,"Neon",0},
		{"S",0.12,0.12,0.12,-0.305,0,0.6,0,0,0,255,250,220,"Neon",0},
		{"S",0.1,0.1,0.1,-0.305,-0.7,-0.4,0,0,0,255,250,220,"Neon",0},
		{"S",0.09,0.09,0.09,-0.305,-0.4,0.75,0,0,0,255,250,220,"Neon",0},
		{"S",0.11,0.11,0.11,-0.305,-0.9,0.3,0,0,0,255,250,220,"Neon",0},
	},
	{ fx = "glow", outer = 2.1,
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.442,0.34,0.34,-0.313,0.88,0,90,0,90,255,70,70,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,0.793,0.382,115.71,0,90,255,160,40,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,0.549,0.688,141.43,0,90,255,230,60,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,0.196,0.858,167.14,0,90,80,230,100,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,-0.196,0.858,-167.14,0,90,60,170,255,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,-0.549,0.688,-141.43,0,90,150,90,255,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,-0.793,0.382,-115.71,0,90,255,70,70,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,-0.88,0,-90,0,90,255,160,40,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,-0.793,-0.382,-64.29,0,90,255,230,60,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,-0.549,-0.688,-38.57,0,90,80,230,100,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,-0.196,-0.858,-12.86,0,90,60,170,255,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,0.196,-0.858,12.86,0,90,150,90,255,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,0.549,-0.688,38.57,0,90,255,70,70,"Neon",0},
		{"C",0.442,0.34,0.34,-0.313,0.793,-0.382,64.29,0,90,255,160,40,"Neon",0},
		{"C",0.42,0.34,0.34,0,0.866,0.181,99,0,90,255,70,70,"Neon",0},
		{"C",0.42,0.34,0.34,0,0.727,0.526,124.71,0,90,255,160,40,"Neon",0},
		{"C",0.42,0.34,0.34,0,0.453,0.777,150.43,0,90,255,230,60,"Neon",0},
		{"C",0.42,0.34,0.34,0,0.096,0.884,176.14,0,90,80,230,100,"Neon",0},
		{"C",0.42,0.34,0.34,0,-0.271,0.826,-158.14,0,90,60,170,255,"Neon",0},
		{"C",0.42,0.34,0.34,0,-0.577,0.614,-132.43,0,90,150,90,255,"Neon",0},
		{"C",0.42,0.34,0.34,0,-0.761,0.29,-106.71,0,90,255,70,70,"Neon",0},
		{"C",0.42,0.34,0.34,0,-0.786,-0.081,-81,0,90,255,160,40,"Neon",0},
		{"C",0.42,0.34,0.34,0,-0.647,-0.426,-55.29,0,90,255,230,60,"Neon",0},
		{"C",0.42,0.34,0.34,0,-0.373,-0.677,-29.57,0,90,80,230,100,"Neon",0},
		{"C",0.42,0.34,0.34,0,-0.016,-0.784,-3.86,0,90,60,170,255,"Neon",0},
		{"C",0.42,0.34,0.34,0,0.351,-0.726,21.86,0,90,150,90,255,"Neon",0},
		{"C",0.42,0.34,0.34,0,0.657,-0.514,47.57,0,90,255,70,70,"Neon",0},
		{"C",0.42,0.34,0.34,0,0.841,-0.19,73.29,0,90,255,160,40,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,0.673,0.345,108,0,90,255,70,70,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,0.492,0.647,133.71,0,90,255,160,40,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,0.198,0.841,159.43,0,90,255,230,60,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,-0.151,0.889,-174.86,0,90,80,230,100,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,-0.486,0.78,-149.14,0,90,60,170,255,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,-0.741,0.536,-123.43,0,90,150,90,255,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,-0.865,0.206,-97.71,0,90,255,70,70,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,-0.833,-0.145,-72,0,90,255,160,40,"Neon",0,"Coil"},
		{"C",0.398,0.34,0.34,0.313,-0.652,-0.447,-46.29,0,90,255,230,60,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,-0.358,-0.641,-20.57,0,90,80,230,100,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,-0.009,-0.689,5.14,0,90,60,170,255,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,0.326,-0.58,30.86,0,90,150,90,255,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,0.581,-0.336,56.57,0,90,255,70,70,"Neon",0},
		{"C",0.398,0.34,0.34,0.313,0.705,-0.006,82.29,0,90,255,160,40,"Neon",0},
		{"C",0.42,0.34,0.34,0.393,-0.862,0.1,0,0,78,255,230,60,"Neon",0},
		{"C",0.42,0.34,0.34,0.473,-1.242,0.15,0,0,78,80,230,100,"Neon",0},
		{"B",0.6,0.18,0.12,0.533,-1.512,0.15,0,0,0,255,70,70,"Neon",0},
		{"B",0.6,0.18,0.12,0.533,-1.512,0.15,0,0,60,255,230,60,"Neon",0},
		{"B",0.6,0.18,0.12,0.533,-1.512,0.15,0,0,120,60,170,255,"Neon",0},
		{"S",0.22,0.22,0.22,0.533,-1.512,0.15,0,0,0,255,255,255,"Neon",0},
	},
}
ART.baits = {
	{
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"B",1.9,0.62,1.15,0,0.31,0,0,0,0,205,140,70,"Sand",0},
		{"C",1.9,1.15,1.15,0,0.7,0,0,0,0,225,160,80,"Sand",0,"Core"},
		{"E",0.5,1.12,1.12,-0.88,0.56,0,0,0,0,205,140,70,"Sand",0},
		{"E",0.5,1.12,1.12,0.88,0.56,0,0,0,0,205,140,70,"Sand",0},
		{"B",0.14,0.1,0.6,-0.55,1.24,0,0,35,0,250,215,150,"SmoothPlastic",0},
		{"B",0.14,0.1,0.6,0,1.24,0,0,35,0,250,215,150,"SmoothPlastic",0},
		{"B",0.14,0.1,0.6,0.55,1.24,0,0,35,0,250,215,150,"SmoothPlastic",0},
		{"E",0.5,0.12,0.3,-0.4,1,0.5,60,0,0,255,245,225,"SmoothPlastic",0},
	},
	{
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.38,0.8,0.8,0.51,1.237,0,0,0,35,255,130,30,"SmoothPlastic",0},
		{"C",0.38,0.68,0.68,0.239,1.048,0,0,0,35,255,130,30,"SmoothPlastic",0,"Core"},
		{"C",0.05,0.71,0.71,0.37,1.139,0,0,0,35,220,95,20,"SmoothPlastic",0},
		{"C",0.38,0.56,0.56,-0.031,0.858,0,0,0,35,255,130,30,"SmoothPlastic",0},
		{"C",0.05,0.59,0.59,0.1,0.95,0,0,0,35,220,95,20,"SmoothPlastic",0},
		{"C",0.38,0.44,0.44,-0.301,0.669,0,0,0,35,255,130,30,"SmoothPlastic",0},
		{"C",0.05,0.47,0.47,-0.17,0.761,0,0,0,35,220,95,20,"SmoothPlastic",0},
		{"C",0.38,0.32,0.32,-0.572,0.48,0,0,0,35,255,130,30,"SmoothPlastic",0},
		{"C",0.05,0.35,0.35,-0.441,0.571,0,0,0,35,220,95,20,"SmoothPlastic",0},
		{"C",0.38,0.2,0.2,-0.842,0.29,0,0,0,35,255,130,30,"SmoothPlastic",0},
		{"S",0.16,0.16,0.16,-0.989,0.187,0,0,0,-55,255,130,30,"SmoothPlastic",0},
		{"E",0.78,0.28,0.78,0.673,1.352,0,0,0,-55,220,95,20,"SmoothPlastic",0},
		{"B",0.12,0.55,0.12,0.976,1.564,0,0,0,-55,56,144,48,"SmoothPlastic",0},
		{"E",0.42,0.62,0.16,1.394,1.856,0,0,0,-55,70,180,60,"SmoothPlastic",0},
		{"B",0.12,0.55,0.12,0.902,1.635,0,0,0,-33,56,144,48,"SmoothPlastic",0},
		{"E",0.42,0.62,0.16,1.18,2.063,0,0,0,-33,107,195,99,"SmoothPlastic",0},
		{"B",0.12,0.55,0.12,1.018,1.47,0,0,0,-77,56,144,48,"SmoothPlastic",0},
		{"E",0.42,0.62,0.16,1.515,1.584,0,0,0,-77,70,180,60,"SmoothPlastic",0},
		{"B",0.12,0.55,0.12,0.956,1.549,0.114,14.97,-20.25,-52.31,56,144,48,"SmoothPlastic",0},
		{"E",0.42,0.62,0.16,1.334,1.814,0.33,14.97,-20.25,-52.31,107,195,99,"SmoothPlastic",0},
		{"B",0.12,0.55,0.12,0.956,1.549,-0.114,-14.97,20.25,-52.31,56,144,48,"SmoothPlastic",0},
		{"E",0.42,0.62,0.16,1.334,1.814,-0.33,-14.97,20.25,-52.31,70,180,60,"SmoothPlastic",0},
	},
	{
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"E",1.35,1.22,1.35,0,0.62,0,0,0,0,225,35,50,"SmoothPlastic",0,"Core"},
		{"E",0.9,0.5,0.9,0,1.02,0,0,0,0,225,35,50,"SmoothPlastic",0},
		{"E",0.42,0.14,0.42,0,1.22,0,0,0,0,160,20,30,"SmoothPlastic",0},
		{"E",0.26,0.42,0.12,0.1,0.88,0.62,-20,8,12,255,255,255,"SmoothPlastic",0.15},
		{"B",0.12,0.5,0.12,0.03,1.42,0,0,0,-10,110,70,40,"Wood",0},
		{"E",0.55,0.12,0.3,0.32,1.52,0,0,0,-25,80,190,70,"SmoothPlastic",0},
	},
	{
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"E",2,0.95,0.62,0,0.62,0,0,0,0,80,160,240,"SmoothPlastic",0,"Core"},
		{"E",1.55,0.5,0.58,-0.1,0.42,0,0,0,0,205,232,252,"SmoothPlastic",0},
		{"B",0.62,0.62,0.12,1.12,0.62,0,0,0,45,40,105,190,"SmoothPlastic",0},
		{"B",0.3,0.7,0.13,0.92,0.62,0,0,0,0,80,160,240,"SmoothPlastic",0},
		{"W",0.1,0.38,0.85,0.05,1.18,0,0,90,0,40,105,190,"SmoothPlastic",0},
		{"W",0.08,0.28,0.5,0.1,0.2,0.18,180,90,0,40,105,190,"SmoothPlastic",0},
		{"B",0.06,0.55,0.64,-0.38,0.64,0,0,0,10,40,105,190,"SmoothPlastic",0},
		{"S",0.32,0.32,0.32,-0.62,0.74,-0.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"S",0.17,0.17,0.17,-0.68,0.76,-0.345,0,0,0,20,20,30,"SmoothPlastic",0},
		{"S",0.32,0.32,0.32,-0.62,0.74,0.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"S",0.17,0.17,0.17,-0.68,0.76,0.345,0,0,0,20,20,30,"SmoothPlastic",0},
		{"B",0.12,0.06,0.24,-0.98,0.52,0,0,0,-20,30,50,90,"SmoothPlastic",0},
		{"E",0.3,0.3,0.05,0.1,0.75,0.29,0,0,0,132,188,244,"SmoothPlastic",0},
		{"E",0.3,0.3,0.05,0.38,0.75,0.29,0,0,0,132,188,244,"SmoothPlastic",0},
		{"E",0.3,0.3,0.05,0.66,0.75,0.29,0,0,0,132,188,244,"SmoothPlastic",0},
	},
	{
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"W",1.4,1.1,1.9,0,0.55,0,0,-38,0,255,205,60,"SmoothPlastic",0,"Core"},
		{"E",0.04,0.34,0.374,-0.898,0.67,-0.004,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.04,0.26,0.286,-0.59,0.3,-0.398,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.04,0.2,0.22,-0.929,0.25,0.036,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.04,0.16,0.176,-0.99,0.8,0.114,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.04,0.34,0.374,0.221,0.67,0.871,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.04,0.26,0.286,0.529,0.3,0.477,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.04,0.2,0.22,0.19,0.25,0.91,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.04,0.16,0.176,0.129,0.8,0.989,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.3,0.3,0.04,-0.867,0.7,0.541,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.36,0.36,0.04,-0.355,0.35,0.941,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.18,0.18,0.04,-0.292,0.87,0.99,0,-38,0,220,160,30,"SmoothPlastic",0},
		{"E",0.2,0.2,0.04,-0.827,0.22,0.572,0,-38,0,220,160,30,"SmoothPlastic",0},
	},
	{
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"C",0.1,2,2,0,0.05,0,0,0,90,235,235,245,"SmoothPlastic",0},
		{"C",0.5,1.6,1.6,0,0.35,0,0,0,90,240,200,140,"SmoothPlastic",0},
		{"C",0.12,1.63,1.63,0,0.66,0,0,0,90,255,250,245,"SmoothPlastic",0},
		{"C",0.4,1.6,1.6,0,0.92,0,0,0,90,240,200,140,"SmoothPlastic",0,"Core"},
		{"C",0.2,1.68,1.68,0,1.2,0,0,0,90,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.36,0.24,0.788,1.04,0.139,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.44,0.24,0.556,1,0.575,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.52,0.24,0.111,0.96,0.792,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.36,0.24,-0.376,1.04,0.706,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.44,0.24,-0.719,1,0.351,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.52,0.24,-0.788,0.96,-0.139,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.36,0.24,-0.556,1.04,-0.575,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.44,0.24,-0.111,1,-0.792,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.52,0.24,0.376,0.96,-0.706,0,0,0,255,150,195,"SmoothPlastic",0},
		{"E",0.24,0.36,0.24,0.719,1.04,-0.351,0,0,0,255,150,195,"SmoothPlastic",0},
		{"S",0.28,0.28,0.28,0.6,1.37,0,0,0,0,255,250,245,"SmoothPlastic",0},
		{"S",0.28,0.28,0.28,0.3,1.37,0.52,0,0,0,255,250,245,"SmoothPlastic",0},
		{"S",0.28,0.28,0.28,-0.3,1.37,0.52,0,0,0,255,250,245,"SmoothPlastic",0},
		{"S",0.28,0.28,0.28,-0.6,1.37,0,0,0,0,255,250,245,"SmoothPlastic",0},
		{"S",0.28,0.28,0.28,-0.3,1.37,-0.52,0,0,0,255,250,245,"SmoothPlastic",0},
		{"S",0.28,0.28,0.28,0.3,1.37,-0.52,0,0,0,255,250,245,"SmoothPlastic",0},
		{"S",0.46,0.46,0.46,-0.12,1.55,0.1,0,0,0,225,25,45,"SmoothPlastic",0},
		{"B",0.05,0.36,0.05,-0.06,1.88,0.1,0,0,-18,80,140,50,"SmoothPlastic",0},
		{"S",0.1,0.1,0.1,-0.25,1.62,0.3,0,0,0,255,255,255,"Neon",0},
		{"B",0.14,0.6,0.14,0.35,1.6,-0.15,0,0,0,120,190,255,"SmoothPlastic",0},
		{"B",0.15,0.06,0.15,0.35,1.42,-0.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.15,0.06,0.15,0.35,1.62,-0.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.15,0.06,0.15,0.35,1.82,-0.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"E",0.16,0.3,0.16,0.35,2.05,-0.15,0,0,0,255,200,60,"Neon",0},
	},
	{ fx = "glow",
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"E",1.35,1.22,1.35,0,0.62,0,0,0,0,255,205,60,"Foil",0,"Core"},
		{"E",0.9,0.5,0.9,0,1.02,0,0,0,0,255,205,60,"Foil",0},
		{"E",0.42,0.14,0.42,0,1.22,0,0,0,0,215,150,20,"Foil",0},
		{"E",0.26,0.42,0.12,0.1,0.88,0.62,-20,8,12,255,255,255,"Neon",0.15},
		{"B",0.12,0.5,0.12,0.03,1.42,0,0,0,-10,110,70,40,"Wood",0},
		{"E",0.55,0.12,0.3,0.32,1.52,0,0,0,-25,255,240,150,"Neon",0},
		{"B",0.28,0.08,0.08,0.707,1.28,0.2,0,0,0,255,250,200,"Neon",0},
		{"B",0.28,0.08,0.08,0.707,1.28,0.2,0,0,90,255,250,200,"Neon",0},
		{"B",0.28,0.08,0.08,-0.707,1.28,0.2,0,0,0,255,250,200,"Neon",0},
		{"B",0.28,0.08,0.08,-0.707,1.28,0.2,0,0,90,255,250,200,"Neon",0},
		{"B",0.28,0.08,0.08,-0.707,0.22,0.2,0,0,0,255,250,200,"Neon",0},
		{"B",0.28,0.08,0.08,-0.707,0.22,0.2,0,0,90,255,250,200,"Neon",0},
		{"B",0.28,0.08,0.08,0.707,0.22,0.2,0,0,0,255,250,200,"Neon",0},
		{"B",0.28,0.08,0.08,0.707,0.22,0.2,0,0,90,255,250,200,"Neon",0},
	},
	{ fx = "glow",
		{"B",0.4,0.4,0.4,0,0,0,0,0,0,200,200,200,"SmoothPlastic",1,"Handle"},
		{"E",1.25,0.95,0.95,0,0.7,0,0,0,0,165,110,255,"SmoothPlastic",0,"Core"},
		{"E",0.13,0.98,0.98,-0.33,0.7,0,0,0,25,225,200,255,"SmoothPlastic",0},
		{"E",0.13,0.98,0.98,0,0.7,0,0,0,25,225,200,255,"SmoothPlastic",0},
		{"E",0.13,0.98,0.98,0.33,0.7,0,0,0,25,225,200,255,"SmoothPlastic",0},
		{"C",0.3,0.34,0.34,-0.68,0.7,0,0,0,0,255,150,220,"SmoothPlastic",0},
		{"E",0.16,0.95,0.8,-0.92,0.7,0,0,0,-12,255,150,220,"SmoothPlastic",0},
		{"E",0.1,0.6,0.5,-1,0.7,0,0,0,-12,255,192,234,"SmoothPlastic",0},
		{"C",0.3,0.34,0.34,0.68,0.7,0,0,0,0,255,150,220,"SmoothPlastic",0},
		{"E",0.16,0.95,0.8,0.92,0.7,0,0,0,12,255,150,220,"SmoothPlastic",0},
		{"E",0.1,0.6,0.5,1,0.7,0,0,0,12,255,192,234,"SmoothPlastic",0},
		{"B",0.56,0.13,0.06,0,0.72,0.48,0,0,0,255,235,90,"Neon",0},
		{"B",0.56,0.13,0.06,0,0.72,0.48,0,0,60,255,235,90,"Neon",0},
		{"B",0.56,0.13,0.06,0,0.72,0.48,0,0,120,255,235,90,"Neon",0},
		{"S",0.12,0.12,0.12,1.081,0.957,0.25,0,0,0,255,250,210,"Neon",0},
		{"S",0.12,0.12,0.12,-0.393,1.405,0.25,0,0,0,255,250,210,"Neon",0},
		{"S",0.12,0.12,0.12,-1.081,0.443,0.25,0,0,0,255,250,210,"Neon",0},
		{"S",0.12,0.12,0.12,0.393,-0.005,0.25,0,0,0,255,250,210,"Neon",0},
	},
}
-- ITEM_ART_END
for i, w in ipairs(WEAPONS) do w.index = i end
for i, r in ipairs(ROPES) do r.index = i end
for i, b in ipairs(BAITS) do b.index = i end
local buildArt
do
	local RAINBOW = { C(255, 70, 70), C(255, 160, 40), C(255, 230, 60), C(80, 230, 100), C(60, 170, 255), C(150, 90, 255) }
	local ART_SHAPES = { S = Enum.PartType.Ball, C = Enum.PartType.Cylinder }
	-- блестяшки и свет у дорогих предметов
	local function artFx(entry, core, color, scale)
		if not entry.fx or not core then return end
		local pe = Instance.new("ParticleEmitter")
		local fire = entry.fx == "fire"
		pe.Texture = fire and "rbxasset://textures/particles/fire_main.dds" or "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = entry.fx == "rainbow" and ColorSequence.new({ ColorSequenceKeypoint.new(0, RAINBOW[1]), ColorSequenceKeypoint.new(0.5, RAINBOW[4]), ColorSequenceKeypoint.new(1, RAINBOW[6]) })
			or ColorSequence.new(color, Color3.new(1, 1, 1))
		pe.LightEmission = 1
		pe.Size = NumberSequence.new((fire and 0.7 or 0.3) * scale, 0)
		pe.Rate = fire and 30 or (entry.fx == "glow" and 6 or 12)
		pe.Lifetime = NumberRange.new(0.4, 0.9)
		pe.Speed = NumberRange.new(1, 3)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Parent = core
		local pl = Instance.new("PointLight")
		pl.Color = color
		pl.Range = 8 * math.max(scale, 0.6)
		pl.Brightness = 1.5
		pl.Parent = core
	end
	-- Собрать модель из списка деталей. cf — где «ручка» (первая деталь); anchored = декор (витрина),
	-- иначе всё приваривается к ручке (инструмент в руках). handle — готовая ручка инструмента.
	-- fxColor — включить частицы и свет (nil — без них).
	buildArt = function(entry, cf, scale, parent, anchored, handle, fxColor)
		if handle then cf = handle.CFrame end
		local first, core
		for k, d in ipairs(entry) do
			local p
			if k == 1 and handle then
				p = handle
			else
				p = Instance.new(d[1] == "W" and "WedgePart" or "Part")
				if ART_SHAPES[d[1]] then p.Shape = ART_SHAPES[d[1]] end
				p.Name = d[16] or "Art"
				p.Size = Vector3.new(d[2], d[3], d[4]) * scale
				p.CFrame = cf * CFrame.new(d[5] * scale, d[6] * scale, d[7] * scale) * CFrame.Angles(math.rad(d[8]), math.rad(d[9]), math.rad(d[10]))
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
				p.Massless = true
				p.Anchored = anchored == true
				p.TopSurface = Enum.SurfaceType.Smooth
				p.BottomSurface = Enum.SurfaceType.Smooth
				p:SetAttribute("ArtPart", true)
				if d[1] == "E" then
					local mesh = Instance.new("SpecialMesh")
					mesh.MeshType = Enum.MeshType.Sphere
					mesh.Parent = p
				end
			end
			p.Color = Color3.fromRGB(d[11], d[12], d[13])
			p.Material = Enum.Material[d[14]]
			p.Transparency = d[15]
			if k == 1 then
				first = p
			elseif not anchored then
				local w = Instance.new("WeldConstraint")
				w.Part0 = first
				w.Part1 = p
				w.Parent = p
			end
			p.Parent = parent
			local nm = d[16]
			if nm == "Blade" or nm == "Coil" or nm == "Core" then core = p end
		end
		if fxColor then artFx(entry, core, fxColor, scale) end
		return first
	end
end

-- меч: те же аргументы, что раньше (pick — запись из WEAPONS)
local function buildWeapon(pick, cf, scale, parent, anchored, handle)
	return buildArt(ART.weapons[pick.index], cf, scale, parent, anchored, handle, pick.color)
end

-- ТРИ МАГАЗИНА у входа в локацию: оружие, тросы, приманки. Домик с прилавком, витриной и продавцом.
-- E — открыть меню покупки. Каждый строится в «родной» точке (x=0, z=-44, лицом к +Z),
-- а потом целиком переносится на своё место и разворачивается лицом к площади.
local function buildShop(cfg)
	local shopModel = Instance.new("Model")
	shopModel.Name = cfg.model
	BUILD_PARENT = shopModel
	local cz = -44          -- центр домика, фасад смотрит на площадь (+Z)
	local PLANK = Color3.fromRGB(175, 118, 72)
	local PLANK_D = Color3.fromRGB(130, 85, 50)
	local function wood(props) props.Material = Enum.Material.WoodPlanks return newPart(props) end
	wood({ Name = "ShopFloor", Size = Vector3.new(16, 0.6, 12), Position = Vector3.new(0, 0.7, cz), Color = PLANK_D })
	wood({ Name = "ShopBack", Size = Vector3.new(16, 11, 1), Position = Vector3.new(0, 6.5, cz - 5.5), Color = PLANK })
	for _, sx in ipairs({ -7.5, 7.5 }) do
		wood({ Name = "ShopSide", Size = Vector3.new(1, 11, 11), Position = Vector3.new(sx, 6.5, cz), Color = PLANK })
		newPart({ Name = "ShopBeam", Size = Vector3.new(1.4, 12, 1.4), Position = Vector3.new(sx, 6.6, cz + 5.6), Color = PLANK_D, Material = Enum.Material.Wood })
	end
	-- крыша-домик
	for _, side in ipairs({ -1, 1 }) do
		newPart({ Name = "ShopRoof", Size = Vector3.new(10.5, 0.8, 15), CFrame = CFrame.new(side * 4.4, 13.6, cz + 0.5) * CFrame.Angles(0, 0, math.rad(-side * 28)),
			Color = cfg.roof, Material = Enum.Material.Slate })
	end
	wood({ Name = "ShopGable", Size = Vector3.new(14, 4, 0.6), Position = Vector3.new(0, 13.2, cz + 5.7), Color = PLANK })
	-- вывеска
	local sign = newPart({ Name = "ShopSign", Size = Vector3.new(13, 3, 0.5), Position = Vector3.new(0, 13.4, cz + 8.3), Color = cfg.sign, Material = Enum.Material.SmoothPlastic })
	deco({ Name = "ShopSignFrame", Size = Vector3.new(13.6, 3.6, 0.4), Position = sign.Position - Vector3.new(0, 0, 0.1), Color = Color3.fromRGB(255, 205, 60) })
	for _, sx in ipairs({ -5, 5 }) do
		deco({ Name = "ShopSignPost", Size = Vector3.new(0.5, 3, 0.5), Position = Vector3.new(sx, 11.6, cz + 8.3), Color = PLANK_D })
	end
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0
	sg.Parent = sign
	local st = Instance.new("TextLabel")
	st.BackgroundTransparency = 1
	st.Size = UDim2.new(1, 0, 1, 0)
	st.Text = cfg.title
	st.TextColor3 = Color3.fromRGB(255, 235, 120)
	st.Font = FONT
	st.TextScaled = true
	local sst = Instance.new("UIStroke")
	sst.Thickness = 5
	sst.Color = Color3.fromRGB(60, 15, 15)
	sst.LineJoinMode = Enum.LineJoinMode.Round
	sst.Parent = st
	local spad = Instance.new("UIPadding")
	spad.PaddingTop = UDim.new(0.14, 0)
	spad.PaddingBottom = UDim.new(0.14, 0)
	spad.Parent = st
	st.Parent = sg
	-- полосатый навес
	for k = 0, 6 do
		deco({ Name = "ShopAwning", Size = Vector3.new(2.2, 0.35, 4.2), CFrame = CFrame.new(-6.6 + k * 2.2, 10.4, cz + 7.6) * CFrame.Angles(math.rad(22), 0, 0),
			Color = (k % 2 == 0) and cfg.awning or Color3.fromRGB(255, 255, 255) })
		deco({ Name = "ShopAwningFlap", Size = Vector3.new(2.2, 0.9, 0.2), Position = Vector3.new(-6.6 + k * 2.2, 9.2, cz + 9.5),
			Color = (k % 2 == 0) and cfg.awning or Color3.fromRGB(255, 255, 255) })
	end
	-- прилавок
	local counter = wood({ Name = "ShopCounter", Size = Vector3.new(13, 3.4, 2.2), Position = Vector3.new(0, 2.7, cz + 4.2), Color = PLANK_D })
	newPart({ Name = "ShopCounterTop", Size = Vector3.new(13.6, 0.4, 2.8), Position = Vector3.new(0, 4.6, cz + 4.2), Color = Color3.fromRGB(225, 180, 120), Material = Enum.Material.Wood })
	deco({ Name = "ShopCounterStripe", Size = Vector3.new(13.05, 0.6, 2.25), Position = Vector3.new(0, 3.4, cz + 4.2), Color = Color3.fromRGB(255, 205, 60) })
	-- монеты и сундучок на прилавке
	for k = 0, 4 do
		deco({ Name = "ShopCoin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 0.9, 0.9), CFrame = CFrame.new(-4.5, 4.95 + k * 0.26, cz + 4.2) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 200, 40), Material = Enum.Material.Metal })
	end
	newPart({ Name = "ShopChest", Size = Vector3.new(2.2, 1.4, 1.4), Position = Vector3.new(4.4, 5.5, cz + 4.2), Color = Color3.fromRGB(150, 90, 45), Material = Enum.Material.Wood })
	deco({ Name = "ShopChestBand", Size = Vector3.new(2.25, 0.3, 1.45), Position = Vector3.new(4.4, 5.6, cz + 4.2), Color = Color3.fromRGB(255, 200, 40), Material = Enum.Material.Metal })
	-- витрина на задней стене: настоящие модели товаров из магазина
	wood({ Name = "ShopRack", Size = Vector3.new(14.6, 6.4, 0.4), Position = Vector3.new(0, 7.8, cz - 4.8), Color = Color3.fromRGB(110, 70, 40) })
	deco({ Name = "ShopRackTrim", Size = Vector3.new(15, 0.4, 0.6), Position = Vector3.new(0, 11.1, cz - 4.7), Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Foil })
	deco({ Name = "ShopRackTrim", Size = Vector3.new(15, 0.4, 0.6), Position = Vector3.new(0, 4.5, cz - 4.7), Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Foil })
	cfg.rack(shopModel, cz)
	cfg.topper(shopModel, cz)
	-- продавец (клиент машет ему правой рукой): шахтёр-оружейник, моряк или фермер
	local keeper = Instance.new("Model")
	keeper.Name = "Shopkeeper"
	local kz = cz + 1.5
	local kc = CFrame.new(0, 0, kz) * CFrame.Angles(0, math.pi, 0)     -- «вперёд» модели (-Z) смотрит на площадь
	local SKIN = Color3.fromRGB(255, 205, 150)
	local function kp(name, size, cf, color, material, shape)
		return newPart({ Name = name, Size = size, CFrame = kc * cf, Color = color, Material = material or Enum.Material.SmoothPlastic,
			CanCollide = false, CanQuery = false, Shape = shape, Parent = keeper })
	end
	for _, sx in ipairs({ -0.5, 0.5 }) do
		kp("Boot", Vector3.new(0.95, 0.55, 1.2), CFrame.new(sx, 1.28, -0.1), Color3.fromRGB(85, 55, 35))
		kp("BootSole", Vector3.new(1, 0.15, 1.25), CFrame.new(sx, 1.05, -0.1), Color3.fromRGB(40, 30, 25))
		kp("Leg", Vector3.new(0.92, 1.5, 0.92), CFrame.new(sx, 2.3, 0), Color3.fromRGB(60, 95, 160), Enum.Material.Fabric)
	end
	kp("Torso", Vector3.new(2, 1.9, 1), CFrame.new(0, 4.1, 0), cfg.shirt, Enum.Material.Fabric)
	for _, sy in ipairs({ 3.6, 4.3 }) do
		kp("ShirtCheck", Vector3.new(2.02, 0.14, 1.02), CFrame.new(0, sy, 0), cfg.stripe, Enum.Material.Fabric)
	end
	kp("Belt", Vector3.new(2.06, 0.32, 1.06), CFrame.new(0, 3.1, 0), Color3.fromRGB(55, 35, 25), Enum.Material.Leather)
	kp("Buckle", Vector3.new(0.5, 0.34, 0.1), CFrame.new(0, 3.1, -0.56), Color3.fromRGB(255, 205, 60), Enum.Material.Foil)
	for _, sd in ipairs({ -1, 1 }) do
		kp("Collar", Vector3.new(0.55, 0.28, 0.1), CFrame.new(sd * 0.36, 4.93, -0.53) * CFrame.Angles(0, 0, math.rad(sd * 22)), Color3.fromRGB(245, 240, 230))
		kp("ApronStrap", Vector3.new(0.24, 1.1, 0.08), CFrame.new(sd * 0.6, 4.55, -0.56), Color3.fromRGB(140, 90, 55), Enum.Material.Leather)
	end
	kp("Apron", Vector3.new(1.55, 2.3, 0.12), CFrame.new(0, 3.05, -0.6), Color3.fromRGB(165, 110, 65), Enum.Material.Leather)
	kp("ApronPocket", Vector3.new(1, 0.55, 0.06), CFrame.new(0, 2.85, -0.68), Color3.fromRGB(135, 85, 50), Enum.Material.Leather)
	kp("PocketCoin", Vector3.new(0.1, 0.4, 0.4), CFrame.new(0.25, 3.15, -0.7) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(255, 205, 50), Enum.Material.Foil, Enum.PartType.Cylinder)
	-- левая рука опущена
	kp("Sleeve", Vector3.new(0.96, 1.05, 0.96), CFrame.new(-1.48, 4.5, 0), cfg.shirt, Enum.Material.Fabric)
	kp("Forearm", Vector3.new(0.86, 0.75, 0.86), CFrame.new(-1.48, 3.6, 0), SKIN)
	kp("Glove", Vector3.new(0.92, 0.5, 0.92), CFrame.new(-1.48, 3.0, 0), Color3.fromRGB(230, 175, 60), Enum.Material.Leather)
	-- правая рука машет: все её детали помечены Wave, «RightArm» — невидимая ось плеча
	local arm = kp("RightArm", Vector3.new(1, 2, 1), CFrame.new(1.48, 4, 0), SKIN)
	arm.Transparency = 1
	for _, w in ipairs({
		kp("Sleeve", Vector3.new(0.96, 1.05, 0.96), CFrame.new(1.48, 4.5, 0), cfg.shirt, Enum.Material.Fabric),
		kp("Forearm", Vector3.new(0.86, 0.75, 0.86), CFrame.new(1.48, 3.6, 0), SKIN),
		kp("Glove", Vector3.new(0.92, 0.5, 0.92), CFrame.new(1.48, 3.0, 0), Color3.fromRGB(230, 175, 60), Enum.Material.Leather),
		arm,
	}) do w:SetAttribute("Wave", true) end
	local head = kp("Head", Vector3.new(2, 1.2, 1.2), CFrame.new(0, 5.65, 0), SKIN)
	local hmesh = Instance.new("SpecialMesh")
	hmesh.MeshType = Enum.MeshType.Head
	hmesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	hmesh.Parent = head
	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head
	kp("Nose", Vector3.new(0.42, 0.42, 0.42), CFrame.new(0, 5.6, -0.72), Color3.fromRGB(245, 170, 130), nil, Enum.PartType.Ball)
	kp("Mustache", Vector3.new(1.3, 0.3, 0.25), CFrame.new(0, 5.36, -0.72), Color3.fromRGB(110, 65, 35))
	for _, sd in ipairs({ -1, 1 }) do
		kp("Mustache", Vector3.new(0.32, 0.5, 0.22), CFrame.new(sd * 0.62, 5.2, -0.68) * CFrame.Angles(0, 0, math.rad(sd * 15)), Color3.fromRGB(110, 65, 35))
		kp("Brow", Vector3.new(0.45, 0.13, 0.1), CFrame.new(sd * 0.32, 6.0, -0.7) * CFrame.Angles(0, 0, math.rad(-sd * 10)), Color3.fromRGB(110, 65, 35))
		kp("Sideburn", Vector3.new(0.15, 0.6, 0.5), CFrame.new(sd * 0.92, 5.7, -0.1), Color3.fromRGB(110, 65, 35))
	end
	if cfg.hat == "miner" then
		-- шахтёрская каска с фонарём и меч за спиной
		local YEL = Color3.fromRGB(255, 200, 40)
		kp("Helmet", Vector3.new(2.15, 2.15, 2.15), CFrame.new(0, 6.75, 0), YEL, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		kp("HelmetBrim", Vector3.new(0.22, 2.7, 2.7), CFrame.new(0, 6.25, 0) * CFrame.Angles(0, 0, math.pi / 2), YEL, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		kp("HelmetRidge", Vector3.new(0.35, 0.3, 2.2), CFrame.new(0, 7.8, 0), Color3.fromRGB(235, 170, 20))
		kp("LampBase", Vector3.new(0.3, 0.7, 0.7), CFrame.new(0, 6.95, -1.0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(70, 70, 80), Enum.Material.Metal, Enum.PartType.Cylinder)
		local lens = kp("Lamp", Vector3.new(0.1, 0.52, 0.52), CFrame.new(0, 6.95, -1.17) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(255, 250, 200), Enum.Material.Neon, Enum.PartType.Cylinder)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Right
		spot.Range = 18
		spot.Angle = 50
		spot.Brightness = 2
		spot.Color = Color3.fromRGB(255, 240, 190)
		spot.Parent = lens
		buildWeapon(WEAPONS[4], kc * CFrame.new(-0.35, 4.6, 0.75) * CFrame.Angles(0, 0, math.rad(35)) * CFrame.Angles(math.rad(90), 0, 0), 0.5, keeper, true)
	elseif cfg.hat == "sailor" then
		-- бескозырка моряка и моток троса на плече
		kp("Cap", Vector3.new(0.8, 2.3, 2.3), CFrame.new(0, 6.55, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(250, 250, 255), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		kp("CapBand", Vector3.new(0.35, 2.35, 2.35), CFrame.new(0, 6.3, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(30, 50, 110), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		kp("CapTop", Vector3.new(0.3, 0.6, 0.6), CFrame.new(0, 7.0, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(235, 50, 60), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		kp("Coil", Vector3.new(0.6, 2.2, 2.2), CFrame.new(1.2, 4.4, 0.55) * CFrame.Angles(0, math.rad(90), math.rad(20)), ROPES[3].color, Enum.Material.Fabric, Enum.PartType.Cylinder)
		kp("CoilHole", Vector3.new(0.65, 1.0, 1.0), CFrame.new(1.2, 4.4, 0.55) * CFrame.Angles(0, math.rad(90), math.rad(20)), cfg.shirt, Enum.Material.Fabric, Enum.PartType.Cylinder)
	else
		-- соломенная шляпа фермера и колосок во рту
		local STRAW = Color3.fromRGB(240, 205, 110)
		kp("HatBrim", Vector3.new(0.22, 3.6, 3.6), CFrame.new(0, 6.45, 0) * CFrame.Angles(0, 0, math.pi / 2), STRAW, Enum.Material.Fabric, Enum.PartType.Cylinder)
		kp("HatTop", Vector3.new(1.1, 2.0, 2.0), CFrame.new(0, 7.0, 0) * CFrame.Angles(0, 0, math.pi / 2), STRAW, Enum.Material.Fabric, Enum.PartType.Cylinder)
		kp("HatBand", Vector3.new(0.3, 2.05, 2.05), CFrame.new(0, 6.65, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(200, 60, 50), Enum.Material.Fabric, Enum.PartType.Cylinder)
		kp("Wheat", Vector3.new(0.1, 0.1, 1.4), CFrame.new(0.3, 5.3, -1.1) * CFrame.Angles(0, math.rad(-25), math.rad(10)), STRAW)
	end
	keeper.PrimaryPart = head
	keeper.Parent = shopModel
	billboard(head, cfg.keeper, Color3.fromRGB(255, 235, 140), UDim2.new(0, 190, 0, 34), Vector3.new(0, 3.2, 0), 60)
	-- бочки и ящики у входа
	for _, side in ipairs({ -1, 1 }) do
		newPart({ Name = "ShopBarrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 2.6, 2.6), CFrame = CFrame.new(side * 9.6, 1.9, cz + 5) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(140, 90, 50), Material = Enum.Material.Wood })
		deco({ Name = "ShopBarrelBand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2.7, 2.7), CFrame = CFrame.new(side * 9.6, 2.6, cz + 5) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(70, 70, 80), Material = Enum.Material.Metal })
		wood({ Name = "ShopCrate", Size = Vector3.new(2.6, 2.6, 2.6), Position = Vector3.new(side * 9.8, 1.7, cz + 1.6), Color = Color3.fromRGB(190, 140, 85) })
		wood({ Name = "ShopCrate", Size = Vector3.new(1.8, 1.8, 1.8), CFrame = CFrame.new(side * 9.6, 3.9, cz + 1.7) * CFrame.Angles(0, math.rad(20), 0), Color = Color3.fromRGB(205, 155, 95) })
		-- фонарики под навесом
		local lan = deco({ Name = "ShopLantern", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), Position = Vector3.new(side * 5.5, 8.6, cz + 8.6), Color = Color3.fromRGB(255, 210, 120), Material = Enum.Material.Neon })
		local pl = Instance.new("PointLight")
		pl.Range = 12
		pl.Brightness = 1.4
		pl.Color = Color3.fromRGB(255, 210, 140)
		pl.Parent = lan
	end
	-- подсказка «Купить» у прилавка
	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.Name = cfg.prompt
	shopPrompt.ActionText = "Открыть магазин"
	shopPrompt.ObjectText = cfg.title
	shopPrompt.KeyboardKeyCode = Enum.KeyCode.E
	shopPrompt.HoldDuration = 0
	shopPrompt.MaxActivationDistance = 12
	shopPrompt.RequiresLineOfSight = false
	shopPrompt.Parent = counter
	BUILD_PARENT = nil
	shopModel.WorldPivot = CFrame.new(0, 0, cz)
	shopModel.Parent = MAP
	shopModel:PivotTo(cfg.place)
	return shopModel
end

-- витрины: что висит на задней стене и что стоит на крыше
local function coil(parent, cf, rope, d)
	-- моток троса диаметром d, лицом к +Z
	local art = ART.ropes[rope.index]
	return buildArt(art, cf * CFrame.Angles(0, math.rad(90), 0), d / art.outer, parent, true, nil, nil)
end
local function food(parent, cf, bait, sc)
	-- приманка стоит на cf, лицом к +Z
	return buildArt(ART.baits[bait.index], cf, sc, parent, true, nil, bait.glow and bait.color or nil)
end
-- образцы всех предметов для картинок в меню магазина (клиент копирует их во ViewportFrame)
do
	local folder = Instance.new("Folder")
	folder.Name = "ItemArt"
	local function sample(name, entry, cf)
		local m = Instance.new("Model")
		m.Name = name
		buildArt(entry, cf, 1, m, true, nil, nil)
		m.Parent = folder
	end
	for i = 1, #WEAPONS do sample("Weapon" .. i, ART.weapons[i], CFrame.Angles(0, 0, math.rad(-45)) * CFrame.Angles(math.rad(90), 0, 0)) end
	for i = 1, #ROPES do sample("Rope" .. i, ART.ropes[i], CFrame.Angles(math.rad(-12), math.rad(90 + 55), 0)) end
	for i = 1, #BAITS do sample("Bait" .. i, ART.baits[i], CFrame.Angles(0, math.rad(-25), 0)) end
	folder.Parent = ReplicatedStorage
end
local PLANK_RACK = Color3.fromRGB(110, 70, 40)
buildShop({ model = "WeaponShop", title = "МАГАЗИН ОРУЖИЯ", prompt = "ShopPrompt", keeper = "Оружейник Бо", hat = "miner",
	roof = Color3.fromRGB(200, 60, 50), sign = Color3.fromRGB(200, 50, 50), awning = Color3.fromRGB(235, 60, 60),
	shirt = Color3.fromRGB(205, 60, 50), stripe = Color3.fromRGB(150, 35, 30),
	place = CFrame.new(-30, 0, GATE_Z - 15) * CFrame.Angles(0, math.pi / 2, 0),
	rack = function(model, cz)
		for k, wi in ipairs({ 2, 5, 7, 10, 12 }) do
			local px = -5.6 + (k - 1) * 2.8
			buildWeapon(WEAPONS[wi], CFrame.new(px, 5.7, cz - 4.2) * CFrame.Angles(math.rad(90), 0, 0), 0.62, model, true)
			deco({ Name = "RackSpot", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), Position = Vector3.new(px, 10.6, cz - 4.45), Color = Color3.fromRGB(255, 240, 190), Material = Enum.Material.Neon, Parent = model })
		end
	end,
	topper = function(model, cz)
		for _, sd in ipairs({ -1, 1 }) do
			buildWeapon(WEAPONS[sd < 0 and 5 or 7], CFrame.new(sd * 1.6, 14.6, cz + 6.2) * CFrame.Angles(0, 0, math.rad(-sd * 32)) * CFrame.Angles(math.rad(90), 0, 0), 1.25, model, true)
		end
	end })
buildShop({ model = "RopeShop", title = "МАГАЗИН ТРОСОВ", prompt = "RopePrompt", keeper = "Моряк Тим", hat = "sailor",
	roof = Color3.fromRGB(40, 90, 180), sign = Color3.fromRGB(40, 110, 210), awning = Color3.fromRGB(50, 120, 230),
	shirt = Color3.fromRGB(245, 245, 250), stripe = Color3.fromRGB(40, 70, 160),
	place = CFrame.new(30, 0, GATE_Z - 15) * CFrame.Angles(0, -math.pi / 2, 0),
	rack = function(model, cz)
		for k, ri in ipairs({ 2, 4, 6, 8, 10 }) do
			local px = -5.6 + (k - 1) * 2.8
			deco({ Name = "RackPeg", Size = Vector3.new(0.3, 0.3, 0.6), Position = Vector3.new(px, 9.2, cz - 4.4), Color = Color3.fromRGB(60, 40, 25), Parent = model })
			coil(model, CFrame.new(px, 7.9, cz - 4.1), ROPES[ri], 2.3)
			deco({ Name = "RackSpot", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), Position = Vector3.new(px, 10.6, cz - 4.45), Color = Color3.fromRGB(200, 235, 255), Material = Enum.Material.Neon, Parent = model })
		end
	end,
	topper = function(model, cz)
		coil(model, CFrame.new(0, 17.5, cz + 6.2), ROPES[3], 5.5)
		-- петля лассо свисает сбоку
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			deco({ Name = "Lasso", Size = Vector3.new(0.35, 0.35, 0.9), CFrame = CFrame.new(5.2 + math.cos(a) * 1.4, 14.8 + math.sin(a) * 1.4, cz + 6.4) * CFrame.Angles(0, 0, a) * CFrame.Angles(math.rad(90), 0, 0),
				Color = ROPES[3].color, Material = Enum.Material.Fabric, Parent = model })
		end
	end })
buildShop({ model = "BaitShop", title = "ПРИМАНКИ", prompt = "BaitPrompt", keeper = "Фермер Лу", hat = "farmer",
	roof = Color3.fromRGB(70, 160, 60), sign = Color3.fromRGB(240, 140, 30), awning = Color3.fromRGB(90, 190, 70),
	shirt = Color3.fromRGB(70, 120, 200), stripe = Color3.fromRGB(230, 70, 60),
	place = CFrame.new(-30, 0, GATE_Z - 42) * CFrame.Angles(0, math.pi / 2, 0),
	rack = function(model, cz)
		for row = 0, 1 do
			deco({ Name = "Shelf", Size = Vector3.new(14, 0.3, 1.4), Position = Vector3.new(0, 5.4 + row * 3, cz - 4.1), Color = PLANK_RACK, Material = Enum.Material.WoodPlanks, Parent = model })
			for k = 1, 4 do
				local bi = row * 4 + k
				food(model, CFrame.new(-5.4 + (k - 1) * 3.6, 5.55 + row * 3, cz - 4.1), BAITS[bi], 0.85)
			end
		end
	end,
	topper = function(model, cz)
		food(model, CFrame.new(-2.2, 14.3, cz + 6.2) * CFrame.Angles(0, 0, math.rad(-20)), BAITS[2], 2.4)
		food(model, CFrame.new(2.4, 14.3, cz + 6.2), BAITS[3], 2.4)
	end })

-- Шатёр гадалки справа, за магазином тросов: открывает «Индекс питомцев»
do
	local tc = CFrame.new(32, 0.4, GATE_Z - 40) * CFrame.Angles(0, -math.pi / 2, 0)   -- вход смотрит на площадь
	local PURPLE, YELLOW = Color3.fromRGB(140, 55, 210), Color3.fromRGB(255, 205, 50)
	local function tp(props, cf)
		props.CFrame = tc * cf
		return newPart(props)
	end
	local function td(props, cf)
		props.CFrame = tc * cf
		return deco(props)
	end
	local function disc(d, h, y, color, material)
		return td({ Name = "TentDisc", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, d, d), Color = color, Material = material or Enum.Material.Fabric },
			CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)))
	end
	disc(14, 0.6, 0.3, Color3.fromRGB(150, 100, 55), Enum.Material.WoodPlanks)
	for k = 0, 11 do
		local a = k * math.pi / 6
		if k ~= 0 and k ~= 1 and k ~= 11 then          -- спереди вход
			tp({ Name = "TentWall", Size = Vector3.new(3.3, 6.4, 0.4), Color = (k % 2 == 0) and PURPLE or YELLOW, Material = Enum.Material.Fabric },
				CFrame.new(math.sin(a) * 6, 3.8, math.cos(a) * 6) * CFrame.Angles(0, a, 0))
		end
		td({ Name = "TentTrim", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Color = (k % 2 == 0) and YELLOW or PURPLE },
			CFrame.new(math.sin(a + 0.26) * 7.4, 6.9, math.cos(a + 0.26) * 7.4))
	end
	for i, d in ipairs({ 15.5, 12.8, 10.1, 7.4, 4.7, 2.2 }) do
		disc(d, 1.25, 6.9 + i * 1.2, (i % 2 == 1) and PURPLE or YELLOW)
	end
	td({ Name = "TentPole", Size = Vector3.new(0.3, 4, 0.3), Color = Color3.fromRGB(90, 60, 40), Material = Enum.Material.Wood }, CFrame.new(0, 16.2, 0))
	td({ Name = "TentFlag", Size = Vector3.new(0.15, 1.4, 2.2), Color = Color3.fromRGB(255, 70, 90) }, CFrame.new(0, 17.4, 1.1))
	-- столик с хрустальным шаром и книгой
	tp({ Name = "TentTable", Size = Vector3.new(3, 2.4, 3), Color = Color3.fromRGB(110, 40, 140), Material = Enum.Material.Fabric }, CFrame.new(0, 1.6, -1))
	local ball = td({ Name = "CrystalBall", Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8), Color = Color3.fromRGB(230, 150, 255), Material = Enum.Material.Neon, Transparency = 0.15 }, CFrame.new(0, 3.7, -1))
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(230, 150, 255)
	pl.Range = 14
	pl.Brightness = 2
	pl.Parent = ball
	td({ Name = "IndexBook", Size = Vector3.new(1.6, 0.4, 1.2), Color = Color3.fromRGB(60, 120, 255) }, CFrame.new(1, 3, 0.2) * CFrame.Angles(0, 0.4, 0))
	billboard(ball, "ИНДЕКС ПИТОМЦЕВ", Color3.fromRGB(240, 200, 255), UDim2.new(0, 260, 0, 44), Vector3.new(0, 11.5, 0), 120)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "IndexPrompt"
	prompt.ActionText = "Открыть индекс"
	prompt.ObjectText = "Шатёр гадалки"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = ball
end

-- деревянный забор от точки a до точки b (столбики + две перекладины)
local function fenceLine(a, b)
	local dir = b - a
	local len = dir.Magnitude
	if len < 1 then return end
	local n = math.max(1, math.floor(len / 3.4 + 0.5))
	for k = 0, n do
		local p = a + dir * (k / n)
		newPart({ Name = "FencePost", Size = Vector3.new(0.8, 3.4, 0.8), Position = p + Vector3.new(0, 2.1, 0), Color = WOOD, Material = Enum.Material.Wood })
		deco({ Name = "PostCap", Size = Vector3.new(1, 0.4, 1), Position = p + Vector3.new(0, 4, 0), Color = Color3.fromRGB(120, 80, 50), Material = Enum.Material.Wood })
	end
	local mid = (a + b) / 2
	for _, y in ipairs({ 1.6, 3 }) do
		newPart({ Name = "FenceRail", Size = Vector3.new(0.4, 0.5, len), CFrame = CFrame.lookAt(mid + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0)), Color = WOOD, Material = Enum.Material.Wood })
	end
end

-- Базы игроков: 3 слева, 3 справа. Ярко-зелёный пол со студами, забор, два чучела для тренировки
-- и домик для питомцев. Питомцы свободно бегают по базе (кругов-пьедесталов больше нет).
local PLOT_COLORS = {
	Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 165, 50), Color3.fromRGB(255, 220, 60),
	Color3.fromRGB(80, 210, 110), Color3.fromRGB(70, 160, 255), Color3.fromRGB(180, 110, 255),
}
local function lighten(c, k) return c:Lerp(Color3.new(1, 1, 1), k) end

local FREE_SLOTS, MAX_SLOTS = 8, 20
local function slotCost(slots) return math.floor(500 * 2.5 ^ (slots - FREE_SLOTS)) end
-- ЧУЧЕЛО для тренировки силы броска: столб, мешок-туловище с мишенью, голова-тыковка, руки-палки
local dummies = {}
local function buildDummy(pos, color, plot)
	local model = Instance.new("Model")
	model.Name = "TrainingDummy"
	local function d(props)
		props.Parent = model
		return deco(props)
	end
	newPart({ Name = "DummyBase", Size = Vector3.new(4, 0.5, 4), Position = pos + Vector3.new(0, 0.25, 0), Color = Color3.fromRGB(120, 80, 45), Material = Enum.Material.WoodPlanks, Parent = model })
	newPart({ Name = "DummyPole", Size = Vector3.new(0.7, 7.5, 0.7), Position = pos + Vector3.new(0, 3.9, 0), Color = Color3.fromRGB(140, 95, 55), Material = Enum.Material.Wood, Parent = model })
	local body = d({ Name = "DummyBody", Size = Vector3.new(3, 3.4, 1.8), Position = pos + Vector3.new(0, 5, 0), Color = Color3.fromRGB(225, 195, 120), Material = Enum.Material.Fabric })
	for k, rc in ipairs({ Color3.fromRGB(235, 60, 60), Color3.new(1, 1, 1), Color3.fromRGB(235, 60, 60) }) do
		local dd = 2.4 - (k - 1) * 0.75
		d({ Name = "DummyTarget", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12 + k * 0.02, dd, dd), CFrame = CFrame.new(pos + Vector3.new(0, 5.1, -0.92 - k * 0.02)) * CFrame.Angles(0, math.rad(90), 0), Color = rc })
	end
	d({ Name = "DummyHead", Shape = Enum.PartType.Ball, Size = Vector3.new(2.2, 2.2, 2.2), Position = pos + Vector3.new(0, 7.8, 0), Color = Color3.fromRGB(240, 150, 50), Material = Enum.Material.SmoothPlastic })
	d({ Name = "DummyStem", Size = Vector3.new(0.3, 0.6, 0.3), Position = pos + Vector3.new(0, 9.1, 0), Color = Color3.fromRGB(90, 140, 50) })
	for _, sd in ipairs({ -1, 1 }) do
		d({ Name = "DummyEye", Size = Vector3.new(0.4, 0.4, 0.1), Position = pos + Vector3.new(sd * 0.45, 8.0, -1.05), Color = Color3.fromRGB(40, 25, 20) })
		d({ Name = "DummyArm", Size = Vector3.new(2.6, 0.4, 0.4), CFrame = CFrame.new(pos + Vector3.new(sd * 2.4, 6, 0)) * CFrame.Angles(0, 0, math.rad(sd * 20)), Color = Color3.fromRGB(140, 95, 55), Material = Enum.Material.Wood })
		d({ Name = "DummyStraw", Size = Vector3.new(0.6, 0.8, 0.6), Position = pos + Vector3.new(sd * 3.7, 6.5, 0), Color = Color3.fromRGB(245, 215, 110), Material = Enum.Material.Fabric })
	end
	d({ Name = "DummyMouth", Size = Vector3.new(0.9, 0.15, 0.1), Position = pos + Vector3.new(0, 7.4, -1.08), Color = Color3.fromRGB(40, 25, 20) })
	d({ Name = "DummyRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 6, 6), CFrame = CFrame.new(pos + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Neon, Transparency = 0.4 })
	model.PrimaryPart = body
	model:SetAttribute("Dummy", true)
	billboard(body, "🎯 ЧУЧЕЛО\nкидай трос — растёт сила", Color3.fromRGB(255, 235, 150), UDim2.new(0, 230, 0, 50), Vector3.new(0, 6.4, 0), 70)
	model.Parent = MAP
	table.insert(dummies, { model = model, pos = body.Position, plot = plot })
	return model
end

local plots = {}
local PLOT_W, PLOT_D = 42, 36
local plotZs = { -52, -16, 20 }
local plotIndex = 0
local PLOT_GRASS_A = Color3.fromRGB(105, 220, 65)
local PLOT_GRASS_B = Color3.fromRGB(92, 205, 55)
for _, side in ipairs({ -1, 1 }) do
	for _, cz in ipairs(plotZs) do
		plotIndex = plotIndex + 1
		local color = PLOT_COLORS[plotIndex]
		local cx = side * (LANE_HALF + PLOT_W / 2)
		local inward = -side                      -- направление к центру площади
		local plot = { index = plotIndex, center = Vector3.new(cx, 0, cz), inward = inward, color = color, owner = nil, petModels = {} }
		-- база — это просто участок светлого пола, обнесённый деревянным забором (вход со стороны площади)
		local x0, x1 = cx - PLOT_W / 2, cx + PLOT_W / 2
		local z0, z1 = cz - PLOT_D / 2, cz + PLOT_D / 2
		if z0 > BASE_BACK_Z + 1 then fenceLine(Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0)) end
		if cz == plotZs[#plotZs] then fenceLine(Vector3.new(x0, 0, z1), Vector3.new(x1, 0, z1)) end
		local ix = cx + inward * PLOT_W / 2
		fenceLine(Vector3.new(ix, 0, z0), Vector3.new(ix, 0, cz - 7))
		fenceLine(Vector3.new(ix, 0, cz + 7), Vector3.new(ix, 0, z1))
		-- цветные столбики у входа
		for _, gz in ipairs({ cz - 7, cz + 7 }) do
			newPart({ Name = "GatePost", Size = Vector3.new(1.4, 5, 1.4), Position = Vector3.new(ix, 2.9, gz), Color = color, Material = Enum.Material.SmoothPlastic })
			deco({ Name = "GatePostCap", Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8), Position = Vector3.new(ix, 5.8, gz), Color = lighten(color, 0.3) })
		end
		deco({ Name = "PlotEntrance", Size = Vector3.new(1.2, 0.45, 14), Position = Vector3.new(ix, 0.42, cz), Color = color, Material = Enum.Material.Neon, Transparency = 0.3 })
		-- вывеска у задней стены
		local backX = cx - inward * (PLOT_W / 2 - 1.2)
		local sign = newPart({ Name = "Sign", Size = Vector3.new(1, 5, 14), Position = Vector3.new(backX, 9, cz), Color = color })
		newPart({ Name = "Post", Size = Vector3.new(1, 6.5, 1), Position = Vector3.new(backX, 3.25, cz - 6), Color = WOOD, Material = Enum.Material.Wood })
		newPart({ Name = "Post", Size = Vector3.new(1, 6.5, 1), Position = Vector3.new(backX, 3.25, cz + 6), Color = WOOD, Material = Enum.Material.Wood })
		plot.signLabel = billboard(sign, "Свободная база", Color3.new(1, 1, 1), UDim2.new(0, 300, 0, 60), Vector3.new(0, 4.5, 0))
		-- два чучела у задней стены: в них кидают трос и тренируют силу броска
		for _, oz in ipairs({ -9, 9 }) do
			buildDummy(Vector3.new(cx - inward * 12, 0.4, cz + oz), color, plot)
		end
		-- домик для питомцев: здесь покупаются места
		do
			local hx, hz = cx + inward * 16, cz - 13
			local hc = CFrame.lookAt(Vector3.new(hx, 0.4, hz), Vector3.new(hx + inward, 0.4, hz))
			local function hp(size, off, col, mat, rot)
				return newPart({ Name = "PetHouse", Size = size, CFrame = hc * CFrame.new(off) * (rot or CFrame.new()), Color = col, Material = mat or Enum.Material.WoodPlanks })
			end
			hp(Vector3.new(5, 0.4, 5), Vector3.new(0, 0.2, 0), WOOD)
			hp(Vector3.new(5, 3.6, 0.5), Vector3.new(0, 2.2, 2.25), color)
			hp(Vector3.new(0.5, 3.6, 5), Vector3.new(-2.25, 2.2, 0), color)
			hp(Vector3.new(0.5, 3.6, 5), Vector3.new(2.25, 2.2, 0), color)
			hp(Vector3.new(1.5, 3.6, 0.5), Vector3.new(-1.75, 2.2, -2.25), color)
			hp(Vector3.new(1.5, 3.6, 0.5), Vector3.new(1.75, 2.2, -2.25), color)
			hp(Vector3.new(2, 1, 0.5), Vector3.new(0, 3.5, -2.25), color)
			for _, sd in ipairs({ -1, 1 }) do
				hp(Vector3.new(3.6, 0.4, 6), Vector3.new(sd * 1.45, 4.9, 0), Color3.fromRGB(200, 60, 50), Enum.Material.Slate, CFrame.Angles(0, 0, math.rad(-sd * 38)))
			end
			local bone = deco({ Name = "PetHouseBone", Size = Vector3.new(2, 0.5, 0.5), CFrame = hc * CFrame.new(0, 5.9, -2.6), Color = Color3.new(1, 1, 1) })
			plot.houseLabel = billboard(bone, "", Color3.fromRGB(255, 240, 160), UDim2.new(0, 240, 0, 56), Vector3.new(0, 2.6, 0), 80)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Купить место питомцу"
			prompt.ObjectText = "Домик питомцев"
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = 0.3
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = bone
			plot.housePrompt = prompt
		end
		-- зона, где бегают питомцы (между чучелами и площадью)
		plot.roamCenter = Vector3.new(cx + inward * 6, 0.4, cz)
		plot.roamHalfX, plot.roamHalfZ = 9, 14
		plots[plotIndex] = plot
	end
end

-- Вход в локацию: жёлтая клетчатая полоса, большая стрелка и табличка с названием локации и таймером
for i = 0, math.floor(FOREST_HALF * 2 / 3) - 1 do
	for j = 0, 1 do
		studs({ Name = "GateStripe", Size = Vector3.new(3, 0.45, 2), Position = Vector3.new(-FOREST_HALF + 1.5 + i * 3, 0.23, GATE_Z - 3 + j * 2),
			Color = ((i + j) % 2 == 0) and Color3.fromRGB(255, 210, 40) or Color3.fromRGB(245, 175, 20) })
	end
end
local arrow = Instance.new("Model")
arrow.Name = "EntranceArrow"
for r, w in ipairs({ 8, 6.6, 5.2, 3.8, 2.4, 1 }) do
	local y = 16 - r
	local part = deco({ Name = "ArrowPart", Size = Vector3.new(w, 1.02, 1), Position = Vector3.new(0, y, GATE_Z + 2), Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic, Parent = arrow })
	deco({ Name = "ArrowEdge", Size = Vector3.new(w + 0.6, 1.02, 0.8), Position = Vector3.new(0, y, GATE_Z + 2), Color = Color3.fromRGB(20, 18, 30), Parent = arrow })
	if r == 1 then arrow.PrimaryPart = part end
end
deco({ Name = "ArrowEdge", Size = Vector3.new(8.6, 0.6, 0.8), Position = Vector3.new(0, 15.3, GATE_Z + 2), Color = Color3.fromRGB(20, 18, 30), Parent = arrow })
arrow.Parent = MAP
-- БОЛЬШАЯ ВЫВЕСКА над входом: балка между плато, на ней щит с названием локации, таймером и яйцом
local signY = 19.2
newPart({ Name = "SignBeam", Size = Vector3.new(FOREST_HALF * 2 + 34, 1.6, 1.8), Position = Vector3.new(0, signY - 0.8, GATE_Z + 1), Color = Color3.fromRGB(120, 80, 45), Material = Enum.Material.WoodPlanks })
local signBoard = newPart({ Name = "EntranceSign", Size = Vector3.new(36, 8, 1), Position = Vector3.new(0, signY + 4, GATE_Z + 1), Color = Color3.fromRGB(150, 100, 58), Material = Enum.Material.WoodPlanks })
deco({ Name = "EntranceSignFrame", Size = Vector3.new(37.4, 9.4, 0.8), Position = signBoard.Position + Vector3.new(0, 0, 0.3), Color = Color3.fromRGB(85, 55, 32), Material = Enum.Material.Wood })
for _, lx in ipairs({ -14, 14 }) do
	deco({ Name = "SignLamp", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Position = Vector3.new(lx, signY + 9, GATE_Z + 1), Color = Color3.fromRGB(255, 220, 90), Material = Enum.Material.Neon })
end
local zoneLabel, signSub
do
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front          -- лицом к спавну (-Z)
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 25
	g.LightInfluence = 0
	g.Parent = signBoard
	local function signText(y, h, color)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0.04, 0, y, 0)
		t.Size = UDim2.new(0.92, 0, h, 0)
		t.Font = FONT
		t.TextScaled = true
		t.TextColor3 = color
		t.Text = ""
		local st = Instance.new("UIStroke")
		st.Thickness = 4
		st.Color = Color3.fromRGB(30, 20, 15)
		st.Parent = t
		t.Parent = g
		return t
	end
	zoneLabel = signText(0.08, 0.5, Color3.fromRGB(255, 235, 120))
	signSub = signText(0.6, 0.32, Color3.new(1, 1, 1))
end
deco({ Name = "SafeLine", Size = Vector3.new(FOREST_HALF * 2, 0.5, 0.8), Position = Vector3.new(0, 0.48, GATE_Z), Color = Color3.fromRGB(90, 255, 150), Material = Enum.Material.Neon })
deco({ Name = "SafeLine", Size = Vector3.new(BASE_HALF_X * 2 + 4, 0.46, 0.5), Position = Vector3.new(0, 0.45, GATE_Z - 0.6), Color = Color3.fromRGB(90, 255, 150), Material = Enum.Material.Neon, Transparency = 0.35 })
do  -- надпись прямо на земле перед линией: читается, когда идёшь к входу
	local plate = deco({ Name = "SafeZoneText", Size = Vector3.new(34, 5, 0.1), CFrame = CFrame.new(0, 0.44, GATE_Z - 5) * CFrame.Angles(math.rad(90), 0, 0), Transparency = 1 })
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 25
	g.LightInfluence = 0
	g.Parent = plate
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 1, 0)
	t.Text = "🛡 БЕЗОПАСНАЯ ЗОНА 🛡"
	t.TextColor3 = Color3.fromRGB(235, 255, 240)
	t.Font = FONT
	t.TextScaled = true
	local st = Instance.new("UIStroke")
	st.Thickness = 5
	st.Color = Color3.fromRGB(20, 90, 50)
	st.Parent = t
	t.Parent = g
end
workspace:SetAttribute("GateZ", GATE_Z)

-- Лесной коридор: клетчатая трава, в конце — розовая поляна
local FTILE = 6
local fRows = math.floor((FOREST_END - GATE_Z) / FTILE)
for i = 0, (FOREST_HALF * 2) / FTILE - 1 do
	for j = 0, fRows - 1 do
		local z = GATE_Z + FTILE * (j + 0.5)
		local a, b = GRASS_A, GRASS_B
		if z > CLEARING_Z then a, b = Color3.fromRGB(255, 150, 215), Color3.fromRGB(245, 130, 200) end
		-- плитки на склоне не нужны: там лежит одна наклонная плита (ниже)
		if z < RAMP_START - 1 or z > RAMP_END + 1 then
			local tile = studs({ Name = "ForestTile", Size = Vector3.new(FTILE, 0.4, FTILE), Position = Vector3.new(-FOREST_HALF + FTILE * (i + 0.5), 0.2 + floorY(z), z),
				Color = ((i + j) % 2 == 0) and a or b })
			reg((z > CLEARING_Z) and "clear" or "floor", tile, ((i + j) % 2 == 0) and 1 or 2)
		end
	end
end
-- СКЛОН В НИЗИНУ: широкие наклонные полосы травы, посередине дорожка, по краям каменные бортики
do
	local z0, z1 = GATE_Z + FTILE * math.floor((RAMP_START - 1 - GATE_Z) / FTILE + 1), GATE_Z + FTILE * math.ceil((RAMP_END + 1 - GATE_Z) / FTILE - 1)
	local y0, y1 = floorY(z0), floorY(z1)
	local len = math.sqrt((z1 - z0) ^ 2 + (y1 - y0) ^ 2)
	local mid = Vector3.new(0, (y0 + y1) / 2 + 0.2, (z0 + z1) / 2)
	local tilt = CFrame.lookAt(mid, mid + Vector3.new(0, y1 - y0, z1 - z0))
	local strips = (FOREST_HALF * 2) / FTILE
	for i = 0, strips - 1 do
		local x = -FOREST_HALF + FTILE * (i + 0.5)
		local strip = studs({ Name = "RampTile", Size = Vector3.new(FTILE, 0.4, len + 0.6), CFrame = tilt * CFrame.new(x, 0, 0), Color = (i % 2 == 0) and GRASS_A or GRASS_B })
		reg("floor", strip, (i % 2 == 0) and 1 or 2)
	end
	local path = studs({ Name = "RampPath", Size = Vector3.new(5, 0.44, len + 0.6), CFrame = tilt * CFrame.new(0, 0.03, 0), Color = Color3.fromRGB(235, 205, 150) })
	path.CanCollide = false
	reg("path", path, 1)
	for _, ex in ipairs({ -3, 3 }) do
		reg("edge", deco({ Name = "PathEdge", Size = Vector3.new(1, 0.6, len), CFrame = tilt * CFrame.new(ex, 0.1, 0), Color = Color3.fromRGB(150, 145, 140), Material = Enum.Material.Cobblestone }))
	end
	-- светящиеся «ступеньки»-полоски поперёк склона, чтобы было видно, что это спуск
	for k = 1, 5 do
		local zz = z0 + (z1 - z0) * k / 6
		deco({ Name = "RampLine", Size = Vector3.new(FOREST_HALF * 2 - 2, 0.12, 0.5), CFrame = CFrame.new(0, floorY(zz) + 0.45, zz) * tilt.Rotation,
			Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon, Transparency = 0.45 })
	end
end
-- дорожка и отметки расстояния
for j = 0, fRows - 1 do
	local z = GATE_Z + FTILE * (j + 0.5)
	if z < CLEARING_Z - 2 and (z < RAMP_START - 1 or z > RAMP_END + 1) then
		for _, ex in ipairs({ -3, 3 }) do
			reg("edge", deco({ Name = "PathEdge", Size = Vector3.new(1, 0.6, FTILE), Position = Vector3.new(ex, 0.3 + floorY(z), z), Color = Color3.fromRGB(150, 145, 140), Material = Enum.Material.Cobblestone }))
		end
		local path = studs({ Name = "PathTile", Size = Vector3.new(5, 0.42, FTILE), Position = Vector3.new(0, 0.21 + floorY(z), z),
			Color = (j % 2 == 0) and Color3.fromRGB(235, 205, 150) or Color3.fromRGB(225, 195, 140) })
		path.CanCollide = false
		reg("path", path, (j % 2 == 0) and 1 or 2)
	end
end
for z = RAMP_END + 20, CLEARING_Z - 12, 32 do
	deco({ Name = "Marker", Size = Vector3.new(FOREST_HALF * 2, 0.45, 0.6), Position = Vector3.new(0, 0.23 + floorY(z), z), Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon, Transparency = 0.3 })
end

-- Ступенчатые склоны по бокам (как в видео) + невидимый барьер
local corridorLen = FOREST_END - GATE_Z
local corridorMid = (FOREST_END + GATE_Z) / 2
for _, side in ipairs({ -1, 1 }) do
	for step = 1, 3 do
		local x = side * (FOREST_HALF + (step - 0.5) * 6)
		local z, k = GATE_Z, 0
		while z < FOREST_END do
			local h = step * 5.5 + rng:NextInteger(-1, 1)
			local cz = z + 3
			local par = ((k + step) % 2 == 0) and 1 or 2
			local bottom = (step == 1) and floorY(cz) or 0       -- в низине стена уходит вниз до пола
			reg("dirt", newPart({ Name = "Cliff", Size = Vector3.new(6, h - bottom, 6), Position = Vector3.new(x, (h + bottom) / 2, cz),
				Color = ((k + step) % 2 == 0) and DIRT or DIRT_DARK, Material = Enum.Material.Ground }), par)
			reg("top", deco({ Name = "CliffGrass", Size = Vector3.new(6.4, 1.2, 6.2), Position = Vector3.new(x, h + 0.6, cz),
				Color = ((k + step) % 2 == 0) and GRASS_A or GRASS_B, Material = Enum.Material.Grass }), par)
			if rng:NextNumber() < 0.6 then          -- трава свисает с края, как на блочных склонах
				reg("top", deco({ Name = "GrassDrip", Size = Vector3.new(0.6, rng:NextNumber(1, 2.4), rng:NextNumber(1.5, 3.5)),
					Position = Vector3.new(x - side * 3.1, h - 0.7, cz + rng:NextNumber(-1.5, 1.5)), Color = GRASS_B, Material = Enum.Material.Grass }), 2)
			end
			z = z + 6
			k = k + 1
		end
	end
	barrier(Vector3.new(1, 240, corridorLen), Vector3.new(side * (FOREST_HALF + 0.5), 100, corridorMid))
	for z = GATE_Z + 10, FOREST_END - 6, 13 do
		tree(Vector3.new(side * (FOREST_HALF + 15 + rng:NextNumber(-1.5, 1.5)), 16.4, z + rng:NextNumber(-3, 3)), rng:NextNumber(0.9, 1.3), true)
		if rng:NextNumber() < 0.5 then
			tree(Vector3.new(side * (FOREST_HALF + 9), 10.9, z + 6), rng:NextNumber(0.6, 0.85), true)
		end
	end
	-- водопады
	for _, wz in ipairs({ GATE_Z + 70, GATE_Z + 140 }) do
		local fall = reg("water", deco({ Name = "Waterfall", Size = Vector3.new(0.6, 16.5 - floorY(wz), 7), Position = Vector3.new(side * (FOREST_HALF + 0.4), (16.5 + floorY(wz)) / 2 + 0.1, wz),
			Color = Color3.fromRGB(120, 200, 255), Material = Enum.Material.Neon, Transparency = 0.25 }))
		local mist = Instance.new("ParticleEmitter")
		mist.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
		mist.Size = NumberSequence.new(1.2, 3)
		mist.Transparency = NumberSequence.new(0.3, 1)
		mist.Rate = 25
		mist.Lifetime = NumberRange.new(0.8, 1.4)
		mist.Speed = NumberRange.new(2, 5)
		mist.EmissionDirection = Enum.NormalId.Bottom
		mist.Parent = fall
		reg("water", deco({ Name = "Pool", Size = Vector3.new(4, 0.5, 9), Position = Vector3.new(side * (FOREST_HALF - 2), 0.45 + floorY(wz), wz),
			Color = Color3.fromRGB(90, 180, 255), Material = Enum.Material.Glass, Transparency = 0.2 }))
	end
end
barrier(Vector3.new(FOREST_HALF * 2 + 2, 240, 1), Vector3.new(0, 100, FOREST_END + 0.5))
-- деревянные заборчики по краям прохода (за ними невидимая стена), с просветами у водопадов
for _, side in ipairs({ -1, 1 }) do
	for _, sg in ipairs({ { GATE_Z + 3, RAMP_START }, { RAMP_START, RAMP_START + 12 }, { RAMP_START + 12, RAMP_START + 24 }, { RAMP_START + 24, RAMP_END },
		{ RAMP_END, GATE_Z + 64 }, { GATE_Z + 76, GATE_Z + 134 }, { GATE_Z + 146, CLEARING_Z - 2 } }) do
		fenceLine(Vector3.new(side * (FOREST_HALF - 0.7), floorY(sg[1]), sg[1]), Vector3.new(side * (FOREST_HALF - 0.7), floorY(sg[2]), sg[2]))
	end
end
reg("dirt", newPart({ Name = "EndCliff", Size = Vector3.new(FOREST_HALF * 2 + 40, 22 + DROP, 8), Position = Vector3.new(0, 11 - DROP / 2, FOREST_END + 4), Color = DIRT_DARK, Material = Enum.Material.Ground }), 2)
reg("top", deco({ Name = "EndGrass", Size = Vector3.new(FOREST_HALF * 2 + 40, 1.2, 8.4), Position = Vector3.new(0, 22.2, FOREST_END + 4), Color = GRASS_A, Material = Enum.Material.Grass }), 1)

-- кристаллы и цветы вдоль коридора
local CRYSTALS = { Color3.fromRGB(120, 230, 255), Color3.fromRGB(255, 130, 220), Color3.fromRGB(180, 140, 255) }
for z = GATE_Z + 18, CLEARING_Z - 8, 18 do
	for _, side in ipairs({ -1, 1 }) do
		local cz = z + rng:NextNumber(-3, 3)
		local base = Vector3.new(side * (FOREST_HALF - 1.8), 0.4 + floorY(cz), cz)
		local ck = rng:NextInteger(1, 12)
		local c = CRYSTALS[(ck - 1) % #CRYSTALS + 1]
		for k = 1, 3 do
			local h = rng:NextNumber(2.5, 5)
			reg("crystal", deco({ Name = "Crystal", Size = Vector3.new(1, h, 1), CFrame = CFrame.new(base + Vector3.new(rng:NextNumber(-0.8, 0.8), h / 2 - 0.3, rng:NextNumber(-1, 1)))
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 3), rng:NextNumber(-0.4, 0.4)), Color = c, Material = Enum.Material.Neon, Transparency = 0.1 }), ck)
		end
	end
end
local FLOWERS = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 60), Color3.fromRGB(160, 120, 255), Color3.fromRGB(255, 255, 255) }
for _ = 1, 150 do
	local x = rng:NextNumber(-FOREST_HALF + 1.5, FOREST_HALF - 1.5)
	local z = rng:NextNumber(GATE_Z + 4, CLEARING_Z - 4)
	if math.abs(x) > 4.5 then
		if rng:NextNumber() < 0.55 then
			-- цветок: стебель + 4 лепестка + серединка
			local base = Vector3.new(x, 0.4 + floorY(z), z)
			local fk = rng:NextInteger(1, 12)
			local c = FLOWERS[(fk - 1) % #FLOWERS + 1]
			deco({ Name = "Stem", Size = Vector3.new(0.2, 1.2, 0.2), Position = base + Vector3.new(0, 0.6, 0), Color = Color3.fromRGB(70, 150, 60) })
			for _, o in ipairs({ Vector3.new(0.35, 0, 0), Vector3.new(-0.35, 0, 0), Vector3.new(0, 0, 0.35), Vector3.new(0, 0, -0.35) }) do
				reg("petal", deco({ Name = "Petal", Size = Vector3.new(0.45, 0.2, 0.45), Position = base + Vector3.new(0, 1.25, 0) + o, Color = c }), fk)
			end
			deco({ Name = "FlowerCenter", Size = Vector3.new(0.35, 0.3, 0.35), Position = base + Vector3.new(0, 1.3, 0), Color = Color3.fromRGB(255, 200, 40) })
		else
			-- пучок травы
			for k = 1, 3 do
				reg("tuft", deco({ Name = "Tuft", Size = Vector3.new(0.25, rng:NextNumber(0.8, 1.5), 0.25),
					CFrame = CFrame.new(x + rng:NextNumber(-0.4, 0.4), 0.9 + floorY(z), z + rng:NextNumber(-0.4, 0.4)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)),
					Color = Color3.fromRGB(80, 170, 60), Material = Enum.Material.Grass }))
			end
		end
	end
end

-- поляна: розовые деревья-сакуры по краям, гнездо Стража
for _, side in ipairs({ -1, 1 }) do
	for _, z in ipairs({ CLEARING_Z + 6, CLEARING_Z + 24, CLEARING_Z + 42 }) do
		reg("trunk", deco({ Name = "Trunk", Size = Vector3.new(1.2, 5, 1.2), Position = Vector3.new(side * (FOREST_HALF - 2.5), 2.9 - DROP, z), Color = Color3.fromRGB(90, 60, 50), Material = Enum.Material.Wood }))
		reg("bloom", deco({ Name = "Sakura", Size = Vector3.new(6, 3, 6), Position = Vector3.new(side * (FOREST_HALF - 2.5), 6.5 - DROP, z), Color = Color3.fromRGB(255, 170, 210), Material = Enum.Material.Grass }))
	end
end
for k = 1, 8 do
	local angle = math.rad(k * 22 - 10)
	newPart({ Name = "NestRock", Size = Vector3.new(rng:NextNumber(3, 5), rng:NextNumber(2.5, 4.5), rng:NextNumber(3, 5)),
		CFrame = CFrame.new(GUARD_HOME + Vector3.new(math.cos(angle) * 11, 1.2, 5 + math.sin(angle) * 4)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
		Color = Color3.fromRGB(110, 105, 120), Material = Enum.Material.Rock })
end
deco({ Name = "NestGlow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 16, 16),
	CFrame = CFrame.new(GUARD_HOME + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 50, 180), Material = Enum.Material.Neon, Transparency = 0.4 })


-- погода локации: невидимая плита над коридором, из неё сыплются листья / снег / искры / звёзды
local weatherPart = deco({ Name = "Weather", Size = Vector3.new(FOREST_HALF * 2 + 20, 1, FOREST_END - GATE_Z), Position = Vector3.new(0, 40, (GATE_Z + FOREST_END) / 2), Transparency = 1 })
local weather = Instance.new("ParticleEmitter")
weather.EmissionDirection = Enum.NormalId.Bottom
weather.Lifetime = NumberRange.new(6, 9)
weather.Rate = 60
weather.Parent = weatherPart
local spawnWeather = weather:Clone()
spawnWeather.Parent = deco({ Name = "SpawnWeather", Size = Vector3.new(BASE_HALF_X * 2, 1, GATE_Z - BASE_BACK_Z), Position = Vector3.new(0, 40, (GATE_Z + BASE_BACK_Z) / 2), Transparency = 1 })

---------------------------------------------------------------------
-- ПИТОМЦЫ (такой же конструктор есть в клиенте)
---------------------------------------------------------------------
local function buildPet(def, scale)
	scale = scale or 1
	local model = Instance.new("Model")
	model.Name = def.name
	local function piece(size, cf, color, material, shape)
		local p = Instance.new("Part")
		if shape then p.Shape = shape end
		p.Size = size * scale
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = size.Magnitude > 0.9
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = CFrame.new(cf.Position * scale) * cf.Rotation
		p.Parent = model
		return p
	end
	local s = def.style
	local accentMat = def.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local light = def.body:Lerp(Color3.new(1, 1, 1), 0.55)
	local dark = def.body:Lerp(Color3.new(0, 0, 0), 0.25)
	local inner = def.accent:Lerp(Color3.fromRGB(255, 150, 170), 0.5)
	-- туловище: основной блок + скруглённые «бока» и спинка
	local body = piece(Vector3.new(2, 1.8, 2.6), CFrame.new(0, 0, 0), def.body)
	body.Name = "Body"
	model.PrimaryPart = body
	piece(Vector3.new(2.12, 1.4, 2.2), CFrame.new(0, -0.05, 0.05), def.body)
	piece(Vector3.new(1.6, 0.25, 2.2), CFrame.new(0, 0.95, 0.1), dark)
	piece(Vector3.new(1.3, 0.9, 0.06), CFrame.new(0, -0.35, -1.32), light)
	-- голова: блок + щёчки по бокам + светлая мордочка
	piece(Vector3.new(1.8, 1.6, 1.6), CFrame.new(0, 1.2, -1.2), def.body)
	piece(Vector3.new(1.92, 1.2, 1.3), CFrame.new(0, 1.12, -1.18), def.body)
	piece(Vector3.new(1.1, 0.62, 0.2), CFrame.new(0, 0.82, -2.02), light)
	piece(Vector3.new(0.45, 0.35, 1.2), CFrame.new(0, 2.05, -1.1), def.body)      -- хохолок
	-- глаза: белок, зрачок, два блика; бровки; румянец
	for _, ex in ipairs({ -0.45, 0.45 }) do
		local ey = (s == "frog") and 2.12 or 1.38
		local ez = (s == "frog") and -1.55 or -2.02
		if s == "frog" then
			piece(Vector3.new(0.7, 0.7, 0.7), CFrame.new(ex * 1.2, 2.0, -1.45), def.body, nil, Enum.PartType.Ball)
		end
		piece(Vector3.new(0.54, 0.62, 0.06), CFrame.new(ex, ey, ez), Color3.new(1, 1, 1))
		piece(Vector3.new(0.38, 0.5, 0.06), CFrame.new(ex - ex * 0.08, ey - 0.05, ez - 0.03), Color3.fromRGB(25, 20, 30))
		piece(Vector3.new(0.14, 0.14, 0.05), CFrame.new(ex + 0.08, ey + 0.11, ez - 0.07), Color3.new(1, 1, 1))
		piece(Vector3.new(0.07, 0.07, 0.05), CFrame.new(ex - 0.08, ey - 0.15, ez - 0.07), Color3.new(1, 1, 1))
		if s ~= "frog" then
			piece(Vector3.new(0.4, 0.09, 0.05), CFrame.new(ex, 1.8, -2.02) * CFrame.Angles(0, 0, ex > 0 and -0.2 or 0.2), dark)
		end
		piece(Vector3.new(0.34, 0.16, 0.05), CFrame.new(ex * 1.65, 0.98, -2.02), Color3.fromRGB(255, 140, 160))
	end
	-- носик и ротик «w»
	if s == "beak" then
		piece(Vector3.new(0.5, 0.35, 0.55), CFrame.new(0, 0.95, -2.2), def.accent)
		piece(Vector3.new(0.38, 0.18, 0.4), CFrame.new(0, 0.72, -2.15), def.accent:Lerp(Color3.new(0, 0, 0), 0.2))
	else
		piece(Vector3.new(0.34, 0.22, 0.1), CFrame.new(0, 1.0, -2.14), Color3.fromRGB(60, 35, 40))
		for _, mx in ipairs({ -0.13, 0.13 }) do
			piece(Vector3.new(0.2, 0.06, 0.05), CFrame.new(mx, 0.8, -2.14) * CFrame.Angles(0, 0, mx > 0 and 0.5 or -0.5), Color3.fromRGB(60, 35, 40))
		end
	end
	-- лапки (клиент анимирует детали с именем Leg)
	for _, lx in ipairs({ -0.65, 0.65 }) do
		for _, lz in ipairs({ -0.85, 0.85 }) do
			local leg = piece(Vector3.new(0.55, 0.72, 0.55), CFrame.new(lx, -1.15, lz), (s == "beak") and def.accent or def.body)
			leg.Name = "Leg"
			leg:SetAttribute("Swing", ((lx < 0) == (lz < 0)) and 1 or -1)
		end
	end
	local tail = piece(Vector3.new(0.5, 0.5, 0.9), CFrame.new(0, 0.4, 1.6), def.accent, accentMat)
	tail.Name = "Tail"
	-- узор
	if def.pattern == "stripes" then
		for k = -1, 1 do
			piece(Vector3.new(2.16, 0.22, 0.32), CFrame.new(0, 0.55, k * 0.7 + 0.2), def.accent)
		end
		piece(Vector3.new(0.3, 0.2, 1.62), CFrame.new(0, 2.0, -1.1), def.accent)
	elseif def.pattern == "spots" then
		for _, o in ipairs({ Vector3.new(1.07, 0.3, -0.5), Vector3.new(-1.07, 0.1, 0.4), Vector3.new(1.07, -0.2, 0.7), Vector3.new(-1.07, 0.45, -0.6), Vector3.new(0.4, 0.92, 0.6), Vector3.new(-0.4, 0.92, -0.2) }) do
			local sz = (math.abs(o.Y) > 0.9) and Vector3.new(0.42, 0.06, 0.42) or Vector3.new(0.06, 0.42, 0.42)
			piece(sz, CFrame.new(o), def.accent)
		end
	end
	-- особенности вида
	if s == "long" then
		for _, ex in ipairs({ -0.45, 0.45 }) do
			piece(Vector3.new(0.4, 1.6, 0.32), CFrame.new(ex, 2.75, -1.1) * CFrame.Angles(0, 0, ex * 0.25), def.body)
			piece(Vector3.new(0.22, 1.2, 0.05), CFrame.new(ex, 2.7, -1.27) * CFrame.Angles(0, 0, ex * 0.25), inner)
		end
	elseif s == "pointy" or s == "cat" or s == "crown" or s == "bat" then
		local big = (s == "bat") and 1.5 or 1
		for _, ex in ipairs({ -0.55, 0.55 }) do
			piece(Vector3.new(0.55, 0.7, 0.3) * big, CFrame.new(ex * (big > 1 and 1.15 or 1), 2.15 + (big - 1) * 0.35, -1.1) * CFrame.Angles(0, 0, -ex * 0.3), def.body)
			piece(Vector3.new(0.3, 0.42, 0.05) * big, CFrame.new(ex * (big > 1 and 1.15 or 1), 2.12 + (big - 1) * 0.35, -1.27) * CFrame.Angles(0, 0, -ex * 0.3), inner)
		end
		if s == "cat" or s == "crown" then
			for _, ex in ipairs({ -1, 1 }) do
				for k = 0, 1 do
					piece(Vector3.new(0.6, 0.05, 0.05), CFrame.new(ex * 0.78, 0.92 + k * 0.14, -2.1) * CFrame.Angles(0, 0, ex * (k == 0 and 0.15 or -0.15)), Color3.new(1, 1, 1))
				end
			end
		end
	elseif s == "round" then
		for _, ex in ipairs({ -0.7, 0.7 }) do
			piece(Vector3.new(0.72, 0.72, 0.72), CFrame.new(ex, 2.05, -1.1), def.body, nil, Enum.PartType.Ball)
			piece(Vector3.new(0.4, 0.4, 0.4), CFrame.new(ex, 2.05, -1.32), inner, nil, Enum.PartType.Ball)
		end
	elseif s == "spikes" then
		for k = -1, 1 do
			for r = 0, 1 do
				piece(Vector3.new(0.4, 0.75, 0.4), CFrame.new(k * 0.6, 1.05 - r * 0.25, 0.3 + r * 0.8) * CFrame.Angles(math.rad(-25 - r * 15), 0, k * 0.2), def.accent)
			end
		end
	elseif s == "antlers" then
		for _, ax in ipairs({ -0.5, 0.5 }) do
			piece(Vector3.new(0.22, 1.3, 0.22), CFrame.new(ax, 2.6, -1.1), def.accent)
			piece(Vector3.new(0.9, 0.2, 0.2), CFrame.new(ax * 1.6, 3.0, -1.1), def.accent)
			piece(Vector3.new(0.2, 0.6, 0.2), CFrame.new(ax * 2.1, 3.25, -1.1), def.accent)
			piece(Vector3.new(0.4, 0.5, 0.25), CFrame.new(ax * 1.9, 2.0, -1.0) * CFrame.Angles(0, 0, -ax * 1.2), def.body)
		end
	elseif s == "horn" then
		piece(Vector3.new(0.34, 1.4, 0.34), CFrame.new(0, 2.45, -1.6) * CFrame.Angles(math.rad(-25), 0, 0), def.accent, Enum.Material.Neon)
		piece(Vector3.new(0.6, 1.2, 0.4), CFrame.new(0, 1.7, -0.2), def.accent)      -- грива
		piece(Vector3.new(0.5, 0.9, 0.35), CFrame.new(0, 1.15, 0.45), def.accent)
	elseif s == "mane" then
		piece(Vector3.new(2.6, 2.4, 0.6), CFrame.new(0, 1.2, -0.5), def.accent)
		for _, ex in ipairs({ -1.25, 1.25 }) do
			piece(Vector3.new(0.4, 1.8, 0.5), CFrame.new(ex, 1.1, -0.9), def.accent)
		end
	elseif s == "frog" then
		piece(Vector3.new(1.4, 0.12, 0.1), CFrame.new(0, 0.78, -2.06), Color3.fromRGB(60, 35, 40))
	elseif s == "beak" then
		for k = -1, 1 do
			piece(Vector3.new(0.22, 0.6, 0.22), CFrame.new(k * 0.25, 2.25, -1.3) * CFrame.Angles(math.rad(-20), 0, k * 0.4), def.accent)
		end
		for _, ex in ipairs({ -1, 1 }) do
			piece(Vector3.new(0.25, 1.2, 1.9), CFrame.new(ex * 1.12, 0.05, 0.2) * CFrame.Angles(0, 0, -ex * 0.15), dark)
		end
	elseif s == "tusk" then
		for _, ex in ipairs({ -0.35, 0.35 }) do
			piece(Vector3.new(0.2, 0.8, 0.2), CFrame.new(ex, 0.4, -2.1) * CFrame.Angles(math.rad(-10), 0, 0), def.accent)
			piece(Vector3.new(0.5, 0.35, 0.35), CFrame.new(ex * 1.8, 2.05, -1.0), dark)
		end
	elseif s == "shell" then
		piece(Vector3.new(2.5, 1.1, 2.9), CFrame.new(0, 0.85, 0.1), def.accent:Lerp(Color3.new(0, 0, 0), 0.35))
		piece(Vector3.new(1.9, 0.5, 2.3), CFrame.new(0, 1.5, 0.1), def.accent:Lerp(Color3.new(0, 0, 0), 0.2))
		for _, o in ipairs({ Vector3.new(0, 1.78, 0.1), Vector3.new(0.75, 1.55, -0.6), Vector3.new(-0.75, 1.55, 0.8) }) do
			piece(Vector3.new(0.5, 0.1, 0.5), CFrame.new(o), def.accent, Enum.Material.Neon)
		end
	end
	if s == "crown" then
		piece(Vector3.new(1.3, 0.35, 1.1), CFrame.new(0, 2.25, -1.1), Color3.fromRGB(255, 200, 40), Enum.Material.Foil)
		for _, o in ipairs({ Vector3.new(-0.5, 2.6, -1.55), Vector3.new(0, 2.65, -1.55), Vector3.new(0.5, 2.6, -1.55), Vector3.new(-0.5, 2.6, -0.65), Vector3.new(0.5, 2.6, -0.65) }) do
			piece(Vector3.new(0.25, 0.45, 0.25), CFrame.new(o), Color3.fromRGB(255, 200, 40), Enum.Material.Foil)
		end
		piece(Vector3.new(0.25, 0.25, 0.1), CFrame.new(0, 2.25, -1.68), Color3.fromRGB(255, 60, 90), Enum.Material.Neon)
	end
	if s == "wings" or s == "dragon" or s == "bat" then
		local wl = (s == "bat") and 1.5 or 1
		for _, ex in ipairs({ -1, 1 }) do
			piece(Vector3.new(0.2, 1.5 * wl, 2.3 * wl), CFrame.new(ex * (1.3 + (wl - 1) * 0.5), 0.95 + (wl - 1) * 0.3, 0.2) * CFrame.Angles(0, 0, -ex * math.rad(35)), def.accent, accentMat)
			piece(Vector3.new(0.24, 0.3, 2.4 * wl), CFrame.new(ex * (1.55 + (wl - 1) * 0.75), 1.5 + (wl - 1) * 0.6, 0.2) * CFrame.Angles(0, 0, -ex * math.rad(35)), dark)
		end
	end
	if s == "dragon" then
		for _, ex in ipairs({ -0.5, 0.5 }) do
			piece(Vector3.new(0.3, 1, 0.3), CFrame.new(ex, 2.3, -0.9) * CFrame.Angles(math.rad(30), 0, 0), def.accent, accentMat)
		end
		for k = 0, 2 do
			piece(Vector3.new(0.3, 0.45, 0.45), CFrame.new(0, 1.05 - k * 0.1, -0.2 + k * 0.75) * CFrame.Angles(math.rad(45), 0, 0), def.accent, accentMat)
		end
	end
	if def.glow then
		local pl = Instance.new("PointLight")
		pl.Color = def.accent
		pl.Range = 10
		pl.Brightness = 2
		pl.Parent = body
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(def.accent)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.3 * scale, 0)
		sparkle.Rate = 12
		sparkle.Lifetime = NumberRange.new(0.8, 1.4)
		sparkle.Speed = NumberRange.new(1, 3)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = body
	end
	return model
end

---------------------------------------------------------------------
-- ЯЙЦА (клиент анимирует покачивание, трещины, удары)
---------------------------------------------------------------------
local eggs = {}
local function surfacePoint(a, y)            -- точка на поверхности яйца (эллипсоид 3×4×3) и нормаль
	local r = 3 * math.sqrt(math.max(0, 1 - (y / 4) ^ 2))
	local p = Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
	local n = Vector3.new(p.X / 9, p.Y / 16, p.Z / 9).Unit
	return p, n
end
local EGG_SLOTS = { { pos = Vector3.new(-9, 5 - DROP, FOREST_END - 48), egg = 1 }, { pos = Vector3.new(9, 5 - DROP, FOREST_END - 34), egg = GOLDEN_EGG } }
for index, slot in ipairs(EGG_SLOTS) do
	local def = EGGS[slot.egg]
	local refs = { spots = {}, zigs = {}, orbs = {}, lights = {} }
	local model = Instance.new("Model")
	model.Name = "Egg" .. index
	local golden = slot.egg == GOLDEN_EGG
	local shell = newPart({ Name = "Shell", Size = Vector3.new(6, 8, 6), Position = slot.pos, Color = def.color,
		Material = golden and Enum.Material.Foil or Enum.Material.SmoothPlastic, Reflectance = golden and 0.15 or 0.05, Parent = model })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = shell
	model.PrimaryPart = shell
	local parts = { shell }
	local function onShell(name, size, a, y, color, material, roll)
		local p, n = surfacePoint(a, y)
		local part = deco({ Name = name, Size = size, CFrame = CFrame.lookAt(slot.pos + p, slot.pos + p + n) * CFrame.Angles(0, 0, roll or 0),
			Color = color, Material = material or Enum.Material.SmoothPlastic, Parent = model })
		table.insert(parts, part)
		return part
	end
	-- пятна, «нарисованные» на скорлупе
	for k = 1, 8 do
		local a = k * math.pi / 4 + (k % 2) * 0.3
		local y = (k % 2 == 0) and 2.1 or -1.7
		local spot = onShell("Spot", Vector3.new(1.5, 1.5, 0.4), a, y, def.spot, golden and Enum.Material.Neon or nil)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = spot
		table.insert(refs.spots, spot)
	end
	-- зигзаг-полоса по экватору
	for k = 0, 15 do
		local a = k * math.pi / 8
		local zig = onShell("Zigzag", Vector3.new(1.35, 0.32, 0.18), a, 0.2, golden and Color3.fromRGB(255, 120, 40) or Color3.fromRGB(255, 240, 120), nil, (k % 2 == 0) and 0.6 or -0.6)
		table.insert(refs.zigs, zig)
	end
	if golden then   -- камни-самоцветы на золотом яйце
		for k = 1, 4 do
			onShell("Gem", Vector3.new(0.8, 0.8, 0.5), k * math.pi / 2 + 0.4, 1, ({ Color3.fromRGB(255, 60, 90), Color3.fromRGB(80, 200, 255) })[k % 2 + 1], Enum.Material.Neon, math.rad(45))
		end
	end
	-- трещины (появляются, когда HP падает)
	local cracks = {}
	for stage = 1, 2 do
		local set = {}
		for k = 1, 3 do
			local a = rng:NextNumber(0, math.pi * 2)
			local cy = rng:NextNumber(-1.5, 2)
			local r = 3 * math.sqrt(1 - (cy / 4) ^ 2) + 0.03
			local crack = deco({ Name = "Crack", Size = Vector3.new(0.25, 2.2 + stage * 0.6, 0.25),
				CFrame = CFrame.new(slot.pos + Vector3.new(math.cos(a) * r, cy, math.sin(a) * r))
					* CFrame.Angles(0, -a, rng:NextNumber(-0.7, 0.7)),
				Color = Color3.fromRGB(30, 20, 20), Transparency = 1, Parent = model })
			table.insert(set, crack)
		end
		cracks[stage] = set
	end
	model.Parent = MAP
	model:SetAttribute("EggIndex", index)

	-- пьедестал: каменная тумба, светящийся обод, бархатная подушка, четыре столбика с огоньками
	local px, pz = slot.pos.X, slot.pos.Z
	local function disc(name, d, h, y, color, material)
		return deco({ Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, d, d),
			CFrame = CFrame.new(px, y, pz) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = material })
	end
	disc("EggPedestal", 10, 1.4, 1.0, Color3.fromRGB(120, 115, 135), Enum.Material.Slate)
	refs.stand = disc("EggStand", 10.6, 0.35, 1.75, def.color, Enum.Material.Neon)
	disc("EggCushion", 6.8, 0.7, 2.1, golden and Color3.fromRGB(170, 30, 60) or Color3.fromRGB(120, 60, 170), Enum.Material.Fabric)
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		local cx, cz2 = px + math.cos(a) * 6.5, pz + math.sin(a) * 6.5
		newPart({ Name = "EggPillar", Size = Vector3.new(1.2, 3.6, 1.2), Position = Vector3.new(cx, 2.2, cz2), Color = Color3.fromRGB(235, 230, 220), Material = Enum.Material.Marble })
		local orb = deco({ Name = "EggOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.3, 1.3), Position = Vector3.new(cx, 4.7, cz2), Color = def.color, Material = Enum.Material.Neon })
		local pl = Instance.new("PointLight")
		pl.Color = def.color
		table.insert(refs.orbs, orb)
		table.insert(refs.lights, pl)
		pl.Range = 10
		pl.Brightness = 1.5
		pl.Parent = orb
	end
	local beam = deco({ Name = "LightBeam", Shape = Enum.PartType.Cylinder, Size = Vector3.new(70, 4, 4),
		CFrame = CFrame.new(slot.pos.X, 35, slot.pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = def.color, Material = Enum.Material.Neon, Transparency = 0.82 })
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(def.color, Color3.new(1, 1, 1))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.5, 0)
	sparkle.Rate = 20
	sparkle.Lifetime = NumberRange.new(1, 2)
	sparkle.Speed = NumberRange.new(2, 5)
	sparkle.SpreadAngle = Vector2.new(30, 30)
	sparkle.Parent = beam
	refs.beam = beam
	refs.sparkle = sparkle

	-- табличка над яйцом: название, полоса HP, скорость Стража
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 240, 0, 92)
	gui.StudsOffset = Vector3.new(0, 7.5, 0)
	gui.MaxDistance = 110
	gui.LightInfluence = 0
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.42, 0)
	title.BackgroundTransparency = 1
	title.Text = def.name
	title.TextColor3 = def.color
	title.TextScaled = true
	title.Font = FONT
	local tst = Instance.new("UIStroke")
	tst.Thickness = 3
	tst.Color = Color3.fromRGB(20, 18, 30)
	tst.LineJoinMode = Enum.LineJoinMode.Round
	tst.Parent = title
	local tgr = Instance.new("UIGradient")
	tgr.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	tgr.Rotation = 90
	tgr.Parent = title
	title.Parent = gui
	refs.title = title
	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(1, 0, 0.3, 0)
	barBack.Position = UDim2.new(0, 0, 0.45, 0)
	barBack.BackgroundColor3 = Color3.fromRGB(30, 28, 40)
	Instance.new("UICorner", barBack).CornerRadius = UDim.new(1, 0)
	local bst = Instance.new("UIStroke")
	bst.Thickness = 3
	bst.Color = Color3.fromRGB(20, 18, 30)
	bst.Parent = barBack
	barBack.Parent = gui
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, 0, 1, 0)
	bar.BackgroundColor3 = Color3.fromRGB(90, 230, 90)
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	local bgr = Instance.new("UIGradient")
	bgr.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
	bgr.Rotation = 90
	bgr.Parent = bar
	bar.Parent = barBack
	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.new(1, 0, 1, 0)
	hpText.BackgroundTransparency = 1
	hpText.TextColor3 = Color3.new(1, 1, 1)
	hpText.TextStrokeTransparency = 0
	hpText.TextScaled = true
	hpText.Font = FONT
	hpText.ZIndex = 2
	hpText.Parent = barBack
	local info = Instance.new("TextLabel")
	info.Size = UDim2.new(1, 0, 0.22, 0)
	info.Position = UDim2.new(0, 0, 0.78, 0)
	info.BackgroundTransparency = 1
	info.Text = "Страж: скорость " .. def.guardianSpeed
	info.TextColor3 = Color3.fromRGB(255, 160, 160)
	info.TextStrokeTransparency = 0
	info.TextScaled = true
	info.Font = FONT
	info.Parent = gui
	refs.info = info
	gui.Parent = shell

	eggs[index] = { def = def, index = index, model = model, shell = shell, parts = parts, cracks = cracks,
		hp = def.hp, alive = true, gui = gui, bar = bar, hpText = hpText, refs = refs, golden = golden }
end


-- перекрасить яйцо под его текущее описание (яйцо локации меняется вместе с локацией)
local function paintEgg(egg)
	local def, r = egg.def, egg.refs
	egg.shell.Color = def.color
	for _, s in ipairs(r.spots) do s.Color = def.spot end
	if not egg.golden then
		for _, z in ipairs(r.zigs) do z.Color = def.spot:Lerp(Color3.new(1, 1, 1), 0.4) end
	end
	r.stand.Color = def.color
	for _, o in ipairs(r.orbs) do o.Color = def.color end
	for _, l in ipairs(r.lights) do l.Color = def.color end
	r.beam.Color = def.color
	r.sparkle.Color = ColorSequence.new(def.color, Color3.new(1, 1, 1))
	r.title.Text = def.name
	r.title.TextColor3 = def.color
	r.info.Text = "Страж: скорость " .. def.guardianSpeed
	egg.model:SetAttribute("EggName", def.name)
end
for _, egg in ipairs(eggs) do paintEgg(egg) end
local function updateEgg(egg)
	local ratio = math.clamp(egg.hp / egg.def.hp, 0, 1)
	egg.bar.Size = UDim2.new(ratio, 0, 1, 0)
	egg.bar.BackgroundColor3 = ratio > 0.5 and Color3.fromRGB(90, 230, 90) or (ratio > 0.25 and Color3.fromRGB(255, 200, 50) or Color3.fromRGB(255, 80, 60))
	egg.hpText.Text = fmt(math.max(egg.hp, 0)) .. " / " .. fmt(egg.def.hp) .. " HP"
	for stage, set in ipairs(egg.cracks) do
		local show = egg.alive and ratio < (stage == 1 and 0.66 or 0.33)
		for _, c in ipairs(set) do c.Transparency = show and 0 or 1 end
	end
end
local function setEggVisible(egg, visible)
	for _, p in ipairs(egg.parts) do p.Transparency = visible and 0 or 1 end
	egg.shell.CanCollide = visible
	egg.gui.Enabled = visible
	updateEgg(egg)
end
for _, egg in ipairs(eggs) do updateEgg(egg) end

---------------------------------------------------------------------
-- ЛОКАЦИИ: каждые BIOME_TIME секунд коридор перекрашивается, меняется погода и яйцо локации
---------------------------------------------------------------------
-- декорации локаций (сгенерировано): деталь = {форма, размер, позиция, поворот°, цвет, материал, прозрачность}
local PROP_KINDS = {
	sunflower = { {"C", {5, 0.35, 0.35}, {0, 2.5, 0}, {0, 0, 90}, {70, 160, 50}, "Grass", 0}, {"B", {1.4, 0.15, 0.7}, {0.6, 1.8, 0}, {0, 0, -25}, {80, 180, 60}, "Grass", 0}, {"B", {1.4, 0.15, 0.7}, {-0.6, 3, 0}, {0, 0, 25}, {80, 180, 60}, "Grass", 0}, {"B", {0.9, 0.5, 0.2}, {0.9, 5.3, 0}, {0, 0, 0.0}, {255, 215, 40}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.2}, {0.636, 5.936, 0}, {0, 0, 45.0}, {255, 215, 40}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.2}, {0.0, 6.2, 0}, {0, 0, 90.0}, {255, 215, 40}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.2}, {-0.636, 5.936, 0}, {0, 0, 135.0}, {255, 215, 40}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.2}, {-0.9, 5.3, 0}, {0, 0, 180.0}, {255, 215, 40}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.2}, {-0.636, 4.664, 0}, {0, 0, 225.0}, {255, 215, 40}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.2}, {-0.0, 4.4, 0}, {0, 0, 270.0}, {255, 215, 40}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.2}, {0.636, 4.664, 0}, {0, 0, 315.0}, {255, 215, 40}, "SmoothPlastic", 0}, {"C", {0.3, 1.1, 1.1}, {0, 5.3, 0}, {0, 90, 0}, {120, 75, 35}, "Fabric", 0} },
	bush = { {"S", {2.6, 2.6, 2.6}, {0, 1.1, 0}, {0, 0, 0}, {80, 190, 70}, "Grass", 0}, {"S", {2, 2, 2}, {1.1, 0.9, 0.4}, {0, 0, 0}, {95, 205, 80}, "Grass", 0}, {"S", {1.8, 1.8, 1.8}, {-1, 0.8, -0.3}, {0, 0, 0}, {70, 175, 60}, "Grass", 0}, {"S", {0.35, 0.35, 0.35}, {0.6, 1.9, -1.1}, {0, 0, 0}, {255, 70, 90}, "SmoothPlastic", 0}, {"S", {0.35, 0.35, 0.35}, {-0.7, 1.5, -1}, {0, 0, 0}, {255, 70, 90}, "SmoothPlastic", 0}, {"S", {0.35, 0.35, 0.35}, {1.5, 1.3, -0.5}, {0, 0, 0}, {255, 70, 90}, "SmoothPlastic", 0}, {"S", {0.35, 0.35, 0.35}, {0.1, 2.3, -0.6}, {0, 0, 0}, {255, 70, 90}, "SmoothPlastic", 0} },
	mushroom = { {"C", {1.6, 0.7, 0.7}, {0, 0.8, 0}, {0, 0, 90}, {250, 245, 230}, "SmoothPlastic", 0}, {"S", {2.4, 2.4, 2.4}, {0, 1.9, 0}, {0, 0, 0}, {235, 50, 50}, "SmoothPlastic", 0}, {"C", {0.2, 2.2, 2.2}, {0, 1.75, 0}, {0, 0, 90}, {250, 245, 230}, "SmoothPlastic", 0}, {"S", {0.45, 0.45, 0.45}, {0.5, 2.5, 0.4}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {0.45, 0.45, 0.45}, {-0.6, 2.5, -0.2}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {0.45, 0.45, 0.45}, {0.1, 2.5, -0.7}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {0.45, 0.45, 0.45}, {-0.2, 2.5, 0.7}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0} },
	balloon = { {"S", {6, 6, 6}, {0, 6, 0}, {0, 0, 0}, {255, 90, 90}, "SmoothPlastic", 0}, {"B", {6.05, 1, 1}, {0, 6, 0}, {0, 0, 0}, {255, 230, 70}, "SmoothPlastic", 0}, {"B", {1, 6.05, 6.05}, {0, 6, 0}, {0, 0, 0}, {80, 160, 255}, "SmoothPlastic", 0}, {"B", {1.6, 1.2, 1.6}, {0, 1.2, 0}, {0, 0, 0}, {150, 100, 60}, "Wood", 0}, {"B", {0.1, 2.2, 0.1}, {0.7, 2.6, 0.7}, {0, 0, 0}, {90, 70, 50}, "SmoothPlastic", 0}, {"B", {0.1, 2.2, 0.1}, {-0.7, 2.6, 0.7}, {0, 0, 0}, {90, 70, 50}, "SmoothPlastic", 0}, {"B", {0.1, 2.2, 0.1}, {0.7, 2.6, -0.7}, {0, 0, 0}, {90, 70, 50}, "SmoothPlastic", 0}, {"B", {0.1, 2.2, 0.1}, {-0.7, 2.6, -0.7}, {0, 0, 0}, {90, 70, 50}, "SmoothPlastic", 0} },
	snowman = { {"S", {3, 3, 3}, {0, 1.5, 0}, {0, 0, 0}, {250, 252, 255}, "Snow", 0}, {"S", {2.3, 2.3, 2.3}, {0, 3.6, 0}, {0, 0, 0}, {250, 252, 255}, "Snow", 0}, {"S", {1.7, 1.7, 1.7}, {0, 5.2, 0}, {0, 0, 0}, {250, 252, 255}, "Snow", 0}, {"B", {0.25, 0.25, 0.9}, {0, 5.15, -1.15}, {0, 0, 0}, {255, 140, 30}, "SmoothPlastic", 0}, {"S", {0.22, 0.22, 0.22}, {-0.35, 5.45, -0.75}, {0, 0, 0}, {20, 20, 25}, "SmoothPlastic", 0}, {"S", {0.22, 0.22, 0.22}, {0.35, 5.45, -0.75}, {0, 0, 0}, {20, 20, 25}, "SmoothPlastic", 0}, {"C", {0.9, 1.1, 1.1}, {0, 6.4, 0}, {0, 0, 90}, {30, 30, 35}, "SmoothPlastic", 0}, {"C", {0.15, 1.7, 1.7}, {0, 5.95, 0}, {0, 0, 90}, {30, 30, 35}, "SmoothPlastic", 0}, {"B", {2.2, 0.3, 0.35}, {0, 4.45, 0}, {0, 0, 0}, {220, 40, 50}, "Fabric", 0}, {"B", {1.8, 0.15, 0.15}, {1.6, 3.9, 0}, {0, 0, 30}, {100, 70, 45}, "Wood", 0}, {"B", {1.8, 0.15, 0.15}, {-1.6, 3.9, 0}, {0, 0, -30}, {100, 70, 45}, "Wood", 0}, {"S", {0.2, 0.2, 0.2}, {0, 3.2, -1.05}, {0, 0, 0}, {20, 20, 25}, "SmoothPlastic", 0}, {"S", {0.2, 0.2, 0.2}, {0, 3.7, -1.05}, {0, 0, 0}, {20, 20, 25}, "SmoothPlastic", 0}, {"S", {0.2, 0.2, 0.2}, {0, 4.1, -1.05}, {0, 0, 0}, {20, 20, 25}, "SmoothPlastic", 0} },
	icespike = { {"B", {0.9, 5, 0.9}, {0, 2.5, 0}, {0, 0, 0}, {190, 235, 255}, "Glass", 0.1}, {"B", {0.9, 3.2, 0.9}, {0.8, 1.6, 0.3}, {10, 0, -15}, {190, 235, 255}, "Glass", 0.1}, {"B", {0.9, 3.8, 0.9}, {-0.7, 1.9, -0.2}, {-8, 0, 14}, {190, 235, 255}, "Glass", 0.1}, {"B", {0.9, 2.4, 0.9}, {0.2, 1.2, -0.8}, {-18, 0, 4}, {190, 235, 255}, "Glass", 0.1} },
	present = { {"B", {2, 1.8, 2}, {0, 0.9, 0}, {0, 0, 0}, {220, 50, 60}, "SmoothPlastic", 0}, {"B", {2.05, 1.85, 0.4}, {0, 0.9, 0}, {0, 0, 0}, {255, 220, 60}, "SmoothPlastic", 0}, {"B", {0.4, 1.85, 2.05}, {0, 0.9, 0}, {0, 0, 0}, {255, 220, 60}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.3}, {-0.4, 2, 0}, {0, 0, 30}, {255, 220, 60}, "SmoothPlastic", 0}, {"B", {0.9, 0.5, 0.3}, {0.4, 2, 0}, {0, 0, -30}, {255, 220, 60}, "SmoothPlastic", 0} },
	pine = { {"C", {2, 0.9, 0.9}, {0, 1, 0}, {0, 0, 90}, {100, 70, 45}, "Wood", 0}, {"C", {1.6, 5, 5}, {0, 2.6, 0}, {0, 0, 90}, {40, 120, 70}, "Grass", 0}, {"C", {0.4, 4.25, 4.25}, {0, 3.5, 0}, {0, 0, 90}, {250, 252, 255}, "Snow", 0}, {"C", {1.6, 3.8, 3.8}, {0, 4.3, 0}, {0, 0, 90}, {40, 120, 70}, "Grass", 0}, {"C", {0.4, 3.23, 3.23}, {0, 5.2, 0}, {0, 0, 90}, {250, 252, 255}, "Snow", 0}, {"C", {1.6, 2.6, 2.6}, {0, 5.9, 0}, {0, 0, 90}, {40, 120, 70}, "Grass", 0}, {"C", {0.4, 2.21, 2.21}, {0, 6.8, 0}, {0, 0, 90}, {250, 252, 255}, "Snow", 0}, {"C", {1.6, 1.4, 1.4}, {0, 7.3, 0}, {0, 0, 90}, {40, 120, 70}, "Grass", 0}, {"C", {0.4, 1.19, 1.19}, {0, 8.2, 0}, {0, 0, 90}, {250, 252, 255}, "Snow", 0} },
	bigflake = { {"B", {8, 0.6, 0.6}, {0, 0, 0}, {0, 0, 0}, {210, 245, 255}, "Neon", 0.15}, {"B", {8, 0.6, 0.6}, {0, 0, 0}, {0, 0, 60}, {210, 245, 255}, "Neon", 0.15}, {"B", {8, 0.6, 0.6}, {0, 0, 0}, {0, 0, 120}, {210, 245, 255}, "Neon", 0.15}, {"S", {1.6, 1.6, 1.6}, {0, 0, 0}, {0, 0, 0}, {255, 255, 255}, "Neon", 0} },
	palm = { {"B", {0.8, 1.3, 0.8}, {0.0, 0.65, 0}, {0, 0, 0}, {140, 100, 60}, "Wood", 0}, {"B", {0.8, 1.3, 0.8}, {0.18, 1.9, 0}, {0, 0, -4}, {140, 100, 60}, "Wood", 0}, {"B", {0.8, 1.3, 0.8}, {0.36, 3.15, 0}, {0, 0, -8}, {140, 100, 60}, "Wood", 0}, {"B", {0.8, 1.3, 0.8}, {0.54, 4.4, 0}, {0, 0, -12}, {140, 100, 60}, "Wood", 0}, {"B", {0.8, 1.3, 0.8}, {0.72, 5.65, 0}, {0, 0, -16}, {140, 100, 60}, "Wood", 0}, {"B", {0.8, 1.3, 0.8}, {0.9, 6.9, 0}, {0, 0, -20}, {140, 100, 60}, "Wood", 0}, {"B", {0.8, 1.3, 0.8}, {1.08, 8.15, 0}, {0, 0, -24}, {140, 100, 60}, "Wood", 0}, {"B", {4.5, 0.25, 1.3}, {3.5, 9.2, 0.0}, {0, -0.0, -18}, {50, 170, 60}, "Grass", 0}, {"B", {4.5, 0.25, 1.3}, {2.4, 9.027, 1.905}, {0, -60.0, -18}, {50, 170, 60}, "Grass", 0}, {"B", {4.5, 0.25, 1.3}, {0.2, 9.027, 1.905}, {0, -120.0, -18}, {50, 170, 60}, "Grass", 0}, {"B", {4.5, 0.25, 1.3}, {-0.9, 9.2, 0.0}, {0, -180.0, -18}, {50, 170, 60}, "Grass", 0}, {"B", {4.5, 0.25, 1.3}, {0.2, 9.027, -1.905}, {0, -240.0, -18}, {50, 170, 60}, "Grass", 0}, {"B", {4.5, 0.25, 1.3}, {2.4, 9.027, -1.905}, {0, -300.0, -18}, {50, 170, 60}, "Grass", 0}, {"S", {0.7, 0.7, 0.7}, {1.1, 8.6, 0.4}, {0, 0, 0}, {120, 80, 40}, "SmoothPlastic", 0}, {"S", {0.7, 0.7, 0.7}, {1.6, 8.5, -0.3}, {0, 0, 0}, {120, 80, 40}, "SmoothPlastic", 0} },
	fern = { {"B", {0.5, 0.2, 3.4}, {1.4, 0.9, 0.0}, {25, 90.0, 0}, {60, 180, 60}, "Grass", 0}, {"B", {0.5, 0.2, 3.4}, {0.873, 0.9, 1.095}, {25, 38.571, 0}, {60, 180, 60}, "Grass", 0}, {"B", {0.5, 0.2, 3.4}, {-0.312, 0.9, 1.365}, {25, -12.857, 0}, {60, 180, 60}, "Grass", 0}, {"B", {0.5, 0.2, 3.4}, {-1.261, 0.9, 0.607}, {25, -64.286, 0}, {60, 180, 60}, "Grass", 0}, {"B", {0.5, 0.2, 3.4}, {-1.261, 0.9, -0.607}, {25, -115.714, 0}, {60, 180, 60}, "Grass", 0}, {"B", {0.5, 0.2, 3.4}, {-0.312, 0.9, -1.365}, {25, -167.143, 0}, {60, 180, 60}, "Grass", 0}, {"B", {0.5, 0.2, 3.4}, {0.873, 0.9, -1.095}, {25, -218.571, 0}, {60, 180, 60}, "Grass", 0} },
	totem = { {"B", {2, 2, 2}, {0, 1, 0}, {0, 0, 0}, {160, 90, 50}, "Wood", 0}, {"B", {2, 2, 2}, {0, 3, 0}, {0, 0, 0}, {60, 160, 150}, "Wood", 0}, {"B", {2, 2, 2}, {0, 5, 0}, {0, 0, 0}, {200, 70, 60}, "Wood", 0}, {"B", {0.5, 0.5, 0.1}, {-0.5, 1.4, -1.02}, {0, 0, 0}, {255, 230, 80}, "Neon", 0}, {"B", {0.5, 0.5, 0.1}, {0.5, 1.4, -1.02}, {0, 0, 0}, {255, 230, 80}, "Neon", 0}, {"B", {0.5, 0.5, 0.1}, {-0.5, 3.4, -1.02}, {0, 0, 0}, {255, 230, 80}, "Neon", 0}, {"B", {0.5, 0.5, 0.1}, {0.5, 3.4, -1.02}, {0, 0, 0}, {255, 230, 80}, "Neon", 0}, {"B", {0.5, 0.5, 0.1}, {-0.5, 5.4, -1.02}, {0, 0, 0}, {255, 230, 80}, "Neon", 0}, {"B", {0.5, 0.5, 0.1}, {0.5, 5.4, -1.02}, {0, 0, 0}, {255, 230, 80}, "Neon", 0}, {"B", {3.6, 0.6, 1}, {0, 6.3, 0}, {0, 0, 0}, {255, 190, 40}, "Wood", 0} },
	temple = { {"B", {12.0, 2, 12.0}, {0, 1, 0}, {0, 0, 0}, {110, 140, 100}, "Slate", 0}, {"B", {9.4, 2, 9.4}, {0, 3, 0}, {0, 0, 0}, {95, 125, 90}, "Slate", 0}, {"B", {6.8, 2, 6.8}, {0, 5, 0}, {0, 0, 0}, {110, 140, 100}, "Slate", 0}, {"B", {4.2, 2, 4.2}, {0, 7, 0}, {0, 0, 0}, {95, 125, 90}, "Slate", 0}, {"B", {2, 1.5, 0.2}, {0, 8.8, -1.6}, {0, 0, 0}, {30, 30, 30}, "SmoothPlastic", 0}, {"B", {3.2, 1.6, 3.2}, {0, 8.8, 0}, {0, 0, 0}, {255, 200, 60}, "Foil", 0} },
	cactus = { {"C", {5, 1.3, 1.3}, {0, 2.5, 0}, {0, 0, 90}, {70, 160, 70}, "Grass", 0}, {"C", {1.6, 0.9, 0.9}, {1.1, 2.6, 0}, {0, 0, 90}, {70, 160, 70}, "Grass", 0}, {"C", {1, 0.9, 0.9}, {0.75, 2, 0}, {0, 0, 0}, {70, 160, 70}, "Grass", 0}, {"C", {1.6, 0.9, 0.9}, {-1.1, 3.4, 0}, {0, 0, 90}, {70, 160, 70}, "Grass", 0}, {"C", {1, 0.9, 0.9}, {-0.75, 2.8, 0}, {0, 0, 0}, {70, 160, 70}, "Grass", 0}, {"S", {0.6, 0.6, 0.6}, {0, 5.1, 0}, {0, 0, 0}, {255, 110, 170}, "SmoothPlastic", 0} },
	rock = { {"B", {2.6, 1.6, 2.2}, {0, 0.8, 0}, {0, 20, 8}, {205, 160, 105}, "Sandstone", 0}, {"B", {1.6, 1.1, 1.6}, {1.4, 0.55, 0.5}, {10, -15, 0}, {190, 145, 95}, "Sandstone", 0} },
	skull = { {"B", {1.6, 1.3, 1.6}, {0, 0.65, 0}, {0, 0, 0}, {245, 238, 220}, "SmoothPlastic", 0}, {"B", {0.4, 0.4, 0.1}, {-0.35, 0.75, -0.82}, {0, 0, 0}, {30, 25, 25}, "SmoothPlastic", 0}, {"B", {0.4, 0.4, 0.1}, {0.35, 0.75, -0.82}, {0, 0, 0}, {30, 25, 25}, "SmoothPlastic", 0}, {"B", {2.6, 0.25, 0.25}, {0, 0.15, 1}, {0, 20, 0}, {245, 238, 220}, "SmoothPlastic", 0} },
	pyramid = { {"B", {14.0, 2.2, 14.0}, {0, 1.1, 0}, {0, 0, 0}, {230, 195, 120}, "Sandstone", 0}, {"B", {11.2, 2.2, 11.2}, {0, 3.3, 0}, {0, 0, 0}, {215, 178, 105}, "Sandstone", 0}, {"B", {8.4, 2.2, 8.4}, {0, 5.5, 0}, {0, 0, 0}, {230, 195, 120}, "Sandstone", 0}, {"B", {5.6, 2.2, 5.6}, {0, 7.7, 0}, {0, 0, 0}, {215, 178, 105}, "Sandstone", 0}, {"B", {2.8, 2.2, 2.8}, {0, 9.9, 0}, {0, 0, 0}, {230, 195, 120}, "Sandstone", 0}, {"B", {1.2, 1.2, 1.2}, {0, 11.6, 0}, {0, 0, 0}, {255, 215, 60}, "Foil", 0} },
	coral = { {"C", {1.8, 0.6, 0.6}, {0, 0.9, 0}, {0, 0, 90}, {255, 110, 150}, "SmoothPlastic", 0}, {"B", {0.45, 2.2, 0.45}, {0.5, 2.4, 0}, {0, 0, -25}, {255, 110, 150}, "SmoothPlastic", 0}, {"B", {0.45, 1.8, 0.45}, {-0.5, 2.2, 0.2}, {0, 0, 30}, {255, 140, 170}, "SmoothPlastic", 0}, {"B", {0.4, 1.5, 0.4}, {0, 2.6, -0.5}, {25, 0, 0}, {255, 90, 130}, "SmoothPlastic", 0}, {"S", {0.6, 0.6, 0.6}, {0.95, 3.4, 0}, {0, 0, 0}, {255, 170, 200}, "SmoothPlastic", 0}, {"S", {0.6, 0.6, 0.6}, {-0.95, 3.1, 0.2}, {0, 0, 0}, {255, 170, 200}, "SmoothPlastic", 0}, {"S", {0.6, 0.6, 0.6}, {0, 3.3, -0.85}, {0, 0, 0}, {255, 170, 200}, "SmoothPlastic", 0} },
	seaweed = { {"B", {0.5, 1.1, 0.3}, {-0.4, 0.55, 0}, {0, 0, 0.0}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {-0.126, 1.6, 0}, {0, 0, 14.1}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {-0.059, 2.65, 0}, {0, 0, 17.529}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {-0.25, 3.7, 0}, {0, 0, 7.693}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {-0.555, 4.75, 0}, {0, 0, -7.965}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {0.5, 0.55, 0}, {0, 0, 0.0}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {0.774, 1.6, 0}, {0, 0, 14.1}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {0.841, 2.65, 0}, {0, 0, 17.529}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {0.65, 3.7, 0}, {0, 0, 7.693}, {60, 170, 90}, "Grass", 0}, {"B", {0.5, 1.1, 0.3}, {0.345, 4.75, 0}, {0, 0, -7.965}, {60, 170, 90}, "Grass", 0} },
	clam = { {"B", {2.4, 0.5, 2}, {0, 0.25, 0}, {0, 0, 0}, {240, 200, 220}, "SmoothPlastic", 0}, {"B", {2.4, 0.5, 2}, {0, 0.9, 0.6}, {-35, 0, 0}, {250, 215, 230}, "SmoothPlastic", 0}, {"S", {0.7, 0.7, 0.7}, {0, 0.7, -0.2}, {0, 0, 0}, {255, 255, 255}, "Glass", 0} },
	chest = { {"B", {2.4, 1.3, 1.6}, {0, 0.65, 0}, {0, 0, 0}, {150, 95, 50}, "Wood", 0}, {"B", {2.4, 0.8, 1.6}, {0, 1.6, 0.4}, {-30, 0, 0}, {150, 95, 50}, "Wood", 0}, {"B", {2.45, 0.25, 1.65}, {0, 0.95, 0}, {0, 0, 0}, {255, 200, 40}, "Foil", 0}, {"S", {0.5, 0.5, 0.5}, {-0.4, 1.35, -0.3}, {0, 0, 0}, {255, 220, 60}, "Foil", 0}, {"S", {0.5, 0.5, 0.5}, {0.3, 1.4, -0.1}, {0, 0, 0}, {255, 220, 60}, "Foil", 0}, {"S", {0.4, 0.4, 0.4}, {0, 1.4, -0.55}, {0, 0, 0}, {120, 230, 255}, "Neon", 0} },
	jelly = { {"S", {4, 4, 4}, {0, 0, 0}, {0, 0, 0}, {255, 140, 230}, "Neon", 0.35}, {"B", {0.2, 3, 0.2}, {1.0, -2.4, 0.0}, {0, 0, 0}, {255, 170, 240}, "Neon", 0.3}, {"B", {0.2, 4, 0.2}, {0.54, -2.4, 0.841}, {0, 0, 0}, {255, 170, 240}, "Neon", 0.3}, {"B", {0.2, 3, 0.2}, {-0.416, -2.4, 0.909}, {0, 0, 0}, {255, 170, 240}, "Neon", 0.3}, {"B", {0.2, 4, 0.2}, {-0.99, -2.4, 0.141}, {0, 0, 0}, {255, 170, 240}, "Neon", 0.3}, {"B", {0.2, 3, 0.2}, {-0.654, -2.4, -0.757}, {0, 0, 0}, {255, 170, 240}, "Neon", 0.3}, {"B", {0.2, 4, 0.2}, {0.284, -2.4, -0.959}, {0, 0, 0}, {255, 170, 240}, "Neon", 0.3} },
	obsidian = { {"B", {1, 4.5, 1}, {0, 2.25, 0}, {0, 0, 0}, {35, 25, 40}, "Glass", 0}, {"B", {1, 2.8, 1}, {0.8, 1.4, 0.4}, {10, 0, -18}, {35, 25, 40}, "Glass", 0}, {"B", {1, 3.4, 1}, {-0.8, 1.7, -0.2}, {-10, 0, 16}, {35, 25, 40}, "Glass", 0}, {"B", {0.15, 3, 0.15}, {0, 1.8, -0.52}, {0, 0, 0}, {255, 110, 20}, "Neon", 0} },
	lavapool = { {"C", {0.3, 5, 5}, {0, 0.15, 0}, {0, 0, 90}, {255, 100, 20}, "Neon", 0}, {"C", {0.4, 5.8, 5.8}, {0, 0.1, 0}, {0, 0, 90}, {60, 40, 40}, "Basalt", 0}, {"S", {0.8, 0.8, 0.8}, {2.5, 0.6, 1}, {0, 0, 0}, {60, 45, 45}, "Basalt", 0}, {"S", {0.8, 0.8, 0.8}, {-2.4, 0.6, -1.2}, {0, 0, 0}, {60, 45, 45}, "Basalt", 0}, {"S", {0.8, 0.8, 0.8}, {0.5, 0.6, -2.7}, {0, 0, 0}, {60, 45, 45}, "Basalt", 0}, {"S", {0.8, 0.8, 0.8}, {-1, 0.6, 2.6}, {0, 0, 0}, {60, 45, 45}, "Basalt", 0} },
	ventrock = { {"B", {2.4, 2, 2.4}, {0, 1, 0}, {0, 30, 0}, {70, 50, 50}, "Basalt", 0}, {"B", {0.2, 2.05, 0.2}, {0.6, 1, -1}, {0, 30, 15}, {255, 120, 20}, "Neon", 0}, {"B", {0.2, 2.05, 0.2}, {-0.6, 1, -0.9}, {0, 30, -10}, {255, 120, 20}, "Neon", 0}, {"B", {1.2, 1.2, 1.2}, {0, 2.4, 0}, {20, 40, 10}, {60, 45, 45}, "Basalt", 0} },
	volcano = { {"C", {3, 14, 14}, {0, 1.5, 0}, {0, 0, 90}, {80, 55, 50}, "Basalt", 0}, {"C", {3, 11, 11}, {0, 4.5, 0}, {0, 0, 90}, {80, 55, 50}, "Basalt", 0}, {"C", {3, 8, 8}, {0, 7.5, 0}, {0, 0, 90}, {80, 55, 50}, "Basalt", 0}, {"C", {3, 5, 5}, {0, 10.5, 0}, {0, 0, 90}, {80, 55, 50}, "Basalt", 0}, {"C", {0.4, 3.2, 3.2}, {0, 12.1, 0}, {0, 0, 90}, {255, 100, 20}, "Neon", 0} },
	cane = { {"B", {0.6, 1, 0.6}, {0, 0.5, 0}, {0, 0, 0}, {230, 40, 50}, "SmoothPlastic", 0}, {"B", {0.6, 1, 0.6}, {0, 1.5, 0}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"B", {0.6, 1, 0.6}, {0, 2.5, 0}, {0, 0, 0}, {230, 40, 50}, "SmoothPlastic", 0}, {"B", {0.6, 1, 0.6}, {0, 3.5, 0}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"B", {0.6, 1, 0.6}, {0, 4.5, 0}, {0, 0, 0}, {230, 40, 50}, "SmoothPlastic", 0}, {"B", {0.6, 1, 0.6}, {0, 5.5, 0}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"B", {0.6, 0.9, 0.6}, {0.643, 6.453, 0}, {0, 0, -54.0}, {255, 255, 255}, "SmoothPlastic", 0}, {"B", {0.6, 0.9, 0.6}, {0.353, 6.693, 0}, {0, 0, 9.0}, {230, 40, 50}, "SmoothPlastic", 0}, {"B", {0.6, 0.9, 0.6}, {0.115, 6.285, 0}, {0, 0, 72.0}, {255, 255, 255}, "SmoothPlastic", 0} },
	lolly = { {"C", {4, 0.3, 0.3}, {0, 2, 0}, {0, 0, 90}, {255, 255, 255}, "SmoothPlastic", 0}, {"C", {0.4, 3, 3}, {0, 5.2, 0}, {0, 90, 0}, {255, 90, 180}, "SmoothPlastic", 0}, {"C", {0.45, 2, 2}, {0, 5.2, 0}, {0, 90, 0}, {255, 240, 120}, "SmoothPlastic", 0}, {"C", {0.5, 1, 1}, {0, 5.2, 0}, {0, 90, 0}, {120, 220, 255}, "SmoothPlastic", 0} },
	gumdrop = { {"S", {2.4, 2.4, 2.4}, {0, 0.7, 0}, {0, 0, 0}, {140, 230, 120}, "Glass", 0.1}, {"C", {0.6, 2.4, 2.4}, {0, 0.3, 0}, {0, 0, 90}, {140, 230, 120}, "Glass", 0.1}, {"S", {0.25, 0.25, 0.25}, {1.0, 1.3, 0.0}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {0.25, 0.25, 0.25}, {0.54, 1.3, 0.841}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {0.25, 0.25, 0.25}, {-0.416, 1.3, 0.909}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {0.25, 0.25, 0.25}, {-0.99, 1.3, 0.141}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {0.25, 0.25, 0.25}, {-0.654, 1.3, -0.757}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {0.25, 0.25, 0.25}, {0.284, 1.3, -0.959}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0} },
	cupcake = { {"C", {1.4, 2.2, 2.2}, {0, 0.7, 0}, {0, 0, 90}, {255, 170, 200}, "SmoothPlastic", 0}, {"S", {2.4, 2.4, 2.4}, {0, 1.8, 0}, {0, 0, 0}, {255, 250, 240}, "SmoothPlastic", 0}, {"S", {1.6, 1.6, 1.6}, {0, 2.6, 0}, {0, 0, 0}, {255, 250, 240}, "SmoothPlastic", 0}, {"S", {0.6, 0.6, 0.6}, {0, 3.4, 0}, {0, 0, 0}, {230, 30, 60}, "SmoothPlastic", 0} },
	cake = { {"C", {2.5, 10, 10}, {0, 1.25, 0}, {0, 0, 90}, {255, 170, 200}, "SmoothPlastic", 0}, {"C", {2.5, 7, 7}, {0, 3.75, 0}, {0, 0, 90}, {255, 250, 240}, "SmoothPlastic", 0}, {"C", {2.5, 4, 4}, {0, 6.25, 0}, {0, 0, 90}, {170, 120, 80}, "SmoothPlastic", 0}, {"C", {0.4, 10.2, 10.2}, {0, 2.6, 0}, {0, 0, 90}, {255, 255, 255}, "SmoothPlastic", 0}, {"C", {0.4, 7.2, 7.2}, {0, 5.1, 0}, {0, 0, 90}, {255, 255, 255}, "SmoothPlastic", 0}, {"C", {0.4, 4.2, 4.2}, {0, 7.6, 0}, {0, 0, 90}, {255, 255, 255}, "SmoothPlastic", 0}, {"C", {1.5, 0.3, 0.3}, {0.8, 8.3, 0}, {0, 0, 90}, {255, 240, 200}, "SmoothPlastic", 0}, {"C", {1.5, 0.3, 0.3}, {-0.8, 8.3, 0}, {0, 0, 90}, {255, 240, 200}, "SmoothPlastic", 0}, {"C", {1.5, 0.3, 0.3}, {0, 8.3, 0.8}, {0, 0, 90}, {255, 240, 200}, "SmoothPlastic", 0}, {"S", {0.4, 0.4, 0.4}, {0.8, 9.2, 0}, {0, 0, 0}, {255, 200, 40}, "Neon", 0}, {"S", {0.4, 0.4, 0.4}, {-0.8, 9.2, 0}, {0, 0, 0}, {255, 200, 40}, "Neon", 0}, {"S", {0.4, 0.4, 0.4}, {0, 9.2, 0.8}, {0, 0, 0}, {255, 200, 40}, "Neon", 0} },
	pumpkin = { {"S", {2.6, 2.6, 2.6}, {0, 1.2, 0}, {0, 0, 0}, {255, 130, 20}, "SmoothPlastic", 0}, {"S", {2.2, 2.2, 2.2}, {0.6, 1.1, 0}, {0, 0, 0}, {240, 115, 15}, "SmoothPlastic", 0}, {"S", {2.2, 2.2, 2.2}, {-0.6, 1.1, 0}, {0, 0, 0}, {240, 115, 15}, "SmoothPlastic", 0}, {"C", {0.7, 0.3, 0.3}, {0, 2.6, 0}, {0, 0, 90}, {70, 110, 40}, "Wood", 0}, {"B", {0.45, 0.45, 0.1}, {-0.5, 1.4, -1.3}, {0, 0, 45}, {255, 230, 80}, "Neon", 0}, {"B", {0.45, 0.45, 0.1}, {0.5, 1.4, -1.3}, {0, 0, 45}, {255, 230, 80}, "Neon", 0}, {"B", {1.2, 0.25, 0.1}, {0, 0.8, -1.3}, {0, 0, 0}, {255, 230, 80}, "Neon", 0} },
	tomb = { {"B", {1.8, 2.4, 0.5}, {0, 1.2, 0}, {0, 0, 0}, {130, 130, 145}, "Slate", 0}, {"C", {0.5, 1.8, 1.8}, {0, 2.4, 0}, {0, 90, 0}, {130, 130, 145}, "Slate", 0}, {"B", {1, 0.15, 0.06}, {0, 1.6, -0.28}, {0, 0, 0}, {60, 60, 70}, "SmoothPlastic", 0}, {"B", {0.15, 0.8, 0.06}, {0, 1.6, -0.28}, {0, 0, 0}, {60, 60, 70}, "SmoothPlastic", 0}, {"B", {2.2, 0.3, 1.6}, {0, 0.15, -0.6}, {0, 0, 0}, {70, 90, 50}, "Grass", 0} },
	deadtree = { {"B", {0.8, 6, 0.8}, {0, 3, 0}, {0, 0, 0}, {55, 40, 45}, "Wood", 0}, {"B", {0.4, 2.6, 0.4}, {0.9, 5, 0}, {0, 0, -40}, {55, 40, 45}, "Wood", 0}, {"B", {0.4, 2.2, 0.4}, {-0.8, 4.2, 0}, {0, 0, 45}, {55, 40, 45}, "Wood", 0}, {"B", {0.3, 1.6, 0.3}, {0.2, 6.5, 0.4}, {25, 0, -10}, {55, 40, 45}, "Wood", 0} },
	cauldron = { {"S", {2.4, 2.4, 2.4}, {0, 1.1, 0}, {0, 0, 0}, {40, 40, 45}, "Metal", 0}, {"C", {0.25, 2.2, 2.2}, {0, 1.95, 0}, {0, 0, 90}, {120, 255, 80}, "Neon", 0}, {"S", {0.4, 0.4, 0.4}, {0.3, 2.3, 0.2}, {0, 0, 0}, {150, 255, 110}, "Neon", 0.2}, {"S", {0.4, 0.4, 0.4}, {-0.4, 2.3, -0.1}, {0, 0, 0}, {150, 255, 110}, "Neon", 0.2} },
	moon = { {"S", {9, 9, 9}, {0, 0, 0}, {0, 0, 0}, {255, 240, 190}, "Neon", 0}, {"S", {2, 2, 2}, {1.8, 1.6, -4}, {0, 0, 0}, {230, 215, 165}, "SmoothPlastic", 0}, {"S", {1.4, 1.4, 1.4}, {-2, -1, -3.9}, {0, 0, 0}, {230, 215, 165}, "SmoothPlastic", 0} },
	crystal = { {"B", {0.9, 4, 0.9}, {0, 2.0, 0}, {0, 0, 0}, {120, 240, 255}, "Neon", 0.15}, {"B", {0.9, 2.6, 0.9}, {0.8, 1.3, 0.3}, {8, 0, -18}, {255, 130, 240}, "Neon", 0.15}, {"B", {0.9, 3, 0.9}, {-0.7, 1.5, -0.3}, {-8, 0, 16}, {180, 140, 255}, "Neon", 0.15} },
	rocket = { {"C", {5, 1.8, 1.8}, {0, 3, 0}, {0, 0, 90}, {240, 240, 245}, "SmoothPlastic", 0}, {"C", {1.4, 1.2, 1.2}, {0, 6.2, 0}, {0, 0, 90}, {230, 50, 60}, "SmoothPlastic", 0}, {"C", {0.8, 0.6, 0.6}, {0, 7.2, 0}, {0, 0, 90}, {230, 50, 60}, "SmoothPlastic", 0}, {"S", {0.8, 0.8, 0.8}, {0, 4.2, -0.85}, {0, 0, 0}, {120, 200, 255}, "Glass", 0}, {"B", {0.2, 1.6, 1.2}, {1.0, 1.2, 0.0}, {0, -0.0, 0}, {230, 50, 60}, "SmoothPlastic", 0}, {"B", {0.2, 1.6, 1.2}, {-0.496, 1.2, 0.868}, {0, -119.748, 0}, {230, 50, 60}, "SmoothPlastic", 0}, {"B", {0.2, 1.6, 1.2}, {-0.499, 1.2, -0.867}, {0, -240.069, 0}, {230, 50, 60}, "SmoothPlastic", 0}, {"C", {0.6, 1.2, 1.2}, {0, 0.3, 0}, {0, 0, 90}, {255, 150, 40}, "Neon", 0} },
	dish = { {"C", {1.5, 0.4, 0.4}, {0, 0.75, 0}, {0, 0, 90}, {170, 170, 180}, "Metal", 0}, {"C", {0.4, 3, 3}, {0, 2.1, 0}, {0, 0, 50}, {220, 220, 230}, "Metal", 0}, {"S", {0.4, 0.4, 0.4}, {0.6, 2.6, 0}, {0, 0, 0}, {255, 60, 60}, "Neon", 0} },
	planet = { {"S", {8, 8, 8}, {0, 0, 0}, {0, 0, 0}, {140, 100, 255}, "SmoothPlastic", 0}, {"C", {0.2, 13, 13}, {0, 0, 0}, {20, 0, 70}, {120, 240, 255}, "Neon", 0.3}, {"S", {1.8, 1.8, 1.8}, {6, 3, 0}, {0, 0, 0}, {255, 180, 120}, "SmoothPlastic", 0} },
	cloud = { {"S", {3, 3, 3}, {0, 1.4, 0}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {2.4, 2.4, 2.4}, {1.6, 1.1, 0.2}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {2.4, 2.4, 2.4}, {-1.6, 1.1, -0.2}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {2, 2, 2}, {0.6, 2.4, 0}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0}, {"S", {1.8, 1.8, 1.8}, {-0.9, 2.1, 0.3}, {0, 0, 0}, {255, 255, 255}, "SmoothPlastic", 0} },
	island = { {"C", {1.2, 5, 5}, {0, 0, 0}, {0, 0, 90}, {110, 220, 70}, "Grass", 0}, {"C", {1.4, 4, 4}, {0, -1.3, 0}, {0, 0, 90}, {150, 100, 60}, "Ground", 0}, {"C", {1.2, 2.4, 2.4}, {0, -2.4, 0}, {0, 0, 90}, {130, 85, 50}, "Ground", 0}, {"C", {3, 0.5, 0.5}, {0.8, 2.1, 0.5}, {0, 0, 90}, {110, 75, 45}, "Wood", 0}, {"S", {2.4, 2.4, 2.4}, {0.8, 3.8, 0.5}, {0, 0, 0}, {255, 170, 210}, "Grass", 0} },
	harp = { {"B", {0.3, 3.6, 0.3}, {-0.9, 1.8, 0}, {0, 0, 0}, {255, 210, 60}, "Foil", 0}, {"B", {2.2, 0.3, 0.3}, {0, 3.4, 0}, {0, 0, -15}, {255, 210, 60}, "Foil", 0}, {"B", {0.3, 2.6, 0.3}, {0.9, 1.6, 0}, {0, 0, -25}, {255, 210, 60}, "Foil", 0}, {"B", {0.05, 2.4, 0.05}, {-0.5, 1.8, 0}, {0, 0, 0}, {255, 255, 240}, "Neon", 0}, {"B", {0.05, 2.1, 0.05}, {-0.15, 1.8, 0}, {0, 0, 0}, {255, 255, 240}, "Neon", 0}, {"B", {0.05, 1.8, 0.05}, {0.2, 1.8, 0}, {0, 0, 0}, {255, 255, 240}, "Neon", 0}, {"B", {0.05, 1.5, 0.05}, {0.55, 1.8, 0}, {0, 0, 0}, {255, 255, 240}, "Neon", 0}, {"B", {2.4, 0.4, 1.2}, {0, 0.2, 0}, {0, 0, 0}, {250, 250, 255}, "SmoothPlastic", 0} },
	rainbow = { {"B", {2.927, 0.7, 0.8}, {8.889, 1.408, 0}, {0, 0, 99.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {8.019, 4.086, 0}, {0, 0, 117.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {6.364, 6.364, 0}, {0, 0, 135.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {4.086, 8.019, 0}, {0, 0, 153.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {1.408, 8.889, 0}, {0, 0, 171.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {-1.408, 8.889, 0}, {0, 0, 189.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {-4.086, 8.019, 0}, {0, 0, 207.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {-6.364, 6.364, 0}, {0, 0, 225.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {-8.019, 4.086, 0}, {0, 0, 243.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.927, 0.7, 0.8}, {-8.889, 1.408, 0}, {0, 0, 261.0}, {255, 70, 70}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {8.198, 1.298, 0}, {0, 0, 99.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {7.395, 3.768, 0}, {0, 0, 117.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {5.869, 5.869, 0}, {0, 0, 135.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {3.768, 7.395, 0}, {0, 0, 153.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {1.298, 8.198, 0}, {0, 0, 171.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {-1.298, 8.198, 0}, {0, 0, 189.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {-3.768, 7.395, 0}, {0, 0, 207.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {-5.869, 5.869, 0}, {0, 0, 225.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {-7.395, 3.768, 0}, {0, 0, 243.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.708, 0.7, 0.8}, {-8.198, 1.298, 0}, {0, 0, 261.0}, {255, 160, 40}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {7.506, 1.189, 0}, {0, 0, 99.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {6.772, 3.45, 0}, {0, 0, 117.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {5.374, 5.374, 0}, {0, 0, 135.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {3.45, 6.772, 0}, {0, 0, 153.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {1.189, 7.506, 0}, {0, 0, 171.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {-1.189, 7.506, 0}, {0, 0, 189.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {-3.45, 6.772, 0}, {0, 0, 207.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {-5.374, 5.374, 0}, {0, 0, 225.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {-6.772, 3.45, 0}, {0, 0, 243.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.488, 0.7, 0.8}, {-7.506, 1.189, 0}, {0, 0, 261.0}, {255, 230, 60}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {6.815, 1.079, 0}, {0, 0, 99.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {6.148, 3.133, 0}, {0, 0, 117.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {4.879, 4.879, 0}, {0, 0, 135.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {3.133, 6.148, 0}, {0, 0, 153.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {1.079, 6.815, 0}, {0, 0, 171.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {-1.079, 6.815, 0}, {0, 0, 189.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {-3.133, 6.148, 0}, {0, 0, 207.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {-4.879, 4.879, 0}, {0, 0, 225.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {-6.148, 3.133, 0}, {0, 0, 243.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.268, 0.7, 0.8}, {-6.815, 1.079, 0}, {0, 0, 261.0}, {80, 230, 100}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {6.124, 0.97, 0}, {0, 0, 99.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {5.524, 2.815, 0}, {0, 0, 117.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {4.384, 4.384, 0}, {0, 0, 135.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {2.815, 5.524, 0}, {0, 0, 153.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {0.97, 6.124, 0}, {0, 0, 171.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {-0.97, 6.124, 0}, {0, 0, 189.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {-2.815, 5.524, 0}, {0, 0, 207.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {-4.384, 4.384, 0}, {0, 0, 225.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {-5.524, 2.815, 0}, {0, 0, 243.0}, {60, 170, 255}, "Neon", 0}, {"B", {2.048, 0.7, 0.8}, {-6.124, 0.97, 0}, {0, 0, 261.0}, {60, 170, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {5.432, 0.86, 0}, {0, 0, 99.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {4.901, 2.497, 0}, {0, 0, 117.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {3.889, 3.889, 0}, {0, 0, 135.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {2.497, 4.901, 0}, {0, 0, 153.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {0.86, 5.432, 0}, {0, 0, 171.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {-0.86, 5.432, 0}, {0, 0, 189.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {-2.497, 4.901, 0}, {0, 0, 207.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {-3.889, 3.889, 0}, {0, 0, 225.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {-4.901, 2.497, 0}, {0, 0, 243.0}, {150, 90, 255}, "Neon", 0}, {"B", {1.828, 0.7, 0.8}, {-5.432, 0.86, 0}, {0, 0, 261.0}, {150, 90, 255}, "Neon", 0} },
	stone = { {"B", {2.2, 1.4, 1.8}, {0, 0.7, 0}, {0, 25, 6}, {185, 180, 175}, "Slate", 0}, {"B", {1.3, 0.9, 1.2}, {1.2, 0.45, 0.6}, {8, -20, 0}, {165, 160, 155}, "Slate", 0}, {"B", {0.4, 0.5, 0.4}, {-0.9, 0.25, 0.6}, {0, 0, 0}, {90, 180, 60}, "Grass", 0} },
}
-- раскладка для каждой локации: {вид, x, y, z, поворот°, масштаб}
local BIOME_DECOR = {
	{ {"sunflower", -16.4, 0, 77.4, 333, 1.12}, {"bush", 24.6, 0, 84.7, 298, 1.13}, {"mushroom", -19.4, 0, 91.9, 222, 1.31}, {"sunflower", 15.0, 0, 103.1, 30, 1.51}, {"sunflower", -13.1, 0, 108.5, 321, 1.39}, {"bush", 12.0, 0, 118.6, 25, 1.59}, {"mushroom", -11.8, 0, 128.2, 148, 1.31}, {"sunflower", 19.9, 0, 133.8, 286, 1.51}, {"sunflower", -14.0, 0, 141.5, 327, 1.19}, {"bush", 12.6, 0, 150.2, 288, 1.13}, {"mushroom", -14.4, 0, 157.5, 218, 1.49}, {"sunflower", 18.7, 0, 166.9, 185, 1.25}, {"sunflower", -24.1, 0, 173.0, 124, 1.14}, {"bush", 16.0, 0, 179.2, 175, 1.46}, {"mushroom", -15.8, 0, 190.2, 60, 1.36}, {"sunflower", 13.8, 0, 193.5, 250, 1.31}, {"sunflower", -26.8, 0, 199.3, 285, 1.39}, {"bush", 25.4, 0, 208.6, 355, 1.28}, {"mushroom", -19.2, 0, 219.6, 35, 1.52}, {"sunflower", 26.5, 0, 225.0, 340, 1.13}, {"sunflower", -23.1, 0, 231.5, 295, 1.6}, {"bush", 24.6, 0, 239.0, 197, 1.54}, {"mushroom", -16.8, 0, 251.2, 181, 1.18}, {"sunflower", 12.9, 0, 252.7, 147, 1.16}, {"sunflower", -15.1, 0, 262.7, 254, 1.14}, {"bush", 18.4, 0, 271.4, 70, 1.51}, {"mushroom", -25.3, 0, 277.2, 212, 1.59}, {"sunflower", 22.3, 0, 285.5, 118, 1.18}, {"bush", -23.4, 0, 306, 77, 1.22}, {"bush", 23.4, 0, 312, 6, 1.34}, {"bush", -26.1, 0, 336, 134, 1.24}, {"bush", 24.8, 0, 342, 214, 1.37}, {"mushroom", -20.6, 0, 350, 64, 1.45}, {"sunflower", 19.2, 0, 300, 233, 1.55}, {"balloon", -41.2, 30, 162.7, 0, 1.2}, {"balloon", 38.5, 36, 254.8, 0, 1.2} },
	{ {"snowman", -23.9, 0, 82.4, 286, 1.3}, {"icespike", 17.6, 0, 84.8, 324, 1.3}, {"present", -14.2, 0, 98.5, 225, 1.18}, {"pine", 16.6, 0, 99.6, 0, 1.38}, {"snowman", -19.8, 0, 113.6, 314, 1.11}, {"icespike", 25.4, 0, 118.9, 76, 1.42}, {"present", -26.8, 0, 126.5, 242, 1.16}, {"pine", 25.0, 0, 136.8, 238, 1.34}, {"snowman", -16.1, 0, 138.5, 175, 1.47}, {"icespike", 18.8, 0, 149.9, 264, 1.11}, {"present", -26.7, 0, 156.5, 75, 1.45}, {"pine", 26.1, 0, 165.7, 152, 1.59}, {"snowman", -25.3, 0, 173.0, 133, 1.36}, {"icespike", 26.0, 0, 178.3, 114, 1.37}, {"present", -23.8, 0, 185.8, 114, 1.41}, {"pine", 24.1, 0, 196.4, 99, 1.5}, {"snowman", -24.5, 0, 203.8, 116, 1.2}, {"icespike", 19.1, 0, 211.4, 14, 1.5}, {"present", -18.8, 0, 215.4, 309, 1.58}, {"pine", 18.4, 0, 228.1, 178, 1.58}, {"snowman", -17.1, 0, 230.9, 116, 1.34}, {"icespike", 16.6, 0, 240.3, 312, 1.52}, {"present", -19.0, 0, 249.2, 329, 1.14}, {"pine", 21.9, 0, 258.5, 102, 1.34}, {"snowman", -13.9, 0, 265.4, 170, 1.14}, {"icespike", 26.7, 0, 272.6, 237, 1.3}, {"present", -26.7, 0, 280.3, 87, 1.6}, {"pine", 11.4, 0, 287.0, 238, 1.5}, {"icespike", -23.4, 0, 306, 313, 1.51}, {"pine", 23.4, 0, 312, 336, 1.57}, {"icespike", -26.1, 0, 336, 280, 1.37}, {"snowman", 24.8, 0, 342, 7, 1.5}, {"snowman", -20.6, 0, 350, 269, 1.47}, {"icespike", 19.2, 0, 300, 222, 1.59}, {"pine", -49, 16.5, 128.2, 0, 1.6}, {"pine", 49, 16.5, 197.3, 0, 1.6}, {"pine", -49, 16.5, 266.4, 0, 1.6}, {"pine", 49, 16.5, 320, 0, 1.6}, {"bigflake", -24.8, 34, 174.2, 20, 1}, {"bigflake", 27.5, 40, 289.4, 70, 1} },
	{ {"palm", -14.2, 0, 82.4, 14, 1.08}, {"fern", 15.8, 0, 85.7, 300, 1.1}, {"totem", -19.9, 0, 97.4, 31, 1.27}, {"fern", 16.8, 0, 102.5, 298, 1.24}, {"palm", -19.5, 0, 112.6, 256, 1.04}, {"fern", 13.5, 0, 118.2, 225, 1.23}, {"totem", -21.0, 0, 127.6, 76, 1.05}, {"fern", 18.8, 0, 135.0, 284, 1.02}, {"palm", -22.3, 0, 141.2, 247, 1.24}, {"fern", 12.8, 0, 149.0, 127, 1.06}, {"totem", -11.7, 0, 153.5, 231, 1.17}, {"fern", 23.5, 0, 166.8, 226, 1.1}, {"palm", -27.1, 0, 172.4, 102, 1.21}, {"fern", 18.4, 0, 179.5, 244, 1.15}, {"totem", -15.1, 0, 187.0, 132, 1.28}, {"fern", 25.7, 0, 192.6, 229, 1.04}, {"palm", -13.1, 0, 201.8, 37, 1.2}, {"fern", 18.0, 0, 207.9, 155, 1.24}, {"totem", -25.8, 0, 215.1, 329, 1.2}, {"fern", 13.3, 0, 227.8, 239, 1.07}, {"palm", -26.7, 0, 232.0, 249, 1.05}, {"fern", 22.0, 0, 238.5, 220, 1.3}, {"totem", -17.6, 0, 247.6, 182, 1.1}, {"fern", 23.0, 0, 252.4, 283, 1.14}, {"palm", -22.5, 0, 262.6, 264, 1.19}, {"fern", 19.4, 0, 268.1, 117, 1.29}, {"totem", -12.8, 0, 277.1, 20, 1.27}, {"fern", 14.0, 0, 288.1, 216, 1.25}, {"totem", -23.4, 0, 306, 207, 1.04}, {"fern", 23.4, 0, 312, 358, 1.1}, {"totem", -26.1, 0, 336, 29, 1.24}, {"fern", 24.8, 0, 342, 217, 1.27}, {"totem", -20.6, 0, 350, 8, 1.19}, {"totem", 19.2, 0, 300, 42, 1.18}, {"temple", -49, 16.5, 185.8, 0, 1}, {"temple", 49, 16.5, 277.9, 0, 1} },
	{ {"cactus", -14.7, 0, 78.2, 62, 1.33}, {"rock", 16.6, 0, 87.9, 137, 1.41}, {"skull", -11.7, 0, 96.5, 56, 1.58}, {"cactus", 15.3, 0, 100.5, 159, 1.41}, {"cactus", -19.8, 0, 108.4, 228, 1.35}, {"rock", 13.9, 0, 117.0, 9, 1.6}, {"skull", -11.5, 0, 122.4, 258, 1.38}, {"cactus", 14.2, 0, 133.1, 228, 1.15}, {"cactus", -24.5, 0, 140.5, 253, 1.37}, {"rock", 25.7, 0, 151.9, 157, 1.44}, {"skull", -27.2, 0, 155.2, 325, 1.17}, {"cactus", 27.4, 0, 167.3, 66, 1.11}, {"cactus", -21.3, 0, 174.2, 220, 1.18}, {"rock", 12.4, 0, 181.6, 259, 1.44}, {"skull", -15.7, 0, 185.2, 150, 1.12}, {"cactus", 14.0, 0, 193.0, 1, 1.23}, {"cactus", -26.8, 0, 205.4, 280, 1.26}, {"rock", 11.5, 0, 212.5, 111, 1.28}, {"skull", -11.0, 0, 216.7, 243, 1.24}, {"cactus", 21.9, 0, 223.4, 2, 1.15}, {"cactus", -24.5, 0, 230.3, 300, 1.12}, {"rock", 11.4, 0, 239.1, 119, 1.14}, {"skull", -26.8, 0, 250.6, 79, 1.43}, {"cactus", 22.8, 0, 258.4, 199, 1.48}, {"cactus", -22.8, 0, 263.4, 145, 1.46}, {"rock", 21.6, 0, 267.9, 262, 1.41}, {"skull", -23.1, 0, 280.9, 71, 1.55}, {"cactus", 23.4, 0, 286.9, 8, 1.51}, {"rock", -23.4, 0, 306, 43, 1.12}, {"rock", 23.4, 0, 312, 326, 1.28}, {"cactus", -26.1, 0, 336, 192, 1.52}, {"cactus", 24.8, 0, 342, 321, 1.11}, {"rock", -20.6, 0, 350, 250, 1.23}, {"cactus", 19.2, 0, 300, 35, 1.47}, {"pyramid", -49, 16.5, 151.2, 0, 1}, {"pyramid", 49, 16.5, 243.3, 45, 1}, {"pyramid", -49, 16.5, 320, 0, 1} },
	{ {"coral", -19.2, 0, 80.0, 337, 1.36}, {"seaweed", 23.2, 0, 87.3, 38, 1.52}, {"clam", -14.9, 0, 96.9, 118, 1.47}, {"coral", 27.1, 0, 102.7, 195, 1.14}, {"chest", -26.0, 0, 109.0, 23, 1.41}, {"coral", 21.6, 0, 115.2, 75, 1.27}, {"seaweed", -21.7, 0, 127.0, 318, 1.38}, {"clam", 11.1, 0, 130.4, 137, 1.59}, {"coral", -12.6, 0, 139.0, 250, 1.25}, {"chest", 19.5, 0, 148.4, 238, 1.48}, {"coral", -27.4, 0, 156.6, 159, 1.59}, {"seaweed", 26.4, 0, 160.7, 234, 1.14}, {"clam", -19.4, 0, 175.0, 137, 1.29}, {"coral", 26.1, 0, 182.2, 38, 1.39}, {"chest", -13.3, 0, 187.0, 184, 1.17}, {"coral", 24.5, 0, 194.6, 57, 1.45}, {"seaweed", -14.9, 0, 205.0, 248, 1.3}, {"clam", 13.6, 0, 212.9, 348, 1.33}, {"coral", -16.0, 0, 215.0, 176, 1.29}, {"chest", 13.1, 0, 224.0, 166, 1.48}, {"coral", -24.9, 0, 230.2, 100, 1.46}, {"seaweed", 25.8, 0, 239.0, 190, 1.13}, {"clam", -17.5, 0, 250.7, 39, 1.28}, {"coral", 18.0, 0, 254.2, 24, 1.24}, {"chest", -11.8, 0, 264.5, 325, 1.57}, {"coral", 15.1, 0, 269.5, 261, 1.26}, {"seaweed", -23.8, 0, 280.6, 219, 1.54}, {"clam", 24.3, 0, 287.2, 283, 1.37}, {"coral", -23.4, 0, 306, 25, 1.57}, {"coral", 23.4, 0, 312, 230, 1.41}, {"seaweed", -26.1, 0, 336, 329, 1.53}, {"coral", 24.8, 0, 342, 25, 1.56}, {"chest", -20.6, 0, 350, 65, 1.19}, {"coral", 19.2, 0, 300, 175, 1.24}, {"jelly", -19.2, 22, 151.2, 0, 1}, {"jelly", 22.0, 26, 220.3, 0, 1}, {"jelly", -13.8, 30, 289.4, 0, 1}, {"jelly", 16.5, 20, 116.7, 0, 1} },
	{ {"obsidian", -15.3, 0, 81.4, 334, 1.23}, {"lavapool", 21.9, 0, 86.0, 285, 1.43}, {"ventrock", -12.9, 0, 96.1, 38, 1.2}, {"obsidian", 26.0, 0, 102.7, 112, 1.33}, {"lavapool", -16.5, 0, 112.2, 218, 1.17}, {"ventrock", 14.2, 0, 115.3, 175, 1.38}, {"obsidian", -16.2, 0, 124.8, 291, 1.2}, {"lavapool", 11.3, 0, 135.9, 196, 1.31}, {"ventrock", -19.7, 0, 140.2, 173, 1.48}, {"obsidian", 19.2, 0, 149.1, 184, 1.16}, {"lavapool", -19.2, 0, 157.2, 110, 1.15}, {"ventrock", 25.8, 0, 163.2, 330, 1.32}, {"obsidian", -26.7, 0, 174.0, 11, 1.16}, {"lavapool", 18.0, 0, 181.0, 242, 1.58}, {"ventrock", -19.1, 0, 183.9, 270, 1.53}, {"obsidian", 27.1, 0, 192.8, 55, 1.21}, {"lavapool", -13.5, 0, 205.4, 55, 1.57}, {"ventrock", 23.0, 0, 210.9, 234, 1.14}, {"obsidian", -23.8, 0, 214.1, 64, 1.22}, {"lavapool", 26.1, 0, 226.2, 155, 1.58}, {"ventrock", -21.3, 0, 233.0, 223, 1.45}, {"obsidian", 12.8, 0, 237.5, 268, 1.57}, {"lavapool", -14.2, 0, 246.4, 307, 1.1}, {"ventrock", 19.8, 0, 259.2, 142, 1.58}, {"obsidian", -21.6, 0, 266.0, 243, 1.36}, {"lavapool", 20.1, 0, 267.7, 210, 1.45}, {"ventrock", -16.1, 0, 275.3, 255, 1.54}, {"obsidian", 21.7, 0, 283.4, 116, 1.43}, {"lavapool", -23.4, 0, 306, 116, 1.35}, {"ventrock", 23.4, 0, 312, 173, 1.46}, {"lavapool", -26.1, 0, 336, 349, 1.3}, {"obsidian", 24.8, 0, 342, 149, 1.47}, {"ventrock", -20.6, 0, 350, 34, 1.2}, {"obsidian", 19.2, 0, 300, 159, 1.48}, {"volcano", -49, 16.5, 174.2, 0, 1}, {"volcano", 49, 16.5, 277.9, 0, 1} },
	{ {"cane", -14.2, 0, 79.6, 135, 1.48}, {"lolly", 15.8, 0, 90.6, 253, 1.41}, {"gumdrop", -25.8, 0, 95.0, 340, 1.13}, {"cupcake", 20.8, 0, 105.7, 27, 1.21}, {"cane", -27.1, 0, 107.9, 26, 1.45}, {"lolly", 14.0, 0, 117.7, 160, 1.47}, {"gumdrop", -27.5, 0, 128.6, 168, 1.2}, {"cupcake", 21.7, 0, 133.5, 239, 1.12}, {"cane", -22.0, 0, 140.2, 191, 1.59}, {"lolly", 18.3, 0, 145.9, 40, 1.24}, {"gumdrop", -16.8, 0, 159.5, 63, 1.38}, {"cupcake", 23.5, 0, 163.2, 158, 1.51}, {"cane", -18.1, 0, 168.5, 242, 1.2}, {"lolly", 19.9, 0, 178.8, 165, 1.28}, {"gumdrop", -25.8, 0, 183.7, 210, 1.22}, {"cupcake", 21.3, 0, 193.9, 192, 1.12}, {"cane", -12.1, 0, 205.1, 131, 1.2}, {"lolly", 12.1, 0, 210.6, 185, 1.24}, {"gumdrop", -26.8, 0, 218.3, 134, 1.47}, {"cupcake", 22.4, 0, 228.1, 152, 1.1}, {"cane", -23.5, 0, 235.7, 324, 1.57}, {"lolly", 12.1, 0, 242.8, 54, 1.34}, {"gumdrop", -26.8, 0, 251.3, 197, 1.49}, {"cupcake", 26.1, 0, 258.0, 67, 1.56}, {"cane", -14.0, 0, 265.4, 155, 1.51}, {"lolly", 23.8, 0, 271.8, 167, 1.53}, {"gumdrop", -18.6, 0, 280.6, 305, 1.14}, {"cupcake", 14.3, 0, 288.1, 126, 1.3}, {"cane", -23.4, 0, 306, 246, 1.38}, {"gumdrop", 23.4, 0, 312, 82, 1.59}, {"cane", -26.1, 0, 336, 36, 1.23}, {"cane", 24.8, 0, 342, 106, 1.15}, {"cupcake", -20.6, 0, 350, 228, 1.19}, {"lolly", 19.2, 0, 300, 213, 1.33}, {"cake", -49, 16.5, 162.7, 0, 1}, {"cake", 49, 16.5, 254.8, 0, 1}, {"lolly", -49, 16.5, 310, 0, 2.2}, {"lolly", 49, 16.5, 116.7, 0, 2.2} },
	{ {"pumpkin", -25.7, 0, 78.0, 275, 1.52}, {"tomb", 22.0, 0, 84.9, 150, 1.25}, {"deadtree", -20.4, 0, 94.2, 133, 1.2}, {"cauldron", 15.1, 0, 101.0, 78, 1.24}, {"tomb", -26.0, 0, 108.3, 33, 1.3}, {"pumpkin", 27.4, 0, 118.2, 118, 1.42}, {"tomb", -12.6, 0, 125.4, 18, 1.15}, {"deadtree", 18.8, 0, 135.6, 229, 1.56}, {"cauldron", -11.7, 0, 139.6, 61, 1.13}, {"tomb", 20.9, 0, 151.0, 99, 1.57}, {"pumpkin", -17.2, 0, 158.8, 229, 1.4}, {"tomb", 23.8, 0, 165.1, 3, 1.15}, {"deadtree", -20.9, 0, 172.4, 111, 1.12}, {"cauldron", 16.6, 0, 176.1, 130, 1.12}, {"tomb", -23.1, 0, 189.8, 5, 1.51}, {"pumpkin", 17.7, 0, 193.7, 317, 1.26}, {"tomb", -14.3, 0, 204.3, 280, 1.34}, {"deadtree", 17.7, 0, 211.9, 339, 1.38}, {"cauldron", -21.6, 0, 214.7, 83, 1.3}, {"tomb", 15.5, 0, 228.5, 341, 1.25}, {"pumpkin", -26.7, 0, 231.5, 290, 1.54}, {"tomb", 17.9, 0, 237.1, 186, 1.42}, {"deadtree", -17.5, 0, 247.5, 3, 1.32}, {"cauldron", 13.6, 0, 253.1, 46, 1.3}, {"tomb", -25.6, 0, 263.1, 83, 1.16}, {"pumpkin", 11.8, 0, 268.6, 203, 1.14}, {"tomb", -21.3, 0, 277.8, 258, 1.19}, {"deadtree", 16.8, 0, 284.0, 87, 1.56}, {"pumpkin", -23.4, 0, 306, 196, 1.35}, {"tomb", 23.4, 0, 312, 154, 1.16}, {"pumpkin", -26.1, 0, 336, 247, 1.26}, {"tomb", 24.8, 0, 342, 325, 1.29}, {"tomb", -20.6, 0, 350, 352, 1.51}, {"tomb", 19.2, 0, 300, 327, 1.49}, {"moon", 0.0, 70, 380, 0, 1.5} },
	{ {"crystal", -14.7, 0, 79.1, 100, 1.51}, {"rocket", 14.0, 0, 85.6, 204, 1.57}, {"dish", -13.6, 0, 94.1, 76, 1.22}, {"crystal", 23.0, 0, 105.5, 21, 1.54}, {"crystal", -24.9, 0, 111.6, 341, 1.52}, {"rocket", 12.9, 0, 118.7, 281, 1.52}, {"dish", -23.8, 0, 126.8, 157, 1.39}, {"crystal", 18.0, 0, 134.5, 228, 1.35}, {"crystal", -13.9, 0, 137.6, 250, 1.33}, {"rocket", 18.4, 0, 149.5, 234, 1.52}, {"dish", -24.3, 0, 155.6, 34, 1.16}, {"crystal", 18.1, 0, 161.1, 226, 1.35}, {"crystal", -21.9, 0, 168.5, 66, 1.14}, {"rocket", 23.1, 0, 181.2, 261, 1.14}, {"dish", -23.4, 0, 189.7, 334, 1.58}, {"crystal", 13.2, 0, 197.0, 314, 1.47}, {"crystal", -24.5, 0, 200.0, 251, 1.24}, {"rocket", 24.3, 0, 211.9, 351, 1.49}, {"dish", -26.4, 0, 214.5, 179, 1.41}, {"crystal", 15.1, 0, 224.0, 314, 1.24}, {"crystal", -24.5, 0, 230.3, 257, 1.58}, {"rocket", 19.0, 0, 241.1, 315, 1.35}, {"dish", -16.2, 0, 244.9, 93, 1.3}, {"crystal", 21.4, 0, 254.3, 167, 1.55}, {"crystal", -13.8, 0, 265.3, 58, 1.48}, {"rocket", 11.8, 0, 273.5, 231, 1.38}, {"dish", -20.6, 0, 281.3, 53, 1.23}, {"crystal", 19.8, 0, 288.8, 190, 1.23}, {"dish", -23.4, 0, 306, 295, 1.17}, {"dish", 23.4, 0, 312, 41, 1.32}, {"rocket", -26.1, 0, 336, 315, 1.47}, {"crystal", 24.8, 0, 342, 151, 1.51}, {"dish", -20.6, 0, 350, 158, 1.42}, {"dish", 19.2, 0, 300, 0, 1.47}, {"planet", -38.5, 40, 174.2, 0, 1}, {"planet", 41.2, 48, 289.4, 0, 1} },
	{ {"cloud", -14.7, 0, 78.3, 320, 1.6}, {"harp", 19.5, 0, 90.2, 67, 1.64}, {"cloud", -21.2, 0, 92.0, 27, 1.3}, {"cloud", 16.9, 0, 100.1, 182, 1.67}, {"harp", -17.9, 0, 109.1, 68, 1.44}, {"cloud", 21.3, 0, 117.9, 68, 1.31}, {"cloud", -24.2, 0, 127.1, 230, 1.37}, {"harp", 21.6, 0, 135.9, 138, 1.58}, {"cloud", -15.4, 0, 137.6, 330, 1.87}, {"cloud", 25.7, 0, 149.4, 296, 1.61}, {"harp", -26.4, 0, 157.9, 127, 1.42}, {"cloud", 11.0, 0, 160.9, 12, 1.58}, {"cloud", -15.0, 0, 168.6, 53, 1.31}, {"harp", 20.1, 0, 182.3, 72, 1.59}, {"cloud", -19.5, 0, 187.9, 331, 1.75}, {"cloud", 24.5, 0, 192.3, 158, 1.34}, {"harp", -21.3, 0, 205.7, 244, 1.8}, {"cloud", 11.1, 0, 212.2, 238, 1.36}, {"cloud", -21.9, 0, 215.2, 53, 1.48}, {"harp", 21.6, 0, 222.6, 355, 1.96}, {"cloud", -15.4, 0, 229.7, 325, 1.69}, {"cloud", 18.1, 0, 242.4, 267, 1.98}, {"harp", -15.8, 0, 251.0, 111, 1.36}, {"cloud", 19.4, 0, 253.5, 120, 1.89}, {"cloud", -14.3, 0, 261.1, 167, 1.43}, {"harp", 17.5, 0, 271.8, 194, 1.94}, {"cloud", -21.4, 0, 280.1, 340, 1.89}, {"cloud", 19.8, 0, 286.2, 271, 1.79}, {"cloud", -23.4, 0, 306, 223, 1.97}, {"cloud", 23.4, 0, 312, 292, 1.92}, {"cloud", -26.1, 0, 336, 200, 1.74}, {"cloud", 24.8, 0, 342, 289, 1.94}, {"cloud", -20.6, 0, 350, 16, 1.32}, {"cloud", 19.2, 0, 300, 318, 1.95}, {"island", -24.8, 26, 151.2, 0, 1.5}, {"island", 27.5, 30, 220.3, 0, 1.5}, {"island", -22.0, 34, 300, 0, 1.5}, {"rainbow", 0.0, 16, 243.3, 0, 1.6} },
}
-- то же для спавна: полоса травы за забором и верх плато у входа
local SPAWN_DECOR = {
	{ {"sunflower", -84, 0, -75.5, 176, 1.59}, {"bush", -70, 0, -75.5, 358, 1.21}, {"balloon", -56, 0, -75.5, 21, 1.26}, {"sunflower", -42, 0, -75.5, 329, 1.45}, {"bush", -14, 0, -75.5, 356, 1.23}, {"balloon", 0, 0, -75.5, 23, 1.23}, {"sunflower", 14, 0, -75.5, 302, 1.5}, {"bush", 42, 0, -75.5, 102, 1.53}, {"balloon", 56, 0, -75.5, 273, 1.56}, {"sunflower", 70, 0, -75.5, 33, 1.55}, {"bush", 84, 0, -75.5, 196, 1.24}, {"balloon", -88.8, 0, -62, 105, 1.18}, {"sunflower", -88.8, 0, -48, 17, 1.11}, {"bush", -88.8, 0, -34, 324, 1.13}, {"balloon", -88.8, 0, -20, 323, 1.35}, {"sunflower", -88.8, 0, -6, 244, 1.14}, {"bush", -88.8, 0, 8, 50, 1.42}, {"balloon", -88.8, 0, 22, 330, 1.18}, {"sunflower", -88.8, 0, 36, 163, 1.23}, {"bush", -57, 16.1, 73, 133, 1.31}, {"balloon", -69, 16.1, 73, 131, 1.77}, {"sunflower", -81, 16.1, 73, 24, 1.66}, {"bush", -93, 16.1, 73, 188, 1.76}, {"balloon", 88.8, 0, -62, 308, 1.3}, {"sunflower", 88.8, 0, -48, 147, 1.35}, {"bush", 88.8, 0, -34, 15, 1.42}, {"balloon", 88.8, 0, -20, 15, 1.27}, {"sunflower", 88.8, 0, -6, 50, 1.24}, {"bush", 88.8, 0, 8, 24, 1.32}, {"balloon", 88.8, 0, 22, 110, 1.39}, {"sunflower", 88.8, 0, 36, 46, 1.33}, {"bush", 57, 16.1, 73, 147, 1.39}, {"balloon", 69, 16.1, 73, 0, 1.56}, {"sunflower", 81, 16.1, 73, 147, 1.68}, {"bush", 93, 16.1, 73, 27, 1.3}, {"stone", -36, 0, -64, 251, 0.94}, {"stone", 36, 0, -64, 355, 1.22}, {"stone", -36, 0, 38, 94, 1.29}, {"stone", 36, 0, 38, 303, 1.04}, {"stone", -20, 0, 40, 263, 1.0}, {"stone", 20, 0, 40, 81, 1.01} },
	{ {"snowman", -84, 0, -75.5, 109, 1.58}, {"pine", -70, 0, -75.5, 118, 1.4}, {"present", -56, 0, -75.5, 56, 1.58}, {"snowman", -42, 0, -75.5, 41, 1.4}, {"pine", -14, 0, -75.5, 356, 1.42}, {"present", 0, 0, -75.5, 53, 1.45}, {"snowman", 14, 0, -75.5, 182, 1.24}, {"pine", 42, 0, -75.5, 202, 1.56}, {"present", 56, 0, -75.5, 44, 1.37}, {"snowman", 70, 0, -75.5, 330, 1.21}, {"pine", 84, 0, -75.5, 105, 1.32}, {"present", -88.8, 0, -62, 219, 1.46}, {"snowman", -88.8, 0, -48, 256, 1.17}, {"pine", -88.8, 0, -34, 322, 1.19}, {"present", -88.8, 0, -20, 235, 1.15}, {"snowman", -88.8, 0, -6, 304, 1.4}, {"pine", -88.8, 0, 8, 309, 1.36}, {"present", -88.8, 0, 22, 178, 1.33}, {"snowman", -88.8, 0, 36, 267, 1.16}, {"pine", -57, 16.1, 73, 230, 1.63}, {"present", -69, 16.1, 73, 165, 1.38}, {"snowman", -81, 16.1, 73, 224, 1.64}, {"pine", -93, 16.1, 73, 131, 1.59}, {"present", 88.8, 0, -62, 64, 1.23}, {"snowman", 88.8, 0, -48, 329, 1.45}, {"pine", 88.8, 0, -34, 121, 1.3}, {"present", 88.8, 0, -20, 136, 1.22}, {"snowman", 88.8, 0, -6, 316, 1.16}, {"pine", 88.8, 0, 8, 79, 1.49}, {"present", 88.8, 0, 22, 167, 1.34}, {"snowman", 88.8, 0, 36, 178, 1.16}, {"pine", 57, 16.1, 73, 167, 1.78}, {"present", 69, 16.1, 73, 132, 1.79}, {"snowman", 81, 16.1, 73, 52, 1.38}, {"pine", 93, 16.1, 73, 336, 1.35}, {"stone", -36, 0, -64, 196, 0.96}, {"stone", 36, 0, -64, 75, 1.22}, {"stone", -36, 0, 38, 152, 1.07}, {"stone", 36, 0, 38, 100, 0.94}, {"stone", -20, 0, 40, 54, 1.01}, {"stone", 20, 0, 40, 198, 1.09} },
	{ {"palm", -84, 0, -75.5, 6, 1.36}, {"totem", -70, 0, -75.5, 223, 1.48}, {"fern", -56, 0, -75.5, 256, 1.59}, {"palm", -42, 0, -75.5, 151, 1.39}, {"totem", -14, 0, -75.5, 72, 1.3}, {"fern", 0, 0, -75.5, 207, 1.2}, {"palm", 14, 0, -75.5, 124, 1.56}, {"totem", 42, 0, -75.5, 220, 1.48}, {"fern", 56, 0, -75.5, 300, 1.5}, {"palm", 70, 0, -75.5, 215, 1.54}, {"totem", 84, 0, -75.5, 341, 1.49}, {"fern", -88.8, 0, -62, 328, 1.38}, {"palm", -88.8, 0, -48, 117, 1.37}, {"totem", -88.8, 0, -34, 328, 1.15}, {"fern", -88.8, 0, -20, 221, 1.23}, {"palm", -88.8, 0, -6, 321, 1.38}, {"totem", -88.8, 0, 8, 214, 1.2}, {"fern", -88.8, 0, 22, 204, 1.39}, {"palm", -88.8, 0, 36, 322, 1.16}, {"totem", -57, 16.1, 73, 216, 1.54}, {"fern", -69, 16.1, 73, 10, 1.61}, {"palm", -81, 16.1, 73, 209, 1.56}, {"totem", -93, 16.1, 73, 338, 1.77}, {"fern", 88.8, 0, -62, 93, 1.46}, {"palm", 88.8, 0, -48, 167, 1.41}, {"totem", 88.8, 0, -34, 199, 1.43}, {"fern", 88.8, 0, -20, 54, 1.12}, {"palm", 88.8, 0, -6, 278, 1.19}, {"totem", 88.8, 0, 8, 102, 1.31}, {"fern", 88.8, 0, 22, 51, 1.44}, {"palm", 88.8, 0, 36, 233, 1.32}, {"totem", 57, 16.1, 73, 243, 1.56}, {"fern", 69, 16.1, 73, 327, 1.7}, {"palm", 81, 16.1, 73, 189, 1.56}, {"totem", 93, 16.1, 73, 210, 1.67}, {"stone", -36, 0, -64, 233, 0.98}, {"stone", 36, 0, -64, 350, 0.97}, {"stone", -36, 0, 38, 263, 1.21}, {"stone", 36, 0, 38, 62, 1.19}, {"stone", -20, 0, 40, 314, 1.04}, {"stone", 20, 0, 40, 28, 1.0} },
	{ {"cactus", -84, 0, -75.5, 195, 1.36}, {"rock", -70, 0, -75.5, 6, 1.23}, {"skull", -56, 0, -75.5, 215, 1.45}, {"cactus", -42, 0, -75.5, 345, 1.34}, {"rock", -14, 0, -75.5, 135, 1.24}, {"skull", 0, 0, -75.5, 155, 1.5}, {"cactus", 14, 0, -75.5, 269, 1.59}, {"rock", 42, 0, -75.5, 200, 1.38}, {"skull", 56, 0, -75.5, 84, 1.25}, {"cactus", 70, 0, -75.5, 35, 1.52}, {"rock", 84, 0, -75.5, 324, 1.28}, {"skull", -88.8, 0, -62, 328, 1.32}, {"cactus", -88.8, 0, -48, 115, 1.43}, {"rock", -88.8, 0, -34, 74, 1.24}, {"skull", -88.8, 0, -20, 327, 1.43}, {"cactus", -88.8, 0, -6, 211, 1.29}, {"rock", -88.8, 0, 8, 150, 1.4}, {"skull", -88.8, 0, 22, 332, 1.15}, {"cactus", -88.8, 0, 36, 240, 1.24}, {"rock", -57, 16.1, 73, 117, 1.43}, {"skull", -69, 16.1, 73, 192, 1.64}, {"cactus", -81, 16.1, 73, 218, 1.64}, {"rock", -93, 16.1, 73, 246, 1.3}, {"skull", 88.8, 0, -62, 143, 1.24}, {"cactus", 88.8, 0, -48, 335, 1.22}, {"rock", 88.8, 0, -34, 245, 1.29}, {"skull", 88.8, 0, -20, 319, 1.35}, {"cactus", 88.8, 0, -6, 337, 1.46}, {"rock", 88.8, 0, 8, 78, 1.47}, {"skull", 88.8, 0, 22, 197, 1.12}, {"cactus", 88.8, 0, 36, 289, 1.46}, {"rock", 57, 16.1, 73, 71, 1.57}, {"skull", 69, 16.1, 73, 176, 1.62}, {"cactus", 81, 16.1, 73, 7, 1.63}, {"rock", 93, 16.1, 73, 107, 1.78}, {"stone", -36, 0, -64, 335, 1.02}, {"stone", 36, 0, -64, 311, 0.94}, {"stone", -36, 0, 38, 73, 1.24}, {"stone", 36, 0, 38, 95, 1.21}, {"stone", -20, 0, 40, 177, 1.21}, {"stone", 20, 0, 40, 106, 1.26} },
	{ {"coral", -84, 0, -75.5, 273, 1.27}, {"seaweed", -70, 0, -75.5, 352, 1.44}, {"chest", -56, 0, -75.5, 46, 1.47}, {"coral", -42, 0, -75.5, 280, 1.52}, {"seaweed", -14, 0, -75.5, 152, 1.28}, {"chest", 0, 0, -75.5, 354, 1.29}, {"coral", 14, 0, -75.5, 40, 1.5}, {"seaweed", 42, 0, -75.5, 224, 1.47}, {"chest", 56, 0, -75.5, 59, 1.42}, {"coral", 70, 0, -75.5, 135, 1.37}, {"seaweed", 84, 0, -75.5, 71, 1.39}, {"chest", -88.8, 0, -62, 285, 1.12}, {"coral", -88.8, 0, -48, 239, 1.46}, {"seaweed", -88.8, 0, -34, 358, 1.3}, {"chest", -88.8, 0, -20, 255, 1.17}, {"coral", -88.8, 0, -6, 306, 1.45}, {"seaweed", -88.8, 0, 8, 3, 1.16}, {"chest", -88.8, 0, 22, 164, 1.29}, {"coral", -88.8, 0, 36, 288, 1.3}, {"seaweed", -57, 16.1, 73, 151, 1.72}, {"chest", -69, 16.1, 73, 191, 1.51}, {"coral", -81, 16.1, 73, 346, 1.34}, {"seaweed", -93, 16.1, 73, 326, 1.48}, {"chest", 88.8, 0, -62, 331, 1.11}, {"coral", 88.8, 0, -48, 312, 1.12}, {"seaweed", 88.8, 0, -34, 169, 1.42}, {"chest", 88.8, 0, -20, 48, 1.3}, {"coral", 88.8, 0, -6, 248, 1.4}, {"seaweed", 88.8, 0, 8, 73, 1.11}, {"chest", 88.8, 0, 22, 212, 1.35}, {"coral", 88.8, 0, 36, 173, 1.14}, {"seaweed", 57, 16.1, 73, 337, 1.48}, {"chest", 69, 16.1, 73, 242, 1.69}, {"coral", 81, 16.1, 73, 283, 1.69}, {"seaweed", 93, 16.1, 73, 107, 1.44}, {"stone", -36, 0, -64, 175, 1.07}, {"stone", 36, 0, -64, 283, 0.92}, {"stone", -36, 0, 38, 148, 1.02}, {"stone", 36, 0, 38, 252, 1.06}, {"stone", -20, 0, 40, 257, 1.29}, {"stone", 20, 0, 40, 259, 1.04} },
	{ {"obsidian", -84, 0, -75.5, 104, 1.46}, {"ventrock", -70, 0, -75.5, 60, 1.33}, {"lavapool", -56, 0, -75.5, 162, 1.49}, {"obsidian", -42, 0, -75.5, 65, 1.43}, {"ventrock", -14, 0, -75.5, 325, 1.24}, {"lavapool", 0, 0, -75.5, 20, 1.36}, {"obsidian", 14, 0, -75.5, 283, 1.55}, {"ventrock", 42, 0, -75.5, 279, 1.43}, {"lavapool", 56, 0, -75.5, 204, 1.32}, {"obsidian", 70, 0, -75.5, 3, 1.22}, {"ventrock", 84, 0, -75.5, 243, 1.44}, {"lavapool", -88.8, 0, -62, 336, 1.12}, {"obsidian", -88.8, 0, -48, 256, 1.46}, {"ventrock", -88.8, 0, -34, 313, 1.25}, {"lavapool", -88.8, 0, -20, 75, 1.35}, {"obsidian", -88.8, 0, -6, 356, 1.38}, {"ventrock", -88.8, 0, 8, 348, 1.13}, {"lavapool", -88.8, 0, 22, 20, 1.37}, {"obsidian", -88.8, 0, 36, 234, 1.35}, {"ventrock", -57, 16.1, 73, 89, 1.35}, {"lavapool", -69, 16.1, 73, 92, 1.73}, {"obsidian", -81, 16.1, 73, 215, 1.69}, {"ventrock", -93, 16.1, 73, 335, 1.31}, {"lavapool", 88.8, 0, -62, 71, 1.41}, {"obsidian", 88.8, 0, -48, 287, 1.38}, {"ventrock", 88.8, 0, -34, 154, 1.17}, {"lavapool", 88.8, 0, -20, 17, 1.23}, {"obsidian", 88.8, 0, -6, 220, 1.33}, {"ventrock", 88.8, 0, 8, 296, 1.47}, {"lavapool", 88.8, 0, 22, 27, 1.3}, {"obsidian", 88.8, 0, 36, 267, 1.12}, {"ventrock", 57, 16.1, 73, 60, 1.69}, {"lavapool", 69, 16.1, 73, 215, 1.59}, {"obsidian", 81, 16.1, 73, 207, 1.52}, {"ventrock", 93, 16.1, 73, 7, 1.64}, {"stone", -36, 0, -64, 304, 1.14}, {"stone", 36, 0, -64, 337, 1.29}, {"stone", -36, 0, 38, 243, 1.21}, {"stone", 36, 0, 38, 280, 0.94}, {"stone", -20, 0, 40, 329, 1.09}, {"stone", 20, 0, 40, 77, 1.15} },
	{ {"cane", -84, 0, -75.5, 218, 1.2}, {"lolly", -70, 0, -75.5, 350, 1.47}, {"cupcake", -56, 0, -75.5, 45, 1.29}, {"cane", -42, 0, -75.5, 62, 1.25}, {"lolly", -14, 0, -75.5, 9, 1.31}, {"cupcake", 0, 0, -75.5, 291, 1.3}, {"cane", 14, 0, -75.5, 95, 1.57}, {"lolly", 42, 0, -75.5, 187, 1.51}, {"cupcake", 56, 0, -75.5, 355, 1.54}, {"cane", 70, 0, -75.5, 43, 1.32}, {"lolly", 84, 0, -75.5, 285, 1.48}, {"cupcake", -88.8, 0, -62, 235, 1.37}, {"cane", -88.8, 0, -48, 130, 1.47}, {"lolly", -88.8, 0, -34, 26, 1.39}, {"cupcake", -88.8, 0, -20, 5, 1.12}, {"cane", -88.8, 0, -6, 333, 1.37}, {"lolly", -88.8, 0, 8, 316, 1.13}, {"cupcake", -88.8, 0, 22, 159, 1.22}, {"cane", -88.8, 0, 36, 307, 1.17}, {"lolly", -57, 16.1, 73, 249, 1.6}, {"cupcake", -69, 16.1, 73, 161, 1.48}, {"cane", -81, 16.1, 73, 294, 1.66}, {"lolly", -93, 16.1, 73, 240, 1.64}, {"cupcake", 88.8, 0, -62, 74, 1.49}, {"cane", 88.8, 0, -48, 59, 1.25}, {"lolly", 88.8, 0, -34, 330, 1.17}, {"cupcake", 88.8, 0, -20, 213, 1.29}, {"cane", 88.8, 0, -6, 231, 1.48}, {"lolly", 88.8, 0, 8, 290, 1.23}, {"cupcake", 88.8, 0, 22, 143, 1.12}, {"cane", 88.8, 0, 36, 333, 1.38}, {"lolly", 57, 16.1, 73, 307, 1.47}, {"cupcake", 69, 16.1, 73, 310, 1.66}, {"cane", 81, 16.1, 73, 7, 1.72}, {"lolly", 93, 16.1, 73, 307, 1.72}, {"stone", -36, 0, -64, 299, 1.07}, {"stone", 36, 0, -64, 126, 1.05}, {"stone", -36, 0, 38, 350, 1.05}, {"stone", 36, 0, 38, 119, 1.22}, {"stone", -20, 0, 40, 145, 1.18}, {"stone", 20, 0, 40, 164, 1.01} },
	{ {"pumpkin", -84, 0, -75.5, 216, 1.26}, {"tomb", -70, 0, -75.5, 21, 1.32}, {"deadtree", -56, 0, -75.5, 72, 1.52}, {"pumpkin", -42, 0, -75.5, 292, 1.26}, {"tomb", -14, 0, -75.5, 280, 1.47}, {"deadtree", 0, 0, -75.5, 255, 1.34}, {"pumpkin", 14, 0, -75.5, 43, 1.42}, {"tomb", 42, 0, -75.5, 248, 1.52}, {"deadtree", 56, 0, -75.5, 102, 1.52}, {"pumpkin", 70, 0, -75.5, 119, 1.32}, {"tomb", 84, 0, -75.5, 29, 1.47}, {"deadtree", -88.8, 0, -62, 238, 1.38}, {"pumpkin", -88.8, 0, -48, 130, 1.33}, {"tomb", -88.8, 0, -34, 4, 1.42}, {"deadtree", -88.8, 0, -20, 235, 1.32}, {"pumpkin", -88.8, 0, -6, 274, 1.42}, {"tomb", -88.8, 0, 8, 32, 1.19}, {"deadtree", -88.8, 0, 22, 296, 1.31}, {"pumpkin", -88.8, 0, 36, 132, 1.45}, {"tomb", -57, 16.1, 73, 267, 1.46}, {"deadtree", -69, 16.1, 73, 259, 1.59}, {"pumpkin", -81, 16.1, 73, 96, 1.41}, {"tomb", -93, 16.1, 73, 47, 1.39}, {"deadtree", 88.8, 0, -62, 358, 1.22}, {"pumpkin", 88.8, 0, -48, 295, 1.33}, {"tomb", 88.8, 0, -34, 206, 1.41}, {"deadtree", 88.8, 0, -20, 76, 1.2}, {"pumpkin", 88.8, 0, -6, 252, 1.25}, {"tomb", 88.8, 0, 8, 54, 1.25}, {"deadtree", 88.8, 0, 22, 237, 1.41}, {"pumpkin", 88.8, 0, 36, 79, 1.23}, {"tomb", 57, 16.1, 73, 15, 1.47}, {"deadtree", 69, 16.1, 73, 265, 1.6}, {"pumpkin", 81, 16.1, 73, 48, 1.32}, {"tomb", 93, 16.1, 73, 289, 1.54}, {"stone", -36, 0, -64, 290, 0.99}, {"stone", 36, 0, -64, 143, 1.07}, {"stone", -36, 0, 38, 228, 1.21}, {"stone", 36, 0, 38, 311, 1.29}, {"stone", -20, 0, 40, 130, 1.24}, {"stone", 20, 0, 40, 173, 0.98} },
	{ {"crystal", -84, 0, -75.5, 173, 1.33}, {"rocket", -70, 0, -75.5, 119, 1.39}, {"dish", -56, 0, -75.5, 321, 1.35}, {"crystal", -42, 0, -75.5, 169, 1.29}, {"rocket", -14, 0, -75.5, 29, 1.27}, {"dish", 0, 0, -75.5, 231, 1.42}, {"crystal", 14, 0, -75.5, 74, 1.38}, {"rocket", 42, 0, -75.5, 76, 1.31}, {"dish", 56, 0, -75.5, 210, 1.3}, {"crystal", 70, 0, -75.5, 13, 1.31}, {"rocket", 84, 0, -75.5, 151, 1.33}, {"dish", -88.8, 0, -62, 85, 1.2}, {"crystal", -88.8, 0, -48, 55, 1.23}, {"rocket", -88.8, 0, -34, 247, 1.15}, {"dish", -88.8, 0, -20, 262, 1.12}, {"crystal", -88.8, 0, -6, 342, 1.47}, {"rocket", -88.8, 0, 8, 286, 1.29}, {"dish", -88.8, 0, 22, 146, 1.15}, {"crystal", -88.8, 0, 36, 103, 1.49}, {"rocket", -57, 16.1, 73, 221, 1.8}, {"dish", -69, 16.1, 73, 122, 1.76}, {"crystal", -81, 16.1, 73, 49, 1.5}, {"rocket", -93, 16.1, 73, 212, 1.75}, {"dish", 88.8, 0, -62, 29, 1.43}, {"crystal", 88.8, 0, -48, 150, 1.16}, {"rocket", 88.8, 0, -34, 327, 1.11}, {"dish", 88.8, 0, -20, 259, 1.24}, {"crystal", 88.8, 0, -6, 71, 1.28}, {"rocket", 88.8, 0, 8, 269, 1.21}, {"dish", 88.8, 0, 22, 184, 1.27}, {"crystal", 88.8, 0, 36, 209, 1.19}, {"rocket", 57, 16.1, 73, 292, 1.39}, {"dish", 69, 16.1, 73, 92, 1.56}, {"crystal", 81, 16.1, 73, 117, 1.66}, {"rocket", 93, 16.1, 73, 100, 1.6}, {"stone", -36, 0, -64, 44, 1.26}, {"stone", 36, 0, -64, 253, 1.2}, {"stone", -36, 0, 38, 89, 0.98}, {"stone", 36, 0, 38, 313, 1.17}, {"stone", -20, 0, 40, 321, 1.22}, {"stone", 20, 0, 40, 298, 1.02} },
	{ {"cloud", -84, 0, -75.5, 92, 1.35}, {"harp", -70, 0, -75.5, 14, 1.22}, {"island", -56, 0, -75.5, 285, 1.35}, {"cloud", -42, 0, -75.5, 234, 1.39}, {"harp", -14, 0, -75.5, 32, 1.55}, {"island", 0, 0, -75.5, 327, 1.36}, {"cloud", 14, 0, -75.5, 61, 1.48}, {"harp", 42, 0, -75.5, 46, 1.3}, {"island", 56, 0, -75.5, 289, 1.29}, {"cloud", 70, 0, -75.5, 45, 1.58}, {"harp", 84, 0, -75.5, 342, 1.4}, {"island", -88.8, 0, -62, 93, 1.28}, {"cloud", -88.8, 0, -48, 81, 1.25}, {"harp", -88.8, 0, -34, 120, 1.5}, {"island", -88.8, 0, -20, 113, 1.17}, {"cloud", -88.8, 0, -6, 131, 1.48}, {"harp", -88.8, 0, 8, 30, 1.46}, {"island", -88.8, 0, 22, 14, 1.43}, {"cloud", -88.8, 0, 36, 24, 1.2}, {"harp", -57, 16.1, 73, 262, 1.65}, {"island", -69, 16.1, 73, 331, 1.68}, {"cloud", -81, 16.1, 73, 247, 1.33}, {"harp", -93, 16.1, 73, 74, 1.46}, {"island", 88.8, 0, -62, 2, 1.48}, {"cloud", 88.8, 0, -48, 346, 1.4}, {"harp", 88.8, 0, -34, 301, 1.34}, {"island", 88.8, 0, -20, 334, 1.14}, {"cloud", 88.8, 0, -6, 165, 1.25}, {"harp", 88.8, 0, 8, 199, 1.15}, {"island", 88.8, 0, 22, 246, 1.25}, {"cloud", 88.8, 0, 36, 225, 1.2}, {"harp", 57, 16.1, 73, 73, 1.76}, {"island", 69, 16.1, 73, 6, 1.53}, {"cloud", 81, 16.1, 73, 99, 1.7}, {"harp", 93, 16.1, 73, 80, 1.76}, {"stone", -36, 0, -64, 112, 0.93}, {"stone", 36, 0, -64, 316, 1.25}, {"stone", -36, 0, 38, 71, 1.21}, {"stone", 36, 0, 38, 49, 1.27}, {"stone", -20, 0, 40, 197, 1.24}, {"stone", 20, 0, 40, 321, 0.93} },
}

-- каждая локация получает свой набор декораций; неактивные лежат в ServerStorage
local DECOR_STORE = Instance.new("Folder")
DECOR_STORE.Name = "EggBiomeDecor"
DECOR_STORE.Parent = game:GetService("ServerStorage")
local biomeDecor = {}
do
	local SHAPES = { B = Enum.PartType.Block, S = Enum.PartType.Ball, C = Enum.PartType.Cylinder }
	for di, list in ipairs(BIOME_DECOR) do
		local folder = Instance.new("Folder")
		folder.Name = "Decor" .. di
		for _, pl in ipairs(list) do
			-- декор на полу прохода опускается вместе с низиной (на плато — остаётся наверху)
			local dy = (pl[3] < 8 and math.abs(pl[2]) < FOREST_HALF + 1) and floorY(pl[4]) or 0
			local base = CFrame.new(pl[2], 0.4 + pl[3] + dy, pl[4]) * CFrame.Angles(0, math.rad(pl[5]), 0)
			local sc = pl[6]
			for _, d in ipairs(PROP_KINDS[pl[1]]) do
				local size = Vector3.new(d[2][1], d[2][2], d[2][3]) * sc
				local p = deco({ Name = pl[1], Shape = SHAPES[d[1]], Size = size,
					CFrame = base * CFrame.new(Vector3.new(d[3][1], d[3][2], d[3][3]) * sc) * CFrame.Angles(math.rad(d[4][1]), math.rad(d[4][2]), math.rad(d[4][3])),
					Color = C(d[5][1], d[5][2], d[5][3]), Material = Enum.Material[d[6]], Transparency = d[7], Parent = folder })
				p.CanQuery = false
				p.CastShadow = size.Magnitude > 2.5
			end
		end
		folder.Parent = DECOR_STORE
		biomeDecor[di] = folder
	end
	for di, list in ipairs(SPAWN_DECOR) do
		local folder = Instance.new("Folder")
		folder.Name = "SpawnDecor" .. di
		for _, pl in ipairs(list) do
			local base = CFrame.new(pl[2], 0.4 + pl[3], pl[4]) * CFrame.Angles(0, math.rad(pl[5]), 0)
			local sc = pl[6]
			for _, d in ipairs(PROP_KINDS[pl[1]]) do
				local size = Vector3.new(d[2][1], d[2][2], d[2][3]) * sc
				local p = deco({ Name = pl[1], Shape = SHAPES[d[1]], Size = size,
					CFrame = base * CFrame.new(Vector3.new(d[3][1], d[3][2], d[3][3]) * sc) * CFrame.Angles(math.rad(d[4][1]), math.rad(d[4][2]), math.rad(d[4][3])),
					Color = C(d[5][1], d[5][2], d[5][3]), Material = Enum.Material[d[6]], Transparency = d[7], Parent = folder })
				p.CanQuery = false
				p.CastShadow = size.Magnitude > 2.5
			end
		end
		folder.Parent = DECOR_STORE
		spawnDecor[di] = folder
	end
end

local WEATHER = {
	leaves = { tex = "rbxasset://textures/particles/sparkles_main.dds", size = 0.7, speed = 5, rate = 35, light = 0.2 },
	snow = { tex = "rbxasset://textures/particles/sparkles_main.dds", size = 0.5, speed = 6, rate = 120, light = 0.4 },
	embers = { tex = "rbxasset://textures/particles/fire_main.dds", size = 0.6, speed = 4, rate = 70, light = 1 },
	stars = { tex = "rbxasset://textures/particles/sparkles_main.dds", size = 0.4, speed = 2, rate = 90, light = 1 },
	sand = { tex = "rbxasset://textures/particles/smoke_main.dds", size = 2.2, speed = 3, rate = 30, light = 0, color = { C(240, 215, 160), C(225, 195, 140) } },
	bubbles = { tex = "rbxasset://textures/particles/sparkles_main.dds", size = 0.6, speed = 1.5, rate = 60, light = 0.6, color = { C(200, 245, 255), C(255, 255, 255) } },
	candy = { tex = "rbxasset://textures/particles/sparkles_main.dds", size = 0.6, speed = 4, rate = 70, light = 0.5, color = { C(255, 120, 200), C(120, 220, 255) } },
	spooky = { tex = "rbxasset://textures/particles/fire_main.dds", size = 0.5, speed = 2, rate = 45, light = 1, color = { C(180, 80, 255), C(120, 255, 90) } },
	clouds = { tex = "rbxasset://textures/particles/smoke_main.dds", size = 4, speed = 1.5, rate = 18, light = 0.2, color = { C(255, 255, 255), C(235, 245, 255) } },
}
local currentBiome = 0
local function pick(list, k) return list[(k - 1) % #list + 1] end
local biomeLightReady = false
local function applyBiome(i)
	currentBiome = i
	local b = BIOMES[i]
	for _, e in ipairs(biomeParts) do
		local p, k, role = e.part, e.k, e.role
		if role == "floor" then p.Color = b.floor[k]
		elseif role == "clear" then p.Color = b.clear[k]
		elseif role == "dirt" then p.Color = b.dirt[k]
		elseif role == "top" then
			p.Color = b.top[k]
			p.Material = b.topMat
		elseif role == "path" then p.Color = b.path[k]
		elseif role == "edge" then p.Color = b.dirt[1]:Lerp(Color3.new(1, 1, 1), 0.35)
		elseif role == "leaf" then
			p.Color = pick(b.leaves, k)
			p.Material = b.leafMat
		elseif role == "vleaf" then
			p.Color = shadeColor(pick(b.leaves, k), e.shade)
			p.Material = b.leafMat
		elseif role == "trunk" then p.Color = b.trunk
		elseif role == "water" then
			p.Color = b.water
			p.Material = b.waterMat
		elseif role == "crystal" then p.Color = pick(b.crystals, k)
		elseif role == "petal" then p.Color = pick(b.flowers, k)
		elseif role == "tuft" then p.Color = b.tuft
		elseif role == "bulb" then p.Color = (k % 2 == 0) and pick(b.flowers, k) or pick(b.crystals, k)
		elseif role == "bloom" then
			p.Color = b.bloom
			p.Material = b.leafMat
		end
	end
	local w = WEATHER[b.particle]
	weather.Texture = w.tex
	weather.Size = NumberSequence.new(w.size, w.size * 0.6)
	weather.Speed = NumberRange.new(w.speed * 0.7, w.speed * 1.3)
	weather.Rate = w.rate
	weather.LightEmission = w.light
	weather.Color = ColorSequence.new(pick(b.leaves, 1), pick(b.flowers, 1))
	if b.particle == "snow" then weather.Color = ColorSequence.new(Color3.new(1, 1, 1)) end
	if b.particle == "embers" then weather.Color = ColorSequence.new(Color3.fromRGB(255, 170, 40), Color3.fromRGB(255, 60, 20)) end
	if w.color then weather.Color = ColorSequence.new(w.color[1], w.color[2]) end
	-- пузыри в «Океане» поднимаются, остальное падает сверху
	weather.Acceleration = (b.particle == "bubbles") and Vector3.new(0, 3, 0) or Vector3.new()
	for k, folder in ipairs(biomeDecor) do
		folder.Parent = (k == b.decor) and MAP or DECOR_STORE
	end
	for k, folder in ipairs(spawnDecor) do
		folder.Parent = (k == b.decor) and MAP or DECOR_STORE
	end
	-- погода и над спавном тоже
	for _, prop in ipairs({ "Texture", "Size", "Speed", "Rate", "LightEmission", "Color", "SpreadAngle", "RotSpeed", "Acceleration" }) do
		spawnWeather[prop] = weather[prop]
	end
	spawnWeather.Rate = weather.Rate * 0.6
	weather.SpreadAngle = Vector2.new(25, 25)
	weather.RotSpeed = NumberRange.new(-90, 90)
	-- яйцо локации (слот 1) меняется на яйцо этой локации
	local egg = eggs[1]
	egg.def = EGGS[b.egg]
	egg.hp = egg.def.hp
	egg.alive = true
	paintEgg(egg)
	setEggVisible(egg, true)
	applyLight(i, not biomeLightReady)
	biomeLightReady = true
	workspace:SetAttribute("Biome", i)
	workspace:SetAttribute("BiomeEnds", workspace:GetServerTimeNow() + BIOME_TIME)
end
applyBiome(1)

---------------------------------------------------------------------
-- СТРАЖ: сервер двигает невидимый «корень», клиенты рисуют монстра
---------------------------------------------------------------------
local guardRoot = newPart({ Name = "GuardianRoot", Size = Vector3.new(2, 2, 2), Transparency = 1, CanCollide = false })
guardRoot.CanTouch = false
guardRoot.CanQuery = false
guardRoot:SetAttribute("Chasing", false)
local guardian = { pos = Vector3.new(GUARD_HOME.X, 0, GUARD_HOME.Z), facing = Vector3.new(0, 0, -1) }
guardRoot.CFrame = CFrame.lookAt(GUARD_HOME, GUARD_HOME + guardian.facing)

---------------------------------------------------------------------
-- ИГРОКИ
---------------------------------------------------------------------
local state = {}
local store
do
	local ok, result = pcall(function() return DataStoreService:GetDataStore("EggGame_v7") end)
	if ok then store = result end
end

local function getRoot(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end
local function getHumanoid(player)
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end
local function petDef(entry)
	local egg = EGGS[entry.e]
	return egg and egg.pets[entry.p]
end
local function totalIncome(st)
	local sum = 0
	for _, entry in ipairs(st.pets) do
		local def = petDef(entry)
		if def then sum = sum + def.income end
	end
	return sum
end

local function applySpeed(player)
	local st = state[player]
	local hum = getHumanoid(player)
	if not st or not hum then return end
	if st.carrying and st.carrying.phase == "reveal" then return end
	-- скорость у всех одинаковая; пока тянешь питомца тросом — идёшь медленно
	hum.WalkSpeed = st.tugging and 5 or BASE_WALKSPEED
	hum.JumpHeight = st.tugging and 0 or 7.2
end

local function setTrail(player, on)
	local root = getRoot(player)
	local trail = root and root:FindFirstChild("RunTrail")
	if trail then trail.Enabled = on end
end

local function plotSpawnCFrame(plot)
	local pos = plot.center + Vector3.new(plot.inward * 12, 3.5, 0)
	return CFrame.lookAt(pos, pos + Vector3.new(plot.inward, 0, 0))
end

local function fmtCost(n) return "$" .. fmt(n) end

local function refreshHouse(plot, st)
	if not plot.owner or not st then
		plot.houseLabel.Text = ""
		plot.housePrompt.Enabled = false
		return
	end
	local text = "Питомцы " .. #st.pets .. " / " .. st.slots
	if st.slots < MAX_SLOTS then
		plot.housePrompt.Enabled = true
		plot.housePrompt.ObjectText = "Место №" .. (st.slots + 1) .. " • " .. fmtCost(slotCost(st.slots))
		text = text .. "\n+1 место: " .. fmtCost(slotCost(st.slots))
	else
		plot.housePrompt.Enabled = false
	end
	plot.houseLabel.Text = text
	plot.owner:SetAttribute("PetCount", #st.pets)
	plot.owner:SetAttribute("Slots", st.slots)
end

-- питомцы на базе: сервер ставит модели в случайные точки зоны, клиенты водят их по базе
local function refreshPlot(player)
	local st = state[player]
	if not st or not st.plot then return end
	local plot = st.plot
	for _, model in ipairs(plot.petModels) do model:Destroy() end
	plot.petModels = {}
	for i, entry in ipairs(st.pets) do
		local def = petDef(entry)
		if def then
			local scale = 1.5
			local model = buildPet(def, scale)
			local pos = plot.roamCenter + Vector3.new(rng:NextNumber(-plot.roamHalfX, plot.roamHalfX), 1.5 * scale, rng:NextNumber(-plot.roamHalfZ, plot.roamHalfZ))
			model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			model:SetAttribute("Owner", player.UserId)
			model:SetAttribute("Income", def.income)
			model:SetAttribute("Seed", i)
			model:SetAttribute("Scale", scale)
			model:SetAttribute("Home", plot.roamCenter)
			model:SetAttribute("HalfX", plot.roamHalfX)
			model:SetAttribute("HalfZ", plot.roamHalfZ)
			local _, gui = billboard(model.PrimaryPart, def.name .. "\n$" .. fmt(def.income) .. "/с", RARITIES[def.rarity].color, UDim2.new(0, 150, 0, 44), Vector3.new(0, 3.6 * scale, 0), 70)
			gui.Name = "PetTag"
			model.Parent = DISPLAYS
			table.insert(plot.petModels, model)
		end
	end
	player:SetAttribute("Income", totalIncome(st))
	local list = {}
	for _, entry in ipairs(st.pets) do table.insert(list, entry.e .. ":" .. entry.p) end
	player:SetAttribute("PetList", table.concat(list, ","))
	refreshHouse(plot, st)
end

local function buySlot(player, plot)
	local st = state[player]
	local stats = player:FindFirstChild("leaderstats")
	if not st or st.plot ~= plot or not stats then
		notify(player, "Это чужая база!", Color3.fromRGB(255, 90, 90))
		return
	end
	if st.slots >= MAX_SLOTS then return end
	local cost = slotCost(st.slots)
	if stats["Деньги"].Value < cost then
		notify(player, "Не хватает денег: нужно " .. fmtCost(cost), Color3.fromRGB(255, 90, 90))
		return
	end
	stats["Деньги"].Value = stats["Деньги"].Value - cost
	st.slots = st.slots + 1
	refreshHouse(plot, st)
	notify(player, "Новое место для питомца! Теперь мест: " .. st.slots, Color3.fromRGB(120, 255, 140))
	remotes.Built:FireClient(player, plot.housePrompt.Parent.Position)
end

for _, plot in ipairs(plots) do
	plot.housePrompt.Triggered:Connect(function(player) buySlot(player, plot) end)
	refreshHouse(plot, nil)
end

local function inPlot(plot, pos)
	return plot and math.abs(pos.X - plot.center.X) < PLOT_W / 2 and math.abs(pos.Z - plot.center.Z) < PLOT_D / 2
end

local function endCarry(player, reason)
	local st = state[player]
	if not st or not st.carrying then return end
	if st.carrying.model then st.carrying.model:Destroy() end
	st.carrying = nil
	remotes.Carry:FireClient(player, "end", reason)
	setTrail(player, false)
	applySpeed(player)
end

local function loseCarry(player, reason, code)
	if reason then notify(player, reason, Color3.fromRGB(255, 90, 90)) end
	endCarry(player, code or "lost")
end

local function deliver(player)
	local st = state[player]
	local def = st.carrying.def
	local stats = player.leaderstats
	local entry = { e = def.eggIndex, p = def.petIndex }
	if #st.pets < st.slots then
		table.insert(st.pets, entry)
		notify(player, def.name .. " теперь на базе! +$" .. fmt(def.income) .. "/с", Color3.fromRGB(120, 255, 140))
	else
		local worst, worstIncome = nil, math.huge
		for i, e in ipairs(st.pets) do
			local d = petDef(e)
			if d and d.income < worstIncome then worst, worstIncome = i, d.income end
		end
		if worst and def.income > worstIncome then
			local old = petDef(st.pets[worst])
			stats["Деньги"].Value = stats["Деньги"].Value + old.income * 20
			st.pets[worst] = entry
			notify(player, def.name .. " заменил «" .. old.name .. "» (продан за $" .. fmt(old.income * 20) .. ")", Color3.fromRGB(120, 255, 140))
		else
			stats["Деньги"].Value = stats["Деньги"].Value + def.income * 20
			notify(player, "База полна! " .. def.name .. " продан за $" .. fmt(def.income * 20), Color3.fromRGB(255, 220, 90))
		end
	end
	endCarry(player, "delivered")
	refreshPlot(player)
end

-- удача приманки: редкие питомцы выпадают чаще (каждая ступень редкости × luck^0.35)
local function rollPet(eggDef, luck)
	luck = luck or 1
	local total = 0
	for _, pet in ipairs(eggDef.pets) do total = total + pet.weight * luck ^ ((pet.rarity - 1) * 0.35) end
	local roll = rng:NextNumber() * total
	for _, pet in ipairs(eggDef.pets) do
		roll = roll - pet.weight * luck ^ ((pet.rarity - 1) * 0.35)
		if roll <= 0 then return pet end
	end
	return eggDef.pets[1]
end

-- какие питомцы уже пойманы (для «Индекса»): ключи "яйцо:питомец"
local function setFound(player)
	local st = state[player]
	if not st then return end
	local list = {}
	for key in pairs(st.found) do table.insert(list, key) end
	player:SetAttribute("Found", table.concat(list, ","))
end

-- пойманный питомец: раскрытие «1 к N», потом погоня до базы
local function givePet(player, eggDef, def)
	local st = state[player]
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hum = getHumanoid(player)
	if not st or not head or not hum then return end

	-- питомец над головой: клиенты сами ведут его за игроком и анимируют
	local model = buildPet(def, 0.8)
	model:PivotTo(head.CFrame * CFrame.new(0, 3.2, 0))
	model:SetAttribute("Carrier", player.UserId)
	model.Parent = CARRIED

	st.carrying = { def = def, egg = eggDef, model = model, phase = "reveal" }
	hum.WalkSpeed = 0
	hum.JumpHeight = 0

	local key = def.eggIndex .. ":" .. def.petIndex
	local firstTime = not st.found[key]
	st.found[key] = true
	st.eggs = (st.eggs or 0) + 1          -- счётчик пойманных питомцев (для стенда)
	setFound(player)
	local newBest = def.displayChance > st.best
	if newBest then st.best = def.displayChance end
	local rarity = RARITIES[def.rarity]
	remotes.Reveal:FireClient(player, def, def.displayChance, rarity.name, rarity.color, newBest, fmt(def.income), eggDef.color, firstTime)

	local carry = st.carrying
	task.delay(REVEAL_TIME, function()
		if state[player] and state[player].carrying == carry then
			carry.phase = "run"
			carry.deadline = os.clock() + CARRY_TIME
			carry.chaseFrom = os.clock() + WAKE_DELAY
			applySpeed(player)
			setTrail(player, true)
			remotes.Carry:FireClient(player, "start", CARRY_TIME, def.name)
		end
	end)
end

---------------------------------------------------------------------
-- ДИКИЕ ПИТОМЦЫ: бегают по низине, сбегаются к приманке, их оглушают оружием и ловят тросом.
-- Сервер считает, где питомец, и пишет это в атрибуты (Pos, Yaw, State); клиенты плавно двигают модель.
---------------------------------------------------------------------
local WILD = Instance.new("Folder")
WILD.Name = "WildPets"
WILD.Parent = MAP
local wild = {}
local activeBaits = {}
local HP_MUL = { 0.6, 0.8, 1, 1.3, 1.7, 2.2, 3 }
local W_MUL = { 1, 1.3, 1.6, 2, 2.6, 3.4, 4.5 }
local W = {}       -- функции диких питомцев (в таблице, чтобы не плодить локальные переменные)
function W.clamp(p)
	return Vector3.new(math.clamp(p.X, -FOREST_HALF + 3, FOREST_HALF - 3), 0, math.clamp(p.Z, RAMP_END + 2, FOREST_END - 8))
end
function W.point()
	return Vector3.new(rng:NextNumber(-FOREST_HALF + 5, FOREST_HALF - 5), 0, rng:NextNumber(RAMP_END + 8, FOREST_END - 14))
end
-- табличка над питомцем: имя цвета редкости, полоска здоровья, нужная сила броска
function W.tag(w)
	local bb = Instance.new("BillboardGui")
	bb.Name = "WildTag"
	bb.Size = UDim2.new(0, 190, 0, 62)
	bb.StudsOffset = Vector3.new(0, 4.6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0.4, 0)
	name.Font = FONT
	name.TextScaled = true
	name.TextColor3 = RARITIES[w.def.rarity].color
	name.Text = w.def.name .. " • " .. RARITIES[w.def.rarity].name
	local ns = Instance.new("UIStroke")
	ns.Thickness = 2.5
	ns.Parent = name
	name.Parent = bb
	local back = Instance.new("Frame")
	back.Position = UDim2.new(0.1, 0, 0.44, 0)
	back.Size = UDim2.new(0.8, 0, 0.2, 0)
	back.BackgroundColor3 = Color3.fromRGB(30, 25, 40)
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
	local bs = Instance.new("UIStroke")
	bs.Thickness = 2
	bs.Parent = back
	back.Parent = bb
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	fill.Parent = back
	local info = Instance.new("TextLabel")
	info.BackgroundTransparency = 1
	info.Position = UDim2.new(0, 0, 0.68, 0)
	info.Size = UDim2.new(1, 0, 0.32, 0)
	info.Font = FONT
	info.TextScaled = true
	info.TextColor3 = Color3.fromRGB(255, 235, 150)
	local is = Instance.new("UIStroke")
	is.Thickness = 2
	is.Parent = info
	info.Parent = bb
	bb.Parent = w.model.PrimaryPart
	w.fill, w.info = fill, info
	W.refresh(w)
end
function W.refresh(w)
	w.fill.Size = UDim2.new(math.clamp(w.hp / w.maxHp, 0, 1), 0, 1, 0)
	if w.state == "stun" or w.state == "tug" then
		w.fill.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
		w.info.Text = "💫 ОГЛУШЁН • 💪 нужно " .. fmt(w.weight)
	else
		w.fill.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
		w.info.Text = "❤ " .. fmt(math.max(0, math.ceil(w.hp))) .. "  •  💪 " .. fmt(w.weight)
	end
	w.model:SetAttribute("Hp", w.hp)
	w.model:SetAttribute("MaxHp", w.maxHp)
end
function W.remove(w)
	for i, x in ipairs(wild) do
		if x == w then
			table.remove(wild, i)
			break
		end
	end
	w.dead = true
	w.model:Destroy()
end
function W.setState(w, s)
	w.state = s
	w.model:SetAttribute("State", s)
end
-- новый дикий питомец; mode: "walk" — гуляет, "lure" — бежит к приманке, "flee" — удирает (выскочил из яйца)
function W.spawn(eggDef, def, pos, mode, bait)
	if #wild >= MAX_WILD then
		for _, x in ipairs(wild) do
			if x.state == "walk" then
				W.remove(x)
				break
			end
		end
		if #wild >= MAX_WILD then return end
	end
	local scale = 1.25
	local model = buildPet(def, scale)
	pos = W.clamp(pos)
	local yaw = rng:NextNumber(0, math.pi * 2)
	model:PivotTo(CFrame.new(pos + Vector3.new(0, floorY(pos.Z) + 0.4 + 1.5 * scale, 0)) * CFrame.Angles(0, yaw, 0))
	local base = math.sqrt(eggDef.hp)
	local w = { model = model, def = def, egg = eggDef, scale = scale, pos = pos, yaw = yaw, state = mode, bait = bait,
		maxHp = math.max(5, math.floor(eggDef.hp * HP_MUL[def.rarity])), weight = math.max(5, math.floor(base * 2 * W_MUL[def.rarity] + 0.5)),
		born = os.clock(), fleeUntil = os.clock() + 2.5, target = W.point() }
	w.hp = w.maxHp
	model:SetAttribute("Wild", true)
	model:SetAttribute("Scale", scale)
	model:SetAttribute("Weight", w.weight)
	model:SetAttribute("Rarity", def.rarity)
	model:SetAttribute("Pos", model:GetPivot().Position)
	model:SetAttribute("Yaw", yaw)
	W.setState(w, mode)
	model.Parent = WILD
	W.tag(w)
	table.insert(wild, w)
	return w
end
-- точка у края низины (питомец «выбегает из кустов»)
function W.edgePoint(near)
	local side = (rng:NextNumber() < 0.5) and -1 or 1
	return Vector3.new(side * (FOREST_HALF - 3), 0, math.clamp(near.Z + rng:NextNumber(-25, 25), RAMP_END + 4, FOREST_END - 10))
end
function W.stun(w, player)
	W.setState(w, "stun")
	w.hp = 0
	w.stunUntil = os.clock() + STUN_TIME
	W.refresh(w)
	if player then notify(player, w.def.name .. " оглушён! Возьми трос и кидай — нужна сила " .. fmt(w.weight), Color3.fromRGB(255, 230, 120)) end
end
-- шаг движения всех диких питомцев
function W.update(dt, now, sendAttrs)
	for i = #wild, 1, -1 do
		local w = wild[i]
		local speed, goal = 0, nil
		if w.state == "stun" then
			if now > w.stunUntil then
				w.hp = w.maxHp
				w.fleeUntil = now + 4
				W.setState(w, "flee")
				W.refresh(w)
			end
		elseif w.state == "tug" then
			local root = w.tugBy and getRoot(w.tugBy)
			if not root or not state[w.tugBy] or state[w.tugBy].tugging ~= w or now - w.tugStart > 30 then
				-- игрок пропал или так и не дотянул — отпускаем
				local ps = w.tugBy and state[w.tugBy]
				if ps and ps.tugging == w then
					ps.tugging = nil
					applySpeed(w.tugBy)
				end
				w.tugBy = nil
				w.stunUntil = now + 3
				W.setState(w, "stun")
			else
				goal, speed = Vector3.new(root.Position.X, 0, root.Position.Z), 2.5
			end
		elseif w.state == "lure" or w.state == "eat" then
			if not w.bait or not w.bait.alive then
				w.bait = nil
				W.setState(w, "walk")
			elseif w.state == "lure" then
				goal, speed = w.bait.pos, 15
				if (w.pos - w.bait.pos).Magnitude < 3.2 then W.setState(w, "eat") end
			end
		elseif w.state == "flee" then
			if now > w.fleeUntil then
				W.setState(w, "walk")
			else
				-- удирает от ближайшего игрока
				local away, best = nil, 40
				for player in pairs(state) do
					local root = getRoot(player)
					if root then
						local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - w.pos).Magnitude
						if d < best then away, best = w.pos - Vector3.new(root.Position.X, 0, root.Position.Z), d end
					end
				end
				if away and away.Magnitude > 0.1 then goal, speed = w.pos + away.Unit * 10, 17 else goal, speed = w.target, 12 end
			end
		end
		if w.state == "walk" then
			-- приманка рядом — бежит к ней; игрок вплотную — пугается
			for _, b in ipairs(activeBaits) do
				if b.alive and (b.pos - w.pos).Magnitude < 75 then
					w.bait = b
					W.setState(w, "lure")
					break
				end
			end
			if w.state == "walk" then
				for player in pairs(state) do
					local root = getRoot(player)
					if root and (Vector3.new(root.Position.X, 0, root.Position.Z) - w.pos).Magnitude < 8 then
						w.fleeUntil = now + 2.5
						W.setState(w, "flee")
						break
					end
				end
			end
			if w.state == "walk" then
				if (w.target - w.pos).Magnitude < 2 then w.target = W.point() end
				goal, speed = w.target, 7
			end
		end
		if goal and speed > 0 then
			local delta = Vector3.new(goal.X - w.pos.X, 0, goal.Z - w.pos.Z)
			local dist = delta.Magnitude
			if dist > 0.2 then
				local stepLen = math.min(dist, speed * dt)
				w.pos = W.clamp(w.pos + delta.Unit * stepLen)
				if w.state ~= "tug" then w.yaw = math.atan2(-delta.X, -delta.Z) end
			end
		end
		-- спокойные гуляки исчезают через 2.5 минуты, чтобы не копились
		if w.ambient and w.state == "walk" and now - w.born > 150 then W.remove(w) end
		if sendAttrs and not w.dead then
			w.model:SetAttribute("Pos", Vector3.new(w.pos.X, floorY(w.pos.Z) + 0.4 + 1.5 * w.scale, w.pos.Z))
			w.model:SetAttribute("Yaw", w.yaw)
		end
	end
end

-- ЯЙЦА: оружием разбиваешь яйцо — из него выскакивает дикий питомец и удирает
local function breakEgg(egg, player)
	egg.alive = false
	setEggVisible(egg, false)
	remotes.EggBreak:FireAllClients(egg.index)
	local def = rollPet(egg.def, 1)
	local w = W.spawn(egg.def, def, Vector3.new(egg.shell.Position.X, 0, egg.shell.Position.Z), "flee")
	if w then notify(player, "Из яйца выскочил «" .. def.name .. "»! Догони, оглуши оружием и поймай тросом", Color3.fromRGB(255, 230, 120)) end
	task.delay(egg.def.respawn, function()
		egg.hp = egg.def.hp
		egg.alive = true
		setEggVisible(egg, true)
	end)
end

remotes.Hit.OnServerEvent:Connect(function(player)
	local st = state[player]
	if not st or st.tugging then return end
	local now = os.clock()
	if now - st.lastHit < HIT_COOLDOWN then return end
	local root = getRoot(player)
	if not root then return end
	local stats = player:FindFirstChild("leaderstats")
	local power = stats and stats["Урон"].Value or 1
	local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
	-- с питомцем в руках оружием можно оглушить Стража (раз в 6 секунд)
	if st.carrying then
		if st.carrying.phase == "run" and now - (st.guardHitAt or 0) > 6 and (flat - guardian.pos).Magnitude < 14 then
			st.lastHit = now
			st.guardHitAt = now
			guardian.stunUntil = now + 1.6
			remotes.PetHit:FireAllClients(guardRoot, power, "guard")
			notify(player, "Страж оглушён! Беги!", Color3.fromRGB(255, 230, 120))
		end
		return
	end
	local bestEgg, eggDist = nil, HIT_RANGE
	for _, egg in ipairs(eggs) do
		if egg.alive then
			local d = (egg.shell.Position - root.Position).Magnitude
			if d < eggDist then bestEgg, eggDist = egg, d end
		end
	end
	local bestPet, petDist = nil, 11
	for _, w in ipairs(wild) do
		if w.state ~= "stun" and w.state ~= "tug" then
			local d = (w.pos - flat).Magnitude
			if d < petDist then bestPet, petDist = w, d end
		end
	end
	if bestPet and (not bestEgg or petDist < eggDist) then
		st.lastHit = now
		bestPet.hp = bestPet.hp - power
		remotes.PetHit:FireAllClients(bestPet.model, power, "pet")
		if bestPet.hp <= 0 then
			W.stun(bestPet, player)
		else
			if bestPet.state == "walk" then
				bestPet.fleeUntil = now + 1.2
				W.setState(bestPet, "flee")
			end
			W.refresh(bestPet)
		end
		return
	end
	if not bestEgg then return end
	st.lastHit = now
	bestEgg.hp = bestEgg.hp - power
	remotes.EggHit:FireAllClients(bestEgg.index, power, player.UserId)
	updateEgg(bestEgg)
	if bestEgg.hp <= 0 then breakEgg(bestEgg, player) end
end)

---------------------------------------------------------------------
-- СНАРЯЖЕНИЕ: оружие, тросы, приманки (покупаются в трёх магазинах у входа)
---------------------------------------------------------------------
local G = {}
function G.picksCSV(st)
	local list = {}
	for i = 1, #WEAPONS do
		if st.picks[i] then table.insert(list, tostring(i)) end
	end
	return table.concat(list, ",")
end
function G.styleTool(tool, weapon)
	local handle = tool and tool:FindFirstChild("Handle")
	if not handle then return end
	for _, c in ipairs(tool:GetChildren()) do
		if c:GetAttribute("ArtPart") then c:Destroy() end
	end
	buildWeapon(weapon, nil, 1, tool, false, handle)
	tool.ToolTip = weapon.name .. " • урон " .. fmt(weapon.power)
end
function G.syncWeapon(player)
	local st = state[player]
	local stats = player:FindFirstChild("leaderstats")
	if not st or not stats then return end
	local weapon = WEAPONS[st.equipped]
	stats["Урон"].Value = weapon.power
	player:SetAttribute("PicksOwned", G.picksCSV(st))
	player:SetAttribute("PickEquipped", st.equipped)
	local char = player.Character
	local backpack = player:FindFirstChild("Backpack")
	G.styleTool(char and char:FindFirstChild("Оружие"), weapon)
	G.styleTool(backpack and backpack:FindFirstChild("Оружие"), weapon)
end
-- трос в руке: моток именно этого троса (витки, крюк, кристалл…)
function G.styleRope(tool, rope)
	local handle = tool and tool:FindFirstChild("Handle")
	if not handle then return end
	for _, c in ipairs(tool:GetChildren()) do
		if c:GetAttribute("ArtPart") then c:Destroy() end
	end
	buildArt(ART.ropes[rope.index], nil, 1, tool, false, handle, rope.glow and rope.color or nil)
	tool.ToolTip = rope.name .. " • прочность " .. fmt(rope.limit)
end
function G.syncRope(player)
	local st = state[player]
	if not st then return end
	local rope = ROPES[st.rope]
	player:SetAttribute("RopeOwned", st.ropeOwned)
	player:SetAttribute("RopeEquipped", st.rope)
	player:SetAttribute("RopeLimit", rope.limit)
	local char = player.Character
	local backpack = player:FindFirstChild("Backpack")
	G.styleRope(char and char:FindFirstChild("Трос"), rope)
	G.styleRope(backpack and backpack:FindFirstChild("Трос"), rope)
end
function G.syncBaits(player)
	local st = state[player]
	if not st then return end
	local list = {}
	for i = 1, #BAITS do list[i] = tostring(st.baits[i] or 0) end
	player:SetAttribute("Baits", table.concat(list, ","))
	player:SetAttribute("BaitSel", st.baitSel)
	local b = BAITS[st.baitSel]
	for k = 1, 2 do
		local holder = (k == 1) and player.Character or player:FindFirstChild("Backpack")
		local tool = holder and holder:FindFirstChild("Приманка")
		if tool then
			tool.ToolTip = b.icon .. " " .. b.name .. " × " .. (st.baits[st.baitSel] or 0)
			-- в руке — выбранная приманка
			if tool:GetAttribute("BaitShown") ~= st.baitSel then
				tool:SetAttribute("BaitShown", st.baitSel)
				local handle = tool:FindFirstChild("Handle")
				for _, c in ipairs(tool:GetChildren()) do
					if c:GetAttribute("ArtPart") then c:Destroy() end
				end
				if handle then buildArt(ART.baits[st.baitSel], nil, 0.8, tool, false, handle, nil) end
			end
		end
	end
end
function G.money(player, cost)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return false end
	if stats["Деньги"].Value < cost then
		notify(player, "Не хватает денег: нужно $" .. fmt(cost), Color3.fromRGB(255, 90, 90))
		return false
	end
	stats["Деньги"].Value = stats["Деньги"].Value - cost
	return true
end

remotes.BuyPick.OnServerEvent:Connect(function(player, index)
	local st = state[player]
	index = tonumber(index)
	if not st or not index or not WEAPONS[index] then return end
	local weapon = WEAPONS[index]
	if st.picks[index] then
		notify(player, "Это оружие уже куплено", Color3.fromRGB(255, 220, 90))
		return
	end
	if index > 1 and not st.picks[index - 1] then
		notify(player, "Сначала купи «" .. WEAPONS[index - 1].name .. "»", Color3.fromRGB(255, 90, 90))
		return
	end
	if not G.money(player, weapon.price) then return end
	st.picks[index] = true
	st.equipped = index
	G.syncWeapon(player)
	notify(player, weapon.name .. " куплен! Урон " .. fmt(weapon.power), Color3.fromRGB(120, 255, 140))
	remotes.Upgraded:FireClient(player, weapon.power, index, "weapon")
end)
remotes.EquipPick.OnServerEvent:Connect(function(player, index)
	local st = state[player]
	index = tonumber(index)
	if not st or not index or not st.picks[index] then return end
	st.equipped = index
	G.syncWeapon(player)
	notify(player, "В руках: " .. WEAPONS[index].name, Color3.fromRGB(120, 220, 255))
end)
remotes.BuyRope.OnServerEvent:Connect(function(player, index)
	local st = state[player]
	index = tonumber(index)
	if not st or not index or not ROPES[index] then return end
	if index <= st.ropeOwned then
		notify(player, "Этот трос уже куплен", Color3.fromRGB(255, 220, 90))
		return
	end
	if index > st.ropeOwned + 1 then
		notify(player, "Сначала купи «" .. ROPES[st.ropeOwned + 1].name .. "»", Color3.fromRGB(255, 90, 90))
		return
	end
	if not G.money(player, ROPES[index].price) then return end
	st.ropeOwned = index
	st.rope = index
	G.syncRope(player)
	notify(player, ROPES[index].name .. " куплен! Прочность " .. fmt(ROPES[index].limit), Color3.fromRGB(120, 255, 140))
	remotes.Upgraded:FireClient(player, ROPES[index].limit, index, "rope")
end)
remotes.EquipRope.OnServerEvent:Connect(function(player, index)
	local st = state[player]
	index = tonumber(index)
	if not st or not index or index < 1 or index > st.ropeOwned then return end
	st.rope = index
	G.syncRope(player)
	notify(player, "Трос: " .. ROPES[index].name, Color3.fromRGB(120, 220, 255))
end)
remotes.BuyBait.OnServerEvent:Connect(function(player, index)
	local st = state[player]
	index = tonumber(index)
	if not st or not index or not BAITS[index] then return end
	local b = BAITS[index]
	if not G.money(player, b.price * BAIT_PACK) then return end
	st.baits[index] = (st.baits[index] or 0) + BAIT_PACK
	st.baitSel = index
	G.syncBaits(player)
	notify(player, "+" .. BAIT_PACK .. " " .. b.icon .. " " .. b.name .. "! Возьми «Приманку» и положи её в низине", Color3.fromRGB(120, 255, 140))
	remotes.Upgraded:FireClient(player, b.luck, index, "bait")
end)
remotes.SelectBait.OnServerEvent:Connect(function(player, index)
	local st = state[player]
	index = tonumber(index)
	if not st or not index or not BAITS[index] then return end
	st.baitSel = index
	G.syncBaits(player)
end)

-- ПРИМАНКА: кладётся перед игроком в низине; к ней сбегаются питомцы, из кустов выбегает новый
function G.placeBait(player)
	local st = state[player]
	local root = getRoot(player)
	if not st or not root or st.carrying then return end
	if root.Position.Z < RAMP_END - 4 then
		notify(player, "Приманку кладут внизу, в локации", Color3.fromRGB(255, 220, 90))
		return
	end
	if st.bait and st.bait.alive then
		notify(player, "Твоя приманка уже лежит", Color3.fromRGB(255, 220, 90))
		return
	end
	local bi = st.baitSel
	if (st.baits[bi] or 0) <= 0 then
		bi = nil
		for i = #BAITS, 1, -1 do
			if (st.baits[i] or 0) > 0 then
				bi = i
				break
			end
		end
		if not bi then
			notify(player, "Приманки кончились! Купи в магазине приманок", Color3.fromRGB(255, 90, 90))
			return
		end
		st.baitSel = bi
	end
	st.baits[bi] = st.baits[bi] - 1
	G.syncBaits(player)
	local bait = BAITS[bi]
	local flat = W.clamp(Vector3.new(root.Position.X, 0, root.Position.Z) + Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) * 4)
	local y = floorY(flat.Z) + 0.4
	local model = Instance.new("Model")
	model.Name = "Bait"
	local plate = deco({ Name = "BaitPlate", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 3.2, 3.2), CFrame = CFrame.new(flat.X, y + 0.2, flat.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(150, 100, 55), Material = Enum.Material.WoodPlanks, Parent = model })
	deco({ Name = "BaitRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 9, 9), CFrame = CFrame.new(flat.X, y + 0.05, flat.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Color = bait.color, Material = Enum.Material.Neon, Transparency = 0.55, Parent = model })
	food(model, CFrame.new(flat.X, y + 0.4, flat.Z), bait, 1)
	local smell = Instance.new("ParticleEmitter")
	smell.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	smell.Color = ColorSequence.new(bait.color, Color3.new(1, 1, 1))
	smell.LightEmission = 0.8
	smell.Size = NumberSequence.new(0.5, 0)
	smell.Rate = 18
	smell.Lifetime = NumberRange.new(1, 2)
	smell.Speed = NumberRange.new(2, 4)
	smell.SpreadAngle = Vector2.new(30, 30)
	smell.Parent = plate
	local label = billboard(plate, bait.icon .. " " .. bait.name, Color3.fromRGB(255, 240, 170), UDim2.new(0, 200, 0, 36), Vector3.new(0, 4, 0), 90)
	model.Parent = MAP
	local rec = { pos = flat, owner = player, luck = bait.luck, alive = true, model = model, ends = os.clock() + BAIT_TIME }
	st.bait = rec
	table.insert(activeBaits, rec)
	notify(player, bait.icon .. " Приманка лежит! Питомцы бегут к ней — оглуши и лови тросом", Color3.fromRGB(255, 230, 120))
	-- через пару секунд из кустов выбегает новый питомец (чем лучше приманка, тем реже он обычный)
	task.delay(2.5, function()
		if not rec.alive then return end
		local eggDef = EGGS[BIOMES[currentBiome].egg]
		if rng:NextNumber() < 0.04 then eggDef = EGGS[GOLDEN_EGG] end
		W.spawn(eggDef, rollPet(eggDef, bait.luck), W.edgePoint(flat), "lure", rec)
	end)
	task.spawn(function()
		while rec.alive and os.clock() < rec.ends do
			label.Text = bait.icon .. " " .. bait.name .. "  " .. math.ceil(rec.ends - os.clock()) .. "с"
			task.wait(1)
		end
		rec.alive = false
		model:Destroy()
		for i, b in ipairs(activeBaits) do
			if b == rec then
				table.remove(activeBaits, i)
				break
			end
		end
	end)
end

-- ТРОС: клиент выбирает силу броска на шкале (0..1) и присылает цель.
-- Слабо — не долетит, сильнее прочности троса — трос рвётся. Попал — начинается перетягивание.
remotes.Lasso.OnServerEvent:Connect(function(player, action, target, power)
	local st = state[player]
	local root = getRoot(player)
	local stats = player:FindFirstChild("leaderstats")
	if not st or not root or not stats then return end
	local now = os.clock()
	if action == "throw" then
		power = tonumber(power)
		if not power or typeof(target) ~= "Instance" or st.carrying or st.tugging then return end
		power = math.clamp(power, 0, 1)
		if now - (st.lastThrow or 0) < 0.8 then return end
		st.lastThrow = now
		local S = stats["Сила"].Value
		local rope = ROPES[st.rope]
		local F = power * S
		-- тренировка на чучеле
		if target:GetAttribute("Dummy") then
			local rec
			for _, dm in ipairs(dummies) do
				if dm.model == target then rec = dm end
			end
			if not rec or (rec.pos - root.Position).Magnitude > LASSO_RANGE then return end
			if now - (st.lastTrain or 0) < TRAIN_COOLDOWN then return end
			st.lastTrain = now
			if F > rope.limit then
				remotes.Lasso:FireAllClients("rope", player, target.PrimaryPart, "snap")
				notify(player, "Трос порвался! Он держит только " .. fmt(rope.limit) .. " — кидай слабее или купи трос прочнее", Color3.fromRGB(255, 90, 90))
				return
			end
			remotes.Lasso:FireAllClients("rope", player, target.PrimaryPart, "hit")
			local gain = math.max(1, math.floor((rope.train + math.floor(S * 0.015)) * (0.5 + power * 0.5) + 0.5))
			stats["Сила"].Value = S + gain
			remotes.Gain:FireClient(player, gain)
			return
		end
		local w
		for _, x in ipairs(wild) do
			if x.model == target then w = x end
		end
		if not w or w.tugBy then return end
		local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
		if (w.pos - flat).Magnitude > LASSO_RANGE + 4 then return end
		if w.state ~= "stun" then
			remotes.Lasso:FireAllClients("rope", player, w.model.PrimaryPart, "miss")
			notify(player, "Питомец увернулся! Сначала оглуши его оружием", Color3.fromRGB(255, 220, 90))
			return
		end
		if F < w.weight then
			remotes.Lasso:FireAllClients("rope", player, w.model.PrimaryPart, "short")
			if S < w.weight then
				notify(player, "Слишком тяжёлый: нужна сила " .. fmt(w.weight) .. ", у тебя " .. fmt(S) .. ". Тренируйся на чучеле!", Color3.fromRGB(255, 90, 90))
			else
				notify(player, "Не долетел! Кидай сильнее — нужно " .. fmt(w.weight), Color3.fromRGB(255, 220, 90))
			end
			return
		end
		if F > rope.limit then
			remotes.Lasso:FireAllClients("rope", player, w.model.PrimaryPart, "snap")
			notify(player, "Трос порвался! Он держит " .. fmt(rope.limit) .. " — кидай слабее", Color3.fromRGB(255, 90, 90))
			return
		end
		-- поймал! перетягивание: зелёная зона шире, если трос с запасом
		w.tugBy = player
		w.tugStart = now
		W.setState(w, "tug")
		W.refresh(w)
		st.tugging = w
		applySpeed(player)
		local limit = math.clamp(0.55 + 0.4 * (rope.limit - w.weight) / rope.limit, 0.6, 0.95)
		local pull = math.clamp((S / w.weight) ^ 0.5, 1, 2)
		w.tugDur = (2.5 + w.def.rarity * 0.5) / pull
		remotes.Lasso:FireAllClients("rope", player, w.model.PrimaryPart, "catch")
		remotes.Lasso:FireClient(player, "tug", w.model, limit, w.tugDur, w.def.rarity, w.def.name)
	elseif action == "tug" then
		local w = st.tugging
		st.tugging = nil
		applySpeed(player)
		if not w or w.tugBy ~= player or w.dead then return end
		w.tugBy = nil
		if target == true and now - w.tugStart >= w.tugDur * 0.6 then
			W.remove(w)
			remotes.Lasso:FireAllClients("ropeEnd", player, "ok")
			givePet(player, w.egg, w.def)
		else
			w.hp = w.maxHp
			w.fleeUntil = now + 4
			W.setState(w, "flee")
			W.refresh(w)
			remotes.Lasso:FireAllClients("ropeEnd", player, "snap")
			notify(player, "Трос лопнул — " .. w.def.name .. " вырвался и убежал!", Color3.fromRGB(255, 90, 90))
		end
	end
end)

remotes.Drop.OnServerEvent:Connect(function(player)
	local st = state[player]
	if st and st.carrying and st.carrying.phase == "run" then
		loseCarry(player, "Ты бросил питомца, и он убежал в лес", "drop")
	end
end)

-- ИНСТРУМЕНТЫ: 1 — оружие, 2 — трос, 3 — приманка
function G.makeTools(player, backpack, char)
	local st = state[player]
	if not backpack.Parent then return end
	if not backpack:FindFirstChild("Оружие") and not char:FindFirstChild("Оружие") then
		local tool = Instance.new("Tool")
		tool.Name = "Оружие"
		tool.CanBeDropped = false
		tool.Grip = CFrame.new(0, 0, 0.15)
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(0.36, 0.36, 1.7)
		handle.CanCollide = false
		handle.Parent = tool
		G.styleTool(tool, WEAPONS[st and st.equipped or 1])
		tool.Parent = backpack
	end
	if not backpack:FindFirstChild("Трос") and not char:FindFirstChild("Трос") then
		local tool = Instance.new("Tool")
		tool.Name = "Трос"
		tool.CanBeDropped = false
		tool.Grip = CFrame.new(0, -0.2, 0) * CFrame.Angles(0, math.rad(90), 0)
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(0.4, 0.4, 0.4)
		handle.Transparency = 1
		handle.CanCollide = false
		handle.Parent = tool
		G.styleRope(tool, ROPES[st and st.rope or 1])
		tool.Parent = backpack
	end
	if not backpack:FindFirstChild("Приманка") and not char:FindFirstChild("Приманка") then
		local tool = Instance.new("Tool")
		tool.Name = "Приманка"
		tool.CanBeDropped = false
		tool.Grip = CFrame.new(0, -0.3, 0)
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(0.4, 0.4, 0.4)
		handle.Transparency = 1
		handle.CanCollide = false
		handle.Parent = tool
		tool.Activated:Connect(function() G.placeBait(player) end)
		tool.Parent = backpack
		G.syncBaits(player)
	end
end

local function loadData(player)
	if not store then return nil end
	local ok, data = pcall(function() return store:GetAsync("Player_" .. player.UserId) end)
	if ok then return data end
	warn("Загрузка не удалась:", data)
	return nil
end

local function saveData(player)
	local st = state[player]
	local stats = player:FindFirstChild("leaderstats")
	if not store or not st or not stats then return end
	local picks, found = {}, {}
	for i in pairs(st.picks) do table.insert(picks, i) end
	for key in pairs(st.found) do table.insert(found, key) end
	local baits = {}
	for i = 1, #BAITS do baits[i] = st.baits[i] or 0 end
	local data = { money = stats["Деньги"].Value, strength = stats["Сила"].Value, pets = st.pets, best = st.best, slots = st.slots,
		picks = picks, equipped = st.equipped, found = found, eggs = st.eggs, playtime = st.playtime,
		rope = st.rope, ropeOwned = st.ropeOwned, baits = baits, baitSel = st.baitSel }
	local ok, err = pcall(function() store:SetAsync("Player_" .. player.UserId, data) end)
	if not ok then warn("Сохранение не удалось:", err) end
end

local function onCharacter(player, char)
	local st = state[player]
	if st and st.carrying then endCarry(player, "lost") end
	if st then st.tugging = nil end
	local root = char:WaitForChild("HumanoidRootPart", 5)
	local hum = char:WaitForChild("Humanoid", 5)
	if not root or not hum then return end
	hum.UseJumpPower = false
	-- радужный след во время бега с питомцем
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 1, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -1, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "RunTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.5
	trail.LightEmission = 0.8
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 80)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 255, 160)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 120, 255)),
	})
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Enabled = false
	trail.Parent = root
	task.wait(0.1)
	if st and st.plot then char:PivotTo(plotSpawnCFrame(st.plot)) end
	applySpeed(player)
	hum.Died:Connect(function()
		if state[player] and state[player].carrying then loseCarry(player, "Питомец потерялся…", "lost") end
	end)
	local backpack = player:FindFirstChild("Backpack")
	if backpack then G.makeTools(player, backpack, char) end
end

local function onPlayerAdded(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local money = Instance.new("NumberValue")
	money.Name = "Деньги"
	money.Parent = stats
	local strength = Instance.new("NumberValue")
	strength.Name = "Сила"           -- сила броска троса (растёт на чучеле)
	strength.Value = 15
	strength.Parent = stats
	local damage = Instance.new("NumberValue")
	damage.Name = "Урон"             -- урон оружия
	damage.Value = 1
	damage.Parent = stats

	-- новичку дают деревянный меч, верёвочку и 5 хлебушков
	local st = { pets = {}, best = 0, lastHit = 0, carrying = nil, plot = nil, slots = FREE_SLOTS,
		picks = { [1] = true }, equipped = 1, found = {}, eggs = 0, playtime = 0,
		rope = 1, ropeOwned = 1, baits = { BAIT_PACK }, baitSel = 1 }
	local data = loadData(player)
	if type(data) == "table" then
		money.Value = tonumber(data.money) or 0
		strength.Value = math.max(15, tonumber(data.strength) or 15)
		st.best = tonumber(data.best) or 0
		st.eggs = tonumber(data.eggs) or 0
		st.playtime = tonumber(data.playtime) or 0
		st.slots = math.clamp(tonumber(data.slots) or FREE_SLOTS, FREE_SLOTS, MAX_SLOTS)
		if type(data.pets) == "table" then
			for _, entry in ipairs(data.pets) do
				if type(entry) == "table" and petDef(entry) and #st.pets < st.slots then table.insert(st.pets, { e = entry.e, p = entry.p }) end
			end
		end
		if type(data.picks) == "table" then
			for _, i in ipairs(data.picks) do
				if WEAPONS[tonumber(i) or 0] then st.picks[tonumber(i)] = true end
			end
		end
		if st.picks[tonumber(data.equipped) or 0] then st.equipped = tonumber(data.equipped) end
		if type(data.found) == "table" then
			for _, key in ipairs(data.found) do st.found[tostring(key)] = true end
		end
		st.ropeOwned = math.clamp(tonumber(data.ropeOwned) or 1, 1, #ROPES)
		st.rope = math.clamp(tonumber(data.rope) or st.ropeOwned, 1, st.ropeOwned)
		if type(data.baits) == "table" then
			for i = 1, #BAITS do st.baits[i] = math.max(0, math.floor(tonumber(data.baits[i]) or 0)) end
		end
		st.baitSel = math.clamp(tonumber(data.baitSel) or 1, 1, #BAITS)
	end
	for _, plot in ipairs(plots) do
		if not plot.owner then
			plot.owner = player
			st.plot = plot
			plot.signLabel.Text = "База: " .. player.DisplayName
			player:SetAttribute("Plot", plot.index)
			break
		end
	end
	state[player] = st
	stats.Parent = player
	G.syncWeapon(player)
	G.syncRope(player)
	G.syncBaits(player)
	setFound(player)
	refreshPlot(player)

	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end

	task.delay(3, function()
		if st.plot then
			notify(player, "Купи приманку, спустись в низину по стрелке ▼, оглуши питомца мечом и поймай тросом!", Color3.fromRGB(255, 230, 120))
		else
			notify(player, "Все базы заняты — питомцев некуда ставить :(", Color3.fromRGB(255, 90, 90))
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, player) end

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	local st = state[player]
	if st then
		if st.carrying and st.carrying.model then st.carrying.model:Destroy() end
		if st.bait then st.bait.ends = 0 end
		if st.plot then
			for _, model in ipairs(st.plot.petModels) do model:Destroy() end
			st.plot.petModels = {}
			st.plot.owner = nil
			st.plot.signLabel.Text = "Свободная база"
			refreshHouse(st.plot, nil)
		end
	end
	state[player] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do saveData(player) end
end)

---------------------------------------------------------------------
-- КАЖДУЮ СЕКУНДУ: доход, гуляющие питомцы, защита от выхода за карту, сохранение
---------------------------------------------------------------------
local function outOfMap(pos)
	if pos.Y < -15 - DROP or pos.Y > 60 then return true end
	local inBase = math.abs(pos.X) < BASE_HALF_X + 1 and pos.Z > BASE_BACK_Z - 1 and pos.Z < GATE_Z + 4
	local inForest = math.abs(pos.X) < FOREST_HALF + 1 and pos.Z >= GATE_Z and pos.Z < FOREST_END + 1
	return not (inBase or inForest)
end

local function updateBoards()
	local lists = {}
	for i = 1, BOARD_COUNT do lists[i] = {} end
	local totalPets = 0
	for _, egg in ipairs(EGGS) do totalPets = totalPets + #egg.pets end
	for player, st in pairs(state) do
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			local found = 0
			for _ in pairs(st.found) do found = found + 1 end
			local pt = math.floor(st.playtime or 0)
			local ptText = (pt >= 3600) and string.format("%dч %02dм", math.floor(pt / 3600), math.floor(pt % 3600 / 60)) or string.format("%dм", math.floor(pt / 60))
			local name = player.DisplayName
			table.insert(lists[1], { name, stats["Деньги"].Value, "$" .. fmt(stats["Деньги"].Value) })
			table.insert(lists[2], { name, stats["Сила"].Value, fmt(stats["Сила"].Value) })
			table.insert(lists[3], { name, st.eggs or 0, fmt(st.eggs or 0) })
			table.insert(lists[4], { name, found, found .. " / " .. totalPets })
			table.insert(lists[5], { name, st.best, (st.best > 0) and ("1 к " .. fmt(st.best)) or "—" })
			table.insert(lists[6], { name, pt, ptText })
		end
	end
	for i = 1, BOARD_COUNT do
		table.sort(lists[i], function(x, y) return x[2] > y[2] end)
		for r = 1, 10 do
			local e = lists[i][r]
			boards[i].names[r].Text = e and (r .. ". " .. e[1]) or (r .. ". —")
			boards[i].values[r].Text = e and e[3] or ""
		end
	end
	local rich = lists[1]
	for place = 1, 3 do
		podium[place].Text = rich[place] and (rich[place][1] .. "\n" .. rich[place][3]) or (place .. " место")
	end
end

task.spawn(function()
	local saveTimer = 0
	local boardTimer = 0
	local ambientTimer = 0
	while true do
		task.wait(1)
		saveTimer = saveTimer + 1
		boardTimer = boardTimer + 1
		ambientTimer = ambientTimer + 1
		-- смена локации
		local left = (workspace:GetAttribute("BiomeEnds") or 0) - workspace:GetServerTimeNow()
		if left <= 0 then
			applyBiome(currentBiome % #BIOMES + 1)
			left = BIOME_TIME
			local b = BIOMES[currentBiome]
			-- старые дикие питомцы убегают, приходят питомцы новой локации
			for i = #wild, 1, -1 do
				if wild[i].state == "walk" or wild[i].state == "flee" then W.remove(wild[i]) end
			end
			for _, p in ipairs(Players:GetPlayers()) do
				notify(p, "Локация сменилась: " .. b.name .. "! Новые питомцы и яйцо: " .. EGGS[b.egg].name, Color3.fromRGB(120, 220, 255))
			end
		end
		local b = BIOMES[currentBiome]
		zoneLabel.Text = "ЛОКАЦИЯ: " .. b.name
		signSub.Text = EGGS[b.egg].name .. string.format("  •  смена через %d:%02d", math.floor(left / 60), math.floor(left % 60))
		if boardTimer >= 10 then
			boardTimer = 0
			updateBoards()
		end
		-- пара питомцев всегда гуляет по низине и без приманки
		if ambientTimer >= 6 then
			ambientTimer = 0
			local n = 0
			for _, w in ipairs(wild) do
				if w.ambient then n = n + 1 end
			end
			if n < 4 then
				local eggDef = EGGS[b.egg]
				local w = W.spawn(eggDef, rollPet(eggDef, 1), W.point(), "walk")
				if w then w.ambient = true end
			end
		end
		for player, st in pairs(state) do
			local stats = player:FindFirstChild("leaderstats")
			local root = getRoot(player)
			st.playtime = (st.playtime or 0) + 1
			if stats then
				stats["Деньги"].Value = stats["Деньги"].Value + totalIncome(st)
			end
			if root and st.plot and outOfMap(root.Position) then
				if st.carrying then loseCarry(player, "Ты вылетел за карту!", "lost") end
				player.Character:PivotTo(plotSpawnCFrame(st.plot))
			end
			if saveTimer >= 60 then saveData(player) end
		end
		if saveTimer >= 60 then saveTimer = 0 end
	end
end)

---------------------------------------------------------------------
-- ГЛАВНЫЙ ЦИКЛ: дикие питомцы, доставка, таймер, погоня
---------------------------------------------------------------------
local attrTimer = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	attrTimer = attrTimer + dt
	local send = attrTimer >= 0.1
	if send then attrTimer = 0 end
	W.update(dt, now, send)

	local target, targetRoot, targetSpeed, targetDist = nil, nil, 0, math.huge
	for player, st in pairs(state) do
		local carry = st.carrying
		if carry and carry.phase == "run" then
			local root = getRoot(player)
			if not root then
				loseCarry(player, nil, "lost")
			elseif inPlot(st.plot, root.Position) then
				deliver(player)
			elseif now > carry.deadline then
				loseCarry(player, "Время вышло! Питомец убежал.", "timeout")
			elseif root.Position.Z > GATE_Z and now > carry.chaseFrom then
				local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
				local d = (flat - guardian.pos).Magnitude
				if d < targetDist then
					-- Страж чуть медленнее игрока: догоняет, только если зазеваешься
					target, targetRoot, targetSpeed, targetDist = player, root, math.min(22, 16 + carry.egg.guardianSpeed * 0.2), d
				end
			end
		end
	end

	local goal, speed
	if target then
		goal = Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z)
		speed = targetSpeed
	else
		goal = Vector3.new(GUARD_HOME.X, 0, GUARD_HOME.Z)
		speed = 12
	end
	if guardian.stunUntil and now < guardian.stunUntil then speed = 0 end
	guardRoot:SetAttribute("Chasing", target ~= nil)
	local delta = goal - guardian.pos
	local dist = delta.Magnitude
	if dist > 0.3 and speed > 0 then
		local dir = delta.Unit
		local p = guardian.pos + dir * math.min(dist, speed * dt)
		guardian.pos = Vector3.new(math.clamp(p.X, -FOREST_HALF + 5, FOREST_HALF - 5), 0, math.clamp(p.Z, GATE_Z + 6, FOREST_END - 8))
		guardian.facing = dir
		guardRoot:SetAttribute("Moving", true)
	else
		if not target then guardian.facing = Vector3.new(0, 0, -1) end
		guardRoot:SetAttribute("Moving", false)
	end
	local at = guardian.pos + Vector3.new(0, 0.4 + floorY(guardian.pos.Z), 0)
	guardRoot.CFrame = CFrame.lookAt(at, at + guardian.facing)

	if target and targetDist < CATCH_RADIUS and speed > 0 then
		loseCarry(target, "Страж отобрал питомца! Бей его оружием, чтобы оглушить.", "caught")
		targetRoot.AssemblyLinearVelocity = guardian.facing * 70 + Vector3.new(0, 45, 0)
	end
end)

print("Яйцелом v16 запущен: яиц " .. #eggs .. ", баз " .. #plots .. ", магазины: оружие, тросы, приманки")
