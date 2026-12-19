--[[
	«ЯЙЦЕЛОМ» — версия 2 (клиент: интерфейс и все анимации)
	Куда положить: StarterPlayer → StarterPlayerScripts → LocalScript.

	Анимации:
	  • питомцы на базе прыгают и покачиваются, над ними всплывает «+$»
	  • питомец над головой подпрыгивает, пока ты бежишь
	  • яйца покачиваются, трясутся и сплющиваются от ударов, летят осколки
	  • разбитое яйцо: белое облако, скорлупа разлетается, вспышка
	  • Страж ходит, машет крыльями, рычит при пробуждении, трясёт камеру
	  • раскрытие: яйцо трясётся → вспышка → силуэт → растущий шанс → буквы → цвет + конфетти
	  • «БЕГИ!!»: пульсирующий баннер, полоса времени, красная виньетка, расширение обзора
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local FONT = Enum.Font.GothamBlack   -- жирный шрифт с кириллицей
local camera = workspace.CurrentCamera
local remotes = ReplicatedStorage:WaitForChild("EggRemotes")
local R = {}
for _, name in ipairs({ "Hit", "Upgrade", "Drop", "Reveal", "Carry", "Notify", "EggHit", "EggBreak", "Gain" }) do
	R[name] = remotes:WaitForChild(name)
end
local world = workspace:WaitForChild("EggWorld")

local FX = Instance.new("Folder")
FX.Name = "LocalFX"
FX.Parent = workspace

---------------------------------------------------------------------
-- УТИЛИТЫ
---------------------------------------------------------------------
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
	local out = tostring(n):reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^%s+", ""))
end
local function upgradeCost(power) return math.floor(10 * power ^ 1.45) end

local function playSound(id, volume, speed)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.5
	s.PlaybackSpeed = speed or 1
	s.Parent = camera
	s:Play()
	Debris:AddItem(s, 4)
end
local SND_HIT = "rbxasset://sounds/swordslash.wav"
local SND_PING = "rbxasset://sounds/electronicpingshort.wav"
local SND_TICK = "rbxasset://sounds/clickfast.wav"
local SND_OOF = "rbxasset://sounds/uuhhh.mp3"

local function fxPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	if props.Shape then p.Shape = props.Shape end
	for k, v in pairs(props) do
		if k ~= "Shape" then p[k] = v end
	end
	p.Parent = FX
	return p
end

-- всплывающий текст в мире (урон, +$, +скорость)
local function popup3D(pos, text, color, size, rise, duration)
	local anchor = fxPart({ Size = Vector3.new(0.2, 0.2, 0.2), Position = pos, Transparency = 1 })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, size or 120, 0, (size or 120) * 0.38)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 1, 0)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.Font = FONT
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Parent = l
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = l
	l.Parent = gui
	duration = duration or 0.9
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(gui, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, rise or 3, 0) }):Play()
	task.delay(duration * 0.55, function()
		TweenService:Create(l, TweenInfo.new(duration * 0.45), { TextTransparency = 1 }):Play()
		TweenService:Create(st, TweenInfo.new(duration * 0.45), { Transparency = 1 }):Play()
	end)
	Debris:AddItem(anchor, duration + 0.1)
end

-- осколки, разлетающиеся с физикой
local function debrisBurst(pos, color, count, speed, size)
	for _ = 1, count do
		local p = fxPart({ Size = Vector3.new(size, size * 0.4, size), Position = pos + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5), Color = color })
		p.Anchored = false
		p.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 2, math.random() * 1.2 + 0.4, (math.random() - 0.5) * 2) * speed
		p.AssemblyAngularVelocity = Vector3.new(math.random() * 20, math.random() * 20, math.random() * 20)
		TweenService:Create(p, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
		Debris:AddItem(p, 1.3)
	end
end

---------------------------------------------------------------------
-- ИНТЕРФЕЙС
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
	l.Font = FONT
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	for k, v in pairs(props) do l[k] = v end
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(20, 18, 30)
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = l
	local grad = Instance.new("UIGradient")     -- лёгкий объём: сверху светлее, снизу темнее
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 212))
	grad.Rotation = 90
	grad.Parent = l
	l.Parent = parent
	return l
end
local function withScale(obj)
	local s = Instance.new("UIScale")
	s.Parent = obj
	return s
end
local function bounce(scaleObj, from)
	scaleObj.Scale = from or 1.3
	TweenService:Create(scaleObj, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function button(parent, text, color, pos, size)
	local b = Instance.new("TextButton")
	b.Text = text
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextStrokeTransparency = 0
	b.TextStrokeColor3 = Color3.fromRGB(20, 18, 30)
	b.BackgroundColor3 = color
	b.Position = pos
	b.Size = size
	Instance.new("UICorner", b).CornerRadius = UDim.new(0.25, 0)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(20, 20, 30)
	stroke.Parent = b
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	grad.Rotation = 90
	grad.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.14, 0)
	pad.PaddingBottom = UDim.new(0.14, 0)
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.Parent = b
	local sc = withScale(b)
	b.MouseButton1Down:Connect(function() sc.Scale = 0.9 end)
	b.MouseButton1Up:Connect(function() bounce(sc, 0.9) end)
	b.MouseLeave:Connect(function() sc.Scale = 1 end)
	b.Parent = parent
	return b
