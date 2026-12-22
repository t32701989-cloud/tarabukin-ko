-- MenuWindow: who and where the player is, exact statistics and the main actions.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local Icons = require(Root.Icons)
local NumberFormat = require(Root.NumberFormat)
local Layout = require(Root.Controllers.Layout)
local Social = require(Root.Controllers.Social)
local StatSource = require(Root.Controllers.StatSource)

local C = Config.Colors
local T = Config.Text
local MenuWindow = {}

-- windows: { inventory, settings }
function MenuWindow.create(gui, windows)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Menu", T.menu, "menu", Config.Paint.Blue)
	local body = window.body

	local card = Kit.make("Frame", {
		Name = "Player", BackgroundColor3 = C.Track, BackgroundTransparency = 0.6, Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 0, 64),
	}, body)
	Kit.corner(card, 6)
	local avatar = Kit.make("ImageLabel", {
		Name = "Avatar", BackgroundColor3 = C.Window, Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(46, 46),
		Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", player.UserId),
	}, card)
	Kit.corner(avatar, 23)
	Kit.stroke(avatar, 0, C.Ink, 3)
	local playerName = Kit.label(card, { Name = "PlayerName", Text = player.DisplayName, Font = Config.Font.Heavy, TextSize = 18, Position = UDim2.fromOffset(66, 11), Size = UDim2.new(1, -78, 0, 20) })
	Kit.ink(playerName, 2)
	local pin = Icons.new("pin", 14, card, C.TextDim)
	pin.Position = UDim2.fromOffset(66, 36)
	local place = Kit.label(card, {
		Name = "Place", Text = "", TextSize = 13, TextColor3 = C.TextDim, Font = Config.Font.Regular,
		Position = UDim2.fromOffset(84, 34), Size = UDim2.new(1, -94, 0, 18),
	})

	local writers = {}
	local stats = Kit.make("Frame", {
		Name = "Stats", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 82), Size = UDim2.new(1, -28, 0, 44),
	}, body)
	local n = #Config.Stats
	local narrow = false
	for i, stat in ipairs(Config.Stats) do
		local cell = Kit.make("Frame", {
			Name = stat.name, BackgroundColor3 = C.Track, BackgroundTransparency = 0.6,
			Position = UDim2.new((i - 1) / n, i == 1 and 0 or 3, 0, 0), Size = UDim2.new(1 / n, (i == 1 or i == n) and -3 or -6, 1, 0),
		}, stats)
		Kit.corner(cell, 6)
		local icon = Icons.new(stat.icon, 20, cell, nil, 1.5)
		icon.Position = UDim2.new(0, 6, 0.5, -10)
		local value = Kit.label(cell, {
			Name = "Value", TextSize = 13, TextColor3 = stat.color, Text = "—",
			Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -33, 1, 0),
		})
		local current = nil
		local function write()
			local short = current and math.abs(current) >= (narrow and 1e7 or 1e9)      -- longer numbers do not fit
			value.TextSize = narrow and 12 or 13
			value.Text = not current and "—" or (short and NumberFormat.short or NumberFormat.full)(current)
		end
		StatSource.watch(player, stat.name, function(v)
			current = v
			write()
		end)
		table.insert(writers, write)
	end

	local buttons = Kit.make("Frame", {
		Name = "Buttons", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 134), Size = UDim2.new(1, -28, 0, 104),
	}, body)
	local function action(name, text, icon, column, line, width, paint, onClick)
		return Kit.button(buttons, {
			name = name, text = text, icon = icon, iconSize = 25, textSize = 15, paint = paint, onClick = onClick,
			holder = {
				Position = UDim2.new(column / 2, column > 0 and 4 or 0, 0, line * 54),
				Size = UDim2.new(width / 2, width == 2 and 0 or -4, 0, 48),
			},
		})
	end
	local backpack = action("Backpack", T.backpack, "backpack", 0, 0, 1, Config.Paint.Orange, function() windows.inventory.open() end)
	local settings = action("Settings", T.settings, "gear", 1, 0, 1, Config.Paint.Gray, function() windows.settings.open() end)
	local friends = action("Friends", T.invite, "friends", 0, 1, 2, Config.Paint.Blue, Social.invite)
	local continue_ = Kit.button(body, {
		name = "Continue", text = T.continue, textSize = 18, paint = Config.Paint.Green, onClick = window.close,
		holder = { Position = UDim2.fromOffset(14, 242), Size = UDim2.new(1, -28, 0, 46) },
	})
	local keys = Kit.label(body, {
		Name = "Keys", TextSize = 12, TextColor3 = C.TextDim, Font = Config.Font.Regular, Position = UDim2.fromOffset(14, 296),
		Size = UDim2.new(1, -28, 0, 18), TextXAlignment = Enum.TextXAlignment.Center,
		Text = string.format(T.keys, Config.BackpackKey.Name, Config.MenuKey.Name, Config.HotbarSlots),
	})

	-- the world comes from the map's own MapConfig module
	local module = ReplicatedStorage:FindFirstChild("MapConfig")
	local MapConfig = module and require(module)
	local function updatePlace()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local field, world = nil, nil
		if MapConfig and root then
			field, world = MapConfig.fieldAt(root.Position)
		end
		if world then
			place.Text = string.format(T.world, world.id, world.name)
				.. (narrow and "" or "  ·  " .. string.format(T.field, field, MapConfig.FIELDS))
		end
		place.Visible = world ~= nil
		pin.Visible = world ~= nil
	end
	window.onOpen = function()
		updatePlace()
		task.spawn(function()
			while window.isOpen do
				task.wait(0.5)
				updatePlace()
			end
		end)
	end

	Layout.bind(function(info)
		keys.Visible = info.keyboard
		narrow = info.narrow and info.width < 480
		for _, write in ipairs(writers) do
			write()
		end
		-- a low screen (a phone on its side): three buttons in one line instead of two lines
		local height = info.keyboard and 384 or 362
		local low = info.height / info.scale < height + 14
		local third = low and 1 / 3 or 1 / 2
		backpack.holder.Size = UDim2.new(third, -4, 0, 48)
		settings.holder.Position = UDim2.new(third, low and 2 or 4, 0, 0)
		settings.holder.Size = UDim2.new(third, -4, 0, 48)
		friends.label.Text = low and T.inviteShort or T.invite
		friends.holder.Position = low and UDim2.new(2 / 3, 4, 0, 0) or UDim2.fromOffset(0, 54)
		friends.holder.Size = low and UDim2.new(1 / 3, -4, 0, 48) or UDim2.new(1, 0, 0, 48)
		continue_.holder.Position = UDim2.fromOffset(14, low and 188 or 242)
		keys.Position = UDim2.fromOffset(14, low and 242 or 296)
		window.layout(math.min(low and 600 or 420, info.width / info.scale - 20), low and height - 54 or height, info.scale)
	end)
	return window
end

return MenuWindow
