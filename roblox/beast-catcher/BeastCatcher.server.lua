--[[
	«МЕТКИЙ ЗВЕРОЛОВ» — сервер
	Куда положить: ServerScriptService → Script.
	Вторая часть: BeastCatcherUI.client.lua → StarterPlayer → StarterPlayerScripts → LocalScript.

	Длинный каньон из 8 зон. Внизу бродят звери. Встаёшь на мост или на край обрыва,
	целишься и кидаешь нож. Когда у зверя кончается здоровье, он твой: улетает в загон
	и приносит деньги каждую секунду (и пока тебя нет в игре).
	Каждый бросок сдаёт карту удачи: карты делают пойманного зверя крупнее
	или дают шанс на золотую, радужную или алмазную мутацию.
	Дальность броска качается на соломенных манекенах. Новые ножи — в лавке.
	Новые зоны открываются за деньги и дальность.

	Сервер строит карту, водит зверей, считает попадания, карты, загоны и сохранение.
	Полёт ножа, меню и эффекты рисует клиентский скрипт.
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")

local FONT = Enum.Font.GothamBlack
local function C(r, g, b) return Color3.fromRGB(r, g, b) end

---------------------------------------------------------------------
-- НАСТРОЙКИ
---------------------------------------------------------------------
local CFG = {
	ZL = 64,               -- длина одной зоны каньона
	WORLD_X = 112,         -- полуширина мира
	HUB_Z = -170,          -- задний край площади
	END_Z = 8 * 64,        -- конец каньона
	START_RANGE = 22,      -- дальность броска у новичка
	THROW_CD = 0.5,        -- пауза между бросками
	KNIFE_SPEED = 75,      -- скорость полёта ножа
	WILD_PER_ZONE = 10,    -- сколько зверей бродит в каждой зоне
	PEN_START = 6,
	PEN_MAX = 20,
	SLOT_PRICES = { 300, 1500, 8000, 40000, 200000, 1000000, 5000000 },   -- +2 места за покупку
	SELL_MULT = 30,        -- цена продажи = доход в секунду × 30
	OFFLINE_MAX = 6 * 3600,
	HAND = 3,              -- карт в руке
}
local function zoneW(_k) return 22 end                    -- полуширина каньона: ровный длинный коридор
local function zoneD(k) return 12 + (k - 1) end         -- глубина дна
local function zoneZ0(k) return (k - 1) * CFG.ZL end

local RARITIES = {
	{ name = "Обычный", color = C(210, 210, 215) },
	{ name = "Необычный", color = C(110, 230, 110) },
	{ name = "Редкий", color = C(80, 170, 255) },
	{ name = "Эпический", color = C(190, 100, 255) },
	{ name = "Легендарный", color = C(255, 170, 40) },
	{ name = "Мифический", color = C(255, 80, 170) },
}
-- 8 зон: название, цена, нужная дальность и цвета (дно в клетку, стены, трава по краю)
local ZONES = {
	{ name = "Луг", price = 0, range = 0, floor = { C(110, 205, 75), C(92, 185, 62) }, wall = C(185, 120, 65), top = C(105, 200, 60), tree = "round" },
	{ name = "Холмы", price = 1200, range = 28, floor = { C(150, 215, 85), C(128, 195, 70) }, wall = C(200, 140, 85), top = C(125, 210, 70), tree = "round" },
	{ name = "Лес", price = 9000, range = 38, floor = { C(80, 170, 75), C(65, 150, 62) }, wall = C(135, 95, 60), top = C(70, 160, 60), tree = "pine" },
	{ name = "Снежная долина", price = 55000, range = 50, floor = { C(238, 243, 252), C(214, 226, 242) }, wall = C(140, 165, 200), top = C(245, 248, 255), tree = "snow" },
	{ name = "Саванна", price = 330000, range = 62, floor = { C(238, 205, 115), C(222, 186, 98) }, wall = C(205, 120, 70), top = C(215, 195, 100), tree = "acacia" },
	{ name = "Джунгли", price = 2000000, range = 75, floor = { C(65, 175, 95), C(50, 155, 80) }, wall = C(110, 82, 52), top = C(50, 150, 60), tree = "jungle" },
	{ name = "Долина динозавров", price = 12000000, range = 88, floor = { C(130, 190, 75), C(112, 170, 62) }, wall = C(95, 75, 62), top = C(110, 170, 60), tree = "fern" },
	{ name = "Драконья гора", price = 75000000, range = 100, floor = { C(105, 92, 140), C(88, 76, 120) }, wall = C(62, 56, 84), top = C(90, 80, 130), tree = "crystal" },
}
local ZONE_COUNT = #ZONES
-- 24 зверя, по 3 на зону (шанс 70% / 24% / 6%)
local ANIMALS = {
	{ name = "Поросёнок", color = C(255, 170, 185) }, { name = "Курочка", color = C(250, 250, 245) }, { name = "Барашек", color = C(245, 240, 230) },
	{ name = "Бурёнка", color = C(250, 250, 250) }, { name = "Козлик", color = C(205, 175, 130) }, { name = "Пони", color = C(250, 225, 240) },
	{ name = "Лисёнок", color = C(250, 130, 40) }, { name = "Енот", color = C(150, 150, 160) }, { name = "Олень", color = C(185, 120, 70) },
	{ name = "Хаски", color = C(115, 125, 145) }, { name = "Пингвин", color = C(40, 45, 60) }, { name = "Белый медведь", color = C(245, 245, 240) },
	{ name = "Зебра", color = C(240, 240, 240) }, { name = "Лев", color = C(240, 185, 80) }, { name = "Жираф", color = C(250, 205, 80) },
	{ name = "Панда", color = C(250, 250, 250) }, { name = "Тигр", color = C(255, 140, 30) }, { name = "Слон", color = C(165, 170, 185) },
	{ name = "Раптор", color = C(110, 200, 90) }, { name = "Трицератопс", color = C(90, 150, 220) }, { name = "Ти-рекс", color = C(220, 70, 60) },
	{ name = "Лавовый дракон", color = C(255, 110, 30) }, { name = "Кристальный дракон", color = C(110, 200, 255) }, { name = "Радужный дракон", color = C(180, 90, 255) },
}
local SPAWN_WEIGHTS = { 70, 24, 6 }
local ANIMAL_SPEED = { 5, 6, 4.5, 4, 6, 7, 7, 6, 8, 7, 3.5, 4.5, 7.5, 6.5, 5, 4, 7, 4, 8, 4.5, 6, 6, 6, 6.5 }
for i, a in ipairs(ANIMALS) do
	local k = math.floor((i - 1) / 3) + 1
	local j = (i - 1) % 3 + 1
	a.zone = k
	a.tier = j
	a.rarity = math.min(6, math.floor((k - 1) / 2) + j)
	a.hp = math.floor(3 * 3 ^ (k - 1) * ({ 1, 2, 4 })[j] + 0.5)
	a.income = math.floor(2 * 3.6 ^ (k - 1) * ({ 1, 2.2, 5 })[j] + 0.5)
	a.speed = ANIMAL_SPEED[i]
end
-- 12 ножей: урон за бросок
local KNIVES = {
	{ name = "Кухонный нож", price = 0, dmg = 1 },
	{ name = "Охотничий нож", price = 150, dmg = 2 },
	{ name = "Тесак", price = 900, dmg = 4 },
	{ name = "Коготь", price = 5000, dmg = 8 },
	{ name = "Бабочка", price = 25000, dmg = 15 },
	{ name = "Штык", price = 120000, dmg = 30 },
	{ name = "Томагавк", price = 600000, dmg = 60 },
	{ name = "Кристальный клинок", price = 3000000, dmg = 120 },
	{ name = "Лавовый нож", price = 15000000, dmg = 250 },
	{ name = "Ледяной клинок", price = 70000000, dmg = 500 },
	{ name = "Космический коготь", price = 300000000, dmg = 1000 },
	{ name = "Радужный клинок", price = 1200000000, dmg = 2200 },
}
-- карты удачи: каждый бросок в зверя сдаёт одну; при поимке все карты из руки срабатывают
local CARDS = {
	{ id = "big", name = "Крупнее", icon = "🍖", desc = "Размер +0.25", weight = 32, color = C(255, 150, 60) },
	{ id = "giant", name = "Великан", icon = "🦣", desc = "Размер +0.7", weight = 9, color = C(255, 90, 70) },
	{ id = "gold", name = "Золото", icon = "⭐", desc = "Шанс золотого +12%", weight = 16, color = C(255, 205, 50) },
	{ id = "rainbow", name = "Радуга", icon = "🌈", desc = "Шанс радужного +4%", weight = 6, color = C(255, 110, 220) },
	{ id = "diamond", name = "Алмаз", icon = "💎", desc = "Шанс алмазного +1.5%", weight = 2.5, color = C(110, 230, 255) },
	{ id = "luck", name = "Удача", icon = "🍀", desc = "Все шансы ×2", weight = 9, color = C(90, 220, 110) },
}
local MUTATIONS = {
	gold = { name = "Золотой", mult = 3, base = 0.03, color = C(255, 205, 50) },
	rainbow = { name = "Радужный", mult = 6, base = 0.008, color = C(255, 120, 220) },
	diamond = { name = "Алмазный", mult = 12, base = 0.0015, color = C(120, 235, 255) },
}
-- манекены для дальности: расстояние от коврика, сколько дают дальности
local DUMMIES = {
	{ dist = 10, gain = 1 },
	{ dist = 22, gain = 2 },
	{ dist = 38, gain = 3 },
	{ dist = 58, gain = 5 },
}

---------------------------------------------------------------------
-- REMOTES
---------------------------------------------------------------------
local remotes = ReplicatedStorage:FindFirstChild("BeastRemotes")
if remotes then remotes:Destroy() end
remotes = Instance.new("Folder")
remotes.Name = "BeastRemotes"
remotes.Parent = ReplicatedStorage
local R = {}
for _, name in ipairs({ "Notify", "Throw", "Hit", "Caught", "Card", "Train", "Sold", "OpenShop", "Offline",
	"ThrowAt", "BuyKnife", "EquipKnife", "UnlockZone", "Teleport", "BuySlot", "SellAnimal" }) do
	local e = Instance.new("RemoteEvent")
	e.Name = name
	e.Parent = remotes
	R[name] = e
end
local function notify(player, text, color)
	R.Notify:FireClient(player, text, color or Color3.new(1, 1, 1))
end
-- каталог для меню клиента
do
	local function c3(c) return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) } end
	local cat = { animals = {}, knives = {}, zones = {}, cards = {}, rarities = {}, mutations = {}, dummies = DUMMIES,
		slotPrices = CFG.SLOT_PRICES, penStart = CFG.PEN_START, penMax = CFG.PEN_MAX, sellMult = CFG.SELL_MULT, hand = CFG.HAND, weights = SPAWN_WEIGHTS }
	for _, a in ipairs(ANIMALS) do
		table.insert(cat.animals, { name = a.name, rarity = a.rarity, income = a.income, hp = a.hp, zone = a.zone, color = c3(a.color) })
	end
	for _, k in ipairs(KNIVES) do table.insert(cat.knives, { name = k.name, price = k.price, dmg = k.dmg }) end
	for _, z in ipairs(ZONES) do table.insert(cat.zones, { name = z.name, price = z.price, range = z.range, color = c3(z.floor[1]) }) end
	for _, c in ipairs(CARDS) do table.insert(cat.cards, { id = c.id, name = c.name, icon = c.icon, desc = c.desc, color = c3(c.color) }) end
	for _, r in ipairs(RARITIES) do table.insert(cat.rarities, { name = r.name, color = c3(r.color) }) end
	for key, m in pairs(MUTATIONS) do cat.mutations[key] = { name = m.name, mult = m.mult, color = c3(m.color) } end
	local v = Instance.new("StringValue")
	v.Name = "Catalog"
	v.Value = HttpService:JSONEncode(cat)
	v.Parent = remotes
end

---------------------------------------------------------------------
-- ОСВЕЩЕНИЕ: яркий солнечный мультяшный день
---------------------------------------------------------------------
Lighting.ClockTime = 13.5
Lighting.GeographicLatitude = 35
Lighting.Brightness = 3
Lighting.ExposureCompensation = 0.15
Lighting.Ambient = C(125, 125, 135)
Lighting.OutdoorAmbient = C(170, 170, 180)
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.3
Lighting.EnvironmentDiffuseScale = 1
Lighting.EnvironmentSpecularScale = 0.8
for _, obj in ipairs(Lighting:GetChildren()) do
	if obj:IsA("PostEffect") or obj:IsA("Atmosphere") or obj:IsA("Sky") then obj:Destroy() end
end
do
	local sky = Instance.new("Sky")
	sky.SunAngularSize = 14
	sky.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.7
	bloom.Size = 28
	bloom.Threshold = 0.92
	bloom.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.25
	cc.Contrast = 0.06
	cc.Brightness = 0.03
	cc.Parent = Lighting
	local atm = Instance.new("Atmosphere")
	atm.Density = 0.22
	atm.Offset = 0.15
	atm.Haze = 0.6
	atm.Glare = 0.1
	atm.Color = C(205, 228, 255)
	atm.Decay = C(160, 200, 255)
	atm.Parent = Lighting
	pcall(function()
		local old = workspace.Terrain:FindFirstChildOfClass("Clouds")
		if old then old:Destroy() end
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.45
		clouds.Density = 0.65
		clouds.Parent = workspace.Terrain
	end)
end

---------------------------------------------------------------------
-- ПОСТРОЕНИЕ: помощники
---------------------------------------------------------------------
for _, name in ipairs({ "BeastWorld", "Baseplate" }) do
	local old = workspace:FindFirstChild(name)
	if old then old:Destroy() end
end
for _, obj in ipairs(workspace:GetDescendants()) do
	if obj:IsA("SpawnLocation") then obj.Enabled = false end
end
local MAP = Instance.new("Folder")
MAP.Name = "BeastWorld"
MAP.Parent = workspace
local LIVE = Instance.new("Folder")      -- дикие звери, звери в загонах
LIVE.Name = "BeastLive"
LIVE.Parent = MAP

