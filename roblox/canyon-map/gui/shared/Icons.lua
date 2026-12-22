-- Icons: vector-like icons built from Frames, so nothing has to be uploaded and they stay sharp at any size.
-- Every icon is drawn on a 24 x 24 grid. Shapes: { x, y, w, h, r = corner radius, rot = degrees, c = color,
-- line = outline thickness (the shape becomes a ring), t = transparency }. x, y is the CENTER of the shape.
local Icons = {}

local WHITE = Color3.fromRGB(245, 247, 252)
local INK = Color3.fromRGB(24, 27, 36)
local STEEL = Color3.fromRGB(214, 224, 240)
local STEEL_D = Color3.fromRGB(158, 172, 200)
local WOOD = Color3.fromRGB(176, 116, 70)
local GOLD = Color3.fromRGB(255, 204, 82)
local GOLD_D = Color3.fromRGB(222, 152, 40)
local GREEN = Color3.fromRGB(104, 218, 138)
local GREEN_D = Color3.fromRGB(46, 146, 86)
local RED = Color3.fromRGB(255, 122, 104)
local RED_D = Color3.fromRGB(206, 74, 66)
local AMBER = Color3.fromRGB(255, 176, 84)
local AMBER_D = Color3.fromRGB(214, 122, 44)

-- Turns a list of shapes around the middle of the icon.
local function turned(angle, shapes)
	local a = math.rad(angle)
	local cos, sin = math.cos(a), math.sin(a)
	for _, s in ipairs(shapes) do
		local dx, dy = s[1] - 12, s[2] - 12
		s[1] = 12 + dx * cos - dy * sin
		s[2] = 12 + dx * sin + dy * cos
		s.rot = (s.rot or 0) + angle
	end
	return shapes
end

