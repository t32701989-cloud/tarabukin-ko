--[[
	«ЯЙЦЕЛОМ» — версия 15 (клиент: интерфейс, меню и все анимации)
	Куда положить: StarterPlayer → StarterPlayerScripts → LocalScript.

	Анимации:
	  • питомцы на базе прыгают и покачиваются, над ними всплывает «+$»
	  • питомец над головой подпрыгивает, пока ты бежишь
	  • яйца покачиваются, трясутся и сплющиваются от ударов, летят осколки
	  • разбитое яйцо: белое облако, скорлупа разлетается, вспышка
	  • Страж ходит, машет крыльями, рычит при пробуждении, трясёт камеру
	  • раскрытие: яйцо трясётся → вспышка → силуэт → растущий шанс → буквы → цвет + конфетти
	  • «БЕГИ!!»: пульсирующий баннер, полоса времени, красная виньетка, расширение обзора
	  • v6: кнопки Индекс / Магазин / Животные / Событие, меню магазина, индекс питомцев,
	    оттенок локации
	  • v14: новый HUD — объёмные кнопки с кантом и бликом, плашки статистики с подписью и «+N»,
	    бирка дохода, счётчики на кнопках, авто-удар с ореолом и клавишей F
	  • v15: ловля питомцев — дикие питомцы бегают по низине, сбегаются к приманке, их оглушают
	    оружием и ловят тросом: шкала силы броска (недолёт / ровно / трос рвётся), перетягивание,
	    верёвка-луч, звёздочки оглушения, магазин из трёх вкладок, чучела вместо беговых дорожек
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
for _, name in ipairs({ "Hit", "BuyPick", "EquipPick", "Drop", "Reveal", "Carry", "Notify", "EggHit", "EggBreak", "Gain", "Upgraded", "Built", "Lasso", "BuyRope", "EquipRope", "BuyBait", "SelectBait", "PetHit" }) do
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
HUD.pets.fill.Visible = true
-- доход в секунду: зелёная «бирка» справа от денег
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

-- большие кнопки внизу по центру: авто-удар и «бросить»
local function bigButton(parent, pos, size, color, icon, title)
	local root = Instance.new("TextButton")
	root.Text = ""
	root.AutoButtonColor = false
	root.BackgroundTransparency = 1
	root.Position = pos
	root.Size = size
	-- ореол: мягко пульсирует, когда кнопка включена
	local aura = Instance.new("Frame")
	aura.Size = UDim2.new(1, 18, 1.12, 18)
	aura.Position = UDim2.new(0, -9, 0, -9)
	aura.BackgroundColor3 = color
	aura.BackgroundTransparency = 1
	corner(aura, UDim.new(0.4, 0))
	aura.Parent = root
	local face, edge = HUD.chunky(root, color, UDim.new(0.3, 0), 0.12)
	local _, ic = iconBubble(face, icon, color:Lerp(Color3.new(0, 0, 0), 0.2), UDim2.new(0.76, 0, 0.76, 0), UDim2.new(0.035, 0, 0.12, 0))
	local titleL = label(face, { Size = UDim2.new(0.68, 0, 0.44, 0), Position = UDim2.new(0.28, 0, 0.1, 0), TextXAlignment = Enum.TextXAlignment.Left, Text = title, ZIndex = 5 })
	local subL = HUD.thin(label(face, { Size = UDim2.new(0.68, 0, 0.3, 0), Position = UDim2.new(0.28, 0, 0.58, 0), TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 5, TextColor3 = Color3.fromRGB(255, 240, 150) }))
	local _, shineGrad = HUD.sweeper(face, UDim.new(0.3, 0))
	local sc = HUD.press(root, face, 0.12, 1.05)
	root.Parent = parent
	local b = { root = root, face = face, edge = edge, title = titleL, sub = subL, shine = shineGrad, scale = sc, aura = aura, icon = ic }
	function b.setColor(c)
		TweenService:Create(face, TweenInfo.new(0.2), { BackgroundColor3 = c }):Play()
		TweenService:Create(edge, TweenInfo.new(0.2), { BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.5) }):Play()
		aura.BackgroundColor3 = c
	end
	return b
end
local GREEN, GRAY = Color3.fromRGB(70, 200, 80), Color3.fromRGB(110, 112, 140)
local auto = bigButton(gui, UDim2.new(0.39, 0, 0.855, 0), UDim2.new(0.22, 0, 0.095, 0), GRAY, "⚔", "АВТО-УДАР")
local drop = bigButton(gui, UDim2.new(0.4, 0, 0.72, 0), UDim2.new(0.2, 0, 0.09, 0), Color3.fromRGB(225, 60, 60), "✋", "БРОСИТЬ")
drop.sub.Text = "питомец убежит"
local autoBtn, dropBtn = auto.root, drop.root
dropBtn.Visible = false
-- переключатель на кнопке авто-удара: «ВЫКЛ» / «ВКЛ» и бегунок
local track = Instance.new("Frame")
track.Size = UDim2.new(0.25, 0, 0.36, 0)
track.Position = UDim2.new(0.71, 0, 0.56, 0)
track.BackgroundColor3 = Color3.fromRGB(60, 55, 78)
track.ZIndex = 5
corner(track)
outline(track, 2)
track.Parent = auto.face
auto.state = HUD.thin(label(track, { Text = "ВЫКЛ", Size = UDim2.new(0.56, 0, 0.7, 0), Position = UDim2.new(0.4, 0, 0.15, 0), ZIndex = 6 }), 1.5)
local knob = Instance.new("Frame")
knob.SizeConstraint = Enum.SizeConstraint.RelativeYY
knob.Size = UDim2.new(1, 0, 1, 0)
knob.BackgroundColor3 = Color3.new(1, 1, 1)
knob.ZIndex = 6
corner(knob)
outline(knob, 2)
vgrad(knob, Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 215))
knob.Parent = track
auto.sub.Text = "выключен"
auto.sub.Size = UDim2.new(0.42, 0, 0.3, 0)
-- подсказка клавиши на компьютере
if game:GetService("UserInputService").KeyboardEnabled then
	local key = Instance.new("Frame")
	key.SizeConstraint = Enum.SizeConstraint.RelativeYY
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Position = UDim2.new(1, -4, 0, 2)
	key.Size = UDim2.new(0.42, 0, 0.42, 0)
	key.BackgroundColor3 = Color3.fromRGB(40, 36, 62)
	key.ZIndex = 7
	corner(key, UDim.new(0.3, 0))
	outline(key, 2, Color3.fromRGB(235, 235, 245))
	HUD.thin(label(key, { Text = "F", Size = UDim2.new(0.7, 0, 0.7, 0), Position = UDim2.new(0.15, 0, 0.15, 0), ZIndex = 8 }), 1.5)
	key.Parent = auto.face
end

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
local power = stats:WaitForChild("Урон")    -- урон оружия
local speed = stats:WaitForChild("Сила")    -- сила броска троса
local lastMoney = money.Value
local shownMoney = money.Value
local function refreshStats()
	HUD.income.Text = "+$" .. fmt(player:GetAttribute("Income") or 0) .. "/с"
	HUD.power.value.Text = fmt(power.Value)
	HUD.speed.value.Text = fmt(speed.Value)
end
HUD.lastPower, HUD.lastSpeed = power.Value, speed.Value
money.Changed:Connect(function()
	local diff = money.Value - lastMoney
	if diff > 0 then
		bounce(HUD.money.scale, 1.06)
		bounce(HUD.incomeScale, 1.18)
		-- крупная прибыль (не обычный доход в секунду) — «+$N» у плашки
		if diff > (player:GetAttribute("Income") or 0) + 0.5 then HUD.gain(HUD.money, "+$" .. fmt(diff)) end
	end
	lastMoney = money.Value
	refreshStats()
end)
power.Changed:Connect(function()
	bounce(HUD.power.scale, 1.2)
	if power.Value > HUD.lastPower then HUD.gain(HUD.power, "+" .. fmt(power.Value - HUD.lastPower)) end
	HUD.lastPower = power.Value
	refreshStats()
end)
speed.Changed:Connect(function()
	bounce(HUD.speed.scale, 1.1)
	if speed.Value > HUD.lastSpeed then HUD.gain(HUD.speed, "+" .. fmt(speed.Value - HUD.lastSpeed)) end
	HUD.lastSpeed = speed.Value
	refreshStats()
end)
player:GetAttributeChangedSignal("Income"):Connect(refreshStats)
local function refreshPets()
	local n, slots = player:GetAttribute("PetCount") or 0, player:GetAttribute("Slots") or 8
	local p = HUD.pets
	p.value.Text = n .. " / " .. slots
	-- полоска заполнения: сколько мест на базе занято; когда всё занято — краснеет
	TweenService:Create(p.fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.new(math.clamp(n / math.max(1, slots), 0, 1), 0, 1, 0) }):Play()
	p.fill.BackgroundColor3 = (n >= slots) and Color3.fromRGB(255, 70, 70) or p.accent
	bounce(p.scale, 1.12)
	p.sweep(0.5)
end
player:GetAttributeChangedSignal("PetCount"):Connect(refreshPets)
player:GetAttributeChangedSignal("Slots"):Connect(refreshPets)
refreshPets()
refreshStats()
HUD.money.value.Text = "$" .. fmt(money.Value)

dropBtn.MouseButton1Click:Connect(function() R.Drop:FireServer() end)

---------------------------------------------------------------------
-- УДАРЫ ОРУЖИЕМ
---------------------------------------------------------------------
local function swing(fromAuto)
	local char = player.Character
	local tool = char and char:FindFirstChild("Оружие")
	-- авто-удар бьёт, только когда в руках оружие (трос и приманку не трогает)
	if fromAuto and not tool then return end
	R.Hit:FireServer()
	if tool then
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
	end
end
local hooked = {}
local function hookTool(tool)
	if tool:IsA("Tool") and tool.Name == "Оружие" and not hooked[tool] then
		hooked[tool] = true
		tool.Activated:Connect(function() swing(false) end)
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
local function setAuto(on)
	autoOn = on
	auto.sub.Text = autoOn and "включён" or "выключен"
	auto.state.Text = autoOn and "ВКЛ" or "ВЫКЛ"
	auto.state.Position = autoOn and UDim2.new(0.06, 0, 0.15, 0) or UDim2.new(0.4, 0, 0.15, 0)
	auto.setColor(autoOn and Color3.fromRGB(255, 165, 25) or GRAY)
	TweenService:Create(knob, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Position = autoOn and UDim2.new(1, -knob.AbsoluteSize.X, 0, 0) or UDim2.new(0, 0, 0, 0) }):Play()
	TweenService:Create(track, TweenInfo.new(0.2), { BackgroundColor3 = autoOn and Color3.fromRGB(80, 230, 100) or Color3.fromRGB(60, 55, 78) }):Play()
	bounce(auto.scale, autoOn and 1.15 or 0.9)
	if not autoOn then auto.icon.Rotation = 0 end
