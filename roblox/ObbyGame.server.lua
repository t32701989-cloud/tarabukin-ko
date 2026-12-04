--[[
	ОББИ «ЛАВОВЫЙ ПАРКУР»
	Как запустить:
	  1. Откройте Roblox Studio → New → Baseplate.
	  2. В окне Explorer нажмите «+» у ServerScriptService → Script.
	  3. Удалите текст внутри и вставьте весь этот файл.
	  4. Нажмите Play (F5).
	Скрипт сам строит всю карту: 6 этапов, чекпоинты, монеты, лаву, финиш.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")

---------------------------------------------------------------------
-- НАСТРОЙКИ
---------------------------------------------------------------------
local BASE_Y = 10                 -- высота трассы
local COIN_RESPAWN = 10           -- через сколько секунд монета появится снова
local FINISH_REWARD = 50          -- монет за прохождение
local SPINNER_SPEED = 1.6         -- скорость вращающейся балки (рад/с)

local COLORS = {
	platform = Color3.fromRGB(240, 240, 240),
	small = Color3.fromRGB(255, 170, 60),
	moving = Color3.fromRGB(60, 160, 255),
	vanish = Color3.fromRGB(170, 90, 255),
	checkpoint = Color3.fromRGB(70, 220, 100),
	lava = Color3.fromRGB(255, 60, 30),
	coin = Color3.fromRGB(255, 210, 40),
	finish = Color3.fromRGB(255, 200, 0),
}

---------------------------------------------------------------------
-- ПОДГОТОВКА
---------------------------------------------------------------------
local old = workspace:FindFirstChild("Obby")
if old then old:Destroy() end

local MAP = Instance.new("Folder")
MAP.Name = "Obby"
MAP.Parent = workspace

-- Отключаем чужие точки появления, чтобы игроки спавнились на старте
for _, obj in ipairs(workspace:GetDescendants()) do
	if obj:IsA("SpawnLocation") then
		obj.Enabled = false
	end
end

Lighting.ClockTime = 14

local function makePart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		if key ~= "Parent" then
			p[key] = value
		end
	end
	p.Parent = props.Parent or MAP
	return p
end

local function addLabel(part, text, color, height)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 220, 0, 50)
	gui.StudsOffset = Vector3.new(0, height or 6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
	gui.Parent = part
end

local function getHumanoid(hit)
	local model = hit and hit.Parent
	if not model then return nil end
	return model:FindFirstChildOfClass("Humanoid")
end

local function notify(player, text, color)
	local playerGui = player:FindFirstChild("PlayerGui")
	if not playerGui then return end
	local prev = playerGui:FindFirstChild("ObbyNotify")
	if prev then prev:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "ObbyNotify"
	gui.ResetOnSpawn = false

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0.5, 0, 0.08, 0)
	label.Position = UDim2.new(0.25, 0, 0.12, 0)
	label.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	label.BackgroundTransparency = 0.25
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = text
	Instance.new("UICorner", label)
	label.Parent = gui

	gui.Parent = playerGui
	Debris:AddItem(gui, 2.5)
end

local function makeKill(part)
	part.Touched:Connect(function(hit)
		local hum = getHumanoid(hit)
		if hum and hum.Health > 0 then
			hum.Health = 0
		end
	end)
end

---------------------------------------------------------------------
-- ПОСТРОЕНИЕ ТРАССЫ
---------------------------------------------------------------------
local zCursor = 0     -- где заканчивается последняя платформа (по оси Z)
local level = 0       -- текущий подъём трассы

-- Ставит платформу на расстоянии gap от предыдущей
local function place(size, opts)
	opts = opts or {}
	local gap = opts.gap or 6
	local cz = zCursor + gap + size.Z / 2
	local p = makePart({
		Name = opts.name or "Platform",
		Size = size,
		Position = Vector3.new(opts.x or 0, BASE_Y + level + (opts.y or 0), cz),
		Color = opts.color or COLORS.platform,
		Material = opts.material or Enum.Material.SmoothPlastic,
	})
	zCursor = cz + size.Z / 2
	return p
end

-- Монеты
local coins = {}
local function addCoin(onPart)
	local pos = onPart.Position + Vector3.new(0, onPart.Size.Y / 2 + 2.5, 0)
	local coin = makePart({
		Name = "Coin",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 2.4, 2.4),
		Position = pos,
		Color = COLORS.coin,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	table.insert(coins, { part = coin, base = pos })

	local active = true
	coin.Touched:Connect(function(hit)
		if not active then return end
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player then return end
		local stats = player:FindFirstChild("leaderstats")
		if not stats then return end
		active = false
		stats.Coins.Value += 1
		coin.Transparency = 1
		task.delay(COIN_RESPAWN, function()
			coin.Transparency = 0
			active = true
		end)
	end)
end

-- Чекпоинты (номер = этап)
local checkpoints = {}
local function addCheckpoint(opts)
	opts = opts or {}
	local index = #checkpoints + 1
	local pad = place(Vector3.new(14, 1, 14), {
		gap = opts.gap or 6,
		name = "Checkpoint" .. index,
		color = opts.color or COLORS.checkpoint,
		material = Enum.Material.Neon,
	})
	checkpoints[index] = pad
	addLabel(pad, opts.title or ("Этап " .. index), Color3.new(1, 1, 1))

	pad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player then return end
		local stats = player:FindFirstChild("leaderstats")
		if not stats then return end
		if stats.Stage.Value < index then
			stats.Stage.Value = index
			if opts.onReach then
				opts.onReach(player, stats)
			else
				notify(player, "Чекпоинт! Этап " .. index, Color3.fromRGB(120, 255, 140))
			end
		end
	end)
	return pad
end

-- СТАРТ -------------------------------------------------------------
local start = addCheckpoint({ gap = 0, title = "СТАРТ" })
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(6, 1, 6)
spawn.Position = start.Position + Vector3.new(0, 1, 0)
spawn.Transparency = 1
spawn.CanCollide = false
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = MAP

-- ЭТАП 1: простые прыжки -------------------------------------------
for i = 1, 6 do
	local p = place(Vector3.new(6, 1, 6), { gap = 5, x = math.sin(i * 1.3) * 5 })
	if i % 2 == 0 then addCoin(p) end
end
addCheckpoint()

-- ЭТАП 2: маленькие платформы вверх --------------------------------
for i = 1, 6 do
	local p = place(Vector3.new(3, 1, 3), {
		gap = 5, y = i * 1.5, x = (i % 2 == 0) and 3 or -3, color = COLORS.small,
	})
	if i == 3 or i == 6 then addCoin(p) end
end
level += 9
addCheckpoint()

-- ЭТАП 3: мост с лавовыми полосами ---------------------------------
local bridge = place(Vector3.new(8, 1, 64), { gap = 5 })
for i = 1, 5 do
	local strip = makePart({
		Name = "LavaStrip",
		Size = Vector3.new(8, 1.2, 2),
		Position = Vector3.new(0, bridge.Position.Y + 1.1, bridge.Position.Z - 32 + i * 11),
		Color = COLORS.lava,
		Material = Enum.Material.Neon,
	})
	makeKill(strip)
end
addCoin(bridge)
addCheckpoint()

-- ЭТАП 4: движущиеся платформы -------------------------------------
for i = 1, 5 do
	local p = place(Vector3.new(7, 1, 7), {
		gap = 5, x = (i % 2 == 0) and 10 or -10, color = COLORS.moving,
	})
	local goal = { Position = p.Position + Vector3.new((i % 2 == 0) and -20 or 20, 0, 0) }
	local info = TweenInfo.new(2.5 + i * 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(p, info, goal):Play()
end
addCheckpoint()

-- ЭТАП 5: исчезающие платформы -------------------------------------
for i = 1, 7 do
	local p = place(Vector3.new(6, 1, 6), {
		gap = 4, x = (i % 2 == 0) and 4 or -4, color = COLORS.vanish,
	})
	if i == 4 then addCoin(p) end

	local busy = false
	p.Touched:Connect(function(hit)
		if busy or not Players:GetPlayerFromCharacter(hit.Parent) then return end
		busy = true
		TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 0.85 }):Play()
		task.wait(0.6)
		p.CanCollide = false
		task.wait(2.5)
		p.CanCollide = true
		p.Transparency = 0
		busy = false
	end)
