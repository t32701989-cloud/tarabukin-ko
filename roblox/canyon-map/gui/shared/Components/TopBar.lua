-- TopBar: the row of buttons in the top left corner: menu, chat, friends | backpack | settings.
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local Layout = require(Root.Controllers.Layout)
local Equipment = require(Root.Controllers.Equipment)
local SettingsStore = require(Root.Controllers.SettingsStore)
local Social = require(Root.Controllers.Social)

local C = Config.Colors
local TopBar = {}

local BUTTON, PAD, GAP = 48, 3, 2

-- windows: { menu, inventory, settings }
function TopBar.start(gui, windows)
	local row = Kit.make("Frame", {
		Name = "TopBar", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 8),
		Size = UDim2.fromOffset(280, BUTTON + PAD * 2),
	}, gui)
	local scale = Kit.make("UIScale", {}, row)
	Kit.list(row, true, 8)

	local function group(name, order, count)
		local holder, panel = Kit.panel(row, {
			Name = name, LayoutOrder = order,
			Size = UDim2.fromOffset(count * BUTTON + (count - 1) * GAP + PAD * 2, BUTTON + PAD * 2),
		}, 13)
		local inner = Kit.make("Frame", {
			Name = "Buttons", BackgroundTransparency = 1, Position = UDim2.fromOffset(PAD, PAD),
			Size = UDim2.new(1, -PAD * 2, 1, -PAD * 2),
		}, panel)
		Kit.list(inner, true, GAP)
		return holder, inner
	end
	local function add(parent, order, name, icon, onClick)
		return Kit.button(parent, {
			name = name, icon = icon, iconSize = 26, corner = 10, onClick = onClick,
			holder = { Size = UDim2.fromOffset(BUTTON, BUTTON), LayoutOrder = order },
		})
	end

	local mainHolder, main = group("Main", 1, 3)
	local menu = add(main, 1, "Menu", "menu", windows.menu.toggle)
	local chat = add(main, 2, "Chat", "chat", Social.toggleChat)
	add(main, 3, "Friends", "friends", Social.invite)
	local bagHolder, bag = group("Bag", 2, 1)
	local backpack = add(bag, 1, "Backpack", "backpack", windows.inventory.toggle)
	local _, gearBox = group("Gear", 3, 1)
	local gear = add(gearBox, 1, "Settings", "gear", windows.settings.toggle)

	windows.menu.onState = menu.setActive
	windows.inventory.onState = backpack.setActive
	windows.settings.onState = gear.setActive
	Social.onChat(chat.setActive)

	-- small number on the backpack: how many items are inside
	local badge = Kit.make("Frame", {
		Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 3), Size = UDim2.fromOffset(20, 16),
		BackgroundColor3 = C.AccentDark, Visible = false, ZIndex = 3,
	}, backpack.holder)
	Kit.corner(badge, 8)
	local badgeText = Kit.label(badge, {
		Size = UDim2.fromScale(1, 1), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, Text = "",
	})
	Equipment.onChanged(function()
		local n = #Equipment.items()
		badge.Visible = n > 0
		badgeText.Text = n > 99 and "99+" or tostring(n)
	end)

	Layout.bind(function(info)
		scale.Scale = info.scale
	end)
	-- with the interface switched off only the gear stays, so it can always be switched on again
	SettingsStore.bind("showInterface", function(on)
		mainHolder.Visible = on
		bagHolder.Visible = on
	end)
end

return TopBar