end

-- статистика
local panel = Instance.new("Frame")
panel.Position = UDim2.new(0.015, 0, 0.3, 0)
panel.Size = UDim2.new(0.19, 0, 0.26, 0)
panel.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
panel.BackgroundTransparency = 0.25
Instance.new("UICorner", panel).CornerRadius = UDim.new(0.08, 0)
local panelStroke = Instance.new("UIStroke")
panelStroke.Thickness = 3
panelStroke.Color = Color3.fromRGB(255, 255, 255)
panelStroke.Transparency = 0.6
panelStroke.Parent = panel
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0.03, 0)
list.Parent = panel
local panelPad = Instance.new("UIPadding")
panelPad.PaddingLeft = UDim.new(0.06, 0)
panelPad.PaddingTop = UDim.new(0.05, 0)
panelPad.Parent = panel
local constraint = Instance.new("UISizeConstraint")
constraint.MinSize = Vector2.new(170, 130)
constraint.Parent = panel
panel.Parent = gui

local moneyLabel = label(panel, { Size = UDim2.new(0.94, 0, 0.22, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(120, 255, 120) })
local moneyScale = withScale(moneyLabel)
local incomeLabel = label(panel, { Size = UDim2.new(0.94, 0, 0.18, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(190, 255, 190) })
local powerLabel = label(panel, { Size = UDim2.new(0.94, 0, 0.2, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(150, 210, 255) })
local speedLabel = label(panel, { Size = UDim2.new(0.94, 0, 0.2, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 220, 110) })
local speedScale = withScale(speedLabel)

local upgradeBtn = button(gui, "", Color3.fromRGB(60, 190, 80), UDim2.new(0.3, 0, 0.86, 0), UDim2.new(0.2, 0, 0.09, 0))
local autoBtn = button(gui, "Авто-удар: ВЫКЛ", Color3.fromRGB(110, 110, 120), UDim2.new(0.52, 0, 0.86, 0), UDim2.new(0.18, 0, 0.09, 0))
local dropBtn = button(gui, "Бросить питомца", Color3.fromRGB(220, 60, 60), UDim2.new(0.41, 0, 0.75, 0), UDim2.new(0.18, 0, 0.08, 0))
dropBtn.Visible = false

-- красная виньетка по краям
local vignette = Instance.new("Frame")
vignette.Size = UDim2.new(1, 0, 1, 0)
vignette.BackgroundTransparency = 1
vignette.Visible = false
vignette.Parent = gui
local vignetteEdges = {}
for _, e in ipairs({ { UDim2.new(1, 0, 0.22, 0), UDim2.new(0, 0, 0, 0), 90 }, { UDim2.new(1, 0, 0.22, 0), UDim2.new(0, 0, 0.78, 0), 270 },
	{ UDim2.new(0.18, 0, 1, 0), UDim2.new(0, 0, 0, 0), 0 }, { UDim2.new(0.18, 0, 1, 0), UDim2.new(0.82, 0, 0, 0), 180 } }) do
	local f = Instance.new("Frame")
	f.Size = e[1]
	f.Position = e[2]
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
	local g = Instance.new("UIGradient")
	g.Rotation = e[3]
	g.Transparency = NumberSequence.new(0.35, 1)
	g.Parent = f
	f.Parent = vignette
	table.insert(vignetteEdges, f)
end

-- «БЕГИ!!»
local runBanner = Instance.new("Frame")
runBanner.AnchorPoint = Vector2.new(0.5, 0.5)
runBanner.Position = UDim2.new(0.5, 0, 0.11, 0)
runBanner.Size = UDim2.new(0.36, 0, 0.12, 0)
runBanner.BackgroundColor3 = Color3.fromRGB(220, 30, 30)
runBanner.Visible = false
Instance.new("UICorner", runBanner).CornerRadius = UDim.new(0.2, 0)
local runBgStroke = Instance.new("UIStroke")
runBgStroke.Thickness = 4
runBgStroke.Color = Color3.fromRGB(255, 230, 230)
runBgStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
runBgStroke.Parent = runBanner
runBanner.Parent = gui
label(runBanner, { Text = "БЕГИ!!", Size = UDim2.new(0.9, 0, 0.85, 0), Position = UDim2.new(0.05, 0, 0.075, 0) })
local runScale = withScale(runBanner)
local runInfo = label(gui, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.185, 0),
	Size = UDim2.new(0.5, 0, 0.045, 0), Visible = false })
local barBack = Instance.new("Frame")
barBack.AnchorPoint = Vector2.new(0.5, 0)
barBack.Position = UDim2.new(0.5, 0, 0.24, 0)
barBack.Size = UDim2.new(0.32, 0, 0.022, 0)
barBack.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
barBack.Visible = false
Instance.new("UICorner", barBack).CornerRadius = UDim.new(1, 0)
barBack.Parent = gui
local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(1, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)
barFill.Parent = barBack

-- уведомления
local note = label(gui, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.28, 0),
	Size = UDim2.new(0.6, 0, 0.05, 0), TextTransparency = 1 })
