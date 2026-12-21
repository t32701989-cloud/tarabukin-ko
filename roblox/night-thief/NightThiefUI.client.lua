--[[
	«НОЧНОЙ ВОР» — клиент (интерфейс, меню, анимации и эффекты)
	Куда положить: StarterPlayer → StarterPlayerScripts → LocalScript.
	Сервер: NightThief.server.lua → ServerScriptService → Script.

	Что здесь:
	  • часы дня и ночи сверху: солнце или месяц, сколько осталось, полоска
	  • плашки: деньги и доход в секунду, украдено, существа на грядках
	  • кнопки: Магазин (семена и ловушки), Индекс (15 существ), Домой, выбор семян и ловушек
	  • подсказки E у грядок: открыть, посадить, продать; ночью у чужих — «Украсть» (зажать)
	  • «БЕГИ!!» с жёлтой дорожкой домой, тревога «ТЕБЯ ГРАБЯТ!»
	  • анимации: существа подпрыгивают, ростки качаются, радужные переливаются,
	    мельница крутится, ночью летают светлячки; «БОНК!», «ВЖУХ!», «ЩЁЛК!», «ГАВ!»
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local FONT = Enum.Font.GothamBlack   -- жирный шрифт с кириллицей
local camera = workspace.CurrentCamera
local remotes = ReplicatedStorage:WaitForChild("NightRemotes")
local R = {}
for _, name in ipairs({ "Notify", "Phase", "Alert", "Bonk", "TrapFx", "Stolen", "CarryEnd", "Grown", "Sold", "Planted", "OpenShop",
	"BuySeed", "SelectSeed", "BuyTrap", "SelectTrap", "BuyBed", "Plant", "Sell", "StealStart", "StealDone", "Home", "PickTrap" }) do
	R[name] = remotes:WaitForChild(name)
end
local world = workspace:WaitForChild("NightWorld")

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

-- всплывающий текст в мире (урон, +$, +сила): выскакивает с пружинкой, наклоном и дугой
local function popup3D(pos, text, color, size, rise, duration)
	local anchor = fxPart({ Size = Vector3.new(0.2, 0.2, 0.2), Position = pos, Transparency = 1 })
	size = (size or 120) * 1.15
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, size, 0, size * 0.42)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 1, 0)
	holder.Rotation = (math.random() - 0.5) * 24
	holder.Parent = gui
	local function layer(offsetY, textColor, strokeColor, strokeT)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 1, 0)
		l.Position = UDim2.new(0, 0, offsetY, 0)
		l.BackgroundTransparency = 1
		l.Text = text
		l.TextColor3 = textColor
		l.TextScaled = true
		l.Font = FONT
		local st = Instance.new("UIStroke")
		st.Thickness = strokeT
		st.Color = strokeColor
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Parent = l
		l.Parent = holder
		return l, st
	end
	-- тень снизу и основной слой с градиентом (сверху светлее)
	local shadow, shadowStroke = layer(0.08, Color3.fromRGB(20, 15, 30), Color3.fromRGB(20, 15, 30), 4)
	local main, mainStroke = layer(0, Color3.new(1, 1, 1), Color3.fromRGB(25, 18, 35), 4)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(Color3.new(1, 1, 1), 0.65)),
		ColorSequenceKeypoint.new(0.5, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(0, 0, 0), 0.25)),
	})
	grad.Rotation = 90
	grad.Parent = main
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = holder
	duration = duration or 0.9
	local side = (math.random() - 0.5) * 2.5
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0), { Scale = 1.25 }):Play()
	task.delay(0.22, function()
		TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
		TweenService:Create(holder, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Rotation = holder.Rotation * 0.2 }):Play()
	end)
	TweenService:Create(gui, TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(side, rise or 3, 0) }):Play()
	task.delay(duration * 0.6, function()
		local fade = TweenInfo.new(duration * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, obj in ipairs({ main, shadow }) do TweenService:Create(obj, fade, { TextTransparency = 1 }):Play() end
		for _, obj in ipairs({ mainStroke, shadowStroke }) do TweenService:Create(obj, fade, { Transparency = 1 }):Play() end
		TweenService:Create(scale, fade, { Scale = 0.6 }):Play()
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
gui.Name = "NightHUD"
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
	b.MouseEnter:Connect(function() TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1.07 }):Play() end)
	b.MouseLeave:Connect(function() TweenService:Create(sc, TweenInfo.new(0.12), { Scale = 1 }):Play() end)
	b.Parent = parent
	return b
end

-- СТИЛЬ HUD (v14): «объёмные» плашки и кнопки — тёмный край снизу, лицевая сторона с градиентом,
-- светлый кант внутри, глянец сверху и пробегающий блик
local DARK = Color3.fromRGB(20, 16, 34)
local HUD = {}
local function corner(obj, r) Instance.new("UICorner", obj).CornerRadius = r or UDim.new(1, 0) end
local function outline(obj, th, col)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Thickness = th or 3
	s.Color = col or DARK
	s.Parent = obj
	return s
end
local function vgrad(obj, top, bottom)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top or Color3.new(1, 1, 1), bottom or Color3.fromRGB(185, 185, 200))
	g.Rotation = 90
	g.Parent = obj
	return g
end
-- тонкая обводка у мелкого текста
function HUD.thin(l, th)
	local s = l:FindFirstChildOfClass("UIStroke")
	if s then s.Thickness = th or 2 end
	return l
end
-- блик: белая полоса пробегает по элементу; UIGradient повторяет скругление углов
function HUD.sweeper(parent, radius)
	local f = Instance.new("Frame")
	f.Name = "Sweep"
	f.Size = UDim2.new(1, 0, 1, 0)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.ZIndex = 6
	corner(f, radius)
	local g = Instance.new("UIGradient")
	g.Rotation = 20
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.47, 0.55),
		NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(0.53, 0.55), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
	})
	g.Offset = Vector2.new(-1.2, 0)
	g.Parent = f
	f.Parent = parent
	return function(time)
		g.Offset = Vector2.new(-1.2, 0)
		TweenService:Create(g, TweenInfo.new(time or 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Offset = Vector2.new(1.2, 0) }):Play()
	end, g
end
-- основа: край (тень) снизу и лицевая сторона; при нажатии лицевая сторона «утапливается»
function HUD.chunky(root, color, radius, depth, rimColor)
	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.Size = UDim2.new(1, 0, 1, 0)
	edge.Position = UDim2.new(0, 0, depth or 0.1, 0)
	edge.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.5)
	edge.ZIndex = 2
	corner(edge, radius)
	outline(edge, 3)
	edge.Parent = root
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, 0)
	face.BackgroundColor3 = color
	face.ZIndex = 3
	corner(face, radius)
	outline(face, 3)
	vgrad(face, Color3.new(1, 1, 1), Color3.fromRGB(195, 195, 210))
	face.Parent = root
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.Position = UDim2.new(0, 3, 0, 3)
	rim.Size = UDim2.new(1, -6, 1, -6)
	rim.ZIndex = 2
	corner(rim, radius)
	local rs = outline(rim, 2, rimColor or Color3.new(1, 1, 1))
	rs.Transparency = rimColor and 0.15 or 0.45
	rim.Parent = face
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.Size = UDim2.new(1, -14, 0.38, 0)
	gloss.Position = UDim2.new(0, 7, 0.07, 0)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.55
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 2
	corner(gloss, UDim.new(1, 0))
	local gg = Instance.new("UIGradient")
	gg.Rotation = 90
	gg.Transparency = NumberSequence.new(0.35, 1)
	gg.Parent = gloss
	gloss.Parent = face
	return face, edge, rs
end
-- нажатие: лицевая сторона опускается на край и пружинит назад, при наведении кнопка подрастает
function HUD.press(btn, face, depth, hoverScale)
	local sc = withScale(btn)
	btn.MouseEnter:Connect(function() TweenService:Create(sc, TweenInfo.new(0.14, Enum.EasingStyle.Back), { Scale = hoverScale or 1.06 }):Play() end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.14), { Scale = 1 }):Play()
		face.Position = UDim2.new(0, 0, 0, 0)
	end)
	btn.MouseButton1Down:Connect(function() face.Position = UDim2.new(0, 0, depth or 0.1, 0) end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(face, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, 0) }):Play()
		bounce(sc, 0.94)
	end)
	return sc
end
-- круглый значок: белое кольцо, цветная середина с бликом, эмодзи с тенью
local function iconBubble(parent, icon, color, size, pos)
	local c = Instance.new("Frame")
	c.SizeConstraint = Enum.SizeConstraint.RelativeYY
	c.Size = size
	c.Position = pos
	c.BackgroundColor3 = Color3.new(1, 1, 1)
	c.ZIndex = 3
	corner(c)
	outline(c, 3)
	local inner = Instance.new("Frame")
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.new(0.5, 0, 0.5, 0)
	inner.Size = UDim2.new(0.8, 0, 0.8, 0)
	inner.BackgroundColor3 = color
	corner(inner)
	vgrad(inner, Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 165))
	inner.Parent = c
	local hl = Instance.new("Frame")
	hl.Size = UDim2.new(0.5, 0, 0.26, 0)
	hl.Position = UDim2.new(0.25, 0, 0.08, 0)
	hl.BackgroundColor3 = Color3.new(1, 1, 1)
	hl.BackgroundTransparency = 0.55
	corner(hl)
	hl.Parent = inner
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(0.72, 0, 0.72, 0)
	t.Position = UDim2.new(0.14, 0, 0.12, 0)
	t.Text = icon
	t.Font = FONT
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.ZIndex = 4
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = DARK
	st.Parent = t
	t.Parent = c
	c.Parent = parent
	return c, t