end
addCheckpoint()

-- ЭТАП 6: вращающаяся балка ----------------------------------------
local arena = place(Vector3.new(30, 1, 30), { gap = 5 })
local pillar = makePart({
	Name = "Pillar",
	Size = Vector3.new(2, 4, 2),
	Position = arena.Position + Vector3.new(0, 2.5, 0),
	Color = Color3.fromRGB(80, 80, 80),
})
local spinnerCenter = arena.Position + Vector3.new(0, 2.25, 0)
local spinner = makePart({
	Name = "Spinner",
	Size = Vector3.new(28, 1.5, 1.5),
	Position = spinnerCenter,
	Color = COLORS.lava,
	Material = Enum.Material.Neon,
	CanCollide = false,
})
makeKill(spinner)
addLabel(pillar, "Перепрыгивай балку!", Color3.fromRGB(255, 120, 90), 5)

-- ФИНИШ ------------------------------------------------------------
local finish = addCheckpoint({
	title = "ФИНИШ!",
	color = COLORS.finish,
	onReach = function(player, stats)
		stats.Wins.Value += 1
		stats.Coins.Value += FINISH_REWARD
		notify(player, "ПОБЕДА! +" .. FINISH_REWARD .. " монет", COLORS.finish)
	end,
})

local trophy = makePart({
	Name = "Trophy",
	Shape = Enum.PartType.Ball,
	Size = Vector3.new(3, 3, 3),
	Position = finish.Position + Vector3.new(0, 6, 0),
	Color = COLORS.finish,
	Material = Enum.Material.Neon,
	CanCollide = false,
})
local sparkle = Instance.new("ParticleEmitter")
sparkle.Rate = 40
sparkle.Lifetime = NumberRange.new(1, 2)
sparkle.Speed = NumberRange.new(8, 14)
sparkle.SpreadAngle = Vector2.new(180, 180)
sparkle.Color = ColorSequence.new(COLORS.finish, Color3.fromRGB(255, 80, 200))
sparkle.Parent = trophy