local SHAPES = {
	menu = {
		{ 12, 6.5, 17, 2.8, r = 1.4 },
		{ 12, 12, 17, 2.8, r = 1.4 },
		{ 9, 17.5, 11, 2.8, r = 1.4 },
	},
	chat = {
		{ 7.6, 17, 5, 5, r = 0.8, rot = 45 },
		{ 12, 11, 19, 13.5, r = 4.2 },
		{ 7.7, 11, 2.4, 2.4, r = 1.2, c = INK },
		{ 12, 11, 2.4, 2.4, r = 1.2, c = INK },
		{ 16.3, 11, 2.4, 2.4, r = 1.2, c = INK },
	},
	friends = {
		{ 16.6, 8.6, 5.6, 5.6, r = 2.8, t = 0.45 },
		{ 16.9, 16.6, 9.2, 6.4, r = 3.2, t = 0.45 },
		{ 9, 7.8, 7, 7, r = 3.5 },
		{ 9, 17, 13.4, 7.4, r = 3.7 },
	},
	backpack = {
		{ 12, 4.6, 7, 5, r = 2.5, line = 1.8, c = AMBER_D },
		{ 3.6, 15.4, 3.6, 7, r = 1.8, c = AMBER_D },
		{ 20.4, 15.4, 3.6, 7, r = 1.8, c = AMBER_D },
		{ 12, 13.4, 15.4, 17, r = 5, c = AMBER },
		{ 12, 9.4, 15.4, 2, r = 0, c = AMBER_D },
		{ 12, 16.8, 10, 6.4, r = 2, c = AMBER_D },
		{ 12, 15.4, 10, 1.4, r = 0, c = AMBER },
		{ 12, 9.8, 3, 4, r = 1.2, c = WHITE },
	},
	gear = {
		{ 12, 12, 4.6, 21, r = 1.5 },
		{ 12, 12, 4.6, 21, r = 1.5, rot = 45 },
		{ 12, 12, 4.6, 21, r = 1.5, rot = 90 },
		{ 12, 12, 4.6, 21, r = 1.5, rot = 135 },
		{ 12, 12, 15.4, 15.4, r = 7.7 },
		{ 12, 12, 6.6, 6.6, r = 3.3, c = INK },
	},
	dumbbell = turned(-32, {
		{ 12, 12, 14, 2.8, r = 0.8, c = STEEL },
		{ 2.4, 12, 2.6, 6, r = 1.2, c = RED_D },
		{ 21.6, 12, 2.6, 6, r = 1.2, c = RED_D },
		{ 5.6, 12, 4.2, 13, r = 1.7, c = RED },
		{ 18.4, 12, 4.2, 13, r = 1.7, c = RED },
	}),
	coin = {
		{ 12, 12.8, 20, 20, r = 10, c = GOLD_D },
		{ 12, 11.4, 20, 20, r = 10, c = GOLD },
		{ 12, 11.4, 13.4, 13.4, r = 6.7, line = 1.6, c = GOLD_D },
		{ 12, 11.4, 5, 5, r = 1, rot = 45, c = GOLD_D },
	},
	cash = turned(-10, {
		{ 13.4, 9.4, 20, 11.6, r = 2.4, c = GREEN_D },
		{ 11, 13, 20.4, 12.4, r = 2.4, c = GREEN },
		{ 11, 13, 6.4, 6.4, r = 3.2, c = GREEN_D },
		{ 4.4, 13, 2, 2, r = 1, c = GREEN_D },
		{ 17.6, 13, 2, 2, r = 1, c = GREEN_D },
	}),
	close = {
		{ 12, 12, 18, 3, r = 1.5, rot = 45 },
		{ 12, 12, 18, 3, r = 1.5, rot = -45 },
	},
	right = {
		{ 12, 8.4, 9.4, 2.8, r = 1.4, rot = 50 },
		{ 12, 15.6, 9.4, 2.8, r = 1.4, rot = -50 },
	},
	left = {
		{ 12, 8.4, 9.4, 2.8, r = 1.4, rot = -50 },
		{ 12, 15.6, 9.4, 2.8, r = 1.4, rot = 50 },
	},
	music = {
		{ 9, 11, 2.2, 13, r = 0.6 },
		{ 19, 9.4, 2.2, 13, r = 0.6 },
		{ 14, 5, 12.2, 4, r = 0.8, rot = -9 },
		{ 6.6, 17.6, 6.8, 5.4, r = 2.7, rot = -16 },
		{ 16.6, 16, 6.8, 5.4, r = 2.7, rot = -16 },
	},
	sound = {
		{ 4, 12, 2.6, 6, r = 1.3 },
		{ 8, 12, 2.6, 12, r = 1.3 },
		{ 12, 12, 2.6, 19, r = 1.3 },
		{ 16, 12, 2.6, 10, r = 1.3 },
		{ 20, 12, 2.6, 5, r = 1.3 },
	},
	screen = {
		{ 12, 10, 20, 14, r = 2.6 },
		{ 12, 10, 15.6, 9.6, r = 1, c = INK },
		{ 12, 18.4, 3.4, 3.4 },
		{ 12, 20.6, 10, 2.2, r = 1.1 },
	},
	layout = {
		{ 12, 12, 19.4, 16, r = 3, line = 2 },
		{ 7.6, 8.6, 5, 3.4, r = 1 },
		{ 6.9, 13, 3.6, 2.4, r = 1 },
		{ 12, 17, 8.4, 2.6, r = 1 },
	},
	paw = {
		{ 12, 16, 11, 8.6, r = 4.3, c = AMBER }, { 12, 13.6, 7.4, 6, r = 3, c = AMBER },
		{ 5, 11, 4, 5.4, r = 2, rot = -24, c = AMBER }, { 9.4, 6.4, 4, 5.8, r = 2, rot = -7, c = AMBER },
		{ 14.6, 6.4, 4, 5.8, r = 2, rot = 7, c = AMBER }, { 19, 11, 4, 5.4, r = 2, rot = 24, c = AMBER },
	},
	pin = {
		{ 7, 12.6, 2.4, 19, r = 1.2 },
		{ 13.4, 8, 12.4, 9.4, r = 1.6 },
	},
	-- item icons for tools without a picture (attribute GuiIcon on the Tool)
	box = {
		{ 12, 13, 18, 16, r = 2.6, c = WOOD },
		{ 12, 8, 19.6, 5.4, r = 1.6, c = AMBER },
		{ 12, 13, 4, 16, r = 0, c = AMBER_D },
		{ 12, 12, 5.6, 5, r = 1.2, c = WHITE },
	},
	sword = turned(45, {
		{ 12, 0.9, 3.4, 3.4, r = 0.3, rot = 45, c = STEEL },
		{ 12, 7.6, 4.8, 13.6, r = 0.4, c = STEEL },
		{ 13.2, 7.8, 2.4, 13.2, r = 0.2, c = STEEL_D },
		{ 12, 19, 3, 6, r = 1, c = WOOD },
		{ 12, 15.2, 12, 3, r = 1.4, c = GOLD },
		{ 12, 22.6, 4, 3.4, r = 1.6, c = GOLD_D },
	}),
	knife = turned(45, {
		{ 12, 2.4, 3.6, 3.6, r = 0.4, rot = 45, c = STEEL },
		{ 12, 7.8, 5.2, 10.6, r = 0.6, c = STEEL },
		{ 13.4, 7.8, 2.4, 10.4, r = 0.4, c = STEEL_D },
		{ 12, 13.8, 7.6, 2.4, r = 1, c = STEEL_D },
		{ 12, 18.6, 4, 8, r = 1.6, c = WOOD },
	}),
	hammer = turned(35, {
		{ 12, 14.4, 3.2, 17, r = 1.2, c = WOOD },
		{ 12, 5.4, 16, 8, r = 1.8, c = STEEL },
		{ 12, 8, 16, 2.8, r = 1.2, c = STEEL_D },
		{ 12, 5.4, 3.6, 8, r = 0.4, c = GOLD_D },
	}),
}

-- icon with a transparent holder of `size` pixels; `color` replaces the default white parts
function Icons.new(name, size, parent, color)
	local shapes = SHAPES[name] or SHAPES.box
	local k = size / 24
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	for i, s in ipairs(shapes) do
		local f = Instance.new("Frame")
		f.Name = "S" .. i
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(s[1] / 24, s[2] / 24)
		f.Size = UDim2.fromScale(s[3] / 24, s[4] / 24)
		f.Rotation = s.rot or 0
		f.BorderSizePixel = 0
		f.ZIndex = i
		local c = s.c or color or WHITE
		if s.line then
			f.BackgroundTransparency = 1
			local inset = 2 * s.line / 24        -- the outline is drawn outside the frame
			f.Size = UDim2.fromScale(s[3] / 24 - inset, s[4] / 24 - inset)
			local stroke = Instance.new("UIStroke")
			stroke.Color = c
			stroke.Thickness = s.line * k
			stroke.Parent = f
		else
			f.BackgroundColor3 = c
			f.BackgroundTransparency = s.t or 0
		end
		if s.r and s.r > 0 then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(math.min(s.r / math.min(s[3], s[4]), 0.5), 0)
			corner.Parent = f
		end
		f.Parent = holder
	end
	holder.Parent = parent
	return holder
end

function Icons.has(name)
	return SHAPES[name] ~= nil
end

return Icons