end
-- плашка статистики: тёмное стекло с цветным кантом, значок слева, сверху подпись, ниже крупное значение
function HUD.pill(y, icon, accent, caption, width)
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.Position = UDim2.new(0.036, 0, y, 0)
	root.Size = UDim2.new(width or 0.165, 0, 0.06, 0)
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(150, 38)
	cons.Parent = root
	local face, _, rimStroke = HUD.chunky(root, Color3.fromRGB(52, 46, 90), UDim.new(1, 0), 0.13, accent)
	-- цветное свечение за значком
	local glow = Instance.new("Frame")
	glow.Size = UDim2.new(1, 0, 1, 0)
	glow.BackgroundColor3 = accent
	glow.BackgroundTransparency = 0.25
	corner(glow)
	local gg = Instance.new("UIGradient")
	gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.45, 0.85), NumberSequenceKeypoint.new(1, 1) })
	gg.Parent = glow
	glow.Parent = face
	-- заполнение (у питомцев показывает, сколько мест занято)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = accent
	fill.BackgroundTransparency = 0.55
	fill.Visible = false
	corner(fill)
	fill.Parent = face
	local cap = HUD.thin(label(face, { Text = caption, Size = UDim2.new(0.62, 0, 0.28, 0), Position = UDim2.new(0.25, 0, 0.07, 0),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.45), ZIndex = 3 }))
	local value = label(face, { Text = "", Size = UDim2.new(0.7, 0, 0.55, 0), Position = UDim2.new(0.25, 0, 0.35, 0),
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	local bubble, ic = iconBubble(root, icon, accent, UDim2.new(1.36, 0, 1.36, 0), UDim2.new(0, -20, -0.14, 0))
	bubble.ZIndex = 4
	local sweep = HUD.sweeper(face, UDim.new(1, 0))
	root.Parent = gui
	return { root = root, face = face, value = value, cap = cap, fill = fill, rim = rimStroke, icon = ic, bubble = bubble, sweep = sweep, scale = withScale(root), accent = accent }
end
-- «+N» вылетает из плашки и тает
function HUD.gain(p, text, color)
	local l = label(gui, { Text = text, AnchorPoint = Vector2.new(0, 0.5), TextColor3 = color or p.accent, ZIndex = 8,
		Size = UDim2.new(0.08, 0, 0.034, 0), TextXAlignment = Enum.TextXAlignment.Left })
	local r = p.root
	local x = r.AbsolutePosition.X + r.AbsoluteSize.X + 8
	local y = r.AbsolutePosition.Y + r.AbsoluteSize.Y * 0.5
	l.Position = UDim2.new(0, x, 0, y)
	local s = withScale(l)
	bounce(s, 0.4)
	TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0, x + 14, 0, y - 34), TextTransparency = 1 }):Play()
	TweenService:Create(l:FindFirstChildOfClass("UIStroke"), TweenInfo.new(0.9), { Transparency = 1 }):Play()
	Debris:AddItem(l, 1)
	p.sweep(0.5)
	TweenService:Create(p.rim, TweenInfo.new(0.08), { Transparency = 0 }):Play()
	task.delay(0.12, function() TweenService:Create(p.rim, TweenInfo.new(0.5), { Transparency = 0.15 }):Play() end)
end
-- статистика внизу слева: питомцы, сила броска, урон оружия, деньги и доход
HUD.pets = HUD.pill(0.6, "🐾", Color3.fromRGB(255, 110, 190), "ПИТОМЦЫ")
HUD.speed = HUD.pill(0.675, "💪", Color3.fromRGB(255, 165, 30), "СИЛА БРОСКА")
HUD.power = HUD.pill(0.75, "⚔", Color3.fromRGB(70, 160, 255), "УРОН")
HUD.money = HUD.pill(0.825, "$", Color3.fromRGB(80, 210, 70), "ДЕНЬГИ")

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
-- КАТАЛОГ И СТАТИСТИКА
---------------------------------------------------------------------
local catalog = HttpService:JSONDecode(remotes:WaitForChild("Catalog").Value)
do
	local function c3(v) return Color3.fromRGB(v[1], v[2], v[3]) end
	for _, c in ipairs(catalog.creatures) do c.color = c3(c.color) end
	for _, s in ipairs(catalog.seeds) do s.color = c3(s.color) end
	for _, r in ipairs(catalog.rarities) do r.color = c3(r.color) end
	for _, m in pairs(catalog.mutations) do m.color = c3(m.color) end
end
local stats = player:WaitForChild("leaderstats")
local money = stats:WaitForChild("Деньги")
local stolenStat = stats:WaitForChild("Украдено")
local function csvNums(attr)
	local out = {}
	for v in string.gmatch(player:GetAttribute(attr) or "", "[^,]+") do table.insert(out, tonumber(v) or 0) end
	return out
end
local function csvSet(attr)
	local set = {}
	for v in string.gmatch(player:GetAttribute(attr) or "", "[^,]+") do set[v] = true end
	return set
end
local function mmss(s)
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
local function isNight() return workspace:GetAttribute("Phase") == "night" end
local function phaseLeft() return math.max(0, (workspace:GetAttribute("PhaseEnds") or 0) - workspace:GetServerTimeNow()) end
local NIGHT_BLUE = Color3.fromRGB(70, 85, 200)
local DAY_GOLD = Color3.fromRGB(255, 180, 40)

-- плашки внизу слева: существа, украдено, деньги (+ доход в секунду)
HUD.creatures = HUD.pill(0.675, "🌱", Color3.fromRGB(110, 220, 90), "СУЩЕСТВА")
HUD.stolen = HUD.pill(0.75, "🦝", Color3.fromRGB(170, 110, 255), "УКРАДЕНО")
HUD.money = HUD.pill(0.825, "$", Color3.fromRGB(80, 210, 70), "ДЕНЬГИ")
HUD.creatures.fill.Visible = true
do
	local chip = Instance.new("Frame")
	chip.AnchorPoint = Vector2.new(0, 0.5)
	chip.Position = UDim2.new(1, 8, 0.52, 0)
	chip.Size = UDim2.new(0.56, 0, 0.66, 0)
	chip.BackgroundColor3 = Color3.fromRGB(60, 200, 70)
	corner(chip)
	outline(chip, 3)
	vgrad(chip, Color3.new(1, 1, 1), Color3.fromRGB(150, 170, 150))
	chip.Parent = HUD.money.root
	HUD.income = label(chip, { Text = "", Size = UDim2.new(0.86, 0, 0.74, 0), Position = UDim2.new(0.07, 0, 0.13, 0) })
	HUD.incomeScale = withScale(chip)
end
local lastMoney = money.Value
local function refreshStats()
	local inc = player:GetAttribute("Income") or 0
	HUD.income.Text = "+$" .. fmt(inc) .. "/с"
	HUD.money.value.Text = "$" .. spaced(money.Value)
	HUD.stolen.value.Text = spaced(stolenStat.Value)
	local n, beds = player:GetAttribute("Creatures") or 0, player:GetAttribute("Beds") or 4
	HUD.creatures.value.Text = n .. " / " .. beds
	HUD.creatures.fill.Size = UDim2.new(math.clamp(n / math.max(1, beds), 0, 1), 0, 1, 0)
	local diff = money.Value - lastMoney
	if diff > math.max(inc * 1.5, 1) then
		HUD.gain(HUD.money, "+$" .. fmt(diff))
		bounce(HUD.money.scale, 1.12)
	end
	lastMoney = money.Value
end
money.Changed:Connect(refreshStats)
stolenStat.Changed:Connect(function()
	refreshStats()
	bounce(HUD.stolen.scale, 1.2)
	HUD.gain(HUD.stolen, "+1")
end)
for _, a in ipairs({ "Income", "Creatures", "Beds" }) do player:GetAttributeChangedSignal(a):Connect(refreshStats) end
refreshStats()

