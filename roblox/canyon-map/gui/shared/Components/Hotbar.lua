-- Hotbar: equipment slots at the bottom center, only the filled ones. Click / tap or keys 1-5 take the item, the same
-- action on the selected slot puts it away.
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local ItemIcon = require(Root.Components.ItemIcon)
local ItemStyle = require(Root.Components.ItemStyle)
local Layout = require(Root.Controllers.Layout)
local Equipment = require(Root.Controllers.Equipment)
local SettingsStore = require(Root.Controllers.SettingsStore)

local C = Config.Colors
local Hotbar = {}

local SLOT, GAP = 85, 4                 -- sizes for a 1920 x 1080 screen, see Layout.hud

function Hotbar.start(gui)
	local holder = Kit.make("Frame", { Name = "Hotbar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1) }, gui)
	local scale = Kit.make("UIScale", {}, holder)
	Kit.list(holder, true, GAP)

	local slots = {}
	for i = 1, Config.HotbarSlots do
		local cell = Kit.make("Frame", { Name = "Slot" .. i, LayoutOrder = i, BackgroundTransparency = 1, Size = UDim2.fromOffset(SLOT, SLOT), Visible = false }, holder)
		local button = Kit.make("TextButton", {
			Name = "Button", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Track, BackgroundTransparency = Config.TrackTransparency,
		}, cell)
		Kit.corner(button, 9)
		local line = Kit.stroke(button, 1, C.Text, 3)
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local iconBox = Kit.make("Frame", {
			Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(76, 76), ZIndex = 2,
		}, button)
		local key = ItemStyle.badge(button, UDim2.fromOffset(6, 5))
		key.Name = "Key"
		key.Text = tostring(i)
		key.TextSize = 21
		key.Size = UDim2.fromOffset(30, 26)
		local name = ItemStyle.text(button, {
			Name = "ItemName", Text = "", TextWrapped = true, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 2, 1, -4), Size = UDim2.new(1, -4, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Bottom, ZIndex = 4,
		}, 2)
		local pop = Kit.make("UIScale", { Name = "Pop" }, cell)
		Kit.feedback(button, function(hover)
			Kit.tween(button, 0.12, { BackgroundTransparency = Config.TrackTransparency - (hover and 0.15 or 0) })
		end)
		button.Activated:Connect(function()
			Equipment.toggleSlot(i)
		end)
		slots[i] = { cell = cell, button = button, line = line, iconBox = iconBox, key = key, name = name, pop = pop, selected = false }
	end

	local count = 0
	local function layout(info)
		scale.Scale = info.hud
		holder.Size = UDim2.fromOffset(math.max(1, count * (SLOT + GAP) - GAP), SLOT)
		for _, slot in ipairs(slots) do
			slot.key.Visible = info.keyboard
			slot.name.TextSize = ItemStyle.fit(slot.name.Text, SLOT - 4, info.phone and 17 or 14)
			slot.name.Size = UDim2.new(1, -4, 0, info.phone and 38 or 34)
		end
		local width = holder.Size.X.Offset * info.hud
		local x, bottom = info.width / 2, math.floor(5 * info.hud)
		if info.phone then
			bottom = 4
			-- the left 40% of the screen moves the character, the jump button is in the right corner:
			-- the bar stands between them
			local full = (Config.HotbarSlots * (SLOT + GAP) - GAP) * info.hud
			if info.width * 0.4 + 4 + full <= info.width - 84 then
				x = math.max(x, info.width * 0.4 + 4 + width / 2)
			else
				bottom = 126                    -- a phone held upright: above the thumbstick and the jump button
			end
		end
		holder.Position = UDim2.new(0, math.floor(x), 1, -bottom)
	end

	Equipment.onChanged(function()
		count = 0
		for i, slot in ipairs(slots) do
			local item = Equipment.inSlot(i)
			local tool, version = item and item.tool, item and item.version
			if slot.tool ~= tool or slot.version ~= version then
				slot.tool, slot.version = tool, version
				slot.iconBox:ClearAllChildren()
				slot.name.Text = item and item.name or ""
				if tool then
					ItemIcon(tool, 76, slot.iconBox)
				end
			end
			slot.cell.Visible = tool ~= nil
			count = count + (tool and 1 or 0)
			local selected = item ~= nil and item.equipped
			if selected ~= slot.selected then
				slot.selected = selected
				Kit.tween(slot.line, 0.12, { Transparency = selected and 0 or 1 })
				if selected then
					slot.pop.Scale = 0.9
					Kit.tween(slot.pop, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
				end
			end
		end
		layout(Layout.get())
	end)
	Layout.bind(layout)

	local function visibility()
		holder.Visible = SettingsStore.get("showInterface") and SettingsStore.get("showHotbar")
	end
	SettingsStore.bind("showInterface", visibility)
	SettingsStore.bind("showHotbar", visibility)
end

return Hotbar
