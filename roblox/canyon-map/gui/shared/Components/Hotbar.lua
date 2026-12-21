-- Hotbar: equipment slots at the bottom center. Click / tap or keys 1-5 take the item, the same action
-- on the selected slot puts it away.
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local ItemIcon = require(Root.Components.ItemIcon)
local ItemStyle = require(Root.Components.ItemStyle)
local Layout = require(Root.Controllers.Layout)
local Equipment = require(Root.Controllers.Equipment)
local SettingsStore = require(Root.Controllers.SettingsStore)

local C = Config.Colors
local I = Config.Item
local Hotbar = {}

local SLOT, GAP, PAD = 58, 7, 7
local LIFT = 6                                      -- the selected slot stands a little higher

function Hotbar.start(gui)
	local n = Config.HotbarSlots
	local holder, panel = Kit.panel(gui, {
		Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(n * SLOT + (n - 1) * GAP + PAD * 2, SLOT + PAD * 2),
	}, 16)
	local scale = Kit.make("UIScale", {}, holder)

	-- name of the item in the hands, above the bar
	local nameHolder = Kit.make("Frame", {
		Name = "Equipped", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -9),
		Size = UDim2.fromOffset(250, 24), Visible = false, ZIndex = 3,
	}, holder)
	local nameLabel = ItemStyle.text(nameHolder, {
		Size = UDim2.fromScale(1, 1), TextSize = 17, Text = "", TextXAlignment = Enum.TextXAlignment.Center,
	}, 2)

	local slots = {}
	for i = 1, n do
		local cell = Kit.make("Frame", {
			Name = "Slot" .. i, BackgroundTransparency = 1, Size = UDim2.fromOffset(SLOT, SLOT),
			Position = UDim2.fromOffset(PAD + (i - 1) * (SLOT + GAP), PAD),
		}, panel)
		local glow = ItemStyle.glow(cell, 12)
		local button = Kit.make("TextButton", {
			Name = "Button", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.35,
		}, cell)
		Kit.corner(button, 12)
		local color = ItemStyle.gradient(button, I.Empty, I.Empty)
		local stroke = Kit.stroke(button, 0, I.Outline, 2)
		local iconBox = Kit.make("Frame", {
			Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), ZIndex = 2,
		}, button)
		local key, number = ItemStyle.badge(button, UDim2.fromOffset(3, 3))
		key.Name = "Key"
		key.Size = UDim2.fromOffset(16, 16)
		number.Text = tostring(i)
		number.TextSize = 10
		local pop = Kit.make("UIScale", { Name = "Pop" }, cell)
		Kit.feedback(button)
		button.Activated:Connect(function()
			Equipment.toggleSlot(i)
		end)
		slots[i] = {
			cell = cell, button = button, color = color, stroke = stroke, glow = glow, iconBox = iconBox, key = key, number = number, pop = pop,
			selected = false,
		}
	end

	Equipment.onChanged(function()
		for i, slot in ipairs(slots) do
			local item = Equipment.inSlot(i)
			local tool, version = item and item.tool, item and item.version
			if slot.tool ~= tool or slot.version ~= version then
				slot.tool, slot.version = tool, version
				slot.iconBox:ClearAllChildren()
				slot.color.Color = ItemStyle.cellColors(tool and ItemStyle.accent(tool))
				slot.button.BackgroundTransparency = tool and 0 or 0.35
				if tool then
					local icon = ItemIcon(tool, 54, slot.iconBox)
					icon.AnchorPoint = Vector2.new(0.5, 0.5)
					icon.Position = UDim2.fromScale(0.5, 0.5)
				end
			end
			local selected = item ~= nil and item.equipped
			if selected ~= slot.selected then
				slot.selected = selected
				slot.glow(selected)
				Kit.tween(slot.stroke, 0.14, { Color = selected and I.Selected or I.Outline, Thickness = selected and 3 or 2 })
				Kit.tween(slot.cell, 0.18, {
					Position = UDim2.fromOffset(PAD + (i - 1) * (SLOT + GAP), selected and PAD - LIFT or PAD),
				}, Enum.EasingStyle.Back)
				if selected then
					slot.pop.Scale = 0.9
					Kit.tween(slot.pop, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
				end
				slot.number.TextColor3 = selected and I.Selected or C.Text
			end
		end
		local equipped = Equipment.equipped()
		nameHolder.Visible = equipped ~= nil
		nameLabel.Text = equipped and equipped.name or ""
		nameLabel.TextColor3 = equipped and ItemStyle.accent(equipped.tool):Lerp(Color3.new(1, 1, 1), 0.55) or C.Text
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