local BUILD_PARENT = nil
local function newPart(props)
	local p = Instance.new(props.Wedge and "WedgePart" or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	if props.Shape then p.Shape = props.Shape end
	for key, value in pairs(props) do
		if key ~= "Parent" and key ~= "Shape" and key ~= "Wedge" then p[key] = value end
	end
	p.Parent = props.Parent or BUILD_PARENT or MAP
	return p
end
local function deco(props)
	props.CanCollide = false
	local p = newPart(props)
	p.CanTouch = false
	p.CanQuery = false
	return p
end
-- невидимая стена (не мешает лучам мыши)
local function wall(size, cf, name)
	local p = newPart({ Name = name or "Barrier", Size = size, CFrame = cf, Transparency = 1 })
	p.CanTouch = false
	p.CanQuery = false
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
	stroke.Color = C(20, 18, 30)
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = adornee
	return label, gui
end
local function surfaceText(part, face, text, color, ppu)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face or Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = ppu or 40
	sg.LightInfluence = 0
	local l = Instance.new("TextLabel")
	l.Name = "Text"
	l.Size = UDim2.new(1, 0, 1, 0)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextScaled = true
	l.Font = FONT
	l.TextColor3 = color or Color3.new(1, 1, 1)
	local st = Instance.new("UIStroke")
	st.Thickness = 4
	st.Color = C(20, 18, 30)
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Parent = l
	l.Parent = sg
	sg.Parent = part
	return l, sg
end
local rng = Random.new(23)
local function shade(c, k)
	if k >= 0 then return c:Lerp(Color3.new(1, 1, 1), k) end
	return c:Lerp(Color3.new(0, 0, 0), -k)
end
local function fmt(n)
	n = math.floor(n)
	local suffix = { "", "K", "M", "B", "T", "Qa" }
	local i = 1
	while n >= 1000 and i < #suffix do
		n = n / 1000
		i = i + 1
	end
	if i == 1 then return tostring(n) end
	return string.format(n >= 100 and "%.0f%s" or (n >= 10 and "%.1f%s" or "%.2f%s"), n, suffix[i])
end

---------------------------------------------------------------------
-- 3D-МОДЕЛИ ЗВЕРЕЙ, НОЖЕЙ И МАНЕКЕНА (данные пишет tools/art.py)
---------------------------------------------------------------------
-- ART_BEGIN (generated by tools/art.py; do not edit by hand)
-- {shape, size xyz, pos xyz, angles xyz (degrees), colour rgb, material, transparency, name}
local ART = {}
ART.animals = {
	{
		{"B",0.6,0.65,0.6,-0.75,0.325,-0.9,0,0,0,230,120,145,"SmoothPlastic",0},
		{"B",0.6,0.65,0.6,-0.75,0.325,0.9,0,0,0,230,120,145,"SmoothPlastic",0},
		{"B",0.6,0.65,0.6,0.75,0.325,-0.9,0,0,0,230,120,145,"SmoothPlastic",0},
		{"B",0.6,0.65,0.6,0.75,0.325,0.9,0,0,0,230,120,145,"SmoothPlastic",0},
		{"B",2.3,1.7,2.9,0,1.5,0.1,0,0,0,255,170,185,"SmoothPlastic",0},
		{"B",1.9,1.7,1.5,0,1.95,-1.75,0,0,0,255,170,185,"SmoothPlastic",0},
		{"B",0.95,0.65,0.35,0,1.62,-2.62,0,0,0,230,120,145,"SmoothPlastic",0},
		{"B",0.18,0.28,0.06,-0.2,1.62,-2.82,0,0,0,150,60,80,"SmoothPlastic",0,"Eye"},
		{"B",0.5,0.5,0.2,-0.62,2.95,-1.6,-25,0,-15,230,120,145,"SmoothPlastic",0},
		{"B",0.18,0.28,0.06,0.2,1.62,-2.82,0,0,0,150,60,80,"SmoothPlastic",0,"Eye"},
		{"B",0.5,0.5,0.2,0.62,2.95,-1.6,-25,0,15,230,120,145,"SmoothPlastic",0},
		{"B",0.272,0.34,0.1,-0.55,2.25,-2.53,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.109,0.109,0.06,-0.604,2.318,-2.59,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.238,0.102,0.06,-0.737,1.995,-2.52,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.272,0.34,0.1,0.55,2.25,-2.53,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.109,0.109,0.06,0.496,2.318,-2.59,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.238,0.102,0.06,0.737,1.995,-2.52,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.22,0.22,0.3,0,1.9,1.65,0,0,0,230,120,145,"SmoothPlastic",0},
		{"B",0.194,0.194,0.3,0,2.107,1.725,70,0,0,230,120,145,"SmoothPlastic",0},
		{"B",0.167,0.167,0.3,0,2.248,1.557,140,0,0,230,120,145,"SmoothPlastic",0},
	},
	{
		{"B",0.18,0.7,0.18,-0.35,0.35,0,0,0,0,255,150,30,"SmoothPlastic",0},
		{"B",0.5,0.12,0.6,-0.35,0.06,-0.15,0,0,0,255,150,30,"SmoothPlastic",0},
		{"B",0.2,0.9,1.2,-0.85,1.45,0.1,-10,0,0,240,240,235,"SmoothPlastic",0},
		{"B",0.18,0.7,0.18,0.35,0.35,0,0,0,0,255,150,30,"SmoothPlastic",0},
		{"B",0.5,0.12,0.6,0.35,0.06,-0.15,0,0,0,255,150,30,"SmoothPlastic",0},
		{"B",0.2,0.9,1.2,0.85,1.45,0.1,-10,0,0,240,240,235,"SmoothPlastic",0},
		{"B",1.5,1.4,1.8,0,1.35,0.1,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",1.1,1.2,1,0,2.45,-0.55,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.45,0.32,0.45,0,2.35,-1.25,0,0,0,255,150,30,"SmoothPlastic",0},
		{"B",0.22,0.4,0.2,0,2,-1.12,0,0,0,230,40,40,"SmoothPlastic",0},
		{"B",0.18,0.3,0.25,0,3.15,-0.8,0,0,0,230,40,40,"SmoothPlastic",0},
		{"B",0.18,0.45,0.25,0,3.22,-0.55,0,0,0,230,40,40,"SmoothPlastic",0},
		{"B",0.18,0.3,0.25,0,3.15,-0.3,0,0,0,230,40,40,"SmoothPlastic",0},
		{"B",0.9,0.25,0.4,0,1.9,1.1,-30,0,0,245,245,240,"SmoothPlastic",0},
		{"B",0.7,0.25,0.4,0,2.15,1.18,-30,0,0,245,245,240,"SmoothPlastic",0},
		{"B",0.5,0.25,0.4,0,2.4,1.26,-30,0,0,245,245,240,"SmoothPlastic",0},
		{"B",0.208,0.26,0.1,-0.3,2.6,-1.08,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.083,0.083,0.06,-0.342,2.652,-1.14,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.208,0.26,0.1,0.3,2.6,-1.08,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.083,0.083,0.06,0.258,2.652,-1.14,0,0,0,255,255,255,"Neon",0,"Eye"},
	},
	{
		{"B",0.42,0.8,0.42,-0.7,0.4,-0.85,0,0,0,60,55,60,"SmoothPlastic",0},
		{"B",0.42,0.8,0.42,-0.7,0.4,0.85,0,0,0,60,55,60,"SmoothPlastic",0},
		{"B",0.42,0.8,0.42,0.7,0.4,-0.85,0,0,0,60,55,60,"SmoothPlastic",0},
		{"B",0.42,0.8,0.42,0.7,0.4,0.85,0,0,0,60,55,60,"SmoothPlastic",0},
		{"B",2.4,1.8,2.8,0,1.75,0.15,0,0,0,250,248,240,"SmoothPlastic",0},
		{"B",0.9,0.7,0.9,-0.9,2.55,-0.7,0,0,0,240,236,228,"SmoothPlastic",0},
		{"B",0.9,0.7,0.9,0.9,2.55,-0.7,0,0,0,240,236,228,"SmoothPlastic",0},
		{"B",0.9,0.7,0.9,0,2.75,0.1,0,0,0,240,236,228,"SmoothPlastic",0},
		{"B",0.9,0.7,0.9,-0.95,2.5,0.9,0,0,0,240,236,228,"SmoothPlastic",0},
		{"B",0.9,0.7,0.9,0.95,2.5,0.9,0,0,0,240,236,228,"SmoothPlastic",0},
		{"B",0.9,0.7,0.9,-1.2,1.6,0.2,0,0,0,240,236,228,"SmoothPlastic",0},
		{"B",0.9,0.7,0.9,1.2,1.6,0.2,0,0,0,240,236,228,"SmoothPlastic",0},
		{"B",0.9,0.7,0.9,0,1.75,1.55,0,0,0,240,236,228,"SmoothPlastic",0},
		{"B",1.1,1.2,1.1,0,2.1,-1.7,0,0,0,75,70,75,"SmoothPlastic",0},
		{"B",1.25,0.55,1,0,2.85,-1.6,0,0,0,250,248,240,"SmoothPlastic",0},
		{"B",0.55,0.25,0.3,-0.78,2.3,-1.55,0,0,20,75,70,75,"SmoothPlastic",0},
		{"B",0.55,0.25,0.3,0.78,2.3,-1.55,0,0,-20,75,70,75,"SmoothPlastic",0},
		{"B",0.208,0.26,0.1,-0.27,2.2,-2.28,0,0,0,255,255,255,"SmoothPlastic",0,"Eye"},
		{"B",0.083,0.083,0.06,-0.312,2.252,-2.34,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.208,0.26,0.1,0.27,2.2,-2.28,0,0,0,255,255,255,"SmoothPlastic",0,"Eye"},
		{"B",0.083,0.083,0.06,0.228,2.252,-2.34,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.12,0.16,0.05,-0.27,2.2,-2.32,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.12,0.16,0.05,0.27,2.2,-2.32,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
	},
	{
		{"B",0.65,1.1,0.65,-0.85,0.55,-1.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.69,0.33,0.69,-0.85,0.165,-1.15,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.65,1.1,0.65,-0.85,0.55,1.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.69,0.33,0.69,-0.85,0.165,1.15,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.65,1.1,0.65,0.85,0.55,-1.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.69,0.33,0.69,0.85,0.165,-1.15,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.65,1.1,0.65,0.85,0.55,1.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.69,0.33,0.69,0.85,0.165,1.15,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",2.5,1.9,3.5,0,2,0.1,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.06,0.9,1.1,1.26,2.2,-0.4,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",0.06,1,1.3,-1.26,1.8,0.6,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",1.1,0.06,1,0.3,2.96,0.4,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",0.06,0.6,0.6,1.26,1.6,1.2,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",0.7,0.06,0.7,-0.5,2.96,-0.8,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",1.7,1.6,1.4,0,2.5,-2.2,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",1.72,0.7,0.35,0,2,-2.95,0,0,0,255,175,185,"SmoothPlastic",0},
		{"B",0.16,0.2,0.05,-0.35,2.05,-3.14,0,0,0,160,70,90,"SmoothPlastic",0,"Eye"},
		{"B",0.25,0.5,0.25,-0.6,3.45,-2.2,0,0,20,245,230,190,"SmoothPlastic",0},
		{"B",0.6,0.3,0.2,-1.1,2.95,-2.1,0,0,15,255,255,255,"SmoothPlastic",0},
		{"B",0.16,0.2,0.05,0.35,2.05,-3.14,0,0,0,160,70,90,"SmoothPlastic",0,"Eye"},
		{"B",0.25,0.5,0.25,0.6,3.45,-2.2,0,0,-20,245,230,190,"SmoothPlastic",0},
		{"B",0.6,0.3,0.2,1.1,2.95,-2.1,0,0,-15,255,255,255,"SmoothPlastic",0},
		{"B",0.8,0.35,0.7,0,0.95,0.5,0,0,0,255,175,185,"SmoothPlastic",0},
		{"B",0.256,0.32,0.1,-0.45,2.75,-2.95,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.102,0.102,0.06,-0.501,2.814,-3.01,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.096,0.06,-0.626,2.51,-2.94,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.256,0.32,0.1,0.45,2.75,-2.95,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.102,0.102,0.06,0.399,2.814,-3.01,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.096,0.06,0.626,2.51,-2.94,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.15,1.3,0.15,0,2.2,1.95,15,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.3,0.35,0.3,0,1.5,2.1,0,0,0,40,35,40,"SmoothPlastic",0},
	},
	{
		{"B",0.42,1.2,0.42,-0.65,0.6,-0.95,0,0,0,205,175,130,"SmoothPlastic",0},
		{"B",0.46,0.35,0.46,-0.65,0.175,-0.95,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.42,1.2,0.42,-0.65,0.6,0.95,0,0,0,205,175,130,"SmoothPlastic",0},
		{"B",0.46,0.35,0.46,-0.65,0.175,0.95,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.42,1.2,0.42,0.65,0.6,-0.95,0,0,0,205,175,130,"SmoothPlastic",0},
		{"B",0.46,0.35,0.46,0.65,0.175,-0.95,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.42,1.2,0.42,0.65,0.6,0.95,0,0,0,205,175,130,"SmoothPlastic",0},
		{"B",0.46,0.35,0.46,0.65,0.175,0.95,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",1.9,1.5,2.8,0,1.95,0.1,0,0,0,205,175,130,"SmoothPlastic",0},
		{"B",1,1.2,0.9,0,2.75,-1.4,25,0,0,205,175,130,"SmoothPlastic",0},
		{"B",1.05,1.1,1.3,0,3.2,-1.95,0,0,0,205,175,130,"SmoothPlastic",0},
		{"B",0.75,0.55,0.4,0,2.85,-2.7,0,0,0,225,207,180,"SmoothPlastic",0},
		{"B",0.35,0.6,0.25,0,2.35,-2.5,0,0,0,250,250,245,"SmoothPlastic",0},
		{"B",0.22,0.7,0.22,-0.352,3.992,-1.681,35,0,10,110,95,85,"SmoothPlastic",0},
		{"B",0.2,0.2,0.5,-0.404,4.119,-1.347,35,0,10,110,95,85,"SmoothPlastic",0},
		{"B",0.55,0.2,0.3,-0.75,3.35,-1.8,0,0,25,205,175,130,"SmoothPlastic",0},
		{"B",0.22,0.7,0.22,0.352,3.992,-1.681,35,0,-10,110,95,85,"SmoothPlastic",0},
		{"B",0.2,0.2,0.5,0.404,4.119,-1.347,35,0,-10,110,95,85,"SmoothPlastic",0},
		{"B",0.55,0.2,0.3,0.75,3.35,-1.8,0,0,-25,205,175,130,"SmoothPlastic",0},
		{"B",0.216,0.27,0.1,-0.3,3.3,-2.65,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.086,0.086,0.06,-0.343,3.354,-2.71,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.189,0.081,0.06,-0.449,3.097,-2.64,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.216,0.27,0.1,0.3,3.3,-2.65,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.086,0.086,0.06,0.257,3.354,-2.71,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.189,0.081,0.06,0.449,3.097,-2.64,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.3,0.5,0.25,0,2.75,1.6,-30,0,0,225,207,180,"SmoothPlastic",0},
	},
	{
		{"B",0.5,1.7,0.5,-0.62,0.85,-1.15,0,0,0,250,225,240,"SmoothPlastic",0},
		{"B",0.54,0.35,0.54,-0.62,0.175,-1.15,0,0,0,120,100,140,"SmoothPlastic",0},
		{"B",0.5,1.7,0.5,-0.62,0.85,1.15,0,0,0,250,225,240,"SmoothPlastic",0},
		{"B",0.54,0.35,0.54,-0.62,0.175,1.15,0,0,0,120,100,140,"SmoothPlastic",0},
		{"B",0.5,1.7,0.5,0.62,0.85,-1.15,0,0,0,250,225,240,"SmoothPlastic",0},
		{"B",0.54,0.35,0.54,0.62,0.175,-1.15,0,0,0,120,100,140,"SmoothPlastic",0},
		{"B",0.5,1.7,0.5,0.62,0.85,1.15,0,0,0,250,225,240,"SmoothPlastic",0},
		{"B",0.54,0.35,0.54,0.62,0.175,1.15,0,0,0,120,100,140,"SmoothPlastic",0},
		{"B",1.8,1.7,3.4,0,2.45,0.1,0,0,0,250,225,240,"SmoothPlastic",0},
		{"B",1,1.9,1.1,0,3.4,-1.5,25,0,0,250,225,240,"SmoothPlastic",0},
		{"B",1,1.1,1.8,0,4.25,-2.2,0,0,0,250,225,240,"SmoothPlastic",0},
		{"B",0.95,0.75,0.5,0,4,-3,0,0,0,255,200,220,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,4.3,-1.6,25,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,3.95,-1.27,25,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,3.6,-0.94,25,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,3.25,-0.61,25,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,2.9,-0.28,25,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.5,0.35,0.8,0,4.95,-2.4,0,0,0,150,110,255,"SmoothPlastic",0},
		{"W",0.22,0.5,0.175,-0.35,5,-1.837,-180,0,-180,250,225,240,"SmoothPlastic",0},
		{"W",0.22,0.5,0.175,-0.35,5,-1.663,0,0,0,250,225,240,"SmoothPlastic",0},
		{"W",0.22,0.5,0.175,0.35,5,-1.837,-180,0,-180,250,225,240,"SmoothPlastic",0},
		{"W",0.22,0.5,0.175,0.35,5,-1.663,0,0,0,250,225,240,"SmoothPlastic",0},
		{"B",0.45,0.5,0.45,0,3,1.85,0,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.396,0.44,0.45,0,2.831,2.213,-25,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.342,0.38,0.45,0,2.525,2.47,-50,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.288,0.32,0.45,0,2.138,2.573,-75,0,0,150,110,255,"SmoothPlastic",0},
		{"B",0.18,0.7,0.18,0,5.05,-2.9,-20,0,0,255,220,90,"Neon",0},
		{"B",0.224,0.28,0.1,-0.3,4.45,-3.14,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,-0.345,4.506,-3.2,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.196,0.084,0.06,-0.454,4.24,-3.13,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.224,0.28,0.1,0.3,4.45,-3.14,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,0.255,4.506,-3.2,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.196,0.084,0.06,0.454,4.24,-3.13,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
	},
	{
		{"B",0.38,0.8,0.38,-0.5,0.4,-0.8,0,0,0,50,35,35,"SmoothPlastic",0},
		{"B",0.38,0.8,0.38,-0.5,0.4,0.8,0,0,0,50,35,35,"SmoothPlastic",0},
		{"B",0.38,0.8,0.38,0.5,0.4,-0.8,0,0,0,50,35,35,"SmoothPlastic",0},
		{"B",0.38,0.8,0.38,0.5,0.4,0.8,0,0,0,50,35,35,"SmoothPlastic",0},
		{"B",1.4,1.2,2.4,0,1.35,0.1,0,0,0,250,130,40,"SmoothPlastic",0},
		{"B",1,0.9,0.5,0,1.3,-1,0,0,0,255,245,235,"SmoothPlastic",0},
		{"B",1.5,1.2,1.2,0,2.1,-1.45,0,0,0,250,130,40,"SmoothPlastic",0},
		{"B",0.8,0.55,0.7,0,1.8,-2.3,0,0,0,255,245,235,"SmoothPlastic",0},
		{"B",0.28,0.24,0.16,0,1.98,-2.7,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"W",0.22,0.75,0.275,-0.45,3.025,-1.537,-180,0,-180,250,130,40,"SmoothPlastic",0},
		{"W",0.22,0.75,0.275,-0.45,3.025,-1.262,0,0,0,250,130,40,"SmoothPlastic",0},
		{"W",0.24,0.45,0.138,-0.45,2.89,-1.489,-180,0,-180,255,245,235,"SmoothPlastic",0},
		{"W",0.22,0.75,0.275,0.45,3.025,-1.537,-180,0,-180,250,130,40,"SmoothPlastic",0},
		{"W",0.22,0.75,0.275,0.45,3.025,-1.262,0,0,0,250,130,40,"SmoothPlastic",0},
		{"W",0.24,0.45,0.138,0.45,2.89,-1.489,-180,0,-180,255,245,235,"SmoothPlastic",0},
		{"B",0.8,0.8,1.4,0,1.356,1.741,35,0,0,250,130,40,"SmoothPlastic",0},
		{"B",0.85,0.85,0.5,0,0.868,2.438,35,0,0,255,245,235,"SmoothPlastic",0},
		{"B",0.216,0.27,0.1,-0.38,2.25,-2.09,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.086,0.086,0.06,-0.423,2.304,-2.15,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.189,0.081,0.06,-0.528,2.047,-2.08,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.216,0.27,0.1,0.38,2.25,-2.09,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.086,0.086,0.06,0.337,2.304,-2.15,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.189,0.081,0.06,0.528,2.047,-2.08,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
	},
	{
		{"B",0.4,0.7,0.4,-0.5,0.35,-0.75,0,0,0,45,45,55,"SmoothPlastic",0},
		{"B",0.4,0.7,0.4,-0.5,0.35,0.75,0,0,0,45,45,55,"SmoothPlastic",0},
		{"B",0.4,0.7,0.4,0.5,0.35,-0.75,0,0,0,45,45,55,"SmoothPlastic",0},
		{"B",0.4,0.7,0.4,0.5,0.35,0.75,0,0,0,45,45,55,"SmoothPlastic",0},
		{"B",1.5,1.3,2.3,0,1.35,0.1,0,0,0,150,150,160,"SmoothPlastic",0},
		{"B",1.6,1.3,1.25,0,2.1,-1.45,0,0,0,150,150,160,"SmoothPlastic",0},
		{"B",1.62,0.45,0.1,0,2.2,-2.08,0,0,0,45,45,55,"SmoothPlastic",0},
		{"B",0.75,0.45,0.6,0,1.75,-2.25,0,0,0,240,240,240,"SmoothPlastic",0},
		{"B",0.26,0.22,0.12,0,1.92,-2.58,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"W",0.22,0.55,0.25,-0.5,2.975,-1.525,-180,0,-180,150,150,160,"SmoothPlastic",0},
		{"W",0.22,0.55,0.25,-0.5,2.975,-1.275,0,0,0,150,150,160,"SmoothPlastic",0},
		{"W",0.24,0.33,0.125,-0.5,2.876,-1.482,-180,0,-180,240,240,240,"SmoothPlastic",0},
		{"W",0.22,0.55,0.25,0.5,2.975,-1.525,-180,0,-180,150,150,160,"SmoothPlastic",0},
		{"W",0.22,0.55,0.25,0.5,2.975,-1.275,0,0,0,150,150,160,"SmoothPlastic",0},
		{"W",0.24,0.33,0.125,0.5,2.876,-1.482,-180,0,-180,240,240,240,"SmoothPlastic",0},
		{"B",0.75,0.75,0.32,0,1.75,1.45,0,0,0,150,150,160,"SmoothPlastic",0},
		{"B",0.66,0.66,0.32,0,1.819,1.773,12,0,0,45,45,55,"SmoothPlastic",0},
		{"B",0.57,0.57,0.32,0,1.953,2.074,24,0,0,150,150,160,"SmoothPlastic",0},
		{"B",0.48,0.48,0.32,0,2.147,2.341,36,0,0,45,45,55,"SmoothPlastic",0},
		{"B",0.39,0.39,0.32,0,2.392,2.562,48,0,0,150,150,160,"SmoothPlastic",0},
		{"B",0.3,0.3,0.32,0,2.678,2.727,60,0,0,45,45,55,"SmoothPlastic",0},
		{"B",0.216,0.27,0.1,-0.38,2.2,-2.16,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.086,0.086,0.06,-0.423,2.254,-2.22,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.216,0.27,0.1,0.38,2.2,-2.16,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.086,0.086,0.06,0.337,2.254,-2.22,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.1,0.1,0.05,-0.38,2.2,-2.2,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.1,0.1,0.05,0.38,2.2,-2.2,0,0,0,255,255,255,"Neon",0,"Eye"},
	},
	{
		{"B",0.38,1.9,0.38,-0.55,0.95,-1,0,0,0,185,120,70,"SmoothPlastic",0},
		{"B",0.42,0.35,0.42,-0.55,0.175,-1,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.38,1.9,0.38,-0.55,0.95,1,0,0,0,185,120,70,"SmoothPlastic",0},
		{"B",0.42,0.35,0.42,-0.55,0.175,1,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.38,1.9,0.38,0.55,0.95,-1,0,0,0,185,120,70,"SmoothPlastic",0},
		{"B",0.42,0.35,0.42,0.55,0.175,-1,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",0.38,1.9,0.38,0.55,0.95,1,0,0,0,185,120,70,"SmoothPlastic",0},
		{"B",0.42,0.35,0.42,0.55,0.175,1,0,0,0,70,55,50,"SmoothPlastic",0},
		{"B",1.6,1.4,3,0,2.55,0.1,0,0,0,185,120,70,"SmoothPlastic",0},
		{"B",0.06,0.22,0.22,0.81,2.75,-0.7,0,0,0,250,240,225,"SmoothPlastic",0},
		{"B",0.06,0.22,0.22,0.81,2.75,0.4,0,0,0,250,240,225,"SmoothPlastic",0},
		{"B",0.06,0.22,0.22,-0.81,2.75,-0.2,0,0,0,250,240,225,"SmoothPlastic",0},
		{"B",0.06,0.22,0.22,-0.81,2.75,0.9,0,0,0,250,240,225,"SmoothPlastic",0},
		{"B",0.22,0.06,0.22,0.4,3.26,-0.3,0,0,0,250,240,225,"SmoothPlastic",0},
		{"B",0.22,0.06,0.22,-0.3,3.26,0.8,0,0,0,250,240,225,"SmoothPlastic",0},
		{"B",0.8,1.6,0.8,0,3.55,-1.35,20,0,0,185,120,70,"SmoothPlastic",0},
		{"B",1,1,1.4,0,4.35,-1.9,0,0,0,185,120,70,"SmoothPlastic",0},
		{"B",0.7,0.55,0.4,0,4.15,-2.6,0,0,0,213,174,144,"SmoothPlastic",0},
		{"B",0.24,0.2,0.08,0,4.32,-2.82,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.6,0.22,0.35,-0.75,4.75,-1.7,0,0,25,185,120,70,"SmoothPlastic",0},
		{"B",0.16,1.3,0.16,-0.522,5.461,-1.85,0,0,20,240,220,170,"SmoothPlastic",0},
		{"B",0.16,0.6,0.16,-0.924,5.687,-1.95,0,0,65,240,220,170,"SmoothPlastic",0},
		{"B",0.16,0.5,0.16,-0.621,6.17,-1.7,28.48,9.85,-12.5,240,220,170,"SmoothPlastic",0},
		{"B",0.6,0.22,0.35,0.75,4.75,-1.7,0,0,-25,185,120,70,"SmoothPlastic",0},
		{"B",0.16,1.3,0.16,0.522,5.461,-1.85,0,0,-20,240,220,170,"SmoothPlastic",0},
		{"B",0.16,0.6,0.16,0.924,5.687,-1.95,0,0,-65,240,220,170,"SmoothPlastic",0},
		{"B",0.16,0.5,0.16,0.621,6.17,-1.7,28.48,-9.85,12.5,240,220,170,"SmoothPlastic",0},
		{"B",0.4,0.4,0.3,0,3,1.7,0,0,0,250,240,225,"SmoothPlastic",0},
		{"B",0.208,0.26,0.1,-0.3,4.55,-2.64,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.083,0.083,0.06,-0.342,4.602,-2.7,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.182,0.078,0.06,-0.443,4.355,-2.63,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.208,0.26,0.1,0.3,4.55,-2.64,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.083,0.083,0.06,0.258,4.602,-2.7,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.182,0.078,0.06,0.443,4.355,-2.63,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
	},
	{
		{"B",0.42,1,0.42,-0.55,0.5,-0.85,0,0,0,245,245,250,"SmoothPlastic",0},
		{"B",0.42,1,0.42,-0.55,0.5,0.85,0,0,0,245,245,250,"SmoothPlastic",0},
		{"B",0.42,1,0.42,0.55,0.5,-0.85,0,0,0,245,245,250,"SmoothPlastic",0},
		{"B",0.42,1,0.42,0.55,0.5,0.85,0,0,0,245,245,250,"SmoothPlastic",0},
		{"B",1.5,1.3,2.6,0,1.65,0.1,0,0,0,115,125,145,"SmoothPlastic",0},
		{"B",1.3,0.5,2.4,0,1,0.1,0,0,0,245,245,250,"SmoothPlastic",0},
		{"B",1.6,1.4,1.3,0,2.45,-1.55,0,0,0,115,125,145,"SmoothPlastic",0},
		{"B",1,1,0.1,0,2.3,-2.22,0,0,0,245,245,250,"SmoothPlastic",0},
		{"B",0.85,0.55,0.65,0,2,-2.45,0,0,0,245,245,250,"SmoothPlastic",0},
		{"B",0.3,0.25,0.14,0,2.2,-2.8,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"W",0.22,0.7,0.275,-0.5,3.45,-1.637,-180,0,-180,115,125,145,"SmoothPlastic",0},
		{"W",0.22,0.7,0.275,-0.5,3.45,-1.363,0,0,0,115,125,145,"SmoothPlastic",0},
		{"W",0.24,0.42,0.138,-0.5,3.324,-1.589,-180,0,-180,245,245,250,"SmoothPlastic",0},
		{"W",0.22,0.7,0.275,0.5,3.45,-1.637,-180,0,-180,115,125,145,"SmoothPlastic",0},
		{"W",0.22,0.7,0.275,0.5,3.45,-1.363,0,0,0,115,125,145,"SmoothPlastic",0},
		{"W",0.24,0.42,0.138,0.5,3.324,-1.589,-180,0,-180,245,245,250,"SmoothPlastic",0},
		{"B",0.5,0.5,0.4,0,2.3,1.45,0,0,0,115,125,145,"SmoothPlastic",0},
		{"B",0.44,0.44,0.4,0,2.544,1.741,40,0,0,115,125,145,"SmoothPlastic",0},
		{"B",0.38,0.38,0.4,0,2.918,1.807,80,0,0,245,245,250,"SmoothPlastic",0},
		{"B",0.32,0.32,0.4,0,3.248,1.617,120,0,0,245,245,250,"SmoothPlastic",0},
		{"B",0.224,0.28,0.1,-0.38,2.55,-2.31,0,0,0,70,160,255,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,-0.425,2.606,-2.37,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.196,0.084,0.06,-0.534,2.34,-2.3,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.224,0.28,0.1,0.38,2.55,-2.31,0,0,0,70,160,255,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,0.335,2.606,-2.37,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.196,0.084,0.06,0.534,2.34,-2.3,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
	},
	{
		{"B",0.55,0.18,0.7,-0.4,0.09,-0.15,0,0,0,255,150,30,"SmoothPlastic",0},
		{"B",0.2,1.3,0.6,-0.95,1.6,0.1,0,0,-12,40,45,60,"SmoothPlastic",0},
		{"B",0.55,0.18,0.7,0.4,0.09,-0.15,0,0,0,255,150,30,"SmoothPlastic",0},
		{"B",0.2,1.3,0.6,0.95,1.6,0.1,0,0,12,40,45,60,"SmoothPlastic",0},
		{"B",1.6,2.2,1.4,0,1.3,0,0,0,0,40,45,60,"SmoothPlastic",0},
		{"B",1.2,1.7,0.1,0,1.15,-0.72,0,0,0,250,250,250,"SmoothPlastic",0},
		{"B",1.4,1.1,1.3,0,2.85,-0.05,0,0,0,40,45,60,"SmoothPlastic",0},
		{"B",1,0.65,0.1,0,2.75,-0.71,0,0,0,250,250,250,"SmoothPlastic",0},
		{"B",0.45,0.25,0.45,0,2.65,-0.92,0,0,0,255,150,30,"SmoothPlastic",0},
		{"B",0.192,0.24,0.1,-0.26,2.95,-0.81,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.077,0.077,0.06,-0.298,2.998,-0.87,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.168,0.072,0.06,-0.392,2.77,-0.8,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.192,0.24,0.1,0.26,2.95,-0.81,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.077,0.077,0.06,0.222,2.998,-0.87,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.168,0.072,0.06,0.392,2.77,-0.8,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
	},
	{
		{"B",0.85,1.1,0.85,-0.95,0.55,-1.2,0,0,0,245,245,240,"SmoothPlastic",0},
		{"B",0.85,1.1,0.85,-0.95,0.55,1.2,0,0,0,245,245,240,"SmoothPlastic",0},
		{"B",0.85,1.1,0.85,0.95,0.55,-1.2,0,0,0,245,245,240,"SmoothPlastic",0},
		{"B",0.85,1.1,0.85,0.95,0.55,1.2,0,0,0,245,245,240,"SmoothPlastic",0},
		{"B",2.7,2.2,3.6,0,2.1,0.1,0,0,0,245,245,240,"SmoothPlastic",0},
		{"B",2,1.8,1.6,0,2.75,-2.25,0,0,0,245,245,240,"SmoothPlastic",0},
		{"B",1,0.75,0.6,0,2.35,-3.25,0,0,0,225,221,212,"SmoothPlastic",0},
		{"B",0.4,0.3,0.14,0,2.6,-3.58,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.5,0.5,0.3,-0.75,3.8,-2.1,0,0,0,245,245,240,"SmoothPlastic",0},
		{"B",0.3,0.3,0.06,-0.75,3.8,-2.28,0,0,0,60,60,70,"SmoothPlastic",0},
		{"B",0.5,0.5,0.3,0.75,3.8,-2.1,0,0,0,245,245,240,"SmoothPlastic",0},
		{"B",0.3,0.3,0.06,0.75,3.8,-2.28,0,0,0,60,60,70,"SmoothPlastic",0},
		{"B",0.24,0.3,0.1,-0.5,3.1,-3.09,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.096,0.096,0.06,-0.548,3.16,-3.15,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.21,0.09,0.06,-0.665,2.875,-3.08,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.24,0.3,0.1,0.5,3.1,-3.09,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.096,0.096,0.06,0.452,3.16,-3.15,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.21,0.09,0.06,0.665,2.875,-3.08,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
	},
	{
		{"B",0.5,1.7,0.5,-0.62,0.85,-1.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.54,0.35,0.54,-0.62,0.175,-1.15,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",0.5,1.7,0.5,-0.62,0.85,1.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.54,0.35,0.54,-0.62,0.175,1.15,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",0.5,1.7,0.5,0.62,0.85,-1.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.54,0.35,0.54,0.62,0.175,-1.15,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",0.5,1.7,0.5,0.62,0.85,1.15,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.54,0.35,0.54,0.62,0.175,1.15,0,0,0,40,35,40,"SmoothPlastic",0},
		{"B",1.8,1.7,3.4,0,2.45,0.1,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",1,1.9,1.1,0,3.4,-1.5,25,0,0,255,255,255,"SmoothPlastic",0},
		{"B",1,1.1,1.8,0,4.25,-2.2,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.95,0.75,0.5,0,4,-3,0,0,0,94,90,94,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,4.3,-1.6,25,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,3.95,-1.27,25,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,3.6,-0.94,25,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,3.25,-0.61,25,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.3,0.5,0.5,0,2.9,-0.28,25,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.5,0.35,0.8,0,4.95,-2.4,0,0,0,35,30,35,"SmoothPlastic",0},
		{"W",0.22,0.5,0.175,-0.35,5,-1.837,-180,0,-180,255,255,255,"SmoothPlastic",0},
		{"W",0.22,0.5,0.175,-0.35,5,-1.663,0,0,0,255,255,255,"SmoothPlastic",0},
		{"W",0.22,0.5,0.175,0.35,5,-1.837,-180,0,-180,255,255,255,"SmoothPlastic",0},
		{"W",0.22,0.5,0.175,0.35,5,-1.663,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.45,0.5,0.45,0,3,1.85,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.396,0.44,0.45,0,2.831,2.213,-25,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.342,0.38,0.45,0,2.525,2.47,-50,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.288,0.32,0.45,0,2.138,2.573,-75,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,-0.92,2.45,-1.3,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,0.92,2.45,-1.3,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",1.3,0.06,0.18,0,3.31,-1.3,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,-0.92,2.45,-0.8,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,0.92,2.45,-0.8,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",1.3,0.06,0.18,0,3.31,-0.8,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,-0.92,2.45,-0.3,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,0.92,2.45,-0.3,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",1.3,0.06,0.18,0,3.31,-0.3,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,-0.92,2.45,0.2,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,0.92,2.45,0.2,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",1.3,0.06,0.18,0,3.31,0.2,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,-0.92,2.45,0.7,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,0.92,2.45,0.7,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",1.3,0.06,0.18,0,3.31,0.7,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,-0.92,2.45,1.2,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.06,1.5,0.18,0.92,2.45,1.2,12,0,0,35,30,35,"SmoothPlastic",0},
		{"B",1.3,0.06,0.18,0,3.31,1.2,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.53,0.14,0.53,-0.62,1.2,-1.15,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.53,0.14,0.53,-0.62,1.2,1.15,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.53,0.14,0.53,-0.62,0.7,-1.15,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.53,0.14,0.53,-0.62,0.7,1.15,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.53,0.14,0.53,0.62,1.2,-1.15,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.53,0.14,0.53,0.62,1.2,1.15,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.53,0.14,0.53,0.62,0.7,-1.15,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.53,0.14,0.53,0.62,0.7,1.15,0,0,0,35,30,35,"SmoothPlastic",0},
		{"B",0.224,0.28,0.1,-0.3,4.45,-3.14,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,-0.345,4.506,-3.2,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.196,0.084,0.06,-0.454,4.24,-3.13,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.224,0.28,0.1,0.3,4.45,-3.14,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,0.255,4.506,-3.2,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.196,0.084,0.06,0.454,4.24,-3.13,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
	},
	{
		{"B",0.55,1.1,0.55,-0.7,0.55,-1,0,0,0,240,185,80,"SmoothPlastic",0},
		{"B",0.55,1.1,0.55,-0.7,0.55,1,0,0,0,240,185,80,"SmoothPlastic",0},
		{"B",0.55,1.1,0.55,0.7,0.55,-1,0,0,0,240,185,80,"SmoothPlastic",0},
		{"B",0.55,1.1,0.55,0.7,0.55,1,0,0,0,240,185,80,"SmoothPlastic",0},
		{"B",1.9,1.6,3,0,1.9,0.1,0,0,0,240,185,80,"SmoothPlastic",0},
		{"B",2.5,2.4,1.3,0,2.8,-1.55,0,0,0,190,95,40,"SmoothPlastic",0},
		{"B",0.7,0.7,1,-1.2,3.9,-1.55,0,0,0,175,82,35,"SmoothPlastic",0},
		{"B",0.7,0.7,1,1.2,3.9,-1.55,0,0,0,175,82,35,"SmoothPlastic",0},
		{"B",0.7,0.7,1,-1.35,1.8,-1.55,0,0,0,175,82,35,"SmoothPlastic",0},
		{"B",0.7,0.7,1,1.35,1.8,-1.55,0,0,0,175,82,35,"SmoothPlastic",0},
		{"B",0.7,0.7,1,0,4.1,-1.55,0,0,0,175,82,35,"SmoothPlastic",0},
		{"B",1.6,1.5,1,0,2.75,-2.4,0,0,0,240,185,80,"SmoothPlastic",0},
		{"B",0.9,0.55,0.4,0,2.3,-2.95,0,0,0,248,220,168,"SmoothPlastic",0},
		{"B",0.34,0.24,0.1,0,2.6,-3.1,0,0,0,120,60,50,"SmoothPlastic",0,"Eye"},
		{"B",0.24,0.3,0.1,-0.38,3,-2.95,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.096,0.096,0.06,-0.428,3.06,-3.01,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.24,0.3,0.1,0.38,3,-2.95,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.096,0.096,0.06,0.332,3.06,-3.01,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.22,0.22,0.45,0,2.3,1.75,0,0,0,240,185,80,"SmoothPlastic",0},
		{"B",0.194,0.194,0.45,0,2.156,2.145,-20,0,0,240,185,80,"SmoothPlastic",0},
		{"B",0.167,0.167,0.45,0,1.886,2.466,-40,0,0,240,185,80,"SmoothPlastic",0},
		{"B",0.141,0.141,0.45,0,1.523,2.676,-60,0,0,240,185,80,"SmoothPlastic",0},
		{"B",0.5,0.5,0.5,0,1.45,3.25,0,0,0,190,95,40,"SmoothPlastic",0},
	},
	{
		{"B",0.45,3.2,0.45,-0.55,1.6,-0.95,0,0,0,250,205,80,"SmoothPlastic",0},
		{"B",0.49,0.35,0.49,-0.55,0.175,-0.95,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.45,3.2,0.45,-0.55,1.6,0.95,0,0,0,250,205,80,"SmoothPlastic",0},
		{"B",0.49,0.35,0.49,-0.55,0.175,0.95,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.45,3.2,0.45,0.55,1.6,-0.95,0,0,0,250,205,80,"SmoothPlastic",0},
		{"B",0.49,0.35,0.49,0.55,0.175,-0.95,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.45,3.2,0.45,0.55,1.6,0.95,0,0,0,250,205,80,"SmoothPlastic",0},
		{"B",0.49,0.35,0.49,0.55,0.175,0.95,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",1.6,1.5,2.8,0,3.95,0.1,0,0,0,250,205,80,"SmoothPlastic",0},
		{"B",0.06,0.42,0.42,0.81,4,-0.6,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.06,0.42,0.42,0.81,3.7,0.6,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.06,0.42,0.42,-0.81,4.1,-0.1,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.06,0.42,0.42,-0.81,3.7,0.9,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.06,0.42,0.42,0.81,4.3,0.1,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.06,0.42,0.42,-0.81,4.3,-0.9,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.5,0.06,0.5,0.3,4.71,0.2,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.5,0.06,0.5,-0.3,4.71,-0.5,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.7,5.2,0.7,0,6.811,-0.126,22,0,0,250,205,80,"SmoothPlastic",0},
		{"B",0.74,0.35,0.35,0,5.187,-0.912,22,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.74,0.35,0.35,0,6.209,-0.24,22,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.74,0.35,0.35,0,7.412,-0.013,22,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.74,0.35,0.35,0,8.435,0.66,22,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.2,4.6,0.4,0,6.642,0.291,22,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.9,0.9,1.6,0,9.4,-3.3,0,0,0,250,205,80,"SmoothPlastic",0},
		{"B",0.7,0.55,0.4,0,9.2,-4.2,0,0,0,238,190,104,"SmoothPlastic",0},
		{"B",0.14,0.5,0.14,-0.25,10.1,-3,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.24,0.24,0.24,-0.25,10.4,-3,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.45,0.18,0.25,-0.6,9.7,-2.9,0,0,20,250,205,80,"SmoothPlastic",0},
		{"B",0.14,0.5,0.14,0.25,10.1,-3,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.24,0.24,0.24,0.25,10.4,-3,0,0,0,170,100,45,"SmoothPlastic",0},
		{"B",0.45,0.18,0.25,0.6,9.7,-2.9,0,0,-20,250,205,80,"SmoothPlastic",0},
		{"B",0.192,0.24,0.1,-0.28,9.6,-4.14,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.077,0.077,0.06,-0.318,9.648,-4.2,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.168,0.072,0.06,-0.412,9.42,-4.13,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.192,0.24,0.1,0.28,9.6,-4.14,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.077,0.077,0.06,0.242,9.648,-4.2,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.168,0.072,0.06,0.412,9.42,-4.13,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.18,1.2,0.18,0,3.6,1.6,15,0,0,250,205,80,"SmoothPlastic",0},
	},
	{
		{"B",0.8,1,0.8,-0.85,0.5,-1,0,0,0,40,40,45,"SmoothPlastic",0},
		{"B",0.8,1,0.8,-0.85,0.5,1,0,0,0,40,40,45,"SmoothPlastic",0},
		{"B",0.8,1,0.8,0.85,0.5,-1,0,0,0,40,40,45,"SmoothPlastic",0},
		{"B",0.8,1,0.8,0.85,0.5,1,0,0,0,40,40,45,"SmoothPlastic",0},
		{"B",2.4,2,3,0,1.9,0.1,0,0,0,250,250,250,"SmoothPlastic",0},
		{"B",2.46,1.2,0.9,0,2.2,-0.8,0,0,0,40,40,45,"SmoothPlastic",0},
		{"B",2,1.8,1.6,0,2.75,-2,0,0,0,250,250,250,"SmoothPlastic",0},
		{"B",0.6,0.6,0.35,-0.85,3.8,-1.8,0,0,0,40,40,45,"SmoothPlastic",0},
		{"B",0.6,0.7,0.08,-0.45,2.85,-2.81,0,0,20,40,40,45,"SmoothPlastic",0,"Eye"},
		{"B",0.6,0.6,0.35,0.85,3.8,-1.8,0,0,0,40,40,45,"SmoothPlastic",0},
		{"B",0.6,0.7,0.08,0.45,2.85,-2.81,0,0,-20,40,40,45,"SmoothPlastic",0,"Eye"},
		{"B",0.9,0.6,0.4,0,2.25,-2.95,0,0,0,250,250,250,"SmoothPlastic",0},
		{"B",0.34,0.24,0.1,0,2.45,-3.17,0,0,0,40,40,45,"SmoothPlastic",0,"Eye"},
		{"B",0.192,0.24,0.1,-0.45,2.85,-2.88,0,0,0,255,255,255,"SmoothPlastic",0,"Eye"},
		{"B",0.077,0.077,0.06,-0.488,2.898,-2.94,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.168,0.072,0.06,-0.582,2.67,-2.87,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.192,0.24,0.1,0.45,2.85,-2.88,0,0,0,255,255,255,"SmoothPlastic",0,"Eye"},
		{"B",0.077,0.077,0.06,0.412,2.898,-2.94,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.168,0.072,0.06,0.582,2.67,-2.87,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.12,0.14,0.05,-0.45,2.85,-2.92,0,0,0,40,40,45,"SmoothPlastic",0,"Eye"},
		{"B",0.12,0.14,0.05,0.45,2.85,-2.92,0,0,0,40,40,45,"SmoothPlastic",0,"Eye"},
		{"B",0.2,1.6,0.2,1.25,2.2,-2.5,10,0,-15,110,190,80,"SmoothPlastic",0},
		{"B",0.5,0.12,0.25,1.45,2.6,-2.6,0,0,30,120,210,90,"SmoothPlastic",0},
		{"B",0.5,0.12,0.25,1.45,3,-2.6,0,0,30,120,210,90,"SmoothPlastic",0},
	},
	{
		{"B",0.55,1.1,0.55,-0.7,0.55,-1.05,0,0,0,255,140,30,"SmoothPlastic",0},
		{"B",0.55,1.1,0.55,-0.7,0.55,1.05,0,0,0,255,140,30,"SmoothPlastic",0},
		{"B",0.55,1.1,0.55,0.7,0.55,-1.05,0,0,0,255,140,30,"SmoothPlastic",0},
		{"B",0.55,1.1,0.55,0.7,0.55,1.05,0,0,0,255,140,30,"SmoothPlastic",0},
		{"B",1.8,1.5,3.1,0,1.85,0.1,0,0,0,255,140,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,-0.92,1.95,-0.983,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,0.92,1.95,-0.983,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",1.26,0.06,0.2,0,2.62,-0.983,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,-0.92,1.95,-0.55,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,0.92,1.95,-0.55,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",1.26,0.06,0.2,0,2.62,-0.55,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,-0.92,1.95,-0.117,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,0.92,1.95,-0.117,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",1.26,0.06,0.2,0,2.62,-0.117,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,-0.92,1.95,0.317,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,0.92,1.95,0.317,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",1.26,0.06,0.2,0,2.62,0.317,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,-0.92,1.95,0.75,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,0.92,1.95,0.75,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",1.26,0.06,0.2,0,2.62,0.75,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,-0.92,1.95,1.183,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.06,1.1,0.2,0.92,1.95,1.183,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",1.26,0.06,0.2,0,2.62,1.183,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",1.7,1.5,1.3,0,2.5,-1.9,0,0,0,255,140,30,"SmoothPlastic",0},
		{"B",0.1,0.18,0.7,-0.86,2.6,-1.9,0,0,0,40,30,30,"SmoothPlastic",0},
		{"W",0.22,0.45,0.225,-0.55,3.475,-1.963,-180,0,-180,255,140,30,"SmoothPlastic",0},
		{"W",0.22,0.45,0.225,-0.55,3.475,-1.738,0,0,0,255,140,30,"SmoothPlastic",0},
		{"W",0.24,0.27,0.113,-0.55,3.394,-1.926,-180,0,-180,255,250,240,"SmoothPlastic",0},
		{"B",0.1,0.18,0.7,0.86,2.6,-1.9,0,0,0,40,30,30,"SmoothPlastic",0},
		{"W",0.22,0.45,0.225,0.55,3.475,-1.963,-180,0,-180,255,140,30,"SmoothPlastic",0},
		{"W",0.22,0.45,0.225,0.55,3.475,-1.738,0,0,0,255,140,30,"SmoothPlastic",0},
		{"W",0.24,0.27,0.113,0.55,3.394,-1.926,-180,0,-180,255,250,240,"SmoothPlastic",0},
		{"B",0.9,0.55,0.45,0,2.1,-2.7,0,0,0,255,250,240,"SmoothPlastic",0},
		{"B",0.3,0.22,0.1,0,2.35,-2.95,0,0,0,230,110,120,"SmoothPlastic",0,"Eye"},
		{"B",0.12,0.35,0.06,-0.3,3.05,-2.58,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.12,0.35,0.06,0,3.05,-2.58,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.12,0.35,0.06,0.3,3.05,-2.58,0,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.224,0.28,0.1,-0.42,2.7,-2.59,0,0,0,60,180,70,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,-0.465,2.756,-2.65,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.28,0.1,0.42,2.7,-2.59,0,0,0,60,180,70,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,0.375,2.756,-2.65,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.24,0.24,0.45,0,2.3,1.75,0,0,0,255,140,30,"SmoothPlastic",0},
		{"B",0.211,0.211,0.45,0,2.191,2.156,-15,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.182,0.182,0.45,0,1.981,2.519,-30,0,0,255,140,30,"SmoothPlastic",0},
		{"B",0.154,0.154,0.45,0,1.684,2.816,-45,0,0,40,30,30,"SmoothPlastic",0},
		{"B",0.125,0.125,0.45,0,1.321,3.026,-60,0,0,255,140,30,"SmoothPlastic",0},
	},
	{
		{"B",1,1.8,1,-1.05,0.9,-1.3,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",1.04,0.35,1.04,-1.05,0.175,-1.3,0,0,0,220,220,220,"SmoothPlastic",0},
		{"B",1,1.8,1,-1.05,0.9,1.3,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",1.04,0.35,1.04,-1.05,0.175,1.3,0,0,0,220,220,220,"SmoothPlastic",0},
		{"B",1,1.8,1,1.05,0.9,-1.3,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",1.04,0.35,1.04,1.05,0.175,-1.3,0,0,0,220,220,220,"SmoothPlastic",0},
		{"B",1,1.8,1,1.05,0.9,1.3,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",1.04,0.35,1.04,1.05,0.175,1.3,0,0,0,220,220,220,"SmoothPlastic",0},
		{"B",3.1,2.6,4,0,3.1,0.1,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",2.3,2.2,1.8,0,3.6,-2.5,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",0.25,2.2,1.8,-1.6,3.6,-2.2,0,-25,0,191,170,187,"SmoothPlastic",0},
		{"B",0.22,0.22,1,-0.6,2.75,-3.6,-25,0,0,250,245,230,"SmoothPlastic",0},
		{"B",0.25,2.2,1.8,1.6,3.6,-2.2,0,25,0,191,170,187,"SmoothPlastic",0},
		{"B",0.22,0.22,1,0.6,2.75,-3.6,-25,0,0,250,245,230,"SmoothPlastic",0},
		{"B",0.75,0.6,0.75,0,3.2,-3.45,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",0.68,0.6,0.68,0,2.7,-3.57,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",0.61,0.6,0.61,0,2.2,-3.69,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",0.54,0.6,0.54,0,1.7,-3.81,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",0.47,0.6,0.47,0,1.2,-3.93,0,0,0,165,170,185,"SmoothPlastic",0},
		{"B",0.24,0.3,0.1,-0.65,4,-3.44,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.096,0.096,0.06,-0.698,4.06,-3.5,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.21,0.09,0.06,-0.815,3.775,-3.43,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.24,0.3,0.1,0.65,4,-3.44,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.096,0.096,0.06,0.602,4.06,-3.5,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.21,0.09,0.06,0.815,3.775,-3.43,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.15,1.2,0.15,0,3.4,2.2,20,0,0,165,170,185,"SmoothPlastic",0},
	},
	{
		{"B",0.7,1.1,0.9,-0.6,1.75,0.25,0,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.5,1.2,0.5,-0.6,0.6,0.35,0,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.6,0.25,0.9,-0.6,0.12,0.1,0,0,0,88,160,72,"SmoothPlastic",0},
		{"B",0.22,0.55,0.22,-0.5,2.25,-1,-40,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.7,1.1,0.9,0.6,1.75,0.25,0,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.5,1.2,0.5,0.6,0.6,0.35,0,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.6,0.25,0.9,0.6,0.12,0.1,0,0,0,88,160,72,"SmoothPlastic",0},
		{"B",0.22,0.55,0.22,0.5,2.25,-1,-40,0,0,110,200,90,"SmoothPlastic",0},
		{"B",1.5,1.5,2.4,0,2.55,0.1,-12,0,0,110,200,90,"SmoothPlastic",0},
		{"B",1.1,1,1.8,0,2.3,-0.1,-12,0,0,230,240,150,"SmoothPlastic",0},
		{"B",1,1.3,0.9,0,3.25,-1.05,-20,0,0,110,200,90,"SmoothPlastic",0},
		{"B",1.35,1.05,1.9,0,3.85,-1.7,0,0,0,110,200,90,"SmoothPlastic",0},
		{"B",1.15,0.4,1.6,0,3.15,-1.8,0,0,0,97,176,79,"SmoothPlastic",0},
		{"B",1,0.25,1.4,0,3.38,-1.9,0,0,0,200,60,70,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,-0.45,3.45,-2.55,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,-0.45,3.3,-2.5,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,-0.23,3.45,-2.55,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,-0.23,3.3,-2.5,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,-0.01,3.45,-2.55,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,-0.01,3.3,-2.5,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,0.21,3.45,-2.55,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,0.21,3.3,-2.5,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,0.43,3.45,-2.55,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.14,0.22,0.14,0.43,3.3,-2.5,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.16,0.22,0.14,0.55,3.25,-1.9,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.16,0.22,0.14,-0.55,3.25,-1.9,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.16,0.22,0.14,0.55,3.25,-2.2,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.16,0.22,0.14,-0.55,3.25,-2.2,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.16,0.22,0.14,0.55,3.25,-2.5,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.16,0.22,0.14,-0.55,3.25,-2.5,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.224,0.28,0.1,-0.4,4.15,-2.69,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,-0.445,4.206,-2.75,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.196,0.084,0.06,-0.554,3.94,-2.68,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.224,0.28,0.1,0.4,4.15,-2.69,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.09,0.09,0.06,0.355,4.206,-2.75,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.196,0.084,0.06,0.554,3.94,-2.68,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.18,0.3,0.4,0,4.1,-0.6,0,0,0,230,240,150,"SmoothPlastic",0},
		{"B",0.18,0.3,0.4,0,4,0,0,0,0,230,240,150,"SmoothPlastic",0},
		{"B",0.18,0.3,0.4,0,3.9,0.6,0,0,0,230,240,150,"SmoothPlastic",0},
		{"B",0.18,0.3,0.4,0,3.8,1.2,0,0,0,230,240,150,"SmoothPlastic",0},
		{"B",1.1,1,0.8,0,2.65,1.5,0,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.968,0.88,0.8,0,2.589,2.197,-5,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.836,0.76,0.8,0,2.467,2.887,-10,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.704,0.64,0.8,0,2.286,3.563,-15,0,0,110,200,90,"SmoothPlastic",0},
		{"B",0.572,0.52,0.8,0,2.047,4.221,-20,0,0,110,200,90,"SmoothPlastic",0},
	},
	{
		{"B",0.85,1.3,0.85,-0.95,0.65,-1.2,0,0,0,90,150,220,"SmoothPlastic",0},
		{"B",0.85,1.3,0.85,-0.95,0.65,1.3,0,0,0,90,150,220,"SmoothPlastic",0},
		{"B",0.85,1.3,0.85,0.95,0.65,-1.2,0,0,0,90,150,220,"SmoothPlastic",0},
		{"B",0.85,1.3,0.85,0.95,0.65,1.3,0,0,0,90,150,220,"SmoothPlastic",0},
		{"B",2.6,2.1,3.8,0,2.3,0.2,0,0,0,90,150,220,"SmoothPlastic",0},
		{"B",2,0.6,3,0,1.3,0.2,0,0,0,235,225,180,"SmoothPlastic",0},
		{"B",3,2.6,0.35,0,3.6,-1.75,-15,0,0,172,145,150,"SmoothPlastic",0},
		{"B",0.35,0.35,0.36,-1.2,4.95,-1.45,0,0,0,255,220,120,"SmoothPlastic",0},
		{"B",0.35,0.35,0.36,-0.6,4.95,-1.45,0,0,0,255,220,120,"SmoothPlastic",0},
		{"B",0.35,0.35,0.36,0,4.95,-1.45,0,0,0,255,220,120,"SmoothPlastic",0},
		{"B",0.35,0.35,0.36,0.6,4.95,-1.45,0,0,0,255,220,120,"SmoothPlastic",0},
		{"B",0.35,0.35,0.36,1.2,4.95,-1.45,0,0,0,255,220,120,"SmoothPlastic",0},
		{"B",1.8,1.6,1.8,0,2.65,-2.6,0,0,0,90,150,220,"SmoothPlastic",0},
		{"B",1,0.7,0.6,0,2.25,-3.7,0,0,0,90,150,220,"SmoothPlastic",0},
		{"B",0.4,0.4,0.4,0,2.75,-4.05,-30,0,0,255,245,220,"SmoothPlastic",0},
		{"B",0.28,0.28,1.4,-0.55,3.55,-3.5,-35,0,0,255,245,220,"SmoothPlastic",0},
		{"B",0.28,0.28,1.4,0.55,3.55,-3.5,-35,0,0,255,245,220,"SmoothPlastic",0},
		{"B",0.24,0.3,0.1,-0.6,3,-3.54,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.096,0.096,0.06,-0.648,3.06,-3.6,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.21,0.09,0.06,-0.765,2.775,-3.53,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.24,0.3,0.1,0.6,3,-3.54,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.096,0.096,0.06,0.552,3.06,-3.6,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.21,0.09,0.06,0.765,2.775,-3.53,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",1.4,1.2,0.8,0,2.3,2.3,0,0,0,90,150,220,"SmoothPlastic",0},
		{"B",1.232,1.056,0.8,0,2.196,3.043,-8,0,0,90,150,220,"SmoothPlastic",0},
		{"B",1.064,0.912,0.8,0,1.989,3.764,-16,0,0,90,150,220,"SmoothPlastic",0},
		{"B",0.896,0.768,0.8,0,1.684,4.449,-24,0,0,90,150,220,"SmoothPlastic",0},
	},
	{
		{"B",1.19,1.87,1.53,-1.02,2.975,0.425,0,0,0,220,70,60,"SmoothPlastic",0},
		{"B",0.85,2.04,0.85,-1.02,1.02,0.595,0,0,0,220,70,60,"SmoothPlastic",0},
		{"B",1.02,0.425,1.53,-1.02,0.204,0.17,0,0,0,176,56,48,"SmoothPlastic",0},
		{"B",0.374,0.935,0.374,-0.85,3.825,-1.7,-40,0,0,220,70,60,"SmoothPlastic",0},
		{"B",1.19,1.87,1.53,1.02,2.975,0.425,0,0,0,220,70,60,"SmoothPlastic",0},
		{"B",0.85,2.04,0.85,1.02,1.02,0.595,0,0,0,220,70,60,"SmoothPlastic",0},
		{"B",1.02,0.425,1.53,1.02,0.204,0.17,0,0,0,176,56,48,"SmoothPlastic",0},
		{"B",0.374,0.935,0.374,0.85,3.825,-1.7,-40,0,0,220,70,60,"SmoothPlastic",0},
		{"B",2.55,2.55,4.08,0,4.335,0.17,-12,0,0,220,70,60,"SmoothPlastic",0},
		{"B",1.87,1.7,3.06,0,3.91,-0.17,-12,0,0,255,200,120,"SmoothPlastic",0},
		{"B",1.7,2.21,1.53,0,5.525,-1.785,-20,0,0,220,70,60,"SmoothPlastic",0},
		{"B",2.295,1.785,3.23,0,6.545,-2.89,0,0,0,220,70,60,"SmoothPlastic",0},
		{"B",1.955,0.68,2.72,0,5.355,-3.06,0,0,0,194,62,53,"SmoothPlastic",0},
		{"B",1.7,0.425,2.38,0,5.746,-3.23,0,0,0,200,60,70,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,-0.765,5.865,-4.335,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,-0.765,5.61,-4.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,-0.391,5.865,-4.335,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,-0.391,5.61,-4.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,-0.017,5.865,-4.335,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,-0.017,5.61,-4.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,0.357,5.865,-4.335,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,0.357,5.61,-4.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,0.731,5.865,-4.335,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.238,0.374,0.238,0.731,5.61,-4.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.272,0.374,0.238,0.935,5.525,-3.23,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.272,0.374,0.238,-0.935,5.525,-3.23,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.272,0.374,0.238,0.935,5.525,-3.74,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.272,0.374,0.238,-0.935,5.525,-3.74,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.272,0.374,0.238,0.935,5.525,-4.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.272,0.374,0.238,-0.935,5.525,-4.25,0,0,0,255,255,255,"SmoothPlastic",0},
		{"B",0.381,0.476,0.1,-0.68,7.055,-4.552,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.152,0.152,0.06,-0.756,7.15,-4.612,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.333,0.143,0.06,-0.942,6.698,-4.542,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.381,0.476,0.1,0.68,7.055,-4.552,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.152,0.152,0.06,0.604,7.15,-4.612,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.333,0.143,0.06,0.942,6.698,-4.542,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.306,0.51,0.68,0,6.97,-1.02,0,0,0,255,200,120,"SmoothPlastic",0},
		{"B",0.306,0.51,0.68,0,6.8,0,0,0,0,255,200,120,"SmoothPlastic",0},
		{"B",0.306,0.51,0.68,0,6.63,1.02,0,0,0,255,200,120,"SmoothPlastic",0},
		{"B",0.306,0.51,0.68,0,6.46,2.04,0,0,0,255,200,120,"SmoothPlastic",0},
		{"B",1.87,1.7,1.36,0,4.505,2.55,0,0,0,220,70,60,"SmoothPlastic",0},
		{"B",1.646,1.496,1.36,0,4.401,3.735,-5,0,0,220,70,60,"SmoothPlastic",0},
		{"B",1.421,1.292,1.36,0,4.195,4.907,-10,0,0,220,70,60,"SmoothPlastic",0},
		{"B",1.197,1.088,1.36,0,3.887,6.057,-15,0,0,220,70,60,"SmoothPlastic",0},
		{"B",0.972,0.884,1.36,0,3.48,7.175,-20,0,0,220,70,60,"SmoothPlastic",0},
	},
	{ fx = "glow",
		{"B",0.7,1.4,0.7,-0.9,0.7,-1,0,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,-0.9,0.7,1.1,0,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,0.9,0.7,-1,0,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,0.9,0.7,1.1,0,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-1.1,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.9,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.7,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-1.1,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.9,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.7,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.7,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.9,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,1.1,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.7,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.9,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,1.1,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",2.3,2,3.4,0,2.4,0.1,0,0,0,60,40,45,"SmoothPlastic",0},
		{"B",1.6,1,2.8,0,1.6,0,0,0,0,255,120,30,"Neon",0},
		{"B",1.1,2,1.1,0,4.079,-1.05,30,0,0,60,40,45,"SmoothPlastic",0},
		{"B",1.6,1.4,1.8,0,4.65,-2.35,0,0,0,60,40,45,"SmoothPlastic",0},
		{"B",1.2,0.8,1.2,0,4.3,-3.6,0,0,0,60,40,45,"SmoothPlastic",0},
		{"B",1.1,0.25,1,0,3.95,-3.6,0,0,0,255,120,30,"SmoothPlastic",0},
		{"B",0.16,0.16,0.06,-0.3,4.5,-4.22,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.3,1.2,0.3,-0.604,5.664,-2.375,-50,0,12,255,120,30,"SmoothPlastic",0},
		{"B",0.22,0.4,0.22,-0.76,6.136,-2.937,-50,0,12,255,120,30,"SmoothPlastic",0},
		{"B",2.6,0.25,0.25,-2.49,3.304,-0.3,0,0,25,60,40,45,"SmoothPlastic",0},
		{"B",0.18,0.18,2.2,-1.925,3.512,0.8,0,0,25,60,40,45,"SmoothPlastic",0},
		{"B",0.8,0.08,2,-1.903,3.467,0.85,0,0,25,200,60,40,"SmoothPlastic",0},
		{"B",0.18,0.18,1.8,-2.65,3.174,0.6,0,0,25,60,40,45,"SmoothPlastic",0},
		{"B",0.8,0.08,1.55,-2.629,3.129,0.63,0,0,25,200,60,40,"SmoothPlastic",0},
		{"B",0.18,0.18,1.4,-3.375,2.836,0.4,0,0,25,60,40,45,"SmoothPlastic",0},
		{"B",0.8,0.08,1.1,-3.354,2.791,0.41,0,0,25,200,60,40,"SmoothPlastic",0},
		{"B",0.16,0.16,0.06,0.3,4.5,-4.22,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.3,1.2,0.3,0.604,5.664,-2.375,-50,0,-12,255,120,30,"SmoothPlastic",0},
		{"B",0.22,0.4,0.22,0.76,6.136,-2.937,-50,0,-12,255,120,30,"SmoothPlastic",0},
		{"B",2.6,0.25,0.25,2.49,3.304,-0.3,0,0,-25,60,40,45,"SmoothPlastic",0},
		{"B",0.18,0.18,2.2,1.925,3.512,0.8,0,0,-25,60,40,45,"SmoothPlastic",0},
		{"B",0.8,0.08,2,1.903,3.467,0.85,0,0,-25,200,60,40,"SmoothPlastic",0},
		{"B",0.18,0.18,1.8,2.65,3.174,0.6,0,0,-25,60,40,45,"SmoothPlastic",0},
		{"B",0.8,0.08,1.55,2.629,3.129,0.63,0,0,-25,200,60,40,"SmoothPlastic",0},
		{"B",0.18,0.18,1.4,3.375,2.836,0.4,0,0,-25,60,40,45,"SmoothPlastic",0},
		{"B",0.8,0.08,1.1,3.354,2.791,0.41,0,0,-25,200,60,40,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.55,-1.2,45,0,0,255,120,30,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.6,-0.6,45,0,0,255,120,30,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.65,0,45,0,0,255,120,30,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.7,0.6,45,0,0,255,120,30,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.75,1.2,45,0,0,255,120,30,"SmoothPlastic",0},
		{"B",1.2,1.1,0.7,0,2.6,1.95,0,0,0,60,40,45,"SmoothPlastic",0},
		{"B",1.056,0.968,0.7,0,2.535,2.567,-6,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.912,0.836,0.7,0,2.406,3.173,-12,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.768,0.704,0.7,0,2.215,3.763,-18,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.624,0.572,0.7,0,1.963,4.329,-24,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.48,0.44,0.7,0,1.653,4.866,-30,0,0,60,40,45,"SmoothPlastic",0},
		{"B",0.9,0.7,0.3,0,2.1,5.4,0,0,45,255,120,30,"SmoothPlastic",0},
		{"B",0.256,0.32,0.1,-0.42,5,-3.29,0,0,0,255,110,20,"SmoothPlastic",0,"Eye"},
		{"B",0.102,0.102,0.06,-0.471,5.064,-3.35,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.096,0.06,-0.596,4.76,-3.28,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.256,0.32,0.1,0.42,5,-3.29,0,0,0,255,110,20,"SmoothPlastic",0,"Eye"},
		{"B",0.102,0.102,0.06,0.369,5.064,-3.35,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.096,0.06,0.596,4.76,-3.28,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.6,0.6,0.6,0,2.4,-1.65,0,0,0,255,110,20,"Neon",0,"Core"},
	},
	{ fx = "glow",
		{"B",0.7,1.4,0.7,-0.9,0.7,-1,0,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,-0.9,0.7,1.1,0,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,0.9,0.7,-1,0,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,0.9,0.7,1.1,0,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-1.1,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.9,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.7,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-1.1,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.9,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.7,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.7,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.9,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,1.1,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.7,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.9,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,1.1,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",2.3,2,3.4,0,2.4,0.1,0,0,0,110,200,255,"Glass",0},
		{"B",1.6,1,2.8,0,1.6,0,0,0,0,220,245,255,"SmoothPlastic",0},
		{"B",1.1,2,1.1,0,4.079,-1.05,30,0,0,110,200,255,"Glass",0},
		{"B",1.6,1.4,1.8,0,4.65,-2.35,0,0,0,110,200,255,"Glass",0},
		{"B",1.2,0.8,1.2,0,4.3,-3.6,0,0,0,110,200,255,"Glass",0},
		{"B",1.1,0.25,1,0,3.95,-3.6,0,0,0,220,245,255,"SmoothPlastic",0},
		{"B",0.16,0.16,0.06,-0.3,4.5,-4.22,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.3,1.2,0.3,-0.604,5.664,-2.375,-50,0,12,220,245,255,"SmoothPlastic",0},
		{"B",0.22,0.4,0.22,-0.76,6.136,-2.937,-50,0,12,220,245,255,"SmoothPlastic",0},
		{"B",2.6,0.25,0.25,-2.49,3.304,-0.3,0,0,25,110,200,255,"Glass",0},
		{"B",0.18,0.18,2.2,-1.925,3.512,0.8,0,0,25,110,200,255,"Glass",0},
		{"B",0.8,0.08,2,-1.903,3.467,0.85,0,0,25,150,220,255,"Glass",0.15},
		{"B",0.18,0.18,1.8,-2.65,3.174,0.6,0,0,25,110,200,255,"Glass",0},
		{"B",0.8,0.08,1.55,-2.629,3.129,0.63,0,0,25,150,220,255,"Glass",0.15},
		{"B",0.18,0.18,1.4,-3.375,2.836,0.4,0,0,25,110,200,255,"Glass",0},
		{"B",0.8,0.08,1.1,-3.354,2.791,0.41,0,0,25,150,220,255,"Glass",0.15},
		{"B",0.16,0.16,0.06,0.3,4.5,-4.22,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.3,1.2,0.3,0.604,5.664,-2.375,-50,0,-12,220,245,255,"SmoothPlastic",0},
		{"B",0.22,0.4,0.22,0.76,6.136,-2.937,-50,0,-12,220,245,255,"SmoothPlastic",0},
		{"B",2.6,0.25,0.25,2.49,3.304,-0.3,0,0,-25,110,200,255,"Glass",0},
		{"B",0.18,0.18,2.2,1.925,3.512,0.8,0,0,-25,110,200,255,"Glass",0},
		{"B",0.8,0.08,2,1.903,3.467,0.85,0,0,-25,150,220,255,"Glass",0.15},
		{"B",0.18,0.18,1.8,2.65,3.174,0.6,0,0,-25,110,200,255,"Glass",0},
		{"B",0.8,0.08,1.55,2.629,3.129,0.63,0,0,-25,150,220,255,"Glass",0.15},
		{"B",0.18,0.18,1.4,3.375,2.836,0.4,0,0,-25,110,200,255,"Glass",0},
		{"B",0.8,0.08,1.1,3.354,2.791,0.41,0,0,-25,150,220,255,"Glass",0.15},
		{"B",0.22,0.5,0.5,0,3.55,-1.2,45,0,0,220,245,255,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.6,-0.6,45,0,0,220,245,255,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.65,0,45,0,0,220,245,255,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.7,0.6,45,0,0,220,245,255,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.75,1.2,45,0,0,220,245,255,"SmoothPlastic",0},
		{"B",1.2,1.1,0.7,0,2.6,1.95,0,0,0,110,200,255,"SmoothPlastic",0},
		{"B",1.056,0.968,0.7,0,2.535,2.567,-6,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.912,0.836,0.7,0,2.406,3.173,-12,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.768,0.704,0.7,0,2.215,3.763,-18,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.624,0.572,0.7,0,1.963,4.329,-24,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.48,0.44,0.7,0,1.653,4.866,-30,0,0,110,200,255,"SmoothPlastic",0},
		{"B",0.9,0.7,0.3,0,2.1,5.4,0,0,45,220,245,255,"SmoothPlastic",0},
		{"B",0.256,0.32,0.1,-0.42,5,-3.29,0,0,0,120,230,255,"SmoothPlastic",0,"Eye"},
		{"B",0.102,0.102,0.06,-0.471,5.064,-3.35,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.096,0.06,-0.596,4.76,-3.28,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.256,0.32,0.1,0.42,5,-3.29,0,0,0,120,230,255,"SmoothPlastic",0,"Eye"},
		{"B",0.102,0.102,0.06,0.369,5.064,-3.35,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.096,0.06,0.596,4.76,-3.28,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.6,0.6,0.6,0,2.4,-1.65,0,0,0,120,230,255,"Neon",0,"Core"},
		{"B",0.35,0.9,0.35,0.8,3.5,0.6,0,30,20,200,245,255,"Neon",0},
		{"B",0.35,0.9,0.35,-0.7,3.55,-0.2,0,30,-15,200,245,255,"Neon",0},
		{"B",0.35,0.9,0.35,0.2,3.6,1.2,0,30,5,200,245,255,"Neon",0},
	},
	{ fx = "glow",
		{"B",0.7,1.4,0.7,-0.9,0.7,-1,0,0,0,120,70,220,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,-0.9,0.7,1.1,0,0,0,120,70,220,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,0.9,0.7,-1,0,0,0,120,70,220,"SmoothPlastic",0},
		{"B",0.7,1.4,0.7,0.9,0.7,1.1,0,0,0,120,70,220,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-1.1,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.9,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.7,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-1.1,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.9,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,-0.7,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.7,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.9,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,1.1,0.1,-1.42,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.7,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,0.9,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",0.16,0.2,0.3,1.1,0.1,0.68,0,0,0,240,240,230,"SmoothPlastic",0},
		{"B",2.3,2,3.4,0,2.4,0.1,0,0,0,120,70,220,"SmoothPlastic",0},
		{"B",2.34,2.04,0.5,0,2.4,-1.4,0,0,0,255,70,70,"SmoothPlastic",0},
		{"B",2.34,2.04,0.5,0,2.4,-0.8,0,0,0,255,160,40,"SmoothPlastic",0},
		{"B",2.34,2.04,0.5,0,2.4,-0.2,0,0,0,255,230,60,"SmoothPlastic",0},
		{"B",2.34,2.04,0.5,0,2.4,0.4,0,0,0,80,230,100,"SmoothPlastic",0},
		{"B",2.34,2.04,0.5,0,2.4,1,0,0,0,60,170,255,"SmoothPlastic",0},
		{"B",2.34,2.04,0.5,0,2.4,1.6,0,0,0,150,90,255,"SmoothPlastic",0},
		{"B",1.6,1,2.8,0,1.6,0,0,0,0,255,230,120,"SmoothPlastic",0},
		{"B",1.1,2,1.1,0,4.079,-1.05,30,0,0,120,70,220,"SmoothPlastic",0},
		{"B",1.6,1.4,1.8,0,4.65,-2.35,0,0,0,120,70,220,"SmoothPlastic",0},
		{"B",1.2,0.8,1.2,0,4.3,-3.6,0,0,0,120,70,220,"SmoothPlastic",0},
		{"B",1.1,0.25,1,0,3.95,-3.6,0,0,0,255,230,120,"SmoothPlastic",0},
		{"B",0.16,0.16,0.06,-0.3,4.5,-4.22,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.3,1.2,0.3,-0.604,5.664,-2.375,-50,0,12,255,230,120,"SmoothPlastic",0},
		{"B",0.22,0.4,0.22,-0.76,6.136,-2.937,-50,0,12,255,230,120,"SmoothPlastic",0},
		{"B",2.6,0.25,0.25,-2.49,3.304,-0.3,0,0,25,120,70,220,"SmoothPlastic",0},
		{"B",0.18,0.18,2.2,-1.925,3.512,0.8,0,0,25,120,70,220,"SmoothPlastic",0},
		{"B",0.8,0.08,2,-1.903,3.467,0.85,0,0,25,255,70,70,"Neon",0},
		{"B",0.18,0.18,1.8,-2.65,3.174,0.6,0,0,25,120,70,220,"SmoothPlastic",0},
		{"B",0.8,0.08,1.55,-2.629,3.129,0.63,0,0,25,255,230,60,"Neon",0},
		{"B",0.18,0.18,1.4,-3.375,2.836,0.4,0,0,25,120,70,220,"SmoothPlastic",0},
		{"B",0.8,0.08,1.1,-3.354,2.791,0.41,0,0,25,60,170,255,"Neon",0},
		{"B",0.16,0.16,0.06,0.3,4.5,-4.22,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.3,1.2,0.3,0.604,5.664,-2.375,-50,0,-12,255,230,120,"SmoothPlastic",0},
		{"B",0.22,0.4,0.22,0.76,6.136,-2.937,-50,0,-12,255,230,120,"SmoothPlastic",0},
		{"B",2.6,0.25,0.25,2.49,3.304,-0.3,0,0,-25,120,70,220,"SmoothPlastic",0},
		{"B",0.18,0.18,2.2,1.925,3.512,0.8,0,0,-25,120,70,220,"SmoothPlastic",0},
		{"B",0.8,0.08,2,1.903,3.467,0.85,0,0,-25,255,70,70,"Neon",0},
		{"B",0.18,0.18,1.8,2.65,3.174,0.6,0,0,-25,120,70,220,"SmoothPlastic",0},
		{"B",0.8,0.08,1.55,2.629,3.129,0.63,0,0,-25,255,230,60,"Neon",0},
		{"B",0.18,0.18,1.4,3.375,2.836,0.4,0,0,-25,120,70,220,"SmoothPlastic",0},
		{"B",0.8,0.08,1.1,3.354,2.791,0.41,0,0,-25,60,170,255,"Neon",0},
		{"B",0.22,0.5,0.5,0,3.55,-1.2,45,0,0,255,230,120,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.6,-0.6,45,0,0,255,230,120,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.65,0,45,0,0,255,230,120,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.7,0.6,45,0,0,255,230,120,"SmoothPlastic",0},
		{"B",0.22,0.5,0.5,0,3.75,1.2,45,0,0,255,230,120,"SmoothPlastic",0},
		{"B",1.2,1.1,0.7,0,2.6,1.95,0,0,0,255,70,70,"SmoothPlastic",0},
		{"B",1.056,0.968,0.7,0,2.535,2.567,-6,0,0,255,160,40,"SmoothPlastic",0},
		{"B",0.912,0.836,0.7,0,2.406,3.173,-12,0,0,255,230,60,"SmoothPlastic",0},
		{"B",0.768,0.704,0.7,0,2.215,3.763,-18,0,0,80,230,100,"SmoothPlastic",0},
		{"B",0.624,0.572,0.7,0,1.963,4.329,-24,0,0,60,170,255,"SmoothPlastic",0},
		{"B",0.48,0.44,0.7,0,1.653,4.866,-30,0,0,150,90,255,"SmoothPlastic",0},
		{"B",0.9,0.7,0.3,0,2.1,5.4,0,0,45,255,230,120,"SmoothPlastic",0},
		{"B",0.256,0.32,0.1,-0.42,5,-3.29,0,0,0,80,40,160,"SmoothPlastic",0,"Eye"},
		{"B",0.102,0.102,0.06,-0.471,5.064,-3.35,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.096,0.06,-0.596,4.76,-3.28,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.256,0.32,0.1,0.42,5,-3.29,0,0,0,80,40,160,"SmoothPlastic",0,"Eye"},
		{"B",0.102,0.102,0.06,0.369,5.064,-3.35,0,0,0,255,255,255,"Neon",0,"Eye"},
		{"B",0.224,0.096,0.06,0.596,4.76,-3.28,0,0,0,255,120,150,"SmoothPlastic",0.2,"Eye"},
		{"B",0.6,0.6,0.6,0,2.4,-1.65,0,0,0,255,240,150,"Neon",0,"Core"},
		{"B",0.3,0.3,0.3,1,3.2,-0.6,45,45,0,255,255,255,"Neon",0},
		{"B",0.3,0.3,0.3,-1,2.8,0.7,45,45,0,255,255,255,"Neon",0},
		{"B",0.3,0.3,0.3,0.4,3.45,1,45,45,0,255,255,255,"Neon",0},
	},
}
ART.knives = {
	{
		{"B",0.34,0.4,1.6,0,0,0,0,0,0,40,40,45,"SmoothPlastic",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.75,0,0,0,28,28,32,"SmoothPlastic",0},
		{"B",0.1,0.45,1.6,0,0,-1.6,0,0,0,215,220,230,"Metal",0},
		{"W",0.1,0.45,0.7,0,0,-2.75,0,0,0,215,220,230,"Metal",0},
	},
	{
		{"B",0.34,0.4,1.6,0,0,0,0,0,0,130,80,40,"Wood",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.75,0,0,0,91,56,28,"Wood",0},
		{"B",0.3,0.7,0.18,0,0,-0.85,0,0,0,180,150,80,"Metal",0},
		{"B",0.1,0.55,1.9,0,0,-1.75,0,0,0,215,220,230,"Metal",0},
		{"W",0.1,0.55,0.7,0,0,-3.05,0,0,0,215,220,230,"Metal",0},
		{"B",0.11,0.121,1.9,0,-0.215,-1.75,0,0,0,240,240,250,"Metal",0},
		{"B",0.11,0.08,1.4,0,0.12,-1.5,0,0,0,150,155,170,"Metal",0},
	},
	{
		{"B",0.34,0.4,1.4,0,0,0,0,0,0,60,50,45,"Wood",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.65,0,0,0,42,35,32,"Wood",0},
		{"B",0.1,1,2,0,-0.2,-1.75,0,0,0,215,220,230,"Metal",0},
		{"C",0.12,0.22,0.22,0,0.1,-2.4,0,0,0,40,40,45,"SmoothPlastic",0},
	},
	{
		{"B",0.34,0.4,1.2,0,0,0,0,0,0,50,50,60,"SmoothPlastic",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.55,0,0,0,35,35,42,"SmoothPlastic",0},
		{"B",0.1,0.55,0.5,0,0,-1.06,0,0,0,190,195,205,"Metal",0},
		{"B",0.1,0.481,0.5,0,-0.051,-1.474,-14,0,0,190,195,205,"Metal",0},
		{"B",0.1,0.413,0.5,0,-0.2,-1.863,-28,0,0,190,195,205,"Metal",0},
		{"B",0.1,0.344,0.5,0,-0.439,-2.204,-42,0,0,190,195,205,"Metal",0},
		{"B",0.1,0.275,0.5,0,-0.754,-2.478,-56,0,0,190,195,205,"Metal",0},
		{"B",0.1,0.206,0.5,0,-1.125,-2.667,-70,0,0,190,195,205,"Metal",0},
		{"C",0.14,0.75,0.75,0,-0.1,1.05,0,0,0,162,166,174,"Metal",0},
		{"C",0.16,0.42,0.42,0,-0.1,1.05,0,0,0,20,20,25,"SmoothPlastic",0},
	},
	{
		{"B",0.16,0.36,1.7,-0.1,0,0,0,0,0,60,60,70,"Metal",0,"Handle"},
		{"B",0.18,0.1,0.12,-0.1,0.05,-0.6,0,0,0,20,20,25,"SmoothPlastic",0},
		{"B",0.18,0.1,0.12,-0.1,0.05,-0.25,0,0,0,20,20,25,"SmoothPlastic",0},
		{"B",0.18,0.1,0.12,-0.1,0.05,0.1,0,0,0,20,20,25,"SmoothPlastic",0},
		{"B",0.18,0.1,0.12,-0.1,0.05,0.45,0,0,0,20,20,25,"SmoothPlastic",0},
		{"B",0.16,0.36,1.7,0.1,0,0,0,0,0,220,60,60,"Metal",0},
		{"B",0.18,0.1,0.12,0.1,0.05,-0.6,0,0,0,20,20,25,"SmoothPlastic",0},
		{"B",0.18,0.1,0.12,0.1,0.05,-0.25,0,0,0,20,20,25,"SmoothPlastic",0},
		{"B",0.18,0.1,0.12,0.1,0.05,0.1,0,0,0,20,20,25,"SmoothPlastic",0},
		{"B",0.18,0.1,0.12,0.1,0.05,0.45,0,0,0,20,20,25,"SmoothPlastic",0},
		{"C",0.4,0.16,0.16,0,0,0.8,0,0,0,200,200,210,"Metal",0},
		{"B",0.1,0.4,1.7,0,0,-1.65,0,0,0,215,220,230,"Metal",0},
		{"W",0.1,0.4,0.6,0,0,-2.8,0,0,0,215,220,230,"Metal",0},
	},
	{
		{"B",0.34,0.4,1.6,0,0,0,0,0,0,70,90,60,"SmoothPlastic",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.75,0,0,0,49,63,42,"SmoothPlastic",0},
		{"B",0.3,0.8,0.18,0,0,-0.85,0,0,0,60,60,65,"Metal",0},
		{"B",0.1,0.6,2.1,0,0,-1.85,0,0,0,180,185,195,"Metal",0},
		{"W",0.1,0.6,0.7,0,0,-3.25,0,0,0,180,185,195,"Metal",0},
		{"W",0.1,0.16,0.2,0,0.36,-1,0,0,0,150,155,165,"Metal",0},
		{"W",0.1,0.16,0.2,0,0.36,-1.24,0,0,0,150,155,165,"Metal",0},
		{"W",0.1,0.16,0.2,0,0.36,-1.48,0,0,0,150,155,165,"Metal",0},
		{"W",0.1,0.16,0.2,0,0.36,-1.72,0,0,0,150,155,165,"Metal",0},
		{"W",0.1,0.16,0.2,0,0.36,-1.96,0,0,0,150,155,165,"Metal",0},
		{"W",0.1,0.16,0.2,0,0.36,-2.2,0,0,0,150,155,165,"Metal",0},
	},
	{
		{"B",0.3,0.3,2.4,0,0,-0.4,0,0,0,140,90,50,"Wood",0,"Handle"},
		{"B",0.34,0.34,0.12,0,0,0.3,0,0,0,200,60,50,"Fabric",0},
		{"B",0.34,0.34,0.12,0,0,0.05,0,0,0,200,60,50,"Fabric",0},
		{"B",0.34,0.34,0.12,0,0,-0.2,0,0,0,200,60,50,"Fabric",0},
		{"B",0.22,1.2,0.7,0,-0.3,-1.4,0,0,0,150,155,170,"Metal",0},
		{"W",0.14,0.9,0.6,0,-0.45,-2,0,0,0,215,220,230,"Metal",0},
		{"B",0.24,0.4,0.5,0,0.45,-1.4,0,0,0,150,155,170,"Metal",0},
	},
	{ fx = "glow",
		{"B",0.34,0.4,1.6,0,0,0,0,0,0,70,80,140,"Metal",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.75,0,0,0,49,56,98,"Metal",0},
		{"B",0.3,0.9,0.18,0,0,-0.85,0,0,0,150,220,255,"Neon",0},
		{"B",0.1,0.6,1.9,0,0,-1.75,0,0,0,140,220,255,"Glass",0.15},
		{"W",0.1,0.6,0.7,0,0,-3.05,0,0,0,140,220,255,"Glass",0.15},
		{"B",0.16,0.3,0.3,0,0.32,-1.2,45,0,0,190,240,255,"Neon",0},
		{"B",0.16,0.3,0.3,0,-0.32,-1.6,45,0,0,190,240,255,"Neon",0},
		{"B",0.16,0.3,0.3,0,0.32,-2,45,0,0,190,240,255,"Neon",0},
		{"B",0.16,0.3,0.3,0,-0.32,-2.4,45,0,0,190,240,255,"Neon",0},
	},
	{ fx = "glow",
		{"B",0.34,0.4,1.6,0,0,0,0,0,0,30,25,25,"Slate",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.75,0,0,0,21,18,18,"Slate",0},
		{"B",0.3,0.8,0.18,0,0,-0.85,0,0,0,255,120,30,"Neon",0},
		{"B",0.1,0.65,2,0,0,-1.8,0,0,0,40,30,30,"Slate",0},
		{"W",0.1,0.65,0.7,0,0,-3.15,0,0,0,40,30,30,"Slate",0},
		{"B",0.11,0.143,2,0,-0.254,-1.8,0,0,0,255,120,20,"Neon",0},
		{"B",0.12,0.06,0.4,0,0.1,-1.2,-25,0,0,255,160,40,"Neon",0},
		{"B",0.12,0.06,0.4,0,-0.05,-1.62,25,0,0,255,160,40,"Neon",0},
		{"B",0.12,0.06,0.4,0,0.1,-2.04,-25,0,0,255,160,40,"Neon",0},
		{"B",0.12,0.06,0.4,0,-0.05,-2.46,25,0,0,255,160,40,"Neon",0},
	},
	{
		{"B",0.34,0.4,1.6,0,0,0,0,0,0,220,240,255,"Ice",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.75,0,0,0,154,168,178,"Ice",0},
		{"B",0.3,1,0.18,0,0,-0.85,0,0,0,180,230,255,"Ice",0},
		{"B",0.1,0.55,2.1,0,0,-1.85,0,0,0,200,240,255,"Ice",0},
		{"W",0.1,0.55,0.7,0,0,-3.25,0,0,0,200,240,255,"Ice",0},
		{"B",0.11,0.121,2.1,0,-0.215,-1.85,0,0,0,240,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-1.3,0,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-1.3,60,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-1.3,120,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-1.85,0,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-1.85,60,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-1.85,120,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-2.4,0,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-2.4,60,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.35,0.06,0,0.05,-2.4,120,0,0,255,255,255,"Neon",0},
	},
	{ fx = "glow",
		{"B",0.34,0.4,1.2,0,0,0,0,0,0,30,20,50,"Metal",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.55,0,0,0,21,14,35,"Metal",0},
		{"B",0.1,0.55,0.5,0,0,-1.06,0,0,0,60,30,120,"SmoothPlastic",0},
		{"B",0.11,0.06,0.42,0,0.099,-1.06,0,0,0,255,120,255,"Neon",0},
		{"B",0.1,0.489,0.5,0,-0.051,-1.474,-14,0,0,60,30,120,"SmoothPlastic",0},
		{"B",0.11,0.06,0.42,0,0.037,-1.474,-14,0,0,255,120,255,"Neon",0},
		{"B",0.1,0.428,0.5,0,-0.2,-1.863,-28,0,0,60,30,120,"SmoothPlastic",0},
		{"B",0.11,0.06,0.42,0,-0.123,-1.863,-28,0,0,255,120,255,"Neon",0},
		{"B",0.1,0.367,0.5,0,-0.439,-2.204,-42,0,0,60,30,120,"SmoothPlastic",0},
		{"B",0.11,0.06,0.42,0,-0.373,-2.204,-42,0,0,255,120,255,"Neon",0},
		{"B",0.1,0.306,0.5,0,-0.754,-2.478,-56,0,0,60,30,120,"SmoothPlastic",0},
		{"B",0.11,0.06,0.42,0,-0.699,-2.478,-56,0,0,255,120,255,"Neon",0},
		{"B",0.1,0.244,0.5,0,-1.125,-2.667,-70,0,0,60,30,120,"SmoothPlastic",0},
		{"B",0.11,0.06,0.42,0,-1.081,-2.667,-70,0,0,255,120,255,"Neon",0},
		{"B",0.1,0.183,0.5,0,-1.532,-2.761,-84,0,0,60,30,120,"SmoothPlastic",0},
		{"B",0.11,0.06,0.42,0,-1.499,-2.761,-84,0,0,255,120,255,"Neon",0},
		{"C",0.14,0.75,0.75,0,-0.1,1.05,0,0,0,51,26,102,"SmoothPlastic",0},
		{"C",0.16,0.42,0.42,0,-0.1,1.05,0,0,0,20,20,25,"SmoothPlastic",0},
		{"B",0.12,0.08,0.08,0,-0.1,-1.1,45,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.08,0.08,0,-0.16,-1.48,45,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.08,0.08,0,-0.22,-1.86,45,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.08,0.08,0,-0.28,-2.24,45,0,0,255,255,255,"Neon",0},
		{"B",0.12,0.08,0.08,0,-0.34,-2.62,45,0,0,255,255,255,"Neon",0},
	},
	{ fx = "glow",
		{"B",0.34,0.4,1.6,0,0,0,0,0,0,250,250,255,"Metal",0,"Handle"},
		{"B",0.4,0.46,0.18,0,0,0.75,0,0,0,175,175,178,"Metal",0},
		{"B",0.3,1,0.18,0,0,-0.85,0,0,0,255,220,80,"Neon",0},
		{"B",0.1,0.62,0.403,0,0,-1.042,0,0,0,255,70,70,"Neon",0},
		{"B",0.1,0.62,0.403,0,0,-1.425,0,0,0,255,160,40,"Neon",0},
		{"B",0.1,0.62,0.403,0,0,-1.808,0,0,0,255,230,60,"Neon",0},
		{"B",0.1,0.62,0.403,0,0,-2.192,0,0,0,80,230,100,"Neon",0},
		{"B",0.1,0.62,0.403,0,0,-2.575,0,0,0,60,170,255,"Neon",0},
		{"B",0.1,0.62,0.403,0,0,-2.958,0,0,0,150,90,255,"Neon",0},
		{"W",0.1,0.62,0.7,0,0,-3.5,0,0,0,150,90,255,"Neon",0},
	},
}
ART.dummy = {
	{
		{"B",0.5,5.5,0.5,0,2.75,0.3,0,0,0,120,80,45,"Wood",0},
		{"B",2.2,0.4,2.2,0,0.2,0.3,0,0,0,110,75,45,"WoodPlanks",0},
		{"B",2,2.4,1.2,0,4.1,0,0,0,0,200,70,60,"Fabric",0},
		{"B",4.2,0.45,0.45,0,4.8,0.3,0,0,0,120,80,45,"Wood",0},
		{"B",0.6,0.6,0.6,-2.2,4.8,0.3,0,0,0,235,200,110,"Fabric",0},
		{"B",0.6,0.6,0.6,2.2,4.8,0.3,0,0,0,235,200,110,"Fabric",0},
		{"B",1.5,1.5,1.4,0,6,0,0,0,0,235,200,110,"Fabric",0},
		{"C",0.08,1.6,1.6,0,4.1,-0.62,0,90,0,230,40,40,"SmoothPlastic",0},
		{"C",0.08,1.1,1.1,0,4.1,-0.64,0,90,0,255,255,255,"SmoothPlastic",0},
		{"C",0.08,0.6,0.6,0,4.1,-0.66,0,90,0,230,40,40,"SmoothPlastic",0,"Target"},
		{"B",0.28,0.28,0.06,-0.3,6.15,-0.72,0,0,45,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.28,0.28,0.06,-0.3,6.15,-0.72,0,0,-45,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.28,0.28,0.06,0.3,6.15,-0.72,0,0,45,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.28,0.28,0.06,0.3,6.15,-0.72,0,0,-45,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.5,0.1,0.06,0,5.7,-0.72,0,0,0,35,25,40,"SmoothPlastic",0,"Eye"},
		{"B",0.1,0.5,0.1,-0.5,2.75,0,0,0,-20,235,200,110,"Fabric",0},
		{"B",0.1,0.5,0.1,-0.25,2.75,0,0,0,-10,235,200,110,"Fabric",0},
		{"B",0.1,0.5,0.1,0,2.75,0,0,0,0,235,200,110,"Fabric",0},
		{"B",0.1,0.5,0.1,0.25,2.75,0,0,0,10,235,200,110,"Fabric",0},
		{"B",0.1,0.5,0.1,0.5,2.75,0,0,0,20,235,200,110,"Fabric",0},
	},
}
-- ART_END

local buildArt
do
	local SHAPES = { S = Enum.PartType.Ball, C = Enum.PartType.Cylinder }
	local GOLD, GOLD_L = C(255, 200, 40), C(255, 240, 150)
	local DIAMOND = C(150, 240, 255)
	-- мутация меняет цвет всех деталей, кроме глаз (детали «Eye»)
	local function mutate(p, d, k, mut)
		if d[16] == "Eye" then return end
		if mut == "gold" then
			p.Color = GOLD:Lerp(GOLD_L, (k % 3) / 4)
			if p.Material ~= Enum.Material.Neon then p.Material = Enum.Material.Foil end
		elseif mut == "rainbow" then
			p.Color = Color3.fromHSV(((d[6] or 0) * 0.16 + (d[7] or 0) * 0.08 + k * 0.02) % 1, 0.6, 1)
		elseif mut == "diamond" then
			p.Color = p.Color:Lerp(DIAMOND, 0.7)
			if p.Material ~= Enum.Material.Neon then p.Material = Enum.Material.Glass end
			p.Transparency = math.max(p.Transparency, 0.15)
		end
	end
	-- entry — запись из ART; cf — где стоит модель; parent; anchored; mut — мутация
	buildArt = function(entry, cf, scale, parent, anchored, mut)
		local first, core
		for k, d in ipairs(entry) do
			local p = Instance.new(d[1] == "W" and "WedgePart" or "Part")
			if SHAPES[d[1]] then p.Shape = SHAPES[d[1]] end
			p.Name = d[16] or "Art"
			p.Size = Vector3.new(d[2], d[3], d[4]) * scale
			p.CFrame = cf * CFrame.new(d[5] * scale, d[6] * scale, d[7] * scale) * CFrame.Angles(math.rad(d[8]), math.rad(d[9]), math.rad(d[10]))
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = anchored == true
			p.Massless = true
			p.CastShadow = scale > 0.6
			p.Anchored = anchored == true
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			if d[1] == "E" then
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = p
			end
			p.Color = Color3.fromRGB(d[11], d[12], d[13])
			p.Material = Enum.Material[d[14]]
			p.Transparency = d[15]
			if mut then mutate(p, d, k, mut) end
			if k == 1 then
				first = p
			elseif not anchored then
				local w = Instance.new("WeldConstraint")
				w.Part0 = first
				w.Part1 = p
				w.Parent = p
			end
			p.Parent = parent
			if d[16] == "Core" then core = p end
		end
		-- драконы и мутанты светятся и искрятся
		local glowPart = core or first
		if entry.fx or mut == "rainbow" or mut == "diamond" or mut == "gold" then
			local light = Instance.new("PointLight")
			light.Color = (mut == "gold") and GOLD or ((mut == "diamond") and DIAMOND or glowPart.Color)
			light.Range = 10 * scale
			light.Brightness = 1.4
			light.Shadows = false
			light.Parent = glowPart
			local sp = Instance.new("ParticleEmitter")
			sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sp.Rate = 4
			sp.Lifetime = NumberRange.new(0.8, 1.4)
			sp.Speed = NumberRange.new(0.5, 1.5)
			sp.SpreadAngle = Vector2.new(180, 180)
			sp.Size = NumberSequence.new(0.4 * scale, 0)
			sp.Color = ColorSequence.new(light.Color)
			sp.LightEmission = 1
			sp.Parent = glowPart
		end
		return first, core
	end
end
-- готовые образцы моделей для меню и полёта ножа (клиент их копирует)
do
	local folder = ReplicatedStorage:FindFirstChild("ItemArt")
	if folder then folder:Destroy() end
	folder = Instance.new("Folder")
	folder.Name = "ItemArt"
	local function template(name, entry)
		local m = Instance.new("Model")
		m.Name = name
		local first = buildArt(entry, CFrame.new(), 1, m, true)
		m.PrimaryPart = first
		m.WorldPivot = CFrame.new()
		m.Parent = folder
	end
	for i, e in ipairs(ART.animals) do template("Animal" .. i, e) end
	for i, e in ipairs(ART.knives) do template("Knife" .. i, e) end
	template("Dummy", ART.dummy[1])
	folder.Parent = ReplicatedStorage
end
-- высота модели зверя (для надписей и прицела)
local ANIMAL_H = {}
for i, e in ipairs(ART.animals) do
	local top = 0
	for _, d in ipairs(e) do top = math.max(top, d[6] + d[3] / 2) end
	ANIMAL_H[i] = top
end

---------------------------------------------------------------------
-- КАРТА: площадь, каньон из 8 зон, мосты, ворота, загоны, лавка, манекены
---------------------------------------------------------------------
local WOOD = C(160, 108, 65)
local WOOD_D = C(120, 80, 48)
local ZW = {}            -- [k] = { W, D, z0 } для быстрых расчётов
for k = 1, ZONE_COUNT do ZW[k] = { W = zoneW(k), D = zoneD(k), z0 = zoneZ0(k) } end

-- ДЕРЕВЬЯ ИЗ «ВОКСЕЛЕЙ»: у каждой зоны свои
local function voxelBlob(center, V, rx, ry, rz, color, bumps, mat)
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
					deco({ Name = "Leaves", Size = Vector3.new((x2 - x + 1) * V, V, (z2 - z + 1) * V), Position = center + Vector3.new((x + x2) / 2 * V, y * V, (z + z2) / 2 * V),
						Color = shade(color, layerShade + rng:NextNumber(-0.04, 0.04)), Material = mat or Enum.Material.Grass })
				end
			end
		end
	end
	for _ = 1, bumps or 0 do
		local th = rng:NextNumber(0, math.pi * 2)
		local ph = rng:NextNumber(-0.4, 1.2)
		local bx = math.floor(math.cos(th) * math.cos(ph) * (rx + 0.6) + 0.5)
		local by = math.floor(math.sin(ph) * (ry + 0.6) + 0.5)
		local bz = math.floor(math.sin(th) * math.cos(ph) * (rz + 0.6) + 0.5)
		deco({ Name = "Leaves", Size = Vector3.new(V, V, V), Position = center + Vector3.new(bx * V, by * V, bz * V),
			Color = shade(color, (by > 0) and rng:NextNumber(0.14, 0.22) or rng:NextNumber(-0.14, 0.04)), Material = mat or Enum.Material.Grass })
	end
end
local CROWNS = { C(105, 200, 60), C(85, 178, 48), C(130, 210, 70), C(255, 160, 205), C(255, 180, 90) }
local TRUNK = C(110, 75, 45)
local function trunk(pos, w, h, color)
	newPart({ Name = "Trunk", Size = Vector3.new(w, h, w), Position = pos + Vector3.new(0, h / 2, 0), Color = color or TRUNK, Material = Enum.Material.Wood })
end
local function tree(pos, scale, kind)
	local V = 1.25 * (scale or 1)
	kind = kind or "round"
	if kind == "round" then
		local color = CROWNS[rng:NextInteger(1, 3)]
		if rng:NextNumber() < 0.2 then color = CROWNS[rng:NextInteger(4, 5)] end
		-- простое круглое дерево: ствол и крона из трёх шаров
		trunk(pos, 1.1 * V, 5 * V)
		local top = pos + Vector3.new(0, 6.4 * V, 0)
		deco({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(6.4 * V, 6.4 * V, 6.4 * V), Position = top, Color = color, Material = Enum.Material.Plastic })
		deco({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(4.2 * V, 4.2 * V, 4.2 * V), Position = top + Vector3.new(2.4 * V, -1.2 * V, 0.9 * V), Color = shade(color, -0.08), Material = Enum.Material.Plastic })
		deco({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(3.8 * V, 3.8 * V, 3.8 * V), Position = top + Vector3.new(-2.2 * V, -0.8 * V, -1.1 * V), Color = shade(color, 0.07), Material = Enum.Material.Plastic })
	elseif kind == "pine" or kind == "snow" then
		trunk(pos, 1.1 * V, 3 * V)
		local y = 2 * V
		for t, w in ipairs({ 7, 5, 5, 3, 3, 1 }) do
			local c = (kind == "snow") and ((t % 2 == 0) and C(245, 248, 255) or C(60, 120, 80)) or shade(C(60, 140, 60), -0.12 + t * 0.045)
			deco({ Name = "Leaves", Size = Vector3.new(w * V, V, w * V), Position = pos + Vector3.new(0, y + V / 2, 0), Color = c,
				Material = (kind == "snow" and t % 2 == 0) and Enum.Material.Snow or Enum.Material.Grass })
			y = y + V
		end
	elseif kind == "acacia" then
		trunk(pos, 0.9 * V, 6 * V, C(130, 90, 55))
		for _, sd in ipairs({ -1, 1 }) do
			deco({ Name = "Branch", Size = Vector3.new(0.7 * V, 3 * V, 0.7 * V), CFrame = CFrame.new(pos + Vector3.new(sd * 1.2 * V, 6.8 * V, 0)) * CFrame.Angles(0, 0, sd * -0.6), Color = C(130, 90, 55), Material = Enum.Material.Wood })
		end
		deco({ Name = "Leaves", Size = Vector3.new(11 * V, 1.3 * V, 8 * V), Position = pos + Vector3.new(0, 8.3 * V, 0), Color = C(120, 170, 60), Material = Enum.Material.Grass })
		deco({ Name = "Leaves", Size = Vector3.new(8 * V, 1 * V, 6 * V), Position = pos + Vector3.new(0.5 * V, 9.2 * V, 0.3 * V), Color = C(140, 190, 70), Material = Enum.Material.Grass })
	elseif kind == "jungle" then
		trunk(pos, 1.6 * V, 9 * V, C(95, 70, 45))
		voxelBlob(pos + Vector3.new(0, 10 * V, 0), V, 4, 2, 4, C(40, 150, 60), 12)
		for k = 1, 4 do
			local a = k * 1.57 + 0.4
			deco({ Name = "Vine", Size = Vector3.new(0.3 * V, 5 * V, 0.3 * V), Position = pos + Vector3.new(math.cos(a) * 3.6 * V, 6.5 * V, math.sin(a) * 3.6 * V), Color = C(60, 170, 70) })
		end
	elseif kind == "fern" then
		trunk(pos, 1 * V, 5 * V, C(140, 110, 70))
		for k = 0, 5 do
			local a = k * math.pi / 3
			deco({ Name = "Frond", Size = Vector3.new(1.2 * V, 0.35 * V, 5 * V), CFrame = CFrame.new(pos + Vector3.new(0, 5.2 * V, 0)) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(18), 0, 0) * CFrame.new(0, 0, -2.4 * V),
				Color = (k % 2 == 0) and C(70, 170, 60) or C(95, 195, 75), Material = Enum.Material.Grass })
		end
	elseif kind == "crystal" then
		for k = 1, 5 do
			local h = rng:NextNumber(3, 8) * V * 0.6
			local c = ({ C(170, 110, 255), C(110, 220, 255), C(255, 120, 220) })[rng:NextInteger(1, 3)]
			deco({ Name = "Crystal", Size = Vector3.new(1.2 * V, h, 1.2 * V), CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-2, 2), h / 2 - 0.5, rng:NextNumber(-2, 2))) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 3), rng:NextNumber(-0.35, 0.35)),
				Color = c, Material = Enum.Material.Neon, Transparency = 0.15 })
		end
	end
end
local function rock(pos, s, color)
	deco({ Name = "Rock", Size = Vector3.new(2.4 * s, 1.6 * s, 2 * s), CFrame = CFrame.new(pos + Vector3.new(0, 0.6 * s, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), Color = color or C(160, 155, 150), Material = Enum.Material.Slate })
	deco({ Name = "Rock", Size = Vector3.new(1.3 * s, 1.1 * s, 1.3 * s), CFrame = CFrame.new(pos + Vector3.new(0.9 * s, 0.5 * s, 0.6 * s)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), Color = shade(color or C(160, 155, 150), 0.08), Material = Enum.Material.Slate })
end
local function flowers(pos, n)
	for _ = 1, n do
		local p = pos + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
		deco({ Name = "Stem", Size = Vector3.new(0.15, 0.8, 0.15), Position = p + Vector3.new(0, 0.4, 0), Color = C(70, 160, 50) })
		deco({ Name = "Flower", Size = Vector3.new(0.6, 0.6, 0.6), Position = p + Vector3.new(0, 0.9, 0),
			Color = ({ C(255, 110, 160), C(255, 230, 70), C(255, 255, 255), C(170, 120, 255) })[rng:NextInteger(1, 4)] })
	end
end
-- деревянный забор из столбиков и двух жердей (от a до b)
local function fence(a, b, color, h)
	h = h or 3.4
	local len = (b - a).Magnitude
	local n = math.max(1, math.floor(len / 4 + 0.5))
	local dir = (b - a).Unit
	for i = 0, n do
		local p = a + dir * (len * i / n)
		newPart({ Name = "FencePost", Size = Vector3.new(0.7, h, 0.7), CFrame = CFrame.lookAt(p + Vector3.new(0, h / 2, 0), p + Vector3.new(0, h / 2, 0) + dir), Color = color or WOOD_D, Material = Enum.Material.Wood })
	end
	for _, y in ipairs({ h * 0.45, h * 0.85 }) do
		local mid = (a + b) / 2 + Vector3.new(0, y, 0)
		newPart({ Name = "FenceRail", Size = Vector3.new(0.35, 0.5, len), CFrame = CFrame.lookAt(mid, mid + dir), Color = color and shade(color, 0.08) or WOOD, Material = Enum.Material.WoodPlanks })
	end
end

-- СТЕНЫ ТРАНШЕИ: высокие земляные стены, трава сверху и «сосульки» травы с края
local WALL_H = 24                -- на сколько стены поднимаются над площадью
local HUB_X = 100                -- полуширина площади
local EARTH = C(128, 106, 92)
local TURF = C(92, 204, 58)
local function rimOut(k) return zoneW(k) + 32 end    -- где у зоны k кончается бровка и встаёт стена
-- Грань стены — плоскость: axis "z" — это x = fixed (тянется вдоль z), axis "x" — это z = fixed.
-- out (+1/-1) — в какую сторону от грани уходит земля.
local function drips(axis, fixed, from, to, out, ytop, color)
	local dark = shade(color, -0.14)
	local p = from
	while p < to - 0.5 do
		local w = math.min(2, to - p)
		local r = rng:NextNumber()
		local l = (r < 0.3) and 1 or ((r < 0.58) and 2 or ((r < 0.78) and 3 or rng:NextInteger(4, 8)))
		local pos
		if axis == "z" then pos = Vector3.new(fixed - out * 0.6, ytop - l / 2, p + w / 2) else pos = Vector3.new(p + w / 2, ytop - l / 2, fixed - out * 0.6) end
		deco({ Name = "GrassDrip", Size = (axis == "z") and Vector3.new(1.2, l, w) or Vector3.new(w, l, 1.2), Position = pos,
			Color = (rng:NextNumber() < 0.55) and color or dark, Material = Enum.Material.Plastic })
		p = p + w
	end
end
local function cliff(axis, fixed, from, to, out, yb, top, earth, turf)
	earth = earth or EARTH
	turf = turf or TURF
	local len = to - from
	local mid = (from + to) / 2
	local T = 8
	local function box(name, thick, height, y, off, color, isDeco)
		local props = { Name = name, Color = color, Material = Enum.Material.Plastic,
			Size = (axis == "z") and Vector3.new(thick, height, len) or Vector3.new(len, height, thick),
			Position = (axis == "z") and Vector3.new(fixed + out * off, y, mid) or Vector3.new(mid, y, fixed + out * off) }
		if isDeco then return deco(props) end
		return newPart(props)
	end
	box("CliffWall", T, top - 3 - yb, (yb + top - 3) / 2, T / 2, earth)
	-- грань стены вся в «шпильках», как обычная земля Roblox
	local plate = box("WallFace", 0.4, top - 3 - yb, (yb + top - 3) / 2, -0.2, earth, true)
	if axis == "z" then
		if out > 0 then plate.LeftSurface = Enum.SurfaceType.Studs else plate.RightSurface = Enum.SurfaceType.Studs end
	else
		if out > 0 then plate.FrontSurface = Enum.SurfaceType.Studs else plate.BackSurface = Enum.SurfaceType.Studs end
	end
	-- травяная плита сверху чуть нависает над краем
	box("CliffTurf", T + 1.2, 3.2, top - 1.4, (T - 1.2) / 2, turf)
	drips(axis, fixed, from, to, out, top - 3, turf)
end
-- деревья наверху, за краем стены
local function topTrees(axis, fixed, from, to, out, kind, step)
	for p = from + 6, to - 6, step or 15 do
		for _, d in ipairs({ rng:NextNumber(8, 18), rng:NextNumber(30, 70) }) do
			local q = p + rng:NextNumber(-4, 4)
			local pos = (axis == "z") and Vector3.new(fixed + out * d, WALL_H, q) or Vector3.new(q, WALL_H, fixed + out * d)
			tree(pos, rng:NextNumber(0.75, 1.15), kind)
		end
	end
end

-- ПЛОЩАДЬ: светлый пол в низине, кругом высокие стены
do
	local depth = -CFG.HUB_Z
	newPart({ Name = "HubGround", Size = Vector3.new(HUB_X * 2, 24, depth), CFrame = CFrame.new(0, -13, CFG.HUB_Z / 2), Color = EARTH, Material = Enum.Material.Plastic })
	local floor = newPart({ Name = "HubFloor", Size = Vector3.new(HUB_X * 2, 1, depth), CFrame = CFrame.new(0, -0.5, CFG.HUB_Z / 2), Color = C(232, 235, 240), Material = Enum.Material.Plastic })
	floor.TopSurface = Enum.SurfaceType.Studs
	-- стены площади: слева, справа, сзади и спереди по бокам от входа в каньон
	local O1 = rimOut(1)
	cliff("z", -HUB_X, CFG.HUB_Z, 0, -1, -1, WALL_H)
	cliff("z", HUB_X, CFG.HUB_Z, 0, 1, -1, WALL_H)
	cliff("x", CFG.HUB_Z, -HUB_X - 8, HUB_X + 8, -1, -1, WALL_H)
	cliff("x", 0, -HUB_X - 8, -O1, 1, -1, WALL_H)
	cliff("x", 0, O1, HUB_X + 8, 1, -1, WALL_H)
	topTrees("z", -HUB_X, CFG.HUB_Z, 0, -1, "round")
	topTrees("z", HUB_X, CFG.HUB_Z, 0, 1, "round")
	topTrees("x", CFG.HUB_Z, -HUB_X - 30, HUB_X + 30, -1, "round")
	-- песчаный уступ в клетку: обрыв от площади к дну первой зоны
	local W1, D1 = zoneW(1), zoneD(1)
	for ix = 0, W1 * 2 / 4 - 1 do
		for iy = 0, math.ceil((D1 + 2) / 4) - 1 do
			local blk = newPart({ Name = "SandLedge", Size = Vector3.new(4, 4, 1), CFrame = CFrame.new(-W1 + 2 + ix * 4, -2 - iy * 4, 0.5),
				Color = ((ix + iy) % 2 == 0) and C(238, 208, 135) or C(222, 188, 110), Material = Enum.Material.Sand })
			blk.BackSurface = Enum.SurfaceType.Studs
		end
	end
	newPart({ Name = "Path", Size = Vector3.new(12, 0.3, depth - 12), CFrame = CFrame.new(0, 0.1, CFG.HUB_Z / 2 - 6), Color = C(226, 206, 160), Material = Enum.Material.Sand })
	-- ВОРОТА-ПОРТАЛ над дорожкой к каньону: каменная полукруглая арка с неоновой каймой
	local AR, AY, AZ = 10, 7, -16
	for _, sd in ipairs({ -1, 1 }) do
		for j = 0, 3 do
			newPart({ Name = "ArchStone", Size = Vector3.new(3.2, 1.75, 3.2), CFrame = CFrame.new(sd * AR, 0.875 + j * 1.75, AZ),
				Color = (j % 2 == 0) and C(236, 232, 224) or C(200, 194, 186), Material = Enum.Material.Plastic })
		end
	end
	for j = 0, 10 do
		local a = math.pi * j / 10
		newPart({ Name = "ArchStone", Size = Vector3.new(3.2, 3.2, 3.2), CFrame = CFrame.new(math.cos(a) * AR, AY + math.sin(a) * AR, AZ) * CFrame.Angles(0, 0, a),
			Color = (j % 2 == 0) and C(236, 232, 224) or C(200, 194, 186), Material = Enum.Material.Plastic })
		deco({ Name = "ArchGlow", Size = Vector3.new(0.5, 3.4, 3.4), CFrame = CFrame.new(math.cos(a) * (AR - 1.85), AY + math.sin(a) * (AR - 1.85), AZ) * CFrame.Angles(0, 0, a),
			Color = C(90, 230, 255), Material = Enum.Material.Neon })
	end
	newPart({ Name = "ArchKey", Size = Vector3.new(3.6, 4, 3.8), CFrame = CFrame.new(0, AY + AR + 0.4, AZ), Color = C(255, 200, 60), Material = Enum.Material.Foil })
	local sign = newPart({ Name = "ArchSign", Size = Vector3.new(20, 3.6, 1), CFrame = CFrame.new(0, AY + AR + 4.4, AZ), Color = C(60, 50, 90), Material = Enum.Material.SmoothPlastic })
	surfaceText(sign, Enum.NormalId.Front, "🐾 КАНЬОН ЗВЕРЕЙ 🔪", Color3.new(1, 1, 1), 30)      -- видно со спавна
	surfaceText(sign, Enum.NormalId.Back, "🏡 ЗАГОНЫ • ЛАВКА • МАНЕКЕНЫ", Color3.new(1, 1, 1), 30)
	-- фонари вдоль дорожки
	for z = -150, -30, 30 do
		for _, sd in ipairs({ -1, 1 }) do
			newPart({ Name = "LampPost", Size = Vector3.new(0.7, 8, 0.7), Position = Vector3.new(sd * 8, 4, z), Color = C(60, 55, 70), Material = Enum.Material.Metal })
			newPart({ Name = "LampCap", Size = Vector3.new(1.8, 0.5, 1.8), Position = Vector3.new(sd * 8, 9.9, z), Color = C(60, 55, 70), Material = Enum.Material.Metal })
			local bulb = deco({ Name = "Lamp", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), Position = Vector3.new(sd * 8, 8.9, z), Color = C(255, 225, 150), Material = Enum.Material.Neon })
			local light = Instance.new("PointLight")
			light.Range = 14
			light.Brightness = 1.2
			light.Color = C(255, 215, 150)
			light.Parent = bulb
		end
		-- флажки-гирлянда над дорожкой
		local cols = { C(255, 80, 80), C(255, 200, 50), C(80, 200, 100), C(70, 150, 255), C(200, 110, 255) }
		for i = 0, 7 do
			local x = -7 + i * 2
			deco({ Name = "Flag", Size = Vector3.new(1.3, 1.3, 0.15), CFrame = CFrame.new(x, 9.1, z) * CFrame.Angles(0, 0, math.pi / 4), Color = cols[i % 5 + 1], Material = Enum.Material.Fabric })
		end
		deco({ Name = "Rope", Size = Vector3.new(16, 0.12, 0.12), Position = Vector3.new(0, 9.75, z), Color = C(240, 240, 240) })
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CFrame.new(0, 0.4, -30) * CFrame.Angles(0, math.pi, 0)   -- лицом к каньону
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = MAP
	-- конец каньона: глухая стена во всю высоту, за ней гора
	local O8, D8 = rimOut(ZONE_COUNT), zoneD(ZONE_COUNT)
	cliff("x", CFG.END_Z, -O8 - 8, O8 + 8, 1, -D8 - 2, WALL_H)
	for k = 0, 6 do
		local w = 70 - k * 9
		deco({ Name = "Mountain", Size = Vector3.new(w, 8, 26 - k * 2.5), Position = Vector3.new(0, WALL_H + 4 + k * 8, CFG.END_Z + 34), Color = shade(C(80, 70, 110), k * 0.04), Material = Enum.Material.Slate })
	end
	deco({ Name = "MountainGlow", Size = Vector3.new(8, 6, 8), Position = Vector3.new(0, WALL_H + 60, CFG.END_Z + 34), Color = C(255, 120, 220), Material = Enum.Material.Neon })
end

-- КАНЬОН: 8 зон, у каждой свои цвета, глубина и ширина
local GATES = {}          -- [k] = { parts }
local BRIDGES = {}        -- [k] = CFrame, куда телепортировать
for k = 1, ZONE_COUNT do
	local W, D, z0 = ZW[k].W, ZW[k].D, ZW[k].z0
	local th = ZONES[k]
	local L = CFG.ZL
	local model = Instance.new("Model")
	model.Name = "Zone" .. k
	BUILD_PARENT = model
	local topMat = (th.tree == "snow") and Enum.Material.Snow or ((th.tree == "acacia") and Enum.Material.Sand or ((th.tree == "crystal") and Enum.Material.Slate or Enum.Material.Grass))
	for _, sd in ipairs({ -1, 1 }) do
		local width = rimOut(k) - W
		newPart({ Name = "Cliff", Size = Vector3.new(width, D + 6, L), CFrame = CFrame.new(sd * (W + width / 2), -1 - (D + 6) / 2, z0 + L / 2), Color = th.wall, Material = Enum.Material.Plastic })
		newPart({ Name = "Rim", Size = Vector3.new(width, 1, L), CFrame = CFrame.new(sd * (W + width / 2), -0.5, z0 + L / 2), Color = th.top, Material = topMat })
		-- полосы земли со «шпильками» на стене обрыва
		for j = 0, math.floor(D / 3) do
			local band = newPart({ Name = "WallBand", Size = Vector3.new(0.4, 3, L), CFrame = CFrame.new(sd * (W - 0.2), -1.5 - j * 3, z0 + L / 2),
				Color = shade(th.wall, (j % 2 == 0) and 0.06 or -0.05), Material = Enum.Material.Plastic, CanCollide = false })
			if sd < 0 then band.RightSurface = Enum.SurfaceType.Studs else band.LeftSurface = Enum.SurfaceType.Studs end
		end
		-- травяной козырёк над обрывом
		deco({ Name = "Lip", Size = Vector3.new(1.4, 1.3, L), CFrame = CFrame.new(sd * (W - 0.4), -0.55, z0 + L / 2), Color = shade(th.top, -0.05), Material = topMat })
		-- край обрыва: низкий заборчик и невидимая стена (в каньон не упасть)
		drips("z", sd * W, z0 + 9, z0 + L, sd, -1.2, shade(th.top, -0.05))
		-- высокая стена траншеи за бровкой
		cliff("z", sd * rimOut(k), z0, z0 + L, sd, -1, WALL_H)
		topTrees("z", sd * rimOut(k), z0, z0 + L, sd, th.tree, 16)
		fence(Vector3.new(sd * (W + 0.9), 0, z0 + 10), Vector3.new(sd * (W + 0.9), 0, z0 + L), shade(th.wall, -0.25), 2.6)
		wall(Vector3.new(1, 16, L - 9), CFrame.new(sd * (W + 0.5), 8, z0 + 9 + (L - 9) / 2), "EdgeWall")
	end
	-- ступенька стены там, где каньон становится шире
	if k > 1 and rimOut(k) > rimOut(k - 1) then
		local Op, Ok = rimOut(k - 1), rimOut(k)
		cliff("x", z0, -Ok - 8, -Op, -1, -1, WALL_H)
		cliff("x", z0, Op, Ok + 8, -1, -1, WALL_H)
	end
	-- дно в клетку
	for ix = 0, W * 2 / 8 - 1 do
		for iz = 0, L / 8 - 1 do
			local tile = newPart({ Name = "Floor", Size = Vector3.new(8, 2, 8), CFrame = CFrame.new(-W + 4 + ix * 8, -D - 1, z0 + 4 + iz * 8),
				Color = th.floor[(ix + iz) % 2 + 1], Material = Enum.Material.Plastic })
			tile.TopSurface = Enum.SurfaceType.Studs
		end
	end
	-- перегородка между зонами на дне (под мостом)
	if k > 1 then
		newPart({ Name = "Divider", Size = Vector3.new(W * 2, 6, 3), CFrame = CFrame.new(0, -D + 2, z0 + 1.5), Color = shade(th.wall, -0.15), Material = Enum.Material.Slate })
	end
	-- кусты и камни на дне
	for _ = 1, 5 do
		local p = Vector3.new(rng:NextNumber(-W + 5, W - 5), -D, z0 + rng:NextNumber(14, L - 6))
		if rng:NextNumber() < 0.5 then rock(p, rng:NextNumber(0.8, 1.4), shade(th.wall, 0.1)) else
			if th.tree == "crystal" then tree(p, 0.6, "crystal") else voxelBlob(p + Vector3.new(0, 1, 0), 1.1, 1, 1, 1, shade(th.top, -0.1), 3) end
		end
	end
	-- МОСТ-ПЛОЩАДКА в начале зоны: отсюда удобно кидать вдоль каньона
	local bz = z0 + 4.5
	newPart({ Name = "Bridge", Size = Vector3.new(W * 2 + 2, 1, 9), CFrame = CFrame.new(0, -0.5, bz), Color = WOOD, Material = Enum.Material.WoodPlanks })
	for _, x in ipairs({ -W * 0.5, 0, W * 0.5 }) do
		newPart({ Name = "BridgeBeam", Size = Vector3.new(1.2, 1.2, 9.4), CFrame = CFrame.new(x, -1.4, bz), Color = WOOD_D, Material = Enum.Material.Wood })
	end
	for _, ez in ipairs(k > 1 and { z0 + 0.3, z0 + 8.7 } or { z0 + 8.7 }) do
		for x = -W, W, 4 do
			newPart({ Name = "RailPost", Size = Vector3.new(0.6, 3.4, 0.6), CFrame = CFrame.new(x, 1.7, ez), Color = WOOD_D, Material = Enum.Material.Wood })
		end
		newPart({ Name = "Rail", Size = Vector3.new(W * 2, 0.5, 0.5), CFrame = CFrame.new(0, 3.2, ez), Color = WOOD, Material = Enum.Material.WoodPlanks })
		wall(Vector3.new(W * 2, 16, 1), CFrame.new(0, 8, ez + ((ez > bz) and 0.5 or -0.5)), "BridgeWall")
	end
	-- таблички с названием зоны у моста
	for _, sd in ipairs({ -1, 1 }) do
		newPart({ Name = "SignPost", Size = Vector3.new(0.8, 7, 0.8), CFrame = CFrame.new(sd * (W + 4), 3.5, z0 + 11), Color = WOOD_D, Material = Enum.Material.Wood })
		local board = newPart({ Name = "ZoneSign", Size = Vector3.new(9, 3, 0.6), CFrame = CFrame.new(sd * (W + 4), 6, z0 + 11) * CFrame.Angles(0, sd * 0.5, 0), Color = shade(th.wall, -0.15), Material = Enum.Material.WoodPlanks })
		surfaceText(board, Enum.NormalId.Front, "ЗОНА " .. k .. " • " .. th.name, Color3.new(1, 1, 1), 30)
	end
	BRIDGES[k] = CFrame.new(rng:NextNumber(-4, 4), 3, bz) * CFrame.Angles(0, math.pi, 0)
	-- ВОРОТА В ЗОНУ на обоих краях (запертые видны красным полем; клиент открывает свои)
	if k > 1 then
		local Wp = ZW[k - 1].W
		GATES[k] = {}
		for _, sd in ipairs({ -1, 1 }) do
			local width = rimOut(k - 1) - Wp
			local field = newPart({ Name = "ZoneGate", Size = Vector3.new(width, 16, 1), CFrame = CFrame.new(sd * (Wp + width / 2), 8, z0 - 1),
				Color = C(255, 70, 70), Material = Enum.Material.ForceField, Transparency = 0.2 })
			field.CanTouch = false
			field:SetAttribute("Zone", k)
			CollectionService:AddTag(field, "ZoneGate")
			table.insert(GATES[k], field)
			local ax = sd * (Wp + 15)
			for _, dx in ipairs({ -9, 9 }) do
				newPart({ Name = "GatePost", Size = Vector3.new(2, 14, 2), CFrame = CFrame.new(ax + dx, 7, z0 - 1), Color = shade(th.wall, -0.2), Material = Enum.Material.Slate })
				newPart({ Name = "GateCap", Size = Vector3.new(2.6, 1.2, 2.6), CFrame = CFrame.new(ax + dx, 14.6, z0 - 1), Color = C(255, 200, 60), Material = Enum.Material.Foil })
			end
			local top = newPart({ Name = "GateSign", Size = Vector3.new(20, 3.6, 1.2), CFrame = CFrame.new(ax, 15.5, z0 - 1), Color = shade(th.wall, -0.1), Material = Enum.Material.WoodPlanks })
			local text = "🔒 ЗОНА " .. k .. " • " .. th.name
			surfaceText(top, Enum.NormalId.Front, text, Color3.new(1, 1, 1), 30)
			surfaceText(top, Enum.NormalId.Back, "ЗОНА " .. (k - 1) .. " • " .. ZONES[k - 1].name, Color3.new(1, 1, 1), 30)
			local info = newPart({ Name = "GateInfo", Size = Vector3.new(14, 4, 0.2), CFrame = CFrame.new(ax, 7, z0 - 1.7), Transparency = 1, CanCollide = false })
			surfaceText(info, Enum.NormalId.Front, "$" .. fmt(th.price) .. "  •  🎯 дальность " .. th.range, C(255, 240, 150), 30)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Открыть зону"
			prompt.ObjectText = "Зона " .. k .. " • $" .. fmt(th.price)
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.MaxActivationDistance = 14
			prompt.RequiresLineOfSight = false
			prompt.Parent = info
			prompt:SetAttribute("Zone", k)
			CollectionService:AddTag(prompt, "GatePrompt")
		end
	end
	-- деревья, камни и цветы на краях
	for _, sd in ipairs({ -1, 1 }) do
		for _ = 1, 3 do
			local x = sd * rng:NextNumber(W + 10, rimOut(k) - 5)
			local z = z0 + rng:NextNumber(14, L - 6)
			tree(Vector3.new(x, 0, z), rng:NextNumber(0.9, 1.4), th.tree)
		end
		for _ = 1, 3 do
			rock(Vector3.new(sd * rng:NextNumber(W + 6, rimOut(k) - 4), 0, z0 + rng:NextNumber(12, L - 4)), rng:NextNumber(0.8, 1.6), shade(th.wall, 0.15))
		end
		if th.tree ~= "snow" and th.tree ~= "crystal" then flowers(Vector3.new(sd * (W + 7), 0, z0 + rng:NextNumber(16, L - 8)), 5) end
	end
	if th.tree == "fern" then      -- вулкан вдалеке в долине динозавров
		for j = 0, 4 do
			deco({ Name = "Volcano", Size = Vector3.new(30 - j * 5, 6, 30 - j * 5), Position = Vector3.new(-rimOut(k) - 45, WALL_H + 3 + j * 6, z0 + 36), Color = shade(C(90, 70, 60), j * 0.03), Material = Enum.Material.Slate })
		end
		deco({ Name = "Lava", Size = Vector3.new(6, 1, 6), Position = Vector3.new(-rimOut(k) - 45, WALL_H + 30.4, z0 + 36), Color = C(255, 110, 20), Material = Enum.Material.Neon })
	end
	BUILD_PARENT = nil
	model.Parent = MAP
end
-- стены мира
wall(Vector3.new(2, 120, CFG.END_Z + 60 - CFG.HUB_Z), CFrame.new(-CFG.WORLD_X - 1, 50, (CFG.END_Z + 60 + CFG.HUB_Z) / 2))
wall(Vector3.new(2, 120, CFG.END_Z + 60 - CFG.HUB_Z), CFrame.new(CFG.WORLD_X + 1, 50, (CFG.END_Z + 60 + CFG.HUB_Z) / 2))
wall(Vector3.new(CFG.WORLD_X * 2, 120, 2), CFrame.new(0, 50, CFG.HUB_Z - 1))
wall(Vector3.new(CFG.WORLD_X * 2, 120, 2), CFrame.new(0, 50, CFG.END_Z + 40))
-- луга наверху, за краем траншеи: карта не висит в небе
do
	local function top(cx, cz, sx, sz, color)
		newPart({ Name = "Outskirts", Size = Vector3.new(sx, 1, sz), CFrame = CFrame.new(cx, WALL_H - 0.5, cz), Color = color or TURF, Material = Enum.Material.Grass })
	end
	for _, sd in ipairs({ -1, 1 }) do
		top(sd * (HUB_X + 200), CFG.HUB_Z / 2, 400, -CFG.HUB_Z)
		for k = 1, ZONE_COUNT do top(sd * (rimOut(k) + 200), zoneZ0(k) + CFG.ZL / 2, 400, CFG.ZL) end
	end
	top(0, CFG.HUB_Z - 200, HUB_X * 2 + 800, 400)
	top(0, CFG.END_Z + 200, rimOut(ZONE_COUNT) * 2 + 800, 400)
end

-- ЗАГОНЫ ИГРОКОВ: 6 участков рядом друг с другом у правой стены (2 ряда по 3)
local PENS = {}
local PEN_SLOTS = {}
for row = 0, 3 do
	for col = 0, 4 do table.insert(PEN_SLOTS, Vector3.new(-12 + col * 6, 0.4, -10 + row * 6)) end
end
local FENCE = C(168, 142, 116)
for i, spot in ipairs({ { 39, -34 }, { 39, -72 }, { 39, -110 }, { 81, -34 }, { 81, -72 }, { 81, -110 } }) do
	local center = Vector3.new(spot[1], 0, spot[2])
	local cf = CFrame.lookAt(center, center - Vector3.new(1, 0, 0))     -- вход (-Z) смотрит к дорожке
	local model = Instance.new("Model")
	model.Name = "Pen" .. i
	BUILD_PARENT = model
	local accent = ({ C(235, 75, 75), C(70, 140, 255), C(255, 200, 50), C(80, 200, 100), C(170, 100, 255), C(255, 145, 50) })[i]
	deco({ Name = "PenStripe", Size = Vector3.new(30, 0.32, 0.8), CFrame = cf * CFrame.new(0, 0.16, -15.6), Color = accent, Material = Enum.Material.SmoothPlastic })
	local function L(x, z) return (cf * CFrame.new(x, 0, z)).Position end
	fence(L(-18, -17), L(-4, -17), FENCE)
	fence(L(4, -17), L(18, -17), FENCE)
	fence(L(18, -17), L(18, 17), FENCE)
	fence(L(18, 17), L(-18, 17), FENCE)
	fence(L(-18, 17), L(-18, -17), FENCE)
	for _, sx in ipairs({ -5, 5 }) do
		newPart({ Name = "GatePost", Size = Vector3.new(1.4, 8, 1.4), CFrame = cf * CFrame.new(sx, 4, -17), Color = accent, Material = Enum.Material.WoodPlanks })
	end
	local sign = newPart({ Name = "PenSign", Size = Vector3.new(12, 2.4, 0.6), CFrame = cf * CFrame.new(0, 8.6, -17), Color = shade(accent, -0.25), Material = Enum.Material.WoodPlanks })
	local signText = surfaceText(sign, Enum.NormalId.Front, "🏡 Свободный загон", Color3.new(1, 1, 1), 30)
	newPart({ Name = "Trough", Size = Vector3.new(5, 1.2, 1.6), CFrame = cf * CFrame.new(-14, 0.9, 14), Color = WOOD, Material = Enum.Material.WoodPlanks })
	deco({ Name = "Water", Size = Vector3.new(4.4, 0.2, 1.1), CFrame = cf * CFrame.new(-14, 1.45, 14), Color = C(80, 170, 240), Material = Enum.Material.Glass, Transparency = 0.2 })
	newPart({ Name = "Hay", Size = Vector3.new(3, 2, 2), CFrame = cf * CFrame.new(15, 1.3, 14), Color = C(240, 205, 100), Material = Enum.Material.Fabric })
	-- ЗОЛОТАЯ МЕТКА над участком: голова хозяина в круге
	local anchor = deco({ Name = "PenMarker", Size = Vector3.new(1, 1, 1), CFrame = cf * CFrame.new(0, 17, 0), Transparency = 1 })
	local marker = Instance.new("BillboardGui")
	marker.Size = UDim2.new(10, 0, 12.5, 0)
	marker.LightInfluence = 0
	marker.MaxDistance = 260
	marker.Enabled = false
	local mName = Instance.new("TextLabel")
	mName.BackgroundTransparency = 1
	mName.Size = UDim2.new(1.6, 0, 0.16, 0)
	mName.Position = UDim2.new(-0.3, 0, 0, 0)
	mName.Font = FONT
	mName.TextScaled = true
	mName.TextColor3 = Color3.new(1, 1, 1)
	mName.Text = ""
	local mStroke = Instance.new("UIStroke")
	mStroke.Thickness = 2
	mStroke.Color = C(20, 18, 30)
	mStroke.Parent = mName
	mName.Parent = marker
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.new(1, 0, 0.14, 0)
	arrow.Position = UDim2.new(0, 0, 0.17, 0)
	arrow.Font = FONT
	arrow.TextScaled = true
	arrow.Text = "▼"
	arrow.TextColor3 = C(255, 200, 40)
	arrow.Parent = marker
	local ring = Instance.new("Frame")
	ring.Size = UDim2.new(0.8, 0, 0.64, 0)
	ring.Position = UDim2.new(0.1, 0, 0.33, 0)
	ring.BackgroundColor3 = C(255, 196, 40)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.Parent = ring
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(1, 0)
	ringCorner.Parent = ring
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Thickness = 3
	ringStroke.Color = C(255, 245, 200)
	ringStroke.Parent = ring
	ring.Parent = marker
	local face = Instance.new("ImageLabel")
	face.Size = UDim2.new(0.82, 0, 0.82, 0)
	face.Position = UDim2.new(0.09, 0, 0.09, 0)
	face.BackgroundColor3 = C(255, 236, 190)
	local faceCorner = Instance.new("UICorner")
	faceCorner.CornerRadius = UDim.new(1, 0)
	faceCorner.Parent = face
	face.Parent = ring
	marker.Parent = anchor
	BUILD_PARENT = nil
	model.Parent = MAP
	-- звери загона живут в отдельной модели: одна цветная обводка на всех (Highlight их не больше 31 на экране)
	local pets = Instance.new("Model")
	pets.Name = "PenPets" .. i
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 1
	hl.OutlineColor = shade(accent, 0.3)
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = pets
	pets.Parent = LIVE
	local slots = {}
	for s, v in ipairs(PEN_SLOTS) do slots[s] = cf * CFrame.new(v) end
	PENS[i] = { index = i, cf = cf, signText = signText, slots = slots, models = {}, pets = pets, marker = marker, markerName = mName, markerFace = face,
		spawnCF = cf * CFrame.new(0, 3, -21) * CFrame.Angles(0, math.pi, 0) }
end
-- метка хозяина над загоном (nil — убрать)
local function setPenMarker(pen, player)
	pen.marker.Enabled = player ~= nil
	if player then
		pen.markerName.Text = "Загон игрока " .. player.DisplayName
		pen.markerFace.Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150"
	end
end

-- ЛАВКА НОЖЕЙ (слева от дорожки)
do
	local cf = CFrame.lookAt(Vector3.new(-78, 0, -50), Vector3.new(0, 0, -50))
	local model = Instance.new("Model")
	model.Name = "KnifeShop"
	BUILD_PARENT = model
	local function P(props, lcf) props.CFrame = cf * lcf return newPart(props) end
	local color = C(255, 150, 40)
	P({ Name = "ShopFloor", Size = Vector3.new(18, 0.6, 12), Color = WOOD_D, Material = Enum.Material.WoodPlanks }, CFrame.new(0, 0.3, 0))
	P({ Name = "ShopBack", Size = Vector3.new(18, 10, 1), Color = WOOD, Material = Enum.Material.WoodPlanks }, CFrame.new(0, 5.6, 5.5))
	for _, sx in ipairs({ -8.6, 8.6 }) do
		P({ Name = "ShopPost", Size = Vector3.new(1.2, 10, 1.2), Color = WOOD_D, Material = Enum.Material.Wood }, CFrame.new(sx, 5.6, -5))
		P({ Name = "ShopSide", Size = Vector3.new(0.8, 10, 10), Color = WOOD, Material = Enum.Material.WoodPlanks }, CFrame.new(sx, 5.6, 0.5))
	end
	P({ Name = "Counter", Size = Vector3.new(15, 3.4, 2.2), Color = color, Material = Enum.Material.WoodPlanks }, CFrame.new(0, 2.3, -3.6))
	P({ Name = "CounterTop", Size = Vector3.new(15.6, 0.5, 2.8), Color = WOOD, Material = Enum.Material.WoodPlanks }, CFrame.new(0, 4.2, -3.6))
	for i = 0, 8 do
		local c = (i % 2 == 0) and Color3.new(1, 1, 1) or color
		P({ Name = "Awning", Wedge = true, Size = Vector3.new(2.1, 2.4, 7.6), Color = c, Material = Enum.Material.Fabric }, CFrame.new(-8.4 + i * 2.1, 11.8, -2.4))
		P({ Name = "AwningTooth", Shape = Enum.PartType.Ball, Size = Vector3.new(2.1, 2.1, 2.1), Color = c, Material = Enum.Material.Fabric }, CFrame.new(-8.4 + i * 2.1, 10.7, -6.15))
	end
	local sign = P({ Name = "ShopSign", Size = Vector3.new(16, 4, 0.8), Color = shade(color, -0.3), Material = Enum.Material.WoodPlanks }, CFrame.new(0, 15.2, 2))
	surfaceText(sign, Enum.NormalId.Front, "🔪 НОЖИ", Color3.new(1, 1, 1), 30)
	P({ Name = "SignGlow", Size = Vector3.new(17, 4.8, 0.3), Color = C(255, 190, 80), Material = Enum.Material.Neon }, CFrame.new(0, 15.2, 2.5))
	for _, sx in ipairs({ -7.6, 7.6 }) do
		P({ Name = "Lantern", Size = Vector3.new(1.2, 1.6, 1.2), Color = C(255, 210, 120), Material = Enum.Material.Neon }, CFrame.new(sx, 8.6, -5.9))
		P({ Name = "LanternCap", Size = Vector3.new(1.5, 0.4, 1.5), Color = C(60, 45, 35), Material = Enum.Material.Wood }, CFrame.new(sx, 9.6, -5.9))
	end
	-- доска с ножами за прилавком
	local board = P({ Name = "KnifeBoard", Size = Vector3.new(15, 7, 0.4), Color = C(70, 60, 55), Material = Enum.Material.WoodPlanks }, CFrame.new(0, 7.4, 4.9))
	board.CanQuery = false
	for i = 1, 12 do
		local col = (i - 1) % 6
		local row = math.floor((i - 1) / 6)
		buildArt(ART.knives[i], cf * CFrame.new(-6.2 + col * 2.5, 7.8 - row * 3.2, 4.5) * CFrame.Angles(0, 0, math.rad(-90)) * CFrame.Angles(0, math.rad(90), 0), 0.6, model, true)
	end
	-- кузнец: блочный человечек в фартуке
	local SKIN = C(255, 205, 150)
	local kc = cf * CFrame.new(0, 0.6, -0.6)
	local function kp(name, size, lcf, col, mat)
		return newPart({ Name = name, Size = size, CFrame = kc * lcf, Color = col, Material = mat or Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false })
	end
	for _, sx in ipairs({ -0.5, 0.5 }) do
		kp("Boot", Vector3.new(0.95, 0.55, 1.2), CFrame.new(sx, 0.28, -0.1), C(60, 45, 35))
		kp("Leg", Vector3.new(0.92, 1.5, 0.92), CFrame.new(sx, 1.3, 0), C(70, 70, 85), Enum.Material.Fabric)
	end
	kp("Torso", Vector3.new(2, 1.9, 1), CFrame.new(0, 3.1, 0), C(180, 60, 50), Enum.Material.Fabric)
	kp("Apron", Vector3.new(1.6, 2.4, 0.12), CFrame.new(0, 2.3, -0.58), C(95, 70, 50), Enum.Material.Leather)
	for _, sx in ipairs({ -1.48, 1.48 }) do
		kp("Arm", Vector3.new(0.96, 1.9, 0.96), CFrame.new(sx, 3.05, 0), SKIN)
	end
	local head = kp("Head", Vector3.new(2, 1.2, 1.2), CFrame.new(0, 4.65, 0), SKIN)
	local hmesh = Instance.new("SpecialMesh")
	hmesh.MeshType = Enum.MeshType.Head
	hmesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	hmesh.Parent = head
	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head
	kp("Beard", Vector3.new(1.6, 0.8, 0.3), CFrame.new(0, 4.1, -0.65), C(120, 70, 40), Enum.Material.Fabric)
	kp("Bandana", Vector3.new(2.3, 0.5, 1.4), CFrame.new(0, 5.35, 0), C(220, 50, 50), Enum.Material.Fabric)
	billboard(head, "Кузнец Гриша", C(255, 235, 140), UDim2.new(0, 190, 0, 34), Vector3.new(0, 3.2, 0), 60)
	local promptPart = P({ Name = "ShopPrompt", Size = Vector3.new(2, 2, 2), Transparency = 1, CanCollide = false }, CFrame.new(0, 3, -5.5))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Открыть лавку"
	prompt.ObjectText = "Ножи"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPart
	prompt.Triggered:Connect(function(plr) R.OpenShop:FireClient(plr, "knives") end)
	for _, sd in ipairs({ -1, 1 }) do
		P({ Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 2.6, 2.6), Color = C(140, 90, 50), Material = Enum.Material.Wood }, CFrame.new(sd * 11, 1.5, -2) * CFrame.Angles(0, 0, math.pi / 2))
		P({ Name = "Anvil", Size = Vector3.new(2.6, 1.2, 1.2), Color = C(70, 70, 80), Material = Enum.Material.Metal }, CFrame.new(sd * 11, 3.6, -2))
	end
	BUILD_PARENT = nil
	model.Parent = MAP
end

-- ТРЕНИРОВКА ДАЛЬНОСТИ: коврик и 4 манекена всё дальше
local DUMMY_POS = {}
do
	local mat = Vector3.new(-45, 0, -96)
	newPart({ Name = "ThrowMat", Size = Vector3.new(16, 0.3, 6), CFrame = CFrame.new(mat + Vector3.new(0, 0.15, 0)), Color = C(70, 140, 230), Material = Enum.Material.Fabric })
	deco({ Name = "MatLine", Size = Vector3.new(16, 0.32, 0.5), CFrame = CFrame.new(mat + Vector3.new(0, 0.16, -3)), Color = Color3.new(1, 1, 1) })
	local board = newPart({ Name = "TrainSign", Size = Vector3.new(14, 4, 0.6), CFrame = CFrame.new(mat + Vector3.new(0, 7, 5)) * CFrame.Angles(0, math.pi, 0), Color = C(70, 140, 230), Material = Enum.Material.WoodPlanks })
	for _, sx in ipairs({ -6, 6 }) do
		newPart({ Name = "SignPost", Size = Vector3.new(0.8, 9, 0.8), CFrame = CFrame.new(mat + Vector3.new(sx, 4.5, 5.4)), Color = WOOD_D, Material = Enum.Material.Wood })
	end
	surfaceText(board, Enum.NormalId.Front, "🎯 ТРЕНИРОВКА ДАЛЬНОСТИ", Color3.new(1, 1, 1), 30)
	for i, d in ipairs(DUMMIES) do
		local pos = mat + Vector3.new(({ -5, -1.5, 2, 5.5 })[i], 0, -3 - d.dist)
		local model = Instance.new("Model")
		model.Name = "Dummy" .. i
		local first = buildArt(ART.dummy[1], CFrame.new(pos) * CFrame.Angles(0, math.pi, 0), 1, model, true)
		model.PrimaryPart = first
		model:SetAttribute("Dummy", i)
		model.Parent = MAP
		CollectionService:AddTag(model, "Dummy")
		billboard(first, "+" .. d.gain .. " 🎯  (нужно " .. d.dist .. ")", C(255, 240, 150), UDim2.new(0, 200, 0, 34), Vector3.new(0, 8.5, 0), 120)
		DUMMY_POS[i] = pos + Vector3.new(0, 4, 0)
	end
end

-- ДОСКИ РЕКОРДОВ за спавном
local BOARDS = {}
for i, info in ipairs({ { "💰 БОГАЧИ", C(80, 200, 70) }, { "🐾 ЗВЕРОЛОВЫ", C(255, 150, 40) } }) do
	local cf = CFrame.new((i == 1) and -25 or 25, 0, -8)     -- у арки, лицом к спавну
	for _, sx in ipairs({ -6.6, 6.6 }) do
		newPart({ Name = "BoardLeg", Size = Vector3.new(1, 18, 1), CFrame = cf * CFrame.new(sx, 9, 0), Color = WOOD_D, Material = Enum.Material.Wood })
	end
	local board = newPart({ Name = "Board", Size = Vector3.new(13, 14, 0.8), CFrame = cf * CFrame.new(0, 10.5, 0), Color = C(45, 40, 70) })
	newPart({ Name = "BoardTop", Size = Vector3.new(14.4, 2.6, 1.2), CFrame = cf * CFrame.new(0, 18.4, 0), Color = info[2], Material = Enum.Material.WoodPlanks })
	surfaceText(newPart({ Name = "BoardTitle", Size = Vector3.new(13, 2.2, 0.2), CFrame = cf * CFrame.new(0, 18.4, -0.75), Transparency = 1, CanCollide = false }),
		Enum.NormalId.Front, info[1], Color3.new(1, 1, 1), 30)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	sg.LightInfluence = 0
	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Size = UDim2.new(0.92, 0, 0.94, 0)
	list.Position = UDim2.new(0.04, 0, 0.03, 0)
	list.Parent = sg
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0.01, 0)
	lay.Parent = list
	sg.Parent = board
	BOARDS[i] = list
end
-- деревья и цветы на площади
for _, p in ipairs({ { -88, -150 }, { -20, -154 }, { -88, -18 }, { -62, -22 }, { -86, -100 } }) do
	tree(Vector3.new(p[1], 0, p[2]), rng:NextNumber(1, 1.4), "round")
end

---------------------------------------------------------------------
-- ДАННЫЕ ИГРОКОВ
---------------------------------------------------------------------
local store
pcall(function() store = DataStoreService:GetDataStore("BeastCatcher_v1") end)
local G = {
	data = {},          -- [player] = таблица сохранения
	penOf = {},         -- [player] = pen
	nextThrow = {},     -- [player] = когда можно снова кидать
	farWarn = {},       -- [player] = когда последний раз писали «далеко»
	wild = {},          -- [id] = дикий зверь
	nextId = 0,
}
local function defaultData()
	return { money = 0, range = CFG.START_RANGE, knife = 1, knifeMax = 1, zone = 1, pen = {}, cap = CFG.PEN_START,
		found = {}, caught = 0, last = os.time(), hand = {} }
end
local function loadData(player)
	local data
	if store then
		local ok, saved = pcall(function() return store:GetAsync("P_" .. player.UserId) end)
		if ok and type(saved) == "table" then data = saved end
	end
	local base = defaultData()
	data = data or base
	for key, v in pairs(base) do
		if data[key] == nil then data[key] = v end
	end
	return data
end
local function saveData(player)
	local data = G.data[player]
	if not data or not store then return end
	data.last = os.time()
	pcall(function() store:SetAsync("P_" .. player.UserId, data) end)
end
local function mutMult(m) return (m and MUTATIONS[m]) and MUTATIONS[m].mult or 1 end
local function animalIncome(e) return math.floor(ANIMALS[e.s].income * (e.z or 1) * mutMult(e.m) + 0.5) end
local function sellValue(e) return animalIncome(e) * CFG.SELL_MULT end
local function totalIncome(data)
	local sum = 0
	for _, e in ipairs(data.pen) do sum = sum + animalIncome(e) end
	return sum
end
local function syncAttrs(player)
	local data = G.data[player]
	if not data then return end
	local found = {}
	for key in pairs(data.found) do table.insert(found, key) end
	player:SetAttribute("Found", table.concat(found, ","))
	player:SetAttribute("Range", data.range)
	player:SetAttribute("Knife", data.knife)
	player:SetAttribute("KnifeMax", data.knifeMax)
	player:SetAttribute("Zone", data.zone)
	player:SetAttribute("Cap", data.cap)
	player:SetAttribute("PenCount", #data.pen)
	player:SetAttribute("Income", totalIncome(data))
	player:SetAttribute("Hand", table.concat(data.hand, ","))
	player:SetAttribute("Money", data.money)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls["Деньги"].Value = data.money
		ls["Поймано"].Value = data.caught
	end
end
local function rootOf(player)
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hum.Health > 0 then return hrp, hum end
	return nil
end

---------------------------------------------------------------------
-- ЗАГОН: звери на своих местах, надписи, кнопка «Продать»
---------------------------------------------------------------------
local SELL     -- продажа зверя (задаётся ниже)
-- раскладка загона: чем меньше зверей, тем они крупнее (до 4 — огромные, как статуи)
local function penLayout(pen, n)
	local L = (n <= 4) and { 2, 2, 14, 13, 2.4 } or ((n <= 6) and { 3, 2, 10.5, 13, 1.9 } or ((n <= 9) and { 3, 3, 10.5, 9.5, 1.55 }
		or ((n <= 12) and { 4, 3, 8, 9.5, 1.25 } or { 5, 4, 6, 6.2, 0.85 })))
	local slots = {}
	for i = 1, n do
		local col, row = (i - 1) % L[1], math.floor((i - 1) / L[1])
		slots[i] = pen.cf * CFrame.new((col - (L[1] - 1) / 2) * L[3], 0.4, (row - (L[2] - 1) / 2) * L[4] + 1)
	end
	pen.slots = slots
	return L[5]
end
local function refreshPen(player)
	local pen = G.penOf[player]
	local data = G.data[player]
	if not pen or not data then return end
	for _, m in pairs(pen.models) do m:Destroy() end
	pen.models = {}
	local mul = penLayout(pen, #data.pen)
	for i, e in ipairs(data.pen) do
		local slotCF = pen.slots[i]
		if slotCF and ANIMALS[e.s] then
			local scale = math.min(4, math.clamp(e.z or 1, 0.8, 2) * mul)
			local model = Instance.new("Model")
			model.Name = "PenAnimal"
			local first = buildArt(ART.animals[e.s], slotCF, scale, model, true, e.m)
			model.PrimaryPart = first
			model.WorldPivot = slotCF
			model:SetAttribute("Owner", player.UserId)
			model:SetAttribute("Slot", i)
			model:SetAttribute("Base", slotCF)
			model:SetAttribute("Sp", e.s)
			model:SetAttribute("Mut", e.m or "")
			model:SetAttribute("Size", e.z or 1)
			model:SetAttribute("Inc", animalIncome(e))
			local a = ANIMALS[e.s]
			local h = ANIMAL_H[e.s] * scale
			local title = (e.m and (MUTATIONS[e.m].name .. " ") or "") .. a.name
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.new(0, 190, 0, 46)
			gui.StudsOffsetWorldSpace = Vector3.new(0, h + 1.6, 0)
			gui.MaxDistance = 60
			gui.LightInfluence = 0
			gui.Adornee = first
			for row, info in ipairs({ { title, e.m and MUTATIONS[e.m].color or RARITIES[a.rarity].color }, { "+$" .. fmt(animalIncome(e)) .. "/с  •  ×" .. string.format("%.2f", e.z or 1), C(120, 255, 120) } }) do
				local l = Instance.new("TextLabel")
				l.BackgroundTransparency = 1
				l.Size = UDim2.new(1, 0, 0.5, 0)
				l.Position = UDim2.new(0, 0, (row - 1) * 0.5, 0)
				l.Font = FONT
				l.TextScaled = true
				l.Text = info[1]
				l.TextColor3 = info[2]
				local st = Instance.new("UIStroke")
				st.Thickness = 2.5
				st.Color = C(20, 18, 30)
				st.Parent = l
				l.Parent = gui
			end
			gui.Parent = model
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Продать за $" .. fmt(sellValue(e))
			prompt.ObjectText = title
			prompt.KeyboardKeyCode = Enum.KeyCode.F
			prompt.HoldDuration = 0.6
			prompt.MaxActivationDistance = math.max(9, 4 + 3.5 * scale)
			prompt.RequiresLineOfSight = false
			prompt.Parent = first
			prompt:SetAttribute("Owner", player.UserId)
			prompt:SetAttribute("Slot", i)
			local slot = i
			prompt.Triggered:Connect(function(who)
				if who == player then SELL(player, slot) end
			end)
			model.Parent = pen.pets
			CollectionService:AddTag(model, "PenAnimal")
			pen.models[i] = model
		end
	end
	pen.signText.Text = "🏡 " .. player.DisplayName .. "  •  " .. #data.pen .. "/" .. data.cap
	syncAttrs(player)
end
local function assignPen(player)
	for _, pen in ipairs(PENS) do
		if not pen.owner then
			pen.owner = player
			G.penOf[player] = pen
			setPenMarker(pen, player)
			return pen
		end
	end
	return nil
end
local function releasePen(player)
	local pen = G.penOf[player]
	if not pen then return end
	for _, m in pairs(pen.models) do m:Destroy() end
	pen.models = {}
	pen.owner = nil
	setPenMarker(pen, nil)
	pen.signText.Text = "🏡 Свободный загон"
	G.penOf[player] = nil
end

---------------------------------------------------------------------
-- ДИКИЕ ЗВЕРИ: бродят по дну своей зоны.
-- Сервер хранит отрезок пути (откуда, куда, когда начал, сколько идти),
-- а плавно двигает модель каждый клиент сам.
---------------------------------------------------------------------
local function zoneBounds(k)
	local z = ZW[k]
	return -z.W + 4, z.W - 4, z.z0 + 14, z.z0 + CFG.ZL - 5, -z.D
end
local function posAt(rec, t)
	local a = (rec.dur > 0) and math.clamp((t - rec.t0) / rec.dur, 0, 1) or 1
	return rec.from:Lerp(rec.to, a)
end
local function setSegment(rec, to, speedMul)
	local now = workspace:GetServerTimeNow()
	local from = posAt(rec, now)
	local x0, x1, z0, z1, y = zoneBounds(rec.zone)
	to = Vector3.new(math.clamp(to.X, x0, x1), y, math.clamp(to.Z, z0, z1))
	rec.from, rec.to, rec.t0 = from, to, now
	rec.dur = (to - from).Magnitude / (ANIMALS[rec.sp].speed * (speedMul or 1))
	rec.rest = now + rec.dur + rng:NextNumber(0.6, 2.6)
	local m = rec.model
	m:SetAttribute("From", from)
	m:SetAttribute("To", to)
	m:SetAttribute("T0", now)
	m:SetAttribute("Dur", rec.dur)
end
local function pickSpecies(k)
	local total = 0
	for _, w in ipairs(SPAWN_WEIGHTS) do total = total + w end
	local r = rng:NextNumber(0, total)
	for j, w in ipairs(SPAWN_WEIGHTS) do
		r = r - w
		if r <= 0 then return (k - 1) * 3 + j end
	end
	return (k - 1) * 3 + 1
end
local function spawnWild(k)
	G.nextId = G.nextId + 1
	local id = G.nextId
	local sp = pickSpecies(k)
	local a = ANIMALS[sp]
	local x0, x1, z0, z1, y = zoneBounds(k)
	local pos = Vector3.new(rng:NextNumber(x0, x1), y, rng:NextNumber(z0, z1))
	local model = Instance.new("Model")
	model.Name = "Wild"
	local base = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local first = buildArt(ART.animals[sp], base, 1, model, true)
	model.PrimaryPart = first
	model.WorldPivot = base
	model:SetAttribute("Id", id)
	model:SetAttribute("Sp", sp)
	model:SetAttribute("Zone", k)
	model:SetAttribute("Hp", a.hp)
	model:SetAttribute("MaxHp", a.hp)
	model:SetAttribute("H", ANIMAL_H[sp])
	-- надпись: имя цветом редкости и полоска здоровья
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = UDim2.new(0, 170, 0, 42)
	gui.StudsOffsetWorldSpace = Vector3.new(0, ANIMAL_H[sp] + 1.8, 0)
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	gui.Adornee = first
	local nameL = Instance.new("TextLabel")
	nameL.BackgroundTransparency = 1
	nameL.Size = UDim2.new(1, 0, 0.55, 0)
	nameL.Font = FONT
	nameL.TextScaled = true
	nameL.Text = a.name
	nameL.TextColor3 = RARITIES[a.rarity].color
	local st = Instance.new("UIStroke")
	st.Thickness = 2.5
	st.Color = C(20, 18, 30)
	st.Parent = nameL
	nameL.Parent = gui
	local back = Instance.new("Frame")
	back.Size = UDim2.new(0.8, 0, 0.3, 0)
	back.Position = UDim2.new(0.1, 0, 0.62, 0)
	back.BackgroundColor3 = C(30, 25, 40)
	back.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = back
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.new(1, 0, 1, 0)
	bar.BackgroundColor3 = C(110, 235, 90)
	bar.BorderSizePixel = 0
	corner:Clone().Parent = bar
	bar.Parent = back
	local hpL = Instance.new("TextLabel")
	hpL.Name = "HpText"
	hpL.BackgroundTransparency = 1
	hpL.Size = UDim2.new(1, 0, 1, 0)
	hpL.Font = FONT
	hpL.TextScaled = true
	hpL.Text = fmt(a.hp)
	hpL.TextColor3 = Color3.new(1, 1, 1)
	hpL.ZIndex = 3
	local st2 = st:Clone()
	st2.Thickness = 1.5
	st2.Parent = hpL
	hpL.Parent = back
	back.Parent = gui
	gui.Parent = model
	local rec = { id = id, sp = sp, zone = k, hp = a.hp, maxHp = a.hp, model = model, bar = bar, hpL = hpL,
		from = pos, to = pos, t0 = workspace:GetServerTimeNow(), dur = 0, rest = 0 }
	model:SetAttribute("From", pos)
	model:SetAttribute("To", pos)
	model:SetAttribute("T0", rec.t0)
	model:SetAttribute("Dur", 0)
	model.Parent = LIVE
	CollectionService:AddTag(model, "Wild")
	G.wild[id] = rec
	return rec
end
for k = 1, ZONE_COUNT do
	for _ = 1, CFG.WILD_PER_ZONE do spawnWild(k) end
end

---------------------------------------------------------------------
-- НОЖ В РУКЕ
---------------------------------------------------------------------
local function giveKnife(player)
	local data = G.data[player]
	if not data then return end
	local ch = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local held = false
	for _, holder in ipairs({ backpack, ch }) do
		if holder then
			for _, t in ipairs(holder:GetChildren()) do
				if t:IsA("Tool") and t.Name == "Нож" then
					if holder == ch then held = true end
					t:Destroy()
				end
			end
		end
	end
	if not backpack then return end
	local tool = Instance.new("Tool")
	tool.Name = "Нож"
	tool.ToolTip = KNIVES[data.knife].name .. " • урон " .. fmt(KNIVES[data.knife].dmg)
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, 0, 0.3)
	buildArt(ART.knives[data.knife], CFrame.new(), 1, tool, false)
	tool.Parent = backpack
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if held and hum then hum:EquipTool(tool) end
end
local function swing(player)
	local ch = player.Character
	local tool = ch and ch:FindFirstChild("Нож")
	if not tool then return end
	tool.Grip = CFrame.new(0, 0, 0.3) * CFrame.Angles(math.rad(-85), 0, 0)
	task.delay(0.15, function() if tool.Parent then tool.Grip = CFrame.new(0, 0, 0.3) end end)
end

---------------------------------------------------------------------
-- КАРТЫ УДАЧИ И ПОИМКА
---------------------------------------------------------------------
local CARD_BY_ID = {}
local CARD_TOTAL = 0
for i, c in ipairs(CARDS) do
	CARD_BY_ID[c.id] = c
	c.index = i
	CARD_TOTAL = CARD_TOTAL + c.weight
end
local function dealCard(player)
	local data = G.data[player]
	local r = rng:NextNumber(0, CARD_TOTAL)
	local pick = CARDS[1]
	for _, c in ipairs(CARDS) do
		r = r - c.weight
		if r <= 0 then pick = c break end
	end
	table.insert(data.hand, pick.id)
	while #data.hand > CFG.HAND do table.remove(data.hand, 1) end
	player:SetAttribute("Hand", table.concat(data.hand, ","))
	R.Card:FireClient(player, pick.id)
end
local function rollCatch(data)
	local size = rng:NextNumber(0.8, 1.25)
	local chance = { gold = MUTATIONS.gold.base, rainbow = MUTATIONS.rainbow.base, diamond = MUTATIONS.diamond.base }
	local luck = 1
	for _, id in ipairs(data.hand) do
		if id == "big" then size = size + 0.25
		elseif id == "giant" then size = size + 0.7
		elseif id == "gold" then chance.gold = chance.gold + 0.12
		elseif id == "rainbow" then chance.rainbow = chance.rainbow + 0.04
		elseif id == "diamond" then chance.diamond = chance.diamond + 0.015
		elseif id == "luck" then luck = luck * 2 end
	end
	local mut
	if rng:NextNumber() < chance.diamond * luck then mut = "diamond"
	elseif rng:NextNumber() < chance.rainbow * luck then mut = "rainbow"
	elseif rng:NextNumber() < chance.gold * luck then mut = "gold" end
	return math.floor(size * 100 + 0.5) / 100, mut
end
local function catchWild(player, rec, pos)
	local data = G.data[player]
	rec.dead = true
	G.wild[rec.id] = nil
	local size, mut = rollCatch(data)
	local cards = #data.hand
	data.hand = {}
	local e = { s = rec.sp, z = size, m = mut }
	data.found[tostring(rec.sp)] = true
	data.caught = data.caught + 1
	local sold = 0
	if #data.pen < data.cap then
		table.insert(data.pen, e)
	else
		sold = sellValue(e)
		data.money = data.money + sold
	end
	R.Caught:FireAllClients(player.UserId, rec.sp, pos, mut, size, animalIncome(e), sold, cards)
	R.Card:FireClient(player, "")
	if sold > 0 then notify(player, "Загон полон! Зверь продан за $" .. fmt(sold) .. ". Купи место в загоне.", C(255, 200, 120)) end
	task.delay(0.1, function() rec.model:Destroy() end)
	refreshPen(player)
	syncAttrs(player)
	task.delay(rng:NextNumber(3, 6), function() spawnWild(rec.zone) end)
end

---------------------------------------------------------------------
-- БРОСОК
---------------------------------------------------------------------
local function flat(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
local function tooFar(player, dist, range)
	if (G.farWarn[player] or 0) > os.clock() then return end
	G.farWarn[player] = os.clock() + 1.2
	notify(player, "Далеко! " .. math.floor(dist) .. " м, а дальность " .. range .. ". Тренируйся на манекенах.", C(255, 160, 120))
end
R.ThrowAt.OnServerEvent:Connect(function(player, kind, id)
	local data = G.data[player]
	local hrp = rootOf(player)
	if not data or not hrp or type(id) ~= "number" then return end
	local now = os.clock()
	if (G.nextThrow[player] or 0) > now then return end
	local from = hrp.Position + Vector3.new(0, 1.5, 0)
	if kind == "wild" then
		local rec = G.wild[id]
		if not rec or rec.dead then return end
		if rec.zone > data.zone then
			notify(player, "Сначала открой зону " .. rec.zone .. "!", C(255, 160, 120))
			return
		end
		local target = posAt(rec, workspace:GetServerTimeNow()) + Vector3.new(0, ANIMAL_H[rec.sp] * 0.5, 0)
		local dist = flat(target, from)
		if dist > data.range + 2 then tooFar(player, dist, data.range) return end
		G.nextThrow[player] = now + CFG.THROW_CD
		local flight = math.clamp((target - from).Magnitude / CFG.KNIFE_SPEED, 0.2, 1.2)
		swing(player)
		R.Throw:FireAllClients(player.UserId, data.knife, from, "wild", id, flight)
		dealCard(player)
		local dmg = KNIVES[data.knife].dmg
		task.delay(flight, function()
			if rec.dead or not G.data[player] then return end
			local pos = posAt(rec, workspace:GetServerTimeNow()) + Vector3.new(0, ANIMAL_H[rec.sp] * 0.5, 0)
			rec.hp = rec.hp - dmg
			R.Hit:FireAllClients(id, math.max(0, rec.hp), rec.maxHp, dmg, pos, player.UserId)
			if rec.hp <= 0 then
				catchWild(player, rec, pos)
				return
			end
			rec.model:SetAttribute("Hp", rec.hp)
			rec.bar.Size = UDim2.new(rec.hp / rec.maxHp, 0, 1, 0)
			rec.bar.BackgroundColor3 = (rec.hp / rec.maxHp > 0.5) and C(110, 235, 90) or ((rec.hp / rec.maxHp > 0.25) and C(255, 200, 50) or C(255, 80, 70))
			rec.hpL.Text = fmt(rec.hp)
			-- раненый зверь отбегает от того, кто кинул
			local away = (pos - from) * Vector3.new(1, 0, 1)
			if away.Magnitude < 0.1 then away = Vector3.new(0, 0, 1) end
			setSegment(rec, pos + away.Unit * rng:NextNumber(8, 14) + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4)), 1.9)
		end)
	elseif kind == "dummy" then
		local d = DUMMIES[id]
		if not d then return end
		local target = DUMMY_POS[id]
		local dist = flat(target, from)
		if data.range < d.dist or dist > data.range + 2 then tooFar(player, math.max(dist, d.dist), data.range) return end
		G.nextThrow[player] = now + CFG.THROW_CD
		local flight = math.clamp(dist / CFG.KNIFE_SPEED, 0.2, 1.2)
		swing(player)
		R.Throw:FireAllClients(player.UserId, data.knife, from, "dummy", id, flight)
		task.delay(flight, function()
			if not G.data[player] then return end
			data.range = math.min(130, data.range + d.gain)
			R.Train:FireClient(player, data.range, d.gain, target)
			syncAttrs(player)
		end)
	end
end)

---------------------------------------------------------------------
-- ПОКУПКИ, ПРОДАЖА, ТЕЛЕПОРТ
---------------------------------------------------------------------
local function unlockZone(player, k)
	local data = G.data[player]
	if not data or type(k) ~= "number" then return end
	local z = ZONES[k]
	if not z or k ~= data.zone + 1 then
		if z and k <= data.zone then notify(player, "Зона уже открыта", C(200, 230, 255)) end
		return
	end
	if data.range < z.range then
		notify(player, "Нужна дальность " .. z.range .. " (у тебя " .. data.range .. "). Тренируйся на манекенах!", C(255, 160, 120))
		return
	end
	if data.money < z.price then
		notify(player, "Не хватает денег: нужно $" .. fmt(z.price), C(255, 160, 120))
		return
	end
	data.money = data.money - z.price
	data.zone = k
	syncAttrs(player)
	notify(player, "🔓 Открыта зона " .. k .. ": " .. z.name .. "!", C(140, 255, 140))
end
R.UnlockZone.OnServerEvent:Connect(unlockZone)
for _, prompt in ipairs(CollectionService:GetTagged("GatePrompt")) do
	prompt.Triggered:Connect(function(player) unlockZone(player, prompt:GetAttribute("Zone")) end)
end
R.BuyKnife.OnServerEvent:Connect(function(player, i)
	local data = G.data[player]
	if not data or type(i) ~= "number" then return end
	local k = KNIVES[i]
	if not k or i ~= data.knifeMax + 1 then return end
	if data.money < k.price then
		notify(player, "Не хватает денег: нужно $" .. fmt(k.price), C(255, 160, 120))
		return
	end
	data.money = data.money - k.price
	data.knifeMax = i
	data.knife = i
	syncAttrs(player)
	giveKnife(player)
	notify(player, "🔪 Новый нож: " .. k.name .. "!", C(255, 230, 120))
end)
R.EquipKnife.OnServerEvent:Connect(function(player, i)
	local data = G.data[player]
	if not data or type(i) ~= "number" or i < 1 or i > data.knifeMax then return end
	data.knife = i
	syncAttrs(player)
	giveKnife(player)
end)
R.BuySlot.OnServerEvent:Connect(function(player)
	local data = G.data[player]
	if not data or data.cap >= CFG.PEN_MAX then return end
	local price = CFG.SLOT_PRICES[(data.cap - CFG.PEN_START) / 2 + 1]
	if not price then return end
	if data.money < price then
		notify(player, "Не хватает денег: нужно $" .. fmt(price), C(255, 160, 120))
		return
	end
	data.money = data.money - price
	data.cap = math.min(CFG.PEN_MAX, data.cap + 2)
	refreshPen(player)
	notify(player, "🏡 Загон больше: " .. data.cap .. " мест", C(140, 255, 140))
end)
local function sellSlot(player, slot)
	local data = G.data[player]
	if not data or type(slot) ~= "number" then return end
	local e = data.pen[slot]
	if not e then return end
	local value = sellValue(e)
	local pen = G.penOf[player]
	local pos = pen and pen.slots[slot] and pen.slots[slot].Position or Vector3.new()
	table.remove(data.pen, slot)
	data.money = data.money + value
	refreshPen(player)
	R.Sold:FireClient(player, value, pos)
end
R.SellAnimal.OnServerEvent:Connect(sellSlot)
SELL = sellSlot
R.Teleport.OnServerEvent:Connect(function(player, where)
	local data = G.data[player]
	local hrp = rootOf(player)
	if not data or not hrp then return end
	if where == "home" then
		local pen = G.penOf[player]
		if pen then hrp.CFrame = pen.spawnCF end
	elseif type(where) == "number" and where >= 1 and where <= data.zone and BRIDGES[where] then
		hrp.CFrame = BRIDGES[where]
	end
end)

---------------------------------------------------------------------
-- ВХОД И ВЫХОД
---------------------------------------------------------------------
local function onCharacter(player, ch)
	local hum = ch:WaitForChild("Humanoid", 10)
	local hrp = ch:WaitForChild("HumanoidRootPart", 10)
	if not hum or not hrp then return end
	hum.WalkSpeed = 22
	task.wait(0.1)
	giveKnife(player)
end
local function onJoin(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local money = Instance.new("IntValue")
	money.Name = "Деньги"
	money.Parent = ls
	local caught = Instance.new("IntValue")
	caught.Name = "Поймано"
	caught.Parent = ls
	ls.Parent = player
	local data = loadData(player)
	if not player.Parent then return end
	G.data[player] = data
	data.hand = {}
	-- доход, пока игрока не было
	local away = math.clamp(os.time() - (data.last or os.time()), 0, CFG.OFFLINE_MAX)
	local earned = 0
	if away > 60 then
		earned = totalIncome(data) * away
		data.money = data.money + earned
	end
	data.last = os.time()
	local pen = assignPen(player)
	if pen then refreshPen(player) else notify(player, "Все загоны на сервере заняты — пойманные звери всё равно сохраняются", C(255, 200, 120)) end
	syncAttrs(player)
	if earned > 0 then
		task.delay(4, function()
			if player.Parent then R.Offline:FireClient(player, earned, away) end
		end)
	end
	player.CharacterAdded:Connect(function(ch) onCharacter(player, ch) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end
end
Players.PlayerAdded:Connect(onJoin)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onJoin, p) end
Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	releasePen(player)
	G.data[player] = nil
	G.nextThrow[player] = nil
	G.farWarn[player] = nil
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do saveData(p) end
end)
task.spawn(function()
	while true do
		task.wait(60)
		for _, p in ipairs(Players:GetPlayers()) do task.spawn(saveData, p) end
	end
end)

---------------------------------------------------------------------
-- ЦИКЛЫ: доход, звери гуляют, ворота, доски рекордов
---------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(1)
		for player, data in pairs(G.data) do
			local inc = totalIncome(data)
			if inc > 0 then
				data.money = data.money + inc
				player:SetAttribute("Money", data.money)
				local ls = player:FindFirstChild("leaderstats")
				if ls then ls["Деньги"].Value = data.money end
			end
		end
	end
end)
task.spawn(function()
	while true do
		task.wait(0.25)
		local now = workspace:GetServerTimeNow()
		for _, rec in pairs(G.wild) do
			if not rec.dead and now >= rec.rest then
				local p = posAt(rec, now)
				local a = rng:NextNumber(0, math.pi * 2)
				setSegment(rec, p + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(6, 18), 1)
			end
		end
	end
end)
-- запертые зоны: кто прошёл без ключа (или упал вниз) — назад на свой мост
task.spawn(function()
	while true do
		task.wait(0.3)
		for player, data in pairs(G.data) do
			local hrp = rootOf(player)
			if hrp then
				local p = hrp.Position
				local nextZ = (data.zone < ZONE_COUNT) and (zoneZ0(data.zone + 1) - 1.5) or math.huge
				if p.Z > nextZ or p.Y < -6 then
					hrp.CFrame = BRIDGES[math.min(data.zone, math.max(1, math.floor(p.Z / CFG.ZL) + 1))] or BRIDGES[1]
				end
			end
		end
	end
end)
local function fillBoard(list, rows)
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("TextLabel") then c:Destroy() end
	end
	for i, row in ipairs(rows) do
		if i > 9 then break end
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = (i % 2 == 0) and 0.85 or 1
		l.BackgroundColor3 = Color3.new(1, 1, 1)
		l.Size = UDim2.new(1, 0, 0.1, 0)
		l.Font = FONT
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = (i == 1) and C(255, 215, 60) or ((i == 2) and C(220, 225, 240) or ((i == 3) and C(230, 160, 90) or Color3.new(1, 1, 1)))
		l.Text = "  " .. i .. ". " .. row[1] .. " — " .. row[2]
		l.LayoutOrder = i
		l.Parent = list
	end
end
task.spawn(function()
	while true do
		local rich, hunters = {}, {}
		for player, data in pairs(G.data) do
			table.insert(rich, { player.DisplayName, "$" .. fmt(data.money), data.money })
			table.insert(hunters, { player.DisplayName, tostring(data.caught), data.caught })
		end
		table.sort(rich, function(a, b) return a[3] > b[3] end)
		table.sort(hunters, function(a, b) return a[3] > b[3] end)
		fillBoard(BOARDS[1], rich)
		fillBoard(BOARDS[2], hunters)
		task.wait(5)
	end
end)

print("Меткий зверолов запущен: " .. ZONE_COUNT .. " зон, " .. #ANIMALS .. " зверей, " .. #KNIVES .. " ножей")
