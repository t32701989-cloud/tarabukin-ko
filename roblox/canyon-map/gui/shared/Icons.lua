-- Icons: vector-like icons built from Frames, so nothing has to be uploaded and they stay sharp at any size.
-- Every icon is drawn on a 24 x 24 grid. Shapes: { x, y, w, h, r = corner radius, rot = degrees, c = color,
-- line = outline thickness (the shape becomes a ring), t = transparency }. x, y is the CENTER of the shape.
local ItemPictures = require(script.Parent.ItemPictures)

local Icons = {}

local WHITE = Color3.fromRGB(245, 247, 252)
local ICE = Color3.fromRGB(206, 244, 255)
local INK = Color3.fromRGB(20, 20, 24)
local STEEL = Color3.fromRGB(214, 224, 240)
local STEEL_D = Color3.fromRGB(158, 172, 200)
local WOOD = Color3.fromRGB(176, 116, 70)
local GOLD = Color3.fromRGB(255, 204, 82)
local GOLD_D = Color3.fromRGB(222, 152, 40)
local GREEN = Color3.fromRGB(104, 218, 138)
local GREEN_D = Color3.fromRGB(46, 146, 86)
local GREEN_DD, GREEN_L = Color3.fromRGB(20, 98, 56), Color3.fromRGB(176, 244, 178)
local BLUE, BLUE_D, BLUE_L = Color3.fromRGB(64, 148, 255), Color3.fromRGB(24, 82, 206), Color3.fromRGB(166, 212, 255)
local YELLOW, PALE = Color3.fromRGB(255, 224, 72), Color3.fromRGB(255, 240, 176)
local RED = Color3.fromRGB(255, 122, 104)
local RED_D = Color3.fromRGB(206, 74, 66)
local AMBER = Color3.fromRGB(255, 176, 84)
local PAW = Color3.fromRGB(222, 166, 100)
local PAW_D = Color3.fromRGB(172, 108, 50)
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
	tap = turned(-24, {                                          -- a hand with one finger up
		{ 13.4, 15.6, 11.4, 9.6, r = 3.6 },
		{ 7.4, 14.4, 4, 7.4, r = 2, rot = -38 },
		{ 10, 8.4, 4, 13.4, r = 2 },
		{ 13.8, 11.6, 3.7, 6.4, r = 1.8 },
		{ 17.2, 12.8, 3.5, 6.2, r = 1.7 },
		{ 11.95, 13.4, 0.7, 3.4, r = 0.3, c = GOLD_D },
		{ 15.6, 14, 0.7, 3.2, r = 0.3, c = GOLD_D },
	}),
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
		{ 12, 4.4, 6, 4.4, r = 2.2, line = 1.4 },
		{ 12, 13.2, 14, 16.4, r = 5, line = 1.5 },
		{ 12, 10.6, 5.6, 4.6, r = 1.8, line = 1.3 },
		{ 12, 17.6, 8.6, 5.6, r = 1.4, line = 1.3 },
		{ 3.2, 15.6, 1.6, 6.6, r = 0.8 },
		{ 20.8, 15.6, 1.6, 6.6, r = 0.8 },
	},
	cart = {
		{ 3.7, 4, 4.6, 2.3, r = 1.1 },
		{ 6.6, 9.6, 2.3, 12, r = 1.1, rot = -13 },
		{ 14.2, 7.4, 15, 4.6, r = 1 },
		{ 13.8, 10.4, 13, 4, r = 1 },
		{ 13.6, 15.4, 12.4, 2.3, r = 1.1 },
		{ 10, 19.8, 3.8, 3.8, r = 1.9 },
		{ 17.4, 19.8, 3.8, 3.8, r = 1.9 },
	},
	book = turned(9, {
		{ 13.4, 12.8, 14, 18.6, r = 1.6, c = STEEL },
		{ 11.4, 11.6, 14, 18.4, r = 1.4 },
		{ 11.6, 8.2, 6.4, 5.6, r = 0.8, c = INK },
		{ 11.6, 8.2, 3.4, 2.6, r = 0.3, c = Color3.fromRGB(40, 200, 255) },
		{ 11.6, 14, 8.6, 1.5, r = 0.7, c = INK },
	}),
	plus = {
		{ 12, 12, 16, 6, r = 1.6 },
		{ 12, 12, 6, 16, r = 1.6 },
	},
	lock = {
		{ 12, 8, 9, 10, r = 4.5, line = 2.4 },
		{ 12, 15.4, 15, 11.6, r = 2 },
		{ 12, 15.4, 2.6, 4.6, r = 1.3, c = INK },
	},
	gear = {
		{ 12, 12, 4.6, 21, r = 1.5 },
		{ 12, 12, 4.6, 21, r = 1.5, rot = 45 },
		{ 12, 12, 4.6, 21, r = 1.5, rot = 90 },
		{ 12, 12, 4.6, 21, r = 1.5, rot = 135 },
		{ 12, 12, 15.4, 15.4, r = 7.7 },
		{ 12, 12, 6.6, 6.6, r = 3.3, c = INK },
	},
	dumbbell = turned(-32, {                                     -- a steel bar with blue plates
		{ 12, 12.2, 23, 3.4, r = 1.4, c = STEEL_D }, { 12, 11.7, 23, 2.2, r = 1.1, c = STEEL },
		{ 2.9, 12, 3, 9.4, r = 1.3, c = BLUE_D }, { 21.1, 12, 3, 9.4, r = 1.3, c = BLUE_D },
		{ 6.3, 12, 4.6, 15.4, r = 1.8, c = BLUE_D }, { 17.7, 12, 4.6, 15.4, r = 1.8, c = BLUE_D },
		{ 6.1, 11.6, 3.7, 13.8, r = 1.5, c = BLUE }, { 17.5, 11.6, 3.7, 13.8, r = 1.5, c = BLUE },
		{ 5.3, 11, 1, 10, r = 0.5, c = BLUE_L }, { 16.7, 11, 1, 10, r = 0.5, c = BLUE_L }, { 2.5, 11.4, 0.8, 6, r = 0.4, c = BLUE },
		{ 12, 11.3, 5.4, 0.8, r = 0.4, c = WHITE },
	}),
	bolt = {                                                     -- fast running
		{ 11, 7.3, 6.4, 13.4, r = 0.8, rot = 34, c = GOLD_D }, { 13, 16.7, 6.4, 13.4, r = 0.8, rot = 34, c = GOLD_D }, { 12, 12, 13.6, 4.4, r = 0.8, rot = -4, c = GOLD_D },
		{ 11, 6.9, 5, 12.4, r = 0.5, rot = 34, c = YELLOW }, { 13, 16.3, 5, 12.4, r = 0.5, rot = 34, c = YELLOW }, { 12, 11.7, 12.2, 3.2, r = 0.6, rot = -4, c = YELLOW },
		{ 10.6, 6, 1.3, 8, r = 0.6, rot = 34, c = WHITE },
	},
	coins = {                                                    -- three coins for bigger rewards
		{ 12, 7.2, 10.6, 10.6, r = 5.3, c = GOLD_D }, { 12, 6.6, 9, 9, r = 4.5, c = GOLD }, { 12, 6.6, 3.24, 3.24, r = 0.5, rot = 45, c = GOLD_D },
		{ 6.4, 16.2, 11.2, 11.2, r = 5.6, c = GOLD_D }, { 6.4, 15.6, 9.6, 9.6, r = 4.8, c = GOLD }, { 6.4, 15.6, 3.46, 3.46, r = 0.5, rot = 45, c = GOLD_D },
		{ 17.4, 16.5, 12, 12, r = 6, c = GOLD_D }, { 17.4, 15.9, 10.4, 10.4, r = 5.2, c = GOLD }, { 17.4, 15.9, 3.74, 3.74, r = 0.5, rot = 45, c = GOLD_D },
	},
	coin = {
		{ 12, 12.8, 20, 20, r = 10, c = GOLD_D },
		{ 12, 11.4, 20, 20, r = 10, c = GOLD },
		{ 12, 11.4, 13.4, 13.4, r = 6.7, line = 1.6, c = GOLD_D },
		{ 12, 11.4, 5, 5, r = 1, rot = 45, c = GOLD_D },
	},
	cash = turned(-9, {                                          -- a pile of notes with a gold band
		{ 12, 18.4, 21.4, 7.6, r = 1.8, c = GREEN_DD }, { 12, 17.6, 20.4, 6, r = 1.4, c = GREEN_D },
		{ 12, 14.8, 21.4, 7.6, r = 1.8, c = GREEN_DD }, { 12, 14, 20.4, 6, r = 1.4, c = GREEN_D },
		{ 12, 9.8, 21.4, 11, r = 1.8, c = GREEN_DD }, { 12, 9.4, 20.2, 9.8, r = 1.4, c = GREEN },
		{ 12, 9.4, 17.6, 7.4, r = 1, line = 0.8, c = GREEN_L }, { 5.6, 9.4, 2.6, 2.6, r = 1.3, c = GREEN_L }, { 18.4, 9.4, 2.6, 2.6, r = 1.3, c = GREEN_L },
		{ 12, 12.9, 6, 16.6, r = 0.6, c = GOLD_D }, { 11.7, 12.7, 4.9, 16, r = 0.4, c = GOLD }, { 10.6, 12.5, 1, 15, r = 0.5, c = PALE },
		{ 12, 9.4, 4.6, 4.6, r = 2.3, c = GOLD_D }, { 12, 9.4, 3.1, 3.1, r = 1.5, c = PALE },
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
		{ 12, 14.6, 8.6, 8, r = 4, c = PAW_D }, { 8.8, 18, 7, 6, r = 3, c = PAW_D }, { 15.2, 18, 7, 6, r = 3, c = PAW_D }, { 12, 17.4, 8, 6, r = 2, c = PAW_D },
		{ 4.4, 12, 4.2, 5.8, r = 2.1, rot = -22, c = PAW_D }, { 8.8, 6.2, 4.6, 6.6, r = 2.3, rot = -6, c = PAW_D },
		{ 15.2, 6.2, 4.6, 6.6, r = 2.3, rot = 6, c = PAW_D }, { 19.6, 12, 4.2, 5.8, r = 2.1, rot = 22, c = PAW_D },
		{ 12.2, 14.4, 7, 6.6, r = 3.3, c = PAW }, { 9.4, 17.4, 5.6, 4.6, r = 2.3, c = PAW }, { 15.2, 17.4, 5.4, 4.6, r = 2.3, c = PAW }, { 12.2, 17, 6, 4.6, r = 1.5, c = PAW },
		{ 4.7, 11.6, 2.8, 4.2, r = 1.4, rot = -22, c = PAW }, { 9.2, 5.8, 3.2, 4.8, r = 1.6, rot = -6, c = PAW },
		{ 15.6, 5.8, 3.2, 4.8, r = 1.6, rot = 6, c = PAW }, { 19.8, 11.6, 2.8, 4.2, r = 1.4, rot = 22, c = PAW },
	},
	gift = {
		{ 8.4, 4.4, 6.4, 4.2, r = 2.1, rot = 24, c = GOLD }, { 15.6, 4.4, 6.4, 4.2, r = 2.1, rot = -24, c = GOLD },
		{ 12, 15.6, 17, 12.6, r = 1.4, c = RED }, { 17.2, 15.6, 6.4, 12.6, r = 1.4, c = RED_D },
		{ 12, 9, 20.4, 5.2, r = 1.2, c = RED }, { 12, 11, 20.4, 1.4, r = 0.4, c = RED_D },
		{ 12, 14, 4, 15.6, r = 0.3, c = GOLD }, { 12, 5.2, 3.6, 3.6, r = 1.2, c = GOLD_D },
	},
	robux = {                                                    -- a six-sided coin with a square hole
		{ 12, 12, 19.05, 11.00, r = 0.5, rot = 0, c = WHITE }, { 12, 12, 19.05, 11.00, r = 0.5, rot = 60, c = WHITE }, { 12, 12, 19.05, 11.00, r = 0.5, rot = 120, c = WHITE },
		{ 12, 12, 14.55, 8.40, r = 0.5, rot = 0, c = INK }, { 12, 12, 14.55, 8.40, r = 0.5, rot = 60, c = INK }, { 12, 12, 14.55, 8.40, r = 0.5, rot = 120, c = INK },
		{ 12, 12, 11.43, 6.60, r = 0.5, rot = 0, c = WHITE }, { 12, 12, 11.43, 6.60, r = 0.5, rot = 60, c = WHITE }, { 12, 12, 11.43, 6.60, r = 0.5, rot = 120, c = WHITE },
		{ 12, 12, 4.4, 4.4, r = 0.5, rot = 15, c = INK },
	},
	star = {                                                     -- rebirth: a gold star with eight points
		{ 12, 12.6, 15.4, 15.4, r = 2, c = GOLD_D }, { 12, 12.6, 15.4, 15.4, r = 2, rot = 45, c = GOLD_D },
		{ 12, 11.8, 13.6, 13.6, r = 1.6, c = GOLD }, { 12, 11.8, 13.6, 13.6, r = 1.6, rot = 45, c = GOLD },
		{ 12, 13.6, 2.9, 8, r = 0.6, c = WHITE }, { 10.2, 9.7, 2.9, 6.2, r = 0.6, rot = 45, c = WHITE }, { 13.8, 9.7, 2.9, 6.2, r = 0.6, rot = -45, c = WHITE },
	},
	snow = {                                                     -- the season: a snowflake
		{ 12, 12, 3, 21, r = 1.4, c = ICE }, { 12, 12, 3, 21, r = 1.4, rot = 60, c = ICE }, { 12, 12, 3, 21, r = 1.4, rot = 120, c = ICE },
		{ 10.1, 4.9, 2.3, 5.4, r = 1.1, rot = -45, c = ICE }, { 13.9, 4.9, 2.3, 5.4, r = 1.1, rot = 45, c = ICE }, { 10.1, 19.1, 2.3, 5.4, r = 1.1, rot = 45, c = ICE }, { 13.9, 19.1, 2.3, 5.4, r = 1.1, rot = -45, c = ICE },
		{ 17.2, 6.8, 2.3, 5.4, r = 1.1, rot = 15, c = ICE }, { 19.1, 10.1, 2.3, 5.4, r = 1.1, rot = 105, c = ICE }, { 4.9, 13.9, 2.3, 5.4, r = 1.1, rot = 105, c = ICE }, { 6.8, 17.2, 2.3, 5.4, r = 1.1, rot = 15, c = ICE },
		{ 19.1, 13.9, 2.3, 5.4, r = 1.1, rot = 75, c = ICE }, { 17.2, 17.2, 2.3, 5.4, r = 1.1, rot = -15, c = ICE }, { 6.8, 6.8, 2.3, 5.4, r = 1.1, rot = -15, c = ICE }, { 4.9, 10.1, 2.3, 5.4, r = 1.1, rot = 75, c = ICE },
		{ 12, 12, 5, 5, r = 0.8, rot = 30 },
	},
	fence = {                                                    -- a white fence
		{ 12, 9.6, 22, 3, r = 0.8, c = STEEL_D }, { 12, 17, 22, 3, r = 0.8, c = STEEL_D },
		{ 4.6, 13, 4.6, 16.6, r = 0.8 }, { 4.6, 5.2, 3.3, 3.3, r = 0.5, rot = 45 }, { 12, 13, 4.6, 16.6, r = 0.8 }, { 12, 5.2, 3.3, 3.3, r = 0.5, rot = 45 },
		{ 19.4, 13, 4.6, 16.6, r = 0.8 }, { 19.4, 5.2, 3.3, 3.3, r = 0.5, rot = 45 },
	},
	swap = {                                                     -- exchange: two arrows
		{ 10, 7.4, 15, 3.6, r = 1, c = GREEN }, { 17.8, 5.2, 8, 3.4, r = 1, rot = 45, c = GREEN }, { 17.8, 9.6, 8, 3.4, r = 1, rot = -45, c = GREEN },
		{ 14, 16.8, 15, 3.6, r = 1, c = BLUE }, { 6.2, 14.6, 8, 3.4, r = 1, rot = -45, c = BLUE }, { 6.2, 19, 8, 3.4, r = 1, rot = 45, c = BLUE },
	},
	clover = {                                                   -- luck
		{ 13.4, 18.4, 2, 9.4, r = 1, rot = -16, c = GREEN_D },
		{ 7.6, 6.4, 8.2, 8.2, r = 3.6, c = GREEN }, { 16.4, 6.4, 8.2, 8.2, r = 3.6, c = GREEN }, { 7.6, 14.2, 8.2, 8.2, r = 3.6, c = GREEN }, { 16.4, 14.2, 8.2, 8.2, r = 3.6, c = GREEN },
		{ 12, 10.3, 7, 7, r = 1, rot = 45, c = GREEN }, { 12, 10.3, 3.4, 3.4, r = 1.7, c = GREEN_D },
	},
	wheel = {                                                    -- the wheel of fortune: a gold rim, eight colored fields, a pointer
		{ 12, 12.8, 21.6, 21.6, r = 10.8, c = GOLD_D }, { 12, 12.4, 20.4, 20.4, r = 10.2, c = GOLD }, { 12, 12.6, 16.8, 16.8, r = 8.4, c = WHITE },
		{ 12.00, 7.30, 5, 6.4, r = 1.2, rot = 0, c = RED }, { 15.75, 8.85, 5, 6.4, r = 1.2, rot = 45, c = GOLD }, { 17.30, 12.60, 5, 6.4, r = 1.2, rot = 90, c = BLUE }, { 15.75, 16.35, 5, 6.4, r = 1.2, rot = 135, c = GREEN },
		{ 12.00, 17.90, 5, 6.4, r = 1.2, rot = 180, c = RED }, { 8.25, 16.35, 5, 6.4, r = 1.2, rot = 225, c = GOLD }, { 6.70, 12.60, 5, 6.4, r = 1.2, rot = 270, c = BLUE }, { 8.25, 8.85, 5, 6.4, r = 1.2, rot = 315, c = GREEN },
		{ 12, 12.6, 6.4, 6.4, r = 3.2, c = GOLD_D }, { 12, 12.6, 4.4, 4.4, r = 2.2, c = PALE },
		{ 12, 2.9, 5.4, 5.4, r = 0.9, rot = 45, c = RED_D }, { 12, 2.3, 4.6, 4.6, r = 0.8, rot = 45, c = RED },
	},
	target = {
		{ 12, 12, 21, 21, r = 10.5 },
		{ 12, 12, 16, 16, r = 8, c = RED_D },
		{ 12, 12, 11, 11, r = 5.5 },
		{ 12, 12, 6, 6, r = 3, c = RED_D },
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

for name, shapes in pairs(ItemPictures) do
	SHAPES[name] = shapes
end

-- one shape; grow makes it bigger on every side (in grid units), for the outline
local function draw(s, name, k, color, grow, zIndex, holder)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(s[1] / 24, s[2] / 24)
	f.Rotation = s.rot or 0
	f.BorderSizePixel = 0
	f.ZIndex = zIndex
	local w, h = s[3] + grow * 2, s[4] + grow * 2
	if s.line then
		f.BackgroundTransparency = 1
		local line = s.line + grow * 2           -- the outline is drawn outside the frame
		w, h = w - line * 2, h - line * 2
		local stroke = Instance.new("UIStroke")
		stroke.Color = color
		stroke.Thickness = line * k
		stroke.Parent = f
	else
		f.BackgroundColor3 = color
		f.BackgroundTransparency = grow > 0 and 0 or s.t or 0
	end
	f.Size = UDim2.fromScale(w / 24, h / 24)
	local r = (s.r or 0) + grow
	if r > 0 then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(math.min(r / math.min(s[3] + grow * 2, s[4] + grow * 2), 0.5), 0)
		corner.Parent = f
	end
	f.Parent = holder
end

-- icon with a transparent holder of `size` pixels; `color` replaces the default white parts;
-- `ink` is the width of a thick dark outline in pixels (nil: no outline)
function Icons.new(name, size, parent, color, ink)
	local shapes = SHAPES[name] or SHAPES.box
	local k = size / 24
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	if ink then
		for i, s in ipairs(shapes) do
			draw(s, "I" .. i, k, INK, ink / k, 0, holder)
		end
	end
	for i, s in ipairs(shapes) do
		draw(s, "S" .. i, k, s.c or color or WHITE, 0, i, holder)
	end
	holder.Parent = parent
	return holder
end

function Icons.has(name)
	return SHAPES[name] ~= nil
end

return Icons
