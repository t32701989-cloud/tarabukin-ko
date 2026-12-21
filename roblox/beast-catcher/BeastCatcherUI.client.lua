--[[
	«МЕТКИЙ ЗВЕРОЛОВ» — клиент (интерфейс, прицел, полёт ножа, карты удачи, меню)
	Куда положить: StarterPlayer → StarterPlayerScripts → LocalScript.
	Сервер: BeastCatcher.server.lua → ServerScriptService → Script.

	Что здесь:
	  • прицел: наведи мышь на зверя (на телефоне — ближайший), зелёный круг — достаёшь,
	    красный — далеко; клик или тап — бросок. Кнопка «АВТО» кидает сама
	  • нож летит дугой и крутится, цифры урона, полоска здоровья над зверем
	  • карты удачи внизу: каждый бросок даёт карту, при поимке все карты срабатывают
	  • окно «ПОЙМАН!» с 3D-зверем, мутации (золотой, радужный, алмазный) со вспышкой
	  • меню: Ножи, Индекс (24 зверя), Зоны (открыть и телепорт), Загон (продать, места)
	  • звери бегают по каньону, в загоне подпрыгивают, манекены качаются от попаданий
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local FONT = Enum.Font.GothamBlack   -- жирный шрифт с кириллицей
local camera = workspace.CurrentCamera
local remotes = ReplicatedStorage:WaitForChild("BeastRemotes")
local R = {}
for _, name in ipairs({ "Notify", "Throw", "Hit", "Caught", "Card", "Train", "Sold", "OpenShop", "Offline",
	"ThrowAt", "BuyKnife", "EquipKnife", "UnlockZone", "Teleport", "BuySlot", "SellAnimal" }) do
	R[name] = remotes:WaitForChild(name)
end
workspace:WaitForChild("BeastWorld")   -- ждём, пока сервер построит карту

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
gui.Name = "BeastHUD"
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
	for _, a in ipairs(catalog.animals) do a.color = c3(a.color) end
	for _, z in ipairs(catalog.zones) do z.color = c3(z.color) end
	for _, c in ipairs(catalog.cards) do c.color = c3(c.color) end
	for _, r in ipairs(catalog.rarities) do r.color = c3(r.color) end
	for _, m in pairs(catalog.mutations) do m.color = c3(m.color) end
end
local CARD_BY_ID = {}
for _, c in ipairs(catalog.cards) do CARD_BY_ID[c.id] = c end
local stats = player:WaitForChild("leaderstats")
local money = stats:WaitForChild("Деньги")
local caughtStat = stats:WaitForChild("Поймано")
local function csvList(attr)
	local out = {}
	for v in string.gmatch(player:GetAttribute(attr) or "", "[^,]+") do table.insert(out, v) end
	return out
end
local function csvSet(attr)
	local set = {}
	for v in string.gmatch(player:GetAttribute(attr) or "", "[^,]+") do set[v] = true end
	return set
end
local function A(name, default) return player:GetAttribute(name) or default end
local GREEN = Color3.fromRGB(80, 220, 90)
local RED = Color3.fromRGB(255, 70, 70)
local GOLD = Color3.fromRGB(255, 200, 50)
local SND_THROW = "rbxasset://sounds/swoosh.wav"
local SND_CATCH = "rbxasset://sounds/victory.wav"

-- плашки внизу слева: поймано, дальность, загон, деньги (+ доход)
HUD.caught = HUD.pill(0.6, "🐾", Color3.fromRGB(255, 140, 40), "ПОЙМАНО")
HUD.range = HUD.pill(0.675, "🎯", Color3.fromRGB(80, 170, 255), "ДАЛЬНОСТЬ")
HUD.pen = HUD.pill(0.75, "🏡", Color3.fromRGB(255, 110, 190), "ЗАГОН")
HUD.money = HUD.pill(0.825, "$", Color3.fromRGB(80, 210, 70), "ДЕНЬГИ")
HUD.pen.fill.Visible = true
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
end
local lastMoney = money.Value
local lastRange = A("Range", 22)
local function refreshStats()
	local inc = A("Income", 0)
	HUD.income.Text = "+$" .. fmt(inc) .. "/с"
	HUD.money.value.Text = "$" .. spaced(money.Value)
	HUD.caught.value.Text = spaced(caughtStat.Value)
	local range = A("Range", 22)
	HUD.range.value.Text = range .. " м"
	if range > lastRange then
		HUD.gain(HUD.range, "+" .. (range - lastRange))
		bounce(HUD.range.scale, 1.15)
	end
	lastRange = range
	local n, cap = A("PenCount", 0), A("Cap", 6)
	HUD.pen.value.Text = n .. " / " .. cap
	HUD.pen.fill.Size = UDim2.new(math.clamp(n / math.max(1, cap), 0, 1), 0, 1, 0)
	HUD.pen.rim.Color = (n >= cap) and RED or HUD.pen.accent
	local diff = money.Value - lastMoney
	if diff > math.max(inc * 1.5, 1) then
		HUD.gain(HUD.money, "+$" .. fmt(diff))
		bounce(HUD.money.scale, 1.12)
	end
	lastMoney = money.Value
end
money.Changed:Connect(refreshStats)
caughtStat.Changed:Connect(function()
	refreshStats()
	bounce(HUD.caught.scale, 1.2)
	HUD.gain(HUD.caught, "+1")
end)
for _, a in ipairs({ "Income", "PenCount", "Cap", "Range" }) do player:GetAttributeChangedSignal(a):Connect(refreshStats) end
refreshStats()

---------------------------------------------------------------------
-- ИНТЕРФЕЙС: табличка зоны сверху, кнопки, карты удачи
---------------------------------------------------------------------
local UI = { artSpin = {} }
do
	-- ТАБЛИЧКА ЗОНЫ сверху по центру: где ты и что дальше
	local plate = Instance.new("Frame")
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.Position = UDim2.new(0.5, 0, 0.02, 0)
	plate.SizeConstraint = Enum.SizeConstraint.RelativeYY
	plate.Size = UDim2.new(0.5, 0, 0.09, 0)
	plate.BackgroundTransparency = 1
	plate.Parent = gui
	local face, edge = HUD.chunky(plate, Color3.fromRGB(110, 200, 70), UDim.new(0.3, 0), 0.1)
	local bubble, icon = iconBubble(plate, "🐾", Color3.fromRGB(110, 200, 70), UDim2.new(1.25, 0, 1.25, 0), UDim2.new(0, -18, -0.12, 0))
	bubble.ZIndex = 6
	icon.ZIndex = 7
	local title = label(face, { Text = "", Size = UDim2.new(0.7, 0, 0.56, 0), Position = UDim2.new(0.24, 0, 0.08, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local info = HUD.thin(label(face, { Text = "", Size = UDim2.new(0.72, 0, 0.3, 0), Position = UDim2.new(0.24, 0, 0.62, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4,
		TextColor3 = Color3.fromRGB(255, 245, 200) }), 2)
	local hint = HUD.thin(label(gui, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.122, 0), Size = UDim2.new(0.5, 0, 0.03, 0),
		TextColor3 = Color3.fromRGB(255, 250, 220) }), 2.5)
	local scale = withScale(plate)
	local shown = -1
	UI.zonePlate = {}
	function UI.zonePlate.update(z)
		local k = (z < 0) and 0 or math.clamp(math.floor(z / 64) + 1, 1, #catalog.zones)
		local open = A("Zone", 1)
		local nextZ = catalog.zones[open + 1]
		local r = A("Range", 22)
		if nextZ then
			hint.Text = "Следующая зона " .. (open + 1) .. ": $" .. fmt(nextZ.price) .. "  •  🎯 " .. nextZ.range .. ((r >= nextZ.range) and " ✓" or (" (у тебя " .. r .. ")"))
		else
			hint.Text = "Все зоны открыты! Лови драконов 🐉"
		end
		if k == shown then return end
		shown = k
		local color = (k == 0) and Color3.fromRGB(255, 170, 40) or catalog.zones[k].color:Lerp(Color3.new(0, 0, 0), 0.15)
		face.BackgroundColor3 = color
		edge.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.5)
		local inner = bubble:FindFirstChildOfClass("Frame")
		if inner then inner.BackgroundColor3 = color end
		if k == 0 then
			icon.Text = "🏡"
			title.Text = "ПЛОЩАДЬ"
			info.Text = "загоны • ножи • манекены"
		else
			local zc = catalog.zones[k]
			icon.Text = ({ "🐷", "🐐", "🦊", "🐧", "🦁", "🐼", "🦖", "🐉" })[k] or "🐾"
			title.Text = "ЗОНА " .. k .. " • " .. string.upper(zc.name)
			local a1, a3 = catalog.animals[(k - 1) * 3 + 1], catalog.animals[(k - 1) * 3 + 3]
			info.Text = "звери: " .. a1.name .. " … " .. a3.name .. ((k > open) and "  🔒" or "")
		end
		bounce(scale, 1.2)
	end
end

do
	-- кнопки меню: широкие слева, «АВТО» справа
	local function wideButton(pos, icon, title, color, subText)
		local b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundTransparency = 1
		b.SizeConstraint = Enum.SizeConstraint.RelativeYY
		b.Size = UDim2.new(0.3, 0, 0.075, 0)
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
	UI.knifeBtn, UI.knifeSub = wideButton(UDim2.new(0.02, 0, 0.2, 0), "🔪", "Ножи", Color3.fromRGB(255, 150, 40), "")
	UI.indexBtn, UI.indexSub = wideButton(UDim2.new(0.02, 0, 0.29, 0), "📖", "Индекс", Color3.fromRGB(60, 140, 255), "")
	UI.zonesBtn, UI.zonesSub = wideButton(UDim2.new(0.02, 0, 0.38, 0), "🗺", "Зоны", Color3.fromRGB(110, 200, 70), "")
	UI.penBtn, UI.penSub = wideButton(UDim2.new(0.02, 0, 0.47, 0), "🏡", "Загон", Color3.fromRGB(235, 90, 160), "")
	local function refreshButtons()
		local k = A("Knife", 1)
		UI.knifeSub.Text = catalog.knives[k].name .. " • ⚔" .. fmt(catalog.knives[k].dmg)
		local n = 0
		for _ in pairs(csvSet("Found")) do n = n + 1 end
		UI.indexSub.Text = "найдено " .. n .. " / " .. #catalog.animals
		UI.zonesSub.Text = "открыто " .. A("Zone", 1) .. " / " .. #catalog.zones
		UI.penSub.Text = "продать • телепорт"
	end
	for _, a in ipairs({ "Knife", "Found", "Zone" }) do player:GetAttributeChangedSignal(a):Connect(refreshButtons) end
	refreshButtons()

	-- «АВТО»: справа, круглая кнопка с подписью ВКЛ/ВЫКЛ
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.SizeConstraint = Enum.SizeConstraint.RelativeYY
	b.Size = UDim2.new(0.11, 0, 0.11, 0)
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(0.985, 0, 0.42, 0)
	local face, edge = HUD.chunky(b, Color3.fromRGB(110, 105, 135), UDim.new(0.26, 0), 0.1)
	local ic = Instance.new("TextLabel")
	ic.BackgroundTransparency = 1
	ic.Size = UDim2.new(0.7, 0, 0.56, 0)
	ic.Position = UDim2.new(0.15, 0, 0.06, 0)
	ic.Text = "🔪"
	ic.TextScaled = true
	ic.Font = FONT
	ic.ZIndex = 4
	ic.Parent = face
	local state = label(face, { Text = "АВТО", Size = UDim2.new(0.9, 0, 0.3, 0), Position = UDim2.new(0.05, 0, 0.64, 0), ZIndex = 5 })
	HUD.press(b, face, 0.1, 1.08)
	b.Parent = gui
	UI.auto = { on = false, icon = ic }
	b.MouseButton1Click:Connect(function()
		UI.auto.on = not UI.auto.on
		local c = UI.auto.on and Color3.fromRGB(70, 200, 80) or Color3.fromRGB(110, 105, 135)
		face.BackgroundColor3 = c
		edge.BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.5)
		state.Text = UI.auto.on and "АВТО ✓" or "АВТО"
		playSound(SND_TICK, 0.6, UI.auto.on and 1.4 or 1)
	end)
	-- подсказка снизу справа
	HUD.thin(label(gui, { Text = "Наведи на зверя и кликни — бросок!", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.985, 0, 0.555, 0),
		Size = UDim2.new(0.2, 0, 0.026, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(255, 250, 220) }), 2)
end

---------------------------------------------------------------------
-- КАРТЫ УДАЧИ: веер из трёх карт внизу по центру
---------------------------------------------------------------------
local HAND = { cards = {} }
do
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 0.975, 0)
	holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
	holder.Size = UDim2.new(0.42, 0, 0.17, 0)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	HAND.holder = holder
	local caption = HUD.thin(label(holder, { Text = "КАРТЫ УДАЧИ — сработают при поимке", Size = UDim2.new(1, 0, 0.13, 0), Position = UDim2.new(0, 0, -0.17, 0),
		TextColor3 = Color3.fromRGB(255, 245, 200) }), 2)
	HAND.caption = caption
	-- пустые места под карты
	for i = 1, catalog.hand do
		local slot = Instance.new("Frame")
		slot.AnchorPoint = Vector2.new(0.5, 0)
		slot.Position = UDim2.new((i - 0.5) / catalog.hand, 0, 0, 0)
		slot.Size = UDim2.new(0.29, 0, 1, 0)
		slot.BackgroundColor3 = Color3.fromRGB(20, 18, 34)
		slot.BackgroundTransparency = 0.6
		corner(slot, UDim.new(0.12, 0))
		local st = outline(slot, 2, Color3.new(1, 1, 1))
		st.Transparency = 0.6
		label(slot, { Text = "?", Size = UDim2.new(0.5, 0, 0.4, 0), Position = UDim2.new(0.25, 0, 0.3, 0), TextTransparency = 0.6 }):FindFirstChildOfClass("UIStroke").Transparency = 0.8
		slot.Parent = holder
	end
	local function makeCard(id)
		local c = CARD_BY_ID[id]
		if not c then return nil end
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.new(0.29, 0, 1, 0)
		f.BackgroundTransparency = 1
		f.ZIndex = 10
		local face = HUD.chunky(f, c.color, UDim.new(0.12, 0), 0.05)
		local ic = Instance.new("TextLabel")
		ic.BackgroundTransparency = 1
		ic.Size = UDim2.new(0.62, 0, 0.42, 0)
		ic.Position = UDim2.new(0.19, 0, 0.06, 0)
		ic.Text = c.icon
		ic.TextScaled = true
		ic.Font = FONT
		ic.ZIndex = 4
		ic.Parent = face
		label(face, { Text = c.name, Size = UDim2.new(0.9, 0, 0.18, 0), Position = UDim2.new(0.05, 0, 0.5, 0), ZIndex = 4 })
		HUD.thin(label(face, { Text = c.desc, Size = UDim2.new(0.9, 0, 0.22, 0), Position = UDim2.new(0.05, 0, 0.7, 0), ZIndex = 4, TextWrapped = true,
			TextColor3 = Color3.fromRGB(255, 250, 225) }), 2)
		local sweep = HUD.sweeper(face, UDim.new(0.12, 0))
		f.Parent = holder
		return { frame = f, scale = withScale(f), sweep = sweep, icon = ic, id = id }
	end
	local function layout(instant)
		local n = #HAND.cards
		for i, rec in ipairs(HAND.cards) do
			local x = (i - 0.5) / catalog.hand
			local rot = (n > 1) and ((i - (n + 1) / 2) * 6) or 0
			local goal = { Position = UDim2.new(x, 0, 0.5, math.abs(rot) * 0.6), Rotation = rot }
			if instant then
				rec.frame.Position = goal.Position
				rec.frame.Rotation = rot
			else
				TweenService:Create(rec.frame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), goal):Play()
			end
		end
	end
	-- новая карта влетает сверху, старейшая улетает, если рука полна
	function HAND.add(id)
		local rec = makeCard(id)
		if not rec then return end
		if #HAND.cards >= catalog.hand then
			local old = table.remove(HAND.cards, 1)
			TweenService:Create(old.frame, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = old.frame.Position + UDim2.new(-0.35, 0, 0.2, 0), Rotation = -40 }):Play()
			TweenService:Create(old.scale, TweenInfo.new(0.3), { Scale = 0 }):Play()
			Debris:AddItem(old.frame, 0.32)
		end
		table.insert(HAND.cards, rec)
		rec.frame.Position = UDim2.new((#HAND.cards - 0.5) / catalog.hand, 0, -1.4, 0)
		rec.frame.Rotation = 25
		rec.scale.Scale = 0.4
		TweenService:Create(rec.scale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		layout(false)
		task.delay(0.35, function() rec.sweep(0.6) end)
		if id == "rainbow" or id == "diamond" or id == "giant" then
			playSound(SND_PING, 0.55, 1.5)
			screenFlash(CARD_BY_ID[id].color, 0.75, 0.4)
		else
			playSound(SND_TICK, 0.5, 1.6)
		end
	end
	-- поимка: все карты подпрыгивают, вспыхивают и улетают вверх
	function HAND.fire()
		for i, rec in ipairs(HAND.cards) do
			task.delay((i - 1) * 0.08, function()
				rec.sweep(0.4)
				TweenService:Create(rec.scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.3 }):Play()
				task.delay(0.25, function()
					TweenService:Create(rec.frame, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
						{ Position = UDim2.new(0.5, 0, -3, 0), Rotation = (math.random() - 0.5) * 60 }):Play()
					TweenService:Create(rec.scale, TweenInfo.new(0.4), { Scale = 0.3 }):Play()
					Debris:AddItem(rec.frame, 0.45)
				end)
			end)
		end
		HAND.cards = {}
	end
	-- при входе — карты, что уже в руке
	for _, id in ipairs(csvList("Hand")) do
		local rec = makeCard(id)
		if rec then table.insert(HAND.cards, rec) end
	end
	layout(true)
	R.Card.OnClientEvent:Connect(function(id)
		if id == "" then HAND.fire() else HAND.add(id) end
	end)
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
	-- НОЖИ: 12 ножей, покупаются по порядку; купленные можно брать в руку
	-------------------------------------------------------------------
	function UI.openKnives(keep)
		local m = money.Value
		local cur, maxK = A("Knife", 1), A("KnifeMax", 1)
		openMenu("knives", "🔪 ЛАВКА НОЖЕЙ", Color3.fromRGB(255, 150, 40), "Чем сильнее нож, тем быстрее ловишь редких зверей", keep and UI.current == "knives")
		grid(body, UDim2.new(0.155, 0, 0.47, 0), UDim2.new(0.012, 0, 0.03, 0), 6)
		for i, k in ipairs(catalog.knives) do
			local owned = i <= maxK
			local isNext = i == maxK + 1
			local card = panel(body, { LayoutOrder = i }, (i == cur) and Color3.fromRGB(95, 120, 70) or (owned and Color3.fromRGB(60, 54, 95) or Color3.fromRGB(42, 38, 64)), keep)
			if i == cur then
				local st = card:FindFirstChildOfClass("UIStroke")
				if st then st.Color = Color3.fromRGB(255, 235, 90) st.Thickness = 4 end
			end
			local tier = math.min(6, math.floor((i - 1) / 2) + 1)
			rarityTile(card, tier, not owned and not isNext, 0.5)
			artIcon(card, "Knife" .. i, not owned and not isNext, UDim2.new(0.5, 0, 0.28, 0), UDim2.new(0.86, 0, 0.5, 0))
			label(card, { Text = k.name, Size = UDim2.new(0.92, 0, 0.1, 0), Position = UDim2.new(0.04, 0, 0.555, 0), ZIndex = 26 })
			HUD.thin(label(card, { Text = "⚔ урон " .. fmt(k.dmg), Size = UDim2.new(0.9, 0, 0.085, 0), Position = UDim2.new(0.05, 0, 0.66, 0), ZIndex = 26,
				TextColor3 = Color3.fromRGB(255, 200, 150) }), 2)
			local text, color
			if i == cur then text, color = "✓ В РУКЕ", Color3.fromRGB(255, 190, 40)
			elseif owned then text, color = "ВЗЯТЬ", Color3.fromRGB(70, 140, 255)
			elseif isNext then text, color = "$" .. fmt(k.price), (m >= k.price) and Color3.fromRGB(70, 200, 80) or Color3.fromRGB(110, 105, 135)
			else text, color = "🔒 $" .. fmt(k.price), Color3.fromRGB(80, 76, 100) end
			local btn = smallButton(card, text, color, UDim2.new(0.07, 0, 0.78, 0), UDim2.new(0.86, 0, 0.17, 0))
			btn.MouseButton1Click:Connect(function()
				if owned then
					if i ~= cur then R.EquipKnife:FireServer(i) playSound(SND_TICK, 0.6, 1.3) end
				elseif isNext then
					if money.Value < k.price then
						playSound(SND_OOF, 0.4)
						return
					end
					R.BuyKnife:FireServer(i)
					playSound(SND_PING, 0.5, 1.2)
					confetti(16, 45)
				else
					playSound(SND_OOF, 0.3)
				end
			end)
		end
	end

	-------------------------------------------------------------------
	-- ИНДЕКС: 24 зверя (не пойманные — чёрный силуэт)
	-------------------------------------------------------------------
	function UI.openIndex()
		local found = csvSet("Found")
		local n = 0
		for _ in pairs(found) do n = n + 1 end
		openMenu("index", "📖 ИНДЕКС ЗВЕРЕЙ", Color3.fromRGB(60, 140, 255), "Поймано " .. n .. " из " .. #catalog.animals .. " видов — в дальних зонах живут драконы!")
		local scroll = Instance.new("ScrollingFrame")
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.Size = UDim2.new(1, 0, 1, 0)
		scroll.CanvasSize = UDim2.new(0, 0, 1.55, 0)
		scroll.ScrollBarThickness = 8
		scroll.ZIndex = 23
		scroll.Parent = body
		grid(scroll, UDim2.new(0.118, 0, 0.3, 0), UDim2.new(0.008, 0, 0.018, 0), 8)
		for i, a in ipairs(catalog.animals) do
			local got = found[tostring(i)]
			local rar = catalog.rarities[a.rarity]
			local card = panel(scroll, { LayoutOrder = i }, got and Color3.fromRGB(60, 54, 95) or Color3.fromRGB(38, 34, 60))
			rarityTile(card, a.rarity, not got, 0.6)
			artIcon(card, "Animal" .. i, not got, UDim2.new(0.5, 0, 0.33, 0), UDim2.new(0.86, 0, 0.6, 0))
			label(card, { Text = got and a.name or "???", Size = UDim2.new(0.92, 0, 0.13, 0), Position = UDim2.new(0.04, 0, 0.67, 0), ZIndex = 26 })
			HUD.thin(label(card, { Text = got and ("+$" .. fmt(a.income) .. "/с") or ("зона " .. a.zone), Size = UDim2.new(0.9, 0, 0.11, 0),
				Position = UDim2.new(0.05, 0, 0.82, 0), ZIndex = 26, TextColor3 = rar.color }), 2)
		end
	end

	-------------------------------------------------------------------
	-- ЗОНЫ: открыть следующую или прыгнуть на мост открытой
	-------------------------------------------------------------------
	function UI.openZones(keep)
		local open, r, m = A("Zone", 1), A("Range", 22), money.Value
		openMenu("zones", "🗺 ЗОНЫ КАНЬОНА", Color3.fromRGB(110, 200, 70), "Новая зона = новые звери. Нужны деньги и дальность броска", keep and UI.current == "zones")
		grid(body, UDim2.new(0.235, 0, 0.47, 0), UDim2.new(0.012, 0, 0.03, 0), 4)
		for k, z in ipairs(catalog.zones) do
			local isOpen = k <= open
			local isNext = k == open + 1
			local card = panel(body, { LayoutOrder = k }, isOpen and z.color:Lerp(Color3.fromRGB(40, 36, 66), 0.45) or Color3.fromRGB(42, 38, 64), keep)
			-- три зверя этой зоны
			for j = 1, 3 do
				local id = (k - 1) * 3 + j
				local slot = Instance.new("Frame")
				slot.Position = UDim2.new(0.04 + (j - 1) * 0.31, 0, 0.05, 0)
				slot.Size = UDim2.new(0.3, 0, 0.36, 0)
				slot.BackgroundColor3 = catalog.rarities[catalog.animals[id].rarity].color:Lerp(Color3.fromRGB(30, 26, 50), 0.5)
				slot.ZIndex = 24
				corner(slot, UDim.new(0.2, 0))
				outline(slot, 2)
				slot.Parent = card
				artIcon(slot, "Animal" .. id, not isOpen and not isNext, UDim2.new(0.5, 0, 0.42, 0), UDim2.new(0.95, 0, 0.8, 0))
				HUD.thin(label(slot, { Text = catalog.weights[j] .. "%", Size = UDim2.new(0.9, 0, 0.26, 0), Position = UDim2.new(0.05, 0, 0.74, 0), ZIndex = 27,
					TextColor3 = Color3.fromRGB(255, 245, 170) }), 2)
			end
			label(card, { Text = k .. ". " .. z.name, Size = UDim2.new(0.92, 0, 0.12, 0), Position = UDim2.new(0.04, 0, 0.44, 0), ZIndex = 26 })
			local need = (k == 1) and "стартовая зона" or ("🎯 " .. z.range .. " м" .. ((r >= z.range) and " ✓" or "") .. "   $" .. fmt(z.price))
			HUD.thin(label(card, { Text = need, Size = UDim2.new(0.92, 0, 0.09, 0), Position = UDim2.new(0.04, 0, 0.58, 0), ZIndex = 26,
				TextColor3 = (r >= z.range) and Color3.fromRGB(170, 255, 170) or Color3.fromRGB(255, 190, 170) }), 2)
			local text, color
			if isOpen then text, color = "ТЕЛЕПОРТ ➜", Color3.fromRGB(70, 140, 255)
			elseif isNext then
				local can = (m >= z.price) and (r >= z.range)
				text, color = "ОТКРЫТЬ", can and Color3.fromRGB(70, 200, 80) or Color3.fromRGB(110, 105, 135)
			else text, color = "🔒", Color3.fromRGB(80, 76, 100) end
			local btn = smallButton(card, text, color, UDim2.new(0.07, 0, 0.72, 0), UDim2.new(0.86, 0, 0.2, 0))
			btn.MouseButton1Click:Connect(function()
				if isOpen then
					R.Teleport:FireServer(k)
					playSound(SND_TICK, 0.6, 1.4)
					closeMenu()
				elseif isNext then
					R.UnlockZone:FireServer(k)
				else
					playSound(SND_OOF, 0.3)
				end
			end)
		end
	end

	-------------------------------------------------------------------
	-- ЗАГОН: твои звери (продать), +2 места, телепорт домой
	-------------------------------------------------------------------
	function UI.openPen(keep)
		local n, cap = A("PenCount", 0), A("Cap", 6)
		openMenu("pen", "🏡 МОЙ ЗАГОН", Color3.fromRGB(235, 90, 160), "Звери приносят деньги каждую секунду — даже когда ты не в игре (до 6 часов)", keep and UI.current == "pen")
		local top = Instance.new("Frame")
		top.BackgroundTransparency = 1
		top.Size = UDim2.new(1, 0, 0.11, 0)
		top.ZIndex = 23
		top.Parent = body
		label(top, { Text = "Мест: " .. n .. " / " .. cap .. "   •   доход +$" .. fmt(A("Income", 0)) .. "/с", Size = UDim2.new(0.44, 0, 0.7, 0), Position = UDim2.new(0, 0, 0.15, 0),
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 24 })
		local price = catalog.slotPrices[(cap - catalog.penStart) / 2 + 1]
		local slotBtn = smallButton(top, price and ("+2 места  $" .. fmt(price)) or "Мест максимум", (price and money.Value >= price) and Color3.fromRGB(70, 200, 80) or Color3.fromRGB(110, 105, 135),
			UDim2.new(0.46, 0, 0, 0), UDim2.new(0.26, 0, 1, 0))
		slotBtn.MouseButton1Click:Connect(function()
			if price and money.Value >= price then
				R.BuySlot:FireServer()
				playSound(SND_PING, 0.5, 1.2)
			else
				playSound(SND_OOF, 0.4)
			end
		end)
		local homeBtn = smallButton(top, "ДОМОЙ ➜", Color3.fromRGB(70, 140, 255), UDim2.new(0.74, 0, 0, 0), UDim2.new(0.26, 0, 1, 0))
		homeBtn.MouseButton1Click:Connect(function()
			R.Teleport:FireServer("home")
			playSound(SND_TICK, 0.6, 1.4)
			closeMenu()
		end)
		local list = Instance.new("ScrollingFrame")
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.Position = UDim2.new(0, 0, 0.14, 0)
		list.Size = UDim2.new(1, 0, 0.86, 0)
		list.CanvasSize = UDim2.new(0, 0, (n > 12) and 1.4 or 1, 0)
		list.ScrollBarThickness = 8
		list.ZIndex = 23
		list.Parent = body
		grid(list, UDim2.new(0.155, 0, (n > 12) and 0.32 or 0.46, 0), UDim2.new(0.01, 0, 0.025, 0), 6)
		local mine = {}
		for _, model in ipairs(CollectionService:GetTagged("PenAnimal")) do
			if model:GetAttribute("Owner") == player.UserId then table.insert(mine, model) end
		end
		table.sort(mine, function(a, b) return (a:GetAttribute("Slot") or 0) < (b:GetAttribute("Slot") or 0) end)
		if #mine == 0 then
			label(list, { Text = "Пока пусто — иди в каньон и лови зверей!", Size = UDim2.new(0.8, 0, 0.08, 0), ZIndex = 24 })
		end
		for _, model in ipairs(mine) do
			local sp, slot = model:GetAttribute("Sp"), model:GetAttribute("Slot")
			local a = catalog.animals[sp]
			local mut = catalog.mutations[model:GetAttribute("Mut") or ""]
			local card = panel(list, { LayoutOrder = slot }, Color3.fromRGB(60, 54, 95), keep)
			if mut then
				local st = card:FindFirstChildOfClass("UIStroke")
				if st then st.Color = mut.color st.Thickness = 4 end
			end
			rarityTile(card, a.rarity, false, 0.48)
			artIcon(card, "Animal" .. sp, false, UDim2.new(0.5, 0, 0.27, 0), UDim2.new(0.86, 0, 0.48, 0))
			label(card, { Text = (mut and (mut.name .. " ") or "") .. a.name, Size = UDim2.new(0.92, 0, 0.1, 0), Position = UDim2.new(0.04, 0, 0.535, 0), ZIndex = 26,
				TextColor3 = mut and mut.color or Color3.new(1, 1, 1) })
			HUD.thin(label(card, { Text = "+$" .. fmt(model:GetAttribute("Inc") or 0) .. "/с  ×" .. string.format("%.2f", model:GetAttribute("Size") or 1), Size = UDim2.new(0.92, 0, 0.085, 0),
				Position = UDim2.new(0.04, 0, 0.645, 0), ZIndex = 26, TextColor3 = Color3.fromRGB(150, 255, 150) }), 2)
			local sell = smallButton(card, "ПРОДАТЬ $" .. fmt((model:GetAttribute("Inc") or 0) * catalog.sellMult), Color3.fromRGB(235, 120, 50),
				UDim2.new(0.06, 0, 0.77, 0), UDim2.new(0.88, 0, 0.18, 0))
			sell.MouseButton1Click:Connect(function()
				R.SellAnimal:FireServer(slot)
				playSound(SND_PING, 0.5, 1.3)
			end)
		end
	end

	-- кнопки и обновление открытых окон
	local function toggle(kind, fn)
		return function() if UI.current == kind then closeMenu() else fn() end end
	end
	UI.knifeBtn.MouseButton1Click:Connect(toggle("knives", UI.openKnives))
	UI.indexBtn.MouseButton1Click:Connect(toggle("index", UI.openIndex))
	UI.zonesBtn.MouseButton1Click:Connect(toggle("zones", UI.openZones))
	UI.penBtn.MouseButton1Click:Connect(toggle("pen", UI.openPen))
	R.OpenShop.OnClientEvent:Connect(function() UI.openKnives() end)
	local function refreshOpen()
		if UI.current == "knives" then UI.openKnives(true)
		elseif UI.current == "zones" then UI.openZones(true)
		elseif UI.current == "pen" then task.defer(UI.openPen, true) end
	end
	for _, a in ipairs({ "Knife", "KnifeMax", "Zone", "PenCount", "Cap", "Range" }) do player:GetAttributeChangedSignal(a):Connect(refreshOpen) end
	-- цены перекрашиваются, когда денег начинает хватать
	local lastSig = ""
	money.Changed:Connect(function()
		if UI.current ~= "knives" and UI.current ~= "zones" and UI.current ~= "pen" then return end
		local sig = UI.current
		local m = money.Value
		for _, k in ipairs(catalog.knives) do sig = sig .. ((m >= k.price) and "1" or "0") end
		for _, z in ipairs(catalog.zones) do sig = sig .. ((m >= z.price) and "1" or "0") end
		for _, p in ipairs(catalog.slotPrices) do sig = sig .. ((m >= p) and "1" or "0") end
		if sig ~= lastSig then
			lastSig = sig
			refreshOpen()
		end
	end)
	UI.closeMenu = closeMenu
end

---------------------------------------------------------------------
-- ОКНО «ПОЙМАН!» и большой баннер
---------------------------------------------------------------------
local CATCH = {}
do
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.new(0.5, 0, 0.36, 0)
	frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	frame.Size = UDim2.new(0.62, 0, 0.24, 0)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.ZIndex = 30
	frame.Parent = gui
	local face, edge, rim = HUD.chunky(frame, Color3.fromRGB(255, 150, 40), UDim.new(0.18, 0), 0.07, Color3.new(1, 1, 1))
	-- лучи за картинкой
	local rays = Instance.new("TextLabel")
	rays.BackgroundTransparency = 1
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.new(0.2, 0, 0.5, 0)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeYY
	rays.Size = UDim2.new(1.5, 0, 1.5, 0)
	rays.Text = "✸"
	rays.TextScaled = true
	rays.Font = FONT
	rays.TextColor3 = Color3.fromRGB(255, 250, 200)
	rays.TextTransparency = 0.45
	rays.ZIndex = 3
	rays.Parent = frame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.new(0.2, 0, 0.47, 0)
	vp.SizeConstraint = Enum.SizeConstraint.RelativeYY
	vp.Size = UDim2.new(1.15, 0, 1.15, 0)
	vp.Ambient = Color3.fromRGB(190, 190, 200)
	vp.LightDirection = Vector3.new(-0.4, -1, 0.6)
	vp.ZIndex = 6
	vp.Parent = frame
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	local big = label(face, { Text = "", Size = UDim2.new(0.56, 0, 0.3, 0), Position = UDim2.new(0.39, 0, 0.1, 0), ZIndex = 5 })
	local name = label(face, { Text = "", Size = UDim2.new(0.56, 0, 0.24, 0), Position = UDim2.new(0.39, 0, 0.42, 0), ZIndex = 5 })
	local small = HUD.thin(label(face, { Text = "", Size = UDim2.new(0.56, 0, 0.17, 0), Position = UDim2.new(0.39, 0, 0.7, 0), ZIndex = 5,
		TextColor3 = Color3.fromRGB(200, 255, 190) }), 2)
	local scale = withScale(frame)
	local sweep = HUD.sweeper(face, UDim.new(0.18, 0))
	local token = 0
	CATCH.spin = nil
	local function pop(color, hold)
		token = token + 1
		local my = token
		face.BackgroundColor3 = color
		edge.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.5)
		frame.Visible = true
		frame.Rotation = -5
		scale.Scale = 0.2
		TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(frame, TweenInfo.new(0.8, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
		task.delay(0.3, function() sweep(0.8) end)
		task.delay(hold, function()
			if my ~= token then return end
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
			task.delay(0.26, function() if my == token then frame.Visible = false CATCH.spin = nil end end)
		end)
	end
	function CATCH.show(sp, mut, size, income, sold, cards)
		for _, c in ipairs(vp:GetChildren()) do
			if c:IsA("Model") then c:Destroy() end
		end
		local a = catalog.animals[sp]
		local m = catalog.mutations[mut or ""]
		local src = ReplicatedStorage:FindFirstChild("ItemArt") and ReplicatedStorage.ItemArt:FindFirstChild("Animal" .. sp)
		if src then
			local model = src:Clone()
			if m then
				for i, p in ipairs(model:GetDescendants()) do
					if p:IsA("BasePart") and p.Name ~= "Eye" then
						if mut == "gold" then p.Color = Color3.fromRGB(255, 200, 40):Lerp(Color3.fromRGB(255, 240, 150), (i % 3) / 4) p.Material = Enum.Material.Foil
						elseif mut == "rainbow" then p.Color = Color3.fromHSV((i * 0.07) % 1, 0.6, 1)
						else p.Color = p.Color:Lerp(Color3.fromRGB(150, 240, 255), 0.7) p.Material = Enum.Material.Glass end
					end
				end
			end
			model.Parent = vp
			local box, bsize = model:GetBoundingBox()
			local half = math.max(bsize.X, bsize.Y, bsize.Z) / 2 * 1.05
			CATCH.spin = { c = box.Position, d = half / math.tan(math.rad(15)) + bsize.Z / 2, h = half * 0.35 }
		end
		rays.TextColor3 = m and m.color or Color3.fromRGB(255, 250, 200)
		rim.Color = m and m.color or Color3.new(1, 1, 1)
		big.Text = (sold > 0) and "ПОЙМАН И ПРОДАН!" or "🎉 ПОЙМАН!"
		name.Text = (m and (m.name .. " ") or "") .. a.name
		name.TextColor3 = m and m.color or catalog.rarities[a.rarity].color:Lerp(Color3.new(1, 1, 1), 0.3)
		local parts = { "размер ×" .. string.format("%.2f", size) }
		if sold > 0 then table.insert(parts, "+$" .. fmt(sold)) else table.insert(parts, "+$" .. fmt(income) .. "/с") end
		if cards > 0 then table.insert(parts, "карт: " .. cards) end
		small.Text = table.concat(parts, "  •  ")
		pop(m and m.color:Lerp(Color3.new(0, 0, 0), 0.15) or catalog.rarities[a.rarity].color:Lerp(Color3.fromRGB(255, 140, 40), 0.55), m and 3.6 or 2.6)
	end
	function CATCH.banner(title, text, color, hold)
		for _, c in ipairs(vp:GetChildren()) do
			if c:IsA("Model") then c:Destroy() end
		end
		CATCH.spin = nil
		rays.TextColor3 = Color3.fromRGB(255, 250, 200)
		rim.Color = Color3.new(1, 1, 1)
		big.Text = title
		name.Text = text
		name.TextColor3 = Color3.new(1, 1, 1)
		small.Text = ""
		pop(color, hold or 4)
	end
	CATCH.rays = rays
	CATCH.cam = cam
end

---------------------------------------------------------------------
-- ДИКИЕ ЗВЕРИ: двигаем сами по отрезку пути с сервера
---------------------------------------------------------------------
local WILD = {}          -- [model] = { pos, yaw, hitT, ... }
local function wildPos(m, now)
	local from, to = m:GetAttribute("From"), m:GetAttribute("To")
	if not from or not to then return nil end
	local dur = m:GetAttribute("Dur") or 0
	local a = (dur > 0) and math.clamp((now - (m:GetAttribute("T0") or 0)) / dur, 0, 1) or 1
	return from:Lerp(to, a), (a < 1) and (to - from) or nil
end
local function onWild(m)
	local now = workspace:GetServerTimeNow()
	local pos = wildPos(m, now) or m:GetPivot().Position
	WILD[m] = { pos = pos, yaw = math.random() * 6.28, hitT = -10, ph = math.random() * 6.28, h = m:GetAttribute("H") or 3 }
end
for _, m in ipairs(CollectionService:GetTagged("Wild")) do onWild(m) end
CollectionService:GetInstanceAddedSignal("Wild"):Connect(onWild)
CollectionService:GetInstanceRemovedSignal("Wild"):Connect(function(m) WILD[m] = nil end)
local function findWild(id)
	for m, rec in pairs(WILD) do
		if m:GetAttribute("Id") == id then return m, rec end
	end
	return nil
end
-- манекены: качаются после попадания
local DUMMY = {}
local function onDummy(m)
	DUMMY[m] = { base = m:GetPivot(), hitT = -10, idx = m:GetAttribute("Dummy") }
end
for _, m in ipairs(CollectionService:GetTagged("Dummy")) do onDummy(m) end
CollectionService:GetInstanceAddedSignal("Dummy"):Connect(onDummy)
local function findDummy(idx)
	for m, rec in pairs(DUMMY) do
		if rec.idx == idx then return m, rec end
	end
	return nil
end

---------------------------------------------------------------------
-- ПРИЦЕЛ И БРОСОК
---------------------------------------------------------------------
local AIM = { nextThrow = 0, nextAuto = 0 }
do
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 1
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Enabled = false
	hl.Parent = FX
	AIM.hl = hl
	local anchor = fxPart({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 120, 0, 150)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Parent = anchor
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.new(0.5, 0, 0.4, 0)
	ring.Size = UDim2.new(0, 70, 0, 70)
	ring.BackgroundTransparency = 1
	corner(ring)
	local rs = Instance.new("UIStroke")
	rs.Thickness = 5
	rs.Parent = ring
	ring.Parent = bb
	for i = 0, 3 do      -- четыре засечки
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Size = (i % 2 == 0) and UDim2.new(0, 5, 0, 18) or UDim2.new(0, 18, 0, 5)
		tick.Position = UDim2.new(0.5 + ((i == 1) and 0.5 or ((i == 3) and -0.5 or 0)), 0, 0.5 + ((i == 0) and -0.5 or ((i == 2) and 0.5 or 0)), 0)
		tick.BorderSizePixel = 0
		tick.Parent = ring
	end
	local dist = label(bb, { Text = "", Size = UDim2.new(1, 0, 0.2, 0), Position = UDim2.new(0, 0, 0.78, 0) })
	HUD.thin(dist, 2.5)
	AIM.anchor, AIM.bb, AIM.ring, AIM.rs, AIM.dist = anchor, bb, ring, rs, dist
end
local function rootPart()
	local ch = player.Character
	return ch and ch:FindFirstChild("HumanoidRootPart")
end
local function flatDist(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
-- кандидаты для прицела: дикие звери и манекены
local function targets()
	local list = {}
	for m, rec in pairs(WILD) do
		if m.Parent then table.insert(list, { kind = "wild", id = m:GetAttribute("Id"), model = m, pos = rec.pos + Vector3.new(0, rec.h * 0.5, 0), zone = m:GetAttribute("Zone") or 1 }) end
	end
	for m, rec in pairs(DUMMY) do
		table.insert(list, { kind = "dummy", id = rec.idx, model = m, pos = rec.base.Position + Vector3.new(0, 4, 0), zone = 0 })
	end
	return list
end
-- ближе всего к курсору (мышь) или к игроку (телефон)
local function pickTarget(screenPos)
	local hrp = rootPart()
	if not hrp then return nil end
	local best, bestScore
	local vh = camera.ViewportSize.Y
	for _, t in ipairs(targets()) do
		local score
		if screenPos then
			local v, onScreen = camera:WorldToViewportPoint(t.pos)
			if onScreen and v.Z > 0 then
				local d = (Vector2.new(v.X, v.Y) - screenPos).Magnitude
				if d < vh * 0.12 then score = d end
			end
		else
			local d = flatDist(t.pos, hrp.Position)
			if d <= A("Range", 22) and t.zone <= A("Zone", 1) then score = d end
		end
		if score and (not bestScore or score < bestScore) then best, bestScore = t, score end
	end
	return best
end
local function canThrow(t)
	local hrp = rootPart()
	if not hrp or not t then return false, 0 end
	local d = flatDist(t.pos, hrp.Position)
	local range = A("Range", 22)
	if t.kind == "dummy" then
		local need = catalog.dummies[t.id] and catalog.dummies[t.id].dist or 0
		return range >= need and d <= range + 1, d, need
	end
	return d <= range + 1 and t.zone <= A("Zone", 1), d
end
local function throwAt(t)
	if not t or os.clock() < AIM.nextThrow then return end
	local ok, d, need = canThrow(t)
	if not ok then
		if t.kind == "wild" and t.zone > A("Zone", 1) then
			showNote("🔒 Это зона " .. t.zone .. " — сначала открой её", RED)
		elseif need and A("Range", 22) < need then
			showNote("Этот манекен для дальности " .. need .. "+ (у тебя " .. A("Range", 22) .. ")", RED)
		else
			showNote("Далеко! " .. math.floor(d) .. " м, а дальность " .. A("Range", 22) .. " м", RED)
		end
		playSound(SND_OOF, 0.3)
		AIM.nextThrow = os.clock() + 0.4
		return
	end
	AIM.nextThrow = os.clock() + 0.55
	R.ThrowAt:FireServer(t.kind, t.id)
end
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local t
		if input.UserInputType == Enum.UserInputType.Touch then
			t = pickTarget(Vector2.new(input.Position.X, input.Position.Y)) or AIM.target
		else
			t = AIM.target
		end
		if t then throwAt(t) end
	end
end)
-- нож в руке тоже бросает (клик с инструментом)
local function hookTool(ch)
	ch.ChildAdded:Connect(function(obj)
		if obj:IsA("Tool") then
			obj.Activated:Connect(function()
				if AIM.target and not UserInputService.TouchEnabled then throwAt(AIM.target) end
			end)
		end
	end)
end
if player.Character then hookTool(player.Character) end
player.CharacterAdded:Connect(hookTool)

---------------------------------------------------------------------
-- ПОЛЁТ НОЖА, ПОПАДАНИЯ, ПОИМКА
---------------------------------------------------------------------
local FLYING = {}
R.Throw.OnClientEvent:Connect(function(uid, knife, from, kind, id, flight)
	local src = ReplicatedStorage:FindFirstChild("ItemArt") and ReplicatedStorage.ItemArt:FindFirstChild("Knife" .. knife)
	if not src then return end
	local m = src:Clone()
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.CanQuery = false p.CastShadow = false end
	end
	local pp = m.PrimaryPart
	if pp then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0, -1.2)
		a0.Parent = pp
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, 0, 0.4)
		a1.Parent = pp
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.18
		trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
		trail.Transparency = NumberSequence.new(0.3, 1)
		trail.LightEmission = 0.6
		trail.Parent = pp
	end
	m:PivotTo(CFrame.new(from))
	m.Parent = FX
	local getPos
	if kind == "wild" then
		local wm, rec = findWild(id)
		local last = from + Vector3.new(0, 0, 10)
		getPos = function()
			if wm and wm.Parent and rec then last = rec.pos + Vector3.new(0, rec.h * 0.55, 0) end
			return last
		end
	else
		local _, rec = findDummy(id)
		local p = rec and rec.base.Position + Vector3.new(0, 4.2, 0) or from
		getPos = function() return p end
	end
	table.insert(FLYING, { m = m, from = from, t0 = os.clock(), dur = flight, getPos = getPos, mine = uid == player.UserId })
	if uid == player.UserId then
		playSound(SND_THROW, 0.5, 1 + math.random() * 0.2)
	end
end)
R.Hit.OnClientEvent:Connect(function(id, hp, maxHp, dmg, pos, uid)
	local m, rec = findWild(id)
	local mine = uid == player.UserId
	if rec then
		rec.hitT = os.clock()
		local h = Instance.new("Highlight")
		h.FillColor = Color3.new(1, 1, 1)
		h.FillTransparency = 0.25
		h.OutlineTransparency = 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = m
		TweenService:Create(h, TweenInfo.new(0.25), { FillTransparency = 1 }):Play()
		Debris:AddItem(h, 0.3)
	end
	if mine or (rootPart() and (rootPart().Position - pos).Magnitude < 90) then
		popup3D(pos + Vector3.new(0, 1.5, 0), "-" .. fmt(dmg), (hp <= 0) and GOLD or Color3.fromRGB(255, 90, 80), mine and 120 or 80, 3.5, 0.8)
		debrisBurst(pos, Color3.fromRGB(255, 255, 255), 4, 14, 0.35)
	end
	if mine then playSound(SND_HIT, 0.45, 1.1 + math.random() * 0.2) end
end)
local function starRing(pos, color)
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local p = fxPart({ Size = Vector3.new(0.7, 0.7, 0.7), Position = pos, Color = color, Material = Enum.Material.Neon, Shape = Enum.PartType.Ball })
		TweenService:Create(p, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = pos + Vector3.new(math.cos(a) * 6, 2 + math.sin(i) * 1.5, math.sin(a) * 6), Size = Vector3.new(0.1, 0.1, 0.1) }):Play()
		Debris:AddItem(p, 0.65)
	end
	local ring = fxPart({ Size = Vector3.new(0.4, 1, 1), CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, Transparency = 0.2 })
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, 14, 14), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.55)
end
R.Caught.OnClientEvent:Connect(function(uid, sp, pos, mut, size, income, sold, cards)
	local m = catalog.mutations[mut or ""]
	local color = m and m.color or catalog.rarities[catalog.animals[sp].rarity].color
	starRing(pos, color)
	debrisBurst(pos, color, 10, 20, 0.5)
	-- зверёк «уезжает» вверх в клетке-вспышке
	local beam = fxPart({ Size = Vector3.new(4, 30, 4), Position = pos + Vector3.new(0, 15, 0), Color = color, Material = Enum.Material.Neon, Transparency = 0.4 })
	TweenService:Create(beam, TweenInfo.new(0.7), { Size = Vector3.new(0.2, 40, 0.2), Transparency = 1 }):Play()
	Debris:AddItem(beam, 0.75)
	if uid ~= player.UserId then return end
	CATCH.show(sp, mut, size, income, sold, cards)
	playSound(SND_CATCH, 0.4, m and 1.1 or 1.3)
	confetti(m and 60 or 25, 45)
	if m then screenFlash(m.color, 0.35, 0.8) end
end)
R.Train.OnClientEvent:Connect(function(range, gain, pos)
	local dm, rec = nil, nil
	for m, r in pairs(DUMMY) do
		if (r.base.Position + Vector3.new(0, 4, 0) - pos).Magnitude < 3 then dm, rec = m, r end
	end
	if rec then rec.hitT = os.clock() end
	popup3D(pos + Vector3.new(0, 3, 0), "+" .. gain .. " 🎯", Color3.fromRGB(90, 190, 255), 120, 4, 0.9)
	debrisBurst(pos, Color3.fromRGB(240, 220, 170), 6, 14, 0.4)
	playSound(SND_HIT, 0.4, 0.9)
	if dm then playSound(SND_TICK, 0.5, 1.6) end
end)
R.Sold.OnClientEvent:Connect(function(value, pos)
	popup3D(pos + Vector3.new(0, 3, 0), "+$" .. fmt(value), GREEN, 130, 4, 1)
	starRing(pos + Vector3.new(0, 1, 0), GREEN)
	playSound(SND_PING, 0.5, 1.4)
end)
R.Offline.OnClientEvent:Connect(function(earned, secs)
	local h = math.floor(secs / 3600)
	local mins = math.floor((secs % 3600) / 60)
	CATCH.banner("💤 ПОКА ТЕБЯ НЕ БЫЛО", "Звери принесли +$" .. fmt(earned) .. "  (" .. ((h > 0) and (h .. " ч ") or "") .. mins .. " мин)", Color3.fromRGB(70, 160, 255), 5)
	confetti(30, 45)
	playSound(SND_CATCH, 0.4, 1.2)
end)

