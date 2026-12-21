-- Kit: the building blocks of the interface (panels, buttons, sliders, switches, windows, toasts).
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(script.Parent.Config)
local Icons = require(script.Parent.Icons)

local C = Config.Colors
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
	for k, v in pairs(props) do
		base[k] = v
	end
	return Kit.make("TextLabel", base, parent)
end

-- Transparent holder with a soft shadow and a dark rounded panel inside. Returns holder, panel.
function Kit.panel(parent, props, radius, color, transparency)
	local holder = Kit.make("Frame", { BackgroundTransparency = 1 }, nil)
	for k, v in pairs(props) do
		holder[k] = v
	end
	for i, s in ipairs({ { 2, 0, 0.78 }, { 5, 4, 0.88 } }) do
		local shade = Kit.make("Frame", {
			Name = "Shadow" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, s[1]),
			Size = UDim2.new(1, s[2], 1, s[2]),
			BackgroundColor3 = C.Shadow,
			BackgroundTransparency = s[3],
			ZIndex = 1,
		}, holder)
		Kit.corner(shade, radius + s[2] / 2)
	end
	local panel = Kit.make("Frame", {
		Name = "Panel",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color or C.Panel,
		BackgroundTransparency = transparency or Config.PanelTransparency,
		ZIndex = 2,
	}, holder)
	Kit.corner(panel, radius)
	Kit.stroke(panel, 0.88)
	holder.Parent = parent
	return holder, panel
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

local LOOK = {
	ghost = { color = C.Text, idle = 1, hover = 0.9, down = 0.84, active = 0.84 },
	raised = { color = C.Raised, idle = 0, hover = 0, down = 0, active = 0, hoverColor = C.RaisedHover },
	accent = { color = C.AccentDark, idle = 0, hover = 0, down = 0, active = 0, hoverColor = C.Accent },
}

-- o: name, style, icon, iconSize, iconColor, text, textSize, corner, onClick, holder (props of the holder)
function Kit.button(parent, o)
	local look = LOOK[o.style or "ghost"]
	local holder = Kit.make("Frame", { Name = o.name, BackgroundTransparency = 1 }, nil)
	for k, v in pairs(o.holder) do
		holder[k] = v
	end
	local button = Kit.make("TextButton", {
		Name = "Button",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = look.color,
		BackgroundTransparency = look.idle,
	}, holder)
	Kit.corner(button, o.corner or 9)
	if o.style == "raised" then
		Kit.stroke(button, 0.92)
	end

	local self = { holder = holder, button = button, active = false, enabled = true }
	local refresh = Kit.feedback(button, function(hover, down)
		local t = look.idle
		if down then
			t = look.down
		elseif self.active then
			t = look.active
		elseif hover then
			t = look.hover
		end
		local color = look.color
		if look.hoverColor and hover and self.enabled then
			color = look.hoverColor
		end
		Kit.tween(button, 0.12, { BackgroundTransparency = t, BackgroundColor3 = color })
	end)

	local content = Kit.make("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, button)
	if o.icon then
		self.icon = Icons.new(o.icon, o.iconSize or 26, content, o.iconColor)
		self.icon.AnchorPoint = Vector2.new(0.5, 0.5)
		self.icon.Position = UDim2.fromScale(0.5, 0.5)
	end
	if o.text then
		self.label = Kit.label(content, {
			Name = "Label",
			Text = o.text,
			TextSize = o.textSize or 15,
			Size = UDim2.new(1, -16, 1, 0),
			Position = UDim2.fromOffset(8, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		if self.icon then
			local size = o.iconSize or 26
			self.icon.AnchorPoint = Vector2.new(0, 0.5)
			self.icon.Position = UDim2.new(0, 12, 0.5, 0)
			self.label.TextXAlignment = Enum.TextXAlignment.Left
			self.label.Position = UDim2.fromOffset(size + 22, 0)
			self.label.Size = UDim2.new(1, -(size + 30), 1, 0)
		end
	end

	function self.setActive(on)
		self.active = on
		refresh()
	end
	function self.setEnabled(on)
		self.enabled = on
		button.Active = on
		if self.label then
			self.label.TextTransparency = on and 0 or 0.55
		end
		refresh()
	end
	button.Activated:Connect(function()
		if self.enabled and o.onClick then
			o.onClick()
		end
	end)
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
	local track = Kit.make("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -20, 0, 8),
		BackgroundColor3 = C.Track,
	}, hit)
	Kit.corner(track, 4)
	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Accent }, track)
	Kit.corner(fill, 4)
	local knob = Kit.make("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = C.Text,
		ZIndex = 2,
	}, track)
	Kit.corner(knob, 10)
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

