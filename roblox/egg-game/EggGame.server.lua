--[[
	«ЯЙЦЕЛОМ» — версия 7 (сервер)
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
local GATE_Z = 46               -- линия безопасной зоны (ворота леса)
local FOREST_HALF = 24          -- половина ширины лесного коридора
local FOREST_END = 310          -- конец леса
local CLEARING_Z = FOREST_END - 66  -- начало розовой поляны с яйцами
local LANE_HALF = 40            -- центральная площадь между базами
local CARRY_TIME = 50
local REVEAL_TIME = 5.8
local WAKE_DELAY = 0.8          -- Страж «просыпается» перед погоней
local HIT_RANGE = 13
local HIT_COOLDOWN = 0.3
local BASE_WALKSPEED = 16
local SPEED_PER_POINT = 0.03
local SPEED_CAP = 1500
local GUARD_HOME = Vector3.new(0, 0.4, 296)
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
}
local GOLDEN_EGG = 6

-- Локации меняются по кругу каждые BIOME_TIME секунд: вид коридора, частицы, яйцо и его питомцы
local BIOME_TIME = 300
local BIOMES = {
	{ name = "Лето", egg = 1, icon = "☀️",
		floor = { C(110, 220, 70), C(95, 205, 58) }, clear = { C(255, 150, 215), C(245, 130, 200) }, dirt = { C(150, 100, 60), C(125, 82, 50) },
		top = { C(110, 220, 70), C(95, 205, 58) }, topMat = Enum.Material.Grass, path = { C(235, 205, 150), C(225, 195, 140) },
		leaves = { C(255, 150, 200), C(110, 200, 90), C(255, 200, 230), C(90, 180, 80) }, leafMat = Enum.Material.Grass, trunk = C(110, 75, 45),
		water = C(120, 200, 255), waterMat = Enum.Material.Neon, crystals = { C(120, 230, 255), C(255, 130, 220), C(180, 140, 255) },
		flowers = { C(255, 90, 120), C(255, 220, 60), C(160, 120, 255), C(255, 255, 255) }, tuft = C(80, 170, 60), bloom = C(255, 170, 210),
		particle = "leaves" },
	{ name = "Зима", egg = 2, icon = "❄️",
		floor = { C(242, 247, 255), C(226, 236, 250) }, clear = { C(205, 232, 255), C(188, 220, 250) }, dirt = { C(130, 100, 80), C(110, 85, 70) },
		top = { C(250, 252, 255), C(235, 242, 252) }, topMat = Enum.Material.Snow, path = { C(205, 220, 238), C(195, 210, 230) },
		leaves = { C(40, 115, 75), C(55, 135, 88), C(245, 250, 255), C(35, 100, 65) }, leafMat = Enum.Material.Grass, trunk = C(90, 65, 50),
		water = C(175, 228, 255), waterMat = Enum.Material.Ice, crystals = { C(210, 245, 255), C(150, 210, 255) },
		flowers = { C(255, 255, 255), C(185, 225, 255) }, tuft = C(235, 242, 252), bloom = C(235, 245, 255),
		particle = "snow" },
	{ name = "Джунгли", egg = 3, icon = "🌴",
		floor = { C(70, 190, 60), C(58, 168, 50) }, clear = { C(150, 220, 95), C(132, 205, 82) }, dirt = { C(115, 80, 45), C(95, 65, 38) },
		top = { C(55, 175, 45), C(45, 155, 40) }, topMat = Enum.Material.Grass, path = { C(155, 118, 72), C(140, 105, 65) },
		leaves = { C(30, 140, 50), C(70, 190, 45), C(20, 115, 40), C(120, 210, 60) }, leafMat = Enum.Material.Grass, trunk = C(90, 60, 35),
		water = C(40, 205, 175), waterMat = Enum.Material.Neon, crystals = { C(255, 200, 40), C(255, 120, 40) },
		flowers = { C(255, 60, 90), C(255, 160, 0), C(200, 60, 255) }, tuft = C(40, 150, 40), bloom = C(255, 120, 60),
		particle = "leaves" },
	{ name = "Лава", egg = 4, icon = "🌋",
		floor = { C(72, 58, 58), C(58, 46, 46) }, clear = { C(115, 45, 32), C(95, 35, 26) }, dirt = { C(48, 38, 38), C(38, 30, 30) },
		top = { C(255, 95, 20), C(255, 130, 30) }, topMat = Enum.Material.Neon, path = { C(105, 85, 75), C(95, 75, 68) },
		leaves = { C(60, 45, 45), C(255, 120, 30), C(40, 30, 30), C(255, 70, 20) }, leafMat = Enum.Material.Slate, trunk = C(30, 25, 25),
		water = C(255, 110, 20), waterMat = Enum.Material.Neon, crystals = { C(255, 60, 30), C(255, 160, 40) },
		flowers = { C(255, 80, 20), C(255, 200, 40) }, tuft = C(85, 62, 55), bloom = C(255, 100, 30),
		particle = "embers" },
	{ name = "Космос", egg = 5, icon = "🌌",
		floor = { C(48, 38, 92), C(36, 29, 74) }, clear = { C(95, 55, 168), C(78, 44, 145) }, dirt = { C(62, 52, 115), C(50, 42, 98) },
		top = { C(150, 100, 255), C(110, 200, 255) }, topMat = Enum.Material.Neon, path = { C(85, 85, 138), C(75, 75, 125) },
		leaves = { C(120, 230, 255), C(255, 120, 230), C(180, 140, 255), C(255, 255, 255) }, leafMat = Enum.Material.Neon, trunk = C(70, 70, 110),
		water = C(200, 230, 255), waterMat = Enum.Material.Neon, crystals = { C(120, 240, 255), C(255, 140, 240) },
		flowers = { C(255, 255, 255), C(150, 230, 255) }, tuft = C(120, 100, 200), bloom = C(150, 120, 255),
		particle = "stars" },
}

-- Кирки продаются в магазине. Сила удара = сила надетой кирки (больше нигде не растёт).
local PICKAXES = {
	{ name = "Деревянная кирка", power = 1, price = 0, color = C(160, 110, 70), mat = Enum.Material.Wood },
	{ name = "Каменная кирка", power = 3, price = 100, color = C(150, 150, 160), mat = Enum.Material.Slate },
	{ name = "Медная кирка", power = 6, price = 400, color = C(215, 125, 70), mat = Enum.Material.Metal },
	{ name = "Железная кирка", power = 12, price = 1200, color = C(215, 220, 230), mat = Enum.Material.Metal },
	{ name = "Золотая кирка", power = 25, price = 4000, color = C(255, 200, 40), mat = Enum.Material.Foil },
	{ name = "Изумрудная кирка", power = 50, price = 12000, color = C(60, 220, 120), mat = Enum.Material.Glass, gem = true },
	{ name = "Алмазная кирка", power = 100, price = 40000, color = C(110, 230, 255), mat = Enum.Material.Glass, gem = true },
	{ name = "Аметистовая кирка", power = 250, price = 150000, color = C(180, 90, 255), mat = Enum.Material.Glass, gem = true },
	{ name = "Рубиновая кирка", power = 600, price = 600000, color = C(255, 60, 110), mat = Enum.Material.Neon, gem = true },
	{ name = "Лавовая кирка", power = 1500, price = 3000000, color = C(255, 110, 20), mat = Enum.Material.Neon, gem = true, fire = true },
	{ name = "Космическая кирка", power = 4000, price = 15000000, color = C(150, 110, 255), mat = Enum.Material.Neon, gem = true, stars = true },
	{ name = "Радужная кирка", power = 10000, price = 80000000, color = C(255, 120, 220), mat = Enum.Material.Neon, gem = true, rainbow = true },
}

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
for _, name in ipairs({ "Hit", "BuyPick", "EquipPick", "Drop", "Reveal", "Carry", "Notify", "EggHit", "EggBreak", "Gain", "Upgraded", "Built" }) do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remoteFolder
	remotes[name] = r
end
-- каталог (яйца, питомцы, кирки, локации) для меню клиента: JSON в StringValue
do
	local function col(c) return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) } end
	local cat = { eggs = {}, picks = {}, biomes = {}, rarities = {}, biomeTime = BIOME_TIME }
	for _, egg in ipairs(EGGS) do
		local pets = {}
		for _, pet in ipairs(egg.pets) do
			table.insert(pets, { name = pet.name, rarity = pet.rarity, income = pet.income, chance = pet.displayChance,
				body = col(pet.body), accent = col(pet.accent), style = pet.style, pattern = pet.pattern, glow = pet.glow == true })
		end
		table.insert(cat.eggs, { name = egg.name, hp = egg.hp, guardianSpeed = egg.guardianSpeed, color = col(egg.color), pets = pets })
	end
	for _, pick in ipairs(PICKAXES) do
		table.insert(cat.picks, { name = pick.name, power = pick.power, price = pick.price, color = col(pick.color), neon = pick.mat == Enum.Material.Neon,
			mat = pick.mat.Name, gem = pick.gem == true, fire = pick.fire == true, stars = pick.stars == true, rainbow = pick.rainbow == true })
	end
	for _, b in ipairs(BIOMES) do
		table.insert(cat.biomes, { name = b.name, icon = b.icon, egg = b.egg, color = col(b.floor[1]), top = col(b.top[1]) })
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
Lighting.ClockTime = 14.5
Lighting.Brightness = 2.6
Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.25
Lighting.EnvironmentDiffuseScale = 1
Lighting.EnvironmentSpecularScale = 1
for _, obj in ipairs(Lighting:GetChildren()) do
	if obj:IsA("PostEffect") or obj:IsA("Atmosphere") then obj:Destroy() end
end
local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.6
bloom.Size = 24
bloom.Threshold = 0.95
bloom.Parent = Lighting
local cc = Instance.new("ColorCorrectionEffect")
cc.Saturation = 0.25
cc.Contrast = 0.08
cc.Brightness = 0.03
cc.Parent = Lighting
local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.22
atmosphere.Haze = 0.6
atmosphere.Color = Color3.fromRGB(200, 225, 255)
atmosphere.Decay = Color3.fromRGB(150, 190, 255)
atmosphere.Parent = Lighting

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