end
autoBtn.MouseButton1Click:Connect(function() setAuto(not autoOn) end)
-- клавиша F тоже включает авто-удар (кроме набора текста в чате)
game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.F then setAuto(not autoOn) end
end)
task.spawn(function()
	while true do
		task.wait(0.35)
		if autoOn then swing(true) end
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
local guard = { legs = {}, wings = {}, headParts = {}, bodyParts = {}, tail = {}, phase = 0, roar = -10, wasChasing = false }
do
	local dark = Color3.fromRGB(62, 36, 92)
	local mid = Color3.fromRGB(92, 56, 130)
	local glow = Color3.fromRGB(160, 80, 240)
	local bone = Color3.fromRGB(240, 230, 210)
	local function gp(size, color, material, transparency)
		local p = fxPart({ Size = size, Color = color, Material = material or Enum.Material.SmoothPlastic, CFrame = CFrame.new(0, -500, 0) })
		p.Transparency = transparency or 0
		return p
	end
	local function add(list, size, color, off, material, transparency)
		local p = gp(size, color, material, transparency)
		table.insert(list, { p = p, off = off })
		return p
	end
	local B, H = guard.bodyParts, guard.headParts
	-- тело: туловище, светящийся хребет, светлое брюхо, шипы на спине, шея
	add(B, Vector3.new(9, 6, 11), dark, CFrame.new())
	add(B, Vector3.new(6.6, 0.6, 8.6), Color3.fromRGB(170, 140, 200), CFrame.new(0, -3.1, -0.4))
	add(B, Vector3.new(3, 0.8, 9.4), glow, CFrame.new(0, 3.05, 0), Enum.Material.Neon)
	for k = 0, 3 do
		local s = 2 - k * 0.3
		add(B, Vector3.new(s, s, s), glow, CFrame.new(0, 3.6, -3.6 + k * 2.6) * CFrame.Angles(math.rad(45), 0, 0), Enum.Material.Neon)
	end
	add(B, Vector3.new(5, 4.5, 4.5), dark, CFrame.new(0, 2.2, -5.8) * CFrame.Angles(math.rad(-25), 0, 0))
	-- голова: морда, зубы, ноздри, жёлтые глаза со зрачком-щёлкой, злые брови, рога
	add(H, Vector3.new(7, 5.6, 6), dark, CFrame.new())
	add(H, Vector3.new(5.4, 2.6, 3.4), mid, CFrame.new(0, -1.3, -4.1))
	for k = -2, 2 do
		add(H, Vector3.new(0.6, 0.9, 0.6), bone, CFrame.new(k * 1.05, -3.0, -5.3) * CFrame.Angles(0, math.rad(45), 0))
	end
	for _, nx in ipairs({ -1, 1 }) do
		add(H, Vector3.new(0.6, 0.45, 0.2), Color3.fromRGB(25, 10, 30), CFrame.new(nx * 1.1, -0.45, -5.82))
	end
	local pupils = {}
	for _, side in ipairs({ -1, 1 }) do
		add(H, Vector3.new(2, 1.4, 0.3), Color3.fromRGB(255, 215, 60), CFrame.new(side * 1.8, 1.0, -3.05), Enum.Material.Neon)
		table.insert(pupils, add(H, Vector3.new(0.45, 1.2, 0.35), Color3.fromRGB(220, 20, 30), CFrame.new(side * 1.75, 1.0, -3.12), Enum.Material.Neon))
		add(H, Vector3.new(2.6, 0.6, 0.6), Color3.fromRGB(35, 15, 50), CFrame.new(side * 1.8, 2.05, -3.1) * CFrame.Angles(0, 0, side * 0.38))
		add(H, Vector3.new(1.4, 3.2, 1.4), bone, CFrame.new(side * 2.6, 3.8, 0.6) * CFrame.Angles(math.rad(-20), 0, -side * 0.45))
		add(H, Vector3.new(0.9, 2.4, 0.9), bone, CFrame.new(side * 3.6, 5.7, 1.5) * CFrame.Angles(math.rad(-45), 0, -side * 0.75))
		add(H, Vector3.new(0.4, 1.6, 1.4), mid, CFrame.new(side * 3.7, 1.2, 0.6) * CFrame.Angles(0, 0, -side * 0.6))
	end
	guard.jaw = gp(Vector3.new(5, 1, 3.2), dark)
	guard.jawTeeth = {}
	for k = -1, 1, 2 do table.insert(guard.jawTeeth, gp(Vector3.new(0.6, 0.8, 0.6), bone)) end
	guard.eyes = pupils
	local eyeLight = Instance.new("PointLight")
	eyeLight.Color = Color3.fromRGB(255, 60, 40)
	eyeLight.Range = 16
	eyeLight.Brightness = 0
	eyeLight.Parent = pupils[1]
	guard.eyeLight = eyeLight
	-- ноги с ступнями и когтями
	for _, lx in ipairs({ -3, 3 }) do
		for _, lz in ipairs({ -3, 5 }) do
			local sign = ((lx < 0) == (lz < 0)) and 1 or -1
			local leg = { parts = {}, hip = CFrame.new(lx, 4, lz), sign = sign }
			add(leg.parts, Vector3.new(2.8, 4.2, 2.8), dark, CFrame.new())
			add(leg.parts, Vector3.new(3.2, 1, 3.8), mid, CFrame.new(0, -1.9, -0.4))
			for k = -1, 1 do
				add(leg.parts, Vector3.new(0.55, 0.6, 0.8), bone, CFrame.new(k * 1, -2.05, -2.6))
			end
			table.insert(guard.legs, leg)
		end
	end
	-- крылья: кость, перепонка, «пальцы»
	for _, side in ipairs({ -1, 1 }) do
		local w = { parts = {}, side = side }
		add(w.parts, Vector3.new(0.7, 7.5, 0.7), dark, CFrame.new(0, 3.7, -3.2))
		add(w.parts, Vector3.new(0.3, 6.6, 7.4), glow, CFrame.new(0, 3.4, 0.4), Enum.Material.Neon, 0.25)
		add(w.parts, Vector3.new(0.45, 6.6, 0.45), dark, CFrame.new(0, 3.3, 0.6) * CFrame.Angles(math.rad(20), 0, 0))
		add(w.parts, Vector3.new(0.45, 6, 0.45), dark, CFrame.new(0, 3, 3.4) * CFrame.Angles(math.rad(35), 0, 0))
		table.insert(guard.wings, w)
	end
	-- хвост из сегментов с шипом на конце
	for k = 1, 4 do
		local s = 3.2 - k * 0.55
		table.insert(guard.tail, { p = gp(Vector3.new(s, s, 3), dark), len = 2.7 })
	end
	guard.tailTip = gp(Vector3.new(1.4, 1.4, 1.4), glow, Enum.Material.Neon)
	-- надпись над головой
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.new(0, 160, 0, 60)
	tag.StudsOffset = Vector3.new(0, 8, 0)
	tag.MaxDistance = 200
	tag.LightInfluence = 0
	tag.Parent = H[1].p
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
	local breathe = 1 + math.sin(t * 2.2) * 0.02
	local roarK = math.clamp(1 - (t - guard.roar) / 1.0, 0, 1)
	local headTilt = -0.5 * math.sin(roarK * math.pi)
	if chasing then headTilt = headTilt + math.sin(guard.phase * 2) * 0.06 end
	local lean = chasing and moving and 0.12 or 0

	local base = guard.cf
	local bodyCF = base * CFrame.new(0, 7 + bob, 1) * CFrame.Angles(lean, 0, math.sin(guard.phase) * 0.04)
	for _, bp in ipairs(guard.bodyParts) do bp.p.CFrame = bodyCF * bp.off end
	local headCF = base * CFrame.new(0, 10.4 + bob * 1.2 - lean * 4, -7) * CFrame.Angles(headTilt, math.sin(t * 0.7) * (chasing and 0 or 0.25), 0)
	for _, hp in ipairs(guard.headParts) do hp.p.CFrame = headCF * hp.off end
	-- пасть: приоткрыта в погоне, широко раскрыта при рыке
	local jawOpen = 0.1 + (chasing and 0.25 + math.abs(math.sin(t * 6)) * 0.15 or 0) + roarK * 0.6
	local jawCF = headCF * CFrame.new(0, -2.7, -2.6) * CFrame.Angles(jawOpen, 0, 0) * CFrame.new(0, -0.4, -1.5)
	guard.jaw.CFrame = jawCF
	guard.jawTeeth[1].CFrame = jawCF * CFrame.new(-1.6, 0.8, -1.2)
	guard.jawTeeth[2].CFrame = jawCF * CFrame.new(1.6, 0.8, -1.2)
	for _, leg in ipairs(guard.legs) do
		local legCF = base * leg.hip * CFrame.new(0, bob * 0.3, 0) * CFrame.Angles(swing * leg.sign, 0, 0) * CFrame.new(0, -2, 0)
		for _, lp in ipairs(leg.parts) do lp.p.CFrame = legCF * lp.off end
	end
	local flap = math.sin(t * (chasing and 12 or 2.5)) * (chasing and 0.55 or 0.15)
	for _, w in ipairs(guard.wings) do
		local wingCF = bodyCF * CFrame.new(w.side * 4.4, 2 * breathe, 1) * CFrame.Angles(0, 0, -w.side * (0.7 + flap))
		for _, wp in ipairs(w.parts) do wp.p.CFrame = wingCF * wp.off end
	end
	local cf = bodyCF * CFrame.new(0, 0.8, 5.4)
	for i, seg in ipairs(guard.tail) do
		cf = cf * CFrame.Angles(math.rad(-7), math.sin(t * (chasing and 9 or 2.5) - i * 0.7) * 0.28, 0) * CFrame.new(0, 0, seg.len / 2)
		seg.p.CFrame = cf
		cf = cf * CFrame.new(0, 0, seg.len / 2)
	end
	guard.tailTip.CFrame = cf * CFrame.new(0, 0, 0.6) * CFrame.Angles(math.rad(45), 0, math.rad(45))
	guard.eyeLight.Brightness = chasing and (2 + math.sin(t * 10)) or 0.4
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
-- питомцы на базе сами гуляют: идут к случайной точке, останавливаются, оглядываются, подпрыгивают
local function trackDisplay(model)
	if not model:IsA("Model") then return end
	task.wait()
	local pivot = model:GetPivot()
	local parts = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			table.insert(parts, { p = part, off = pivot:ToObjectSpace(part.CFrame), kind = part.Name, swing = part:GetAttribute("Swing") or 0, h = part.Size.Y })
		end
	end
	local seed = model:GetAttribute("Seed") or 1
	local _, yaw = pivot:ToOrientation()
	displayAnim[model] = {
		pos = Vector3.new(pivot.X, 0, pivot.Z), y = pivot.Y, yaw = yaw, parts = parts,
		home = model:GetAttribute("Home") or pivot.Position, hx = model:GetAttribute("HalfX") or 6, hz = model:GetAttribute("HalfZ") or 6,
		scale = model:GetAttribute("Scale") or 1, seed = seed, phase = seed, wait = math.random() * 2, target = nil,
		jump = 0, look = 0,
	}
end
for _, m in ipairs(displays:GetChildren()) do task.spawn(trackDisplay, m) end
displays.ChildAdded:Connect(trackDisplay)
displays.ChildRemoved:Connect(function(m) displayAnim[m] = nil end)

local function updateRoamer(model, a, dt, t)
	local moving = false
	if a.wait > 0 then
		a.wait = a.wait - dt
		if a.wait <= 0 then
			a.target = Vector3.new(a.home.X + (math.random() * 2 - 1) * a.hx, 0, a.home.Z + (math.random() * 2 - 1) * a.hz)
		end
		if math.random() < dt * 0.4 and a.jump <= 0 then a.jump = 1 end   -- иногда радостно подпрыгивает
	elseif a.target then
		local delta = a.target - a.pos
		local dist = delta.Magnitude
		if dist < 0.5 then
			a.target = nil
			a.wait = 1 + math.random() * 3
		else
			local dir = delta.Unit
			local speed = 5 * a.scale
			a.pos = a.pos + dir * math.min(dist, speed * dt)
			local want = math.atan2(-dir.X, -dir.Z)
			local diff = (want - a.yaw + math.pi) % (math.pi * 2) - math.pi
			a.yaw = a.yaw + diff * math.min(1, dt * 8)
			a.phase = a.phase + dt * 12
			moving = true
		end
	else
		a.wait = 0.5
	end
	a.jump = math.max(0, a.jump - dt * 1.8)
	local hop = moving and math.abs(math.sin(a.phase)) * 0.35 * a.scale or 0
	local jumpY = math.sin(a.jump * math.pi) * 2.2 * a.scale
	local squash = (a.jump > 0.85) and 0.12 or 0
	local tilt = moving and math.sin(a.phase) * 0.06 or 0
	local headTurn = moving and 0 or math.sin(t * 0.8 + a.seed) * 0.35
	local pivot = CFrame.new(a.pos.X, a.y + hop + jumpY - squash, a.pos.Z) * CFrame.Angles(0, a.yaw + headTurn * 0.3, tilt)
	local legSwing = moving and math.sin(a.phase) * 0.7 or 0
	local wag = math.sin(t * (moving and 14 or 6) + a.seed) * 0.5
	for _, info in ipairs(a.parts) do
		if info.kind == "Leg" then
			local half = info.h / 2
			info.p.CFrame = pivot * info.off * CFrame.new(0, half, 0) * CFrame.Angles(legSwing * info.swing, 0, 0) * CFrame.new(0, -half, 0)
		elseif info.kind == "Tail" then
			info.p.CFrame = pivot * info.off * CFrame.Angles(0, wag, 0)
		else
			info.p.CFrame = pivot * info.off
		end
	end
	a.worldPos = pivot.Position
end

-- «+$» над своими питомцами каждую секунду
task.spawn(function()
	while true do
		task.wait(1)
		for model, a in pairs(displayAnim) do
			if model.Parent and model:GetAttribute("Owner") == player.UserId then
				local p = a.worldPos or (a.pos + Vector3.new(0, a.y, 0))
				popup3D(p + Vector3.new(0, 3 * a.scale, 0), "+$" .. fmt(model:GetAttribute("Income") or 0), Color3.fromRGB(120, 255, 120), 100, 3.5, 1)
			end
		end
	end
end)

---------------------------------------------------------------------
-- ЧУЧЕЛА: качаются от попадания троса, «+N Сила»
---------------------------------------------------------------------
local CollectionService = game:GetService("CollectionService")
R.Gain.OnClientEvent:Connect(function(amount)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local big = amount >= 10
		popup3D(root.Position + Vector3.new((math.random() - 0.5) * 2, 3, 0), "+" .. amount .. " 💪 Сила",
			big and Color3.fromRGB(120, 230, 255) or Color3.fromRGB(255, 225, 80), big and 150 or 120, 4, 1)
	end
end)

-- покупка места на базе: салют из искр
R.Built.OnClientEvent:Connect(function(pos)
	for k = 1, 3 do
		task.delay(k * 0.12, function()
			debrisBurst(pos + Vector3.new(0, 3, 0), ({ Color3.fromRGB(255, 220, 60), Color3.fromRGB(120, 255, 140), Color3.fromRGB(120, 200, 255) })[k], 12, 30, 0.6)
		end)
	end
	popup3D(pos + Vector3.new(0, 6, 0), "КУПЛЕНО!", Color3.fromRGB(120, 255, 140), 200, 5, 1.3)
	playSound(SND_PING, 0.6, 1.1)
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
-- та же 3D-модель меча, что и на сервере (для витрины в меню магазина)
local buildWeapon
do
	local function C(r, g, b) return Color3.fromRGB(r, g, b) end
	-- 3D-модель меча: рукоять с обмоткой и навершием, крестовина, клинок с долом и острым концом,
	-- у дорогих — камни и частицы. Рукоять вдоль Z, клинок на -Z.
	local RAINBOW = { C(255, 70, 70), C(255, 160, 40), C(255, 230, 60), C(80, 230, 100), C(60, 170, 255), C(150, 90, 255) }
	local PICK_LAYOUT = {
		{ "Handle", Vector3.new(0.36, 0.36, 1.7), CFrame.new(), "handle" },
		{ "Grip", Vector3.new(0.44, 0.44, 0.18), CFrame.new(0, 0, 0.5), "grip" },
		{ "Grip", Vector3.new(0.44, 0.44, 0.18), CFrame.new(0, 0, 0.05), "grip" },
		{ "Grip", Vector3.new(0.44, 0.44, 0.18), CFrame.new(0, 0, -0.4), "grip" },
		{ "Pommel", Vector3.new(0.62, 0.62, 0.62), CFrame.new(0, 0, 1.05), "metal", Enum.PartType.Ball },
		{ "Guard", Vector3.new(2.3, 0.42, 0.46), CFrame.new(0, 0, -1.0), "metal" },
		{ "GuardEnd", Vector3.new(0.58, 0.58, 0.58), CFrame.new(1.2, 0, -1.0), "metal", Enum.PartType.Ball },
		{ "GuardEnd", Vector3.new(0.58, 0.58, 0.58), CFrame.new(-1.2, 0, -1.0), "metal", Enum.PartType.Ball },
		{ "Blade", Vector3.new(0.72, 0.2, 4.2), CFrame.new(0, 0, -3.3), "head" },
		{ "BladeEdge", Vector3.new(0.14, 0.22, 4.1), CFrame.new(0.37, 0, -3.3), "tip" },
		{ "BladeEdge", Vector3.new(0.14, 0.22, 4.1), CFrame.new(-0.37, 0, -3.3), "tip" },
		{ "Fuller", Vector3.new(0.14, 0.24, 3.1), CFrame.new(0, 0, -2.95), "metal" },
		{ "BladeTip", Vector3.new(0.6, 0.2, 0.6), CFrame.new(0, 0, -5.38) * CFrame.Angles(0, math.rad(45), 0), "tip" },
		{ "Gem", Vector3.new(0.4, 0.4, 0.4), CFrame.new(0, 0.12, -1.0), "gem", Enum.PartType.Ball },
		{ "Gem", Vector3.new(0.34, 0.34, 0.34), CFrame.new(0, 0, 1.38), "gem", Enum.PartType.Ball },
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
	buildWeapon = function(pick, cf, scale, parent, anchored, handle)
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
				if item[1] == "Blade" then center = p end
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

end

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

R.Reveal.OnClientEvent:Connect(function(def, chance, rarityName, rarityColor, newBest, incomeStr, eggColor, firstTime)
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
	bestText.Text = newBest and "НОВЫЙ РЕКОРД!" or "НОВЫЙ В ИНДЕКСЕ!"
	bestText.Visible = newBest or firstTime == true
	if bestText.Visible then bounce(bestScale, 2.5) end
	confetti(60, 30)
	playSound(SND_PING, 0.8, 1)

	task.wait(1.15)
	overlay.Visible = false
	revealing = false
	if revealModel then revealModel:Destroy() revealModel = nil end
end)

---------------------------------------------------------------------
-- НОВЫЙ ИНТЕРФЕЙС v6: боковые кнопки, подсказка, меню (магазин, индекс, животные, событие),
-- оттенок локации, стрелка у входа
---------------------------------------------------------------------
local UI = {}
do

	-- каталог с сервера
	local catalog = game:GetService("HttpService"):JSONDecode(remotes:WaitForChild("Catalog").Value)
	local function c3(v) return Color3.fromRGB(v[1], v[2], v[3]) end
	for _, egg in ipairs(catalog.eggs) do
		egg.color = c3(egg.color)
		for _, pet in ipairs(egg.pets) do
			pet.body = c3(pet.body)
			pet.accent = c3(pet.accent)
		end
	end
	for _, pick in ipairs(catalog.picks) do
		pick.color = c3(pick.color)
		local ok, m = pcall(function() return Enum.Material[pick.mat] end)
		pick.mat = ok and m or Enum.Material.SmoothPlastic
	end
	for _, rope in ipairs(catalog.ropes or {}) do rope.color = c3(rope.color) end
	for _, bait in ipairs(catalog.baits or {}) do bait.color = c3(bait.color) end
	for _, b in ipairs(catalog.biomes) do
		b.color = c3(b.color)
		b.top = c3(b.top)
	end
	for _, r in ipairs(catalog.rarities) do r.color = c3(r.color) end
	UI.catalog = catalog

	local function biomeLeft()
		return math.max(0, (workspace:GetAttribute("BiomeEnds") or 0) - workspace:GetServerTimeNow())
	end
	local function mmss(s)
		s = math.floor(s)
		return string.format("%d:%02d", math.floor(s / 60), s % 60)
	end
	local function csvSet(attr)
		local set = {}
		for item in string.gmatch(player:GetAttribute(attr) or "", "[^,]+") do set[item] = true end
		return set
	end

	-------------------------------------------------------------------
	-- кнопки меню (v14): квадратные справа, широкие слева — объёмные, с кантом, бликом и лентой-подписью
	-------------------------------------------------------------------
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
		-- тень под значком
		local shadow = Instance.new("Frame")
		shadow.AnchorPoint = Vector2.new(0.5, 0.5)
		shadow.Position = UDim2.new(0.5, 0, 0.66, 0)
		shadow.Size = UDim2.new(0.46, 0, 0.08, 0)
		shadow.BackgroundColor3 = Color3.new(0, 0, 0)
		shadow.BackgroundTransparency = 0.7
		shadow.ZIndex = 3
		corner(shadow)
		shadow.Parent = face
		-- лента с подписью поверх нижнего края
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
		-- значок покачивается и подпрыгивает, тень под ним сжимается; раз в несколько секунд — блик
		local phase = pos.Y.Scale * 9 + anchorX * 2
		local nextSweep = os.clock() + phase % 3
		RunService.RenderStepped:Connect(function()
			local t = os.clock() + phase
			local hop = math.abs(math.sin(t * 2.2))
			ic.Rotation = math.sin(t * 2.2) * 7
			ic.Position = UDim2.new(0.13, 0, 0.08 - hop * 0.06, 0)
			shadow.Size = UDim2.new(0.46 - hop * 0.12, 0, 0.08, 0)
			if os.clock() > nextSweep then
				nextSweep = os.clock() + 4.5
				sweep(0.8)
			end
		end)
		b.Parent = gui
		return b, face
	end
	-- широкие кнопки слева: круглый значок выступает за край, крупное название и строчка-пояснение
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
	-- круглая метка над кнопкой (таймер локации, число питомцев)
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
	local shopBtn, shopSub = wideButton(UDim2.new(0.02, 0, 0.36, 0), "🛒", "Магазин", Color3.fromRGB(255, 165, 30), "оружие, тросы")
	local indexBtn, indexSub = wideButton(UDim2.new(0.02, 0, 0.46, 0), "📖", "Индекс", Color3.fromRGB(60, 140, 255), "")
	-- квадратные значки справа: яйцо (событие и таймер локации) и лапка (питомцы)
	local eventBtn, eventFace = sideButton(1, UDim2.new(0.985, 0, 0.34, 0), "🥚", "Яйца", Color3.fromRGB(150, 90, 255))
	local petsBtn, petsFace = sideButton(1, UDim2.new(0.985, 0, 0.49, 0), "🐾", "Питомцы", Color3.fromRGB(255, 105, 170))
	-- таймер смены локации на кнопке «Яйца», число питомцев на кнопке «Питомцы»
	local badge, badgeText = topBadge(eventFace, Color3.fromRGB(235, 50, 60), "5:00")
	local petBadge, petBadgeText = topBadge(petsFace, Color3.fromRGB(70, 150, 255), "0/8", 0.8)
	local function refreshPetBadge()
		local n, slots = player:GetAttribute("PetCount") or 0, player:GetAttribute("Slots") or 8
		petBadgeText.Text = n .. "/" .. slots
		petBadge.BackgroundColor3 = (n >= slots) and Color3.fromRGB(235, 50, 60) or Color3.fromRGB(70, 150, 255)
	end
	player:GetAttributeChangedSignal("PetCount"):Connect(refreshPetBadge)
	player:GetAttributeChangedSignal("Slots"):Connect(refreshPetBadge)
	refreshPetBadge()
	-- на «Индексе» — сколько питомцев уже найдено
	local function refreshFound()
		local total, found = 0, 0
		for _, egg in ipairs(catalog.eggs) do total = total + #egg.pets end
		for _ in pairs(csvSet("Found")) do found = found + 1 end
		indexSub.Text = "найдено " .. found .. " / " .. total
	end
	player:GetAttributeChangedSignal("Found"):Connect(refreshFound)
	refreshFound()
	-- кружок «можно купить» на кнопке магазина
	local shopDot = Instance.new("Frame")
	shopDot.AnchorPoint = Vector2.new(0.5, 0.5)
	shopDot.Position = UDim2.new(0.97, 0, 0.04, 0)
	shopDot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	shopDot.Size = UDim2.new(0.4, 0, 0.4, 0)
	shopDot.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
	shopDot.ZIndex = 8
	shopDot.Visible = false
	corner(shopDot)
	outline(shopDot, 3)
	vgrad(shopDot, Color3.new(1, 1, 1), Color3.fromRGB(180, 170, 170))
	label(shopDot, { Text = "!", Size = UDim2.new(1, 0, 0.8, 0), Position = UDim2.new(0, 0, 0.1, 0), ZIndex = 9 })
	shopDot.Parent = shopBtn

	-------------------------------------------------------------------
	-- подсказка сверху по центру («Ударьте по яйцу!»)
	-------------------------------------------------------------------
	local hint = Instance.new("Frame")
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.new(0.5, 0, 0.025, 0)
	hint.Size = UDim2.new(0.3, 0, 0.058, 0)
	hint.BackgroundColor3 = Color3.fromRGB(25, 22, 40)
	hint.BackgroundTransparency = 0.25
	corner(hint, UDim.new(0.3, 0))
	outline(hint, 2, Color3.fromRGB(255, 255, 255)).Transparency = 0.6
	local hintText = label(hint, { Size = UDim2.new(0.92, 0, 0.7, 0), Position = UDim2.new(0.04, 0, 0.15, 0), Text = "" })
	hint.Parent = gui
	local hintScale = withScale(hint)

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
	win.Size = UDim2.new(0.62, 0, 0.7, 0)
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
	local headGrad = vgrad(head, Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	head.Parent = win
	local headTitle = label(head, { Size = UDim2.new(0.7, 0, 0.7, 0), Position = UDim2.new(0.15, 0, 0.15, 0), Text = "", ZIndex = 23 })
	-- светлый кант у окна, глянец и блик на шапке (в стиле кнопок)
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

	local current = nil
	local refreshers = {}
	local popIndex, menuToken = 0, 0
	local function clearBody()
		popIndex = 0
		for _, c in ipairs(body:GetChildren()) do c:Destroy() end
	end
	-- закрытие: окно сжимается, фон гаснет
	local function closeMenu()
		current = nil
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
	local function openMenu(kind, title, color, subtitle)
		clearBody()
		current = kind
		headTitle.Text = title
		head.BackgroundColor3 = color
		sub.Text = subtitle or ""
		menuToken = menuToken + 1
		-- открытие: фон темнеет, окно выпрыгивает снизу с «пружинкой»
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

	local function panel(parent, props, color)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = color or Color3.fromRGB(60, 54, 95)
		f.ZIndex = 23
		for k, v in pairs(props) do f[k] = v end
		corner(f, UDim.new(0.08, 0))
		outline(f, 3)
		vgrad(f, Color3.new(1, 1, 1), Color3.fromRGB(180, 180, 200))
		-- карточки появляются по очереди
		local ps = Instance.new("UIScale")
		ps.Scale = 0
		ps.Parent = f
		TweenService:Create(ps, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, math.min(popIndex, 14) * 0.03), { Scale = 1 }):Play()
		popIndex = popIndex + 1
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

	-- вьюпорт с 3D-моделью меча (та же модель, что в руках и на витрине)
	local function pickIcon(parent, pick, locked)
		local vp = Instance.new("ViewportFrame")
		vp.BackgroundTransparency = 1
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.ZIndex = 24
		vp.Ambient = Color3.fromRGB(190, 190, 205)
		vp.LightColor = Color3.new(1, 1, 1)
		vp.LightDirection = Vector3.new(-0.5, -1, -0.4)
		vp.Parent = parent
		local m = Instance.new("Model")
		buildWeapon(pick, CFrame.Angles(math.rad(-42), 0, 0), 1, m, true)
		if locked then
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Color = Color3.fromRGB(20, 18, 32)
					p.Material = Enum.Material.SmoothPlastic
				end
			end
		end
		m.Parent = vp
		local cam = Instance.new("Camera")
		cam.FieldOfView = 42
		cam.CFrame = CFrame.lookAt(Vector3.new(9, 0.6, -0.3), Vector3.new(0, 0.3, -0.3))
		cam.Parent = vp
		vp.CurrentCamera = cam
		return vp
	end

	-- вьюпорт с моделью питомца (для индекса и списка животных)
	local function petViewport(parent, def, hidden)
		local vp = Instance.new("ViewportFrame")
		vp.BackgroundTransparency = 1
		vp.Size = UDim2.new(1, 0, 0.62, 0)
		vp.ZIndex = 24
		vp.Ambient = Color3.fromRGB(200, 200, 210)
		vp.LightColor = Color3.new(1, 1, 1)
		vp.LightDirection = Vector3.new(-0.4, -1, 0.6)
		vp.Parent = parent
		local model = buildPet(def, 1)
		if hidden then
			for _, p in ipairs(model:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Color = Color3.fromRGB(15, 12, 25)
					p.Material = Enum.Material.SmoothPlastic
				end
			end
		end
		model:PivotTo(CFrame.Angles(0, math.rad(200), 0))
		model.Parent = vp
		local cam = Instance.new("Camera")
		cam.FieldOfView = 40
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 2.2, -8.5), Vector3.new(0, 0.7, 0))
		cam.Parent = vp
		vp.CurrentCamera = cam
		return vp
	end

	-------------------------------------------------------------------
	-- МАГАЗИН (v15): три вкладки — оружие, тросы, приманки. У каждого из трёх продавцов
	-- открывается своя вкладка, но переключаться можно прямо в окне.
	-------------------------------------------------------------------
	local SHOP_TABS = {
		{ id = "weapon", icon = "⚔", name = "ОРУЖИЕ", color = Color3.fromRGB(255, 165, 30), sub = "Оружием оглушаешь питомцев и бьёшь яйца. Урон = урон оружия. Покупается по порядку." },
		{ id = "rope", icon = "🪢", name = "ТРОСЫ", color = Color3.fromRGB(70, 160, 255), sub = "Прочность троса — сколько силы броска он выдержит. Бросишь сильнее — трос порвётся!" },
		{ id = "bait", icon = "🥕", name = "ПРИМАНКИ", color = Color3.fromRGB(90, 200, 80), sub = "Положи приманку в низине — прибегут питомцы. Чем дороже приманка, тем больше удача." },
	}
	local shopTab = "weapon"
	-- круглая «монетка» со значком товара (для тросов и приманок)
	local function itemIcon(parent, icon, color, locked)
		local f = Instance.new("Frame")
		f.SizeConstraint = Enum.SizeConstraint.RelativeXX
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.new(0.5, 0, 0.25, 0)
		f.Size = UDim2.new(0.62, 0, 0.62, 0)
		f.BackgroundColor3 = locked and Color3.fromRGB(30, 26, 45) or color
		f.ZIndex = 24
		corner(f)
		outline(f, 3, Color3.new(1, 1, 1))
		vgrad(f, Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 175))
		f.Parent = parent
		local l = label(f, { Text = locked and "🔒" or icon, Size = UDim2.new(0.7, 0, 0.7, 0), Position = UDim2.new(0.15, 0, 0.15, 0), ZIndex = 25 })
		return f, l
	end
	local function priceButton(card, price, onBuy, text)
		local can = money.Value >= price
		local btn = smallButton(card, text or ("$" .. fmt(price)), can and Color3.fromRGB(70, 200, 80) or Color3.fromRGB(200, 70, 70), UDim2.new(0.08, 0, 0.77, 0), UDim2.new(0.84, 0, 0.18, 0))
		btn.MouseButton1Click:Connect(function()
			if money.Value >= price then onBuy() else showNote("Не хватает денег: нужно $" .. fmt(price), Color3.fromRGB(255, 90, 90)) end
		end)
		return btn
	end
	local function cardButton(card, text, color, onClick)
		local btn = smallButton(card, text, color, UDim2.new(0.08, 0, 0.77, 0), UDim2.new(0.84, 0, 0.18, 0))
		if onClick then btn.MouseButton1Click:Connect(onClick) end
		return btn
	end
	local function cardText(card, text, y, h, color)
		return label(card, { Text = text, Size = UDim2.new(0.92, 0, h, 0), Position = UDim2.new(0.04, 0, y, 0), ZIndex = 24, TextColor3 = color or Color3.new(1, 1, 1) })
	end
	local function renderShop()
		clearBody()
		local tabInfo
		for _, tb in ipairs(SHOP_TABS) do
			if tb.id == shopTab then tabInfo = tb end
		end
		sub.Text = tabInfo.sub
		-- вкладки
		local tabs = Instance.new("Frame")
		tabs.BackgroundTransparency = 1
		tabs.Size = UDim2.new(1, 0, 0.12, 0)
		tabs.ZIndex = 23
		tabs.Parent = body
		grid(tabs, UDim2.new(0.25, 0, 0.9, 0), UDim2.new(0.02, 0, 0, 0), 3)
		for k, tb in ipairs(SHOP_TABS) do
			local b = smallButton(tabs, tb.icon .. " " .. tb.name, tb.id == shopTab and tb.color or tb.color:Lerp(Color3.fromRGB(40, 36, 60), 0.65), UDim2.new(), UDim2.new())
			b.LayoutOrder = k
			if tb.id == shopTab then outline(b, 4, Color3.fromRGB(255, 245, 160)) end
			b.MouseButton1Click:Connect(function()
				if shopTab ~= tb.id then
					shopTab = tb.id
					renderShop()
				end
			end)
		end
		local area = Instance.new("Frame")
		area.BackgroundTransparency = 1
		area.Position = UDim2.new(0, 0, 0.15, 0)
		area.Size = UDim2.new(1, 0, 0.85, 0)
		area.ZIndex = 23
		area.Parent = body
		if shopTab == "weapon" then
			local owned = csvSet("PicksOwned")
			local equipped = player:GetAttribute("PickEquipped") or 1
			grid(area, UDim2.new(0.155, 0, 0.46, 0), UDim2.new(0.012, 0, 0.04, 0), 6)
			for i, pick in ipairs(catalog.picks) do
				local has = owned[tostring(i)] == true
				local unlocked = i == 1 or owned[tostring(i - 1)] == true
				local card = panel(area, { LayoutOrder = i }, has and Color3.fromRGB(70, 110, 80) or Color3.fromRGB(60, 54, 95))
				local ic = pickIcon(card, pick, not has and not unlocked)
				ic.Position = UDim2.new(0.5, 0, 0.25, 0)
				ic.Size = UDim2.new(0.95, 0, 0.44, 0)
				cardText(card, pick.name, 0.47, 0.12, pick.color:Lerp(Color3.new(1, 1, 1), 0.45))
				cardText(card, "⚔ Урон " .. fmt(pick.power), 0.61, 0.11, Color3.fromRGB(170, 220, 255))
				if has and equipped == i then
					cardButton(card, "В РУКАХ", Color3.fromRGB(120, 120, 135))
				elseif has then
					cardButton(card, "ВЗЯТЬ", Color3.fromRGB(60, 150, 255), function() R.EquipPick:FireServer(i) end)
				elseif unlocked then
					priceButton(card, pick.price, function() R.BuyPick:FireServer(i) end)
				else
					cardButton(card, "🔒 $" .. fmt(pick.price), Color3.fromRGB(90, 85, 110), function()
						showNote("Сначала купи «" .. catalog.picks[i - 1].name .. "»", Color3.fromRGB(255, 200, 90))
					end)
				end
			end
		elseif shopTab == "rope" then
			local owned = player:GetAttribute("RopeOwned") or 1
			local eq = player:GetAttribute("RopeEquipped") or 1
			local S = speed.Value
			grid(area, UDim2.new(0.185, 0, 0.46, 0), UDim2.new(0.012, 0, 0.04, 0), 5)
			for i, rope in ipairs(catalog.ropes) do
				local has = i <= owned
				local card = panel(area, { LayoutOrder = i }, has and Color3.fromRGB(60, 95, 130) or Color3.fromRGB(60, 54, 95))
				local f = itemIcon(card, "🪢", rope.color, not has and i > owned + 1)
				if rope.rainbow then
					local g = Instance.new("UIGradient")
					g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 120)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 110, 255)) })
					g.Parent = f
				end
				cardText(card, rope.name, 0.5, 0.11, rope.color:Lerp(Color3.new(1, 1, 1), 0.5))
				cardText(card, "🛡 держит " .. fmt(rope.limit), 0.615, 0.075, Color3.fromRGB(170, 220, 255))
				cardText(card, "🎯 чучело +" .. fmt(rope.train), 0.69, 0.065, Color3.fromRGB(255, 230, 150))
				if has and eq == i then
					cardButton(card, "В РУКАХ", Color3.fromRGB(120, 120, 135))
				elseif has then
					cardButton(card, "ВЗЯТЬ", Color3.fromRGB(60, 150, 255), function() R.EquipRope:FireServer(i) end)
				elseif i == owned + 1 then
					priceButton(card, rope.price, function() R.BuyRope:FireServer(i) end)
				else
					cardButton(card, "🔒 $" .. fmt(rope.price), Color3.fromRGB(90, 85, 110), function()
						showNote("Сначала купи «" .. catalog.ropes[i - 1].name .. "»", Color3.fromRGB(255, 200, 90))
					end)
				end
			end
			sub.Text = "💪 Твоя сила броска " .. fmt(S) .. "  •  «" .. catalog.ropes[eq].name .. "» держит " .. fmt(catalog.ropes[eq].limit) .. ". Бросишь сильнее — трос порвётся!"
		else
			local counts = {}
			for c in string.gmatch(player:GetAttribute("Baits") or "", "[^,]+") do table.insert(counts, tonumber(c) or 0) end
			local sel = player:GetAttribute("BaitSel") or 1
			grid(area, UDim2.new(0.23, 0, 0.46, 0), UDim2.new(0.015, 0, 0.04, 0), 4)
			for i, bait in ipairs(catalog.baits) do
				local n = counts[i] or 0
				local card = panel(area, { LayoutOrder = i }, (i == sel and n > 0) and Color3.fromRGB(70, 115, 70) or Color3.fromRGB(60, 54, 95))
				if i == sel then outline(card, 4, Color3.fromRGB(255, 235, 80)) end
				itemIcon(card, bait.icon, bait.color, false)
				cardText(card, bait.name, 0.5, 0.11, bait.color:Lerp(Color3.new(1, 1, 1), 0.4))
				cardText(card, "🍀 удача ×" .. bait.luck .. "   •   есть: " .. n, 0.62, 0.075, Color3.fromRGB(170, 255, 170))
				local buy = priceButton(card, bait.price * catalog.baitPack, function() R.BuyBait:FireServer(i) end, catalog.baitPack .. " шт • $" .. fmt(bait.price * catalog.baitPack))
				buy.Size = UDim2.new(0.56, 0, 0.18, 0)
				local pick = smallButton(card, i == sel and "✓" or "ВЫБРАТЬ", i == sel and Color3.fromRGB(255, 200, 40) or Color3.fromRGB(60, 150, 255), UDim2.new(0.66, 0, 0.77, 0), UDim2.new(0.28, 0, 0.18, 0))
				pick.MouseButton1Click:Connect(function()
					if n <= 0 then showNote("Сначала купи эту приманку", Color3.fromRGB(255, 200, 90)) return end
					R.SelectBait:FireServer(i)
				end)
			end
		end
	end
	local function openShop(tab)
		if tab then shopTab = tab end
		openMenu("shop", "МАГАЗИН", Color3.fromRGB(255, 185, 40), "")
		renderShop()
	end
	refreshers.shop = renderShop

	-------------------------------------------------------------------
	-- ИНДЕКС ПИТОМЦЕВ: вкладки по яйцам, найденные — в цвете, остальные — силуэты
	-------------------------------------------------------------------
	local indexEgg = 1
	local function renderIndex()
		clearBody()
		local found = csvSet("Found")
		local total, have = 0, 0
		for e, egg in ipairs(catalog.eggs) do
			for p in ipairs(egg.pets) do
				total = total + 1
				if found[e .. ":" .. p] then have = have + 1 end
			end
		end
		sub.Text = "Найдено " .. have .. " / " .. total
		local tabs = Instance.new("Frame")
		tabs.BackgroundTransparency = 1
		tabs.Size = UDim2.new(1, 0, 0.2, 0)
		tabs.ZIndex = 23
		tabs.Parent = body
		grid(tabs, UDim2.new(0.158, 0, 0.44, 0), UDim2.new(0.008, 0, 0.1, 0), 6)
		for e, egg in ipairs(catalog.eggs) do
			local tb = smallButton(tabs, egg.name, egg.color, UDim2.new(), UDim2.new())
			tb.LayoutOrder = e
			if e ~= indexEgg then tb.BackgroundColor3 = egg.color:Lerp(Color3.fromRGB(40, 36, 60), 0.6) end
			tb.MouseButton1Click:Connect(function()
				indexEgg = e
				renderIndex()
			end)
		end
		local area = Instance.new("Frame")
		area.BackgroundTransparency = 1
		area.Position = UDim2.new(0, 0, 0.23, 0)
		area.Size = UDim2.new(1, 0, 0.77, 0)
		area.ZIndex = 23
		area.Parent = body
		grid(area, UDim2.new(0.185, 0, 0.47, 0), UDim2.new(0.012, 0, 0.05, 0), 5)
		local egg = catalog.eggs[indexEgg]
		for p, pet in ipairs(egg.pets) do
			local seen = found[indexEgg .. ":" .. p] == true
			local rar = catalog.rarities[pet.rarity]
			local card = panel(area, { LayoutOrder = p }, seen and Color3.fromRGB(62, 58, 100) or Color3.fromRGB(38, 34, 58))
			petViewport(card, pet, not seen)
			label(card, { Text = seen and pet.name or "???", Size = UDim2.new(0.9, 0, 0.14, 0), Position = UDim2.new(0.05, 0, 0.6, 0), ZIndex = 24, TextColor3 = seen and rar.color or Color3.fromRGB(170, 170, 185) })
			label(card, { Text = rar.name .. " • 1 к " .. fmt(pet.chance), Size = UDim2.new(0.9, 0, 0.1, 0), Position = UDim2.new(0.05, 0, 0.75, 0), ZIndex = 24, TextColor3 = rar.color })
			label(card, { Text = "+$" .. fmt(pet.income) .. "/с", Size = UDim2.new(0.9, 0, 0.1, 0), Position = UDim2.new(0.05, 0, 0.87, 0), ZIndex = 24, TextColor3 = Color3.fromRGB(130, 255, 120) })
		end
	end
	local function openIndex()
		openMenu("index", "ИНДЕКС ПИТОМЦЕВ", Color3.fromRGB(70, 150, 255), "")
		renderIndex()
	end
	refreshers.index = renderIndex

	-------------------------------------------------------------------
	-- ЖИВОТНЫЕ: мои питомцы на базе
	-------------------------------------------------------------------
	local function renderPets()
		clearBody()
		local counts, order = {}, {}
		for item in string.gmatch(player:GetAttribute("PetList") or "", "[^,]+") do
			if not counts[item] then
				counts[item] = 0
				table.insert(order, item)
			end
			counts[item] = counts[item] + 1
		end
		sub.Text = "Питомцы " .. (player:GetAttribute("PetCount") or 0) .. " / " .. (player:GetAttribute("Slots") or 8) .. "   •   доход +$" .. fmt(player:GetAttribute("Income") or 0) .. "/с"
		if #order == 0 then
			label(body, { Text = "Пока пусто. Разбей яйцо в локации и донеси питомца до базы!", Size = UDim2.new(0.9, 0, 0.1, 0), Position = UDim2.new(0.05, 0, 0.4, 0), ZIndex = 24 })
			return
		end
		local scroll = Instance.new("ScrollingFrame")
		scroll.BackgroundTransparency = 1
		scroll.Size = UDim2.new(1, 0, 1, 0)
		scroll.ZIndex = 23
		scroll.ScrollBarThickness = 8
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
		scroll.Parent = body
		local g = grid(scroll, UDim2.new(0.18, 0, 0, 0), UDim2.new(0.02, 0, 0, 10), 5)
		g.CellSize = UDim2.new(0.18, 0, 0, math.floor(body.AbsoluteSize.Y * 0.46))
		table.sort(order, function(x, y)
			local ex, px = string.match(x, "(%d+):(%d+)")
			local ey, py = string.match(y, "(%d+):(%d+)")
			local a = catalog.eggs[tonumber(ex)].pets[tonumber(px)]
			local b = catalog.eggs[tonumber(ey)].pets[tonumber(py)]
			return a.income > b.income
		end)
		for k, item in ipairs(order) do
			local e, p = string.match(item, "(%d+):(%d+)")
			local pet = catalog.eggs[tonumber(e)].pets[tonumber(p)]
			local rar = catalog.rarities[pet.rarity]
			local card = panel(scroll, { LayoutOrder = k }, Color3.fromRGB(62, 58, 100))
			petViewport(card, pet, false)
			label(card, { Text = pet.name, Size = UDim2.new(0.9, 0, 0.13, 0), Position = UDim2.new(0.05, 0, 0.62, 0), ZIndex = 24, TextColor3 = rar.color })
			label(card, { Text = "+$" .. fmt(pet.income) .. "/с", Size = UDim2.new(0.9, 0, 0.11, 0), Position = UDim2.new(0.05, 0, 0.78, 0), ZIndex = 24, TextColor3 = Color3.fromRGB(130, 255, 120) })
			if counts[item] > 1 then
				label(card, { Text = "x" .. counts[item], Size = UDim2.new(0.3, 0, 0.14, 0), Position = UDim2.new(0.66, 0, 0.03, 0), ZIndex = 26, TextColor3 = Color3.fromRGB(255, 230, 100) })
			end
		end
	end
	local function openPets()
		openMenu("pets", "МОИ ЖИВОТНЫЕ", Color3.fromRGB(255, 110, 170), "")
		renderPets()
	end
	refreshers.pets = renderPets

	-------------------------------------------------------------------
	-- СОБЫТИЕ: текущая локация, таймер, порядок смены локаций
	-------------------------------------------------------------------
	local eventTimer
	local function renderEvent()
		clearBody()
		local bi = workspace:GetAttribute("Biome") or 1
		local b = catalog.biomes[bi]
		local egg = catalog.eggs[b.egg]
		local big = panel(body, { Size = UDim2.new(1, 0, 0.36, 0) }, b.color)
		label(big, { Text = b.icon .. " " .. b.name, Size = UDim2.new(0.5, 0, 0.32, 0), Position = UDim2.new(0.04, 0, 0.08, 0), ZIndex = 24, TextXAlignment = Enum.TextXAlignment.Left })
		eventTimer = label(big, { Text = "", Size = UDim2.new(0.4, 0, 0.3, 0), Position = UDim2.new(0.56, 0, 0.09, 0), ZIndex = 24, TextColor3 = Color3.fromRGB(255, 235, 120), TextXAlignment = Enum.TextXAlignment.Right })
		label(big, { Text = "Яйцо локации: " .. egg.name .. "  •  прочность " .. fmt(egg.hp), Size = UDim2.new(0.92, 0, 0.2, 0), Position = UDim2.new(0.04, 0, 0.47, 0), ZIndex = 24, TextXAlignment = Enum.TextXAlignment.Left })
		label(big, { Text = "Питомцы этой локации бегают в низине • иногда выбегает золотой", Size = UDim2.new(0.92, 0, 0.17, 0), Position = UDim2.new(0.04, 0, 0.73, 0), ZIndex = 24, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 225, 140) })
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Position = UDim2.new(0, 0, 0.4, 0)
		row.Size = UDim2.new(1, 0, 0.6, 0)
		row.ZIndex = 23
		row.Parent = body
		grid(row, UDim2.new(0.185, 0, 0.47, 0), UDim2.new(0.015, 0, 0.05, 0), 5)
		for i, bb in ipairs(catalog.biomes) do
			local nextIndex = bi % #catalog.biomes + 1
			local card = panel(row, { LayoutOrder = i }, bb.color)
			if i == bi then outline(card, 5, Color3.fromRGB(255, 235, 80)) end
			label(card, { Text = bb.icon, Size = UDim2.new(0.6, 0, 0.36, 0), Position = UDim2.new(0.2, 0, 0.06, 0), ZIndex = 24 })
			label(card, { Text = bb.name, Size = UDim2.new(0.9, 0, 0.18, 0), Position = UDim2.new(0.05, 0, 0.46, 0), ZIndex = 24 })
			label(card, { Text = (i == bi) and "СЕЙЧАС" or ((i == nextIndex) and "ДАЛЕЕ" or ""), Size = UDim2.new(0.9, 0, 0.15, 0), Position = UDim2.new(0.05, 0, 0.7, 0), ZIndex = 24,
				TextColor3 = (i == bi) and Color3.fromRGB(255, 235, 80) or Color3.fromRGB(150, 255, 160) })
		end
	end
	local function openEvent()
		openMenu("event", "СМЕНА ЛОКАЦИЙ", Color3.fromRGB(150, 90, 255), "Каждые " .. math.floor(catalog.biomeTime / 60) .. " минут локация и её яйцо меняются")
		renderEvent()
	end
	refreshers.event = renderEvent

	local function toggle(kind, opener)
		if current == kind then closeMenu() else opener() end
	end
	indexBtn.MouseButton1Click:Connect(function() toggle("index", openIndex) end)
	shopBtn.MouseButton1Click:Connect(function() toggle("shop", function() openShop() end) end)
	petsBtn.MouseButton1Click:Connect(function() toggle("pets", openPets) end)
	eventBtn.MouseButton1Click:Connect(function() toggle("event", openEvent) end)
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
		if prompt.Name == "ShopPrompt" then openShop("weapon")
		elseif prompt.Name == "RopePrompt" then openShop("rope")
		elseif prompt.Name == "BaitPrompt" then openShop("bait")
		elseif prompt.Name == "IndexPrompt" then openIndex() end
	end)
	local function refreshIf(kind)
		return function()
			if current == kind then refreshers[kind]() end
		end
	end
	player:GetAttributeChangedSignal("PicksOwned"):Connect(refreshIf("shop"))
	player:GetAttributeChangedSignal("PickEquipped"):Connect(refreshIf("shop"))
	for _, attr in ipairs({ "RopeOwned", "RopeEquipped", "Baits", "BaitSel" }) do
		player:GetAttributeChangedSignal(attr):Connect(refreshIf("shop"))
	end
	player:GetAttributeChangedSignal("Found"):Connect(refreshIf("index"))
	player:GetAttributeChangedSignal("PetList"):Connect(refreshIf("pets"))
	workspace:GetAttributeChangedSignal("Biome"):Connect(refreshIf("event"))
	-- кнопки цены в магазине перекрашиваются, когда хватает денег
	local lastAffordable = -1
	money.Changed:Connect(function()
		local owned = csvSet("PicksOwned")
		local n = 0
		for i, pick in ipairs(catalog.picks) do
			if not owned[tostring(i)] and money.Value >= pick.price then n = i end
		end
		-- следующий трос тоже считается
		local nextRope = catalog.ropes[(player:GetAttribute("RopeOwned") or 1) + 1]
		if nextRope and money.Value >= nextRope.price then n = n + 100 end
		if n ~= lastAffordable then
			lastAffordable = n
			if current == "shop" then renderShop() end
		end
	end)

	-------------------------------------------------------------------
	-- БАННЕР «НОВАЯ ЛОКАЦИЯ»: выезжает сверху, значок крутится, конфетти цветов локации
	-------------------------------------------------------------------
	do
		local bn = Instance.new("Frame")
		bn.AnchorPoint = Vector2.new(0.5, 0.5)
		bn.Position = UDim2.new(0.5, 0, -0.2, 0)
		bn.Size = UDim2.new(0.46, 0, 0.16, 0)
		bn.BackgroundColor3 = Color3.fromRGB(150, 90, 255)
		bn.Visible = false
		bn.ZIndex = 40
		corner(bn, UDim.new(0.25, 0))
		outline(bn, 4)
		vgrad(bn, Color3.new(1, 1, 1), Color3.fromRGB(160, 160, 190))
		bn.Parent = gui
		local shine = Instance.new("Frame")
		shine.Size = UDim2.new(0.12, 0, 1.4, 0)
		shine.Position = UDim2.new(-0.2, 0, -0.2, 0)
		shine.Rotation = 20
		shine.BackgroundColor3 = Color3.new(1, 1, 1)
		shine.BackgroundTransparency = 0.6
		shine.ZIndex = 41
		shine.Parent = bn
		bn.ClipsDescendants = true
		local icon = label(bn, { Text = "", Size = UDim2.new(0.18, 0, 0.8, 0), Position = UDim2.new(0.02, 0, 0.1, 0), ZIndex = 42 })
		local top = label(bn, { Text = "НОВАЯ ЛОКАЦИЯ!", Size = UDim2.new(0.76, 0, 0.3, 0), Position = UDim2.new(0.21, 0, 0.1, 0), ZIndex = 42, TextColor3 = Color3.fromRGB(255, 240, 150) })
		local name = label(bn, { Text = "", Size = UDim2.new(0.76, 0, 0.36, 0), Position = UDim2.new(0.21, 0, 0.38, 0), ZIndex = 42 })
		local eggLine = label(bn, { Text = "", Size = UDim2.new(0.76, 0, 0.18, 0), Position = UDim2.new(0.21, 0, 0.76, 0), ZIndex = 42, TextColor3 = Color3.fromRGB(220, 255, 220) })
		local bsc = withScale(bn)
		local lastBiome = workspace:GetAttribute("Biome")
		local token = 0
		workspace:GetAttributeChangedSignal("Biome"):Connect(function()
			local bi = workspace:GetAttribute("Biome")
			if not bi or bi == lastBiome then return end
			lastBiome = bi
			local b = catalog.biomes[bi]
			if not b then return end
			token = token + 1
			local my = token
			bn.BackgroundColor3 = b.color
			icon.Text = b.icon
			name.Text = b.name
			eggLine.Text = "Новое яйцо: " .. catalog.eggs[b.egg].name
			top.Text = "НОВАЯ ЛОКАЦИЯ!"
			bn.Visible = true
			bn.Position = UDim2.new(0.5, 0, -0.2, 0)
			bn.Rotation = -4
			TweenService:Create(bn, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.2, 0), Rotation = 0 }):Play()
			bounce(bsc, 0.7)
			icon.Rotation = -180
			TweenService:Create(icon, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
			shine.Position = UDim2.new(-0.2, 0, -0.2, 0)
			TweenService:Create(shine, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 2, false, 0.3), { Position = UDim2.new(1.1, 0, -0.2, 0) }):Play()
			screenFlash(b.color, 0.55, 0.6)
			confetti(40, 39)
			playSound(SND_TICK, 0.8, 0.8)
			task.delay(4, function()
				if my ~= token then return end
				TweenService:Create(bn, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, -0.2, 0) }):Play()
				task.delay(0.45, function() if my == token then bn.Visible = false end end)
			end)
		end)
	end

	-------------------------------------------------------------------
	-- ОТТЕНОК ЛОКАЦИИ, СТРЕЛКА, ПОДСКАЗКИ, ТАЙМЕР
	-------------------------------------------------------------------
	do
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "BiomeTint"
	tint.Parent = game:GetService("Lighting")
	local TINTS = {
		{ c = Color3.new(1, 1, 1), b = 0, s = 0.05 },                       -- Лето
		{ c = Color3.fromRGB(230, 242, 255), b = 0.05, s = -0.05 },         -- Зима
		{ c = Color3.fromRGB(232, 255, 222), b = 0, s = 0.12 },             -- Джунгли
		{ c = Color3.fromRGB(255, 238, 205), b = 0.03, s = 0.08 },          -- Пустыня
		{ c = Color3.fromRGB(200, 235, 255), b = 0, s = 0.1 },              -- Океан
		{ c = Color3.fromRGB(255, 232, 220), b = 0.02, s = 0.12 },         -- Лава
		{ c = Color3.fromRGB(255, 228, 245), b = 0.04, s = 0.15 },          -- Конфетная страна
		{ c = Color3.fromRGB(238, 228, 255), b = 0.02, s = 0 },         -- Жуткий лес
		{ c = Color3.fromRGB(245, 248, 255), b = 0.08, s = 0 },             -- Небесные острова
		{ c = Color3.fromRGB(236, 230, 255), b = 0.02, s = 0.1 },          -- Космос
	}
	local arrow, arrowBase
	task.spawn(function()
		arrow = world:WaitForChild("EntranceArrow", 30)
		if arrow then arrowBase = arrow:GetPivot() end
	end)
	local hintTimer, lastHint = 0, ""
	UI.update = function(dt, t)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local inZone = root and root.Position.Z > (workspace:GetAttribute("GateZ") or 66)
		local bi = workspace:GetAttribute("Biome") or 1
		local tt = TINTS[bi] or TINTS[1]
		local target = inZone and tt or TINTS[1]
		tint.TintColor = tint.TintColor:Lerp(target.c, math.min(1, dt * 2))
		tint.Brightness = tint.Brightness + (target.b - tint.Brightness) * math.min(1, dt * 2)
		tint.Saturation = tint.Saturation + (target.s - tint.Saturation) * math.min(1, dt * 2)
		if arrow and arrowBase then
			arrow:PivotTo(arrowBase * CFrame.new(0, math.sin(t * 3) * 1.2, 0) * CFrame.Angles(0, t * 1.5, 0))
		end
		local left = biomeLeft()
		badgeText.Text = mmss(left)
		badge.BackgroundColor3 = (left < 30 and (t % 0.6) < 0.3) and Color3.fromRGB(255, 200, 40) or Color3.fromRGB(235, 50, 60)
		if current == "event" and eventTimer then eventTimer.Text = "⏱ " .. mmss(left) end
		-- можно купить оружие или трос — на кнопке магазина мигает «!»
		shopDot.Visible = lastAffordable > 0
		if shopDot.Visible then
			shopDot.Rotation = math.sin(t * 6) * 12
			shopSub.Text = "можно купить!"
			shopSub.TextColor3 = Color3.fromRGB(150, 255, 140)
		else
			shopSub.Text = "оружие, тросы"
			shopSub.TextColor3 = Color3.fromRGB(255, 245, 190)
		end
		-- подсказка
		hintTimer = hintTimer - dt
		if hintTimer <= 0 then
			hintTimer = 0.4
			local text
			if carryDeadline then text = nil
			elseif UI.hintOverride then text = UI.hintOverride
			elseif inZone then text = "Оглуши питомца оружием ⚔ и лови тросом 🪢"
			elseif lastAffordable > 0 then text = "В магазине можно купить новое оружие или трос!"
			elseif (player:GetAttribute("PetCount") or 0) == 0 then text = "Кидай трос в чучело 🎯, потом спускайся по стрелке ▼"
			else text = "Локация: " .. (catalog.biomes[bi] and catalog.biomes[bi].name or "") .. " • новое яйцо!" end
			hint.Visible = text ~= nil
			if text and text ~= lastHint then
				lastHint = text
				hintText.Text = text
				bounce(hintScale, 1.15)
			end
		end
	end
	end
