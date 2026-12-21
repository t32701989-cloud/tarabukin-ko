-- StatsPanel: strength, coins and money on the left. Numbers follow the real player data.
local Players = game:GetService("Players")

local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local Icons = require(Root.Icons)
local NumberFormat = require(Root.NumberFormat)
local Layout = require(Root.Controllers.Layout)
local SettingsStore = require(Root.Controllers.SettingsStore)
local StatSource = require(Root.Controllers.StatSource)

local C = Config.Colors
local StatsPanel = {}

local function row(parent, order, stat)
	local holder, panel = Kit.panel(parent, { Name = stat.name, LayoutOrder = order }, 11)
	local chip = Kit.make("Frame", {
		Name = "Chip", BackgroundColor3 = stat.color, BackgroundTransparency = 0.82, AnchorPoint = Vector2.new(0, 0.5),
	}, panel)
	Kit.corner(chip, 8)
	local iconBox = Kit.make("Frame", {
		Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(24, 24),
	}, chip)
	Icons.new(stat.icon, 24, iconBox)
	local pop = Kit.make("UIScale", {}, iconBox)
	local title = Kit.label(panel, { Name = "Title", Text = stat.title, TextSize = 11, TextColor3 = C.TextDim, Font = Config.Font.Regular })
	local number = Kit.label(panel, { Name = "Value", Text = "—", TextColor3 = stat.color })

	local self = { holder = holder }
	local shown = Kit.make("NumberValue", { Name = "Shown" }, holder)
	local target, exact = nil, false
	local running = nil
	local function write()
		if target == nil then
			number.Text = "—"                      -- this statistic does not exist in the game yet
		else
			number.Text = (exact and NumberFormat.full or NumberFormat.short)(shown.Value)
		end
	end
	shown:GetPropertyChangedSignal("Value"):Connect(write)
	function self.set(value)
		local first = target == nil
		target = value
		if running then
			running:Cancel()
			running = nil
		end
		if value == nil or first then
			shown.Value = value or 0
			write()
			return
		end
		running = Kit.tween(shown, 0.45, { Value = value })
		pop.Scale = 1.18
		Kit.tween(pop, 0.3, { Scale = 1 })
	end
	function self.layout(phone, wide)
		exact = wide
		local height, chipSize = phone and 30 or 44, phone and 24 or 32
		local width = (phone and 106 or 138) + (wide and 56 or 0)
		Kit.tween(holder, 0.16, { Size = UDim2.fromOffset(width, height) })
		chip.Size = UDim2.fromOffset(chipSize, chipSize)
		chip.Position = UDim2.new(0, phone and 3 or 6, 0.5, 0)
		pop.Parent.Size = UDim2.fromOffset(24, 24)
		title.Visible = not phone
		local left = chipSize + (phone and 11 or 15)
		title.Position = UDim2.fromOffset(left, 6)
		title.Size = UDim2.new(1, -left - 8, 0, 12)
		number.Position = UDim2.fromOffset(left, phone and 0 or 18)
		number.Size = UDim2.new(1, -left - 6, 0, phone and 30 or 20)
		number.TextSize = phone and 15 or 17
		write()
	end
	return self
end

function StatsPanel.start(gui)
	local box = Kit.make("Frame", {
		Name = "Stats", BackgroundTransparency = 1, Size = UDim2.fromOffset(200, 190),
	}, gui)
	local scale = Kit.make("UIScale", {}, box)
	local list = Kit.list(box, false, 6)

	local rows = {}
	for i, stat in ipairs(Config.Stats) do
		rows[i] = row(box, i, stat)
		StatSource.watch(Players.LocalPlayer, stat.name, rows[i].set)
	end

	-- the small arrow shows exact numbers (12.3K -> 12 345); on phones they are in the menu window
	local wide = false
	local arrow, back, layout
	arrow = Kit.button(box, {
		name = "Details", icon = "right", iconSize = 14, corner = 8, style = "raised",
		holder = { Size = UDim2.fromOffset(44, 24), LayoutOrder = 99 },
		onClick = function()
			wide = not wide
			arrow.icon.Visible = not wide
			back.Visible = wide
			layout(Layout.get())
		end,
	})
	back = Icons.new("left", 14, arrow.icon.Parent)
	back.AnchorPoint = Vector2.new(0.5, 0.5)
	back.Position = UDim2.fromScale(0.5, 0.5)
	back.Visible = false

	layout = function(info)
		scale.Scale = info.scale
		arrow.holder.Visible = not info.phone
		arrow.holder.Size = UDim2.fromOffset(44, info.touch and 38 or 24)
		list.Padding = UDim.new(0, info.phone and 4 or 6)
		for _, r in ipairs(rows) do
			r.layout(info.phone, wide and not info.phone)
		end
		-- right under the buttons on phones; a little lower on big screens
		local top = 8 + 54 * info.scale + (info.phone and 8 or math.max(16, info.height * 0.1))
		box.Position = UDim2.fromOffset(10, math.floor(top))
	end
	Layout.bind(layout)

	local function visibility()
		box.Visible = SettingsStore.get("showInterface") and SettingsStore.get("showStats")
	end
	SettingsStore.bind("showInterface", visibility)
	SettingsStore.bind("showStats", visibility)
end

return StatsPanel
