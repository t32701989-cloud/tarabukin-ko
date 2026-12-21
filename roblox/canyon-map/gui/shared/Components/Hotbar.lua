-- Hotbar: equipment slots at the bottom center. Click / tap or keys 1-5 take the item, the same action
-- on the selected slot puts it away.
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local ItemIcon = require(Root.Components.ItemIcon)
local Layout = require(Root.Controllers.Layout)
local Equipment = require(Root.Controllers.Equipment)
local SettingsStore = require(Root.Controllers.SettingsStore)

local C = Config.Colors
local Hotbar = {}

local SLOT, GAP, PAD = 56, 5, 6

function Hotbar.start(gui)
	local n = Config.HotbarSlots
	local holder, panel = Kit.panel(gui, {
		Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(n * SLOT + (n - 1) * GAP + PAD * 2, SLOT + PAD * 2),
	}, 14)
	local scale = Kit.make("UIScale", {}, holder)

	-- name of the item in the hands, above the bar
	local nameHolder, namePanel = Kit.panel(holder, {
		Name = "Equipped", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -7),
		Size = UDim2.fromOffset(170, 26), Visible = false, ZIndex = 3,
	}, 9)
	local nameLabel = Kit.label(namePanel, {
		Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), TextSize = 13, Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	local slots = {}
	for i = 1, n do
		local cell = Kit.make("Frame", {
			Name = "Slot" .. i, BackgroundTransparency = 1, Size = UDim2.fromOffset(SLOT, SLOT),
			Position = UDim2.fromOffset(PAD + (i - 1) * (SLOT + GAP), PAD),
		}, panel)
		local button = Kit.make("TextButton", {
			Name = "Button", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Raised,
		}, cell)
		Kit.corner(button, 10)
		local stroke = Kit.stroke(button, 0.92)
		local iconBox = Kit.make("Frame", { Name = "IconBox", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, button)
		local key = Kit.label(button, {
			Name = "Key", Text = tostring(i), TextSize = 11, TextColor3 = C.TextDim,
			Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(12, 12), ZIndex = 3,
		})
		local slot = { cell = cell, button = button, stroke = stroke, iconBox = iconBox, key = key, selected = false, filled = false }
		slot.refresh = Kit.feedback(button, function(hover)
			local color = C.Raised
			if slot.selected then
				color = C.AccentDark
			elseif hover and slot.filled then
				color = C.RaisedHover
			end
			Kit.tween(button, 0.12, { BackgroundColor3 = color, BackgroundTransparency = slot.filled and 0 or 0.55 })
		end)
		button.Activated:Connect(function()
			Equipment.toggleSlot(i)
		end)
		slots[i] = slot
	end

	Equipment.onChanged(function()
		for i, slot in ipairs(slots) do
			local item = Equipment.inSlot(i)
			if slot.tool ~= (item and item.tool) then
				slot.tool = item and item.tool
				slot.iconBox:ClearAllChildren()
				if item then
					local icon = ItemIcon(item.tool, 36, slot.iconBox)
					icon.AnchorPoint = Vector2.new(0.5, 0.5)
					icon.Position = UDim2.fromScale(0.5, 0.5)
				end
			end
			slot.filled = item ~= nil
			local selected = item ~= nil and item.equipped
			if selected ~= slot.selected then
				slot.selected = selected
				Kit.tween(slot.stroke, 0.14, {
					Color = selected and C.Accent or C.Border, Transparency = selected and 0 or 0.92, Thickness = selected and 2 or 1,
				})
				Kit.tween(slot.cell, 0.16, { Position = UDim2.fromOffset(PAD + (i - 1) * (SLOT + GAP), selected and PAD - 4 or PAD) })
				slot.key.TextColor3 = selected and C.Text or C.TextDim
			end
			slot.refresh()
		end
		local equipped = Equipment.equipped()
		nameHolder.Visible = equipped ~= nil
		nameLabel.Text = equipped and equipped.name or ""
	end)

	Layout.bind(function(info)
		local s = info.scale * (info.phone and 0.86 or 1)
		scale.Scale = s
		for _, slot in ipairs(slots) do
			slot.key.Visible = info.keyboard
		end
		local width = holder.Size.X.Offset * s
		local x, bottom = info.width / 2, 10
		if info.phone then
			bottom = 6
			-- the left 40% of the screen moves the character, the jump button is in the right corner:
			-- the bar stands between them
			local left = math.max(x - width / 2, info.width * 0.4 + 4)
			if left + width <= info.width - 100 then
				x = left + width / 2
			else
				bottom = 126                    -- a phone held upright: above the thumbstick and the jump button
			end
		end
		holder.Position = UDim2.new(0, math.floor(x), 1, -bottom)
	end)

	local function visibility()
		holder.Visible = SettingsStore.get("showInterface") and SettingsStore.get("showHotbar")
	end
	SettingsStore.bind("showInterface", visibility)
	SettingsStore.bind("showHotbar", visibility)
end

return Hotbar
