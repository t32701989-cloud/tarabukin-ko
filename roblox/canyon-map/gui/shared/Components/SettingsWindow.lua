-- SettingsWindow: volume sliders, graphics quality, visibility of the interface.
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local Icons = require(Root.Icons)
local Layout = require(Root.Controllers.Layout)
local SettingsStore = require(Root.Controllers.SettingsStore)

local C = Config.Colors
local T = Config.Text
local SettingsWindow = {}

function SettingsWindow.create(gui)
	local window = Kit.window(gui, "Settings", T.settings, "gear")
	local list = Kit.make("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -22, 1, -38),
		CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.TextDim,
	}, window.body)
	Kit.make("UIPadding", { PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 6) }, list)
	Kit.list(list, false, 6)

	local order, total = 0, 8
	local function nextOrder(height)
		order = order + 1
		total = total + height + (order > 1 and 6 or 0)
		list.CanvasSize = UDim2.fromOffset(0, total)
		return order
	end
	local function section(text)
		Kit.label(list, {
			Name = "Section", Text = text, TextSize = 13, TextColor3 = C.TextDim, LayoutOrder = nextOrder(22),
			Size = UDim2.new(1, 0, 0, 22), TextYAlignment = Enum.TextYAlignment.Bottom,
		})
	end
	local function row(icon, title, height)
		local frame = Kit.make("Frame", {
			Name = "Row", BackgroundColor3 = C.Raised, BackgroundTransparency = 0.35, LayoutOrder = nextOrder(height or 48),
			Size = UDim2.new(1, 0, 0, height or 48),
		}, list)
		Kit.corner(frame, 10)
		local ic = Icons.new(icon, 20, frame)
		ic.Position = UDim2.fromOffset(13, 14)
		Kit.label(frame, { Name = "Title", Text = title, TextSize = 14, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(0.5, -44, 0, 48) })
		return frame
	end

	local function volume(key, icon, title)
		local frame = row(icon, title)
		local percent = Kit.label(frame, {
			Name = "Percent", TextSize = 13, TextColor3 = C.TextDim, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0),
			Size = UDim2.fromOffset(42, 48), TextXAlignment = Enum.TextXAlignment.Right, Text = "",
		})
		local slider = Kit.slider(frame, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -54, 0, 0), Size = UDim2.new(0.5, -58, 0, 48),
		}, SettingsStore.get(key), function(v)
			SettingsStore.set(key, v)
		end)
		SettingsStore.bind(key, function(v)
			percent.Text = string.format("%d%%", math.floor(v * 100 + 0.5))
			if slider.value ~= v then
				slider.set(v)
			end
		end)
	end
	local function switch(key, icon, title)
		local frame = row(icon, title)
		frame.Title.Size = UDim2.new(1, -120, 0, 48)
		local control = Kit.switch(frame, {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(60, 44),
		}, SettingsStore.get(key), function(on)
			SettingsStore.set(key, on)
		end)
		SettingsStore.bind(key, function(on)
			if control.value ~= on then
				control.set(on)
			end
		end)
	end

	section(T.sound)
	volume("music", "music", T.music)
	volume("sfx", "sound", T.sfx)

	section(T.graphics)
	local frame = row("screen", T.graphicsHint, 98)
	frame.Title.Size = UDim2.new(1, -56, 0, 44)
	frame.Title.TextColor3 = C.TextDim
	frame.Title.TextSize = 13
	frame.Title.TextWrapped = true
	local titles = {}
	for i, level in ipairs(Config.Graphics) do
		titles[i] = level.title
	end
	local quality = Kit.segmented(frame, {
		Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 0, 42),
	}, titles, SettingsStore.get("graphics"), function(i)
		SettingsStore.set("graphics", i)
	end)
	SettingsStore.bind("graphics", function(i)
		if quality.index ~= i then
			quality.set(i)
		end
	end)

	section(T.interface)
	switch("showInterface", "layout", T.showInterface)
	switch("showStats", "coin", T.showStats)
	switch("showHotbar", "sword", T.showHotbar)

	local note = Kit.label(window.body, {
		Name = "Note", Text = "", TextSize = 12, TextColor3 = C.TextDim, Font = Config.Font.Regular,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -8), Size = UDim2.new(1, -32, 0, 16),
	})
	SettingsStore.onLoaded = function()
		note.Text = SettingsStore.persistent and T.saved or T.notSaved
	end

	Layout.bind(function(info)
		window.layout(math.min(460, info.width / info.scale - 20), math.min(560, info.height / info.scale - 14), info.scale)
	end)
	return window
end

return SettingsWindow