-- Земля вокруг (для вида снаружи)
newPart({ Name = "OuterGround", Size = Vector3.new(500, 2, 500), Position = Vector3.new(0, -1.05, 90), Color = Color3.fromRGB(95, 175, 70), Material = Enum.Material.Grass })

-- Клетчатый пол
local function checker(x0, z0, nx, nz, tile, c1, c2, name)
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			studs({ Name = name, Size = Vector3.new(tile, 0.4, tile),
				Position = Vector3.new(x0 + tile * (i + 0.5), 0.2, z0 + tile * (j + 0.5)),
				Color = ((i + j) % 2 == 0) and c1 or c2 })
		end
	end
end

-- СПАВН: светлый клетчатый пол со студами по всей базе (как на скриншоте)
local PLAZA_A = Color3.fromRGB(246, 248, 252)
local PLAZA_B = Color3.fromRGB(222, 227, 236)
local plazaRows = math.floor((GATE_Z - BASE_BACK_Z) / 8)
checker(-BASE_HALF_X - 2, BASE_BACK_Z, (BASE_HALF_X * 2 + 4) / 8, plazaRows, 8, PLAZA_A, PLAZA_B, "PlazaTile")
local plazaEnd = BASE_BACK_Z + plazaRows * 8
if GATE_Z - plazaEnd > 0.1 then
	studs({ Name = "PlazaApron", Size = Vector3.new(BASE_HALF_X * 2 + 4, 0.4, GATE_Z - plazaEnd), Position = Vector3.new(0, 0.2, (GATE_Z + plazaEnd) / 2), Color = PLAZA_B })
end

-- Стены базы: ступенчатые земляные обрывы с травой, которая свисает с краёв (как на скриншоте)
local CLIFF_DIRT = { Color3.fromRGB(176, 108, 58), Color3.fromRGB(160, 96, 50), Color3.fromRGB(145, 86, 45) }
local CLIFF_GRASS = Color3.fromRGB(80, 210, 40)
local CLIFF_GRASS_D = Color3.fromRGB(60, 185, 30)
-- facePos: середина нижнего края внутренней стороны стены; n — направление внутрь базы; len — длина
local function cliffWall(facePos, n, len)
	local u = Vector3.new(-n.Z, 0, n.X)          -- вдоль стены
	local function sz(along, h, depth)
		if math.abs(u.X) > 0.5 then return Vector3.new(along, h, depth) end
		return Vector3.new(depth, h, along)
	end
	for tier = 1, 3 do
		local h = 9 + (tier - 1) * 6
		local back = (tier - 1) * 4
		local center = facePos - n * (back + 2) + Vector3.new(0, h / 2, 0)
		newPart({ Name = "Cliff", Size = sz(len, h, 4), Position = center, Color = CLIFF_DIRT[tier], Material = Enum.Material.Sand })
		deco({ Name = "CliffTop", Size = sz(len + 0.2, 1.2, 4.3), Position = facePos - n * (back + 2) + Vector3.new(0, h + 0.6, 0), Color = CLIFF_GRASS, Material = Enum.Material.Grass })
		-- свисающая трава «зубчиками»
		local d = -len / 2 + 1
		while d < len / 2 - 1 do
			local w = rng:NextNumber(1.2, 2.6)
			local hang = rng:NextNumber(0.8, 3.2)
			deco({ Name = "CliffDrip", Size = sz(w, hang, 0.5), Position = facePos - n * (back - 0.2) + u * (d + w / 2) + Vector3.new(0, h - hang / 2 + 0.1, 0),
				Color = (rng:NextNumber() < 0.5) and CLIFF_GRASS or CLIFF_GRASS_D, Material = Enum.Material.Grass })
			d = d + w + rng:NextNumber(0.2, 1.2)
		end
	end
	barrier(sz(len, 200, 1), facePos + Vector3.new(0, 100, 0) - n * 0.5)
end
cliffWall(Vector3.new(0, 0.4, BASE_BACK_Z), Vector3.new(0, 0, 1), BASE_HALF_X * 2 + 24)
cliffWall(Vector3.new(-BASE_HALF_X, 0.4, (GATE_Z + BASE_BACK_Z) / 2), Vector3.new(1, 0, 0), GATE_Z - BASE_BACK_Z + 24)
cliffWall(Vector3.new(BASE_HALF_X, 0.4, (GATE_Z + BASE_BACK_Z) / 2), Vector3.new(-1, 0, 0), GATE_Z - BASE_BACK_Z + 24)
local frontLen = BASE_HALF_X - FOREST_HALF + 12
cliffWall(Vector3.new(-(FOREST_HALF + frontLen / 2), 0.4, GATE_Z), Vector3.new(0, 0, -1), frontLen)
cliffWall(Vector3.new(FOREST_HALF + frontLen / 2, 0.4, GATE_Z), Vector3.new(0, 0, -1), frontLen)

-- Деревья на верхних уступах (создают «лес вокруг»)
local CROWNS = { Color3.fromRGB(255, 150, 200), Color3.fromRGB(110, 200, 90), Color3.fromRGB(255, 200, 230), Color3.fromRGB(90, 180, 80), Color3.fromRGB(255, 180, 90) }
local biomeParts = {}
local function reg(role, part, k)
	table.insert(biomeParts, { role = role, part = part, k = k or rng:NextInteger(1, 12) })
	return part
