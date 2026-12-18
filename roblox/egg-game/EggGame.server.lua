--[[
	«ЯЙЦЕЛОМ» — версия 1 (серверная часть)
	Куда положить: ServerScriptService → Script (вставить весь этот текст).
	Вторая часть (интерфейс): EggGameUI.client.lua → StarterPlayer → StarterPlayerScripts → LocalScript.

	Игровой цикл:
	  1. Бегай на беговой дорожке, чтобы стать быстрее.
	  2. Иди в «Цветочный лес», разбей яйцо киркой.
	  3. Раскрытие: кто выпал и с каким шансом.
	  4. «БЕГИ!!» — неси питомца на свою базу, пока Страж не догнал.
	  5. Питомец встаёт на пьедестал и приносит деньги каждую секунду.
	  6. На деньги улучшай кирку (кнопка внизу экрана).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

---------------------------------------------------------------------
-- НАСТРОЙКИ
---------------------------------------------------------------------
local GATE_Z = 30              -- вход в лес (дальше — опасная зона)
local CORRIDOR_END = 300       -- конец леса
local CORRIDOR_WIDTH = 40
local CARRY_TIME = 45          -- секунд, чтобы донести питомца
local REVEAL_TIME = 5          -- длительность раскрытия
local HIT_RANGE = 14           -- дистанция удара по яйцу
local HIT_COOLDOWN = 0.3
local PLOT_COUNT = 6
local BASE_WALKSPEED = 16
local SPEED_PER_POINT = 0.08   -- +скорость ходьбы за 1 очко «Скорости»
local SPEED_CAP = 300          -- максимум очков, которые влияют на скорость
local GUARD_HOME = Vector3.new(0, 0.3, 288)

local RARITIES = {
	{ name = "Обычный", color = Color3.fromRGB(210, 210, 210) },
	{ name = "Необычный", color = Color3.fromRGB(110, 230, 110) },
	{ name = "Редкий", color = Color3.fromRGB(80, 170, 255) },
	{ name = "Эпический", color = Color3.fromRGB(190, 100, 255) },
	{ name = "Легендарный", color = Color3.fromRGB(255, 170, 40) },
	{ name = "Мифический", color = Color3.fromRGB(255, 80, 170) },
	{ name = "БЕСКОНЕЧНЫЙ", color = Color3.fromRGB(80, 255, 230) },
}

-- chance = «1 к N» до нормализации, income = $ в секунду
local EGGS = {
	{
		name = "Лесное яйцо", hp = 25, respawn = 6, guardianSpeed = 19,
		color = Color3.fromRGB(130, 210, 100), spot = Color3.fromRGB(255, 255, 255),
		position = Vector3.new(-9, 4.3, 245),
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
		position = Vector3.new(9, 4.3, 262),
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

-- Нормализуем шансы: показываем игроку честное «1 к N»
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

local function upgradeCost(power)
	return math.floor(10 * power ^ 1.45)
end
local function nextPower(power)
	return power + math.max(1, math.floor(power * 0.25))
end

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
for _, name in ipairs({ "Hit", "Upgrade", "Drop", "Reveal", "Carry", "Notify" }) do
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
-- ПОСТРОЕНИЕ КАРТЫ
---------------------------------------------------------------------
local oldMap = workspace:FindFirstChild("EggWorld")
if oldMap then oldMap:Destroy() end
local oldBase = workspace:FindFirstChild("Baseplate")
if oldBase then oldBase:Destroy() end
for _, obj in ipairs(workspace:GetDescendants()) do
	if obj:IsA("SpawnLocation") then obj.Enabled = false end
end

local MAP = Instance.new("Folder")
MAP.Name = "EggWorld"
MAP.Parent = workspace

Lighting.ClockTime = 14
Lighting.Brightness = 2.5

local function newPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	if props.Shape then p.Shape = props.Shape end
	for key, value in pairs(props) do
		if key ~= "Parent" and key ~= "Shape" then p[key] = value end
	end
	p.Parent = props.Parent or MAP
	return p
end

local function billboard(adornee, text, color, size, offset)
	local gui = Instance.new("BillboardGui")
	gui.Size = size or UDim2.new(0, 260, 0, 50)
	gui.StudsOffset = offset or Vector3.new(0, 4, 0)
	gui.MaxDistance = 160
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = gui
	gui.Parent = adornee
	return label, gui
end

local rng = Random.new(7)

-- Земля
newPart({ Name = "Ground", Size = Vector3.new(700, 2, 820), Position = Vector3.new(0, -1, 140),
	Color = Color3.fromRGB(105, 185, 80), Material = Enum.Material.Grass })

-- Площадь появления с беговыми дорожками
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(10, 0.4, 10)
spawn.Position = Vector3.new(0, 0.2, -45)
spawn.Color = Color3.fromRGB(255, 255, 255)
spawn.Material = Enum.Material.SmoothPlastic
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = MAP

newPart({ Name = "Plaza", Size = Vector3.new(80, 0.3, 30), Position = Vector3.new(0, 0.05, -45),
	Color = Color3.fromRGB(240, 220, 170) })

local treadmills = {}
for _, x in ipairs({ -26, 26 }) do
	newPart({ Name = "TreadmillFrame", Size = Vector3.new(12, 1.2, 26), Position = Vector3.new(x, 0.6, -45),
		Color = Color3.fromRGB(60, 60, 70) })
	local belt = newPart({ Name = "TreadmillBelt", Size = Vector3.new(10, 0.3, 24), Position = Vector3.new(x, 1.3, -45),
		Color = Color3.fromRGB(30, 30, 35), Material = Enum.Material.Fabric })
	belt.AssemblyLinearVelocity = Vector3.new(0, 0, 14)
	for k = -10, 10, 4 do
		local stripe = newPart({ Name = "Stripe", Size = Vector3.new(10, 0.32, 0.4), Position = Vector3.new(x, 1.31, -45 + k),
			Color = Color3.fromRGB(255, 200, 0), Material = Enum.Material.Neon, CanCollide = false })
		stripe.CanTouch = false
	end
	local rail = newPart({ Name = "Rail", Size = Vector3.new(12, 4, 1), Position = Vector3.new(x, 3.2, -58.5),
		Color = Color3.fromRGB(255, 200, 0) })
	billboard(rail, "Беговая дорожка\nбегай — набирай скорость!", Color3.fromRGB(255, 230, 80), UDim2.new(0, 280, 0, 70), Vector3.new(0, 4, 0))
	table.insert(treadmills, belt)
end

-- Базы игроков
local PLOT_COLORS = {
	Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 170, 60), Color3.fromRGB(250, 220, 70),
	Color3.fromRGB(90, 210, 120), Color3.fromRGB(80, 160, 255), Color3.fromRGB(180, 110, 255),
}
local plots = {}
for i = 1, PLOT_COUNT do
	local x = (i - (PLOT_COUNT + 1) / 2) * 38
	local color = PLOT_COLORS[i]
	local plot = { index = i, center = Vector3.new(x, 0, 0), color = color, owner = nil, pedestals = {} }
	newPart({ Name = "PlotFloor", Size = Vector3.new(34, 0.4, 34), Position = Vector3.new(x, 0.1, 0),
		Color = Color3.fromRGB(235, 235, 240) })
	for _, b in ipairs({
		{ Vector3.new(34, 0.6, 0.6), Vector3.new(x, 0.3, -17) },
		{ Vector3.new(34, 0.6, 0.6), Vector3.new(x, 0.3, 17) },
		{ Vector3.new(0.6, 0.6, 34), Vector3.new(x - 17, 0.3, 0) },
		{ Vector3.new(0.6, 0.6, 34), Vector3.new(x + 17, 0.3, 0) },
	}) do
		newPart({ Name = "Border", Size = b[1], Position = b[2], Color = color, Material = Enum.Material.Neon })
	end
	local sign = newPart({ Name = "Sign", Size = Vector3.new(14, 5, 1), Position = Vector3.new(x, 7, -16), Color = color })
	newPart({ Name = "Post", Size = Vector3.new(1, 5, 1), Position = Vector3.new(x - 6, 2.5, -16), Color = Color3.fromRGB(90, 70, 50) })
	newPart({ Name = "Post", Size = Vector3.new(1, 5, 1), Position = Vector3.new(x + 6, 2.5, -16), Color = Color3.fromRGB(90, 70, 50) })
	plot.signLabel = billboard(sign, "Свободная база", Color3.new(1, 1, 1), UDim2.new(0, 300, 0, 60), Vector3.new(0, 0, -1))
	for r = 0, 1 do
		for c = 0, 3 do
			local px, pz = x - 12 + c * 8, -4 - r * 7
			local ped = newPart({ Name = "Pedestal", Size = Vector3.new(5, 1.5, 5), Position = Vector3.new(px, 0.75, pz),
				Color = Color3.fromRGB(70, 70, 90), Material = Enum.Material.Slate })
			newPart({ Name = "PedestalRing", Size = Vector3.new(5.2, 0.2, 5.2), Position = Vector3.new(px, 1.45, pz),
				Color = color, Material = Enum.Material.Neon, CanCollide = false })
			local label = billboard(ped, "Пусто", Color3.fromRGB(170, 170, 170), UDim2.new(0, 170, 0, 44), Vector3.new(0, 6.5, 0))
			table.insert(plot.pedestals, { part = ped, label = label, model = nil })
		end
	end
	plots[i] = plot
end

-- Ворота в лес
newPart({ Name = "GatePillar", Size = Vector3.new(3, 16, 3), Position = Vector3.new(-21.5, 8, GATE_Z), Color = Color3.fromRGB(120, 85, 55) })
newPart({ Name = "GatePillar", Size = Vector3.new(3, 16, 3), Position = Vector3.new(21.5, 8, GATE_Z), Color = Color3.fromRGB(120, 85, 55) })
local gateTop = newPart({ Name = "GateTop", Size = Vector3.new(48, 3, 3), Position = Vector3.new(0, 17.5, GATE_Z), Color = Color3.fromRGB(255, 120, 190) })
billboard(gateTop, "Цветочный лес\nтут живёт Страж!", Color3.fromRGB(255, 200, 230), UDim2.new(0, 360, 0, 80), Vector3.new(0, 4, 0))
newPart({ Name = "SafeLine", Size = Vector3.new(CORRIDOR_WIDTH, 0.35, 1.2), Position = Vector3.new(0, 0.15, GATE_Z),
	Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon })

-- Лесной коридор
local corridorLength = CORRIDOR_END - GATE_Z
newPart({ Name = "ForestFloor", Size = Vector3.new(CORRIDOR_WIDTH, 0.3, corridorLength),
	Position = Vector3.new(0, 0.1, GATE_Z + corridorLength / 2), Color = Color3.fromRGB(140, 215, 95), Material = Enum.Material.Grass })
newPart({ Name = "Path", Size = Vector3.new(8, 0.32, corridorLength - 40),
	Position = Vector3.new(0, 0.12, GATE_Z + (corridorLength - 40) / 2), Color = Color3.fromRGB(230, 200, 140), Material = Enum.Material.Sand })
for _, side in ipairs({ -1, 1 }) do
	newPart({ Name = "Wall", Size = Vector3.new(3, 14, corridorLength), Position = Vector3.new(side * (CORRIDOR_WIDTH / 2 + 1.5), 7, GATE_Z + corridorLength / 2),
		Color = Color3.fromRGB(150, 105, 70), Material = Enum.Material.Wood })
	newPart({ Name = "Hedge", Size = Vector3.new(4, 3, corridorLength), Position = Vector3.new(side * (CORRIDOR_WIDTH / 2 + 1.5), 15.5, GATE_Z + corridorLength / 2),
		Color = Color3.fromRGB(70, 160, 70), Material = Enum.Material.Grass })
end
newPart({ Name = "EndWall", Size = Vector3.new(CORRIDOR_WIDTH + 6, 14, 3), Position = Vector3.new(0, 7, CORRIDOR_END + 1.5),
	Color = Color3.fromRGB(150, 105, 70), Material = Enum.Material.Wood })

-- Деревья и цветы
local crownColors = { Color3.fromRGB(255, 150, 200), Color3.fromRGB(110, 200, 90), Color3.fromRGB(255, 200, 230), Color3.fromRGB(90, 180, 80) }
for z = GATE_Z + 14, 225, 21 do
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (15 + rng:NextNumber(-1.5, 1.5))
		newPart({ Name = "Trunk", Size = Vector3.new(1.6, 7, 1.6), Position = Vector3.new(x, 3.5, z), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood })
		local s = rng:NextNumber(6, 8)
		newPart({ Name = "Crown", Shape = Enum.PartType.Ball, Size = Vector3.new(s, s, s), Position = Vector3.new(x, 8 + s / 3, z),
			Color = crownColors[rng:NextInteger(1, #crownColors)], Material = Enum.Material.Grass, CanCollide = false })
	end
end
local flowerColors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 60), Color3.fromRGB(160, 120, 255), Color3.fromRGB(255, 255, 255) }
for _ = 1, 90 do
	local x = rng:NextNumber(-18, 18)
	if math.abs(x) > 5 then
		local f = newPart({ Name = "Flower", Size = Vector3.new(0.8, 0.5, 0.8), Position = Vector3.new(x, 0.5, rng:NextNumber(GATE_Z + 5, 230)),
			Color = flowerColors[rng:NextInteger(1, #flowerColors)], CanCollide = false })
		f.CanTouch = false
	end
end

-- Поляна с яйцами и гнездо Стража
newPart({ Name = "EggArena", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 36, 36),
	CFrame = CFrame.new(0, 0.3, 255) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 235, 170), Material = Enum.Material.Sand })
for k = 1, 7 do
	local angle = math.rad(k * 26 - 10)
	newPart({ Name = "NestRock", Size = Vector3.new(rng:NextNumber(4, 7), rng:NextNumber(3, 6), rng:NextNumber(4, 7)),
		CFrame = CFrame.new(GUARD_HOME + Vector3.new(math.cos(angle) * 12, 1.5, 4 + math.sin(angle) * 6)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
		Color = Color3.fromRGB(90, 80, 100), Material = Enum.Material.Slate })
end

---------------------------------------------------------------------
-- ПИТОМЦЫ (такой же код есть в клиентском скрипте)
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
	piece(Vector3.new(1.8, 1.6, 1.6), CFrame.new(0, 1.2, -1.2), def.body)                    -- голова
	piece(Vector3.new(0.3, 0.45, 0.1), CFrame.new(-0.45, 1.35, -2.03), Color3.new(0, 0, 0))   -- глаза
	piece(Vector3.new(0.3, 0.45, 0.1), CFrame.new(0.45, 1.35, -2.03), Color3.new(0, 0, 0))
	piece(Vector3.new(0.8, 0.5, 0.3), CFrame.new(0, 0.85, -2.1), def.accent)                  -- нос
	for _, lx in ipairs({ -0.65, 0.65 }) do
		for _, lz in ipairs({ -0.85, 0.85 }) do
			piece(Vector3.new(0.5, 0.7, 0.5), CFrame.new(lx, -1.15, lz), def.body)
		end
	end
	piece(Vector3.new(0.5, 0.5, 0.9), CFrame.new(0, 0.4, 1.6), def.accent, accentMat)        -- хвост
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
-- ЯЙЦА
---------------------------------------------------------------------
local eggs = {}
for index, def in ipairs(EGGS) do
	local part = newPart({ Name = def.name, Size = Vector3.new(6, 8, 6), Position = def.position, Color = def.color,
		Material = index == 2 and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	local spots = {}
	for k = 1, 6 do
		local angle = k * math.pi / 3
		local spot = newPart({ Name = "Spot", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2),
			Position = def.position + Vector3.new(math.cos(angle) * 2.75, (k % 2 == 0) and 1.2 or -0.8, math.sin(angle) * 2.75),
			Color = def.spot, CanCollide = false })
		table.insert(spots, spot)
	end
	local pedestal = newPart({ Name = "EggStand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 9, 9),
		CFrame = CFrame.new(def.position.X, 0.5, def.position.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = def.color, Material = Enum.Material.Neon })

	-- полоска здоровья
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 220, 0, 64)
	gui.StudsOffset = Vector3.new(0, 7, 0)
	gui.MaxDistance = 120
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.5, 0)
	title.BackgroundTransparency = 1
	title.Text = def.name
	title.TextColor3 = def.color
	title.TextStrokeTransparency = 0
	title.TextScaled = true
	title.Font = Enum.Font.FredokaOne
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
	hpText.Font = Enum.Font.GothamBold
	hpText.ZIndex = 2
	hpText.Parent = barBack
	gui.Parent = part

	local egg = { def = def, index = index, part = part, spots = spots, hp = def.hp, alive = true,
		gui = gui, bar = bar, hpText = hpText, stand = pedestal }
	eggs[index] = egg
end

local function updateEggGui(egg)
	local ratio = math.clamp(egg.hp / egg.def.hp, 0, 1)
	egg.bar.Size = UDim2.new(ratio, 0, 1, 0)
	egg.hpText.Text = fmt(math.max(egg.hp, 0)) .. " / " .. fmt(egg.def.hp) .. " HP"
end
for _, egg in ipairs(eggs) do updateEggGui(egg) end

local function setEggVisible(egg, visible)
	local t = visible and 0 or 1
	egg.part.Transparency = t
	egg.part.CanCollide = visible
	for _, spot in ipairs(egg.spots) do spot.Transparency = t end
	egg.gui.Enabled = visible
end

local function damagePopup(egg, amount)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 120, 0, 40)
	gui.StudsOffset = Vector3.new(rng:NextNumber(-2, 2), 3, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = "-" .. fmt(amount)
	label.TextColor3 = Color3.fromRGB(255, 80, 80)
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = gui
	gui.Parent = egg.part
	TweenService:Create(gui, TweenInfo.new(0.7), { StudsOffset = gui.StudsOffset + Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.7), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(gui, 0.75)
end

---------------------------------------------------------------------
-- СТРАЖ
---------------------------------------------------------------------
local guardian = {}
do
	local model = Instance.new("Model")
	model.Name = "Guardian"
	local root = newPart({ Name = "Root", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(), Transparency = 1, CanCollide = false, Parent = model })
	model.PrimaryPart = root
	local dark = Color3.fromRGB(60, 35, 90)
	local function gpart(size, offset, color, material, rot)
		local p = newPart({ Size = size, CFrame = CFrame.new(offset) * (rot or CFrame.new()), Color = color,
			Material = material or Enum.Material.SmoothPlastic, CanCollide = false, Parent = model })
		p.CanTouch = false
		return p
	end
	gpart(Vector3.new(9, 6, 11), Vector3.new(0, 7, 1), dark)
	gpart(Vector3.new(7, 6, 6), Vector3.new(0, 10, -6), dark)
	gpart(Vector3.new(1.4, 1, 0.3), Vector3.new(-1.6, 11, -9.1), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	gpart(Vector3.new(1.4, 1, 0.3), Vector3.new(1.6, 11, -9.1), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	gpart(Vector3.new(5, 1, 1), Vector3.new(0, 8.3, -9.1), Color3.fromRGB(255, 255, 255))
	gpart(Vector3.new(1, 3.5, 1), Vector3.new(-2.6, 14, -6), Color3.fromRGB(230, 220, 200), nil, CFrame.Angles(0, 0, math.rad(20)))
	gpart(Vector3.new(1, 3.5, 1), Vector3.new(2.6, 14, -6), Color3.fromRGB(230, 220, 200), nil, CFrame.Angles(0, 0, math.rad(-20)))
	for _, lx in ipairs({ -3, 3 }) do
		for _, lz in ipairs({ -3, 5 }) do
			gpart(Vector3.new(2.4, 4, 2.4), Vector3.new(lx, 2, lz), dark)
		end
	end
	gpart(Vector3.new(0.6, 6, 8), Vector3.new(-5.5, 10, 2), Color3.fromRGB(130, 60, 200), Enum.Material.Neon, CFrame.Angles(0, 0, math.rad(40)))
	gpart(Vector3.new(0.6, 6, 8), Vector3.new(5.5, 10, 2), Color3.fromRGB(130, 60, 200), Enum.Material.Neon, CFrame.Angles(0, 0, math.rad(-40)))
	model.Parent = MAP
	guardian.model = model
	guardian.pos = Vector3.new(GUARD_HOME.X, 0, GUARD_HOME.Z)
	guardian.facing = Vector3.new(0, 0, -1)
	guardian.label = billboard(root, "Zzz", Color3.fromRGB(200, 200, 255), UDim2.new(0, 200, 0, 60), Vector3.new(0, 18, 0))
	model:PivotTo(CFrame.lookAt(GUARD_HOME, GUARD_HOME + guardian.facing))
end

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
	hum.JumpPower = 50
end

local function refreshPlot(player)
	local st = state[player]
	if not st or not st.plot then return end
	for i, ped in ipairs(st.plot.pedestals) do
		if ped.model then ped.model:Destroy() ped.model = nil end
		local entry = st.pets[i]
		local def = entry and petDef(entry)
		if def then
			local model = buildPet(def, 1.2)
			local top = ped.part.Position.Y + ped.part.Size.Y / 2
			model:PivotTo(CFrame.new(ped.part.Position.X, top + 1.5 * 1.2, ped.part.Position.Z) * CFrame.Angles(0, math.pi, 0))
			model.Parent = MAP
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
	return plot and math.abs(pos.X - plot.center.X) < 17 and math.abs(pos.Z - plot.center.Z) < 17
end

local function endCarry(player)
	local st = state[player]
	if not st or not st.carrying then return end
	if st.carrying.model then st.carrying.model:Destroy() end
	st.carrying = nil
	remotes.Carry:FireClient(player, "end")
	applySpeed(player)
end

local function loseCarry(player, reason)
	if reason then notify(player, reason, Color3.fromRGB(255, 90, 90)) end
	endCarry(player)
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
	endCarry(player)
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

	-- питомец над головой
	local model = buildPet(def, 0.8)
	model:PivotTo(head.CFrame * CFrame.new(0, 3.2, 0))
	model.Parent = char
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			local w = Instance.new("WeldConstraint")
			w.Part0 = head
			w.Part1 = p
			w.Parent = p
		end
	end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = false end
	end

	st.carrying = { def = def, egg = egg.def, model = model, phase = "reveal" }
	hum.WalkSpeed = 0
	hum.JumpHeight = 0
	hum.JumpPower = 0

	local newBest = def.displayChance > st.best
	if newBest then st.best = def.displayChance end
	local rarity = RARITIES[def.rarity]
	remotes.Reveal:FireClient(player, def, def.displayChance, rarity.name, rarity.color, newBest, fmt(def.income))

	local carry = st.carrying
	task.delay(REVEAL_TIME, function()
		if state[player] and state[player].carrying == carry then
			carry.phase = "run"
			carry.deadline = os.clock() + CARRY_TIME
			applySpeed(player)
			remotes.Carry:FireClient(player, "start", CARRY_TIME, def.name)
		end
	end)
end

local function breakEgg(egg, player)
	egg.alive = false
	setEggVisible(egg, false)
	local burst = Instance.new("ParticleEmitter")
	burst.Color = ColorSequence.new(egg.def.color, egg.def.spot)
	burst.Size = NumberSequence.new(1, 0)
	burst.Speed = NumberRange.new(15, 30)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Lifetime = NumberRange.new(0.6, 1)
	burst.Rate = 0
	burst.Parent = egg.stand
	burst:Emit(60)
	Debris:AddItem(burst, 2)
	givePet(player, egg)
	task.delay(egg.def.respawn, function()
		egg.hp = egg.def.hp
		egg.alive = true
		updateEggGui(egg)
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
			local d = (egg.part.Position - root.Position).Magnitude
			if d < bestDist then best, bestDist = egg, d end
		end
	end
	if not best then return end
	st.lastHit = now
	local power = player.leaderstats["Сила"].Value
	best.hp = best.hp - power
	damagePopup(best, power)
	TweenService:Create(best.part, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
		{ Size = Vector3.new(6.6, 8.6, 6.6) }):Play()
	updateEggGui(best)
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
		loseCarry(player, "Ты бросил питомца, и он убежал в лес")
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
	local data = {
		money = stats["Деньги"].Value, power = stats["Сила"].Value, speed = stats["Скорость"].Value,
		pets = st.pets, best = st.best,
	}
	local ok, err = pcall(function() store:SetAsync("Player_" .. player.UserId, data) end)
	if not ok then warn("Сохранение не удалось:", err) end
end

local function onCharacter(player, char)
	local st = state[player]
	if st and st.carrying then endCarry(player) end
	local root = char:WaitForChild("HumanoidRootPart", 5)
	local hum = char:WaitForChild("Humanoid", 5)
	if not root or not hum then return end
	hum.UseJumpPower = false
	task.wait(0.1)
	if st and st.plot then
		char:PivotTo(CFrame.new(st.plot.center + Vector3.new(0, 4, 10)) * CFrame.Angles(0, math.pi, 0))
	end
	applySpeed(player)
	hum.Died:Connect(function()
		if state[player] and state[player].carrying then loseCarry(player, "Питомец потерялся…") end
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
			notify(player, "Иди в Цветочный лес, разбей яйцо киркой и неси питомца на базу!", Color3.fromRGB(255, 230, 120))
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
-- ЦИКЛЫ: доход, беговые дорожки, автосохранение
---------------------------------------------------------------------
task.spawn(function()
	local saveTimer = 0
	while true do
		task.wait(1)
		saveTimer = saveTimer + 1
		for player, st in pairs(state) do
			local stats = player:FindFirstChild("leaderstats")
			if stats then
				stats["Деньги"].Value = stats["Деньги"].Value + totalIncome(st)
				local root = getRoot(player)
				local hum = getHumanoid(player)
				if root and hum and hum.MoveDirection.Magnitude > 0.1 then
					for _, belt in ipairs(treadmills) do
						local rel = belt.CFrame:PointToObjectSpace(root.Position)
						if math.abs(rel.X) < 5 and math.abs(rel.Z) < 12 and rel.Y > 0 and rel.Y < 6 then
							stats["Скорость"].Value = stats["Скорость"].Value + 1
						end
					end
				end
			end
			if saveTimer >= 60 then saveData(player) end
		end
		if saveTimer >= 60 then saveTimer = 0 end
	end
end)

---------------------------------------------------------------------
-- ГЛАВНЫЙ ЦИКЛ: доставка, таймер, погоня Стража
---------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local target, targetRoot, targetSpeed, targetDist = nil, nil, 0, math.huge
	for player, st in pairs(state) do
		local carry = st.carrying
		if carry and carry.phase == "run" then
			local root = getRoot(player)
			if not root then
				loseCarry(player, nil)
			elseif inPlot(st.plot, root.Position) then
				deliver(player)
			elseif now > carry.deadline then
				loseCarry(player, "Время вышло! Питомец убежал.")
			elseif root.Position.Z > GATE_Z then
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
		guardian.label.Text = "!!!"
		guardian.label.TextColor3 = Color3.fromRGB(255, 60, 60)
	else
		goal = Vector3.new(GUARD_HOME.X, 0, GUARD_HOME.Z)
		speed = 14
		guardian.label.Text = "Zzz"
		guardian.label.TextColor3 = Color3.fromRGB(200, 200, 255)
	end
	local delta = goal - guardian.pos
	local dist = delta.Magnitude
	if dist > 0.2 then
		local dir = delta.Unit
		local step = math.min(dist, speed * dt)
		local p = guardian.pos + dir * step
		guardian.pos = Vector3.new(
			math.clamp(p.X, -CORRIDOR_WIDTH / 2 + 6, CORRIDOR_WIDTH / 2 - 6), 0,
			math.clamp(p.Z, GATE_Z + 6, CORRIDOR_END - 8))
		guardian.facing = dir
	elseif not target then
		guardian.facing = Vector3.new(0, 0, -1)
	end
	local bob = target and math.abs(math.sin(now * 10)) * 0.8 or math.sin(now * 2) * 0.2
	local at = guardian.pos + Vector3.new(0, GUARD_HOME.Y + bob, 0)
	guardian.model:PivotTo(CFrame.lookAt(at, at + guardian.facing))

	if target and targetDist < 8 then
		loseCarry(target, "Страж отобрал питомца! Прокачай скорость на беговой дорожке.")
		local push = guardian.facing * 70 + Vector3.new(0, 45, 0)
		targetRoot.AssemblyLinearVelocity = push
	end
end)

print("Яйцелом запущен: яиц " .. #eggs .. ", баз " .. #plots)