---------------------------------------------------------------------
-- ИНТЕРФЕЙС: часы, кнопки, меню
---------------------------------------------------------------------
local UI = { artSpin = {} }
do
	-- ЧАСЫ ДНЯ И НОЧИ сверху по центру
	local clock = Instance.new("Frame")
	clock.AnchorPoint = Vector2.new(0.5, 0)
	clock.Position = UDim2.new(0.5, 0, 0.02, 0)
	clock.SizeConstraint = Enum.SizeConstraint.RelativeYY
	clock.Size = UDim2.new(0.46, 0, 0.105, 0)
	clock.BackgroundTransparency = 1
	clock.Parent = gui
	local face, edge = HUD.chunky(clock, DAY_GOLD, UDim.new(0.3, 0), 0.1)
	local bubble, icon = iconBubble(clock, "☀", DAY_GOLD, UDim2.new(1.25, 0, 1.25, 0), UDim2.new(0, -18, -0.12, 0))
	bubble.ZIndex = 6
	icon.ZIndex = 7
	local title = label(face, { Text = "ДЕНЬ", Size = UDim2.new(0.42, 0, 0.42, 0), Position = UDim2.new(0.27, 0, 0.08, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local time = label(face, { Text = "2:30", Size = UDim2.new(0.3, 0, 0.46, 0), Position = UDim2.new(0.66, 0, 0.06, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 })
	local barBg = Instance.new("Frame")
	barBg.Position = UDim2.new(0.27, 0, 0.62, 0)
	barBg.Size = UDim2.new(0.69, 0, 0.22, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(30, 26, 48)
	barBg.ZIndex = 4
	corner(barBg)
	outline(barBg, 2)
	barBg.Parent = face
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0.5, 0, 1, 0)
	bar.BackgroundColor3 = Color3.fromRGB(255, 240, 150)
	bar.ZIndex = 5
	corner(bar)
	vgrad(bar, Color3.new(1, 1, 1), Color3.fromRGB(200, 190, 150))
	bar.Parent = barBg
	local subLine = HUD.thin(label(gui, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.135, 0), Size = UDim2.new(0.4, 0, 0.032, 0),
		TextColor3 = Color3.fromRGB(255, 245, 200) }), 2.5)
	local clockScale = withScale(clock)
	UI.clock = { face = face, edge = edge, bubble = bubble, icon = icon, title = title, time = time, bar = bar, sub = subLine, scale = clockScale }
	function UI.clock.setPhase(night)
		local c = night and NIGHT_BLUE or DAY_GOLD
		TweenService:Create(face, TweenInfo.new(0.6), { BackgroundColor3 = c }):Play()
		TweenService:Create(edge, TweenInfo.new(0.6), { BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.5) }):Play()
		local inner = bubble:FindFirstChildOfClass("Frame")
		if inner then inner.BackgroundColor3 = night and Color3.fromRGB(110, 120, 230) or DAY_GOLD end
		icon.Text = night and "🌙" or "☀"
		title.Text = night and "НОЧЬ" or "ДЕНЬ"
		bar.BackgroundColor3 = night and Color3.fromRGB(170, 185, 255) or Color3.fromRGB(255, 240, 150)
		bounce(clockScale, 1.25)
	end
	function UI.clock.update(t)
		local night = isNight()
		local total = night and catalog.night or catalog.day
		local left = phaseLeft()
		time.Text = mmss(left)
		bar.Size = UDim2.new(math.clamp(left / total, 0, 1), 0, 1, 0)
		icon.Rotation = night and math.sin(t * 1.5) * 10 or (t * 25) % 360
		if player:GetAttribute("Carrying") ~= "" and player:GetAttribute("Carrying") ~= nil then
			subLine.Text = "Беги домой по жёлтой дорожке!"
		elseif night then
			subLine.Text = "Заборы опущены — воруй и защищайся!  Утро через " .. mmss(left)
		else
			subLine.Text = "Расти существ 🌱  Ночь через " .. mmss(left)
		end
		subLine.TextColor3 = night and Color3.fromRGB(200, 210, 255) or Color3.fromRGB(255, 245, 200)
	end
end

do
	-- кнопки меню (широкие слева, квадратные справа) — объёмные, с бликом
	local function sideButton(anchorX, pos, icon, title, color)
		local b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundTransparency = 1
		b.SizeConstraint = Enum.SizeConstraint.RelativeYY
		b.Size = UDim2.new(0.1, 0, 0.1, 0)
		b.AnchorPoint = Vector2.new(anchorX, 0)
		b.Position = pos
		local face = HUD.chunky(b, color, UDim.new(0.26, 0), 0.1)
		local ic = Instance.new("TextLabel")
		ic.BackgroundTransparency = 1
		ic.Size = UDim2.new(0.74, 0, 0.6, 0)
		ic.Position = UDim2.new(0.13, 0, 0.08, 0)
		ic.Text = icon
		ic.TextScaled = true
		ic.Font = FONT
		ic.ZIndex = 4
		ic.Parent = face
		local ribbon = Instance.new("Frame")
		ribbon.Size = UDim2.new(1.22, 0, 0.3, 0)
		ribbon.Position = UDim2.new(-0.11, 0, 0.78, 0)
		ribbon.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.3)
		ribbon.ZIndex = 5
		corner(ribbon, UDim.new(0.45, 0))
		outline(ribbon, 3)
		vgrad(ribbon, Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 185))
		label(ribbon, { Text = title, Size = UDim2.new(0.9, 0, 0.74, 0), Position = UDim2.new(0.05, 0, 0.13, 0), ZIndex = 6 })
		ribbon.Parent = face
		local sweep = HUD.sweeper(face, UDim.new(0.26, 0))
		HUD.press(b, face, 0.1, 1.08)
		local phase = pos.Y.Scale * 9 + anchorX * 2
		local nextSweep = os.clock() + phase % 3
		RunService.RenderStepped:Connect(function()
			local t = os.clock() + phase
			local hop = math.abs(math.sin(t * 2.2))
			ic.Rotation = math.sin(t * 2.2) * 7
			ic.Position = UDim2.new(0.13, 0, 0.08 - hop * 0.06, 0)
			if os.clock() > nextSweep then
				nextSweep = os.clock() + 4.5
				sweep(0.8)
			end
		end)
		b.Parent = gui
		return b, face, ic
	end
	local function wideButton(pos, icon, title, color, subText)
		local b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundTransparency = 1
		b.SizeConstraint = Enum.SizeConstraint.RelativeYY
		b.Size = UDim2.new(0.3, 0, 0.082, 0)
		b.Position = pos
		local face = HUD.chunky(b, color, UDim.new(0.32, 0), 0.12)
		local disc = iconBubble(face, icon, color, UDim2.new(1.24, 0, 1.24, 0), UDim2.new(-0.07, 0, -0.12, 0))
		disc.ZIndex = 5
		label(face, { Text = title, Size = UDim2.new(0.6, 0, 0.5, 0), Position = UDim2.new(0.35, 0, 0.08, 0), ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Left })
		local subL = HUD.thin(label(face, { Text = subText, Size = UDim2.new(0.6, 0, 0.28, 0), Position = UDim2.new(0.35, 0, 0.6, 0), ZIndex = 4,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 245, 190) }))
		local sweep = HUD.sweeper(face, UDim.new(0.32, 0))
		HUD.press(b, face, 0.12, 1.06)
		local phase = pos.Y.Scale * 7
		local nextSweep = os.clock() + phase % 2.5
		RunService.RenderStepped:Connect(function()
			local t = os.clock() + phase
			disc.Rotation = math.sin(t * 2) * 6
			if os.clock() > nextSweep then
				nextSweep = os.clock() + 5
				sweep(0.8)
			end
		end)
		b.Parent = gui
		return b, subL
	end
	local function topBadge(parent, color, text, w)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.new(0.5, 0, 0, 0)
		f.Size = UDim2.new(w or 0.9, 0, 0.26, 0)
		f.BackgroundColor3 = color
		f.ZIndex = 7
		corner(f)
		outline(f, 2)
		vgrad(f, Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 185))
		local l = label(f, { Size = UDim2.new(0.86, 0, 0.84, 0), Position = UDim2.new(0.07, 0, 0.08, 0), Text = text, ZIndex = 8 })
		f.Parent = parent
		return f, l
	end
	UI.shopBtn = wideButton(UDim2.new(0.02, 0, 0.3, 0), "🛒", "Магазин", Color3.fromRGB(255, 165, 30), "семена, ловушки")
	local indexSub
	UI.indexBtn, indexSub = wideButton(UDim2.new(0.02, 0, 0.4, 0), "📖", "Индекс", Color3.fromRGB(60, 140, 255), "")
	UI.homeBtn = wideButton(UDim2.new(0.02, 0, 0.5, 0), "🏠", "Домой", Color3.fromRGB(70, 195, 90), "на свою ферму")
	-- справа: выбранные семена и ловушка (число на значке)
	local seedFace, trapFace
	UI.seedBtn, seedFace, UI.seedIcon = sideButton(1, UDim2.new(0.985, 0, 0.34, 0), "🌱", "Семена", Color3.fromRGB(110, 200, 80))
	UI.trapBtn, trapFace, UI.trapIcon = sideButton(1, UDim2.new(0.985, 0, 0.49, 0), "🍌", "Ловушки", Color3.fromRGB(225, 85, 65))
	local seedBadge, seedBadgeText = topBadge(seedFace, Color3.fromRGB(70, 150, 255), "×0", 0.8)
	local trapBadge, trapBadgeText = topBadge(trapFace, Color3.fromRGB(70, 150, 255), "×0", 0.8)
	local SEED_ICONS = { "🥕", "🍄", "🌵", "🎃", "🌙" }
	function UI.refreshPicks()
		local seeds, traps = csvNums("Seeds"), csvNums("Traps")
		local ss, ts = player:GetAttribute("SeedSel") or 1, player:GetAttribute("TrapSel") or 1
		UI.seedIcon.Text = SEED_ICONS[ss] or "🌱"
		seedBadgeText.Text = "×" .. (seeds[ss] or 0)
		seedBadge.BackgroundColor3 = ((seeds[ss] or 0) > 0) and Color3.fromRGB(70, 150, 255) or Color3.fromRGB(235, 50, 60)
		UI.trapIcon.Text = catalog.traps[ts] and catalog.traps[ts].icon or "🪤"
		trapBadgeText.Text = "×" .. (traps[ts] or 0)
		trapBadge.BackgroundColor3 = ((traps[ts] or 0) > 0) and Color3.fromRGB(70, 150, 255) or Color3.fromRGB(235, 50, 60)
	end
	for _, a in ipairs({ "Seeds", "Traps", "SeedSel", "TrapSel" }) do player:GetAttributeChangedSignal(a):Connect(UI.refreshPicks) end
	UI.refreshPicks()
	local function refreshFound()
		local n = 0
		for _ in pairs(csvSet("Found")) do n = n + 1 end
		indexSub.Text = "найдено " .. n .. " / " .. #catalog.creatures
	end
	player:GetAttributeChangedSignal("Found"):Connect(refreshFound)
	refreshFound()