local noteStroke = note:FindFirstChildOfClass("UIStroke")
local noteScale = withScale(note)
local noteToken = 0
local function showNote(text, color)
	noteToken = noteToken + 1
	local token = noteToken
	note.Text = text
	note.TextColor3 = color or Color3.new(1, 1, 1)
	note.TextTransparency = 0
	noteStroke.Transparency = 0
	bounce(noteScale, 0.5)
	task.delay(3, function()
		if token == noteToken then
			TweenService:Create(note, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			TweenService:Create(noteStroke, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		end
	end)
end
R.Notify.OnClientEvent:Connect(showNote)

-- вспышка экрана и конфетти
local flashFrame = Instance.new("Frame")
flashFrame.Size = UDim2.new(1, 0, 1, 0)
flashFrame.BackgroundTransparency = 1
flashFrame.ZIndex = 50
flashFrame.Parent = gui
local function screenFlash(color, startT, duration)
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = startT or 0
	TweenService:Create(flashFrame, TweenInfo.new(duration or 0.5), { BackgroundTransparency = 1 }):Play()
end

local confettiPieces = {}
local CONFETTI_COLORS = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 220, 60), Color3.fromRGB(80, 220, 120), Color3.fromRGB(80, 170, 255), Color3.fromRGB(220, 110, 255) }
local function confetti(count, zindex)
	for _ = 1, count do
		local f = Instance.new("Frame")
		f.Size = UDim2.new(0, math.random(8, 16), 0, math.random(14, 24))
		f.BackgroundColor3 = CONFETTI_COLORS[math.random(1, #CONFETTI_COLORS)]
		f.BorderSizePixel = 0
		f.ZIndex = zindex or 40
		f.Position = UDim2.new(0.5, 0, 0.45, 0)
		f.Parent = gui
		table.insert(confettiPieces, { f = f, x = 0.5, y = 0.45, vx = (math.random() - 0.5) * 1.4, vy = -math.random() * 1.2 - 0.4, rot = math.random() * 360, vr = (math.random() - 0.5) * 720, life = 2.6 })
	end
end

---------------------------------------------------------------------
-- СТАТИСТИКА
---------------------------------------------------------------------
local stats = player:WaitForChild("leaderstats")
local money = stats:WaitForChild("Деньги")
local power = stats:WaitForChild("Сила")
local speed = stats:WaitForChild("Скорость")
local lastMoney = money.Value
local function refreshStats()
	moneyLabel.Text = "$ " .. fmt(money.Value)
	incomeLabel.Text = "+$" .. fmt(player:GetAttribute("Income") or 0) .. " в секунду"
	powerLabel.Text = "Сила кирки: " .. fmt(power.Value)
	speedLabel.Text = "Скорость: " .. fmt(speed.Value)
	local cost = upgradeCost(power.Value)
	upgradeBtn.Text = "Улучшить кирку  $" .. fmt(cost)
	upgradeBtn.BackgroundColor3 = money.Value >= cost and Color3.fromRGB(60, 190, 80) or Color3.fromRGB(110, 110, 120)
end
money.Changed:Connect(function()
	if money.Value > lastMoney then bounce(moneyScale, 1.15) end
	lastMoney = money.Value
	refreshStats()
end)
power.Changed:Connect(refreshStats)
speed.Changed:Connect(function() bounce(speedScale, 1.2) refreshStats() end)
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
-- АНИМАЦИЯ ЯИЦ
---------------------------------------------------------------------
local eggAnim = {}
for i = 1, 2 do
	task.spawn(function()
		local model = world:WaitForChild("Egg" .. i, 30)
		if not model then return end
		local shell = model:WaitForChild("Shell")
		eggAnim[i] = { model = model, shell = shell, mesh = shell:FindFirstChildOfClass("SpecialMesh"), base = model:GetPivot(), shake = 0, squash = 0, seed = i * 1.7 }
	end)
end

R.EggHit.OnClientEvent:Connect(function(index, damage, userId)
	local a = eggAnim[index]
	if not a then return end
	a.shake = 1
	a.squash = 1
	local pos = a.base.Position
	local mine = userId == player.UserId
	popup3D(pos + Vector3.new((math.random() - 0.5) * 4, 2 + math.random() * 2, (math.random() - 0.5) * 2) - Vector3.new(0, 0, 3),
		"-" .. fmt(damage), mine and Color3.fromRGB(255, 90, 90) or Color3.fromRGB(255, 180, 180), mine and 130 or 90, 3.5, 0.8)
	debrisBurst(pos - Vector3.new(0, 0, 2.5), a.shell.Color, 4, 18, 0.5)
	if mine then playSound(SND_HIT, 0.4, 0.9 + math.random() * 0.3) end
end)

R.EggBreak.OnClientEvent:Connect(function(index)
	local a = eggAnim[index]
	if not a then return end
	local pos = a.base.Position
	-- белое облако «пуф» (как в видео)
	for k = 1, 10 do
		local offset = Vector3.new((math.random() - 0.5) * 6, (math.random() - 0.3) * 5, (math.random() - 0.5) * 6)
		local puff = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Position = pos + offset * 0.3, Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon })
		local s = 7 + math.random() * 5
		TweenService:Create(puff, TweenInfo.new(0.6 + k * 0.03, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(s, s, s), Position = pos + offset, Transparency = 1 }):Play()
		Debris:AddItem(puff, 1)
	end
	-- скорлупа
	debrisBurst(pos, a.shell.Color, 14, 40, 1.6)
	-- вспышка столба света
	local column = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(80, 1, 1),
		CFrame = CFrame.new(pos + Vector3.new(0, 38, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon })
	TweenService:Create(column, TweenInfo.new(0.7), { Size = Vector3.new(80, 10, 10), Transparency = 1 }):Play()
	Debris:AddItem(column, 0.8)
	playSound(SND_PING, 0.6, 0.8)
end)