end

---------------------------------------------------------------------
-- ПРОДАВЦЫ, ОРЕОЛ ЯИЦ, ПОКУПКИ
---------------------------------------------------------------------
-- три продавца (оружие, тросы, приманки) по очереди машут руками
local keepers = {}
for k, shopName in ipairs({ "WeaponShop", "RopeShop", "BaitShop" }) do
	task.spawn(function()
		local shop = world:WaitForChild(shopName, 30)
		local keeper = shop and shop:WaitForChild("Shopkeeper", 30)
		local arm = keeper and keeper:WaitForChild("RightArm", 10)
		if not arm then return end
		task.wait(1)
		local list = {}
		for _, p in ipairs(keeper:GetDescendants()) do
			if p:IsA("BasePart") and p:GetAttribute("Wave") then table.insert(list, { part = p, base = p.CFrame }) end
		end
		table.insert(keepers, { base = arm.CFrame, wave = list, offset = k * 1.3 })
	end)
end

-- гирлянды на обрывах спавна мигают «бегущим огоньком»
task.spawn(function()
	task.wait(3)
	local bulbs = {}
	for _, p in ipairs(world:GetDescendants()) do
		if p.Name == "GarlandBulb" and p:IsA("BasePart") then table.insert(bulbs, p) end
		-- облака из частиц: сразу «надуваем» их, чтобы небо не было пустым первые секунды
		if p.Name == "CloudPuffs" and p:IsA("ParticleEmitter") then p:Emit(8) end
	end
	local step = 0
	while true do
		step = step + 1
		for i, p in ipairs(bulbs) do
			p.Transparency = ((i + step) % 3 == 0) and 0.65 or 0
		end
		task.wait(0.35)
	end
end)