end

do
	-- подсказка сверху (под часами) для коротких сообщений
	-------------------------------------------------------------------
	-- окно меню: шапка с градиентом, красный крестик, содержимое
	-------------------------------------------------------------------
	local dim = Instance.new("Frame")
	dim.Size = UDim2.new(1, 0, 1, 0)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.55
	dim.Visible = false
	dim.ZIndex = 20
	dim.Parent = gui
	local win = Instance.new("Frame")
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.new(0.5, 0, 0.52, 0)
	win.Size = UDim2.new(0.64, 0, 0.72, 0)
	win.BackgroundColor3 = Color3.fromRGB(40, 36, 66)
	win.ZIndex = 21
	corner(win, UDim.new(0.04, 0))
	outline(win, 4)
	vgrad(win, Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 200))
	win.Parent = dim
	local winScale = withScale(win)
	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, 0, 0.13, 0)
	head.BackgroundColor3 = Color3.fromRGB(255, 185, 40)
	head.ZIndex = 22
	corner(head, UDim.new(0.3, 0))
	outline(head, 4)
	vgrad(head, Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	head.Parent = win
	local headTitle = label(head, { Size = UDim2.new(0.7, 0, 0.7, 0), Position = UDim2.new(0.15, 0, 0.15, 0), Text = "", ZIndex = 23 })
	local headSweep
	do
		local rim = Instance.new("Frame")
		rim.BackgroundTransparency = 1
		rim.Position = UDim2.new(0, 4, 0, 4)
		rim.Size = UDim2.new(1, -8, 1, -8)
		rim.ZIndex = 21
		corner(rim, UDim.new(0.035, 0))
		outline(rim, 2, Color3.new(1, 1, 1)).Transparency = 0.6
		rim.Parent = win
		local gloss = Instance.new("Frame")
		gloss.Size = UDim2.new(1, -16, 0.4, 0)
		gloss.Position = UDim2.new(0, 8, 0.08, 0)
		gloss.BackgroundColor3 = Color3.new(1, 1, 1)
		gloss.BackgroundTransparency = 0.6
		gloss.ZIndex = 22
		corner(gloss)
		gloss.Parent = head
		headSweep = HUD.sweeper(head, UDim.new(0.3, 0))
	end
	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.Position = UDim2.new(1, -4, 0, 4)
	closeBtn.SizeConstraint = Enum.SizeConstraint.RelativeYY
	closeBtn.Size = UDim2.new(0.12, 0, 0.12, 0)
	closeBtn.BackgroundColor3 = Color3.fromRGB(235, 55, 55)
	closeBtn.Text = ""
	closeBtn.ZIndex = 25
	corner(closeBtn, UDim.new(0.3, 0))
	outline(closeBtn, 3)
	vgrad(closeBtn, Color3.new(1, 1, 1), Color3.fromRGB(180, 180, 180))
	label(closeBtn, { Text = "X", Size = UDim2.new(0.7, 0, 0.7, 0), Position = UDim2.new(0.15, 0, 0.15, 0), ZIndex = 26 })
	closeBtn.Parent = win
	local sub = label(win, { Size = UDim2.new(0.9, 0, 0.05, 0), Position = UDim2.new(0.05, 0, 0.145, 0), Text = "", ZIndex = 22, TextColor3 = Color3.fromRGB(255, 240, 170) })
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Position = UDim2.new(0.03, 0, 0.21, 0)
	body.Size = UDim2.new(0.94, 0, 0.76, 0)
	body.ZIndex = 22
	body.Parent = win

	local popIndex, menuToken = 0, 0
	local function clearBody()
		popIndex = 0
		for _, c in ipairs(body:GetChildren()) do c:Destroy() end
	end
	local function closeMenu()
		UI.current = nil
		menuToken = menuToken + 1
		local token = menuToken
		TweenService:Create(winScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.6 }):Play()
		TweenService:Create(dim, TweenInfo.new(0.16), { BackgroundTransparency = 1 }):Play()
		task.delay(0.17, function()
			if token == menuToken then
				dim.Visible = false
				clearBody()
			end
		end)
	end
	closeBtn.MouseButton1Click:Connect(closeMenu)
	local function openMenu(kind, title, color, subtitle, quiet)
		clearBody()
		UI.current = kind
		headTitle.Text = title
		head.BackgroundColor3 = color
		sub.Text = subtitle or ""
		menuToken = menuToken + 1
		if quiet then return end
		if not dim.Visible then
			dim.BackgroundTransparency = 1
			win.Position = UDim2.new(0.5, 0, 0.62, 0)
		end
		dim.Visible = true
		TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = 0.55 }):Play()
		TweenService:Create(win, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.52, 0) }):Play()
		winScale.Scale = 0.6
		TweenService:Create(winScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		head.Rotation = -3
		TweenService:Create(head, TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
		task.delay(0.2, function() headSweep(0.9) end)
		playSound(SND_TICK, 0.6, 1.2)
	end
	local function panel(parent, props, color, noPop)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = color or Color3.fromRGB(60, 54, 95)
		f.ZIndex = 23
		for k, v in pairs(props) do f[k] = v end
		corner(f, UDim.new(0.08, 0))
		outline(f, 3)
		vgrad(f, Color3.new(1, 1, 1), Color3.fromRGB(180, 180, 200))
		if not noPop then
			local ps = Instance.new("UIScale")
			ps.Scale = 0
			ps.Parent = f
			TweenService:Create(ps, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, math.min(popIndex, 15) * 0.03), { Scale = 1 }):Play()
			popIndex = popIndex + 1
		end
		f.Parent = parent
		return f
	end
	local function smallButton(parent, text, color, pos, size)
		local b = button(parent, text, color, pos, size)
		b.ZIndex = 25
		return b
	end
	local function grid(parent, cell, pad, cols)
		local g = Instance.new("UIGridLayout")
		g.CellSize = cell
		g.CellPadding = pad or UDim2.new(0.02, 0, 0.03, 0)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.HorizontalAlignment = Enum.HorizontalAlignment.Center
		if cols then g.FillDirectionMaxCells = cols end
		g.Parent = parent
		return g
	end
	-- плитка редкости под картинкой (цвет и звёздочки)
	local function rarityTile(card, tier, locked, h)
		local c = catalog.rarities[tier] and catalog.rarities[tier].color or Color3.fromRGB(150, 158, 175)
		local tile = Instance.new("Frame")
		tile.Position = UDim2.new(0.06, 0, 0.035, 0)
		tile.Size = UDim2.new(0.88, 0, h or 0.43, 0)
		tile.BackgroundColor3 = locked and c:Lerp(Color3.fromRGB(25, 22, 40), 0.7) or c
		tile.ZIndex = 24
		corner(tile, UDim.new(0.12, 0))
		outline(tile, 2, Color3.fromRGB(20, 16, 32))
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 140))
		g.Parent = tile
		tile.Parent = card
		local glow = Instance.new("Frame")
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.new(0.5, 0, 0.5, 0)
		glow.Size = UDim2.new(0.8, 0, 0.8, 0)
		glow.SizeConstraint = Enum.SizeConstraint.RelativeYY
		glow.BackgroundColor3 = Color3.new(1, 1, 1)
		glow.BackgroundTransparency = locked and 1 or 0.72
		glow.ZIndex = 24
		corner(glow)
		glow.Parent = tile
		label(tile, { Text = string.rep("★", tier), Size = UDim2.new(0.7, 0, 0.17, 0), Position = UDim2.new(0.04, 0, 0.8, 0), ZIndex = 26,
			TextColor3 = Color3.fromRGB(255, 240, 150), TextXAlignment = Enum.TextXAlignment.Left })
		return tile
	end
	-- 3D-картинка: копия образца из ReplicatedStorage.ItemArt; камера сама подбирает расстояние и покачивается
	local function artIcon(parent, name, locked, pos, size)
		local vp = Instance.new("ViewportFrame")
		vp.BackgroundTransparency = 1
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.Position = pos or UDim2.new(0.5, 0, 0.25, 0)
		vp.Size = size or UDim2.new(0.88, 0, 0.43, 0)
		vp.ZIndex = 25
		vp.Ambient = Color3.fromRGB(185, 185, 200)
		vp.LightColor = Color3.new(1, 1, 1)
		vp.LightDirection = Vector3.new(-0.4, -1, 0.6)
		vp.Parent = parent
		local folder = ReplicatedStorage:FindFirstChild("ItemArt")
		local src = folder and folder:FindFirstChild(name)
		if not src then return vp end
		local m = src:Clone()
		if locked then
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") and p.Transparency < 1 then
					p.Color = Color3.fromRGB(20, 18, 32)
					p.Material = Enum.Material.SmoothPlastic
					p.Transparency = 0
				end
			end
		end
		m.Parent = vp
		local box, bsize = m:GetBoundingBox()
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		local half = math.max(bsize.X, bsize.Y) / 2 * 1.08
		local dist = half / math.tan(math.rad(15)) + bsize.Z / 2
		-- модели смотрят в −Z, поэтому камера стоит спереди (−Z)
		local rec = { cam = cam, vp = vp, c = box.Position, d = dist, h = half * 0.3, ph = #UI.artSpin * 0.9 }
		cam.CFrame = CFrame.lookAt(rec.c + Vector3.new(0, rec.h, -dist), rec.c)
		cam.Parent = vp
		vp.CurrentCamera = cam
		table.insert(UI.artSpin, rec)
		return vp
	end

	-------------------------------------------------------------------
	-- МАГАЗИН: вкладки «Семена» и «Ловушки»
	-------------------------------------------------------------------
	local shopTab = "seeds"
	local function tabs(active)
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0.1, 0)
		row.ZIndex = 23
		row.Parent = body
		for k, info in ipairs({ { "seeds", "🌱 СЕМЕНА", Color3.fromRGB(100, 200, 70) }, { "traps", "🪤 ЛОВУШКИ", Color3.fromRGB(230, 85, 65) } }) do
			local on = info[1] == active
			local b = smallButton(row, info[2], on and info[3] or Color3.fromRGB(85, 80, 120), UDim2.new(0.18 + (k - 1) * 0.33, 0, 0, 0), UDim2.new(0.3, 0, 1, 0))
			if on then
				local st = b:FindFirstChildOfClass("UIStroke")
				if st then st.Color = Color3.fromRGB(255, 240, 120) st.Thickness = 4 end
			end
			b.MouseButton1Click:Connect(function()
				if shopTab ~= info[1] then UI.openShop(info[1]) end
			end)
		end
	end
	function UI.openShop(tab, keep)
		shopTab = tab or shopTab
		local m = money.Value
		openMenu("shop", "МАГАЗИН", shopTab == "seeds" and Color3.fromRGB(110, 200, 70) or Color3.fromRGB(230, 90, 65),
			shopTab == "seeds" and "Посади семечко — вырастет случайное существо!" or "Ловушки ставятся на своей ферме и ловят ночных воров", keep and UI.current == "shop")
		tabs(shopTab)
		local list = Instance.new("Frame")
		list.BackgroundTransparency = 1
		list.Position = UDim2.new(0, 0, 0.14, 0)
		list.Size = UDim2.new(1, 0, 0.86, 0)
		list.ZIndex = 23
		list.Parent = body
		local found = csvSet("Found")
		if shopTab == "seeds" then
			grid(list, UDim2.new(0.188, 0, 0.98, 0), UDim2.new(0.012, 0, 0, 0))
			local seeds = csvNums("Seeds")
			local sel = player:GetAttribute("SeedSel") or 1
			for i, s in ipairs(catalog.seeds) do
				local card = panel(list, { LayoutOrder = i }, (i == sel) and Color3.fromRGB(85, 120, 80) or Color3.fromRGB(60, 54, 95), keep)
				if i == sel then
					local st = card:FindFirstChildOfClass("UIStroke")
					if st then st.Color = Color3.fromRGB(255, 235, 90) st.Thickness = 4 end
				end
				rarityTile(card, math.min(6, i + 1), false, 0.36)
				artIcon(card, "Seed" .. i, false, UDim2.new(0.5, 0, 0.215, 0), UDim2.new(0.86, 0, 0.36, 0))
				label(card, { Text = s.name, Size = UDim2.new(0.9, 0, 0.075, 0), Position = UDim2.new(0.05, 0, 0.405, 0), ZIndex = 26 })
				HUD.thin(label(card, { Text = "у тебя: " .. (seeds[i] or 0), Size = UDim2.new(0.9, 0, 0.05, 0), Position = UDim2.new(0.05, 0, 0.485, 0), ZIndex = 26,
					TextColor3 = Color3.fromRGB(200, 230, 255) }), 2)
				-- что может вырасти: три существа и их шансы (не найденные — силуэтом)
				for k, cid in ipairs(s.list) do
					local x = 0.06 + (k - 1) * 0.3
					local slot = Instance.new("Frame")
					slot.Position = UDim2.new(x, 0, 0.545, 0)
					slot.Size = UDim2.new(0.28, 0, 0.17, 0)
					slot.BackgroundColor3 = catalog.rarities[catalog.creatures[cid].rarity].color:Lerp(Color3.fromRGB(30, 26, 50), 0.55)
					slot.ZIndex = 24
					corner(slot, UDim.new(0.2, 0))
					outline(slot, 2)
					slot.Parent = card
					artIcon(slot, "Creature" .. cid, not found[tostring(cid)], UDim2.new(0.5, 0, 0.42, 0), UDim2.new(0.95, 0, 0.8, 0))
					HUD.thin(label(slot, { Text = catalog.weights[k] .. "%", Size = UDim2.new(0.9, 0, 0.3, 0), Position = UDim2.new(0.05, 0, 0.72, 0), ZIndex = 27,
						TextColor3 = Color3.fromRGB(255, 245, 170) }), 2)
				end
				local can = m >= s.price
				local buy = smallButton(card, "$" .. fmt(s.price), can and Color3.fromRGB(70, 200, 80) or Color3.fromRGB(110, 105, 135), UDim2.new(0.08, 0, 0.74, 0), UDim2.new(0.84, 0, 0.11, 0))
				buy.MouseButton1Click:Connect(function()
					if money.Value < s.price then
						playSound(SND_OOF, 0.4)
						bounce(withScale(buy), 0.8)
						return
					end
					R.BuySeed:FireServer(i, 1)
					playSound(SND_PING, 0.5, 1.2)
					confetti(10, 45)
				end)
				local pick = smallButton(card, (i == sel) and "✓ ВЫБРАНО" or "ВЫБРАТЬ", (i == sel) and Color3.fromRGB(255, 190, 40) or Color3.fromRGB(70, 140, 255),
					UDim2.new(0.08, 0, 0.865, 0), UDim2.new(0.84, 0, 0.1, 0))
				pick.MouseButton1Click:Connect(function() R.SelectSeed:FireServer(i) end)
			end
		else
			grid(list, UDim2.new(0.235, 0, 0.98, 0), UDim2.new(0.015, 0, 0, 0))
			local traps = csvNums("Traps")
			local sel = player:GetAttribute("TrapSel") or 1
			for i, t in ipairs(catalog.traps) do
				local card = panel(list, { LayoutOrder = i }, (i == sel) and Color3.fromRGB(120, 80, 80) or Color3.fromRGB(60, 54, 95), keep)
				if i == sel then
					local st = card:FindFirstChildOfClass("UIStroke")
					if st then st.Color = Color3.fromRGB(255, 235, 90) st.Thickness = 4 end
				end
				rarityTile(card, i + 2, false, 0.4)
				artIcon(card, "Trap" .. i, false, UDim2.new(0.5, 0, 0.235, 0), UDim2.new(0.86, 0, 0.4, 0))
				label(card, { Text = t.icon .. " " .. t.name, Size = UDim2.new(0.92, 0, 0.075, 0), Position = UDim2.new(0.04, 0, 0.45, 0), ZIndex = 26 })
				HUD.thin(label(card, { Text = t.desc, Size = UDim2.new(0.9, 0, 0.11, 0), Position = UDim2.new(0.05, 0, 0.535, 0), ZIndex = 26, TextWrapped = true,
					TextColor3 = Color3.fromRGB(255, 240, 190) }), 2)
				HUD.thin(label(card, { Text = (t.max and "одна на ферму • " or "одноразовая • ") .. "у тебя: " .. (traps[i] or 0), Size = UDim2.new(0.9, 0, 0.055, 0),
					Position = UDim2.new(0.05, 0, 0.66, 0), ZIndex = 26, TextColor3 = Color3.fromRGB(200, 230, 255) }), 2)
				local can = m >= t.price
				local buy = smallButton(card, "$" .. fmt(t.price), can and Color3.fromRGB(70, 200, 80) or Color3.fromRGB(110, 105, 135), UDim2.new(0.08, 0, 0.74, 0), UDim2.new(0.84, 0, 0.11, 0))
				buy.MouseButton1Click:Connect(function()
					if money.Value < t.price then
						playSound(SND_OOF, 0.4)
						return
					end
					R.BuyTrap:FireServer(i)
					playSound(SND_PING, 0.5, 1.2)
				end)
				local pick = smallButton(card, (i == sel) and "✓ В РУКЕ" or "ВЫБРАТЬ", (i == sel) and Color3.fromRGB(255, 190, 40) or Color3.fromRGB(70, 140, 255),
					UDim2.new(0.08, 0, 0.865, 0), UDim2.new(0.84, 0, 0.1, 0))
				pick.MouseButton1Click:Connect(function() R.SelectTrap:FireServer(i) end)
			end
		end
	end
	-- магазин перерисовывается без «выпрыгивания», если что-то купили, пока он открыт
	local function reshop()
		if UI.current == "shop" then UI.openShop(shopTab, true) end
	end
	for _, a in ipairs({ "Seeds", "Traps", "SeedSel", "TrapSel" }) do player:GetAttributeChangedSignal(a):Connect(reshop) end

	-------------------------------------------------------------------
	-- ИНДЕКС: 15 существ (не найденные — чёрный силуэт)
	-------------------------------------------------------------------
	function UI.openIndex()
		local found = csvSet("Found")
		local n = 0
		for _ in pairs(found) do n = n + 1 end
		openMenu("index", "ИНДЕКС СУЩЕСТВ", Color3.fromRGB(60, 140, 255), "Найдено " .. n .. " из " .. #catalog.creatures .. " — выращивай и воруй, чтобы собрать всех!")
		grid(body, UDim2.new(0.18, 0, 0.3, 0), UDim2.new(0.015, 0, 0.025, 0), 5)
		for i, c in ipairs(catalog.creatures) do
			local got = found[tostring(i)]
			local rar = catalog.rarities[c.rarity]
			local card = panel(body, { LayoutOrder = i }, got and Color3.fromRGB(60, 54, 95) or Color3.fromRGB(38, 34, 60))
			rarityTile(card, c.rarity, not got, 0.62)
			artIcon(card, "Creature" .. i, not got, UDim2.new(0.5, 0, 0.34, 0), UDim2.new(0.86, 0, 0.62, 0))
			label(card, { Text = got and c.name or "???", Size = UDim2.new(0.92, 0, 0.15, 0), Position = UDim2.new(0.04, 0, 0.68, 0), ZIndex = 26 })
			HUD.thin(label(card, { Text = rar.name .. (got and ("  +$" .. fmt(c.income) .. "/с") or ""), Size = UDim2.new(0.9, 0, 0.12, 0),
				Position = UDim2.new(0.05, 0, 0.84, 0), ZIndex = 26, TextColor3 = rar.color }), 2)
		end
	end
	UI.shopBtn.MouseButton1Click:Connect(function() if UI.current == "shop" then closeMenu() else UI.openShop("seeds") end end)
	UI.indexBtn.MouseButton1Click:Connect(function() if UI.current == "index" then closeMenu() else UI.openIndex() end end)
	UI.seedBtn.MouseButton1Click:Connect(function() UI.openShop("seeds") end)
	UI.trapBtn.MouseButton1Click:Connect(function() UI.openShop("traps") end)
	UI.homeBtn.MouseButton1Click:Connect(function()
		R.Home:FireServer()
		playSound(SND_TICK, 0.6, 1.4)
	end)
	R.OpenShop.OnClientEvent:Connect(function(kind) UI.openShop(kind) end)
	-- цены в открытом магазине перекрашиваются, когда денег начинает хватать (или перестаёт)
	local lastSig = ""
	money.Changed:Connect(function()
		if UI.current ~= "shop" then return end
		local sig = ""
		for _, s in ipairs(catalog.seeds) do sig = sig .. ((money.Value >= s.price) and "1" or "0") end
		for _, tr in ipairs(catalog.traps) do sig = sig .. ((money.Value >= tr.price) and "1" or "0") end
		if sig ~= lastSig then
			lastSig = sig
			reshop()
		end
	end)
	UI.closeMenu = closeMenu
end

---------------------------------------------------------------------
-- БАННЕРЫ: смена дня и ночи, тревога, «БЕГИ!!»
---------------------------------------------------------------------
local BANNER = {}
do
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.new(0.5, 0, 0.32, 0)
	frame.Size = UDim2.new(0.5, 0, 0.14, 0)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.ZIndex = 30
	frame.Parent = gui
	local face = HUD.chunky(frame, NIGHT_BLUE, UDim.new(0.3, 0), 0.1)
	local big = label(face, { Text = "", Size = UDim2.new(0.9, 0, 0.6, 0), Position = UDim2.new(0.05, 0, 0.06, 0), ZIndex = 5 })
	local small = HUD.thin(label(face, { Text = "", Size = UDim2.new(0.9, 0, 0.28, 0), Position = UDim2.new(0.05, 0, 0.66, 0), ZIndex = 5,
		TextColor3 = Color3.fromRGB(255, 245, 200) }), 2)
	local scale = withScale(frame)
	local token = 0
	function BANNER.show(text, subText, color, hold)
		token = token + 1
		local my = token
		face.BackgroundColor3 = color
		local edge = frame:FindFirstChild("Edge")
		if edge then edge.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.5) end
		big.Text = text
		small.Text = subText
		frame.Visible = true
		frame.Rotation = -4
		scale.Scale = 0.2
		TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(frame, TweenInfo.new(0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
		task.delay(hold or 3, function()
			if my ~= token then return end
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
			task.delay(0.26, function() if my == token then frame.Visible = false end end)
		end)
	end
	BANNER.frame = frame
end
local function onPhase(phase, quiet)
	local night = phase == "night"
	UI.clock.setPhase(night)
	if quiet then return end
	if night then
		BANNER.show("🌙 НАСТУПИЛА НОЧЬ!", "Заборы опустились — укради существо и неси к себе!", NIGHT_BLUE, 3.4)
		screenFlash(Color3.fromRGB(20, 30, 90), 0.35, 1.2)
		playSound(SND_PING, 0.6, 0.6)
	else
		BANNER.show("☀ ДОБРОЕ УТРО!", "Заборы поднялись. Всё, что не донесли, вернулось хозяевам", DAY_GOLD, 3.4)
		screenFlash(Color3.fromRGB(255, 250, 220), 0.3, 1)
		playSound(SND_PING, 0.6, 1.3)
	end
end
R.Phase.OnClientEvent:Connect(onPhase)
onPhase(workspace:GetAttribute("Phase") or "day", true)

-- тревога у хозяина фермы: красный мигающий баннер и сирена
local ALERT = { untilT = 0 }
do
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0.17, 0)
	frame.Size = UDim2.new(0.42, 0, 0.1, 0)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.ZIndex = 30
	frame.Parent = gui
	local face = HUD.chunky(frame, Color3.fromRGB(225, 40, 40), UDim.new(0.3, 0), 0.1, Color3.fromRGB(255, 220, 220))
	ALERT.big = label(face, { Text = "🚨 ТЕБЯ ГРАБЯТ!", Size = UDim2.new(0.9, 0, 0.58, 0), Position = UDim2.new(0.05, 0, 0.06, 0), ZIndex = 5 })
	ALERT.small = HUD.thin(label(face, { Text = "", Size = UDim2.new(0.92, 0, 0.28, 0), Position = UDim2.new(0.04, 0, 0.66, 0), ZIndex = 5,
		TextColor3 = Color3.fromRGB(255, 240, 200) }), 2)
	ALERT.frame = frame
	ALERT.scale = withScale(frame)
end
R.Alert.OnClientEvent:Connect(function(thiefName, creatureName)
	ALERT.untilT = os.clock() + 5
	ALERT.small.Text = creatureName and (thiefName .. " тащит «" .. creatureName .. "» — догони и дай сковородкой!")
		or (thiefName .. " залез на твою ферму!")
	ALERT.frame.Visible = true
	bounce(ALERT.scale, 0.3)
	vignette.Visible = true
	for k = 0, 5 do
		task.delay(k * 0.42, function() playSound(SND_PING, 0.7, (k % 2 == 0) and 1.5 or 1.1) end)
	end
end)

-- «БЕГИ!!»: баннер, красные края экрана, жёлтая дорожка к своей ферме и значок над воротами
local CARRY = { on = false }
do
	local homeMark = Instance.new("Part")
	homeMark.Anchored = true
	homeMark.CanCollide = false
	homeMark.CanQuery = false
	homeMark.Transparency = 1
	homeMark.Size = Vector3.new(1, 1, 1)
	homeMark.Parent = FX
	local a1 = Instance.new("Attachment")
	a1.Parent = homeMark
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 200, 0, 70)
	bb.AlwaysOnTop = true
	bb.StudsOffset = Vector3.new(0, 14, 0)
	bb.Enabled = false
	bb.Parent = homeMark
	local bbText = Instance.new("TextLabel")
	bbText.BackgroundTransparency = 1
	bbText.Size = UDim2.new(1, 0, 1, 0)
	bbText.Font = FONT
	bbText.TextScaled = true
	bbText.Text = "🏠 ТВОЯ ФЕРМА\n▼"
	bbText.TextColor3 = Color3.fromRGB(255, 235, 90)
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Color = Color3.fromRGB(20, 18, 30)
	st.Parent = bbText
	bbText.Parent = bb
	local beam = Instance.new("Beam")
	beam.Attachment1 = a1
	beam.Width0 = 1.6
	beam.Width1 = 1.6
	beam.FaceCamera = true
	beam.Segments = 20
	beam.CurveSize0 = 8
	beam.LightEmission = 1
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 230, 60))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.4) })
	beam.Enabled = false
	beam.Parent = homeMark
	CARRY.mark, CARRY.bb, CARRY.beam = homeMark, bb, beam