---------------------------------------------------------------------
-- ВОРОТА ЗОН: открытые для тебя исчезают (только у тебя на экране)
---------------------------------------------------------------------
local function refreshGates()
	local open = A("Zone", 1)
	for _, g in ipairs(CollectionService:GetTagged("ZoneGate")) do
		local on = (g:GetAttribute("Zone") or 99) > open
		g.Transparency = on and 0.2 or 1
		g.CanCollide = on
	end
	for _, p in ipairs(CollectionService:GetTagged("GatePrompt")) do
		p.Enabled = (p:GetAttribute("Zone") or 99) == open + 1
	end
end
player:GetAttributeChangedSignal("Zone"):Connect(function()
	refreshGates()
	local k = A("Zone", 1)
	if k > 1 then
		CATCH.banner("🔓 ЗОНА " .. k .. " ОТКРЫТА!", catalog.zones[k].name .. " — новые звери ждут!", catalog.zones[k].color, 3.5)
		confetti(50, 45)
		playSound(SND_CATCH, 0.45, 1)
	end
end)
CollectionService:GetInstanceAddedSignal("ZoneGate"):Connect(refreshGates)
refreshGates()
player:GetAttributeChangedSignal("KnifeMax"):Connect(function()
	local k = A("KnifeMax", 1)
	if k > 1 then
		CATCH.banner("🔪 НОВЫЙ НОЖ!", catalog.knives[k].name .. " • урон " .. fmt(catalog.knives[k].dmg), Color3.fromRGB(255, 150, 40), 3)
	end
end)

