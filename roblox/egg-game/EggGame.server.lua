--[[
	«ЯЙЦЕЛОМ» — версия 2 (сервер)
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
local SPEED_PER_POINT = 0.08
local SPEED_CAP = 300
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

local EGGS = {
	{
		name = "Лесное яйцо", hp = 25, respawn = 6, guardianSpeed = 20,
		color = Color3.fromRGB(130, 210, 100), spot = Color3.fromRGB(255, 255, 255),
		position = Vector3.new(-9, 5, 262),
		pets = {
			{ name = "Зайчик", chance = 2, rarity = 1, income = 1, body = Color3.fromRGB(245, 245, 245), accent = Color3.fromRGB(255, 170, 195), style = "long" },
			{ name = "Лисёнок", chance = 4, rarity = 2, income = 3, body = Color3.fromRGB(255, 140, 50), accent = Color3.fromRGB(255, 255, 255), style = "pointy" },
			{ name = "Ёжик", chance = 10, rarity = 3, income = 8, body = Color3.fromRGB(125, 90, 65), accent = Color3.fromRGB(235, 205, 170), style = "spikes" },
			{ name = "Олень", chance = 40, rarity = 4, income = 25, body = Color3.fromRGB(175, 115, 65), accent = Color3.fromRGB(245, 230, 200), style = "antlers" },
			{ name = "Единорог", chance = 250, rarity = 5, income = 150, body = Color3.fromRGB(255, 255, 255), accent = Color3.fromRGB(255, 120, 220), style = "horn" },
			{ name = "Лесной дух", chance = 2000, rarity = 6, income = 1500, body = Color3.fromRGB(120, 255, 170), accent = Color3.fromRGB(255, 255, 255), style = "wings", glow = true },
		},
	},
	{
		name = "Золотое яйцо", hp = 1500, respawn = 25, guardianSpeed = 26,
		color = Color3.fromRGB(255, 200, 40), spot = Color3.fromRGB(255, 250, 200),
		position = Vector3.new(9, 5, 276),
		pets = {
			{ name = "Золотой котик", chance = 3, rarity = 3, income = 40, body = Color3.fromRGB(255, 210, 70), accent = Color3.fromRGB(255, 255, 255), style = "pointy" },
			{ name = "Солнечный лев", chance = 8, rarity = 4, income = 120, body = Color3.fromRGB(255, 190, 90), accent = Color3.fromRGB(230, 110, 30), style = "mane" },
			{ name = "Медовый мишка", chance = 25, rarity = 5, income = 400, body = Color3.fromRGB(200, 130, 50), accent = Color3.fromRGB(255, 220, 90), style = "round" },
			{ name = "Феникс", chance = 150, rarity = 6, income = 2500, body = Color3.fromRGB(255, 90, 40), accent = Color3.fromRGB(255, 220, 60), style = "wings", glow = true },
			{ name = "Звёздный дракон", chance = 2000, rarity = 6, income = 30000, body = Color3.fromRGB(40, 40, 110), accent = Color3.fromRGB(120, 200, 255), style = "dragon", glow = true },
			{ name = "Бесконечный дракон", chance = 50000, rarity = 7, income = 1000000, body = Color3.fromRGB(20, 20, 30), accent = Color3.fromRGB(80, 255, 230), style = "dragon", glow = true },
		},
	},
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

local function upgradeCost(power) return math.floor(10 * power ^ 1.45) end
local function nextPower(power) return power + math.max(1, math.floor(power * 0.25)) end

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
for _, name in ipairs({ "Hit", "Upgrade", "Drop", "Reveal", "Carry", "Notify", "EggHit", "EggBreak", "Gain" }) do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remoteFolder
	remotes[name] = r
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
	p.Parent = props.Parent or MAP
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

local GRASS_A = Color3.fromRGB(120, 205, 85)
local GRASS_B = Color3.fromRGB(105, 190, 75)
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

-- центральная площадь базы
local laneRows = math.floor((GATE_Z - BASE_BACK_Z) / 8)
local laneEnd = BASE_BACK_Z + laneRows * 8
checker(-LANE_HALF, BASE_BACK_Z, LANE_HALF * 2 / 8, laneRows, 8, Color3.fromRGB(245, 235, 210), Color3.fromRGB(232, 220, 192), "LaneTile")
if GATE_Z - laneEnd > 0.1 then
	studs({ Name = "GateApron", Size = Vector3.new(LANE_HALF * 2, 0.4, GATE_Z - laneEnd), Position = Vector3.new(0, 0.2, (GATE_Z + laneEnd) / 2), Color = Color3.fromRGB(232, 220, 192) })
end

-- Стены базы (кирпич + трава сверху + невидимый барьер)
local function wallBlock(size, pos)
	newPart({ Name = "Wall", Size = size, Position = pos, Color = BRICK, Material = Enum.Material.Brick })
	newPart({ Name = "WallTrim", Size = Vector3.new(size.X + 0.6, 1.2, size.Z + 0.6), Position = pos - Vector3.new(0, size.Y / 2 - 0.6, 0),
		Color = Color3.fromRGB(120, 110, 105), Material = Enum.Material.Cobblestone })
	deco({ Name = "WallGrass", Size = Vector3.new(size.X + 0.4, 1, size.Z + 0.4), Position = pos + Vector3.new(0, size.Y / 2 + 0.5, 0),
		Color = GRASS_A, Material = Enum.Material.Grass })
	barrier(Vector3.new(size.X, 200, size.Z), pos + Vector3.new(0, size.Y / 2 + 100, 0))
	-- колонны каждые 12 стадов
	local alongX = size.X > size.Z
	local len = alongX and size.X or size.Z
	for d = -len / 2 + 2, len / 2 - 2, 12 do
		local off = alongX and Vector3.new(d, 0, 0) or Vector3.new(0, 0, d)
		newPart({ Name = "WallPillar", Size = alongX and Vector3.new(2.4, size.Y + 1, size.Z + 1.2) or Vector3.new(size.X + 1.2, size.Y + 1, 2.4),
			Position = pos + off + Vector3.new(0, 0.5, 0), Color = Color3.fromRGB(145, 80, 60), Material = Enum.Material.Brick })
		deco({ Name = "PillarCap", Size = alongX and Vector3.new(3, 0.8, size.Z + 1.8) or Vector3.new(size.X + 1.8, 0.8, 3),
			Position = pos + off + Vector3.new(0, size.Y / 2 + 1.4, 0), Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Concrete })
	end
end
local WALL_H = 16
wallBlock(Vector3.new(BASE_HALF_X * 2 + 8, WALL_H, 4), Vector3.new(0, WALL_H / 2, BASE_BACK_Z - 2))
wallBlock(Vector3.new(4, WALL_H, GATE_Z - BASE_BACK_Z + 4), Vector3.new(-BASE_HALF_X - 2, WALL_H / 2, (GATE_Z + BASE_BACK_Z) / 2))
wallBlock(Vector3.new(4, WALL_H, GATE_Z - BASE_BACK_Z + 4), Vector3.new(BASE_HALF_X + 2, WALL_H / 2, (GATE_Z + BASE_BACK_Z) / 2))
local frontLen = BASE_HALF_X - FOREST_HALF + 4
wallBlock(Vector3.new(frontLen, WALL_H, 4), Vector3.new(-(FOREST_HALF + frontLen / 2), WALL_H / 2, GATE_Z + 2))
wallBlock(Vector3.new(frontLen, WALL_H, 4), Vector3.new(FOREST_HALF + frontLen / 2, WALL_H / 2, GATE_Z + 2))

-- Деревья за стенами (видны изнутри, создают «лес вокруг»)
local CROWNS = { Color3.fromRGB(255, 150, 200), Color3.fromRGB(110, 200, 90), Color3.fromRGB(255, 200, 230), Color3.fromRGB(90, 180, 80), Color3.fromRGB(255, 180, 90) }
local function tree(pos, scale)
	scale = scale or 1
	deco({ Name = "Trunk", Size = Vector3.new(1.6, 6, 1.6) * scale, Position = pos + Vector3.new(0, 3 * scale, 0), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood })
	local c = CROWNS[rng:NextInteger(1, #CROWNS)]
	local dark = c:Lerp(Color3.new(0, 0, 0), 0.12)
	deco({ Name = "Leaves", Size = Vector3.new(6, 4, 6) * scale, Position = pos + Vector3.new(0, 7.5 * scale, 0), Color = c, Material = Enum.Material.Grass })
	deco({ Name = "Leaves", Size = Vector3.new(4, 2.5, 4) * scale, Position = pos + Vector3.new(0, 10.5 * scale, 0), Color = c, Material = Enum.Material.Grass })
	for _, o in ipairs({ Vector3.new(3, 6.6, 1), Vector3.new(-3, 7.6, -1), Vector3.new(1, 8.4, 3), Vector3.new(-1, 6.4, -3) }) do
		if rng:NextNumber() < 0.75 then
			deco({ Name = "Leaves", Size = Vector3.new(2, 2, 2) * scale, Position = pos + o * scale, Color = dark, Material = Enum.Material.Grass })
		end
	end
end
for x = -BASE_HALF_X - 10, BASE_HALF_X + 10, 14 do
	tree(Vector3.new(x + rng:NextNumber(-2, 2), 0, BASE_BACK_Z - 12), rng:NextNumber(1.2, 1.6))
end
for z = BASE_BACK_Z, GATE_Z, 14 do
	tree(Vector3.new(-BASE_HALF_X - 12, 0, z), rng:NextNumber(1.2, 1.6))
	tree(Vector3.new(BASE_HALF_X + 12, 0, z), rng:NextNumber(1.2, 1.6))
end

-- Точка появления
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(10, 0.5, 10)
spawn.Position = Vector3.new(0, 0.45, -60)
spawn.Color = Color3.fromRGB(255, 255, 255)
spawn.Material = Enum.Material.Neon
spawn.Transparency = 0.3
spawn.Neutral = true
spawn.Duration = 0
spawn.CanCollide = false
spawn.Parent = MAP

-- Беговые дорожки (светящиеся, как в видео)
local treadmills = {}
local stripeFolder = Instance.new("Folder")
stripeFolder.Name = "TreadStripes"
stripeFolder.Parent = MAP
for _, x in ipairs({ -22, 22 }) do
	local cz = -36
	newPart({ Name = "TreadmillFrame", Size = Vector3.new(10, 1.4, 26), Position = Vector3.new(x, 0.7, cz), Color = Color3.fromRGB(55, 55, 65), Material = Enum.Material.DiamondPlate })
	deco({ Name = "TreadmillGlow", Size = Vector3.new(11, 0.5, 27), Position = Vector3.new(x, 0.3, cz), Color = Color3.fromRGB(255, 150, 30), Material = Enum.Material.Neon })
	local belt = newPart({ Name = "TreadmillBelt", Size = Vector3.new(8, 0.3, 24), Position = Vector3.new(x, 1.5, cz), Color = Color3.fromRGB(25, 25, 30), Material = Enum.Material.Fabric })
	belt.AssemblyLinearVelocity = Vector3.new(0, 0, -16)
	belt:SetAttribute("Treadmill", true)
	for k = 0, 7 do
		local stripe = deco({ Name = "Stripe", Size = Vector3.new(8, 0.32, 0.5), Position = Vector3.new(x, 1.52, cz - 12 + k * 3 + 1.5),
			Color = Color3.fromRGB(255, 200, 0), Material = Enum.Material.Neon, Parent = stripeFolder })
		stripe:SetAttribute("BeltX", x)
		stripe:SetAttribute("BeltZ", cz)
	end
	for _, side in ipairs({ -1, 1 }) do
		newPart({ Name = "Handrail", Size = Vector3.new(0.6, 3.5, 24), Position = Vector3.new(x + side * 4.6, 3.2, cz), Color = Color3.fromRGB(255, 200, 0), Material = Enum.Material.Metal })
	end
	local console = newPart({ Name = "Console", Size = Vector3.new(10, 5, 1.5), Position = Vector3.new(x, 3.4, cz + 13.5), Color = Color3.fromRGB(255, 200, 0) })
	billboard(console, "Беговая дорожка\nбеги вперёд → +Скорость", Color3.fromRGB(255, 235, 90), UDim2.new(0, 260, 0, 64), Vector3.new(0, 4.5, 0))
	table.insert(treadmills, belt)
end

-- Лавка кирок (декор; покупка — кнопкой на экране)
do
	local cz = -40
	newPart({ Name = "ShopCounter", Size = Vector3.new(12, 3, 4), Position = Vector3.new(0, 1.9, cz), Color = WOOD, Material = Enum.Material.WoodPlanks })
	for _, sx in ipairs({ -5.5, 5.5 }) do
		newPart({ Name = "ShopPost", Size = Vector3.new(1, 9, 1), Position = Vector3.new(sx, 4.9, cz - 1.5), Color = WOOD, Material = Enum.Material.Wood })
	end
	local roof = deco({ Name = "ShopRoof", Size = Vector3.new(14, 1, 7), CFrame = CFrame.new(0, 9.6, cz - 1) * CFrame.Angles(math.rad(-12), 0, 0), Color = Color3.fromRGB(240, 80, 80) })
	for k = -3, 3, 2 do
		deco({ Name = "RoofStripe", Size = Vector3.new(2, 1.05, 7.05), CFrame = CFrame.new(k * 2, 9.6, cz - 1) * CFrame.Angles(math.rad(-12), 0, 0), Color = Color3.fromRGB(255, 255, 255) })
	end
	billboard(roof, "КИРКИ\n(кнопка внизу экрана)", Color3.fromRGB(255, 255, 255), UDim2.new(0, 240, 0, 70), Vector3.new(0, 4, 0))
	for k = -1, 1 do
		local pick = deco({ Name = "ShopPick", Size = Vector3.new(0.4, 3, 0.4), CFrame = CFrame.new(k * 3.5, 5, cz + 0.2) * CFrame.Angles(0, 0, math.rad(30)), Color = WOOD })
		deco({ Name = "ShopPickHead", Size = Vector3.new(2.6, 0.5, 0.5), CFrame = pick.CFrame * CFrame.new(0, 1.4, 0),
			Color = ({ Color3.fromRGB(190, 190, 200), Color3.fromRGB(255, 210, 60), Color3.fromRGB(120, 220, 255) })[k + 2], Material = Enum.Material.Neon })
	end
end

-- Фонари на площади
for _, z in ipairs({ -56, -26, 4, 32 }) do
	for _, x in ipairs({ -34, 34 }) do
		newPart({ Name = "LampPost", Size = Vector3.new(0.8, 9, 0.8), Position = Vector3.new(x, 4.9, z), Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal })
		local bulb = deco({ Name = "Lamp", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), Position = Vector3.new(x, 10, z), Color = Color3.fromRGB(255, 230, 150), Material = Enum.Material.Neon })
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1.2
		light.Color = Color3.fromRGB(255, 220, 150)
		light.Parent = bulb
	end
end

-- Базы игроков: 3 слева, 3 справа
local PLOT_COLORS = {
	Color3.fromRGB(255, 110, 110), Color3.fromRGB(255, 180, 80), Color3.fromRGB(250, 225, 90),
	Color3.fromRGB(110, 215, 130), Color3.fromRGB(100, 170, 255), Color3.fromRGB(190, 130, 255),
}
local function lighten(c, k) return c:Lerp(Color3.new(1, 1, 1), k) end

local plots = {}
local PLOT_W, PLOT_D = 42, 36
local plotZs = { -52, -16, 20 }
local plotIndex = 0
for _, side in ipairs({ -1, 1 }) do
	for _, cz in ipairs(plotZs) do
		plotIndex = plotIndex + 1
		local color = PLOT_COLORS[plotIndex]
		local cx = side * (LANE_HALF + PLOT_W / 2)
		local inward = -side                      -- направление к центру площади
		local plot = { index = plotIndex, center = Vector3.new(cx, 0, cz), inward = inward, color = color, owner = nil, pedestals = {} }
		checker(cx - PLOT_W / 2, cz - PLOT_D / 2, PLOT_W / 6, PLOT_D / 6, 6, lighten(color, 0.55), lighten(color, 0.7), "PlotTile")
		-- забор между базами
		for _, edgeZ in ipairs({ cz - PLOT_D / 2, cz + PLOT_D / 2 }) do
			if edgeZ > BASE_BACK_Z + 1 and edgeZ < GATE_Z - 1 then
				for k = 0, math.floor((PLOT_W - 4) / 3.4) do
					local post = newPart({ Name = "FencePost", Size = Vector3.new(0.8, 3.4, 0.8), Position = Vector3.new(cx - PLOT_W / 2 + 2 + k * 3.4, 2.1, edgeZ), Color = WOOD, Material = Enum.Material.Wood })
					deco({ Name = "PostCap", Size = Vector3.new(1, 0.4, 1), Position = post.Position + Vector3.new(0, 1.9, 0), Color = Color3.fromRGB(120, 80, 50), Material = Enum.Material.Wood })
				end
				newPart({ Name = "FenceRail", Size = Vector3.new(PLOT_W - 2, 0.5, 0.4), Position = Vector3.new(cx, 3, edgeZ), Color = WOOD, Material = Enum.Material.Wood })
				newPart({ Name = "FenceRail", Size = Vector3.new(PLOT_W - 2, 0.5, 0.4), Position = Vector3.new(cx, 1.6, edgeZ), Color = WOOD, Material = Enum.Material.Wood })
			end
		end
		-- вход на базу: неоновая полоса со стороны площади
		deco({ Name = "PlotEntrance", Size = Vector3.new(0.6, 0.5, PLOT_D), Position = Vector3.new(cx + inward * PLOT_W / 2, 0.5, cz), Color = color, Material = Enum.Material.Neon })
		-- вывеска у стены
		local backX = cx - inward * (PLOT_W / 2 - 1.5)
		-- кусты у задней стены
		for bz = cz - PLOT_D / 2 + 3, cz + PLOT_D / 2 - 3, 6 do
			if math.abs(bz - cz) > 8 then
				deco({ Name = "Bush", Size = Vector3.new(3, 2.4, 3.6), Position = Vector3.new(backX - inward * 0.2, 1.4, bz), Color = Color3.fromRGB(90, 170, 70), Material = Enum.Material.Grass })
				deco({ Name = "Bush", Size = Vector3.new(2, 1.6, 2), Position = Vector3.new(backX + inward * 1.2, 2.6, bz + 0.8), Color = Color3.fromRGB(110, 190, 85), Material = Enum.Material.Grass })
			end
		end
		local sign = newPart({ Name = "Sign", Size = Vector3.new(1, 5, 14), Position = Vector3.new(backX, 7.5, cz), Color = color })
		newPart({ Name = "Post", Size = Vector3.new(1, 5, 1), Position = Vector3.new(backX, 2.5, cz - 6), Color = WOOD })
		newPart({ Name = "Post", Size = Vector3.new(1, 5, 1), Position = Vector3.new(backX, 2.5, cz + 6), Color = WOOD })
		plot.signLabel = billboard(sign, "Свободная база", Color3.new(1, 1, 1), UDim2.new(0, 300, 0, 60), Vector3.new(0, 4.5, 0))
		-- 8 пьедесталов: 2 ряда по 4, питомцы смотрят на площадь
		for col = 0, 1 do
			for row = 0, 3 do
				local px = cx - inward * (10 - col * 8)
				local pz = cz - 10.5 + row * 7
				local ped = newPart({ Name = "Pedestal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 4.6, 4.6),
					CFrame = CFrame.new(px, 1.1, pz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(70, 70, 90), Material = Enum.Material.Slate })
				deco({ Name = "PedestalRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 4.9, 4.9),
					CFrame = CFrame.new(px, 1.75, pz) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = Enum.Material.Neon })
				local label = billboard(ped, "Пусто", Color3.fromRGB(170, 170, 170), UDim2.new(0, 150, 0, 40), Vector3.new(0, 6.5, 0), 60)
				table.insert(plot.pedestals, { part = ped, top = Vector3.new(px, 1.8, pz), label = label, model = nil })
			end
		end
		plots[plotIndex] = plot
	end
end

-- Ворота-тории в лес
local TORII = Color3.fromRGB(220, 50, 50)
for _, sx in ipairs({ -20, 20 }) do
	newPart({ Name = "ToriiPillar", Size = Vector3.new(2.6, 22, 2.6), Position = Vector3.new(sx, 11, GATE_Z + 4), Color = TORII })
	newPart({ Name = "ToriiBase", Size = Vector3.new(3.6, 1.5, 3.6), Position = Vector3.new(sx, 0.75, GATE_Z + 4), Color = Color3.fromRGB(40, 30, 30) })
end
newPart({ Name = "ToriiTop", Size = Vector3.new(52, 2.2, 3.4), Position = Vector3.new(0, 23, GATE_Z + 4), Color = Color3.fromRGB(40, 30, 30) })
local toriiBeam = newPart({ Name = "ToriiBeam", Size = Vector3.new(44, 1.6, 2.6), Position = Vector3.new(0, 18.5, GATE_Z + 4), Color = TORII })
billboard(toriiBeam, "ЦВЕТОЧНЫЙ ЛЕС", Color3.fromRGB(255, 210, 235), UDim2.new(0, 360, 0, 60), Vector3.new(0, 6.5, 0), 250)
local safe = deco({ Name = "SafeLine", Size = Vector3.new(FOREST_HALF * 2, 0.5, 1.2), Position = Vector3.new(0, 0.45, GATE_Z), Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon })
billboard(safe, "▼ БЕЗОПАСНАЯ ЗОНА ▼", Color3.fromRGB(150, 255, 160), UDim2.new(0, 280, 0, 36), Vector3.new(0, 3, -3), 80)

-- Лесной коридор: клетчатая трава, в конце — розовая поляна
local FTILE = 6
local fRows = math.floor((FOREST_END - GATE_Z) / FTILE)
for i = 0, (FOREST_HALF * 2) / FTILE - 1 do
	for j = 0, fRows - 1 do
		local z = GATE_Z + FTILE * (j + 0.5)
		local a, b = GRASS_A, GRASS_B
		if z > CLEARING_Z then a, b = Color3.fromRGB(255, 185, 220), Color3.fromRGB(250, 165, 205) end
		studs({ Name = "ForestTile", Size = Vector3.new(FTILE, 0.4, FTILE), Position = Vector3.new(-FOREST_HALF + FTILE * (i + 0.5), 0.2, z),
			Color = ((i + j) % 2 == 0) and a or b })
	end
end
-- дорожка и отметки расстояния
for j = 0, fRows - 1 do
	local z = GATE_Z + FTILE * (j + 0.5)
	if z < CLEARING_Z - 2 then
		for _, ex in ipairs({ -3, 3 }) do
			deco({ Name = "PathEdge", Size = Vector3.new(1, 0.6, FTILE), Position = Vector3.new(ex, 0.3, z), Color = Color3.fromRGB(150, 145, 140), Material = Enum.Material.Cobblestone })
		end
		local path = studs({ Name = "PathTile", Size = Vector3.new(5, 0.42, FTILE), Position = Vector3.new(0, 0.21, z),
			Color = (j % 2 == 0) and Color3.fromRGB(235, 205, 150) or Color3.fromRGB(225, 195, 140) })
		path.CanCollide = false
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
			newPart({ Name = "Cliff", Size = Vector3.new(6, h, 6), Position = Vector3.new(x, h / 2, cz),
				Color = ((k + step) % 2 == 0) and DIRT or DIRT_DARK, Material = Enum.Material.Ground })
			deco({ Name = "CliffGrass", Size = Vector3.new(6.4, 1.2, 6.2), Position = Vector3.new(x, h + 0.6, cz),
				Color = ((k + step) % 2 == 0) and GRASS_A or GRASS_B, Material = Enum.Material.Grass })
			if rng:NextNumber() < 0.6 then          -- трава свисает с края, как на блочных склонах
				deco({ Name = "GrassDrip", Size = Vector3.new(0.6, rng:NextNumber(1, 2.4), rng:NextNumber(1.5, 3.5)),
					Position = Vector3.new(x - side * 3.1, h - 0.7, cz + rng:NextNumber(-1.5, 1.5)), Color = GRASS_B, Material = Enum.Material.Grass })
			end
			z = z + 6
			k = k + 1
		end
	end
	barrier(Vector3.new(1, 220, corridorLen), Vector3.new(side * (FOREST_HALF + 0.5), 110, corridorMid))
	for z = GATE_Z + 10, FOREST_END - 6, 13 do
		tree(Vector3.new(side * (FOREST_HALF + 15 + rng:NextNumber(-1.5, 1.5)), 16.4, z + rng:NextNumber(-3, 3)), rng:NextNumber(0.9, 1.3))
		if rng:NextNumber() < 0.5 then
			tree(Vector3.new(side * (FOREST_HALF + 9), 10.9, z + 6), rng:NextNumber(0.6, 0.85))
		end
	end
	-- водопады
	for _, wz in ipairs({ GATE_Z + 70, GATE_Z + 140 }) do
		local fall = deco({ Name = "Waterfall", Size = Vector3.new(0.6, 16.5, 7), Position = Vector3.new(side * (FOREST_HALF + 0.4), 8.4, wz),
			Color = Color3.fromRGB(120, 200, 255), Material = Enum.Material.Neon, Transparency = 0.25 })
		local mist = Instance.new("ParticleEmitter")
		mist.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
		mist.Size = NumberSequence.new(1.2, 3)
		mist.Transparency = NumberSequence.new(0.3, 1)
		mist.Rate = 25
		mist.Lifetime = NumberRange.new(0.8, 1.4)
		mist.Speed = NumberRange.new(2, 5)
		mist.EmissionDirection = Enum.NormalId.Bottom
		mist.Parent = fall
		deco({ Name = "Pool", Size = Vector3.new(4, 0.5, 9), Position = Vector3.new(side * (FOREST_HALF - 2), 0.45, wz),
			Color = Color3.fromRGB(90, 180, 255), Material = Enum.Material.Glass, Transparency = 0.2 })
	end
end
barrier(Vector3.new(FOREST_HALF * 2 + 2, 220, 1), Vector3.new(0, 110, FOREST_END + 0.5))
newPart({ Name = "EndCliff", Size = Vector3.new(FOREST_HALF * 2 + 40, 22, 8), Position = Vector3.new(0, 11, FOREST_END + 4), Color = DIRT_DARK, Material = Enum.Material.Ground })
deco({ Name = "EndGrass", Size = Vector3.new(FOREST_HALF * 2 + 40, 1.2, 8.4), Position = Vector3.new(0, 22.2, FOREST_END + 4), Color = GRASS_A, Material = Enum.Material.Grass })

-- кристаллы и цветы вдоль коридора
local CRYSTALS = { Color3.fromRGB(120, 230, 255), Color3.fromRGB(255, 130, 220), Color3.fromRGB(180, 140, 255) }
for z = GATE_Z + 18, CLEARING_Z - 8, 18 do
	for _, side in ipairs({ -1, 1 }) do
		local base = Vector3.new(side * (FOREST_HALF - 1.8), 0.4, z + rng:NextNumber(-3, 3))
		local c = CRYSTALS[rng:NextInteger(1, #CRYSTALS)]
		for k = 1, 3 do
			local h = rng:NextNumber(2.5, 5)
			deco({ Name = "Crystal", Size = Vector3.new(1, h, 1), CFrame = CFrame.new(base + Vector3.new(rng:NextNumber(-0.8, 0.8), h / 2 - 0.3, rng:NextNumber(-1, 1)))
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 3), rng:NextNumber(-0.4, 0.4)), Color = c, Material = Enum.Material.Neon, Transparency = 0.1 })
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
			local c = FLOWERS[rng:NextInteger(1, #FLOWERS)]
			deco({ Name = "Stem", Size = Vector3.new(0.2, 1.2, 0.2), Position = base + Vector3.new(0, 0.6, 0), Color = Color3.fromRGB(70, 150, 60) })
			for _, o in ipairs({ Vector3.new(0.35, 0, 0), Vector3.new(-0.35, 0, 0), Vector3.new(0, 0, 0.35), Vector3.new(0, 0, -0.35) }) do
				deco({ Name = "Petal", Size = Vector3.new(0.45, 0.2, 0.45), Position = base + Vector3.new(0, 1.25, 0) + o, Color = c })
			end
			deco({ Name = "FlowerCenter", Size = Vector3.new(0.35, 0.3, 0.35), Position = base + Vector3.new(0, 1.3, 0), Color = Color3.fromRGB(255, 200, 40) })
		else
			-- пучок травы
			for k = 1, 3 do
				deco({ Name = "Tuft", Size = Vector3.new(0.25, rng:NextNumber(0.8, 1.5), 0.25),
					CFrame = CFrame.new(x + rng:NextNumber(-0.4, 0.4), 0.9, z + rng:NextNumber(-0.4, 0.4)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)),
					Color = Color3.fromRGB(80, 170, 60), Material = Enum.Material.Grass })
			end
		end
	end
end

-- поляна: розовые деревья-сакуры по краям, гнездо Стража
for _, side in ipairs({ -1, 1 }) do
	for _, z in ipairs({ CLEARING_Z + 6, CLEARING_Z + 24, CLEARING_Z + 42 }) do
		deco({ Name = "Trunk", Size = Vector3.new(1.2, 5, 1.2), Position = Vector3.new(side * (FOREST_HALF - 2.5), 2.9, z), Color = Color3.fromRGB(90, 60, 50), Material = Enum.Material.Wood })
		deco({ Name = "Sakura", Size = Vector3.new(6, 3, 6), Position = Vector3.new(side * (FOREST_HALF - 2.5), 6.5, z), Color = Color3.fromRGB(255, 170, 210), Material = Enum.Material.Grass })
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
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = CFrame.new(cf.Position * scale) * cf.Rotation
		p.Parent = model
		return p
	end
	local accentMat = def.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local body = piece(Vector3.new(2, 1.8, 2.6), CFrame.new(0, 0, 0), def.body)
	body.Name = "Body"
	model.PrimaryPart = body
	piece(Vector3.new(1.8, 1.6, 1.6), CFrame.new(0, 1.2, -1.2), def.body)
	piece(Vector3.new(0.3, 0.45, 0.1), CFrame.new(-0.45, 1.35, -2.03), Color3.new(0, 0, 0))
	piece(Vector3.new(0.3, 0.45, 0.1), CFrame.new(0.45, 1.35, -2.03), Color3.new(0, 0, 0))
	piece(Vector3.new(0.8, 0.5, 0.3), CFrame.new(0, 0.85, -2.1), def.accent)
	for _, lx in ipairs({ -0.65, 0.65 }) do
		for _, lz in ipairs({ -0.85, 0.85 }) do
			piece(Vector3.new(0.5, 0.7, 0.5), CFrame.new(lx, -1.15, lz), def.body)
		end
	end
	piece(Vector3.new(0.5, 0.5, 0.9), CFrame.new(0, 0.4, 1.6), def.accent, accentMat)
	local s = def.style
	if s == "long" then
		piece(Vector3.new(0.35, 1.5, 0.3), CFrame.new(-0.45, 2.7, -1.1), def.body)
		piece(Vector3.new(0.35, 1.5, 0.3), CFrame.new(0.45, 2.7, -1.1), def.body)
	elseif s == "pointy" then
		piece(Vector3.new(0.5, 0.6, 0.3), CFrame.new(-0.55, 2.2, -1.1) * CFrame.Angles(0, 0, math.rad(15)), def.body)
		piece(Vector3.new(0.5, 0.6, 0.3), CFrame.new(0.55, 2.2, -1.1) * CFrame.Angles(0, 0, math.rad(-15)), def.body)
	elseif s == "round" then
		piece(Vector3.new(0.7, 0.7, 0.7), CFrame.new(-0.7, 2.05, -1.1), def.body, nil, Enum.PartType.Ball)
		piece(Vector3.new(0.7, 0.7, 0.7), CFrame.new(0.7, 2.05, -1.1), def.body, nil, Enum.PartType.Ball)
	elseif s == "spikes" then
		for k = -1, 1 do
			piece(Vector3.new(0.4, 0.7, 0.4), CFrame.new(k * 0.6, 1.05, 0.3) * CFrame.Angles(math.rad(-25), 0, 0), def.accent)
		end
	elseif s == "antlers" then
		for _, ax in ipairs({ -0.5, 0.5 }) do
			piece(Vector3.new(0.2, 1.3, 0.2), CFrame.new(ax, 2.6, -1.1), def.accent)
			piece(Vector3.new(0.9, 0.2, 0.2), CFrame.new(ax * 1.6, 3.0, -1.1), def.accent)
		end
	elseif s == "horn" then
		piece(Vector3.new(0.3, 1.3, 0.3), CFrame.new(0, 2.4, -1.6) * CFrame.Angles(math.rad(-25), 0, 0), def.accent, Enum.Material.Neon)
	elseif s == "mane" then
		piece(Vector3.new(2.6, 2.4, 0.6), CFrame.new(0, 1.2, -0.5), def.accent)
	end
	if s == "wings" or s == "dragon" then
		piece(Vector3.new(0.2, 1.4, 2.2), CFrame.new(-1.3, 0.9, 0.2) * CFrame.Angles(0, 0, math.rad(35)), def.accent, accentMat)
		piece(Vector3.new(0.2, 1.4, 2.2), CFrame.new(1.3, 0.9, 0.2) * CFrame.Angles(0, 0, math.rad(-35)), def.accent, accentMat)
	end
	if s == "dragon" then
		piece(Vector3.new(0.3, 1, 0.3), CFrame.new(-0.5, 2.3, -0.9) * CFrame.Angles(math.rad(30), 0, 0), def.accent, accentMat)
		piece(Vector3.new(0.3, 1, 0.3), CFrame.new(0.5, 2.3, -0.9) * CFrame.Angles(math.rad(30), 0, 0), def.accent, accentMat)
	end
	if def.glow then
		local light = Instance.new("PointLight")
		light.Color = def.accent
		light.Range = 10
		light.Brightness = 2
		light.Parent = body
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
for index, def in ipairs(EGGS) do
	local model = Instance.new("Model")
	model.Name = "Egg" .. index
	local shell = newPart({ Name = "Shell", Size = Vector3.new(6, 8, 6), Position = def.position, Color = def.color,
		Material = index == 2 and Enum.Material.Neon or Enum.Material.SmoothPlastic, Parent = model })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = shell
	model.PrimaryPart = shell
	local parts = { shell }
	for k = 1, 6 do
		local angle = k * math.pi / 3
		local spot = deco({ Name = "Spot", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.3, 1.3),
			Position = def.position + Vector3.new(math.cos(angle) * 2.65, (k % 2 == 0) and 1.3 or -0.9, math.sin(angle) * 2.65),
			Color = def.spot, Parent = model })
		table.insert(parts, spot)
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
				CFrame = CFrame.new(def.position + Vector3.new(math.cos(a) * r, cy, math.sin(a) * r))
					* CFrame.Angles(0, -a, rng:NextNumber(-0.7, 0.7)),
				Color = Color3.fromRGB(30, 20, 20), Transparency = 1, Parent = model })
			table.insert(set, crack)
		end
		cracks[stage] = set
	end
	model.Parent = MAP
	model:SetAttribute("EggIndex", index)

	deco({ Name = "EggStand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 9, 9),
		CFrame = CFrame.new(def.position.X, 0.6, def.position.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = def.color, Material = Enum.Material.Neon })
	local beam = deco({ Name = "LightBeam", Shape = Enum.PartType.Cylinder, Size = Vector3.new(70, 4, 4),
		CFrame = CFrame.new(def.position.X, 35, def.position.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = def.color, Material = Enum.Material.Neon, Transparency = 0.75 })
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(def.color, Color3.new(1, 1, 1))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.5, 0)
	sparkle.Rate = 20
	sparkle.Lifetime = NumberRange.new(1, 2)
	sparkle.Speed = NumberRange.new(2, 5)
	sparkle.SpreadAngle = Vector2.new(30, 30)
	sparkle.Parent = beam

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 220, 0, 64)
	gui.StudsOffset = Vector3.new(0, 7, 0)
	gui.MaxDistance = 110
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.5, 0)
	title.BackgroundTransparency = 1
	title.Text = def.name
	title.TextColor3 = def.color
	title.TextStrokeTransparency = 0
	title.TextScaled = true
	title.Font = FONT
	title.Parent = gui
	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(1, 0, 0.42, 0)
	barBack.Position = UDim2.new(0, 0, 0.55, 0)
	barBack.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	Instance.new("UICorner", barBack)
	barBack.Parent = gui
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, 0, 1, 0)
	bar.BackgroundColor3 = Color3.fromRGB(90, 230, 90)
	Instance.new("UICorner", bar)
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
	gui.Parent = shell

	eggs[index] = { def = def, index = index, model = model, shell = shell, parts = parts, cracks = cracks,
		hp = def.hp, alive = true, gui = gui, bar = bar, hpText = hpText }
end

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
	local ok, result = pcall(function() return DataStoreService:GetDataStore("EggGame_v1") end)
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

local function refreshPlot(player)
	local st = state[player]
	if not st or not st.plot then return end
	for i, ped in ipairs(st.plot.pedestals) do
		if ped.model then ped.model:Destroy() ped.model = nil end
		local entry = st.pets[i]
		local def = entry and petDef(entry)
		if def then
			local model = buildPet(def, 1.1)
			local pos = ped.top + Vector3.new(0, 1.5 * 1.1, 0)
			model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(st.plot.inward, 0, 0)))
			model:SetAttribute("Owner", player.UserId)
			model:SetAttribute("Income", def.income)
			model:SetAttribute("Seed", i)
			model.Parent = DISPLAYS
			ped.model = model
			ped.label.Text = def.name .. "\n$" .. fmt(def.income) .. "/с"
			ped.label.TextColor3 = RARITIES[def.rarity].color
		else
			ped.label.Text = "Пусто"
			ped.label.TextColor3 = Color3.fromRGB(170, 170, 170)
		end
	end
	player:SetAttribute("Income", totalIncome(st))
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
	if #st.pets < #st.plot.pedestals then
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

	local newBest = def.displayChance > st.best
	if newBest then st.best = def.displayChance end
	local rarity = RARITIES[def.rarity]
	remotes.Reveal:FireClient(player, def, def.displayChance, rarity.name, rarity.color, newBest, fmt(def.income), egg.def.color)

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

