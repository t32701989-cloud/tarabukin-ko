-- DailyWindow: ten rewards for the time in the game on this day. A card shows after how many minutes it opens and what is
-- inside; the last one is a weapon. The server keeps the time and checks everything (PlayerData.takeDaily).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemIcon = require(Gui:WaitForChild("Components"):WaitForChild("ItemIcon"))
local ItemStyle = require(Gui.Components:WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P = Config.Text, Look.Paint
local short = NumberFormat.short
local CELL_W, CELL_H, GAP = 122, 168, 9
local GREEN, YELLOW = Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 222, 60)
local READY = { Color3.fromRGB(255, 226, 96), Color3.fromRGB(240, 150, 30) }
local CLOSED = { Color3.fromRGB(150, 112, 236), Color3.fromRGB(84, 52, 168) }
local WEAPON = { Color3.fromRGB(255, 140, 214), Color3.fromRGB(190, 48, 150) }
local TAKEN = { Color3.fromRGB(120, 128, 150), Color3.fromRGB(74, 80, 100) }

local DailyWindow = {}

-- 65 -> "1:05", 3700 -> "1:01:40"
local function clock(seconds)
	seconds = math.max(0, math.ceil(seconds))
	local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
	return h > 0 and string.format("%d:%02d:%02d", h, m, s) or string.format("%d:%02d", m, s)
end

