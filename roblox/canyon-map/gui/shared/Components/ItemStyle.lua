-- ItemStyle: common look of everything that shows an item (cards of the backpack, big picture, equipment bar).
local Root = script.Parent.Parent
local Config = require(Root.Config)
local Kit = require(Root.Kit)

local I = Config.Item
local ItemStyle = {}

function ItemStyle.accent(tool)
	local value = tool and tool:FindFirstChild("GuiColor")
	return value and value:IsA("Color3Value") and value.Value or I.Accent
end

-- Vertical gradient over a white background; returns it so that the colors can be changed later.
function ItemStyle.gradient(frame, top, bottom)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	return Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) }, frame)
end

-- Colors of a cell: neutral on top, the color of the item below, like light from the item.
function ItemStyle.cellColors(accent)
	if not accent then
		return ColorSequence.new(I.Empty, I.Empty)
	end
	return ColorSequence.new(I.Top:Lerp(accent, 0.10), I.Bottom:Lerp(accent, 0.48))
end

function ItemStyle.text(parent, props, inkWidth)
	props.Font = props.Font or Config.Font.Heavy
	local label = Kit.label(parent, props)
	Kit.make("UIStroke", { Color = I.Outline, Thickness = inkWidth or 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, label)
	return label
end

-- Soft light around a selected cell: two bigger transparent frames behind it. Returns set(on).
function ItemStyle.glow(cell, radius)
	local layers = {}
	for i, grow in ipairs({ 6, 12 }) do
		layers[i] = Kit.make("Frame", {
			Name = "Glow", BackgroundColor3 = I.Selected, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, grow, 1, grow), ZIndex = 0,
		}, cell)
		Kit.corner(layers[i], radius + grow / 2)
	end
	return function(on)
		for i, layer in ipairs(layers) do
			Kit.tween(layer, 0.16, { BackgroundTransparency = on and (i == 1 and 0.6 or 0.82) or 1 })
		end
	end
end

-- Small dark plate with the slot number.
function ItemStyle.badge(parent, position)
	local plate = Kit.make("Frame", {
		Name = "Badge", BackgroundColor3 = I.Plate, BackgroundTransparency = 0.15, Position = position,
		Size = UDim2.fromOffset(18, 18), ZIndex = 4,
	}, parent)
	Kit.corner(plate, 6)
	local label = Kit.label(plate, {
		Name = "Number", Text = "", TextSize = 11, Font = Config.Font.Heavy, Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	return plate, label
end

-- Green round mark: this item is in the hands.
function ItemStyle.check(parent, position)
	local mark = Kit.make("Frame", {
		Name = "InHands", BackgroundColor3 = I.Equip, AnchorPoint = Vector2.new(1, 0), Position = position,
		Size = UDim2.fromOffset(18, 18), ZIndex = 4, Visible = false,
	}, parent)
	Kit.corner(mark, 9)
	Kit.stroke(mark, 0, I.Outline, 1.5)
	for _, line in ipairs({ { 6.2, 10, 5, 45 }, { 10.4, 8.8, 9, -52 } }) do
		local bar = Kit.make("Frame", {
			Name = "Line", BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(line[1], line[2]), Size = UDim2.fromOffset(line[3], 2.4), Rotation = line[4],
		}, mark)
		Kit.corner(bar, 1)
	end
	return mark
end

-- Thick game button: a darker edge below, a light upper half. Returns { holder, button, label, setColor }.
function ItemStyle.button(parent, o)
	local holder = Kit.make("Frame", { Name = o.name, BackgroundTransparency = 1 }, nil)
	for k, v in pairs(o.holder) do
		holder[k] = v
	end
	local button = Kit.make("TextButton", {
		Name = "Button", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, holder)
	Kit.corner(button, 11)
	Kit.stroke(button, 0, I.Outline, 2)
	local face = Kit.make("Frame", { Name = "Face", Size = UDim2.new(1, 0, 1, -5) }, button)
	Kit.corner(face, 11)
	local gradient = ItemStyle.gradient(face, o.color, o.color)
	local label = ItemStyle.text(face, {
		Name = "Label", Text = o.text, TextSize = o.textSize or 16, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center,
	})
	local self = { holder = holder, button = button, label = label }
	local color = o.color
	local refresh = Kit.feedback(button, function(hover)
		local base = hover and color:Lerp(Color3.new(1, 1, 1), 0.12) or color
		button.BackgroundColor3 = base:Lerp(Color3.new(0, 0, 0), 0.42)
		gradient.Color = ColorSequence.new(base:Lerp(Color3.new(1, 1, 1), 0.2), base)
	end)
	function self.setColor(value)
		color = value
		refresh()
	end
	button.Activated:Connect(o.onClick)
	refresh()
	holder.Parent = parent
	return self
end

return ItemStyle
