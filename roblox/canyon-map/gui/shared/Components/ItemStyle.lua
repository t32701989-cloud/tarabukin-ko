-- ItemStyle: common look of everything that shows an item: cards, marks, letters with an outline.
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)
local ItemIcon = require(Root.Components.ItemIcon)

local I = Config.Item
local ItemStyle = {}

function ItemStyle.accent(tool)
	local value = tool and tool:FindFirstChild("GuiColor")
	return value and value:IsA("Color3Value") and value.Value or I.Accent
end

-- Paint of a card: the color of the item, light above and dark below.
function ItemStyle.cardPaint(accent)
	return { accent:Lerp(Color3.new(1, 1, 1), 0.3), accent:Lerp(Color3.new(0, 0, 0), 0.32) }
end

function ItemStyle.text(parent, props, inkWidth)
	props.Font = props.Font or Config.Font.Heavy
	local label = Kit.label(parent, props)
	Kit.ink(label, inkWidth or 2)
	return label
end

-- The biggest letters (not over size) with which every word fits into this width; a text of one line counts as one word.
function ItemStyle.fit(text, width, size, oneLine)
	local longest = oneLine and utf8.len(text) or 1
	for word in string.gmatch(oneLine and "" or text, "%S+") do
		longest = math.max(longest, utf8.len(word) or #word)
	end
	return math.clamp(math.floor(width / longest / (oneLine and 0.74 or 0.76) * 2) / 2, 8, size)
end

-- Rows of cards start at the left and stand in the middle of a list this wide; returns how many cards are in a row.
function ItemStyle.columns(padding, width, cell, gap)
	local columns = math.max(1, math.floor((width - 16 + gap) / (cell + gap)))
	padding.PaddingLeft = UDim.new(0, math.max(5, math.floor((width - columns * (cell + gap) + gap) / 2)))
	return columns
end

-- Number of the slot in the corner of a card.
function ItemStyle.badge(parent, position)
	return ItemStyle.text(parent, {
		Name = "Badge", Text = "", TextSize = 15, Position = position, Size = UDim2.fromOffset(30, 20), ZIndex = 4,
	})
end

-- Green mark: this item is in the hands, bought or caught.
function ItemStyle.check(parent, position)
	local mark = Kit.make("Frame", {
		Name = "InHands", BackgroundColor3 = Color3.fromRGB(74, 224, 30), AnchorPoint = Vector2.new(1, 0), Position = position,
		Size = UDim2.fromOffset(20, 20), ZIndex = 4, Visible = false,
	}, parent)
	Kit.corner(mark, 10)
	Kit.stroke(mark, 0, I.Outline, 2.5)
	for _, line in ipairs({ { 6.9, 11.1, 5.6, 45 }, { 11.6, 9.8, 10, -52 } }) do
		local bar = Kit.make("Frame", {
			Name = "Line", BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(line[1], line[2]), Size = UDim2.fromOffset(line[3], 2.8), Rotation = line[4],
		}, mark)
		Kit.corner(bar, 1)
	end
	return mark
end

-- A beveled card with the picture of an item. o: tool, size (of the picture), name, info, props, paint, class.
-- Returns { frame, face, icon, name, info, check, setPaint, line } ; line is the outline (color shows a chosen card)
function ItemStyle.card(parent, o)
	local paint = o.paint or ItemStyle.cardPaint(ItemStyle.accent(o.tool))
	local frame, face, setPaint = Kit.plate(o.class or "Frame", parent, o.props, { paint = paint, radius = 8 })
	local line = Kit.stroke(frame, 1, I.Selected, 3)
	local box = Kit.make("Frame", {
		Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.fromOffset(o.size, o.size),
		ZIndex = 2,
	}, face)
	local card = { frame = frame, face = face, line = line, setPaint = setPaint, icon = ItemIcon(o.tool, o.size, box) }
	card.name = ItemStyle.text(face, {
		Name = "ItemName", Text = o.name, TextSize = o.nameSize or 13, TextWrapped = true, Position = UDim2.fromOffset(3, o.size + 5), Size = UDim2.new(1, -6, 0, o.nameHeight or 30),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
	})
	if o.info then
		card.info = ItemStyle.text(face, {
			Name = "Info", Text = o.info, TextSize = 12, TextColor3 = Color3.fromRGB(255, 240, 150), Position = UDim2.fromOffset(2, o.size + 5 + (o.nameHeight or 30)),
			Size = UDim2.new(1, -4, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
		})
	end
	card.check = ItemStyle.check(face, UDim2.new(1, -5, 0, 5))
	function card.select(on)
		line.Transparency = on and 0 or 1
	end
	return card
end

return ItemStyle