function Kit.switch(parent, props, value, onChanged)
	local hit = Kit.make("TextButton", {
		Name = "Switch", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(56, 40),
	}, nil)
	for k, v in pairs(props) do
		hit[k] = v
	end
	local track = Kit.make("Frame", {
		Name = "Track", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(48, 26), BackgroundColor3 = C.Track,
	}, hit)
	Kit.corner(track, 13)
	Kit.stroke(track, 0.9)
	local knob = Kit.make("Frame", {
		Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 13, 0.5, 0),
		Size = UDim2.fromOffset(20, 20), BackgroundColor3 = C.Text,
	}, track)
	Kit.corner(knob, 10)
	local self = { root = hit, value = value }
	function self.set(on, instant)
		self.value = on
		local time = instant and 0 or 0.16
		Kit.tween(knob, time, { Position = UDim2.new(0, on and 35 or 13, 0.5, 0) })
		Kit.tween(track, time, { BackgroundColor3 = on and C.Accent or C.Track })
	end
	self.set(value, true)
	hit.Activated:Connect(function()
		self.set(not self.value)
		onChanged(self.value)
	end)
	hit.Parent = parent
	return self
end

-- A row of options, one of them is selected.
function Kit.segmented(parent, props, titles, index, onChanged)
	local frame = Kit.make("Frame", { Name = "Segmented", BackgroundColor3 = C.Track }, nil)
	for k, v in pairs(props) do
		frame[k] = v
	end
	Kit.corner(frame, 9)
	local n = #titles
	local mark = Kit.make("Frame", {
		Name = "Mark", Size = UDim2.new(1 / n, -6, 1, -6), BackgroundColor3 = C.AccentDark, ZIndex = 1,
	}, frame)
	Kit.corner(mark, 7)
	local self = { root = frame, index = index, labels = {}, buttons = {} }
	function self.set(i, instant)
		self.index = i
		Kit.tween(mark, instant and 0 or 0.16, { Position = UDim2.new((i - 1) / n, 3, 0, 3) })
		for j, l in ipairs(self.labels) do
			l.TextColor3 = j == i and C.Text or C.TextDim
		end
	end
	for i, title in ipairs(titles) do
		local b = Kit.make("TextButton", {
			Name = "Option" .. i, Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Position = UDim2.fromScale((i - 1) / n, 0), Size = UDim2.fromScale(1 / n, 1), ZIndex = 2,
		}, frame)
		self.buttons[i] = b
		self.labels[i] = Kit.label(b, {
			Text = title, TextSize = 14, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center,
		})
		b.Activated:Connect(function()
			if self.index ~= i then
				self.set(i)
				onChanged(i)
			end
		end)
	end
	self.set(index, true)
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

-- A window with a header (icon, title, close button) and an empty body.
function Kit.window(gui, name, title, icon)
	local holder, panel = Kit.panel(gui, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Visible = false,
		ZIndex = 2,
	}, 14, C.Window, 0.04)
	panel.Active = true                          -- clicks inside must not reach the dimmer
	local scale = Kit.make("UIScale", {}, holder)

	local header = Kit.make("Frame", { Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52) }, panel)
	local ic = Icons.new(icon, 26, header)
	ic.AnchorPoint = Vector2.new(0, 0.5)
	ic.Position = UDim2.new(0, 16, 0.5, 0)
	local titleLabel = Kit.label(header, {
		Name = "Title", Text = title, TextSize = 19, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -112, 1, 0),
	})
	Kit.make("Frame", {
		Name = "Line", BackgroundColor3 = C.Border, BackgroundTransparency = 0.92,
		Position = UDim2.new(0, 14, 1, -1), Size = UDim2.new(1, -28, 0, 1),
	}, header)
	local body = Kit.make("Frame", {
		Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 1, -52),
	}, panel)

	local self = { root = holder, panel = panel, header = header, body = body, title = titleLabel, isOpen = false, base = 1 }
	local token = 0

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
		name = "Close", icon = "close", iconSize = 18, onClick = function() self.close() end,
		holder = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(44, 44) },
	})
	return self
end

-- ------------------------------------------------------------------ short message at the top

function Kit.setupToast(gui)
	local holder, panel = Kit.panel(gui, {
		Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60),
		Size = UDim2.fromOffset(300, 40), Visible = false, ZIndex = 5,
	}, 10, C.Window, 0.06)
	local label = Kit.label(panel, {
		Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), TextSize = 14, Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local token = 0
	function Kit.toast(text)
		token = token + 1
		local mine = token
		label.Text = text
		holder.Visible = true
		Kit.tween(holder, 0.2, { Position = UDim2.new(0.5, 0, 0, 12) })
		task.delay(2.4, function()
			if token ~= mine then
				return
			end
			Kit.tween(holder, 0.2, { Position = UDim2.new(0.5, 0, 0, -60) })
			task.wait(0.2)
			if token == mine then
				holder.Visible = false
			end
		end)
	end
end

return Kit