end
local function tree(pos, scale, themed)
	scale = scale or 1
	local trunk = deco({ Name = "Trunk", Size = Vector3.new(1.6, 6, 1.6) * scale, Position = pos + Vector3.new(0, 3 * scale, 0), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood })
	if themed then reg("trunk", trunk) end
	local c = CROWNS[rng:NextInteger(1, #CROWNS)]
	local dark = c:Lerp(Color3.new(0, 0, 0), 0.12)
	local parts = {
		deco({ Name = "Leaves", Size = Vector3.new(6, 4, 6) * scale, Position = pos + Vector3.new(0, 7.5 * scale, 0), Color = c, Material = Enum.Material.Grass }),
		deco({ Name = "Leaves", Size = Vector3.new(4, 2.5, 4) * scale, Position = pos + Vector3.new(0, 10.5 * scale, 0), Color = c, Material = Enum.Material.Grass }),
	}
	for _, o in ipairs({ Vector3.new(3, 6.6, 1), Vector3.new(-3, 7.6, -1), Vector3.new(1, 8.4, 3), Vector3.new(-1, 6.4, -3) }) do
		if rng:NextNumber() < 0.75 then
			table.insert(parts, deco({ Name = "Leaves", Size = Vector3.new(2, 2, 2) * scale, Position = pos + o * scale, Color = dark, Material = Enum.Material.Grass }))
		end
	end
	if themed then
		local k = rng:NextInteger(1, 12)
		for _, p in ipairs(parts) do table.insert(biomeParts, { role = "leaf", part = p, k = k }) end
	end
end
for x = -BASE_HALF_X - 10, BASE_HALF_X + 10, 13 do
	tree(Vector3.new(x + rng:NextNumber(-2, 2), 21.4, BASE_BACK_Z - 10), rng:NextNumber(1.1, 1.5))
end
for z = BASE_BACK_Z, GATE_Z, 13 do
	tree(Vector3.new(-BASE_HALF_X - 10, 21.4, z), rng:NextNumber(1.1, 1.5))
	tree(Vector3.new(BASE_HALF_X + 10, 21.4, z), rng:NextNumber(1.1, 1.5))
end

-- Таблицы лидеров на задней стене
local boards = {}
for i, title in ipairs({ "Самые богатые", "Самые редкие питомцы" }) do
	local bx = (i == 1) and -16 or 16
	local board = newPart({ Name = "Leaderboard", Size = Vector3.new(20, 10, 0.6), Position = Vector3.new(bx, 6.4, BASE_BACK_Z + 0.4), Color = Color3.fromRGB(150, 100, 55), Material = Enum.Material.WoodPlanks })
	deco({ Name = "LeaderboardFrame", Size = Vector3.new(21, 11, 0.4), Position = board.Position - Vector3.new(0, 0, 0.2), Color = Color3.fromRGB(90, 60, 35), Material = Enum.Material.Wood })
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 30
	g.LightInfluence = 0
	g.Parent = board
	local head = Instance.new("TextLabel")
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0.17, 0)
	head.Text = title
	head.TextColor3 = Color3.fromRGB(255, 230, 120)
	head.Font = FONT
	head.TextScaled = true
	local hs = Instance.new("UIStroke")
	hs.Thickness = 3
	hs.Parent = head
	head.Parent = g
	local rows = {}
	for r = 1, 8 do
		local row = Instance.new("TextLabel")
		row.BackgroundTransparency = 1
		row.Position = UDim2.new(0.05, 0, 0.18 + (r - 1) * 0.1, 0)
		row.Size = UDim2.new(0.9, 0, 0.09, 0)
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Text = r .. ". —"
		row.TextColor3 = Color3.new(1, 1, 1)
		row.Font = FONT
		row.TextScaled = true
		local rs = Instance.new("UIStroke")
		rs.Thickness = 2
		rs.Parent = row
		row.Parent = g
		rows[r] = row
	end
	boards[i] = rows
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

-- Беговые дорожки: настоящие тренажёры, 4 штуки в ряд (лента едет назад, бежать надо вперёд к пульту)
local belts = {}          -- [belt] = { rate, owner }
local function addStripes(belt, count, color, speed, neon, parent)
	for k = 0, count - 1 do
		local s = deco({ Name = "Stripe", Size = Vector3.new(belt.Size.X - 0.1, belt.Size.Y + 0.02, 0.3),
			CFrame = belt.CFrame * CFrame.new(0, 0, -belt.Size.Z / 2 + (k + 0.5) * belt.Size.Z / count),
			Color = color, Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic, Parent = parent })
		s:SetAttribute("BeltCF", belt.CFrame)
		s:SetAttribute("BeltLen", belt.Size.Z)
		s:SetAttribute("Off", -belt.Size.Z / 2 + (k + 0.5) * belt.Size.Z / count)
		s:SetAttribute("Speed", speed)
		CollectionService:AddTag(s, "TreadStripe")
	end
end

-- 3D-модель кирки: ручка с обмоткой и навершием, металлическое кольцо, изогнутая головка
-- с острыми концами, у дорогих — драгоценный камень и частицы. Ручка вдоль Z, головка на -Z.
local RAINBOW = { C(255, 70, 70), C(255, 160, 40), C(255, 230, 60), C(80, 230, 100), C(60, 170, 255), C(150, 90, 255) }
local PICK_LAYOUT = {
	{ "Handle", Vector3.new(0.38, 0.38, 4), CFrame.new(), "handle" },
	{ "Grip", Vector3.new(0.46, 0.46, 0.2), CFrame.new(0, 0, 0.65), "grip" },
	{ "Grip", Vector3.new(0.46, 0.46, 0.2), CFrame.new(0, 0, 1.0), "grip" },
	{ "Grip", Vector3.new(0.46, 0.46, 0.2), CFrame.new(0, 0, 1.35), "grip" },
	{ "Pommel", Vector3.new(0.52, 0.52, 0.52), CFrame.new(0, 0, 2.05), "metal", Enum.PartType.Ball },
	{ "Collar", Vector3.new(0.58, 0.58, 0.36), CFrame.new(0, 0, -1.5), "metal" },
	{ "Collar", Vector3.new(0.5, 0.5, 0.14), CFrame.new(0, 0, -1.22), "metal" },
	{ "PickHead", Vector3.new(0.62, 0.8, 0.8), CFrame.new(0, 0, -1.95), "head" },
	{ "PickArm", Vector3.new(0.5, 1.5, 0.58), CFrame.new(0, 1.07, -1.76) * CFrame.Angles(math.rad(15), 0, 0), "head" },
	{ "PickArm", Vector3.new(0.5, 1.5, 0.58), CFrame.new(0, -1.07, -1.76) * CFrame.Angles(math.rad(-15), 0, 0), "head" },
	{ "PickEdge", Vector3.new(0.52, 1.3, 0.12), CFrame.new(0, 1.05, -2.06) * CFrame.Angles(math.rad(15), 0, 0), "tip" },
	{ "PickEdge", Vector3.new(0.52, 1.3, 0.12), CFrame.new(0, -1.05, -2.06) * CFrame.Angles(math.rad(-15), 0, 0), "tip" },
	{ "PickTip", Vector3.new(0.38, 0.8, 0.42), CFrame.new(0, 2.07, -1.33) * CFrame.Angles(math.rad(40), 0, 0), "tip" },
	{ "PickTip", Vector3.new(0.38, 0.8, 0.42), CFrame.new(0, -2.07, -1.33) * CFrame.Angles(math.rad(-40), 0, 0), "tip" },
	{ "Gem", Vector3.new(0.38, 0.38, 0.38), CFrame.new(0, 0, -2.36), "gem", Enum.PartType.Ball },
	{ "Gem", Vector3.new(0.12, 0.32, 0.32), CFrame.new(0.33, 0, -1.95) * CFrame.Angles(math.rad(45), 0, 0), "gem" },
	{ "Gem", Vector3.new(0.12, 0.32, 0.32), CFrame.new(-0.33, 0, -1.95) * CFrame.Angles(math.rad(45), 0, 0), "gem" },
}
local function pickLook(pick, role, k)
	if role == "handle" then
		if pick.gem then return C(55, 50, 70), Enum.Material.Metal end
		return C(135, 88, 52), Enum.Material.Wood
	elseif role == "grip" then
		return pick.gem and pick.color:Lerp(C(20, 15, 30), 0.6) or C(75, 42, 28), Enum.Material.Fabric
	elseif role == "metal" then
		if pick.gem then return C(255, 205, 70), Enum.Material.Foil end
		return C(160, 160, 170), Enum.Material.Metal
	elseif role == "gem" then
		return pick.color:Lerp(Color3.new(1, 1, 1), 0.45), Enum.Material.Neon
	end
	if pick.rainbow then return RAINBOW[(k - 1) % #RAINBOW + 1], Enum.Material.Neon end
	if role == "tip" then return pick.color:Lerp(Color3.new(1, 1, 1), 0.35), pick.mat end
	return pick.color, pick.mat
end
-- cf — где ручка; anchored = декор (магазин), иначе всё приваривается к ручке (инструмент)
local function buildPickaxe(pick, cf, scale, parent, anchored, handle)
	if handle then cf = handle.CFrame end
	local center
	for k, item in ipairs(PICK_LAYOUT) do
		local role = item[4]
		if role ~= "gem" or pick.gem then
			local p
			if role == "handle" and handle then
				p = handle
			else
				p = Instance.new("Part")
				if item[5] then p.Shape = item[5] end
				p.Name = item[1]
				p.Size = item[2] * scale
				p.CFrame = cf * CFrame.new(item[3].Position * scale) * item[3].Rotation
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
				p.Massless = true
				p.Anchored = anchored == true
				p.TopSurface = Enum.SurfaceType.Smooth
				p.BottomSurface = Enum.SurfaceType.Smooth
				p:SetAttribute("PickPart", true)
			end
			p.Color, p.Material = pickLook(pick, role, k)
			if role == "handle" then
				handle = p
				if not p.Parent then p.Parent = parent end
			else
				if not anchored then
					local w = Instance.new("WeldConstraint")
					w.Part0 = handle
					w.Part1 = p
					w.Parent = p
				end
				p.Parent = parent
			end
			if item[1] == "PickHead" then center = p end
		end
	end
	if center and (pick.fire or pick.stars or pick.rainbow or pick.mat == Enum.Material.Neon) then
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = pick.fire and "rbxasset://textures/particles/fire_main.dds" or "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = pick.rainbow and ColorSequence.new({ ColorSequenceKeypoint.new(0, RAINBOW[1]), ColorSequenceKeypoint.new(0.5, RAINBOW[4]), ColorSequenceKeypoint.new(1, RAINBOW[6]) })
			or ColorSequence.new(pick.color, Color3.new(1, 1, 1))
		pe.LightEmission = 1
		pe.Size = NumberSequence.new((pick.fire and 0.7 or 0.35) * scale, 0)
		pe.Rate = pick.fire and 30 or 14
		pe.Lifetime = NumberRange.new(0.4, 0.9)
		pe.Speed = NumberRange.new(1, 3)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Parent = center
		local pl = Instance.new("PointLight")
		pl.Color = pick.color
		pl.Range = 8
		pl.Brightness = 1.5
		pl.Parent = center
	end
	return handle
end

-- МАГАЗИН КИРОК (слева от входа в локацию): домик с прилавком и продавцом. E — открыть меню покупки.
-- Строится в «родной» точке (x=0, z=-44, лицом к +Z), а потом целиком переносится
-- налево от входа в локацию и разворачивается лицом к площади.
local shopPrompt
do
	local shopModel = Instance.new("Model")
	shopModel.Name = "PickaxeShop"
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
			Color = Color3.fromRGB(200, 60, 50), Material = Enum.Material.Slate })
	end
	wood({ Name = "ShopGable", Size = Vector3.new(14, 4, 0.6), Position = Vector3.new(0, 13.2, cz + 5.7), Color = PLANK })
	-- вывеска
	local sign = newPart({ Name = "ShopSign", Size = Vector3.new(13, 3, 0.5), Position = Vector3.new(0, 13.4, cz + 8.3), Color = Color3.fromRGB(200, 50, 50), Material = Enum.Material.SmoothPlastic })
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
	st.Text = "МАГАЗИН КИРОК"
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
			Color = (k % 2 == 0) and Color3.fromRGB(235, 60, 60) or Color3.fromRGB(255, 255, 255) })
		deco({ Name = "ShopAwningFlap", Size = Vector3.new(2.2, 0.9, 0.2), Position = Vector3.new(-6.6 + k * 2.2, 9.2, cz + 9.5),
			Color = (k % 2 == 0) and Color3.fromRGB(235, 60, 60) or Color3.fromRGB(255, 255, 255) })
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
	-- витрина с кирками на задней стене: настоящие модели кирок из магазина
	wood({ Name = "ShopRack", Size = Vector3.new(14.6, 6.4, 0.4), Position = Vector3.new(0, 7.8, cz - 4.8), Color = Color3.fromRGB(110, 70, 40) })
	deco({ Name = "ShopRackTrim", Size = Vector3.new(15, 0.4, 0.6), Position = Vector3.new(0, 11.1, cz - 4.7), Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Foil })
	deco({ Name = "ShopRackTrim", Size = Vector3.new(15, 0.4, 0.6), Position = Vector3.new(0, 4.5, cz - 4.7), Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Foil })
	for k, pi in ipairs({ 2, 5, 7, 10, 12 }) do
		local px = -5.6 + (k - 1) * 2.8
		local hang = CFrame.new(px, 7.5, cz - 4.2) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
		buildPickaxe(PICKAXES[pi], hang, 0.72, shopModel, true)
		deco({ Name = "RackPeg", Size = Vector3.new(0.3, 0.3, 0.5), Position = Vector3.new(px, 8.5, cz - 4.45), Color = Color3.fromRGB(60, 40, 25) })
		deco({ Name = "RackSpot", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), Position = Vector3.new(px, 10.6, cz - 4.45), Color = Color3.fromRGB(255, 240, 190), Material = Enum.Material.Neon })
	end
	-- две огромные скрещённые кирки над вывеской
	for _, sd in ipairs({ -1, 1 }) do
		local big = CFrame.new(sd * 1.2, 17.6, cz + 6.2) * CFrame.Angles(0, 0, math.rad(sd * 38)) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
		buildPickaxe(PICKAXES[sd < 0 and 5 or 7], big, 1.5, shopModel, true)
	end
	-- продавец Бо — шахтёр в каске с фонариком (клиент машет ему правой рукой)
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
	kp("Torso", Vector3.new(2, 1.9, 1), CFrame.new(0, 4.1, 0), Color3.fromRGB(205, 60, 50), Enum.Material.Fabric)
	for _, sy in ipairs({ 3.6, 4.3 }) do
		kp("ShirtCheck", Vector3.new(2.02, 0.14, 1.02), CFrame.new(0, sy, 0), Color3.fromRGB(150, 35, 30), Enum.Material.Fabric)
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
	kp("Sleeve", Vector3.new(0.96, 1.05, 0.96), CFrame.new(-1.48, 4.5, 0), Color3.fromRGB(205, 60, 50), Enum.Material.Fabric)
	kp("Forearm", Vector3.new(0.86, 0.75, 0.86), CFrame.new(-1.48, 3.6, 0), SKIN)
	kp("Glove", Vector3.new(0.92, 0.5, 0.92), CFrame.new(-1.48, 3.0, 0), Color3.fromRGB(230, 175, 60), Enum.Material.Leather)
	-- правая рука машет: все её детали помечены Wave, «RightArm» — невидимая ось плеча
	local arm = kp("RightArm", Vector3.new(1, 2, 1), CFrame.new(1.48, 4, 0), SKIN)
	arm.Transparency = 1
	for _, w in ipairs({
		kp("Sleeve", Vector3.new(0.96, 1.05, 0.96), CFrame.new(1.48, 4.5, 0), Color3.fromRGB(205, 60, 50), Enum.Material.Fabric),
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
	-- шахтёрская каска с фонарём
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
	-- кирка за спиной
	buildPickaxe(PICKAXES[4], kc * CFrame.new(-0.35, 4.3, 0.75) * CFrame.Angles(0, 0, math.rad(35)) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.pi / 2), 0.45, keeper, true)
	keeper.PrimaryPart = head
	keeper.Parent = shopModel
	billboard(head, "Продавец Бо", Color3.fromRGB(255, 235, 140), UDim2.new(0, 170, 0, 34), Vector3.new(0, 3.2, 0), 60)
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
	shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.Name = "ShopPrompt"
	shopPrompt.ActionText = "Открыть магазин"
	shopPrompt.ObjectText = "Магазин кирок"
	shopPrompt.KeyboardKeyCode = Enum.KeyCode.E
	shopPrompt.HoldDuration = 0
	shopPrompt.MaxActivationDistance = 12
	shopPrompt.RequiresLineOfSight = false
	shopPrompt.Parent = counter
	BUILD_PARENT = nil
	shopModel.WorldPivot = CFrame.new(0, 0, cz)
	shopModel.Parent = MAP
	shopModel:PivotTo(CFrame.new(-28, 0, 30) * CFrame.Angles(0, math.pi / 2, 0))
end

-- Шатёр гадалки справа у входа: открывает «Индекс питомцев»
do
	local tc = CFrame.new(31, 0.4, 34) * CFrame.Angles(0, -math.pi / 2, 0)   -- вход смотрит на площадь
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

-- Базы игроков: 3 слева, 3 справа. Ярко-зелёный пол со студами, забор, свои беговые дорожки
-- и домик для питомцев. Питомцы свободно бегают по базе (кругов-пьедесталов больше нет).
local PLOT_COLORS = {
	Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 165, 50), Color3.fromRGB(255, 220, 60),
	Color3.fromRGB(80, 210, 110), Color3.fromRGB(70, 160, 255), Color3.fromRGB(180, 110, 255),
}
local function lighten(c, k) return c:Lerp(Color3.new(1, 1, 1), k) end