end
local function farmModel(i) return world:FindFirstChild("Farm" .. tostring(i)) end
local function setCarry(on, name)
	CARRY.on = on
	runBanner.Visible = on
	runInfo.Visible = on
	vignette.Visible = on
	CARRY.bb.Enabled = on
	CARRY.beam.Enabled = on
	if on then
		runInfo.Text = "Неси «" .. name .. "» на свою ферму!"
		bounce(runScale, 0.3)
		local farm = farmModel(player:GetAttribute("Farm") or 0)
		local gate = farm and farm:FindFirstChild("GateSign")
		if gate then CARRY.mark.CFrame = gate.CFrame * CFrame.new(0, -7, 6) end
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local a0 = hrp:FindFirstChild("CarryAttachment") or Instance.new("Attachment")
			a0.Name = "CarryAttachment"
			a0.Position = Vector3.new(0, -2.4, 0)
			a0.Parent = hrp
			CARRY.beam.Attachment0 = a0
		end
	end
end
R.Stolen.OnClientEvent:Connect(function(name)
	setCarry(true, name)
	playSound(SND_PING, 0.7, 1.6)
	screenFlash(Color3.fromRGB(255, 255, 255), 0.4, 0.4)
end)
local CARRY_END = {
	home = { "🎉 «%s» теперь твой!", Color3.fromRGB(120, 255, 140) },
	sold = { "Нет свободной грядки — «%s» продан", Color3.fromRGB(255, 230, 120) },
	bonk = { "БОНК! Ты уронил «%s»", Color3.fromRGB(255, 120, 120) },
	banana = { "Поскользнулся на кожуре! «%s» убежал", Color3.fromRGB(255, 230, 90) },
	trap = { "Капкан! «%s» убежал домой", Color3.fromRGB(255, 120, 120) },
	dog = { "Пёс отобрал «%s»!", Color3.fromRGB(255, 120, 120) },
	dawn = { "Утро! «%s» убежал домой", Color3.fromRGB(255, 220, 150) },
	died = { "«%s» убежал домой", Color3.fromRGB(255, 180, 180) },
}
R.CarryEnd.OnClientEvent:Connect(function(reason, name, value)
	setCarry(false)
	local info = CARRY_END[reason]
	if info then
		local text = string.format(info[1], name or "")
		if reason == "sold" and value then text = text .. " за $" .. fmt(value) end
		showNote(text, info[2])
	end
	if reason == "home" or reason == "sold" then
		confetti(60)
		screenFlash(Color3.fromRGB(255, 240, 150), 0.3, 0.6)
		playSound(SND_PING, 0.7, 1.3)
	else
		playSound(SND_OOF, 0.6)
	end
end)

