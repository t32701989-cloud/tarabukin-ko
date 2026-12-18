--[[
	«ЯЙЦЕЛОМ» — версия 1 (интерфейс игрока)
	Куда положить: StarterPlayer → StarterPlayerScripts → LocalScript (вставить весь этот текст).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("EggRemotes")
local R = {}
for _, name in ipairs({ "Hit", "Upgrade", "Drop", "Reveal", "Carry", "Notify" }) do
	R[name] = remotes:WaitForChild(name)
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
local function spaced(n)
	n = math.floor(n)
	if n >= 1e9 then return fmt(n) end
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^%s+", ""))
end
local function upgradeCost(power)
	return math.floor(10 * power ^ 1.45)
end

---------------------------------------------------------------------
-- ОСНОВА ИНТЕРФЕЙСА
---------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "EggHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function label(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	for k, v in pairs(props) do l[k] = v end
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(20, 20, 30)
	stroke.Parent = l
	l.Parent = parent
	return l
end

local function button(parent, text, color, pos, size)
	local b = Instance.new("TextButton")
	b.Text = text
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = color
	b.Position = pos
	b.Size = size
	b.AutoButtonColor = true
	Instance.new("UICorner", b).CornerRadius = UDim.new(0.25, 0)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(20, 20, 30)
	stroke.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.Parent = b
	b.Parent = parent
	return b
end

-- Панель статистики (слева)
local panel = Instance.new("Frame")
panel.Position = UDim2.new(0.015, 0, 0.3, 0)
panel.Size = UDim2.new(0.19, 0, 0.26, 0)
panel.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
panel.BackgroundTransparency = 0.25
Instance.new("UICorner", panel).CornerRadius = UDim.new(0.08, 0)
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0.03, 0)
list.Parent = panel
local panelPad = Instance.new("UIPadding")
panelPad.PaddingLeft = UDim.new(0.06, 0)
panelPad.PaddingTop = UDim.new(0.05, 0)
panelPad.Parent = panel
panel.Parent = gui
local constraint = Instance.new("UISizeConstraint")
constraint.MinSize = Vector2.new(170, 130)
constraint.Parent = panel

local moneyLabel = label(panel, { Size = UDim2.new(0.94, 0, 0.22, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(120, 255, 120) })
local incomeLabel = label(panel, { Size = UDim2.new(0.94, 0, 0.18, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(190, 255, 190) })
local powerLabel = label(panel, { Size = UDim2.new(0.94, 0, 0.2, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(150, 210, 255) })
local speedLabel = label(panel, { Size = UDim2.new(0.94, 0, 0.2, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 220, 110) })

-- Кнопки внизу
local upgradeBtn = button(gui, "", Color3.fromRGB(60, 190, 80), UDim2.new(0.3, 0, 0.86, 0), UDim2.new(0.2, 0, 0.09, 0))
local autoBtn = button(gui, "Авто-удар: ВЫКЛ", Color3.fromRGB(110, 110, 120), UDim2.new(0.52, 0, 0.86, 0), UDim2.new(0.18, 0, 0.09, 0))
local dropBtn = button(gui, "Бросить питомца", Color3.fromRGB(220, 60, 60), UDim2.new(0.41, 0, 0.75, 0), UDim2.new(0.18, 0, 0.08, 0))
dropBtn.Visible = false

-- «БЕГИ!!» и таймер
local runBanner = label(gui, { Text = "БЕГИ!!", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.06, 0),
	Size = UDim2.new(0.4, 0, 0.12, 0), TextColor3 = Color3.fromRGB(255, 60, 60), Visible = false })
local runTimer = label(gui, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.18, 0),
	Size = UDim2.new(0.5, 0, 0.05, 0), TextColor3 = Color3.fromRGB(255, 255, 255), Visible = false })

-- Уведомления
local note = label(gui, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.25, 0),
	Size = UDim2.new(0.6, 0, 0.05, 0), TextTransparency = 1 })