-- уровни личных беговых дорожек: чем дороже, тем больше скорости в секунду
local MILL_TIERS = {
	{ name = "Деревянная дорожка", rate = 2, cost = 150, frame = C(165, 112, 62), mat = Enum.Material.WoodPlanks, belt = C(45, 45, 50), stripe = C(90, 90, 95), accent = C(235, 195, 120) },
	{ name = "Спортивная дорожка", rate = 5, cost = 2500, frame = C(60, 150, 255), mat = Enum.Material.SmoothPlastic, belt = C(30, 32, 40), stripe = C(120, 200, 255), glow = C(120, 200, 255), accent = C(255, 255, 255) },
	{ name = "Золотая дорожка", rate = 12, cost = 30000, frame = C(255, 200, 30), mat = Enum.Material.Foil, belt = C(25, 25, 28), stripe = C(255, 210, 60), glow = C(255, 140, 20), accent = C(255, 245, 190), gold = true },
	{ name = "Ледяная дорожка", rate = 20, cost = 150000, frame = C(170, 225, 255), mat = Enum.Material.Ice, belt = C(40, 60, 90), stripe = C(200, 245, 255), glow = C(150, 230, 255), accent = C(255, 255, 255), ice = true },
	{ name = "Лавовая дорожка", rate = 30, cost = 400000, frame = C(60, 35, 35), mat = Enum.Material.Basalt, belt = C(35, 15, 10), stripe = C(255, 110, 20), glow = C(255, 80, 20), accent = C(255, 150, 30), fire = true },
	{ name = "Неоновая дорожка", rate = 50, cost = 1500000, frame = C(30, 30, 40), mat = Enum.Material.SmoothPlastic, belt = C(15, 15, 20), stripe = C(60, 255, 240), glow = C(255, 60, 220), accent = C(60, 255, 240), neon = true },
	{ name = "Космическая дорожка", rate = 80, cost = 6000000, frame = C(45, 30, 95), mat = Enum.Material.SmoothPlastic, belt = C(15, 15, 40), stripe = C(120, 240, 255), glow = C(120, 230, 255), accent = C(200, 150, 255), stars = true },
	{ name = "Радужная дорожка", rate = 150, cost = 30000000, frame = C(245, 245, 250), mat = Enum.Material.SmoothPlastic, belt = C(30, 30, 40), stripe = C(255, 255, 255), glow = C(255, 120, 220), accent = C(255, 120, 220), rainbow = true },
}
local FREE_SLOTS, MAX_SLOTS = 8, 20
local function slotCost(slots) return math.floor(500 * 2.5 ^ (slots - FREE_SLOTS)) end
local MILL_LEN, MILL_W = 14, 7
local MILL_RAINBOW = { C(255, 70, 70), C(255, 160, 40), C(255, 230, 60), C(80, 230, 100), C(60, 170, 255), C(150, 90, 255) }

local function millFx(part, tex, c0, c1, size, rate, dir)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = tex
	pe.Color = ColorSequence.new(c0, c1)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(size, 0)
	pe.Rate = rate
	pe.Lifetime = NumberRange.new(0.6, 1.2)
	pe.Speed = NumberRange.new(1.5, 3.5)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.EmissionDirection = dir or Enum.NormalId.Top
	pe.Parent = part
	return pe
end

