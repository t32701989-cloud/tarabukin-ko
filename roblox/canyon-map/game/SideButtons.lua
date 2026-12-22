-- SideButtons: the big buttons on the left (shop, index of pets, shop for Robux), the plate "x2" over the numbers and the square buttons on the right: daily rewards and own pets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent:WaitForChild("Config"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local SettingsStore = require(Gui.Controllers:WaitForChild("SettingsStore"))

local T, P = Config.Text, Look.Paint
local SideButtons = {}

-- sizes for a 1920 x 1080 screen, see Layout.hud
local WIDTH, HEIGHT, STEP, SQUARE = 202, 72, 87, 84
local LINE = 34                  -- between the two square buttons, with the time under the gift

-- a faint pattern on the face of a button
local function studs(face)
	for y = 0, 2 do
		for x = 0, 8 do
			local dot = Kit.make("Frame", {
				Name = "Stud", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, Position = UDim2.fromOffset(9 + x * 21, 8 + y * 19), Size = UDim2.fromOffset(9, 9),
			}, face)
			Kit.corner(dot, 5)
		end
	end
end
local function cross(face)
	for _, turn in ipairs({ 45, -45 }) do
		Kit.make("Frame", {
			Name = "Line", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.88, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(100, 4), Rotation = turn,
		}, face)
	end
end

-- "!" on the corner of a button
local function mark(holder)
	local alert = Kit.make("Frame", {
		Name = "Alert", BackgroundColor3 = Color3.fromRGB(236, 40, 44), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(32, 32),
		ZIndex = 5, Visible = false,
	}, holder)
	Kit.corner(alert, 16)
	Kit.stroke(alert, 0, Color3.fromRGB(52, 6, 10), 4)
	ItemStyle.text(alert, { Name = "Mark", Text = "!", TextSize = 27, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center }, 3)
	return alert
end

-- on: shop(), index(), pets(), daily(), robux()
function SideButtons.start(gui, on)
	local left = Kit.make("Frame", { Name = "Side", BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, STEP * 2 + HEIGHT) }, gui)
	local leftScale = Kit.make("UIScale", {}, left)
	local function big(name, text, icon, paint, y, onClick)
		local b = Kit.button(left, {
			name = name, text = text, textSize = name == "Robux" and 26 or 29, textInk = 4, icon = icon, iconSize = 46, iconInk = 4, iconLeft = 7, gap = 6, paint = paint, ink = 4, edge = 4, radius = 7,
			holder = { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(WIDTH, HEIGHT) }, onClick = onClick,
		})
		studs(b.face)
		return b
	end
	local shop = big("Shop", T.shopButton, "cart", P.Green, 0, on.shop)
	big("Index", T.indexButton, "book", P.Blue, STEP, on.index)
	local robux = big("Robux", T.robuxButton, "robux", P.Yellow, STEP * 2, on.robux)

	-- "x2 money" is switched off until it is bought; touch screens have no place for it, there it is only in the window
	local boost = Kit.make("TextButton", { Name = "Boost", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(300, 48) }, gui)
	local boostScale = Kit.make("UIScale", {}, boost)
	local switch = Kit.box(boost, { Name = "Off", BackgroundColor3 = Color3.fromRGB(206, 44, 48), BackgroundTransparency = 0, Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(94, 38) }, 4, 19)
	Kit.corner(Kit.make("Frame", { Name = "Knob", BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(30, 30), ZIndex = 2 }, switch), 15)
	ItemStyle.text(switch, { Name = "State", Text = T.boostOff, TextSize = 15, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -42, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 }, 2)
	local boostText = Kit.label(boost, { Name = "Label", Text = T.boost, FontFace = Look.Font.Numbers, TextSize = 34, Position = UDim2.fromOffset(110, 0), Size = UDim2.new(1, -110, 1, 0), TextTruncate = Enum.TextTruncate.None })
	Kit.ink(boostText, 4)
	Kit.gradient(boostText, ColorSequence.new(Color3.fromRGB(190, 255, 120), Color3.fromRGB(70, 214, 50)))
	boost.Activated:Connect(on.robux)

	local alert = mark(shop.holder)                          -- there is money for something new

	local right = Kit.make("Frame", { Name = "Right", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(SQUARE, SQUARE * 2 + LINE) }, gui)
	local rightScale = Kit.make("UIScale", {}, right)
	local pets = Kit.button(right, {
		name = "Pets", icon = "paw", iconSize = 62, iconInk = 4, paint = P.Orange, ink = 4, edge = 4, radius = 7, holder = { Position = UDim2.fromOffset(0, SQUARE + LINE), Size = UDim2.fromOffset(SQUARE, SQUARE) },
		onClick = on.pets,
	})
	cross(pets.face)
	local daily = Kit.button(right, {
		name = "Daily", icon = "gift", iconSize = 60, iconInk = 4, paint = P.Purple, ink = 4, edge = 4, radius = 7, holder = { Size = UDim2.fromOffset(SQUARE, SQUARE) },
		onClick = on.daily,
	})
	cross(daily.face)
	-- a touch screen has no place for a third button on the left: the thumbstick is there. A square one stands over the gift
	local robuxSmall = Kit.button(right, {
		name = "Robux", icon = "robux", iconSize = 60, iconInk = 4, paint = P.Yellow, ink = 4, edge = 4, radius = 7, holder = { Position = UDim2.fromOffset(0, -SQUARE - 10), Size = UDim2.fromOffset(SQUARE, SQUARE) },
		onClick = on.robux,
	})
	cross(robuxSmall.face)
	local dailyAlert = mark(daily.holder)
	dailyAlert.Position = UDim2.fromOffset(4, 4)
	local dailyText = ItemStyle.text(right, {
		Name = "DailyText", Text = "", TextSize = 21, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, SQUARE + 2), Size = UDim2.fromOffset(150, 26),
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3,
	}, 3)

	local small = false
	Layout.bind(function(info)
		leftScale.Scale, rightScale.Scale = info.hud, info.hud
		local edge = math.floor(14 * info.hud)
		left.Position = UDim2.fromOffset(edge, info.column)
		boostScale.Scale = info.hud
		boost.Position = UDim2.new(0, math.floor(16 * info.hud), 1, -math.floor(166 * info.hud))
		small = info.touch
		left.Size = UDim2.fromOffset(WIDTH, (small and STEP or STEP * 2) + HEIGHT)
		robux.holder.Visible, robuxSmall.holder.Visible = not small, small
		boost.Visible = left.Visible and not small
		if info.phone then
			-- between the panel of the game and the jump button
			right.Position = UDim2.new(1, -edge, 0, info.narrow and info.column + 48 or math.floor(info.height * 0.47 - (SQUARE + LINE) / 2 * info.hud))
		else
			right.Position = UDim2.new(1, -edge, 0.518, -math.floor((SQUARE + LINE) / 2 * info.hud))
		end
	end)
	SettingsStore.bind("showInterface", function(shown)
		left.Visible, right.Visible = shown, shown
		boost.Visible = shown and not small
	end)

	return {
		setAlert = function(shown)
			alert.Visible = shown
		end,
		-- the time until the next daily reward, or that one is ready
		setDaily = function(text, ready)
			dailyText.Text = text
			dailyText.TextColor3 = ready and Color3.fromRGB(140, 255, 60) or Color3.new(1, 1, 1)
			dailyAlert.Visible = ready
			daily.icon.Rotation = 0
		end,
		-- the gift shakes a little while a reward waits
		shake = function(now)
			local k = now % 2.2
			daily.icon.Rotation = dailyAlert.Visible and k < 0.6 and math.sin(k * 32) * 14 * (1 - k / 0.6) or 0
		end,
	}
end

return SideButtons