---------------------------------------------------------------------
-- ГЛАВНЫЙ ЦИКЛ АНИМАЦИЙ
---------------------------------------------------------------------
local zoneTimer = 0
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local now = workspace:GetServerTimeNow()
	local camPos = camera.CFrame.Position
	-- дикие звери: бегут по отрезку, подпрыгивают на бегу, отлетают от попадания
	for m, rec in pairs(WILD) do
		if m.Parent then
			local pos, dir = wildPos(m, now)
			if pos then
				rec.pos = pos
				if dir and dir.Magnitude > 0.05 then
					local goal = math.atan2(-dir.X, -dir.Z)
					local diff = (goal - rec.yaw + math.pi) % (2 * math.pi) - math.pi
					rec.yaw = rec.yaw + diff * math.min(1, dt * 10)
				end
				if (pos - camPos).Magnitude < 260 then
					local moving = dir ~= nil
					local hop = moving and math.abs(math.sin(t * 9 + rec.ph)) * 0.55 or math.abs(math.sin(t * 1.6 + rec.ph)) * 0.08
					local since = t - rec.hitT
					local shake = (since < 0.35) and math.sin(since * 50) * (0.35 - since) * 0.8 or 0
					local tilt = moving and math.sin(t * 9 + rec.ph) * 0.08 or 0
					m:PivotTo(CFrame.new(pos + Vector3.new(0, hop, 0)) * CFrame.Angles(0, rec.yaw, 0) * CFrame.Angles(shake * 0.6, 0, tilt + shake))
				end
			end
		end
	end
	-- звери в загонах: топчутся, подпрыгивают, оглядываются
	for _, m in ipairs(CollectionService:GetTagged("PenAnimal")) do
		local base = m:GetAttribute("Base")
		if base and (base.Position - camPos).Magnitude < 160 then
			local ph = (base.Position.X + base.Position.Z) * 0.37
			local hop = math.abs(math.sin(t * 2.4 + ph))
			local wx, wz = math.sin(t * 0.5 + ph) * 1.2, math.cos(t * 0.37 + ph * 1.3) * 1.2
			m:PivotTo(base * CFrame.new(wx, hop * 0.4, wz) * CFrame.Angles(0, math.sin(t * 0.9 + ph) * 0.6, math.sin(t * 2.4 + ph) * 0.05))
			if m:GetAttribute("Mut") == "rainbow" then
				for i, part in ipairs(m:GetChildren()) do
					if part:IsA("BasePart") and part.Name ~= "Eye" then part.Color = Color3.fromHSV((t * 0.25 + i * 0.03) % 1, 0.55, 1) end
				end
			end
		end
	end
	-- манекены качаются после попадания
	for m, rec in pairs(DUMMY) do
		local since = t - rec.hitT
		if since < 1.2 then
			local a = math.sin(since * 16) * math.exp(-since * 3.5) * 0.35
			m:PivotTo(rec.base * CFrame.Angles(a, 0, a * 0.3))
		end
	end
	-- летящие ножи: дуга и вращение
	for i = #FLYING, 1, -1 do
		local f = FLYING[i]
		local a = math.clamp((t - f.t0) / math.max(0.05, f.dur), 0, 1)
		local to = f.getPos()
		local d = (to - f.from).Magnitude
		local p = f.from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * math.min(6, d * 0.12), 0)
		local ahead = f.from:Lerp(to, math.min(1, a + 0.05)) + Vector3.new(0, math.sin(math.min(1, a + 0.05) * math.pi) * math.min(6, d * 0.12), 0)
		local look = (ahead - p).Magnitude > 0.01 and CFrame.lookAt(p, ahead) or CFrame.new(p)
		f.m:PivotTo(look * CFrame.Angles(-(t - f.t0) * 28, 0, 0))
		if a >= 1 then
			f.m:Destroy()
			table.remove(FLYING, i)
			if f.mine then
				local spark = fxPart({ Size = Vector3.new(1.4, 1.4, 1.4), Position = to, Color = Color3.fromRGB(255, 250, 200), Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, Transparency = 0.2 })
				TweenService:Create(spark, TweenInfo.new(0.2), { Size = Vector3.new(4, 4, 4), Transparency = 1 }):Play()
				Debris:AddItem(spark, 0.22)
			end
		end
	end
	-- прицел: под курсором (мышь) или ближайший (телефон)
	local mousePos = UserInputService.MouseEnabled and UserInputService:GetMouseLocation() or nil
	local target = pickTarget(mousePos)
	if not target and UserInputService.MouseEnabled and UI.auto.on then target = pickTarget(nil) end
	AIM.target = target
	if target then
		local ok, d = canThrow(target)
		local c = ok and GREEN or RED
		AIM.hl.Adornee = target.model
		AIM.hl.OutlineColor = c
		AIM.hl.Enabled = true
		AIM.anchor.Position = target.pos
		AIM.bb.Enabled = true
		AIM.rs.Color = c
		for _, tk in ipairs(AIM.ring:GetChildren()) do
			if tk:IsA("Frame") then tk.BackgroundColor3 = c end
		end
		AIM.ring.Rotation = (t * 90) % 360
		local pulse = 1 + math.sin(t * 8) * 0.08
		AIM.ring.Size = UDim2.new(0, 70 * pulse, 0, 70 * pulse)
		AIM.dist.Text = math.floor(d) .. " / " .. A("Range", 22) .. " м"
		AIM.dist.TextColor3 = c
		-- автоброс
		if UI.auto.on and ok and t > AIM.nextAuto then
			AIM.nextAuto = t + 0.6
			throwAt(target)
		end
	else
		AIM.hl.Enabled = false
		AIM.bb.Enabled = false
	end
	UI.auto.icon.Rotation = UI.auto.on and (t * 360) % 360 or 0
	-- табличка зоны
	zoneTimer = zoneTimer - dt
	if zoneTimer <= 0 then
		zoneTimer = 0.3
		local hrp = rootPart()
		if hrp then UI.zonePlate.update(hrp.Position.Z) end
	end
	-- окно «ПОЙМАН!»: зверь крутится, лучи вращаются
	if CATCH.spin then
		local s = CATCH.spin
		local a = t * 1.4
		CATCH.cam.CFrame = CFrame.lookAt(s.c + Vector3.new(math.sin(a) * s.d, s.h, -math.cos(a) * s.d), s.c)
	end
	CATCH.rays.Rotation = (t * 40) % 360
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