-- личная беговая дорожка: cf — центр на полу, бежать нужно в сторону -Z (к пульту)
local function buildMill(cf, tier, ownerId)
	local t = MILL_TIERS[tier]
	local model = Instance.new("Model")
	model.Name = "Treadmill" .. tier
	local function p(props)
		props.Parent = model
		props.CFrame = cf * props.CFrame
		return newPart(props)
	end
	local function d(props)
		props.Parent = model
		props.CFrame = cf * props.CFrame
		return deco(props)
	end
	local frame, mat = t.frame, t.mat
	local light = frame:Lerp(Color3.new(1, 1, 1), 0.35)
	local dark = C(38, 38, 46)
	local half = MILL_LEN / 2
	-- основание, полотно и валы
	p({ Name = "MillDeck", Size = Vector3.new(7.2, 0.5, MILL_LEN + 0.6), CFrame = CFrame.new(0, 0.65, 0), Color = dark, Material = Enum.Material.Metal })
	local belt = p({ Name = "MillBelt", Size = Vector3.new(5, 0.5, MILL_LEN - 0.4), CFrame = CFrame.new(0, 0.95, 0), Color = t.belt, Material = Enum.Material.Fabric })
	belt.AssemblyLinearVelocity = cf:VectorToWorldSpace(Vector3.new(0, 0, 8 + tier * 3))
	for _, rz in ipairs({ -half - 0.1, half + 0.1 }) do
		d({ Name = "MillRoller", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5.1, 0.9, 0.9), CFrame = CFrame.new(0, 0.92, rz), Color = C(150, 150, 160), Material = Enum.Material.Metal })
	end
	-- боковины с крышкой и цветной полосой
	for _, side in ipairs({ -1, 1 }) do
		p({ Name = "MillRail", Size = Vector3.new(1.1, 1.1, MILL_LEN), CFrame = CFrame.new(side * 3.05, 1.2, 0), Color = frame, Material = mat })
		d({ Name = "MillRailTop", Size = Vector3.new(1.2, 0.18, MILL_LEN + 0.05), CFrame = CFrame.new(side * 3.05, 1.83, 0), Color = light, Material = mat })
		d({ Name = "MillRailStripe", Size = Vector3.new(0.08, 0.28, MILL_LEN - 1.2), CFrame = CFrame.new(side * 3.62, 1.2, 0), Color = t.accent,
			Material = t.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic })
		for _, fz in ipairs({ -half + 0.8, half - 0.8 }) do
			d({ Name = "MillFoot", Size = Vector3.new(1.3, 0.35, 1.3), CFrame = CFrame.new(side * 3.05, 0.55, fz), Color = C(25, 25, 30), Material = Enum.Material.Rubber })
		end
		-- стойки наклонены к бегуну, поручни с мягкой обмоткой
		p({ Name = "MillPost", Size = Vector3.new(0.5, 4.7, 0.5), CFrame = CFrame.new(side * 3.05, 4.05, -6.3) * CFrame.Angles(math.rad(12), 0, 0), Color = frame, Material = mat })
		d({ Name = "MillHandle", Size = Vector3.new(0.4, 0.4, 4.2), CFrame = CFrame.new(side * 3.05, 6.1, -4.05), Color = C(150, 150, 160), Material = Enum.Material.Metal })
		d({ Name = "MillGrip", Size = Vector3.new(0.5, 0.5, 2.2), CFrame = CFrame.new(side * 3.05, 6.1, -3.6), Color = C(30, 30, 35), Material = Enum.Material.Fabric })
		d({ Name = "MillHandleEnd", Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6), CFrame = CFrame.new(side * 3.05, 6.1, -1.95), Color = t.gold and C(255, 215, 60) or t.accent,
			Material = t.gold and Enum.Material.Foil or (t.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic) })
	end
	d({ Name = "MillCrossBar", Size = Vector3.new(6.6, 0.35, 0.35), CFrame = CFrame.new(0, 6.15, -6.1), Color = C(150, 150, 160), Material = Enum.Material.Metal })
	-- кожух мотора спереди и ступенька сзади
	p({ Name = "MillHood", Size = Vector3.new(7.4, 1.7, 2.2), CFrame = CFrame.new(0, 1.3, -half - 1.1), Color = frame, Material = mat })
	d({ Name = "MillHoodTop", Size = Vector3.new(7.5, 0.3, 2.3), CFrame = CFrame.new(0, 2.25, -half - 1.1), Color = light, Material = mat })
	for k = -2, 2 do
		d({ Name = "MillVent", Size = Vector3.new(0.18, 0.06, 1.4), CFrame = CFrame.new(k * 0.9, 2.42, -half - 1.1), Color = dark })
	end
	d({ Name = "MillLogo", Size = Vector3.new(2.4, 0.7, 0.08), CFrame = CFrame.new(0, 1.35, -half + 0.02), Color = t.accent, Material = t.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	p({ Name = "MillStep", Size = Vector3.new(7.2, 0.3, 1.2), CFrame = CFrame.new(0, 0.55, half + 0.9), Color = dark, Material = Enum.Material.DiamondPlate })
	-- пульт с экраном, кнопками и подстаканником (смотрит на бегуна)
	local tilt = CFrame.new(0, 6.7, -6.15) * CFrame.Angles(math.rad(-28), 0, 0)
	local console = p({ Name = "MillConsole", Size = Vector3.new(6.8, 2.1, 0.8), CFrame = tilt, Color = frame, Material = mat })
	d({ Name = "MillConsoleRim", Size = Vector3.new(7, 2.3, 0.6), CFrame = tilt * CFrame.new(0, 0, -0.15), Color = dark })
	local screen = d({ Name = "MillScreen", Size = Vector3.new(4.4, 1.3, 0.1), CFrame = tilt * CFrame.new(0, 0.25, 0.42), Color = C(12, 16, 30), Material = Enum.Material.Glass })
	for k, bc in ipairs({ C(255, 80, 80), C(255, 210, 60), C(90, 230, 110) }) do
		d({ Name = "MillButton", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 0.42, 0.42), CFrame = tilt * CFrame.new(-0.7 + (k - 1) * 0.7, -0.68, 0.42) * CFrame.Angles(0, math.pi / 2, 0),
			Color = bc, Material = Enum.Material.Neon })
	end
	d({ Name = "MillDial", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 0.75, 0.75), CFrame = tilt * CFrame.new(2.75, 0, 0.45) * CFrame.Angles(0, math.pi / 2, 0), Color = C(220, 220, 230), Material = Enum.Material.Metal })
	d({ Name = "MillCup", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.8, 0.8), CFrame = CFrame.new(-2.75, 6.1, -5.55) * CFrame.Angles(0, 0, math.pi / 2), Color = dark })
	d({ Name = "MillBottle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.1, 0.55, 0.55), CFrame = CFrame.new(-2.75, 6.6, -5.55) * CFrame.Angles(0, 0, math.pi / 2), Color = C(90, 200, 255), Material = Enum.Material.Glass, Transparency = 0.2 })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 60
	sg.LightInfluence = 0
	sg.Parent = screen
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.new(1, 0, 1, 0)
	tl.Text = "+" .. t.rate .. " СКОРОСТЬ/с"
	tl.TextColor3 = t.glow or C(120, 255, 140)
	tl.Font = FONT
	tl.TextScaled = true
	tl.Parent = sg
	if t.glow then
		d({ Name = "MillGlow", Size = Vector3.new(7.8, 0.15, MILL_LEN + 1.4), CFrame = CFrame.new(0, 0.45, 0), Color = t.glow, Material = Enum.Material.Neon })
	end
	addStripes(belt, 10, t.stripe, 8 + tier * 3, t.glow ~= nil, model)

	-- украшения по уровням
	if t.gold then
		for _, side in ipairs({ -1, 1 }) do
			d({ Name = "MillGoldTrim", Size = Vector3.new(1.25, 0.12, MILL_LEN + 0.1), CFrame = CFrame.new(side * 3.05, 0.68, 0), Color = C(255, 230, 120), Material = Enum.Material.Foil })
			d({ Name = "MillGoldGem", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), CFrame = CFrame.new(side * 3.05, 1.2, half + 0.1), Color = C(255, 60, 90), Material = Enum.Material.Neon })
		end
		millFx(d({ Name = "MillFx", Size = Vector3.new(7, 0.2, MILL_LEN), CFrame = CFrame.new(0, 2.2, 0), Transparency = 1 }), "rbxasset://textures/particles/sparkles_main.dds", C(255, 230, 120), C(255, 255, 255), 0.4, 8)
	end
	if t.ice then
		for _, corner in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
			for k = 1, 3 do
				d({ Name = "MillIce", Size = Vector3.new(0.45, 1.2 + k * 0.5, 0.45), CFrame = CFrame.new(corner[1] * 3.6, 1.6 + k * 0.2, corner[2] * (half - 0.4) + (k - 2) * 0.5)
					* CFrame.Angles(math.rad((k - 2) * 18), 0, math.rad(corner[1] * (10 + k * 8))), Color = C(190, 240, 255), Material = Enum.Material.Glass, Transparency = 0.15 })
			end
		end
		d({ Name = "MillFrost", Size = Vector3.new(7.6, 0.2, 2.4), CFrame = CFrame.new(0, 2.45, -half - 1.1), Color = C(250, 252, 255), Material = Enum.Material.Snow })
		millFx(d({ Name = "MillFx", Size = Vector3.new(7, 0.2, MILL_LEN), CFrame = CFrame.new(0, 7.5, 0), Transparency = 1 }), "rbxasset://textures/particles/sparkles_main.dds", C(220, 245, 255), C(255, 255, 255), 0.3, 12, Enum.NormalId.Bottom)
	end
	if t.fire then
		for _, side in ipairs({ -1, 1 }) do
			for k = 0, 4 do
				d({ Name = "MillLavaCrack", Size = Vector3.new(0.06, 0.12, 1.6), CFrame = CFrame.new(side * 3.62, 1.0 + (k % 2) * 0.3, -5 + k * 2.5) * CFrame.Angles(math.rad((k % 2 == 0) and 20 or -20), 0, 0),
					Color = C(255, 120, 20), Material = Enum.Material.Neon })
			end
			millFx(d({ Name = "MillFx", Size = Vector3.new(0.2, 0.2, MILL_LEN), CFrame = CFrame.new(side * 3.05, 2.0, 0), Transparency = 1 }), "rbxasset://textures/particles/fire_main.dds", C(255, 80, 20), C(255, 220, 80), 1.2, 35)
		end
	end
	if t.neon then
		for _, side in ipairs({ -1, 1 }) do
			d({ Name = "MillNeonTube", Size = Vector3.new(0.18, 0.18, MILL_LEN + 0.1), CFrame = CFrame.new(side * 3.05, 1.97, 0), Color = side < 0 and t.glow or t.stripe, Material = Enum.Material.Neon })
			d({ Name = "MillNeonTube", Size = Vector3.new(0.14, 4.6, 0.14), CFrame = CFrame.new(side * 3.05, 4.05, -6.3) * CFrame.Angles(math.rad(12), 0, 0) * CFrame.new(0, 0, 0.3), Color = t.stripe, Material = Enum.Material.Neon })
		end
		d({ Name = "MillNeonTube", Size = Vector3.new(7.2, 0.14, 0.14), CFrame = CFrame.new(0, 2.45, -half - 0.05), Color = t.glow, Material = Enum.Material.Neon })
	end
	if t.stars then
		local planet = d({ Name = "MillPlanet", Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8), CFrame = CFrame.new(0, 9.2, -6.4), Color = C(150, 110, 255), Material = Enum.Material.SmoothPlastic })
		d({ Name = "MillPlanetRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 3.4, 3.4), CFrame = CFrame.new(0, 9.2, -6.4) * CFrame.Angles(0, 0, math.rad(70)) * CFrame.Angles(math.rad(20), 0, 0),
			Color = C(120, 240, 255), Material = Enum.Material.Neon, Transparency = 0.25 })
		d({ Name = "MillPlanetStand", Size = Vector3.new(0.2, 1.4, 0.2), CFrame = CFrame.new(0, 7.9, -6.3), Color = C(150, 150, 160), Material = Enum.Material.Metal })
		for k = 1, 6 do
			local a = k * math.pi / 3
			d({ Name = "MillStar", Shape = Enum.PartType.Ball, Size = Vector3.new(0.35, 0.35, 0.35), CFrame = CFrame.new(math.cos(a) * 3.62, 1.2 + math.sin(a * 2) * 0.25, -5 + k * 1.6),
				Color = C(255, 255, 220), Material = Enum.Material.Neon })
		end
		local pl = Instance.new("PointLight")
		pl.Color = C(150, 110, 255)
		pl.Range = 12
		pl.Parent = planet
		millFx(d({ Name = "MillFx", Size = Vector3.new(7, 0.2, MILL_LEN), CFrame = CFrame.new(0, 2.2, 0), Transparency = 1 }), "rbxasset://textures/particles/sparkles_main.dds", t.glow, C(255, 255, 255), 0.5, 15)
	end
	if t.rainbow then
		-- полосы радуги на боковинах и радужная арка над входом
		for _, side in ipairs({ -1, 1 }) do
			for k, rc in ipairs(MILL_RAINBOW) do
				d({ Name = "MillRainbow", Size = Vector3.new(0.1, 0.16, MILL_LEN - 1.2), CFrame = CFrame.new(side * 3.62, 0.85 + k * 0.12, 0), Color = rc, Material = Enum.Material.Neon })
			end
		end
		for b, rc in ipairs(MILL_RAINBOW) do
			local r = 4.2 - b * 0.25
			for s = 0, 9 do
				local a = (s + 0.5) / 10 * math.pi
				d({ Name = "MillArch", Size = Vector3.new(r * math.pi / 10 + 0.08, 0.3, 0.4), CFrame = CFrame.new(math.cos(a) * r, 1.9 + math.sin(a) * r, half + 1.2) * CFrame.Angles(0, 0, a + math.pi / 2),
					Color = rc, Material = Enum.Material.Neon })
			end
		end
		local fx = d({ Name = "MillFx", Size = Vector3.new(7, 0.2, MILL_LEN), CFrame = CFrame.new(0, 2.2, 0), Transparency = 1 })
		local pe = millFx(fx, "rbxasset://textures/particles/sparkles_main.dds", C(255, 255, 255), C(255, 255, 255), 0.6, 20)
		pe.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, MILL_RAINBOW[1]), ColorSequenceKeypoint.new(0.5, MILL_RAINBOW[4]), ColorSequenceKeypoint.new(1, MILL_RAINBOW[6]) })
	end
	local label = billboard(console, t.name .. "\n+" .. t.rate .. " скорости/с", t.glow or C(255, 220, 140), UDim2.new(0, 220, 0, 56), Vector3.new(0, 3.4, 0), 80)
	label.Parent.Name = "MillTag"
	model.Parent = MAP
	belts[belt] = { rate = t.rate, owner = ownerId }
	return model, belt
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
		local plot = { index = plotIndex, center = Vector3.new(cx, 0, cz), inward = inward, color = color, owner = nil, mills = {}, petModels = {} }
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
		-- 4 места под личные беговые дорожки (вдоль задней стены, бежать к вывеске)
		for k, oz in ipairs({ -13.5, -4.5, 4.5, 13.5 }) do
			local center = Vector3.new(cx - inward * 9.5, 0.4, cz + oz)
			local cf = CFrame.lookAt(center, center + Vector3.new(-inward, 0, 0))
			local pad = deco({ Name = "MillPad", Size = Vector3.new(MILL_W, 0.12, MILL_LEN + 1), CFrame = cf * CFrame.new(0, 0.08, 0), Color = color, Material = Enum.Material.Neon, Transparency = 0.55 })
			local padLabel = billboard(pad, "", Color3.new(1, 1, 1), UDim2.new(0, 200, 0, 50), Vector3.new(0, 3, 0), 70)
			local att = Instance.new("Attachment")
			att.Position = Vector3.new(0, 1.5, MILL_LEN / 2 + 1)   -- у входа на дорожку
			att.Parent = pad
			local prompt = Instance.new("ProximityPrompt")
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = 0.3
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt.Parent = att
			plot.mills[k] = { cf = cf, pad = pad, padLabel = padLabel, prompt = prompt, tier = 0, model = nil, belt = nil }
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
		-- зона, где бегают питомцы (между дорожками и площадью)
		plot.roamCenter = Vector3.new(cx + inward * 9, 0.4, cz)
		plot.roamHalfX, plot.roamHalfZ = 8.5, 14
		plots[plotIndex] = plot
	end
