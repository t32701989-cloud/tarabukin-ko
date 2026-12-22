-- Kit: the building blocks of the interface: bright beveled buttons with a thick dark outline, see-through dark
-- boxes, sliders, switches, windows, messages.
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(script.Parent.Config)
local Icons = require(script.Parent.Icons)

local C = Config.Colors
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local Kit = {}

local Style, Dir = Enum.EasingStyle, Enum.EasingDirection

-- ------------------------------------------------------------------ basics

function Kit.make(class, props, parent)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

function Kit.tween(o, time, props, style, dir)
	local t = TweenService:Create(o, TweenInfo.new(time, style or Style.Quad, dir or Dir.Out), props)
	t:Play()
	return t
end

function Kit.corner(parent, radius)
	return Kit.make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

function Kit.stroke(parent, transparency, color, thickness)
	return Kit.make("UIStroke", {
		Color = color or C.Border,
		Transparency = transparency or 0.88,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

function Kit.list(parent, horizontal, gap, props)
	local list = Kit.make("UIListLayout", {
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	}, parent)
	for k, v in pairs(props or {}) do
		list[k] = v
	end
	return list
end

function Kit.label(parent, props)
	local base = {
		BackgroundTransparency = 1,
		Font = Config.Font.Bold,
		TextColor3 = C.Text,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	if props.FontFace then
		base.Font = nil                      -- the same thing in Roblox, the last one would win
	end
	for k, v in pairs(props) do
		base[k] = v
	end
	return Kit.make("TextLabel", base, parent)
end

-- Letters with a thick dark outline
function Kit.ink(label, width, color)
	return Kit.make("UIStroke", { Color = color or C.Ink, Thickness = width, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, label)
end

-- A paint is { top, bottom }; one color becomes a soft gradient.
function Kit.paint(paint, light)
	local top, bottom = paint, paint
	if typeof(paint) == "Color3" then
		top, bottom = paint:Lerp(WHITE, 0.24), paint:Lerp(BLACK, 0.06)
	else
		top, bottom = paint[1], paint[2]
	end
	if light and light ~= 0 then
		local to = light > 0 and WHITE or BLACK
		top, bottom = top:Lerp(to, math.abs(light)), bottom:Lerp(to, math.abs(light))
	end
	return ColorSequence.new(top, bottom)
end

function Kit.gradient(object, colors)
	return Kit.make("UIGradient", { Rotation = 90, Color = colors }, object)
end

-- Light edges at the top and on the left, dark edges at the bottom and on the right.
function Kit.edges(face, width, radius)
	local r = radius or 0
	for _, e in ipairs({
		{ "Top", UDim2.fromOffset(r, 0), UDim2.new(1, -2 * r, 0, width), WHITE, 0.5 },
		{ "Left", UDim2.fromOffset(0, r), UDim2.new(0, width, 1, -2 * r), WHITE, 0.62 },
		{ "Bottom", UDim2.new(0, r, 1, -width), UDim2.new(1, -2 * r, 0, width), BLACK, 0.7 },
		{ "Right", UDim2.new(1, -width, 0, r), UDim2.new(0, width, 1, -2 * r), BLACK, 0.76 },
	}) do
		Kit.make("Frame", { Name = "Edge" .. e[1], Position = e[2], Size = e[3], BackgroundColor3 = e[4], BackgroundTransparency = e[5] }, face)
	end
end

-- A beveled plate: dark outline around a painted face. class is "Frame" or "TextButton".
-- o: paint, ink = width of the outline, edge = width of the bevel, radius. Returns outer, face, setPaint(paint, light).
function Kit.plate(class, parent, props, o)
	local ink, radius = o.ink or 3, o.radius or 6
	local outer = Kit.make(class, { BackgroundColor3 = C.Ink }, nil)
	if class == "TextButton" then
		outer.Text = ""
		outer.AutoButtonColor = false
	end
	for k, v in pairs(props) do
		outer[k] = v
	end
	Kit.corner(outer, radius)
	local face = Kit.make("Frame", {
		Name = "Face", BackgroundColor3 = WHITE, Position = UDim2.fromOffset(ink, ink), Size = UDim2.new(1, -2 * ink, 1, -2 * ink),
	}, outer)
	local inner = math.max(2, radius - ink)
	Kit.corner(face, inner)
	local gradient = Kit.gradient(face, Kit.paint(o.paint))
	Kit.edges(face, o.edge or 3, math.floor(inner / 2))
	outer.Parent = parent
	return outer, face, function(paint, light)
		gradient.Color = Kit.paint(paint, light)
	end
end

-- A see-through dark box with a dark outline: switches, sliders, progress bars.
function Kit.box(parent, props, ink, radius)
	local box = Kit.make("Frame", { BackgroundColor3 = C.Track, BackgroundTransparency = Config.TrackTransparency }, nil)
	for k, v in pairs(props) do
		box[k] = v
	end
	Kit.corner(box, radius or 6)
	Kit.stroke(box, 0, C.Ink, ink or 3)
	box.Parent = parent
	return box
end

-- ------------------------------------------------------------------ buttons

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function usingTouch()
	return UserInputService:GetLastInputType() == Enum.UserInputType.Touch
end

-- Hover and press feedback for any GuiButton: a light scale and a background change.
-- The button must sit inside a holder of a fixed size, so scaling never moves its neighbours.
function Kit.feedback(button, paint)
	local scale = Kit.make("UIScale", { Name = "Feedback" }, button)
	local hover, down = false, false
	local function refresh()
		Kit.tween(scale, down and 0.06 or 0.14, { Scale = down and 0.92 or (hover and 1.04 or 1) })
		if paint then
			paint(hover, down)
		end
	end
	button.MouseEnter:Connect(function()
		if not usingTouch() then
			hover = true
			refresh()
		end
	end)
	button.MouseLeave:Connect(function()
		hover, down = false, false
		refresh()
	end)
	button.InputBegan:Connect(function(input)
		if isPress(input) then
			down = true
			refresh()
		end
	end)
	button.InputEnded:Connect(function(input)
		if isPress(input) then
			down = false
			refresh()
		end
	end)
	return refresh
end

-- A beveled button: a thick outline, a bright face, white letters with an outline.
-- o: name, paint, icon, iconSize, iconColor, text, textSize, ink, edge, radius, onClick, holder (props of the holder)
function Kit.button(parent, o)
	local holder = Kit.make("Frame", { Name = o.name, BackgroundTransparency = 1 }, nil)
	for k, v in pairs(o.holder) do
		holder[k] = v
	end
	local paint = o.paint or Config.Paint.Gray
	local button, face, setPaint = Kit.plate("TextButton", holder, {
		Name = "Button", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
	}, { paint = paint, ink = o.ink, edge = o.edge, radius = o.radius })
	local self = { holder = holder, button = button, face = face, enabled = true }
	local refresh = Kit.feedback(button, function(hover, down)
		setPaint(paint, down and -0.14 or hover and 0.16 or 0)
	end)
	local size = o.iconSize or 26
	if o.icon then
		self.icon = Icons.new(o.icon, size, face, o.iconColor, o.iconInk or 2.5)
		self.icon.AnchorPoint = Vector2.new(o.text and 0 or 0.5, 0.5)
		self.icon.Position = o.text and UDim2.new(0, o.iconLeft or 9, 0.5, 0) or UDim2.fromScale(0.5, 0.5)
		self.icon.ZIndex = 2
	end
	if o.text then
		local left = o.icon and (o.iconLeft or 9) + size + (o.gap or 7) or 4
		self.label = Kit.label(face, {
			Name = "Label", Text = o.text, TextSize = o.textSize or 16, Font = Config.Font.Heavy, Position = UDim2.fromOffset(left, 0),
			Size = UDim2.new(1, -left - 4, 1, 0), ZIndex = 2, TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = o.icon and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
		})
		Kit.ink(self.label, o.textInk or 2.5)
	end
	function self.setColor(value)
		paint = value
		refresh()
	end
	button.Activated:Connect(function()
		if self.enabled and o.onClick then
			if Kit.pressed then                      -- the game plays a sound here
				Kit.pressed()
			end
			o.onClick()
		end
	end)
	holder.Parent = parent
	return self
end

-- A round dark button, like the ones of Roblox in the top bar.
function Kit.round(parent, o)
	local holder = Kit.make("Frame", { Name = o.name, BackgroundTransparency = 1, LayoutOrder = o.order, Size = UDim2.fromOffset(44, 44) }, nil)
	local button = Kit.make("TextButton", {
		Name = "Button", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.TopBar, BackgroundTransparency = 0.08,
	}, holder)
	Kit.corner(button, 22)
	local icon = Icons.new(o.icon, 25, button)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	local self = { holder = holder, button = button, active = false }
	local refresh = Kit.feedback(button, function(hover)
		Kit.tween(button, 0.12, { BackgroundColor3 = (hover or self.active) and C.TopBar:Lerp(WHITE, 0.2) or C.TopBar })
	end)
	function self.setActive(on)
		self.active = on
		refresh()
	end
	button.Activated:Connect(o.onClick)
	holder.Parent = parent
	return self
end

-- ------------------------------------------------------------------ controls

-- Slider from 0 to 1. onChanged(value) is called while dragging.
function Kit.slider(parent, props, value, onChanged)
	local hit = Kit.make("TextButton", {
		Name = "Slider", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
	}, nil)
	for k, v in pairs(props) do
		hit[k] = v
	end
	local track = Kit.box(hit, {
		Name = "Track", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -24, 0, 12),
	}, 3, 4)
	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = WHITE }, track)
	Kit.corner(fill, 4)
	Kit.gradient(fill, Kit.paint(Config.Paint.Blue))
	local knob = Kit.plate("Frame", track, {
		Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), ZIndex = 2,
	}, { paint = Config.Paint.Blue, radius = 5 })
	local knobScale = Kit.make("UIScale", {}, knob)

	local self = { root = hit, value = value }
	local function show()
		fill.Size = UDim2.fromScale(self.value, 1)
		knob.Position = UDim2.fromScale(self.value, 0.5)
	end
	function self.set(v)
		self.value = v
		show()
	end
	show()

	local drag = nil
	local scroller = nil
	local function follow(input)
		local width = track.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local v = math.clamp((input.Position.X - track.AbsolutePosition.X) / width, 0, 1)
		v = math.floor(v * 100 + 0.5) / 100
		if v ~= self.value then
			self.set(v)
			onChanged(v)
		end
	end
	local function finish()
		if drag then
			drag = nil
			Kit.tween(knobScale, 0.12, { Scale = 1 })
			if scroller then
				scroller.ScrollingEnabled = true
			end
		end
	end
	hit.InputBegan:Connect(function(input)
		if isPress(input) and not drag then
			drag = input
			scroller = hit:FindFirstAncestorWhichIsA("ScrollingFrame")
			if scroller then
				scroller.ScrollingEnabled = false     -- the finger moves the slider, not the page
			end
			Kit.tween(knobScale, 0.1, { Scale = 1.15 })
			follow(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not drag then
			return
		end
		if input == drag or (drag.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
			follow(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if drag and (input == drag or (isPress(input) and input.UserInputType == drag.UserInputType and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			finish()
		end
	end)
	hit.Parent = parent
	return self
end

-- A dark box with a square plate inside: red on the left is off, green on the right is on.
function Kit.switch(parent, props, value, onChanged)
	local hit = Kit.make("TextButton", {
		Name = "Switch", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(72, 44),
	}, nil)
	for k, v in pairs(props) do
		hit[k] = v
	end
	local track = Kit.box(hit, {
		Name = "Track", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(62, 26),
	}, 3, 5)
	local knob, _, setPaint = Kit.plate("Frame", track, {
		Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 13, 0.5, 0), Size = UDim2.fromOffset(26, 26),
	}, { paint = Config.Paint.Red, radius = 5 })
	local self = { root = hit, value = value }
	function self.set(on, instant)
		self.value = on
		Kit.tween(knob, instant and 0 or 0.16, { Position = UDim2.new(0, on and 49 or 13, 0.5, 0) })
		setPaint(on and Config.Paint.Green or Config.Paint.Red)
	end
	self.set(value, true)
	hit.Activated:Connect(function()
		self.set(not self.value)
		onChanged(self.value)
	end)
	hit.Parent = parent
	return self
end

-- A row of buttons, one of them is selected.
function Kit.segmented(parent, props, titles, index, onChanged)
	local frame = Kit.make("Frame", { Name = "Segmented", BackgroundTransparency = 1 }, nil)
	for k, v in pairs(props) do
		frame[k] = v
	end
	local n = #titles
	local self = { root = frame, index = index, buttons = {} }
	function self.set(i)
		self.index = i
		for j, b in ipairs(self.buttons) do
			b.setColor(j == i and Config.Paint.Green or Config.Paint.Gray)
		end
	end
	for i, title in ipairs(titles) do
		self.buttons[i] = Kit.button(frame, {
			name = "Option" .. i, text = title, textSize = 14, textInk = 2,
			holder = { Position = UDim2.new((i - 1) / n, i == 1 and 0 or 3, 0, 0), Size = UDim2.new(1 / n, (i == 1 or i == n) and -3 or -6, 1, 0) },
			onClick = function()
				if self.index ~= i then
					self.set(i)
					onChanged(i)
				end
			end,
		})
	end
	self.set(index)
	frame.Parent = parent
	return self
end

-- ------------------------------------------------------------------ windows (one at a time)

local current = nil
local dimmer = nil

function Kit.setupWindows(gui)
	dimmer = Kit.make("TextButton", {
		Name = "Dimmer",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 600, 1, 600),        -- also covers the top bar and the notch
		BackgroundColor3 = C.Shadow,
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 1,
	}, gui)
	dimmer.Activated:Connect(function()
		if current then
			current.close()
		end
	end)
end

function Kit.currentWindow()
	return current
end

-- A window: thick outline, a bright header (icon, title, red close button), a dark body of the same color.
-- paint: a paint of Config.Paint
function Kit.window(gui, name, title, icon, paint)
	local holder = Kit.make("Frame", {
		Name = name, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 2,
	}, gui)
	local panel = Kit.make("Frame", { Name = "Panel", BackgroundColor3 = C.Ink, Size = UDim2.fromScale(1, 1) }, holder)
	Kit.corner(panel, 10)
	panel.Active = true                          -- clicks inside must not reach the dimmer
	local scale = Kit.make("UIScale", {}, holder)

	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = WHITE, Position = UDim2.fromOffset(5, 57), Size = UDim2.new(1, -10, 1, -62) }, panel)
	Kit.corner(fill, 5)
	local fillColor = Kit.gradient(fill, Kit.paint(C.Window))
	local plate = Kit.make("Frame", { Name = "HeaderPlate", BackgroundColor3 = WHITE, Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 0, 47) }, panel)
	Kit.corner(plate, 6)
	local plateColor = Kit.gradient(plate, Kit.paint(paint))
	Kit.edges(plate, 3, 3)
	local header = Kit.make("Frame", { Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), ZIndex = 2 }, panel)
	local iconBox = Kit.make("Frame", { Name = "IconBox", BackgroundTransparency = 1, Position = UDim2.fromOffset(17, 12), Size = UDim2.fromOffset(32, 32) }, header)
	local titleLabel = Kit.label(header, {
		Name = "Title", Text = title, TextSize = 23, Font = Config.Font.Heavy, Position = UDim2.fromOffset(60, 0), Size = UDim2.new(1, -120, 1, 0),
	})
	Kit.ink(titleLabel, 3)
	local body = Kit.make("Frame", {
		Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 1, -56), ZIndex = 2,
	}, panel)

	local self = { root = holder, panel = panel, header = header, body = body, title = titleLabel, isOpen = false, base = 1 }
	local token = 0

	function self.setPaint(value)
		plateColor.Color = Kit.paint(value)
		local top, bottom = value[1]:Lerp(C.Window, 0.72), value[2]:Lerp(C.Window, 0.82)
		fillColor.Color = ColorSequence.new(top, bottom)
	end
	function self.setIcon(value)
		iconBox:ClearAllChildren()
		Icons.new(value, 32, iconBox, nil, 2.5)
	end
	self.setPaint(paint)
	self.setIcon(icon)

	function self.layout(width, height, baseScale)
		holder.Size = UDim2.fromOffset(width, height)
		self.base = baseScale
		scale.Scale = baseScale
	end
	function self.open()
		if self.isOpen then
			return
		end
		if current then
			current.close(true)
		end
		current = self
		self.isOpen = true
		token = token + 1
		if self.onOpen then
			self.onOpen()
		end
		holder.Visible = true
		scale.Scale = self.base * 0.86
		holder.Position = UDim2.new(0.5, 0, 0.5, 14)
		Kit.tween(scale, 0.24, { Scale = self.base }, Style.Back)
		Kit.tween(holder, 0.2, { Position = UDim2.fromScale(0.5, 0.5) })
		dimmer.Visible = true
		Kit.tween(dimmer, 0.2, { BackgroundTransparency = 0.5 })
		if self.onState then
			self.onState(true)
		end
	end
	-- keepDim: another window opens right away
	function self.close(keepDim)
		if not self.isOpen then
			return
		end
		self.isOpen = false
		if current == self then
			current = nil
		end
		token = token + 1
		local mine = token
		Kit.tween(scale, 0.13, { Scale = self.base * 0.86 }, Style.Quad, Dir.In)
		Kit.tween(holder, 0.13, { Position = UDim2.new(0.5, 0, 0.5, 14) }, Style.Quad, Dir.In)
		if keepDim then
			holder.Visible = false
		else
			Kit.tween(dimmer, 0.15, { BackgroundTransparency = 1 })
			task.delay(0.13, function()
				if token == mine then
					holder.Visible = false
				end
				if not current then
					dimmer.Visible = false
				end
			end)
		end
		if self.onClose then
			self.onClose()
		end
		if self.onState then
			self.onState(false)
		end
	end
	function self.toggle()
		if self.isOpen then
			self.close()
		else
			self.open()
		end
	end

	self.closeButton = Kit.button(header, {
		name = "Close", icon = "close", iconSize = 18, paint = Config.Paint.Red, onClick = function() self.close() end,
		holder = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -7, 0.5, 0), Size = UDim2.fromOffset(44, 44) },
	})
	return self