remotes.Upgrade.OnServerEvent:Connect(function(player)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local power = stats["Сила"].Value
	local cost = upgradeCost(power)
	if stats["Деньги"].Value < cost then
		notify(player, "Не хватает денег: нужно $" .. fmt(cost), Color3.fromRGB(255, 90, 90))
		return
	end
	stats["Деньги"].Value = stats["Деньги"].Value - cost
	stats["Сила"].Value = nextPower(power)
	notify(player, "Кирка улучшена! Сила " .. fmt(stats["Сила"].Value), Color3.fromRGB(120, 255, 140))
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
	handle.Size = Vector3.new(0.4, 0.4, 4)
	handle.Color = Color3.fromRGB(130, 85, 50)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Parent = tool
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(0.5, 3, 0.6)
	head.Color = Color3.fromRGB(170, 220, 255)
	head.Material = Enum.Material.Neon
	head.CanCollide = false
	head.Massless = true
	head.CFrame = handle.CFrame * CFrame.new(0, 0, -1.8)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = head
	weld.Parent = head
	head.Parent = tool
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
	local data = { money = stats["Деньги"].Value, power = stats["Сила"].Value, speed = stats["Скорость"].Value, pets = st.pets, best = st.best }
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
		makePickaxe().Parent = backpack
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

	local st = { pets = {}, best = 0, lastHit = 0, carrying = nil, plot = nil }
	local data = loadData(player)
	if type(data) == "table" then
		money.Value = data.money or 0
		power.Value = data.power or 1
		speed.Value = data.speed or 0
		st.best = data.best or 0
		if type(data.pets) == "table" then
			for _, entry in ipairs(data.pets) do
				if petDef(entry) and #st.pets < 8 then table.insert(st.pets, { e = entry.e, p = entry.p }) end
			end
		end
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
	speed.Changed:Connect(function() applySpeed(player) end)
	refreshPlot(player)

	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end

	task.delay(3, function()
		if st.plot then
			notify(player, "Иди через красные ворота в лес, разбей яйцо и неси питомца на базу!", Color3.fromRGB(255, 230, 120))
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
			for _, ped in ipairs(st.plot.pedestals) do
				if ped.model then ped.model:Destroy() ped.model = nil end
				ped.label.Text = "Пусто"
				ped.label.TextColor3 = Color3.fromRGB(170, 170, 170)
			end
			st.plot.owner = nil
			st.plot.signLabel.Text = "Свободная база"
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

task.spawn(function()
	local saveTimer = 0
	while true do
		task.wait(1)
		saveTimer = saveTimer + 1
		for player, st in pairs(state) do
			local stats = player:FindFirstChild("leaderstats")
			local root = getRoot(player)
			if stats then
				stats["Деньги"].Value = stats["Деньги"].Value + totalIncome(st)
				local hum = getHumanoid(player)
				if root and hum and hum.MoveDirection.Magnitude > 0.1 then
					for _, belt in ipairs(treadmills) do
						local rel = belt.CFrame:PointToObjectSpace(root.Position)
						if math.abs(rel.X) < 4.5 and math.abs(rel.Z) < 12 and rel.Y > 0 and rel.Y < 6 then
							stats["Скорость"].Value = stats["Скорость"].Value + 1
							remotes.Gain:FireClient(player, 1)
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

print("Яйцелом v2 запущен: яиц " .. #eggs .. ", баз " .. #plots)