local noteStroke = note:FindFirstChildOfClass("UIStroke")
local noteToken = 0
local function showNote(text, color)
	noteToken = noteToken + 1
	local token = noteToken
	note.Text = text
	note.TextColor3 = color or Color3.new(1, 1, 1)
	note.TextTransparency = 0
	noteStroke.Transparency = 0
	task.delay(3, function()
		if token == noteToken then
			TweenService:Create(note, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			TweenService:Create(noteStroke, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		end
	end)
end
R.Notify.OnClientEvent:Connect(showNote)

---------------------------------------------------------------------
-- СТАТИСТИКА
---------------------------------------------------------------------
local stats = player:WaitForChild("leaderstats")
local money = stats:WaitForChild("Деньги")
local power = stats:WaitForChild("Сила")
local speed = stats:WaitForChild("Скорость")

local function refreshStats()
	moneyLabel.Text = "$ " .. fmt(money.Value)
	incomeLabel.Text = "+$" .. fmt(player:GetAttribute("Income") or 0) .. " в секунду"
	powerLabel.Text = "Сила кирки: " .. fmt(power.Value)
	speedLabel.Text = "Скорость: " .. fmt(speed.Value)
	local cost = upgradeCost(power.Value)
	upgradeBtn.Text = "Улучшить кирку  $" .. fmt(cost)
	upgradeBtn.BackgroundColor3 = money.Value >= cost and Color3.fromRGB(60, 190, 80) or Color3.fromRGB(110, 110, 120)
end
money.Changed:Connect(refreshStats)
power.Changed:Connect(refreshStats)
speed.Changed:Connect(refreshStats)
player:GetAttributeChangedSignal("Income"):Connect(refreshStats)
refreshStats()

upgradeBtn.MouseButton1Click:Connect(function() R.Upgrade:FireServer() end)
dropBtn.MouseButton1Click:Connect(function() R.Drop:FireServer() end)

---------------------------------------------------------------------
-- УДАРЫ КИРКОЙ
---------------------------------------------------------------------
local function swing()
	R.Hit:FireServer()
	local char = player.Character
	local tool = char and char:FindFirstChild("Кирка")
	if tool then
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
	end
end

local hooked = {}
local function hookTool(tool)
	if tool:IsA("Tool") and tool.Name == "Кирка" and not hooked[tool] then
		hooked[tool] = true
		tool.Activated:Connect(swing)
	end
end
local function watch(container)
	for _, c in ipairs(container:GetChildren()) do hookTool(c) end
	container.ChildAdded:Connect(hookTool)
end
watch(player:WaitForChild("Backpack"))
player.CharacterAdded:Connect(function(char)
	watch(char)
	watch(player:WaitForChild("Backpack"))
end)
if player.Character then watch(player.Character) end

local autoOn = false
autoBtn.MouseButton1Click:Connect(function()
	autoOn = not autoOn
	autoBtn.Text = autoOn and "Авто-удар: ВКЛ" or "Авто-удар: ВЫКЛ"
	autoBtn.BackgroundColor3 = autoOn and Color3.fromRGB(240, 170, 30) or Color3.fromRGB(110, 110, 120)
end)
task.spawn(function()
	while true do
		task.wait(0.35)
		if autoOn then swing() end
	end
end)

---------------------------------------------------------------------
-- ПЕРЕНОС ПИТОМЦА
---------------------------------------------------------------------
local carryDeadline = nil
R.Carry.OnClientEvent:Connect(function(action, seconds, petName)
	if action == "start" then
		carryDeadline = os.clock() + seconds
		runBanner.Visible = true
		runTimer.Visible = true
		dropBtn.Visible = true
		runTimer.Text = "Неси «" .. tostring(petName) .. "» на свою базу!"
	else
		carryDeadline = nil
		runBanner.Visible = false
		runTimer.Visible = false
		dropBtn.Visible = false
	end
end)
RunService.RenderStepped:Connect(function()
	if carryDeadline then
		local left = math.max(0, carryDeadline - os.clock())
		local pulse = 1 + math.abs(math.sin(os.clock() * 8)) * 0.08
		runBanner.Size = UDim2.new(0.4 * pulse, 0, 0.12 * pulse, 0)
		local base = runTimer.Text:match("^(.-)%s+%d+ с$") or runTimer.Text
		runTimer.Text = base .. "  " .. math.ceil(left) .. " с"
		runTimer.TextColor3 = left < 10 and Color3.fromRGB(255, 90, 90) or Color3.new(1, 1, 1)
	end
end)

---------------------------------------------------------------------
-- РАСКРЫТИЕ ПИТОМЦА
---------------------------------------------------------------------
-- такой же конструктор питомцев, как на сервере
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
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = CFrame.new(cf.Position * scale) * cf.Rotation
		p.Parent = model
		return p
	end
	local accentMat = def.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local body = piece(Vector3.new(2, 1.8, 2.6), CFrame.new(0, 0, 0), def.body)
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
	return model
end

local overlay = Instance.new("Frame")
overlay.Size = UDim2.new(1, 0, 1, 0)
overlay.BackgroundColor3 = Color3.fromRGB(10, 5, 25)
overlay.BackgroundTransparency = 0.15
overlay.Visible = false
overlay.ZIndex = 10
overlay.Parent = gui

local rays = {}
for i = 0, 11 do
	local ray = Instance.new("Frame")
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Position = UDim2.new(0.5, 0, 0.5, 0)
	ray.Size = UDim2.new(2.2, 0, 0.06, 0)
	ray.Rotation = i * 15
	ray.BorderSizePixel = 0
	ray.BackgroundColor3 = Color3.new(1, 1, 1)
	ray.BackgroundTransparency = 0.55
	ray.ZIndex = 11
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = ray
	ray.Parent = overlay
	table.insert(rays, ray)
end

local viewport = Instance.new("ViewportFrame")
viewport.AnchorPoint = Vector2.new(0.5, 0.5)
viewport.Position = UDim2.new(0.5, 0, 0.5, 0)
viewport.Size = UDim2.new(0.42, 0, 0.42, 0)
viewport.BackgroundTransparency = 1
viewport.Ambient = Color3.fromRGB(200, 200, 200)
viewport.LightColor = Color3.new(1, 1, 1)
viewport.LightDirection = Vector3.new(-1, -1, 1)
viewport.ZIndex = 12
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1
aspect.Parent = viewport
viewport.Parent = overlay
local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 40
vpCam.Parent = viewport
viewport.CurrentCamera = vpCam

local chanceTitle = label(overlay, { Text = "ШАНС", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.06, 0),
	Size = UDim2.new(0.3, 0, 0.045, 0), TextColor3 = Color3.fromRGB(255, 220, 120), ZIndex = 13 })
local chanceText = label(overlay, { Text = "1 к 1", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.1, 0),
	Size = UDim2.new(0.6, 0, 0.12, 0), ZIndex = 13 })