-- вокруг каждого яйца кружатся светящиеся кристаллики
local halos = {}
task.spawn(function()
	for i = 1, 2 do
		while not eggAnim[i] do task.wait(0.5) end
		local a = eggAnim[i]
		local list = {}
		for k = 1, 10 do
			local p = fxPart({ Size = Vector3.new(0.6, 0.6, 0.6), Color = a.shell.Color:Lerp(Color3.new(1, 1, 1), 0.3), Material = Enum.Material.Neon })
			table.insert(list, { p = p, a0 = k * math.pi / 5, h = (k % 3) * 1.2 - 1 })
		end
		halos[i] = list
	end
end)

R.Upgraded.OnClientEvent:Connect(function(value, index, kind)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local text, color = "НОВОЕ ОРУЖИЕ! Урон " .. fmt(value), Color3.fromRGB(120, 220, 255)
		if kind == "rope" then
			text, color = "НОВЫЙ ТРОС! Держит " .. fmt(value), Color3.fromRGB(255, 220, 120)
		elseif kind == "bait" then
			text, color = "ПРИМАНКИ КУПЛЕНЫ! Удача ×" .. tostring(value), Color3.fromRGB(150, 255, 140)
		end
		popup3D(root.Position + Vector3.new(0, 4, 0), text, color, 230, 5, 1.4)
		debrisBurst(root.Position + Vector3.new(0, 2, 0), Color3.fromRGB(255, 220, 80), 14, 22, 0.5)
		local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2, 2), CFrame = CFrame.new(root.Position - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = color, Material = Enum.Material.Neon })
		TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.3, 18, 18), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.7)
	end
	playSound(SND_PING, 0.6, 1.3)