---------------------------------------------------------------------
-- СТРАЖ (модель строится здесь и анимируется по позиции с сервера)
---------------------------------------------------------------------
local guard = { parts = {}, legs = {}, wings = {}, headParts = {}, bodyParts = {}, phase = 0, roar = -10, wasChasing = false }
do
	local dark = Color3.fromRGB(60, 35, 90)
	local function gp(size, color, material)
		return fxPart({ Size = size, Color = color, Material = material or Enum.Material.SmoothPlastic, CFrame = CFrame.new(0, -500, 0) })
	end
	-- тело (смещения относительно центра тела)
	table.insert(guard.bodyParts, { p = gp(Vector3.new(9, 6, 11), dark), off = CFrame.new(0, 0, 0) })
	table.insert(guard.bodyParts, { p = gp(Vector3.new(7, 1, 9), Color3.fromRGB(130, 60, 200), Enum.Material.Neon), off = CFrame.new(0, 3.2, 0) })
	table.insert(guard.bodyParts, { p = gp(Vector3.new(2, 2, 5), dark), off = CFrame.new(0, 1, 7) * CFrame.Angles(math.rad(25), 0, 0) })
	-- голова (смещения относительно центра головы)
	table.insert(guard.headParts, { p = gp(Vector3.new(7, 6, 6), dark), off = CFrame.new(0, 0, 0) })
	local eyeL = gp(Vector3.new(1.4, 1, 0.3), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	local eyeR = gp(Vector3.new(1.4, 1, 0.3), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	table.insert(guard.headParts, { p = eyeL, off = CFrame.new(-1.6, 1, -3.1) })
	table.insert(guard.headParts, { p = eyeR, off = CFrame.new(1.6, 1, -3.1) })
	table.insert(guard.headParts, { p = gp(Vector3.new(5, 1, 1), Color3.new(1, 1, 1)), off = CFrame.new(0, -1.7, -3.1) })
	table.insert(guard.headParts, { p = gp(Vector3.new(1, 3.5, 1), Color3.fromRGB(230, 220, 200)), off = CFrame.new(-2.6, 4, 0) * CFrame.Angles(0, 0, math.rad(20)) })
	table.insert(guard.headParts, { p = gp(Vector3.new(1, 3.5, 1), Color3.fromRGB(230, 220, 200)), off = CFrame.new(2.6, 4, 0) * CFrame.Angles(0, 0, math.rad(-20)) })
	guard.eyes = { eyeL, eyeR }
	local eyeLight = Instance.new("PointLight")
	eyeLight.Color = Color3.fromRGB(255, 40, 40)
	eyeLight.Range = 14
	eyeLight.Brightness = 0
	eyeLight.Parent = eyeL
	guard.eyeLight = eyeLight
	-- ноги: front-left и back-right шагают вместе
	for _, lx in ipairs({ -3, 3 }) do
		for _, lz in ipairs({ -3, 5 }) do
			local sign = ((lx < 0) == (lz < 0)) and 1 or -1
			table.insert(guard.legs, { p = gp(Vector3.new(2.4, 4, 2.4), dark), hip = CFrame.new(lx, 4, lz), sign = sign })
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		table.insert(guard.wings, { p = gp(Vector3.new(0.6, 6, 8), Color3.fromRGB(130, 60, 200), Enum.Material.Neon), side = side })
	end
	-- надпись над головой
	local tagAnchor = guard.headParts[1].p
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.new(0, 160, 0, 60)
	tag.StudsOffset = Vector3.new(0, 7, 0)
	tag.MaxDistance = 200
	tag.Parent = tagAnchor
	guard.tag = label(tag, { Size = UDim2.new(1, 0, 1, 0), Text = "Zzz", TextColor3 = Color3.fromRGB(200, 200, 255) })
end
local guardRoot = world:WaitForChild("GuardianRoot", 30)
guard.cf = guardRoot and guardRoot.CFrame or CFrame.new()

local function updateGuard(dt, t)
	if not guardRoot or not guardRoot.Parent then return end
	local chasing = guardRoot:GetAttribute("Chasing") == true
	local moving = guardRoot:GetAttribute("Moving") == true
	if chasing and not guard.wasChasing then
		guard.roar = t
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - guardRoot.Position).Magnitude < 90 then playSound(SND_OOF, 0.5, 0.45) end
	end
	guard.wasChasing = chasing
	guard.cf = guard.cf:Lerp(guardRoot.CFrame, math.min(1, dt * 12))

	local stepSpeed = moving and (chasing and 13 or 6) or 0
	guard.phase = guard.phase + dt * stepSpeed
	local swing = moving and math.sin(guard.phase) * 0.6 or 0
	local bob = moving and math.abs(math.sin(guard.phase)) * 0.7 or math.sin(t * 2) * 0.15
	local roarK = math.clamp(1 - (t - guard.roar) / 1.0, 0, 1)
	local headTilt = -0.5 * math.sin(roarK * math.pi)
	if chasing then headTilt = headTilt + math.sin(guard.phase * 2) * 0.06 end

	local base = guard.cf
	local bodyCF = base * CFrame.new(0, 7 + bob, 1)
	for _, bp in ipairs(guard.bodyParts) do bp.p.CFrame = bodyCF * bp.off end
	local headCF = base * CFrame.new(0, 10 + bob * 1.2, -6) * CFrame.Angles(headTilt, 0, 0)
	for _, hp in ipairs(guard.headParts) do hp.p.CFrame = headCF * hp.off end
	for _, leg in ipairs(guard.legs) do
		leg.p.CFrame = base * leg.hip * CFrame.new(0, bob * 0.3, 0) * CFrame.Angles(swing * leg.sign, 0, 0) * CFrame.new(0, -2, 0)
	end
	local flap = math.sin(t * (chasing and 12 or 2.5)) * (chasing and 0.55 or 0.15)
	for _, w in ipairs(guard.wings) do
		w.p.CFrame = base * CFrame.new(w.side * 4.4, 9 + bob, 2) * CFrame.Angles(0, 0, -w.side * (0.7 + flap)) * CFrame.new(0, 3, 0)
	end
	guard.eyeLight.Brightness = chasing and (2 + math.sin(t * 10)) or 0
	guard.tag.Text = chasing and "!!!" or "Zzz"
	guard.tag.TextColor3 = chasing and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(200, 200, 255)

	-- тряска камеры, когда Страж рядом или рычит
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root then
		local d = (root.Position - base.Position).Magnitude
		local amount = 0
		if chasing and d < 40 then amount = (1 - d / 40) * 0.7 end
		if roarK > 0 and d < 90 then amount = math.max(amount, roarK * 0.8) end
		if amount > 0 then
			hum.CameraOffset = Vector3.new((math.random() - 0.5) * amount, (math.random() - 0.5) * amount, 0)
		elseif hum.CameraOffset.Magnitude > 0 then
			hum.CameraOffset = Vector3.new()
		end
	end
end

---------------------------------------------------------------------
-- ПИТОМЦЫ НА БАЗАХ И НАД ГОЛОВОЙ
---------------------------------------------------------------------
local displays = workspace:WaitForChild("PetDisplays")
local carried = workspace:WaitForChild("CarriedPets")
local displayAnim = {}
local function trackDisplay(model)
	if model:IsA("Model") then
		task.wait()
		displayAnim[model] = { base = model:GetPivot(), seed = (model:GetAttribute("Seed") or 1) * 0.9 }
	end
end
for _, m in ipairs(displays:GetChildren()) do task.spawn(trackDisplay, m) end
displays.ChildAdded:Connect(trackDisplay)
displays.ChildRemoved:Connect(function(m) displayAnim[m] = nil end)

-- «+$» над своими питомцами каждую секунду
task.spawn(function()
	while true do
		task.wait(1)
		for model, a in pairs(displayAnim) do
			if model.Parent and model:GetAttribute("Owner") == player.UserId then
				popup3D(a.base.Position + Vector3.new(0, 3, 0), "+$" .. fmt(model:GetAttribute("Income") or 0), Color3.fromRGB(120, 255, 120), 90, 3, 0.9)
			end
		end
	end
end)

---------------------------------------------------------------------
-- БЕГОВЫЕ ДОРОЖКИ: движущиеся полосы и «+1 Скорость»
---------------------------------------------------------------------
local stripes = {}
task.spawn(function()
	local folder = world:WaitForChild("TreadStripes", 30)
	if not folder then return end
	task.wait(1)
	for _, s in ipairs(folder:GetChildren()) do
		local bz = s:GetAttribute("BeltZ") or s.Position.Z
		table.insert(stripes, { p = s, x = s:GetAttribute("BeltX") or s.Position.X, bz = bz, off = s.Position.Z - bz, y = s.Position.Y })
	end
end)

R.Gain.OnClientEvent:Connect(function(amount)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		popup3D(root.Position + Vector3.new((math.random() - 0.5) * 2, 3, 0), "+" .. amount .. " Скорость", Color3.fromRGB(255, 225, 80), 120, 4, 1)
	end
end)

---------------------------------------------------------------------
-- ПЕРЕНОС ПИТОМЦА: «БЕГИ!!»
---------------------------------------------------------------------
local carryDeadline, carryTotal, carryName = nil, 45, ""
local function setFov(fov)
	TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = fov }):Play()