local bestText = label(overlay, { Text = "НОВЫЙ РЕКОРД!", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.225, 0),
	Size = UDim2.new(0.3, 0, 0.05, 0), TextColor3 = Color3.fromRGB(255, 230, 60), Visible = false, ZIndex = 13, Rotation = -4 })
local nameText = label(overlay, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.73, 0),
	Size = UDim2.new(0.7, 0, 0.1, 0), ZIndex = 13 })
local rarityText = label(overlay, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.83, 0),
	Size = UDim2.new(0.4, 0, 0.05, 0), ZIndex = 13 })
local incomeText = label(overlay, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.885, 0),
	Size = UDim2.new(0.3, 0, 0.045, 0), TextColor3 = Color3.fromRGB(120, 255, 120), ZIndex = 13 })
local flash = Instance.new("Frame")
flash.Size = UDim2.new(1, 0, 1, 0)
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.ZIndex = 20
flash.Parent = overlay

local revealing = false
local revealModel = nil
local revealSpin = 0
RunService.RenderStepped:Connect(function(dt)
	if not revealing then return end
	for _, ray in ipairs(rays) do ray.Rotation = ray.Rotation + dt * 25 end
	if revealModel then
		revealSpin = revealSpin + dt * 1.2
		revealModel:PivotTo(CFrame.Angles(0, revealSpin, 0))
	end
end)

R.Reveal.OnClientEvent:Connect(function(def, chance, rarityName, rarityColor, newBest, incomeStr)
	revealing = true
	if revealModel then revealModel:Destroy() end
	revealModel = buildPet(def, 1)
	revealModel.Parent = viewport
	revealSpin = math.pi * 0.8
	vpCam.CFrame = CFrame.lookAt(Vector3.new(0, 2.2, -9.5), Vector3.new(0, 0.6, 0))

	viewport.ImageColor3 = Color3.new(0, 0, 0)       -- силуэт
	for _, ray in ipairs(rays) do ray.BackgroundColor3 = Color3.fromRGB(150, 120, 255) end
	chanceText.TextColor3 = Color3.new(1, 1, 1)
	bestText.Visible = false
	rarityText.Text = ""
	incomeText.Text = ""
	overlay.Visible = true

	-- имя по буквам (кириллица — через utf8)
	local chars = {}
	for _, code in utf8.codes(def.name) do table.insert(chars, utf8.char(code)) end
	local shown = {}
	local function renderName()
		local out = {}
		for i, ch in ipairs(chars) do
			if ch == " " or shown[i] then out[i] = ch else out[i] = "?" end
		end
		nameText.Text = table.concat(out)
	end
	renderName()
	nameText.TextColor3 = Color3.fromRGB(200, 200, 220)

	-- 1) растущий шанс
	local countTime = 2.4
	local start = os.clock()
	while os.clock() - start < countTime do
		local f = (os.clock() - start) / countTime
		f = f * f
		chanceText.Text = "1 к " .. spaced(math.max(1, math.exp(math.log(chance) * f)))
		task.wait()
	end
	chanceText.Text = "1 к " .. spaced(chance)

	-- 2) буквы открываются
	local order = {}
	for i = 1, #chars do table.insert(order, i) end
	for i = #order, 2, -1 do
		local j = math.random(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local step = 0.9 / math.max(#order, 1)
	for _, i in ipairs(order) do
		shown[i] = true
		renderName()
		task.wait(step)
	end

	-- 3) вспышка и цвет
	flash.BackgroundTransparency = 0
	TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	viewport.ImageColor3 = Color3.new(1, 1, 1)
	for _, ray in ipairs(rays) do ray.BackgroundColor3 = rarityColor end
	chanceText.TextColor3 = rarityColor
	nameText.TextColor3 = rarityColor
	rarityText.Text = rarityName
	rarityText.TextColor3 = rarityColor
	incomeText.Text = "+$" .. incomeStr .. " в секунду"
	bestText.Visible = newBest

	task.wait(1.4)
	overlay.Visible = false
	revealing = false
	if revealModel then revealModel:Destroy() revealModel = nil end
end)