end)

---------------------------------------------------------------------
-- ЛОВЛЯ ПИТОМЦЕВ (v15): дикие питомцы в низине, шкала броска, верёвка, перетягивание, чучела
---------------------------------------------------------------------
local CATCH = { wild = {}, dummies = {}, ropes = {}, LASSO_RANGE = 46 }
do
	local UIS = game:GetService("UserInputService")
	local wildFolder = world:WaitForChild("WildPets", 30)
	local YELLOW = Color3.fromRGB(255, 225, 60)

	-- дикие питомцы: сервер шлёт позицию 10 раз в секунду, а здесь модель плавно бежит,
	-- подпрыгивает, машет лапами и хвостом; оглушённый лежит на боку, над ним кружат звёздочки
	local function trackWild(model)
		if not model:IsA("Model") then return end
		task.wait()
		if not model.Parent then return end
		local pivot = model:GetPivot()
		local parts = {}
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then
				table.insert(parts, { p = part, off = pivot:ToObjectSpace(part.CFrame), kind = part.Name, swing = part:GetAttribute("Swing") or 0, h = part.Size.Y })
			end
		end
		local _, yaw = pivot:ToOrientation()
		CATCH.wild[model] = { model = model, pos = pivot.Position, yaw = yaw, parts = parts, phase = math.random() * 6, scale = model:GetAttribute("Scale") or 1,
			stars = {}, flash = 0, lastState = model:GetAttribute("State") }
	end
	local function untrack(model)
		local a = CATCH.wild[model]
		if a then
			for _, s in ipairs(a.stars) do s:Destroy() end
			CATCH.wild[model] = nil
		end
	end
	if wildFolder then
		for _, m in ipairs(wildFolder:GetChildren()) do task.spawn(trackWild, m) end
		wildFolder.ChildAdded:Connect(trackWild)
		wildFolder.ChildRemoved:Connect(untrack)
	end

	local function setStars(a, on)
		if on and #a.stars == 0 then
			for k = 1, 4 do
				a.stars[k] = fxPart({ Shape = (k % 2 == 0) and Enum.PartType.Ball or Enum.PartType.Block, Size = Vector3.new(0.55, 0.55, 0.55), Color = YELLOW, Material = Enum.Material.Neon })
			end
		elseif not on and #a.stars > 0 then
			for _, s in ipairs(a.stars) do s:Destroy() end
			a.stars = {}
		end
	end

	local function updateWild(a, dt, t)
		local model = a.model
		local target = model:GetAttribute("Pos")
		local wantYaw = model:GetAttribute("Yaw") or a.yaw
		local st = model:GetAttribute("State") or "walk"
		if target then
			local before = a.pos
			a.pos = a.pos:Lerp(target, math.min(1, dt * 10))
			a.speed = (Vector3.new(a.pos.X - before.X, 0, a.pos.Z - before.Z)).Magnitude / math.max(dt, 1e-3)
		end
		local diff = (wantYaw - a.yaw + math.pi) % (math.pi * 2) - math.pi
		a.yaw = a.yaw + diff * math.min(1, dt * 10)
		if st ~= a.lastState then
			a.lastState = st
			if st == "stun" then
				debrisBurst(a.pos + Vector3.new(0, 1.5, 0), YELLOW, 10, 18, 0.4)
				popup3D(a.pos + Vector3.new(0, 4 * a.scale, 0), "💫 ОГЛУШЁН!", YELLOW, 170, 3, 1.2)
			elseif st == "flee" then
				popup3D(a.pos + Vector3.new(0, 4 * a.scale, 0), "!", Color3.fromRGB(255, 90, 90), 120, 2, 0.6)
			elseif st == "eat" then
				popup3D(a.pos + Vector3.new(0, 4 * a.scale, 0), "😋", Color3.new(1, 1, 1), 110, 2, 0.8)
			end
		end
		local moving = (a.speed or 0) > 1
		local rate = (st == "flee") and 16 or ((st == "lure") and 13 or 9)
		if moving then a.phase = a.phase + dt * rate end
		local hop = moving and math.abs(math.sin(a.phase)) * (st == "flee" and 0.7 or 0.4) * a.scale or 0
		local extra = CFrame.new()
		local downY = 0
		if st == "stun" then
			-- лежит на боку и чуть подрагивает
			extra = CFrame.Angles(0, 0, math.rad(82) + math.sin(t * 9) * 0.04)
			downY = -0.7 * a.scale
		elseif st == "tug" then
			-- упирается назад и трясётся
			extra = CFrame.Angles(math.rad(-18) + math.sin(t * 30) * 0.06, 0, math.sin(t * 24) * 0.08)
		elseif st == "eat" then
			extra = CFrame.Angles(math.rad(14) + math.sin(t * 12) * 0.12, 0, 0)
		elseif moving then
			extra = CFrame.Angles(0, 0, math.sin(a.phase) * 0.07)
		end
		a.flash = math.max(0, a.flash - dt * 4)
		local shake = a.flash > 0 and CFrame.new((math.random() - 0.5) * a.flash * 0.6, 0, (math.random() - 0.5) * a.flash * 0.6) or CFrame.new()
		local pivot = CFrame.new(a.pos + Vector3.new(0, hop + downY, 0)) * shake * CFrame.Angles(0, a.yaw, 0) * extra
		local legSwing = moving and math.sin(a.phase) * 0.8 or 0
		local wag = math.sin(t * (moving and 16 or 6)) * 0.5
		for _, info in ipairs(a.parts) do
			if info.kind == "Leg" then
				local half = info.h / 2
				info.p.CFrame = pivot * info.off * CFrame.new(0, half, 0) * CFrame.Angles(legSwing * info.swing, 0, 0) * CFrame.new(0, -half, 0)
			elseif info.kind == "Tail" then
				info.p.CFrame = pivot * info.off * CFrame.Angles(0, wag, 0)
			else
				info.p.CFrame = pivot * info.off
			end
		end
		setStars(a, st == "stun")
		for k, s in ipairs(a.stars) do
			local ang = t * 4 + k * math.pi / 2
			s.CFrame = CFrame.new(a.pos + Vector3.new(math.cos(ang) * 1.6 * a.scale, 1.6 * a.scale + math.sin(t * 6 + k) * 0.2, math.sin(ang) * 1.6 * a.scale)) * CFrame.Angles(t * 3, t * 2, 0)
		end
	end

	-- удар оружием по питомцу или Стражу
	R.PetHit.OnClientEvent:Connect(function(target, dmg, kind)
		if not target then return end
		if kind == "guard" then
			local pos = target.Position
			popup3D(pos + Vector3.new(0, 9, 0), "💫 СТРАЖ ОГЛУШЁН!", YELLOW, 220, 4, 1.4)
			debrisBurst(pos + Vector3.new(0, 5, 0), YELLOW, 16, 26, 0.6)
			playSound(SND_HIT, 0.8, 0.7)
			return
		end
		local a = CATCH.wild[target]
		if not a then return end
		a.flash = 1
		popup3D(a.pos + Vector3.new((math.random() - 0.5) * 2, 3.2 * a.scale, 0), "-" .. fmt(dmg), Color3.fromRGB(255, 90, 80), 140, 3, 0.8)
		debrisBurst(a.pos + Vector3.new(0, 1, 0), Color3.fromRGB(255, 255, 255), 5, 14, 0.35)
		playSound(SND_HIT, 0.5, 1.2)
	end)

	-- чучела для тренировки силы броска
	local function addDummy(m)
		if m:IsA("Model") and m:GetAttribute("Dummy") and not CATCH.dummies[m] then
			task.wait()
			-- подставка стоит, всё остальное качается вокруг её верха
			local baseP = m:FindFirstChild("DummyBase")
			local base = baseP and (baseP.CFrame * CFrame.new(0, baseP.Size.Y / 2, 0)) or m:GetPivot()
			local parts = {}
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") and p ~= baseP and p.Name ~= "DummyRing" then table.insert(parts, { p = p, off = base:ToObjectSpace(p.CFrame) }) end
			end
			CATCH.dummies[m] = { model = m, parts = parts, pivot = m:GetPivot(), base = base, wob = 0, phase = 0 }
		end
	end
	for _, d in ipairs(world:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("Dummy") then task.spawn(addDummy, d) end
	end

	local function findTarget(root)
		local best, bestD, kind = nil, CATCH.LASSO_RANGE + 4, nil
		for model, a in pairs(CATCH.wild) do
			if model:GetAttribute("State") == "stun" then
				local d = (a.pos - root.Position).Magnitude
				if d < bestD then best, bestD, kind = model, d, "pet" end
			end
		end
		if best then return best, kind end
		bestD = CATCH.LASSO_RANGE
		for model, d in pairs(CATCH.dummies) do
			local dist = (d.pivot.Position - root.Position).Magnitude
			if dist < bestD then best, bestD, kind = model, dist, "dummy" end
		end
		if best then return best, kind end
		-- не оглушённый питомец рядом — тоже цель (сервер скажет «сначала оглуши»)
		bestD = CATCH.LASSO_RANGE
		for model, a in pairs(CATCH.wild) do
			local d = (a.pos - root.Position).Magnitude
			if d < bestD then best, bestD, kind = model, d, "pet" end
		end
		return best, kind
	end

	-------------------------------------------------------------------
	-- ВЕРЁВКА: петля летит из руки к цели, за ней тянется луч-канат
	-------------------------------------------------------------------
	local function handOf(p)
		local char = p.Character
		if not char then return nil end
		local tool = char:FindFirstChild("Трос")
		return (tool and tool:FindFirstChild("Handle")) or char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")
	end
	local function ropeColor(p)
		local idx = p:GetAttribute("RopeEquipped") or 1
		local rope = UI.catalog and UI.catalog.ropes and UI.catalog.ropes[idx]
		return rope and rope.color or Color3.fromRGB(190, 150, 90), rope and (rope.glow or rope.rainbow)
	end
	local function clearRope(p)
		local r = CATCH.ropes[p]
		if r then
			for _, obj in ipairs(r.objs) do obj:Destroy() end
			CATCH.ropes[p] = nil
		end
	end
	local function makeRope(p, targetPart, outcome)
		clearRope(p)
		local hand = handOf(p)
		if not hand or not targetPart then return end
		local color, glow = ropeColor(p)
		local a0 = Instance.new("Attachment")
		a0.Parent = hand
		local loop = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, 2.6, 2.6), Color = color, Material = glow and Enum.Material.Neon or Enum.Material.Fabric,
			CFrame = hand.CFrame })
		local hole = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.9, 1.9), Color = Color3.fromRGB(40, 35, 30), Transparency = 0.6, CFrame = hand.CFrame })
		local a1 = Instance.new("Attachment")
		a1.Parent = loop
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = 0.32
		beam.Width1 = 0.32
		beam.Segments = 16
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = glow and 1 or 0.1
		beam.LightInfluence = glow and 0 or 1
		beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 1.2
		beam.TextureSpeed = 0
		beam.Transparency = NumberSequence.new(0)
		beam.Parent = loop
		local r = { objs = { a0, loop, hole }, loop = loop, hole = hole, beam = beam, hand = hand, target = targetPart, outcome = outcome, t = 0, fly = 0.32,
			from = hand.Position, keep = outcome == "catch" or outcome == "hit", life = (outcome == "catch") and 60 or 0.9 }
		-- недолёт — петля падает на полпути; рвётся — долетает и лопается
		if outcome == "short" or outcome == "miss" then
			local tp = targetPart.Position
			r.dest = hand.Position:Lerp(tp, outcome == "short" and 0.55 or 1.15) - Vector3.new(0, outcome == "short" and 3 or 0, 0)
		end
		CATCH.ropes[p] = r
		if p == player then playSound(SND_TICK, 0.7, 0.7) end
	end
	local function snapFx(r)
		local pos = r.loop.Position
		debrisBurst(pos, r.loop.Color, 12, 26, 0.45)
		popup3D(pos + Vector3.new(0, 2.5, 0), "ТРОС ПОРВАЛСЯ!", Color3.fromRGB(255, 80, 70), 190, 3, 1)
		playSound(SND_OOF, 0.5, 1.3)
	end
	local function updateRopes(dt, t)
		for p, r in pairs(CATCH.ropes) do
			r.t = r.t + dt
			if not r.hand.Parent or not r.target.Parent then
				clearRope(p)
			else
				local k = math.min(1, r.t / r.fly)
				local dest = r.dest or (r.target.Position + Vector3.new(0, 0.5, 0))
				-- петля летит по дуге и крутится
				local pos = r.from:Lerp(dest, k) + Vector3.new(0, math.sin(k * math.pi) * 4, 0)
				if k >= 1 and r.keep then
					-- петля на цели: затягивается и сидит на шее
					local tight = math.max(0.55, 1 - (r.t - r.fly) * 2)
					r.loop.Size = Vector3.new(0.35, 2.6 * tight, 2.6 * tight)
					r.hole.Size = Vector3.new(0.4, 1.9 * tight, 1.9 * tight)
					pos = r.target.Position + Vector3.new(0, 0.6, 0)
					r.loop.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
					-- при перетягивании канат натянут и подрагивает
					r.beam.CurveSize0 = (r.outcome == "catch") and math.sin(t * 25) * 0.25 or 0
					r.beam.CurveSize1 = 0
					if r.outcome == "hit" and r.t > r.fly + 0.5 then clearRope(p) end
				else
					r.loop.CFrame = CFrame.new(pos) * CFrame.Angles(0, t * 14, math.rad(90) - (1 - k) * 0.8)
					r.beam.CurveSize0 = (1 - k) * 3
					r.beam.CurveSize1 = -(1 - k) * 2
					if k >= 1 and not r.done then
						r.done = true
						if r.outcome == "snap" then
							snapFx(r)
							clearRope(p)
						elseif r.outcome == "short" or r.outcome == "miss" then
							popup3D(dest + Vector3.new(0, 2.5, 0), r.outcome == "short" and "НЕ ДОЛЕТЕЛ" or "МИМО!", Color3.fromRGB(255, 220, 90), 150, 2, 0.8)
						end
					end
				end
				if CATCH.ropes[p] == r then
					r.hole.CFrame = r.loop.CFrame
					if r.t > r.fly + r.life then clearRope(p) end
				end
			end
		end
	end

	-------------------------------------------------------------------
	-- ШКАЛА СИЛЫ БРОСКА: бегунок ходит туда-сюда, жмёшь ещё раз — бросок.
	-- Красное слева — не долетит до тяжёлого питомца, красное справа — трос порвётся.
	-------------------------------------------------------------------
	local meter = Instance.new("Frame")
	meter.AnchorPoint = Vector2.new(0.5, 0)
	meter.Position = UDim2.new(0.5, 0, 0.6, 0)
	meter.Size = UDim2.new(0.42, 0, 0.1, 0)
	meter.BackgroundTransparency = 1
	meter.Visible = false
	meter.Parent = gui
	local meterScale = withScale(meter)
	local mFace = HUD.chunky(meter, Color3.fromRGB(70, 140, 255), UDim.new(0.25, 0), 0.1)
	local mTitle = HUD.thin(label(mFace, { Text = "🪢 СИЛА БРОСКА", Size = UDim2.new(0.6, 0, 0.3, 0), Position = UDim2.new(0.04, 0, 0.06, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 }), 2.5)
	local mInfo = HUD.thin(label(mFace, { Text = "", Size = UDim2.new(0.42, 0, 0.24, 0), Position = UDim2.new(0.55, 0, 0.09, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, TextColor3 = Color3.fromRGB(255, 245, 190) }))
	local track = Instance.new("Frame")
	track.Position = UDim2.new(0.04, 0, 0.44, 0)
	track.Size = UDim2.new(0.92, 0, 0.32, 0)
	track.BackgroundColor3 = Color3.fromRGB(80, 210, 90)
	track.ZIndex = 4
	corner(track, UDim.new(0.4, 0))
	outline(track, 3)
	track.ClipsDescendants = true
	track.Parent = mFace
	local function zone(color)
		local z = Instance.new("Frame")
		z.BorderSizePixel = 0
		z.BackgroundColor3 = color
		z.ZIndex = 5
		z.Parent = track
		return z
	end
	local zShort = zone(Color3.fromRGB(150, 150, 170))
	local zSnap = zone(Color3.fromRGB(235, 60, 55))
	local zLabels = {}
	for k, txt in ipairs({ "НЕ ДОЛЕТИТ", "ОТЛИЧНО", "ПОРВЁТСЯ" }) do
		zLabels[k] = HUD.thin(label(track, { Text = txt, Size = UDim2.new(0.3, 0, 0.62, 0), Position = UDim2.new(0, 0, 0.19, 0), ZIndex = 6 }), 1.5)
	end
	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Size = UDim2.new(0.018, 0, 1.6, 0)
	needle.Position = UDim2.new(0, 0, 0.6, 0)
	needle.BackgroundColor3 = Color3.new(1, 1, 1)
	needle.ZIndex = 8
	corner(needle)
	outline(needle, 2)
	needle.Parent = mFace
	local mHint = HUD.thin(label(mFace, { Text = "Нажми ещё раз — бросок!", Size = UDim2.new(0.9, 0, 0.18, 0), Position = UDim2.new(0.05, 0, 0.8, 0), ZIndex = 4, TextColor3 = Color3.fromRGB(255, 240, 170) }))
	local aim = { open = false, t = 0, value = 0, target = nil, kind = nil, lo = 0, hi = 1 }

	local function layoutZones()
		local S = math.max(1, speed.Value)
		local limit = player:GetAttribute("RopeLimit") or 20
		local lo = 0
		if aim.kind == "pet" and aim.target then lo = math.clamp((aim.target:GetAttribute("Weight") or 0) / S, 0, 1) end
		local hi = math.clamp(limit / S, 0, 1)
		aim.lo, aim.hi = lo, hi
		zShort.Position = UDim2.new(0, 0, 0, 0)
		zShort.Size = UDim2.new(lo, 0, 1, 0)
		zSnap.Position = UDim2.new(hi, 0, 0, 0)
		zSnap.Size = UDim2.new(1 - hi, 0, 1, 0)
		zLabels[1].Visible = lo > 0.18
		zLabels[1].Size = UDim2.new(lo, 0, 0.62, 0)
		zLabels[2].Position = UDim2.new(lo, 0, 0.19, 0)
		zLabels[2].Size = UDim2.new(math.max(0, hi - lo), 0, 0.62, 0)
		zLabels[2].Visible = hi - lo > 0.12
		zLabels[2].Text = (hi <= lo) and "" or "ОТЛИЧНО"
		zLabels[3].Visible = 1 - hi > 0.15
		zLabels[3].Position = UDim2.new(hi, 0, 0.19, 0)
		zLabels[3].Size = UDim2.new(1 - hi, 0, 0.62, 0)
		if aim.kind == "pet" then
			local w = aim.target and aim.target:GetAttribute("Weight") or 0
			mTitle.Text = "🪢 ЛОВИ: " .. aim.target.Name
			mInfo.Text = "вес " .. fmt(w) .. " • сила " .. fmt(S) .. " • трос " .. fmt(limit)
			if S < w then mHint.Text = "Слишком тяжёлый! Качай силу броска на чучеле 🎯" end
		else
			mTitle.Text = "🎯 ЧУЧЕЛО: КАЧАЙ СИЛУ"
			mInfo.Text = "сила " .. fmt(S) .. " • трос держит " .. fmt(limit)
			mHint.Text = "Чем сильнее бросок (но не в красное), тем больше прирост"
		end
	end
	local function closeMeter()
		aim.open = false
		meter.Visible = false
		UI.hintOverride = nil
	end
	local function openMeter(target, kind)
		aim.open, aim.t, aim.target, aim.kind = true, 0, target, kind
		mHint.Text = "Нажми ещё раз — бросок!"
		layoutZones()
		meter.Visible = true
		bounce(meterScale, 0.6)
		UI.hintOverride = "Лови момент: бегунок в зелёной зоне — бросай!"
	end
	CATCH.tug = nil
	local function onRope()
		if CATCH.tug then return end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		if not aim.open then
			local target, kind = findTarget(root)
			if not target then
				showNote("Подойди к чучелу 🎯 или к оглушённому питомцу 💫", Color3.fromRGB(255, 220, 90))
				return
			end
			openMeter(target, kind)
			return
		end
		-- бросок
		local value = aim.value
		closeMeter()
		local target = aim.target
		if not target or not target.Parent then return end
		local tool = char:FindFirstChild("Трос")
		if tool then
			local anim = Instance.new("StringValue")
			anim.Name = "toolanim"
			anim.Value = "Slash"
			anim.Parent = tool
		end
		R.Lasso:FireServer("throw", target, value)
	end
	local hooked = {}
	local function hookRope(tool)
		if tool:IsA("Tool") and tool.Name == "Трос" and not hooked[tool] then
			hooked[tool] = true
			tool.Activated:Connect(onRope)
			tool.Unequipped:Connect(closeMeter)
		end
	end
	local function watchRope(container)
		for _, c in ipairs(container:GetChildren()) do hookRope(c) end
		container.ChildAdded:Connect(hookRope)
	end
	watchRope(player:WaitForChild("Backpack"))
	if player.Character then watchRope(player.Character) end
	player.CharacterAdded:Connect(function(char)
		closeMeter()
		watchRope(char)
		watchRope(player:WaitForChild("Backpack"))
	end)

	-------------------------------------------------------------------
	-- ПЕРЕТЯГИВАНИЕ: держи «ТЯНИ!» (или кнопку мыши / палец) — натяжение растёт, отпусти — падает.
	-- Держи стрелку в зелёной зоне, пока не заполнится полоса. Питомец дёргает — следи!
	-------------------------------------------------------------------
	local tugUI = Instance.new("Frame")
	tugUI.AnchorPoint = Vector2.new(0.5, 0)
	tugUI.Position = UDim2.new(0.5, 0, 0.5, 0)
	tugUI.Size = UDim2.new(0.44, 0, 0.17, 0)
	tugUI.BackgroundTransparency = 1
	tugUI.Visible = false
	tugUI.Parent = gui
	local tugScale = withScale(tugUI)
	local tFace = HUD.chunky(tugUI, Color3.fromRGB(255, 120, 40), UDim.new(0.2, 0), 0.08)
	local tTitle = HUD.thin(label(tFace, { Text = "", Size = UDim2.new(0.92, 0, 0.2, 0), Position = UDim2.new(0.04, 0, 0.05, 0), ZIndex = 4 }), 2.5)
	local tens = Instance.new("Frame")
	tens.Position = UDim2.new(0.04, 0, 0.3, 0)
	tens.Size = UDim2.new(0.92, 0, 0.2, 0)
	tens.BackgroundColor3 = Color3.fromRGB(150, 150, 170)
	tens.ZIndex = 4
	tens.ClipsDescendants = true
	corner(tens, UDim.new(0.4, 0))
	outline(tens, 3)
	tens.Parent = tFace
	local tGreen = Instance.new("Frame")
	tGreen.BorderSizePixel = 0
	tGreen.BackgroundColor3 = Color3.fromRGB(80, 215, 90)
	tGreen.ZIndex = 5
	tGreen.Parent = tens
	local tRed = Instance.new("Frame")
	tRed.BorderSizePixel = 0
	tRed.BackgroundColor3 = Color3.fromRGB(235, 60, 55)
	tRed.ZIndex = 5
	tRed.Parent = tens
	HUD.thin(label(tens, { Text = "НАТЯЖЕНИЕ", Size = UDim2.new(0.4, 0, 0.6, 0), Position = UDim2.new(0.3, 0, 0.2, 0), ZIndex = 6 }), 1.5)
	local tNeedle = Instance.new("Frame")
	tNeedle.AnchorPoint = Vector2.new(0.5, 0.5)
	tNeedle.Size = UDim2.new(0.018, 0, 0.34, 0)
	tNeedle.Position = UDim2.new(0, 0, 0.4, 0)
	tNeedle.BackgroundColor3 = Color3.new(1, 1, 1)
	tNeedle.ZIndex = 8
	corner(tNeedle)
	outline(tNeedle, 2)
	tNeedle.Parent = tFace
	local prog = Instance.new("Frame")
	prog.Position = UDim2.new(0.04, 0, 0.58, 0)
	prog.Size = UDim2.new(0.6, 0, 0.14, 0)
	prog.BackgroundColor3 = Color3.fromRGB(40, 30, 20)
	prog.ZIndex = 4
	corner(prog)
	outline(prog, 2)
	prog.Parent = tFace
	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.new(0, 0, 1, 0)
	progFill.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
	progFill.ZIndex = 5
	corner(progFill)
	vgrad(progFill, Color3.new(1, 1, 1), Color3.fromRGB(200, 190, 140))
	progFill.Parent = prog
	local tSub = HUD.thin(label(tFace, { Text = "", Size = UDim2.new(0.6, 0, 0.16, 0), Position = UDim2.new(0.04, 0, 0.78, 0), ZIndex = 4, TextColor3 = Color3.fromRGB(255, 245, 190) }))
	-- большая кнопка «ТЯНИ!» (для телефона; на компьютере можно держать мышь)
	local pullBtn = Instance.new("TextButton")
	pullBtn.Text = ""
	pullBtn.AutoButtonColor = false
	pullBtn.BackgroundTransparency = 1
	pullBtn.Position = UDim2.new(0.68, 0, 0.55, 0)
	pullBtn.Size = UDim2.new(0.28, 0, 0.4, 0)
	pullBtn.ZIndex = 6
	pullBtn.Parent = tFace
	local pullFace = HUD.chunky(pullBtn, Color3.fromRGB(70, 200, 80), UDim.new(0.3, 0), 0.14)
	HUD.thin(label(pullFace, { Text = "💪 ТЯНИ!", Size = UDim2.new(0.86, 0, 0.7, 0), Position = UDim2.new(0.07, 0, 0.15, 0), ZIndex = 8 }), 2)
	HUD.press(pullBtn, pullFace, 0.14, 1.04)

	local tug = nil
	local function finishTug(ok)
		if not tug then return end
		tug = nil
		CATCH.tug = nil
		tugUI.Visible = false
		UI.hintOverride = nil
		R.Lasso:FireServer("tug", ok)
		if ok then
			screenFlash(Color3.fromRGB(255, 240, 150), 0.35, 0.5)
			confetti(30)
			playSound(SND_PING, 0.7, 1.1)
		else
			screenFlash(Color3.fromRGB(255, 40, 40), 0.4, 0.5)
			local r = CATCH.ropes[player]
			if r then snapFx(r) end
			clearRope(player)
		end
	end
	pullBtn.MouseButton1Down:Connect(function() if tug then tug.btn = true end end)
	pullBtn.MouseButton1Up:Connect(function() if tug then tug.btn = false end end)
	pullBtn.MouseLeave:Connect(function() if tug then tug.btn = false end end)
	UIS.InputBegan:Connect(function(input, processed)
		if not tug then return end
		if input.KeyCode == Enum.KeyCode.Space or (not processed and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch)) then
			tug.hold = true
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if not tug then return end
		if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			tug.hold = false
		end
	end)

	R.Lasso.OnClientEvent:Connect(function(action, a, b, c, d, e)
		if action == "rope" then
			-- a = игрок, b = часть цели, c = исход
			if typeof(a) == "Instance" and a:IsA("Player") then makeRope(a, b, c) end
			if c == "hit" and b then
				local dm = CATCH.dummies[b.Parent] or CATCH.dummies[b:FindFirstAncestorOfClass("Model")]
				if dm then task.delay(0.3, function() dm.wob = 1 end) end
			end
		elseif action == "ropeEnd" then
			if a and a ~= player then
				if b == "snap" and CATCH.ropes[a] then snapFx(CATCH.ropes[a]) end
				clearRope(a)
			elseif a == player then
				clearRope(player)
			end
		elseif action == "tug" then
			-- a = модель питомца, b = граница зелёной зоны, c = длительность, d = редкость, e = имя
			closeMeter()
			tug = { model = a, limit = b or 0.8, dur = c or 3, rarity = d or 1, name = e or "", tension = 0.2, progress = 0, hold = false, btn = false,
				nextJerk = os.clock() + 0.8, started = os.clock() }
			CATCH.tug = tug
			tTitle.Text = "🪢 ТЯНИ «" .. tug.name .. "»!"
			tGreen.Position = UDim2.new(0.35, 0, 0, 0)
			tGreen.Size = UDim2.new(tug.limit - 0.35, 0, 1, 0)
			tRed.Position = UDim2.new(tug.limit, 0, 0, 0)
			tRed.Size = UDim2.new(1 - tug.limit, 0, 1, 0)
			tugUI.Visible = true
			bounce(tugScale, 0.5)
			UI.hintOverride = "Держи натяжение в зелёной зоне!"
		end
	end)

	local function updateTug(dt, t)
		if not tug then return end
		local pulling = tug.hold or tug.btn
		tug.tension = tug.tension + (pulling and 0.95 or -0.8) * dt
		-- питомец дёргается: чем реже питомец, тем сильнее рывки
		if os.clock() > tug.nextJerk then
			tug.nextJerk = os.clock() + 0.5 + math.random() * (1.1 - math.min(0.5, tug.rarity * 0.06))
			local jerk = 0.07 + math.random() * (0.08 + tug.rarity * 0.025)
			tug.tension = tug.tension + jerk
			tTitle.Rotation = (math.random() - 0.5) * 6
			bounce(tugScale, 1.04)
		end
		tug.tension = math.clamp(tug.tension, 0, 1.05)
		local inGreen = tug.tension >= 0.35 and tug.tension <= tug.limit
		if inGreen then
			tug.progress = tug.progress + dt / tug.dur
			tSub.Text = "Отлично, тяни!"
			tSub.TextColor3 = Color3.fromRGB(170, 255, 160)
		elseif tug.tension < 0.35 then
			tug.progress = math.max(0, tug.progress - dt * 0.25 / tug.dur)
			tSub.Text = "Слабо! Питомец вырывается"
			tSub.TextColor3 = Color3.fromRGB(255, 220, 90)
		else
			tSub.Text = "ОСТОРОЖНО — трос порвётся!"
			tSub.TextColor3 = Color3.fromRGB(255, 110, 100)
		end
		tNeedle.Position = UDim2.new(0.04 + 0.92 * math.min(1, tug.tension), 0, 0.4, 0)
		tNeedle.Rotation = math.sin(t * 40) * tug.tension * 8
		progFill.Size = UDim2.new(math.clamp(tug.progress, 0, 1), 0, 1, 0)
		tTitle.Rotation = tTitle.Rotation * 0.85
		if tug.tension > tug.limit + 0.04 then
			finishTug(false)
		elseif tug.progress >= 1 then
			finishTug(true)
		elseif os.clock() - tug.started > 25 or not (tug.model and tug.model.Parent) then
			finishTug(false)
		end
	end

	CATCH.update = function(dt, t)
		local camPos = camera.CFrame.Position
		for model, a in pairs(CATCH.wild) do
			if model.Parent then
				if (a.pos - camPos).Magnitude < 220 then updateWild(a, dt, t) end
			else
				untrack(model)
			end
		end
		for _, d in pairs(CATCH.dummies) do
			if d.wob > 0.01 then
				d.wob = d.wob * math.max(0, 1 - dt * 2.2)
				d.phase = d.phase + dt * 14
				local cf = d.base * CFrame.Angles(math.sin(d.phase) * d.wob * 0.35, 0, math.cos(d.phase * 0.7) * d.wob * 0.15)
				for _, info in ipairs(d.parts) do info.p.CFrame = cf * info.off end
			end
		end
		updateRopes(dt, t)
		if aim.open then
			aim.t = aim.t + dt
			-- бегунок ходит туда-сюда (треугольная волна), скорость ~1 проход в 0.8 с
			local x = (aim.t / 0.8) % 2
			aim.value = (x > 1) and (2 - x) or x
			needle.Position = UDim2.new(0.04 + 0.92 * aim.value, 0, 0.6, 0)
			local good = aim.value >= aim.lo and aim.value <= aim.hi
			needle.BackgroundColor3 = good and Color3.new(1, 1, 1) or Color3.fromRGB(255, 200, 200)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root or not aim.target or not aim.target.Parent then
				closeMeter()
			else
				local tp = aim.target:GetPivot().Position
				if (tp - root.Position).Magnitude > CATCH.LASSO_RANGE + 12 then
					closeMeter()
					showNote("Цель слишком далеко", Color3.fromRGB(255, 200, 90))
				end
			end
		end
		updateTug(dt, t)
	end
end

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
	UI.update(dt, t)

	-- деньги «докручиваются» до нового значения
	shownMoney = shownMoney + (money.Value - shownMoney) * math.min(1, dt * 8)
	if math.abs(money.Value - shownMoney) < 1 then shownMoney = money.Value end
	HUD.money.value.Text = "$" .. fmt(math.floor(shownMoney + 0.5))

	-- авто-удар включён: бегает блик, пульсирует ореол, меч машет
	auto.shine.Offset = Vector2.new(autoOn and (((t * 0.8) % 3.2) - 1.2) or -1.2, 0)
	auto.aura.BackgroundTransparency = autoOn and (0.62 + math.sin(t * 5) * 0.18) or 1
	if autoOn then auto.icon.Rotation = math.sin(t * 9) * 28 end

	-- продавцы машут рукой каждые 4 секунды
	for _, kp in ipairs(keepers) do
		local tk = t + kp.offset
		local w = (tk % 4) < 1.6 and (2.6 + math.sin(tk * 9) * 0.35) or 0
		-- все детали правой руки поворачиваются вокруг плеча
		local shoulder = kp.base * CFrame.new(0, 1, 0)
		local move = shoulder * CFrame.Angles(0, 0, w) * shoulder:Inverse()
		for _, item in ipairs(kp.wave) do item.part.CFrame = move * item.base end
	end

	-- кристаллики вокруг яиц
	for i, list in pairs(halos) do
		local a = eggAnim[i]
		local visible = a and a.shell.Transparency < 0.5
		for _, h in ipairs(list) do
			if visible then
				local ang = h.a0 + t * 1.2
				h.p.Transparency = 0
				h.p.Color = a.shell.Color:Lerp(Color3.new(1, 1, 1), 0.3)
				h.p.CFrame = CFrame.new(a.base.Position + Vector3.new(math.cos(ang) * 5.2, h.h + math.sin(t * 2 + h.a0) * 0.6, math.sin(ang) * 5.2))
					* CFrame.Angles(t * 2, t * 3, math.rad(45))
			else
				h.p.Transparency = 1
			end
		end
	end

	-- питомцы на базах: прыжки и покачивание (только рядом с камерой)
	for model, a in pairs(displayAnim) do
		if model.Parent and (Vector3.new(a.pos.X, a.y, a.pos.Z) - camPos).Magnitude < 160 then
			updateRoamer(model, a, dt, t)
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

	-- дикие питомцы, верёвки, чучела, шкала броска, перетягивание
	CATCH.update(dt, t)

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