---------------------------------------------------------------------
-- ПОДСКАЗКИ «E» У ГРЯДОК: открыть, посадить, продать, украсть
---------------------------------------------------------------------
local PROMPTS = {}
local function bedPrompt(anchor)
	if PROMPTS[anchor] then return end
	local p = Instance.new("ProximityPrompt")
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = anchor
	PROMPTS[anchor] = p
	p.PromptButtonHoldBegan:Connect(function()
		if p:GetAttribute("Mode") == "steal" then R.StealStart:FireServer(anchor:GetAttribute("Farm"), anchor:GetAttribute("Bed")) end
	end)
	p.Triggered:Connect(function()
		local mode, bed = p:GetAttribute("Mode"), anchor:GetAttribute("Bed")
		if mode == "steal" then
			R.StealDone:FireServer(anchor:GetAttribute("Farm"), bed)
		elseif mode == "plant" then
			R.Plant:FireServer(bed)
		elseif mode == "sell" then
			R.Sell:FireServer(bed)
		elseif mode == "buy" then
			if money.Value < (anchor:GetAttribute("Price") or 0) then
				showNote("Грядка стоит $" .. fmt(anchor:GetAttribute("Price") or 0), Color3.fromRGB(255, 140, 140))
				playSound(SND_OOF, 0.4)
			else
				R.BuyBed:FireServer(bed)
			end
		end
	end)