-- Портал «начать заново»
local portal = makePart({
	Name = "RestartPortal",
	Size = Vector3.new(6, 8, 1),
	Position = finish.Position + Vector3.new(0, 4.5, 6),
	Color = Color3.fromRGB(80, 200, 255),
	Material = Enum.Material.Neon,
	Transparency = 0.3,
	CanCollide = false,
})
addLabel(portal, "Пройти заново", Color3.fromRGB(150, 230, 255), 5)
portal.Touched:Connect(function(hit)
	local player = Players:GetPlayerFromCharacter(hit.Parent)
	if not player or not player:FindFirstChild("leaderstats") then return end
	player.leaderstats.Stage.Value = 1
	hit.Parent:PivotTo(checkpoints[1].CFrame + Vector3.new(0, 4, 0))
	notify(player, "Поехали заново!", Color3.fromRGB(150, 230, 255))
end)

-- ЛАВА ВНИЗУ -------------------------------------------------------
local lava = makePart({
	Name = "LavaFloor",
	Size = Vector3.new(120, 1, zCursor + 60),
	Position = Vector3.new(0, BASE_Y - 6, zCursor / 2),
	Color = COLORS.lava,
	Material = Enum.Material.Neon,
})
makeKill(lava)

-- АНИМАЦИИ (монеты крутятся, балка вращается) ----------------------
local t = 0
RunService.Heartbeat:Connect(function(dt)
	t += dt
	for _, c in ipairs(coins) do
		c.part.CFrame = CFrame.new(c.base + Vector3.new(0, math.sin(t * 3) * 0.3, 0))
			* CFrame.Angles(0, t * 2, 0)
	end
	spinner.CFrame = CFrame.new(spinnerCenter) * CFrame.Angles(0, t * SPINNER_SPEED, 0)
	trophy.CFrame = CFrame.new(finish.Position + Vector3.new(0, 6 + math.sin(t * 2) * 0.5, 0))
end)

---------------------------------------------------------------------
-- ИГРОКИ, СТАТИСТИКА И СОХРАНЕНИЕ
---------------------------------------------------------------------
-- Сохранение работает, если в Game Settings → Security включено
-- «Enable Studio Access to API Services» (и в опубликованной игре).
local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("ObbyData_v1")
	end)
	if ok then store = result end
end

local function loadData(player)
	if not store then return nil end
	local ok, data = pcall(function()
		return store:GetAsync("Player_" .. player.UserId)
	end)
	if ok then return data end
	warn("Не удалось загрузить данные:", data)
	return nil
end

local function saveData(player)
	if not store then return end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local data = {
		Stage = stats.Stage.Value,
		Coins = stats.Coins.Value,
		Wins = stats.Wins.Value,
	}
	local ok, err = pcall(function()
		store:SetAsync("Player_" .. player.UserId, data)
	end)
	if not ok then warn("Не удалось сохранить данные:", err) end
end

local function onCharacter(player, character)
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root then return end
	task.wait(0.1)
	local stats = player:FindFirstChild("leaderstats")
	local stage = stats and stats.Stage.Value or 1
	local cp = checkpoints[stage] or checkpoints[1]
	character:PivotTo(cp.CFrame + Vector3.new(0, 4, 0))
end

local function onPlayerAdded(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"

	local stage = Instance.new("IntValue")
	stage.Name = "Stage"
	stage.Value = 1
	stage.Parent = stats

	local coinsValue = Instance.new("IntValue")
	coinsValue.Name = "Coins"
	coinsValue.Parent = stats

	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = stats

	local data = loadData(player)
	if type(data) == "table" then
		stage.Value = math.clamp(data.Stage or 1, 1, #checkpoints)
		coinsValue.Value = data.Coins or 0
		wins.Value = data.Wins or 0
	end

	stats.Parent = player

	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(saveData)
game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		saveData(player)
	end
end)

print(("Обби построено: %d этапов, %d монет"):format(#checkpoints, #coins))