end
R.Carry.OnClientEvent:Connect(function(action, a, b)
	if action == "start" then
		carryDeadline = os.clock() + a
		carryTotal = a
		carryName = tostring(b)
		runBanner.Visible = true
		runInfo.Visible = true
		barBack.Visible = true
		dropBtn.Visible = true
		vignette.Visible = true
		bounce(runScale, 2.2)
		screenFlash(Color3.fromRGB(255, 40, 40), 0.4, 0.5)
		setFov(82)
	else
		carryDeadline = nil
		runBanner.Visible = false
		runInfo.Visible = false
		barBack.Visible = false
		dropBtn.Visible = false
		vignette.Visible = false
		setFov(70)
		if a == "delivered" then
			screenFlash(Color3.fromRGB(120, 255, 140), 0.35, 0.6)
			confetti(50)
			playSound(SND_PING, 0.7, 1.2)
		elseif a == "caught" then
			screenFlash(Color3.fromRGB(255, 0, 0), 0.2, 0.8)
			playSound(SND_OOF, 0.7, 1)
		end
	end
end)

---------------------------------------------------------------------
-- РАСКРЫТИЕ ПИТОМЦА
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
overlay.BackgroundTransparency = 0.12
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
	ray.BackgroundTransparency = 0.5
	ray.ZIndex = 11
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = ray
	ray.Parent = overlay
	table.insert(rays, ray)
