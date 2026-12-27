--!strict
-- The host chooses: how many people, only friends or anybody, the mode. ReplicatedStorage.Bunker.SetupWindow
local folder = script.Parent
local Config = require(folder:WaitForChild("Config")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any
local Picture = require(folder:WaitForChild("Picture")) :: any

local Setup = {}

local gui: ScreenGui
local window: Frame, scale: UIScale
local timer: TextLabel
local choice = { max = 4, friends = false, mode = "story", fresh = false }    -- kept for the next time
local send: (...any) -> ()
local shown = false
local ends = 0

local people: { TextButton } = {}
local answers: { [boolean]: TextButton } = {}
local cards: { [string]: TextButton } = {}
local hint: TextLabel
local keep: { [boolean]: TextButton } = {}
local saved = 0                                              -- the day of the kept game, 0 = there is none
local me: Player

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
	for value, b in pairs(keep) do
		local on = value == choice.fresh
		b.BackgroundColor3 = on and Kit.Yellow or Kit.Slot
		b.TextColor3 = on and Kit.Ink or Kit.White
	end
	hint.Text = choice.max == 1 and "Поедешь один" or choice.friends and "Зайти смогут только твои друзья" or "Зайти сможет любой игрок"
	if saved > 0 and choice.fresh then
		hint.Text ..= ". Старая игра пропадёт!"
	end
end

local function card(mode: any, x: number, y: number, w: number, h: number)
	local b = Kit.button("Mode_" .. mode.id, "", 10, x, y, w, h, Kit.Ink, Kit.White, window, function()
		if mode.open then
			choice.mode = mode.id
			paint()
		else
			Setup.note(Config.Text.endless)
		end
	end)
	Kit.stroke(b, Kit.Line, 3)
	cards[mode.id] = b
	Picture.make(mode.id, 3, 3, w - 6, h - 6, b)
	local shade = Kit.frame("Shade", 3, h - 67, w - 6, 64, Kit.Ink, b)
	shade.BackgroundTransparency = 0.25
	Kit.text("Name", mode.name, 32, 14, 2, w - 30, 38, mode.open and Kit.White or Kit.Grey, shade, true, Enum.TextXAlignment.Left)
	Kit.text("Line", mode.open and mode.line or "", 18, 14, 38, w - 30, 22, Color3.fromRGB(240, 190, 170), shade, false, Enum.TextXAlignment.Left)
	if not mode.open then
		Kit.text("Soon", mode.line, 18, 14, 38, w - 30, 22, Kit.Yellow, shade, false, Enum.TextXAlignment.Left)
		local band = Kit.tape(b, 3, 3, w - 6, 9)
		band.Name = "Band"
	end
end

local WIDE, NARROW = Vector2.new(860, 566), Vector2.new(420, 790)
local built: Vector2? = nil
local builtDay = -1

local function build(size: Vector2)
	built, builtDay = size, saved
	window:ClearAllChildren()
	table.clear(people)
	table.clear(answers)
	table.clear(cards)
	table.clear(keep)
	local wide = size == WIDE
	local w, h, left = size.X, size.Y, Enum.TextXAlignment.Left
	window.Size = UDim2.fromOffset(w, h)
	scale = Kit.make("UIScale", {}, window)
	Kit.round(window, 12)
	Kit.stroke(window, Kit.Yellow, 3)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(176, 184, 188)) }, window)
	Kit.tape(window, 0, 56, w, 8)
	Kit.text("Title", "СОБЕРИ ОТРЯД", 34, 22, 5, w - 150, 46, Kit.White, window, true, left)
	timer = Kit.text("Timer", "", 24, w - 122, 9, 100, 38, Kit.Yellow, window, true, Enum.TextXAlignment.Right)

	-- the modes with their pictures
	local pic = wide and 196 or 124
	for i, mode in ipairs(Config.Modes) do
		if wide then
			card(mode, 22 + (i - 1) * (w - 34) / 2, 78, (w - 54) / 2, pic)
		else
			card(mode, 22, 76 + (i - 1) * (pic + 10), w - 44, pic)
		end
	end
	local y = wide and 284 or 346
	Kit.text("AskPeople", "СКОЛЬКО ВАС БУДЕТ?", 21, 22, y, w - 44, 26, Kit.Grey, window, false, left)
	local gap = 10
	local span = wide and 480 or w - 44
	local cell = (span - gap * (Config.MaxPlayers - 1)) / Config.MaxPlayers
	for i = 1, Config.MaxPlayers do
		people[i] = Kit.button("People" .. i, tostring(i), 36, 22 + (i - 1) * (cell + gap), y + 28, cell, 62, Kit.Slot, Kit.White, window, function()
			choice.max = i
			paint()
		end)
	end
	local fx, fy = wide and 526 or 22, wide and y or y + 98
	local half = wide and 151 or (w - 54) / 2
	Kit.text("AskFriends", "ТОЛЬКО ДРУЗЬЯ?", 21, fx, fy, 300, 26, Kit.Grey, window, false, left)
	answers[true] = Kit.button("FriendsYes", "ДА", 28, fx, fy + 28, half, 62, Kit.Slot, Kit.White, window, function()
		choice.friends = true
		paint()
	end)
	answers[false] = Kit.button("FriendsNo", "НЕТ", 28, fx + half + 10, fy + 28, half, 62, Kit.Slot, Kit.White, window, function()
		choice.friends = false
		paint()
	end)
	local ky = wide and 386 or 544
	if saved > 0 then
		local kw = (w - 54) / 2
		keep[false] = Kit.button("Go_on", "ПРОДОЛЖИТЬ · ДЕНЬ " .. saved, wide and 24 or 19, 22, ky, kw, 52, Kit.Slot, Kit.White, window, function()
			choice.fresh = false
			paint()
		end)
		keep[true] = Kit.button("Fresh", "НАЧАТЬ ЗАНОВО", wide and 24 or 19, 32 + kw, ky, kw, 52, Kit.Slot, Kit.White, window, function()
			choice.fresh = true
			paint()
		end)
	end
	hint = Kit.text("Hint", "", 20, 22, ky + (saved > 0 and 56 or 12), w - 44, 44, Kit.White, window, false, left)
	local foot = h - 80
	Kit.button("Leave", "ВЫЙТИ", 26, 22, foot, wide and 180 or 124, 64, Kit.Red, Kit.White, window, function()
		send("leave")
	end)
	local x = wide and 214 or 156
	Kit.button("Create", "ГОТОВО", 32, x, foot, w - x - 22, 64, Kit.Green, Kit.Ink, window, function()
		send("create", choice.max, choice.friends, choice.mode, saved > 0 and choice.fresh)
	end)
	paint()
end

local function fit()
	local area = gui.AbsoluteSize
	if area.X < 1 then
		return
	end
	local size = area.X < area.Y and NARROW or WIDE
	saved = me:GetAttribute("Saved") or 0
	if built ~= size or builtDay ~= saved then
		build(size)
	end
	scale.Scale = math.min(1.1, (area.X - 16) / size.X, (area.Y - 12) / size.Y)
end

function Setup.start(player: Player, fire: (...any) -> (), note: (string) -> ())
	send, Setup.note, me = fire, note, player
	gui = Kit.screen("Setup", 5, player)
	gui.Enabled = false
	window = Kit.make("Frame", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Kit.Panel, Active = true }, gui)
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	player:GetAttributeChangedSignal("Saved"):Connect(fit)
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
