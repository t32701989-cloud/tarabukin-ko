-- StatsPanel: strength and money in the lower left corner (on touch screens under the big buttons). Numbers follow the real
-- player data. Next to a number stands a smaller green text: what was added last, or a text of the game (setExtra).
local Players = game:GetService("Players")

local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local Icons = require(Root.Icons)
local NumberFormat = require(Root.NumberFormat)
local Layout = require(Root.Controllers.Layout)
local SettingsStore = require(Root.Controllers.SettingsStore)
local StatSource = require(Root.Controllers.StatSource)

local StatsPanel = {}

local ROW, ICON = 73, 72                -- sizes for a 1920 x 1080 screen, see Layout.hud
local rows = {}

local function number(parent, order, name, size, colors)
	local label = Kit.label(parent, {
		Name = name, LayoutOrder = order, Text = "", FontFace = Config.Font.Numbers, TextSize = size, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0), TextTruncate = Enum.TextTruncate.None,
	})
	Kit.ink(label, 4.5)
	Kit.gradient(label, ColorSequence.new(colors[1], colors[2]))
	return label
end

local function row(parent, order, stat)
	local frame = Kit.make("Frame", { Name = stat.name, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(620, ROW) }, parent)
	local iconBox = Kit.make("Frame", {
		Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(ICON, ICON),
	}, frame)
	local picture = Icons.new(stat.icon, ICON - 8, iconBox, nil, 4)
	picture.AnchorPoint, picture.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local pop = Kit.make("UIScale", {}, iconBox)
	local line = Kit.make("Frame", { Name = "Line", BackgroundTransparency = 1, Position = UDim2.fromOffset(92, 0), Size = UDim2.new(1, -92, 1, 0) }, frame)
	Kit.list(line, true, 18, { VerticalAlignment = Enum.VerticalAlignment.Center })
	local value = number(line, 1, "Value", 51, stat.paint)
	local green = { stat.extraColor:Lerp(Color3.new(1, 1, 1), 0.12), stat.extraColor:Lerp(Color3.new(0, 0, 0), 0.12) }
	local extra = number(line, 2, "Extra", 44, green)

	local self = { frame = frame }
	local shown = Kit.make("NumberValue", { Name = "Shown" }, frame)
	local target, running = nil, nil
	local own = false                      -- the game writes its own text next to the number
	local gains = 0
	local function write()
		value.Text = target == nil and "—" or (stat.prefix or "") .. NumberFormat.short(shown.Value)
	end
	shown:GetPropertyChangedSignal("Value"):Connect(write)
	local function gained(amount)
		gains = gains + 1
		local mine = gains
		extra.Text = "+" .. (stat.prefix or "") .. NumberFormat.short(amount)
		task.delay(2.5, function()
			if gains == mine and not own then
				extra.Text = ""
			end
		end)
	end
	function self.set(new)
		local old = target
		target = new
		if running then
			running:Cancel()
			running = nil
		end
		if new == nil or old == nil then
			shown.Value = new or 0
			write()
			return
		end
		running = Kit.tween(shown, 0.45, { Value = new })
		if new > old then
			pop.Scale = 1.16
			Kit.tween(pop, 0.3, { Scale = 1 })
			if not own and new - old >= 1 then
				gained(new - old)
			end
		end
	end
	function self.setExtra(text)
		own = text ~= nil
		extra.Text = text or ""
	end
	-- a small yellow button on the corner of the picture; the whole picture can be pressed too
	function self.setPlus(onClick)
		local hit = Kit.make("TextButton", { Name = "Plus", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, iconBox)
		local plus = Kit.button(iconBox, {
			name = "PlusFace", icon = "plus", iconSize = 24, iconInk = 3, ink = 4, edge = 2, paint = Config.Paint.Yellow,
			holder = { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 5, 1, 6), Size = UDim2.fromOffset(42, 42), ZIndex = 4 },
		})
		plus.button.Active = false
		hit.MouseEnter:Connect(function() plus.setColor(Config.Paint.Orange) end)
		hit.MouseLeave:Connect(function() plus.setColor(Config.Paint.Yellow) end)
		hit.Activated:Connect(onClick)
	end
	return self
end

-- a text of the game next to a number: "(+250)"; nil shows the last gain again
function StatsPanel.setExtra(name, text)
	if rows[name] then
		rows[name].setExtra(text)
	end
end

function StatsPanel.setPlus(name, onClick)
	if rows[name] then
		rows[name].setPlus(onClick)
	end
end

function StatsPanel.start(gui)
	local box = Kit.make("Frame", { Name = "Stats", BackgroundTransparency = 1 }, gui)
	local scale = Kit.make("UIScale", {}, box)
	Kit.list(box, false, 0)
	local count = 0
	for i, stat in ipairs(Config.Stats) do
		if stat.hud then
			count = count + 1
			rows[stat.name] = row(box, i, stat)
			StatSource.watch(Players.LocalPlayer, stat.name, rows[stat.name].set)
		end
	end
	box.Size = UDim2.fromOffset(620, count * ROW)

	Layout.bind(function(info)
		scale.Scale = info.hud
		if info.touch then                      -- the lower left corner belongs to the thumbstick
			box.AnchorPoint = Vector2.new(0, 0)
			box.Position = UDim2.fromOffset(6, math.floor(info.column + 159 * info.hud + 6))
		else
			box.AnchorPoint = Vector2.new(0, 1)
			box.Position = UDim2.new(0, math.floor(16 * info.hud), 1, -math.floor(13 * info.hud))
		end
	end)

	local function visibility()
		box.Visible = SettingsStore.get("showInterface") and SettingsStore.get("showStats")
	end
	SettingsStore.bind("showInterface", visibility)
	SettingsStore.bind("showStats", visibility)
end

return StatsPanel
