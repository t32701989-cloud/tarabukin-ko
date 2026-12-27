--!strict
-- The host chooses: how many people, only friends or anybody, the mode. ReplicatedStorage.Bunker.SetupWindow
local folder = script.Parent
local Config = require(folder:WaitForChild("Config")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any

local Setup = {}

local gui: ScreenGui
local window: Frame, scale: UIScale
local timer: TextLabel
local choice = { max = 4, friends = false, mode = "story" }    -- kept for the next time
local send: (...any) -> ()
local shown = false
local ends = 0

local people: { TextButton } = {}
local answers: { [boolean]: TextButton } = {}
local cards: { [string]: TextButton } = {}
local hint: TextLabel

local function paint()
	for i, b in ipairs(people) do
		local on = i == choice.max
		b.BackgroundColor3 = on and Kit.Yellow or Kit.Slot
		b.TextColor3 = on and Kit.Ink or Kit.White
	end
	for value, b in pairs(answers) do
		local on = value == choice.friends
		b.BackgroundColor3 = on and Kit.Yellow or Kit.Slot
		b.TextColor3 = on and Kit.Ink or Kit.White
	end
	for id, b in pairs(cards) do
		local on = id == choice.mode
		local line = b:FindFirstChildOfClass("UIStroke") :: UIStroke
		line.Color = on and Kit.Yellow or Kit.Line
		line.Thickness = on and 4 or 2
	end
	hint.Text = choice.max == 1 and "Поедешь один" or choice.friends and "Зайти смогут только твои друзья" or "Зайти сможет любой игрок"
end

local function card(mode: any, x: number, y: number, w: number, h: number)
	local b = Kit.button("Mode_" .. mode.id, "", 10, x, y, w, h, mode.open and Color3.fromRGB(70, 40, 34) or Color3.fromRGB(38, 41, 42), Kit.White, window, function()
		if mode.open then
			choice.mode = mode.id
			paint()
		else
			Setup.note(Config.Text.endless)
		end
	end)
	Kit.stroke(b, Kit.Line, 2)
	cards[mode.id] = b
	Kit.text("Name", mode.name, 34, 18, h / 2 - 40, w - 36, 42, mode.open and Kit.White or Kit.Grey, b, true, Enum.TextXAlignment.Left)
	if mode.open then
		Kit.text("Line", mode.line, 20, 18, h / 2 + 6, w - 36, 26, Color3.fromRGB(240, 190, 170), b, false, Enum.TextXAlignment.Left)
	else
		local band = Kit.tape(b, 0, h - 36, w, 36)
		local plate = Kit.frame("Plate", w / 2 - 88, 4, 176, 28, Kit.Ink, band)
		Kit.text("Line", mode.line, 19, 0, 0, 176, 28, Kit.Yellow, plate, true)
	end
end

local WIDE, NARROW = Vector2.new(760, 490), Vector2.new(420, 660)
local built: Vector2? = nil

local function build(size: Vector2)
	built = size
	window:ClearAllChildren()
	table.clear(people)
	table.clear(answers)
	table.clear(cards)
	local wide = size == WIDE
	local w, h, left = size.X, size.Y, Enum.TextXAlignment.Left
	window.Size = UDim2.fromOffset(w, h)
	scale = Kit.make("UIScale", {}, window)
	Kit.round(window, 10)
	Kit.stroke(window, Kit.Line, 3)
	Kit.tape(window, 0, 56, w, 8)
	Kit.text("Title", "СОБЕРИ ОТРЯД", 34, 22, 5, w - 150, 46, Kit.White, window, true, left)
	timer = Kit.text("Timer", "", 24, w - 122, 9, 100, 38, Kit.Yellow, window, true, Enum.TextXAlignment.Right)

	Kit.text("AskPeople", "СКОЛЬКО ВАС БУДЕТ?", 22, 22, 70, w - 44, 28, Kit.Grey, window, false, left)
	local gap = 10
	local cell = (w - 44 - gap * (Config.MaxPlayers - 1)) / Config.MaxPlayers
	for i = 1, Config.MaxPlayers do
		people[i] = Kit.button("People" .. i, tostring(i), 38, 22 + (i - 1) * (cell + gap), 100, cell, 66, Kit.Slot, Kit.White, window, function()
			choice.max = i
			paint()
		end)
	end

	Kit.text("AskFriends", "ТОЛЬКО ДРУЗЬЯ?", 22, 22, 174, w - 44, 28, Kit.Grey, window, false, left)
	local half = wide and 150 or (w - 54) / 2
	answers[true] = Kit.button("FriendsYes", "ДА", 28, 22, 203, half, 58, Kit.Slot, Kit.White, window, function()
		choice.friends = true
		paint()
	end)
	answers[false] = Kit.button("FriendsNo", "НЕТ", 28, 32 + half, 203, half, 58, Kit.Slot, Kit.White, window, function()
		choice.friends = false
		paint()
	end)
	hint = Kit.text("Hint", "", 21, wide and 352 or 22, wide and 203 or 264, wide and w - 374 or w - 44, wide and 58 or 30, Kit.White, window, false, left)

	local y = wide and 268 or 300
	Kit.text("AskMode", "РЕЖИМ", 22, 22, y, w - 44, 28, Kit.Grey, window, false, left)
	for i, mode in ipairs(Config.Modes) do
		if wide then
			card(mode, 22 + (i - 1) * (w - 34) / 2, y + 30, (w - 54) / 2, 104)
		else
			card(mode, 22, y + 30 + (i - 1) * 114, w - 44, 104)
		end
	end
	local foot = h - 74
	Kit.button("Leave", "ВЫЙТИ", 26, 22, foot, wide and 180 or 124, 58, Kit.Red, Kit.White, window, function()
		send("leave")
	end)
	local x = wide and 214 or 156
	Kit.button("Create", "ГОТОВО", 32, x, foot, w - x - 22, 58, Kit.Green, Kit.Ink, window, function()
		send("create", choice.max, choice.friends, choice.mode)
	end)
	paint()
end

local function fit()
	local area = gui.AbsoluteSize
	if area.X < 1 then
		return
	end
	local size = area.X < area.Y and NARROW or WIDE
	if built ~= size then
		build(size)
	end
	scale.Scale = math.min(1.1, (area.X - 16) / size.X, (area.Y - 12) / size.Y)
end

function Setup.start(player: Player, fire: (...any) -> (), note: (string) -> ())
	send, Setup.note = fire, note
	gui = Kit.screen("Setup", 5, player)
	gui.Enabled = false
	window = Kit.make("Frame", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Kit.Panel, Active = true }, gui)
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

function Setup.show(on: boolean, time: number?)
	ends = time or 0
	if on ~= shown then
		shown = on
		gui.Enabled = on
		if on then
			fit()
			window.Position = UDim2.fromScale(0.5, 0.56)
			Kit.tween(window, 0.2, { Position = UDim2.fromScale(0.5, 0.5) })
		end
	end
end

function Setup.step(now: number)
	if shown then
		local left = math.max(0, math.ceil(ends - now))
		timer.Text = left .. " с"
		timer.TextColor3 = left <= 10 and Kit.Orange or Kit.Yellow
	end
end

Setup.note = function(_: string) end

return Setup