end

local viewport = Instance.new("ViewportFrame")
viewport.AnchorPoint = Vector2.new(0.5, 0.5)
viewport.Position = UDim2.new(0.5, 0, 0.5, 0)
viewport.Size = UDim2.new(0.44, 0, 0.44, 0)
viewport.BackgroundTransparency = 1
viewport.Ambient = Color3.fromRGB(200, 200, 200)
viewport.LightColor = Color3.new(1, 1, 1)
viewport.LightDirection = Vector3.new(-1, -1, 1)
viewport.ZIndex = 12
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1
aspect.Parent = viewport
local vpScale = withScale(viewport)
viewport.Parent = overlay
local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 40
vpCam.Parent = viewport
viewport.CurrentCamera = vpCam

local chanceTitle = label(overlay, { Text = "ШАНС", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.06, 0),
	Size = UDim2.new(0.3, 0, 0.045, 0), TextColor3 = Color3.fromRGB(255, 220, 120), ZIndex = 13 })
local chanceText = label(overlay, { Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.16, 0),
	Size = UDim2.new(0.6, 0, 0.12, 0), ZIndex = 13 })
local chanceScale = withScale(chanceText)
local bestText = label(overlay, { Text = "НОВЫЙ РЕКОРД!", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.25, 0),
	Size = UDim2.new(0.3, 0, 0.05, 0), TextColor3 = Color3.fromRGB(255, 230, 60), Visible = false, ZIndex = 13 })
local bestScale = withScale(bestText)
local nameText = label(overlay, { Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.78, 0),
	Size = UDim2.new(0.7, 0, 0.1, 0), ZIndex = 13 })
local nameScale = withScale(nameText)
local rarityText = label(overlay, { Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.855, 0),
	Size = UDim2.new(0.4, 0, 0.05, 0), ZIndex = 13 })
local rarityScale = withScale(rarityText)
local incomeText = label(overlay, { Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.91, 0),
	Size = UDim2.new(0.3, 0, 0.045, 0), TextColor3 = Color3.fromRGB(120, 255, 120), ZIndex = 13 })