end

-- ------------------------------------------------------------------ short message at the top

function Kit.setupToast(gui)
	local holder = Kit.make("Frame", {
		Name = "Toast", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -80), Size = UDim2.fromOffset(620, 56),
		Visible = false, ZIndex = 5,
	}, gui)
	local label = Kit.label(holder, {
		Size = UDim2.fromScale(1, 1), TextSize = 24, Text = "", Font = Config.Font.Heavy, TextWrapped = true, TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Kit.ink(label, 3)
	local rest = 12                                         -- distance from the top
	-- width, height and letters for this screen
	function Kit.toastLayout(width, top, size)
		rest = top
		holder.Size = UDim2.fromOffset(width, size * 2.4)
		label.TextSize = size
	end
	local token = 0
	function Kit.toast(text)
		token = token + 1
		local mine = token
		label.Text = text
		holder.Visible = true
		Kit.tween(holder, 0.2, { Position = UDim2.new(0.5, 0, 0, rest) }, Style.Back)
		task.delay(2.4, function()
			if token ~= mine then
				return
			end
			Kit.tween(holder, 0.2, { Position = UDim2.new(0.5, 0, 0, -80) })
			task.wait(0.2)
			if token == mine then
				holder.Visible = false
			end
		end)
	end
end

return Kit