end
local function updatePrompt(anchor, p)
	local farm = anchor.Parent
	local owner = farm and farm:GetAttribute("Owner") or 0
	local state = anchor:GetAttribute("State")
	local mode, action, object, hold = nil, "", "", 0
	if owner == player.UserId then
		if state == "locked" and anchor:GetAttribute("Next") then
			mode, action, object = "buy", "Открыть грядку", "$" .. fmt(anchor:GetAttribute("Price") or 0)
		elseif state == "empty" then
			local seeds = csvNums("Seeds")
			local sel = player:GetAttribute("SeedSel") or 1
			local s = catalog.seeds[sel]
			mode, action, object = "plant", "Посадить", (s and s.name or "") .. " (×" .. (seeds[sel] or 0) .. ")"
		elseif state == "grown" then
			mode, action, object, hold = "sell", "Продать за $" .. fmt(anchor:GetAttribute("Sell") or 0), anchor:GetAttribute("Name") or "", 0.5
		end
	elseif owner ~= 0 and state == "grown" and isNight() and (player:GetAttribute("Carrying") or "") == "" then
		mode, action, object, hold = "steal", "УКРАСТЬ!", anchor:GetAttribute("Name") or "", 1.2
	end
	p.Enabled = mode ~= nil
	if mode then
		p:SetAttribute("Mode", mode)
		p.ActionText = action
		p.ObjectText = object
		p.HoldDuration = hold
	end
end
for _, a in ipairs(CollectionService:GetTagged("BedAnchor")) do bedPrompt(a) end
CollectionService:GetInstanceAddedSignal("BedAnchor"):Connect(bedPrompt)
-- ловушки: хозяин может убрать свою (E), чужие видны полупрозрачными
local function onTrap(model)
	task.wait(0.2)
	if not model.Parent then return end
	local mine = model:GetAttribute("Owner") == player.UserId
	if mine then
		local part = model:FindFirstChildWhichIsA("BasePart")
		if part then
			local p = Instance.new("ProximityPrompt")
			p.ActionText = "Убрать ловушку"
			p.ObjectText = (catalog.traps[model:GetAttribute("Kind") or 1] or {}).name or ""
			p.HoldDuration = 0.5
			p.MaxActivationDistance = 8
			p.RequiresLineOfSight = false
			p.KeyboardKeyCode = Enum.KeyCode.R
			p.Parent = part
			p.Triggered:Connect(function() R.PickTrap:FireServer(model:GetAttribute("TrapId")) end)
		end
	elseif not model:GetAttribute("Dog") then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = 0.55 end
		end
	end
end
for _, m in ipairs(CollectionService:GetTagged("Trap")) do task.spawn(onTrap, m) end
CollectionService:GetInstanceAddedSignal("Trap"):Connect(onTrap)

---------------------------------------------------------------------
-- ЭФФЕКТЫ: бонк, ловушки, рост, продажа, посадка
---------------------------------------------------------------------
local SND_BONK = "rbxasset://sounds/collide.wav"
local function starRing(pos, color, time)
	for k = 1, 5 do
		local s = fxPart({ Size = Vector3.new(0.6, 0.6, 0.6), Position = pos, Color = color, Material = Enum.Material.Neon, Shape = Enum.PartType.Ball })
		local a0 = k / 5 * math.pi * 2
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			if t > time or not s.Parent then
				conn:Disconnect()
				s:Destroy()
				return
			end
			local a = a0 + t * 6
			s.Position = pos + Vector3.new(math.cos(a) * 1.6, 0.8 + math.sin(t * 8 + k) * 0.2, math.sin(a) * 1.6)
			s.Transparency = math.max(0, (t - time + 0.3) / 0.3)
		end)
	end