local revealFlash = Instance.new("Frame")
revealFlash.Size = UDim2.new(1, 0, 1, 0)
revealFlash.BackgroundColor3 = Color3.new(1, 1, 1)
revealFlash.BackgroundTransparency = 1
revealFlash.ZIndex = 20
revealFlash.Parent = overlay

local revealing = false
local revealModel, revealEgg = nil, nil
local revealSpin, eggShake = 0, 0

R.Reveal.OnClientEvent:Connect(function(def, chance, rarityName, rarityColor, newBest, incomeStr, eggColor)
	revealing = true
	if revealModel then revealModel:Destroy() revealModel = nil end
	vpCam.CFrame = CFrame.lookAt(Vector3.new(0, 2.2, -9.5), Vector3.new(0, 0.6, 0))
	viewport.ImageColor3 = Color3.new(1, 1, 1)
	for _, ray in ipairs(rays) do ray.BackgroundColor3 = Color3.fromRGB(150, 120, 255) end
	chanceText.Text = ""
	chanceTitle.Visible = false
	nameText.Text = ""
	rarityText.Text = ""
	incomeText.Text = ""
	bestText.Visible = false
	overlay.Visible = true

	-- 1) яйцо трясётся всё сильнее
	revealEgg = Instance.new("Part")
	revealEgg.Size = Vector3.new(4, 5.4, 4)
	revealEgg.Color = eggColor or Color3.fromRGB(130, 210, 100)
	revealEgg.Anchored = true
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = revealEgg
	revealEgg.CFrame = CFrame.new(0, 0.6, 0)
	revealEgg.Parent = viewport
	bounce(vpScale, 0.3)
	local start = os.clock()
	local lastTick = 0
	while os.clock() - start < 1.0 do
		eggShake = (os.clock() - start)
		if os.clock() - lastTick > 0.18 - eggShake * 0.1 then
			lastTick = os.clock()
			playSound(SND_TICK, 0.3, 0.8 + eggShake)
		end
		task.wait()
	end
	-- 2) вспышка, вместо яйца — силуэт питомца
	revealFlash.BackgroundTransparency = 0
	TweenService:Create(revealFlash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	revealEgg:Destroy()
	revealEgg = nil
	revealModel = buildPet(def, 1)
	revealModel.Parent = viewport
	revealSpin = math.pi * 0.8
	viewport.ImageColor3 = Color3.new(0, 0, 0)
	bounce(vpScale, 1.4)
	chanceTitle.Visible = true

	-- имя: буквы под знаками «?» (кириллица через utf8)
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
	bounce(nameScale, 0.4)
	task.wait(0.25)

	-- 3) растущий шанс с «щелчками»
	local countTime = 2.0
	start = os.clock()
	local lastShown = ""
	while os.clock() - start < countTime do
		local f = (os.clock() - start) / countTime
		f = f * f
		local txt = "1 к " .. spaced(math.max(1, math.exp(math.log(chance) * f)))
		if txt ~= lastShown then
			chanceText.Text = txt
			if os.clock() - lastTick > 0.07 then
				lastTick = os.clock()
				chanceScale.Scale = 1.15
				TweenService:Create(chanceScale, TweenInfo.new(0.12), { Scale = 1 }):Play()
				playSound(SND_TICK, 0.25, 1 + f)
			end
			lastShown = txt
		end
		task.wait()
	end
	chanceText.Text = "1 к " .. spaced(chance)

	-- 4) буквы открываются по одной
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
		nameScale.Scale = 1.08
		TweenService:Create(nameScale, TweenInfo.new(step), { Scale = 1 }):Play()
		task.wait(step)
	end

	-- 5) ВСПЫШКА: цвет, редкость, конфетти
	revealFlash.BackgroundTransparency = 0
	TweenService:Create(revealFlash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	viewport.ImageColor3 = Color3.new(1, 1, 1)
	bounce(vpScale, 1.35)
	for _, ray in ipairs(rays) do ray.BackgroundColor3 = rarityColor end
	chanceText.TextColor3 = rarityColor
	nameText.TextColor3 = rarityColor
	rarityText.Text = rarityName
	rarityText.TextColor3 = rarityColor
	bounce(rarityScale, 2)
	incomeText.Text = "+$" .. incomeStr .. " в секунду"
	bestText.Visible = newBest
	if newBest then bounce(bestScale, 2.5) end
	confetti(60, 30)
	playSound(SND_PING, 0.8, 1)

	task.wait(1.15)
	overlay.Visible = false
	revealing = false
	if revealModel then revealModel:Destroy() revealModel = nil end
end)