end

-- Вход в локацию: жёлтая клетчатая полоса, большая стрелка и табличка с названием локации и таймером
for i = 0, 15 do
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
local zoneLabel = billboard(arrow.PrimaryPart, "", Color3.new(1, 1, 1), UDim2.new(0, 420, 0, 90), Vector3.new(0, 5, 0), 300)
local safe = deco({ Name = "SafeLine", Size = Vector3.new(FOREST_HALF * 2, 0.5, 0.6), Position = Vector3.new(0, 0.48, GATE_Z), Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon })
billboard(safe, "БЕЗОПАСНАЯ ЗОНА", Color3.fromRGB(150, 255, 160), UDim2.new(0, 260, 0, 30), Vector3.new(0, 2.5, -4), 70)

-- Лесной коридор: клетчатая трава, в конце — розовая поляна
local FTILE = 6
local fRows = math.floor((FOREST_END - GATE_Z) / FTILE)
for i = 0, (FOREST_HALF * 2) / FTILE - 1 do
	for j = 0, fRows - 1 do
		local z = GATE_Z + FTILE * (j + 0.5)
		local a, b = GRASS_A, GRASS_B
		if z > CLEARING_Z then a, b = Color3.fromRGB(255, 150, 215), Color3.fromRGB(245, 130, 200) end
		local tile = studs({ Name = "ForestTile", Size = Vector3.new(FTILE, 0.4, FTILE), Position = Vector3.new(-FOREST_HALF + FTILE * (i + 0.5), 0.2, z),
			Color = ((i + j) % 2 == 0) and a or b })
		reg((z > CLEARING_Z) and "clear" or "floor", tile, ((i + j) % 2 == 0) and 1 or 2)
	end
end
-- дорожка и отметки расстояния
for j = 0, fRows - 1 do
	local z = GATE_Z + FTILE * (j + 0.5)
	if z < CLEARING_Z - 2 then
		for _, ex in ipairs({ -3, 3 }) do
			reg("edge", deco({ Name = "PathEdge", Size = Vector3.new(1, 0.6, FTILE), Position = Vector3.new(ex, 0.3, z), Color = Color3.fromRGB(150, 145, 140), Material = Enum.Material.Cobblestone }))
		end
		local path = studs({ Name = "PathTile", Size = Vector3.new(5, 0.42, FTILE), Position = Vector3.new(0, 0.21, z),
			Color = (j % 2 == 0) and Color3.fromRGB(235, 205, 150) or Color3.fromRGB(225, 195, 140) })
		path.CanCollide = false
		reg("path", path, (j % 2 == 0) and 1 or 2)
	end