end
local shakeUntil, shakePower = 0, 0
R.Bonk.OnClientEvent:Connect(function(pos, hit, victimId)
	playSound(hit and SND_BONK or SND_HIT, hit and 1 or 0.4, hit and 0.75 or 1.3)
	if not hit then return end
	popup3D(pos + Vector3.new(0, 1.5, 0), "БОНК!", Color3.fromRGB(255, 220, 60), 190, 3.5, 1)
	starRing(pos + Vector3.new(0, 0.6, 0), Color3.fromRGB(255, 230, 80), 1.2)
	debrisBurst(pos, Color3.fromRGB(255, 240, 150), 6, 14, 0.4)
	if victimId == player.UserId then
		shakeUntil, shakePower = os.clock() + 0.4, 0.9
		screenFlash(Color3.fromRGB(255, 255, 255), 0.2, 0.35)
	end
end)
local sirenLights = {}
R.TrapFx.OnClientEvent:Connect(function(kind, pos, extra)
	if kind == "banana" then
		popup3D(pos + Vector3.new(0, 3, 0), "ВЖУХ!", Color3.fromRGB(255, 230, 60), 170, 3, 1)
		debrisBurst(pos + Vector3.new(0, 1, 0), Color3.fromRGB(255, 225, 60), 8, 16, 0.5)
		playSound(SND_HIT, 0.7, 0.7)
	elseif kind == "beartrap" then
		popup3D(pos + Vector3.new(0, 3, 0), "ЩЁЛК!", Color3.fromRGB(220, 225, 235), 170, 3, 1)
		debrisBurst(pos + Vector3.new(0, 1, 0), Color3.fromRGB(170, 175, 185), 8, 14, 0.4)
		playSound(SND_HIT, 1, 1.8)
		if extra == player.UserId then shakeUntil, shakePower = os.clock() + 0.5, 1.2 end
	elseif kind == "dog" then
		popup3D(pos + Vector3.new(0, 4, 0), "ГАВ! ГАВ!", Color3.fromRGB(255, 160, 80), 170, 3, 1)
		playSound(SND_BONK, 0.9, 1.4)
		if extra == player.UserId then shakeUntil, shakePower = os.clock() + 0.4, 1 end
	elseif kind == "siren" then
		popup3D(pos + Vector3.new(0, 6, 0), "🚨 ТРЕВОГА!", Color3.fromRGB(255, 70, 70), 190, 3, 1.6)
		local l = fxPart({ Size = Vector3.new(0.5, 0.5, 0.5), Position = pos + Vector3.new(0, 4.6, 0), Transparency = 1 })
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 40, 40)
		light.Range = 40
		light.Brightness = 4
		light.Parent = l
		table.insert(sirenLights, { part = l, light = light, untilT = os.clock() + 6 })
		if (camera.CFrame.Position - pos).Magnitude < 120 then
			for k = 0, 5 do task.delay(k * 0.4, function() playSound(SND_PING, 0.5, (k % 2 == 0) and 1.6 or 1.2) end) end
		end
	elseif kind == "placed" then
		popup3D(pos + Vector3.new(0, 2.5, 0), "Поставлено!", Color3.fromRGB(150, 255, 150), 140, 2.5, 0.9)
		debrisBurst(pos + Vector3.new(0, 0.5, 0), Color3.fromRGB(150, 110, 70), 8, 10, 0.4)
		playSound(SND_TICK, 0.6, 0.9)
	end
end)
R.Grown.OnClientEvent:Connect(function(pos, cid, mut, first)
	local c = catalog.creatures[cid]
	if not c then return end
	local rar = catalog.rarities[c.rarity]
	local m = mut and catalog.mutations[mut]
	popup3D(pos + Vector3.new(0, 7, 0), (m and (m.name .. " ") or "") .. c.name .. "!", m and m.color or rar.color, 200, 4, 1.6)
	debrisBurst(pos + Vector3.new(0, 2, 0), c.color, 10, 14, 0.45)
	playSound(SND_PING, 0.6, 1 + c.rarity * 0.08)
	if first then
		showNote("📖 Новое в индексе: " .. c.name .. " (" .. rar.name .. ")", rar.color)
		confetti(40)
	end
	if m or c.rarity >= 5 then
		confetti(60)
		screenFlash(m and m.color or rar.color, 0.5, 0.6)
	end
end)
R.Sold.OnClientEvent:Connect(function(pos, v)
	popup3D(pos + Vector3.new(0, 4, 0), "+$" .. fmt(v), Color3.fromRGB(110, 255, 110), 190, 4, 1.2)
	debrisBurst(pos + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 210, 50), 12, 14, 0.5)
	playSound(SND_PING, 0.7, 1.5)
end)
R.Planted.OnClientEvent:Connect(function(pos, kind)
	popup3D(pos + Vector3.new(0, 3, 0), kind == "bed" and "Новая грядка!" or "Посажено! 🌱", Color3.fromRGB(150, 255, 130), 150, 3, 1)
	debrisBurst(pos + Vector3.new(0, 0.5, 0), Color3.fromRGB(120, 80, 50), 10, 10, 0.45)
	playSound(SND_TICK, 0.6, 0.8)
end)

---------------------------------------------------------------------
-- СВЕТЛЯЧКИ (ночью вокруг игрока)
---------------------------------------------------------------------
local FIREFLIES = {}
for k = 1, 36 do
	local p = fxPart({ Size = Vector3.new(0.35, 0.35, 0.35), Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Color3.fromRGB(220, 255, 120), Transparency = 1 })
	table.insert(FIREFLIES, { part = p, ph = k * 1.7, home = Vector3.new(math.random(-40, 40), math.random(2, 9), math.random(-40, 40)), alpha = 0 })
end

---------------------------------------------------------------------
-- ГЛАВНЫЙ ЦИКЛ АНИМАЦИЙ
---------------------------------------------------------------------
local promptTimer = 0
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local night = isNight()
	UI.clock.update(t)
	-- подсказки у грядок обновляются несколько раз в секунду
	promptTimer = promptTimer - dt
	if promptTimer <= 0 then
		promptTimer = 0.25
		for anchor, p in pairs(PROMPTS) do
			if anchor.Parent then updatePrompt(anchor, p) end
		end
	end
	-- существа подпрыгивают и оглядываются, радужные переливаются
	for _, m in ipairs(CollectionService:GetTagged("Creature")) do
		local base = m:GetAttribute("Base")
		if base then
			local ph = (base.Position.X + base.Position.Z) * 0.37
			local hop = math.abs(math.sin(t * 2.4 + ph))
			m:PivotTo(base * CFrame.new(0, hop * 0.45, 0) * CFrame.Angles(0, math.sin(t * 0.9 + ph) * 0.35, math.sin(t * 2.4 + ph) * 0.05))
			if m:GetAttribute("Rainbow") then
				for i, part in ipairs(m:GetChildren()) do
					if part:IsA("BasePart") and part.Name ~= "Eye" then part.Color = Color3.fromHSV((t * 0.25 + i * 0.03) % 1, 0.55, 1) end
				end
			end
		end
	end
	for _, m in ipairs(CollectionService:GetTagged("Sprout")) do
		local base = m:GetAttribute("Base")
		if base then
			local ph = (base.Position.X - base.Position.Z) * 0.29
			m:PivotTo(base * CFrame.Angles(math.sin(t * 2 + ph) * 0.07, 0, math.cos(t * 1.7 + ph) * 0.07))
		end
	end
	for _, m in ipairs(CollectionService:GetTagged("Spin")) do
		local axis = m:GetAttribute("Axis")
		if axis then m:PivotTo(axis * CFrame.Angles(t * 0.8, 0, 0)) end
	end
	-- светлячки
	local camPos = camera.CFrame.Position
	for _, f in ipairs(FIREFLIES) do
		f.alpha = math.clamp(f.alpha + (night and dt or -dt) * 0.5, 0, 1)
		local rel = f.home
		local center = Vector3.new(math.floor(camPos.X / 80) * 80, 0, math.floor(camPos.Z / 80) * 80)
		local pos = center + rel + Vector3.new(math.sin(t * 0.7 + f.ph) * 3, math.sin(t * 1.3 + f.ph) * 1.2, math.cos(t * 0.6 + f.ph) * 3)
		f.part.Position = pos
		local blink = 0.5 + 0.5 * math.sin(t * 3 + f.ph * 2)
		f.part.Transparency = 1 - f.alpha * (0.35 + blink * 0.65)
	end
	-- сирены мигают
	for k = #sirenLights, 1, -1 do
		local s = sirenLights[k]
		if t > s.untilT then
			s.part:Destroy()
			table.remove(sirenLights, k)
		else
			s.light.Brightness = (math.floor(t * 6) % 2 == 0) and 5 or 0.5
		end
	end
	-- тряска камеры
	if t < shakeUntil then
		local k = (shakeUntil - t) * shakePower
		camera.CFrame = camera.CFrame * CFrame.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0)
	end
	-- тревога мигает
	if ALERT.frame.Visible then
		ALERT.frame.Rotation = math.sin(t * 18) * 2
		if t > ALERT.untilT then
			ALERT.frame.Visible = false
			if not CARRY.on then vignette.Visible = false end
		end
	end
	-- «БЕГИ!!» пульсирует, края экрана дышат
	if CARRY.on or ALERT.frame.Visible then
		local pulse = 0.5 + 0.5 * math.sin(t * 8)
		for _, e in ipairs(vignetteEdges) do e.BackgroundTransparency = 0.15 + pulse * 0.35 end
		runScale.Scale = 1 + pulse * 0.06
		runBanner.Rotation = math.sin(t * 5) * 2
	end
	-- картинки в меню чуть покачиваются
	local spin = UI.artSpin
	for k = #spin, 1, -1 do
		local rec = spin[k]
		if not rec.vp.Parent then
			table.remove(spin, k)
		else
			local a = math.sin(t * 1.2 + rec.ph) * 0.45
			rec.cam.CFrame = CFrame.lookAt(rec.c + Vector3.new(math.sin(a) * rec.d, rec.h, -math.cos(a) * rec.d), rec.c)
		end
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
-- если персонаж появился заново, пока несёшь добычу — дорожка цепляется к новому
player.CharacterAdded:Connect(function()
	if CARRY.on then setCarry(false) end
end)