-- on: ready() when a new reward can be taken, taken(info) after taking one, button(text, ready) for the button on the screen
function DailyWindow.create(gui, on)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Daily", T.dailyTitle, "gift", P.Purple)
	local body = window.body

	local banner = Kit.box(body, { Name = "Banner", Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, 34) }, 3, 5)
	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1) }, banner)
	Kit.corner(fill, 4)
	Kit.gradient(fill, Kit.paint(P.Green))
	local spent = ItemStyle.text(banner, { Name = "Today", Text = "", TextSize = 15, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.6, -12, 1, 0), ZIndex = 3 }, 2.5)
	local reset = ItemStyle.text(banner, {
		Name = "Reset", Text = "", TextSize = 13, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0.5, -12, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3,
	}, 2.5)
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 52), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, body)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, grid)
	Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	local function weaponOf(reward)                          -- nil when the player already has it: then the card shows money
		return reward.weapon and not Config.has(player:GetAttribute("Gear"), reward.weapon) and reward.weapon or nil
	end

	local waiting, update = false, nil
	local function take(index)
		if waiting then
			return
		end
		waiting = true
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer("daily", index)
		end)
		waiting = false
		if ok and done then
			on.taken(info)
		else
			Kit.toast(T.wait)
		end
		update()
	end

	local cards = {}
	for i, reward in ipairs(Config.Daily) do
		local frame, face, setPaint = Kit.plate("Frame", grid, { Name = "Reward" .. i, LayoutOrder = i }, { paint = CLOSED, radius = 8 })
		local c = { setPaint = setPaint, line = Kit.stroke(frame, 1, Look.Item.Selected, 3), face = face }
		c.minutes = ItemStyle.text(face, {
			Name = "Minutes", Text = string.format(T.dailyMinutes, reward.minutes), TextSize = 16, Position = UDim2.fromOffset(2, 5), Size = UDim2.new(1, -4, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
		}, 2.5)
		c.box = Kit.make("Frame", {
			Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 27), Size = UDim2.fromOffset(62, 62), ZIndex = 2,
		}, face)
		c.amount = ItemStyle.text(face, {
			Name = "Amount", Text = "", TextSize = 19, TextWrapped = true, Position = UDim2.fromOffset(3, 88), Size = UDim2.new(1, -6, 0, 30), TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, 2.5)
		c.button = Kit.button(face, {
			name = "Take", text = "", textSize = 14, paint = P.Gray, holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.new(1, -10, 0, 42), ZIndex = 3 },
			onClick = function()
				if c.state == "ready" then
					take(i)
				end
			end,
		})
		c.check = ItemStyle.check(face, UDim2.new(1, -5, 0, 5))
		cards[i] = c
	end

	local function picture(c, i, weapon)                     -- drawn again only when it has changed
		if c.weapon == (weapon or false) then
			return
		end
		c.weapon = weapon or false
		c.box:ClearAllChildren()
		local tool = weapon and Shop.Items:FindFirstChild(weapon)
		if tool then
			ItemIcon(tool, 62, c.box)
			return
		end
		local size = math.min(62, 36 + i * 3)                    -- more money: a bigger picture
		local icon = Icons.new(i <= 3 and "coin" or "coins", size, c.box, nil, 3)
		icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	end

	local lastReady = nil
	update = function()
		local from = player:GetAttribute("DailyFrom")
		if not from then
			return                                               -- the progress is not loaded yet
		end
		local now = Workspace:GetServerTimeNow()
		local seconds, taken, world = math.max(0, now - from), player:GetAttribute("DailyTaken"), player:GetAttribute("World") or 1
		local ready, wait = 0, nil
		for i, reward in ipairs(Config.Daily) do
			local left = reward.minutes * 60 - seconds
			local state = Config.has(taken, i) and "taken" or left <= 0 and "ready" or "closed"
			if state == "ready" then
				ready = ready + 1
			elseif state == "closed" then
				wait = wait or left
			end
			if window.isOpen then
				local c = cards[i]
				local weapon = weaponOf(reward)
				if state == "taken" and reward.weapon then
					weapon = c.weapon == nil and reward.weapon or c.weapon or nil        -- what was inside stays on the card
				end
				picture(c, i, weapon)
				c.amount.Text = weapon and string.gsub(weapon, "-", "-\n") or "$" .. short(Config.dailyMoney(i, world))
				c.amount.TextSize = weapon and 13 or 19
				c.amount.TextColor3 = weapon and YELLOW or GREEN
				local paint = state .. tostring(weapon)
				if c.paint ~= paint then
					c.paint, c.state = paint, state
					c.setPaint(state == "taken" and TAKEN or state == "ready" and READY or weapon and WEAPON or CLOSED)
					c.line.Transparency = state == "ready" and 0 or 1
					c.check.Visible = state == "taken"
					c.button.setColor(state == "ready" and P.Green or P.Gray)
				end
				c.button.label.Text = state == "taken" and T.dailyTaken or state == "ready" and T.dailyTake or clock(left)
			end
		end
		if window.isOpen then
			spent.Text = string.format(T.dailyToday, clock(math.floor(seconds)))
			reset.Text = string.format(T.dailyReset, clock(86400 - now % 86400))
			local last = Config.Daily[#Config.Daily].minutes * 60
			fill.Size = UDim2.fromScale(math.clamp(seconds / last, 0, 1), 1)
			fill.Visible = seconds > last * 0.01
		end
		on.button(ready > 0 and T.dailyNow or wait and clock(wait) or T.dailyEnd, ready > 0)
		if lastReady and ready > lastReady and not window.isOpen then
			on.ready()
		end
		lastReady = ready
	end
	window.onOpen = update
	for _, name in ipairs({ "DailyFrom", "DailyTaken", "World", "Gear" }) do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	task.spawn(function()
		while true do
			update()
			task.wait(0.5)
		end
	end)

	Layout.bind(function(info)
		local w = math.min(5 * (CELL_W + GAP) + 40, info.width / info.scale - 16)
		local h = math.min(2 * (CELL_H + GAP) + 130, info.height / info.scale - 14)
		window.layout(w, h, info.scale)
		grid.Size = UDim2.fromOffset(w - 24, h - 56 - 52 - 10)
		local columns = ItemStyle.columns(padding, w - 24, CELL_W, GAP)
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#Config.Daily / columns) * (CELL_H + GAP) - GAP + 10)
		local narrow = w < 430
		window.title.TextSize = narrow and 16 or 23
		spent.TextSize, reset.TextSize = narrow and 11 or 15, narrow and 10 or 13
		update()
	end)
	return window
end

return DailyWindow