end
for z = GATE_Z + 32, CLEARING_Z - 12, 32 do
	deco({ Name = "Marker", Size = Vector3.new(FOREST_HALF * 2, 0.45, 0.6), Position = Vector3.new(0, 0.23, z), Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon, Transparency = 0.3 })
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
			reg("dirt", newPart({ Name = "Cliff", Size = Vector3.new(6, h, 6), Position = Vector3.new(x, h / 2, cz),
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
	barrier(Vector3.new(1, 220, corridorLen), Vector3.new(side * (FOREST_HALF + 0.5), 110, corridorMid))
	for z = GATE_Z + 10, FOREST_END - 6, 13 do
		tree(Vector3.new(side * (FOREST_HALF + 15 + rng:NextNumber(-1.5, 1.5)), 16.4, z + rng:NextNumber(-3, 3)), rng:NextNumber(0.9, 1.3), true)
		if rng:NextNumber() < 0.5 then
			tree(Vector3.new(side * (FOREST_HALF + 9), 10.9, z + 6), rng:NextNumber(0.6, 0.85), true)
		end
	end
	-- водопады
	for _, wz in ipairs({ GATE_Z + 70, GATE_Z + 140 }) do
		local fall = reg("water", deco({ Name = "Waterfall", Size = Vector3.new(0.6, 16.5, 7), Position = Vector3.new(side * (FOREST_HALF + 0.4), 8.4, wz),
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
		reg("water", deco({ Name = "Pool", Size = Vector3.new(4, 0.5, 9), Position = Vector3.new(side * (FOREST_HALF - 2), 0.45, wz),
			Color = Color3.fromRGB(90, 180, 255), Material = Enum.Material.Glass, Transparency = 0.2 }))
	end
end
barrier(Vector3.new(FOREST_HALF * 2 + 2, 220, 1), Vector3.new(0, 110, FOREST_END + 0.5))
reg("dirt", newPart({ Name = "EndCliff", Size = Vector3.new(FOREST_HALF * 2 + 40, 22, 8), Position = Vector3.new(0, 11, FOREST_END + 4), Color = DIRT_DARK, Material = Enum.Material.Ground }), 2)
reg("top", deco({ Name = "EndGrass", Size = Vector3.new(FOREST_HALF * 2 + 40, 1.2, 8.4), Position = Vector3.new(0, 22.2, FOREST_END + 4), Color = GRASS_A, Material = Enum.Material.Grass }), 1)

-- кристаллы и цветы вдоль коридора
local CRYSTALS = { Color3.fromRGB(120, 230, 255), Color3.fromRGB(255, 130, 220), Color3.fromRGB(180, 140, 255) }
for z = GATE_Z + 18, CLEARING_Z - 8, 18 do
	for _, side in ipairs({ -1, 1 }) do
		local base = Vector3.new(side * (FOREST_HALF - 1.8), 0.4, z + rng:NextNumber(-3, 3))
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
			local base = Vector3.new(x, 0.4, z)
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
					CFrame = CFrame.new(x + rng:NextNumber(-0.4, 0.4), 0.9, z + rng:NextNumber(-0.4, 0.4)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)),
					Color = Color3.fromRGB(80, 170, 60), Material = Enum.Material.Grass }))
			end
		end
	end
end

-- поляна: розовые деревья-сакуры по краям, гнездо Стража
for _, side in ipairs({ -1, 1 }) do
	for _, z in ipairs({ CLEARING_Z + 6, CLEARING_Z + 24, CLEARING_Z + 42 }) do
		reg("trunk", deco({ Name = "Trunk", Size = Vector3.new(1.2, 5, 1.2), Position = Vector3.new(side * (FOREST_HALF - 2.5), 2.9, z), Color = Color3.fromRGB(90, 60, 50), Material = Enum.Material.Wood }))
		reg("bloom", deco({ Name = "Sakura", Size = Vector3.new(6, 3, 6), Position = Vector3.new(side * (FOREST_HALF - 2.5), 6.5, z), Color = Color3.fromRGB(255, 170, 210), Material = Enum.Material.Grass }))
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
local EGG_SLOTS = { { pos = Vector3.new(-9, 5, 262), egg = 1 }, { pos = Vector3.new(9, 5, 276), egg = GOLDEN_EGG } }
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
local WEATHER = {
	leaves = { tex = "rbxasset://textures/particles/sparkles_main.dds", size = 0.7, speed = 5, rate = 35, light = 0.2 },
	snow = { tex = "rbxasset://textures/particles/sparkles_main.dds", size = 0.5, speed = 6, rate = 120, light = 0.4 },
	embers = { tex = "rbxasset://textures/particles/fire_main.dds", size = 0.6, speed = 4, rate = 70, light = 1 },
	stars = { tex = "rbxasset://textures/particles/sparkles_main.dds", size = 0.4, speed = 2, rate = 90, light = 1 },
}
local currentBiome = 0
local function pick(list, k) return list[(k - 1) % #list + 1] end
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
		elseif role == "trunk" then p.Color = b.trunk
		elseif role == "water" then
			p.Color = b.water
			p.Material = b.waterMat
		elseif role == "crystal" then p.Color = pick(b.crystals, k)
		elseif role == "petal" then p.Color = pick(b.flowers, k)
		elseif role == "tuft" then p.Color = b.tuft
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
	weather.SpreadAngle = Vector2.new(25, 25)
	weather.RotSpeed = NumberRange.new(-90, 90)
	-- яйцо локации (слот 1) меняется на яйцо этой локации
	local egg = eggs[1]
	egg.def = EGGS[b.egg]
	egg.hp = egg.def.hp
	egg.alive = true
	paintEgg(egg)
	setEggVisible(egg, true)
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
	local stats = player:FindFirstChild("leaderstats")
	if not st or not hum or not stats then return end
	if st.carrying and st.carrying.phase == "reveal" then return end
	hum.WalkSpeed = BASE_WALKSPEED + math.min(stats["Скорость"].Value, SPEED_CAP) * SPEED_PER_POINT
	hum.JumpHeight = 7.2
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

local function refreshMills(plot, st)
	for _, m in ipairs(plot.mills) do
		local tier = m.tier
		local nextT = MILL_TIERS[tier + 1]
		m.pad.Transparency = (tier > 0) and 1 or 0.55
		if not plot.owner then
			m.prompt.Enabled = false
			m.padLabel.Text = ""
		elseif nextT then
			m.prompt.Enabled = true
			m.prompt.ActionText = tier == 0 and "Купить дорожку" or "Улучшить дорожку"
			m.prompt.ObjectText = nextT.name .. " • " .. fmtCost(nextT.cost)
			m.padLabel.Text = tier == 0 and ("+ Дорожка  " .. fmtCost(nextT.cost)) or ""
		else
			m.prompt.Enabled = false
			m.padLabel.Text = ""
		end
	end
	if st then
		local list = {}
		for k, m in ipairs(plot.mills) do list[k] = m.tier end
		st.mills = list
	end
end

local function setMill(plot, k, tier)
	local m = plot.mills[k]
	if m.model then
		if m.belt then belts[m.belt] = nil end
		m.model:Destroy()
		m.model, m.belt = nil, nil
	end
	m.tier = tier
	if tier > 0 then
		m.model, m.belt = buildMill(m.cf, tier, plot.owner and plot.owner.UserId or 0)
	end
end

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
			local tag, gui = billboard(model.PrimaryPart, def.name .. "\n$" .. fmt(def.income) .. "/с", RARITIES[def.rarity].color, UDim2.new(0, 150, 0, 44), Vector3.new(0, 3.6 * scale, 0), 70)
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

local function buyMill(player, plot, k)
	local st = state[player]
	local stats = player:FindFirstChild("leaderstats")
	if not st or st.plot ~= plot or not stats then
		notify(player, "Это чужая база!", Color3.fromRGB(255, 90, 90))
		return
	end
	local m = plot.mills[k]
	local nextT = MILL_TIERS[m.tier + 1]
	if not nextT then return end
	if stats["Деньги"].Value < nextT.cost then
		notify(player, "Не хватает денег: нужно " .. fmtCost(nextT.cost), Color3.fromRGB(255, 90, 90))
		return
	end
	stats["Деньги"].Value = stats["Деньги"].Value - nextT.cost
	setMill(plot, k, m.tier + 1)
	refreshMills(plot, st)
	notify(player, nextT.name .. "! Теперь +" .. nextT.rate .. " скорости в секунду", Color3.fromRGB(120, 255, 140))
	remotes.Built:FireClient(player, m.cf.Position)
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
	for k, m in ipairs(plot.mills) do
		m.prompt.Triggered:Connect(function(player) buyMill(player, plot, k) end)
	end
	plot.housePrompt.Triggered:Connect(function(player) buySlot(player, plot) end)
	refreshMills(plot, nil)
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

local function rollPet(eggDef)
	local roll = rng:NextNumber() * eggDef.totalWeight
	for _, pet in ipairs(eggDef.pets) do
		roll = roll - pet.weight
		if roll <= 0 then return pet end
	end
	return eggDef.pets[1]
end

-- какие питомцы уже выпадали (для «Индекса»): ключи "яйцо:питомец"
local function setFound(player)
	local st = state[player]
	if not st then return end
	local list = {}
	for key in pairs(st.found) do table.insert(list, key) end
	player:SetAttribute("Found", table.concat(list, ","))
end

local function givePet(player, egg)
	local st = state[player]
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hum = getHumanoid(player)
	if not st or not head or not hum then return end
	local def = rollPet(egg.def)

	-- питомец над головой: клиенты сами ведут его за игроком и анимируют
	local model = buildPet(def, 0.8)
	model:PivotTo(head.CFrame * CFrame.new(0, 3.2, 0))
	model:SetAttribute("Carrier", player.UserId)
	model.Parent = CARRIED

	st.carrying = { def = def, egg = egg.def, model = model, phase = "reveal" }
	hum.WalkSpeed = 0
	hum.JumpHeight = 0

	local key = def.eggIndex .. ":" .. def.petIndex
	local firstTime = not st.found[key]
	st.found[key] = true
	setFound(player)
	local newBest = def.displayChance > st.best
	if newBest then st.best = def.displayChance end
	local rarity = RARITIES[def.rarity]
	remotes.Reveal:FireClient(player, def, def.displayChance, rarity.name, rarity.color, newBest, fmt(def.income), egg.def.color, firstTime)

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

local function breakEgg(egg, player)
	egg.alive = false
	setEggVisible(egg, false)
	remotes.EggBreak:FireAllClients(egg.index)
	givePet(player, egg)
	task.delay(egg.def.respawn, function()
		egg.hp = egg.def.hp
		egg.alive = true
		setEggVisible(egg, true)
	end)
end

remotes.Hit.OnServerEvent:Connect(function(player)
	local st = state[player]
	if not st or st.carrying then return end
	local now = os.clock()
	if now - st.lastHit < HIT_COOLDOWN then return end
	local root = getRoot(player)
	if not root then return end
	local best, bestDist = nil, HIT_RANGE
	for _, egg in ipairs(eggs) do
		if egg.alive then
			local d = (egg.shell.Position - root.Position).Magnitude
			if d < bestDist then best, bestDist = egg, d end
		end
	end
	if not best then return end
	st.lastHit = now
	local power = player.leaderstats["Сила"].Value
	best.hp = best.hp - power
	remotes.EggHit:FireAllClients(best.index, power, player.UserId)
	updateEgg(best)
	if best.hp <= 0 then breakEgg(best, player) end
end)

-- КИРКИ: покупаются в магазине, сила удара = сила надетой кирки
local function picksCSV(st)
	local list = {}
	for i = 1, #PICKAXES do
		if st.picks[i] then table.insert(list, tostring(i)) end
	end
	return table.concat(list, ",")
end

local function styleTool(tool, pick)
	local handle = tool and tool:FindFirstChild("Handle")
	if not handle then return end
	-- перестраиваем головку и отделку под выбранную кирку
	for _, c in ipairs(tool:GetChildren()) do
		if c:GetAttribute("PickPart") then c:Destroy() end
	end
	buildPickaxe(pick, nil, 1, tool, false, handle)
	tool.ToolTip = pick.name .. " • сила " .. fmt(pick.power)
end

local function syncPick(player)
	local st = state[player]
	local stats = player:FindFirstChild("leaderstats")
	if not st or not stats then return end
	local pick = PICKAXES[st.equipped]
	stats["Сила"].Value = pick.power
	player:SetAttribute("PicksOwned", picksCSV(st))
	player:SetAttribute("PickEquipped", st.equipped)
	local char = player.Character
	local backpack = player:FindFirstChild("Backpack")
	styleTool(char and char:FindFirstChild("Кирка"), pick)
	styleTool(backpack and backpack:FindFirstChild("Кирка"), pick)
end

remotes.BuyPick.OnServerEvent:Connect(function(player, index)
	local st = state[player]
	local stats = player:FindFirstChild("leaderstats")
	index = tonumber(index)
	if not st or not stats or not index or not PICKAXES[index] then return end
	local pick = PICKAXES[index]
	if st.picks[index] then
		notify(player, "Эта кирка уже куплена", Color3.fromRGB(255, 220, 90))
		return
	end
	-- покупать можно только по порядку, чтобы баланс не «поплыл»
	if index > 1 and not st.picks[index - 1] then
		notify(player, "Сначала купи «" .. PICKAXES[index - 1].name .. "»", Color3.fromRGB(255, 90, 90))
		return
	end
	if stats["Деньги"].Value < pick.price then
		notify(player, "Не хватает денег: нужно $" .. fmt(pick.price), Color3.fromRGB(255, 90, 90))
		return
	end
	stats["Деньги"].Value = stats["Деньги"].Value - pick.price
	st.picks[index] = true
	st.equipped = index
	syncPick(player)
	notify(player, pick.name .. " куплена! Сила удара " .. fmt(pick.power), Color3.fromRGB(120, 255, 140))
	remotes.Upgraded:FireClient(player, pick.power, index)
end)

remotes.EquipPick.OnServerEvent:Connect(function(player, index)
	local st = state[player]
	index = tonumber(index)
	if not st or not index or not st.picks[index] then return end
	st.equipped = index
	syncPick(player)
	notify(player, "Надета: " .. PICKAXES[index].name, Color3.fromRGB(120, 220, 255))
end)

remotes.Drop.OnServerEvent:Connect(function(player)
	local st = state[player]
	if st and st.carrying and st.carrying.phase == "run" then
		loseCarry(player, "Ты бросил питомца, и он убежал в лес", "drop")
	end
end)

local function makePickaxe()
	local tool = Instance.new("Tool")
	tool.Name = "Кирка"
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, 0, 1.3)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.38, 0.38, 4)
	handle.CanCollide = false
	handle.Parent = tool
	buildPickaxe(PICKAXES[1], nil, 1, tool, false, handle)
	return tool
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
	local data = { money = stats["Деньги"].Value, speed = stats["Скорость"].Value, pets = st.pets, best = st.best, slots = st.slots, mills = st.mills,
		picks = picks, equipped = st.equipped, found = found }
	local ok, err = pcall(function() store:SetAsync("Player_" .. player.UserId, data) end)
	if not ok then warn("Сохранение не удалось:", err) end
end

local function onCharacter(player, char)
	local st = state[player]
	if st and st.carrying then endCarry(player, "lost") end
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
	if backpack and not backpack:FindFirstChild("Кирка") and not char:FindFirstChild("Кирка") then
		local tool = makePickaxe()
		styleTool(tool, PICKAXES[st and st.equipped or 1])
		tool.Parent = backpack
	end
end

local function onPlayerAdded(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local money = Instance.new("NumberValue")
	money.Name = "Деньги"
	money.Parent = stats
	local power = Instance.new("NumberValue")
	power.Name = "Сила"
	power.Value = 1
	power.Parent = stats
	local speed = Instance.new("NumberValue")
	speed.Name = "Скорость"
	speed.Parent = stats

	-- новичку сразу дают деревянную кирку и бесплатную деревянную беговую дорожку
	local st = { pets = {}, best = 0, lastHit = 0, carrying = nil, plot = nil, slots = FREE_SLOTS, mills = { 1, 0, 0, 0 },
		picks = { [1] = true }, equipped = 1, found = {} }
	local data = loadData(player)
	if type(data) == "table" then
		money.Value = data.money or 0
		speed.Value = data.speed or 0
		st.best = data.best or 0
		st.slots = math.clamp(tonumber(data.slots) or FREE_SLOTS, FREE_SLOTS, MAX_SLOTS)
		if type(data.pets) == "table" then
			for _, entry in ipairs(data.pets) do
				if petDef(entry) and #st.pets < st.slots then table.insert(st.pets, { e = entry.e, p = entry.p }) end
			end
		end
		if type(data.picks) == "table" then
			for _, i in ipairs(data.picks) do
				if PICKAXES[tonumber(i) or 0] then st.picks[tonumber(i)] = true end
			end
		end
		if st.picks[tonumber(data.equipped) or 0] then st.equipped = tonumber(data.equipped) end
		if type(data.found) == "table" then
			for _, key in ipairs(data.found) do st.found[tostring(key)] = true end
		end
		if type(data.mills) == "table" then
			for k = 1, 4 do st.mills[k] = math.clamp(tonumber(data.mills[k]) or 0, 0, #MILL_TIERS) end
		end
	end
	for _, plot in ipairs(plots) do
		if not plot.owner then
			plot.owner = player
			st.plot = plot
			plot.signLabel.Text = "База: " .. player.DisplayName
			player:SetAttribute("Plot", plot.index)
			for k = 1, 4 do setMill(plot, k, st.mills[k] or 0) end
			refreshMills(plot, st)
			break
		end
	end
	state[player] = st
	stats.Parent = player
	syncPick(player)
	setFound(player)
	speed.Changed:Connect(function() applySpeed(player) end)
	refreshPlot(player)

	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end

	task.delay(3, function()
		if st.plot then
			notify(player, "Иди к большой стрелке ▼ в локацию, разбей яйцо и неси питомца на базу!", Color3.fromRGB(255, 230, 120))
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
		if st.plot then
			for _, model in ipairs(st.plot.petModels) do model:Destroy() end
			st.plot.petModels = {}
			for k = 1, 4 do setMill(st.plot, k, 0) end
			st.plot.owner = nil
			st.plot.signLabel.Text = "Свободная база"
			refreshMills(st.plot, nil)
			refreshHouse(st.plot, nil)
		end
	end
	state[player] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do saveData(player) end
end)

---------------------------------------------------------------------
-- КАЖДУЮ СЕКУНДУ: доход, беговые дорожки, защита от выхода за карту, сохранение
---------------------------------------------------------------------
local function outOfMap(pos)
	if pos.Y < -15 or pos.Y > 60 then return true end
	local inBase = math.abs(pos.X) < BASE_HALF_X + 1 and pos.Z > BASE_BACK_Z - 1 and pos.Z < GATE_Z + 4
	local inForest = math.abs(pos.X) < FOREST_HALF + 1 and pos.Z >= GATE_Z and pos.Z < FOREST_END + 1
	return not (inBase or inForest)
end

local function updateBoards()
	local rich, rare = {}, {}
	for player, st in pairs(state) do
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			table.insert(rich, { player.DisplayName, stats["Деньги"].Value })
			table.insert(rare, { player.DisplayName, st.best })
		end
	end
	table.sort(rich, function(x, y) return x[2] > y[2] end)
	table.sort(rare, function(x, y) return x[2] > y[2] end)
	for r = 1, 8 do
		boards[1][r].Text = rich[r] and (r .. ". " .. rich[r][1] .. " — $" .. fmt(rich[r][2])) or (r .. ". —")
		boards[2][r].Text = rare[r] and (r .. ". " .. rare[r][1] .. " — 1 к " .. fmt(rare[r][2])) or (r .. ". —")
	end
end

task.spawn(function()
	local saveTimer = 0
	local boardTimer = 0
	while true do
		task.wait(1)
		saveTimer = saveTimer + 1
		boardTimer = boardTimer + 1
		-- смена локации
		local left = (workspace:GetAttribute("BiomeEnds") or 0) - workspace:GetServerTimeNow()
		if left <= 0 then
			applyBiome(currentBiome % #BIOMES + 1)
			left = BIOME_TIME
			local b = BIOMES[currentBiome]
			for _, p in ipairs(Players:GetPlayers()) do
				notify(p, "Локация сменилась: " .. b.name .. "! Новое яйцо: " .. EGGS[b.egg].name, Color3.fromRGB(120, 220, 255))
			end
		end
		local b = BIOMES[currentBiome]
		zoneLabel.Text = "ЛОКАЦИЯ: " .. b.name .. string.format("  %d:%02d", math.floor(left / 60), math.floor(left % 60))
		if boardTimer >= 10 then
			boardTimer = 0
			updateBoards()
		end
		for player, st in pairs(state) do
			local stats = player:FindFirstChild("leaderstats")
			local root = getRoot(player)
			if stats then
				stats["Деньги"].Value = stats["Деньги"].Value + totalIncome(st)
				local hum = getHumanoid(player)
				if root and hum and hum.MoveDirection.Magnitude > 0.1 then
					for belt, info in pairs(belts) do
						local rel = belt.CFrame:PointToObjectSpace(root.Position)
						if math.abs(rel.X) < belt.Size.X / 2 + 0.6 and math.abs(rel.Z) < belt.Size.Z / 2 + 0.5 and rel.Y > 0 and rel.Y < 6 then
							-- своя дорожка даёт полный бонус, общая или чужая — +1
							local gain = (info.owner == player.UserId) and info.rate or 1
							stats["Скорость"].Value = stats["Скорость"].Value + gain
							remotes.Gain:FireClient(player, gain)
							break
						end
					end
				end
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
-- ГЛАВНЫЙ ЦИКЛ: доставка, таймер, погоня
---------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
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
					target, targetRoot, targetSpeed, targetDist = player, root, carry.egg.guardianSpeed, d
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
	guardRoot:SetAttribute("Chasing", target ~= nil)
	local delta = goal - guardian.pos
	local dist = delta.Magnitude
	if dist > 0.3 then
		local dir = delta.Unit
		local p = guardian.pos + dir * math.min(dist, speed * dt)
		guardian.pos = Vector3.new(math.clamp(p.X, -FOREST_HALF + 5, FOREST_HALF - 5), 0, math.clamp(p.Z, GATE_Z + 6, FOREST_END - 8))
		guardian.facing = dir
		guardRoot:SetAttribute("Moving", true)
	else
		if not target then guardian.facing = Vector3.new(0, 0, -1) end
		guardRoot:SetAttribute("Moving", false)
	end
	local at = guardian.pos + Vector3.new(0, GUARD_HOME.Y, 0)
	guardRoot.CFrame = CFrame.lookAt(at, at + guardian.facing)

	if target and targetDist < CATCH_RADIUS then
		loseCarry(target, "Страж отобрал питомца! Прокачай скорость на беговой дорожке.", "caught")
		targetRoot.AssemblyLinearVelocity = guardian.facing * 70 + Vector3.new(0, 45, 0)
	end
end)

print("Яйцелом v7 запущен: яиц " .. #eggs .. ", баз " .. #plots)