---------------------------------------------------------------------
-- ГЛАВНЫЙ ЦИКЛ АНИМАЦИЙ
---------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local camPos = camera.CFrame.Position

	-- яйца: покачивание, тряска, сплющивание
	for _, a in pairs(eggAnim) do
		a.shake = math.max(0, a.shake - dt * 4)
		a.squash = math.max(0, a.squash - dt * 6)
		local wob = math.sin(t * 2 + a.seed) * 0.05
		local bob = math.sin(t * 1.6 + a.seed) * 0.25
		local sx = (math.random() - 0.5) * a.shake * 0.8
		local sz = (math.random() - 0.5) * a.shake * 0.8
		a.model:PivotTo(a.base * CFrame.new(sx, bob, sz) * CFrame.Angles(wob + sx * 0.1, 0, math.sin(t * 1.3 + a.seed) * 0.05 + sz * 0.1))
		if a.mesh then
			local k = math.sin(a.squash * math.pi) * 0.18
			a.mesh.Scale = Vector3.new(1 + k, 1 - k, 1 + k)
		end
	end

	updateGuard(dt, t)

	-- питомцы на базах: прыжки и покачивание (только рядом с камерой)
	for model, a in pairs(displayAnim) do
		if model.Parent and (a.base.Position - camPos).Magnitude < 140 then
			local hop = math.abs(math.sin(t * 3 + a.seed)) * 0.6
			local sway = math.sin(t * 1.5 + a.seed) * 0.25
			model:PivotTo(a.base * CFrame.new(0, hop, 0) * CFrame.Angles(0, sway, 0))
		end
	end

	-- питомцы над головой несущих игроков
	for _, model in ipairs(carried:GetChildren()) do
		local carrier = Players:GetPlayerByUserId(model:GetAttribute("Carrier") or 0)
		local char = carrier and carrier.Character
		local head = char and char:FindFirstChild("Head")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if head and root and model:IsA("Model") then
			local hop = math.abs(math.sin(t * 7)) * 0.6
			local rot = root.CFrame - root.Position
			model:PivotTo(CFrame.new(head.Position + Vector3.new(0, 3.1 + hop, 0)) * rot * CFrame.Angles(0, 0, math.sin(t * 7) * 0.12))
		end
	end

	-- полосы беговых дорожек
	for _, s in ipairs(stripes) do
		local off = ((s.off + 12 - t * 16) % 24) - 12
		s.p.CFrame = CFrame.new(s.x, s.y, s.bz + off)
	end

	-- «БЕГИ!!»
	if carryDeadline then
		local left = math.max(0, carryDeadline - os.clock())
		local urgent = left < 10
		local pulse = 1 + math.abs(math.sin(t * (urgent and 14 or 8))) * 0.08
		runBanner.Size = UDim2.new(0.36 * pulse, 0, 0.12 * pulse, 0)
		runBanner.Rotation = math.sin(t * 22) * 2.5
		runInfo.Text = "Неси «" .. carryName .. "» на свою базу!  " .. math.ceil(left) .. " с"
		runInfo.TextColor3 = urgent and Color3.fromRGB(255, 100, 100) or Color3.new(1, 1, 1)
		barFill.Size = UDim2.new(left / carryTotal, 0, 1, 0)
		barFill.BackgroundColor3 = urgent and Color3.fromRGB(255, 70, 60) or Color3.fromRGB(255, 220, 60)
		local v = 0.45 + math.abs(math.sin(t * (urgent and 8 or 4))) * 0.4
		for _, f in ipairs(vignetteEdges) do f.BackgroundTransparency = 1 - v end
	end

	-- лучи раскрытия и покачивание объектов во вьюпорте
	if revealing then
		for i, ray in ipairs(rays) do
			ray.Rotation = ray.Rotation + dt * 25
			ray.BackgroundTransparency = 0.45 + math.sin(t * 3 + i) * 0.15
		end
		if revealEgg then
			local k = eggShake * eggShake
			revealEgg.CFrame = CFrame.new((math.random() - 0.5) * k * 0.8, 0.6 + math.abs(math.sin(t * 20)) * k * 0.3, 0)
				* CFrame.Angles(0, 0, math.sin(t * 30) * k * 0.35)
		end
		if revealModel then
			revealSpin = revealSpin + dt * 1.2
			revealModel:PivotTo(CFrame.new(0, math.sin(t * 3) * 0.15, 0) * CFrame.Angles(0, revealSpin, 0))
		end
		bestText.Rotation = math.sin(t * 6) * 6
	end

	-- конфетти
	for i = #confettiPieces, 1, -1 do
		local c = confettiPieces[i]
		c.life = c.life - dt
		c.vy = c.vy + dt * 1.6
		c.x = c.x + c.vx * dt
		c.y = c.y + c.vy * dt
		c.rot = c.rot + c.vr * dt
		c.f.Position = UDim2.new(c.x, 0, c.y, 0)
		c.f.Rotation = c.rot
		if c.life <= 0 or c.y > 1.2 then
			c.f:Destroy()
			table.remove(confettiPieces, i)
		end
	end
end)
