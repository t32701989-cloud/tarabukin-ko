-- PlayHud: one panel for the game itself. It shows what happens now:
--   base   the quest of the last open world and a button to the edge of the spawn
--   train  the pull-up bar (its round button is in PullUp)
--   boss   the giant pet at the edge: his strength, the own share and the big button
--   edge   the quest, the chosen world with two arrows and the button for the throw
--   wait   the rope flies or lies in a world
--   aim    the scale before the throw (Aim): stop the arrow in the green middle
--   reel   a pet is on the rope: the scale of the rope (Tug) with an arrow that has to stay in the green zone, under it how
--          far the pet is, and the big button
-- On a computer it stands above the equipment bar, on a phone at the top. There is no background: letters with an
-- outline, a see-through bar and beveled buttons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent:WaitForChild("Config"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local SettingsStore = require(Gui.Controllers:WaitForChild("SettingsStore"))

local Aim = require(script.Parent:WaitForChild("Aim"))
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))

local T = Config.Text
local C, P = Look.Colors, Look.Paint
local short = NumberFormat.short
local RED, YELLOW, GREEN = Color3.fromRGB(255, 104, 88), Color3.fromRGB(255, 222, 60), Color3.fromRGB(140, 255, 60)

-- the biggest letters with which a line of text fits into this width
local function fit(label, text, space, size)
	label.Text = text
	label.TextSize = math.clamp(math.floor(space / math.max(1, utf8.len(text)) / 0.66), 10, size)
end

local PlayHud = {}

-- on: pull(), cancel(), leave(), home(), go(), aim(), choose(step), throw(), stopAim(), boss()
function PlayHud.create(gui, on)
	local holder = Kit.make("Frame", { Name = "Play", BackgroundTransparency = 1 }, gui)
	local panel = Kit.make("Frame", { Name = "Panel", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, holder)
	local scale = Kit.make("UIScale", {}, holder)
	local icon = Kit.make("Frame", { Name = "IconBox", BackgroundTransparency = 1, Position = UDim2.fromOffset(2, 8), Size = UDim2.fromOffset(38, 38) }, panel)
	local dumbbell, paw = Icons.new("dumbbell", 38, icon, nil, 3), Icons.new("paw", 38, icon, nil, 3)
	local title = ItemStyle.text(panel, { Name = "Title", Text = "", TextSize = 17, TextTruncate = Enum.TextTruncate.None }, 2.5)
	local value = ItemStyle.text(panel, {
		Name = "Value", Text = "", TextSize = 17, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.new(0.4, -4, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
	}, 2.5)
	local track = Kit.box(panel, { Name = "Track" }, 3, 5)
	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1) }, track)
	Kit.corner(fill, 4)
	local fillColor = Kit.gradient(fill, Kit.paint(P.Red))
	local count = ItemStyle.text(track, {
		Name = "Count", Text = "", TextSize = 15, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3, Visible = false,
	}, 2.5)
	local note = ItemStyle.text(panel, {
		Name = "Note", Text = "", TextSize = 13, Font = Look.Font.Bold, TextTruncate = Enum.TextTruncate.None,
	}, 2)
	-- the scale: blue = the rope hangs, green = right, red = it breaks
	local tug = Kit.box(panel, { Name = "Tug", BackgroundColor3 = Color3.fromRGB(60, 120, 230), BackgroundTransparency = 0, Position = UDim2.fromOffset(4, 32), Size = UDim2.new(1, -8, 0, 30) }, 4, 7)
	local tugLine = tug:FindFirstChildOfClass("UIStroke")
	local function zone(name, color, order)
		local z = Kit.make("Frame", { Name = name, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = order }, tug)
		Kit.corner(z, 5)
		Kit.gradient(z, Kit.paint(color))
		return z
	end
	local hot, good = zone("Hot", P.Red, 1), zone("Good", P.Green, 2)
	local arrow = Kit.make("Frame", { Name = "Arrow", BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 46), ZIndex = 4 }, tug)
	Kit.corner(arrow, 5)
	Kit.corner(Kit.make("Frame", { Name = "Face", BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), ZIndex = 5 }, arrow), 2)
	-- the scale before a throw: the better place, the greener
	local aimBar = Kit.box(panel, { Name = "Aim", BackgroundColor3 = Color3.fromRGB(226, 52, 48), BackgroundTransparency = 0, Position = UDim2.fromOffset(4, 34), Size = UDim2.new(1, -8, 0, 34) }, 4, 7)
	for i, z in ipairs({ { "Weak", 0.35, P.Orange }, { "Fine", 0.2, P.Yellow }, { "Perfect", Config.Aim.perfect, P.Green } }) do
		local part = Kit.make("Frame", {
			Name = z[1], BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(z[2] * 2, 1), ZIndex = i,
		}, aimBar)
		Kit.gradient(part, Kit.paint(z[3]))
	end
	local aimArrow = Kit.make("Frame", { Name = "Arrow", BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 52), ZIndex = 5 }, aimBar)
	Kit.corner(aimArrow, 5)
	Kit.corner(Kit.make("Frame", { Name = "Face", BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), ZIndex = 6 }, aimArrow), 2)
	local aimed = nil                                      -- what the arrow shows now
	-- how far the pet is: it goes along this line to the player
	local way = Kit.box(panel, { Name = "Way", Position = UDim2.fromOffset(4, 76), Size = UDim2.new(1, -8, 0, 12) }, 3, 5)
	local wayFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1) }, way)
	Kit.corner(wayFill, 4)
	Kit.gradient(wayFill, Kit.paint(P.Yellow))
	local walker = Icons.new("paw", 26, way, nil, 3)
	walker.Name, walker.AnchorPoint, walker.ZIndex = "Pet", Vector2.new(0.5, 0.5), 3
	-- the chosen world between two arrows
	local picker = Kit.make("Frame", { Name = "Picker", BackgroundTransparency = 1, Position = UDim2.fromOffset(2, 54), Size = UDim2.new(1, -4, 0, 44) }, panel)
	local sides = {}
	for step, name in pairs({ [-1] = "left", [1] = "right" }) do
		sides[step] = Kit.button(picker, {
			name = name == "left" and "Previous" or "Next", icon = name, iconSize = 26, iconInk = 3, paint = P.Blue,
			holder = { AnchorPoint = Vector2.new(step == 1 and 1 or 0, 0), Position = UDim2.fromScale(step == 1 and 1 or 0, 0), Size = UDim2.fromOffset(50, 44) },
			onClick = function() on.choose(step) end,
		})
	end
	local sign = Kit.box(picker, { Name = "World", BackgroundTransparency = 0.2, Position = UDim2.fromOffset(56, 2), Size = UDim2.new(1, -112, 1, -4) }, 3, 7)
	local worldText = ItemStyle.text(sign, { Name = "WorldName", Text = "", TextSize = 19, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0), TextXAlignment = Enum.TextXAlignment.Center }, 2.5)
	local action = nil                                     -- what the big button does now
	local big = Kit.button(panel, {
		name = "Big", text = "", textSize = 21, textInk = 3, paint = P.Green, holder = {},
		onClick = function()
			if action then
				action()
			end
		end,
	})
	local smallAction = nil
	local small = Kit.button(panel, {
		name = "Small", text = "", textSize = 14, paint = P.Red, holder = { AnchorPoint = Vector2.new(1, 0) },
		onClick = function()
			if smallAction then
				smallAction()
			end
		end,
	})

	local self = { root = holder }
	local width = 430
	local titleSpace, noteSpace = 200, 200                 -- for the quest
	local mode, bigStop = nil, nil

	-- which rows are seen; the height follows them. kind: "bar" title, value, bar, note, two buttons
	-- (the boss)   "quest" the same bar with a number in it and one button at the side; "text" a title, a note and one button; "tug" the scale of the rope, "aim" the scale of the throw, "pick" the quest and the world
	local function rows(name, kind, bigAction, bigText, leaveAction, leaveText)
		action, smallAction = bigAction, leaveAction
		small.label.Text = leaveText
		if mode == name then
			return
		end
		mode = name
		holder:SetAttribute("Mode", name)
		small.setColor(name == "base" and P.Green or name == "edge" and P.Orange or P.Red)
		local slim = width < 300
		local text, pick, aims = kind == "text", kind == "pick", kind == "aim"
		local quest = kind == "quest" or pick
		local scales = kind == "tug" or aims
		track.Visible = not text and not scales
		tug.Visible, way.Visible, aimBar.Visible = kind == "tug", kind == "tug", aims
		picker.Visible, note.Visible = pick, not pick
		value.Visible = scales or kind == "bar"
		count.Visible = quest or kind == "bar"
		big.holder.Visible = bigAction ~= nil
		big.label.Text = bigText or ""
		local wide = width >= 400
		local button = wide and 122 or quest and 88 or 112
		local side = not slim and bigAction == nil and button + 12 or 0      -- place of the button at the side
		local from = (scales or pick or quest and not wide) and 4 or 50                          -- a phone has no place for the icon
		icon.Visible = from == 50
		dumbbell.Visible, paw.Visible = name == "train", name ~= "train"
		title.TextSize = 17
		note.TextSize = scales and 15 or 13
		note.TextXAlignment = scales and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
		titleSpace, noteSpace = width - from - 4 - side, width - from - 4 - side
		title.Position = UDim2.fromOffset(from, 4)
		title.Size = (scales or kind == "bar") and UDim2.new(kind == "bar" and 0.8 or 0.7, -from, 0, 20) or UDim2.new(1, -from - 4 - side, 0, 20)
		track.Position = UDim2.fromOffset(from, 28)
		track.Size = UDim2.new(1, -from - 4 - side, 0, 18)
		note.TextWrapped = text
		note.Position = UDim2.fromOffset(from, text and 26 or aims and 78 or scales and 94 or 50)
		note.Size = UDim2.new(1, -from - 4 - side, 0, text and not bigAction and 34 or 18)
		local height
		if bigAction then
			local top, w = (aims or pick) and 102 or kind == "bar" and 74 or 118, slim and #leaveText < 16 and 78 or 112
			big.holder.Position = UDim2.fromOffset(2, top)
			big.holder.Size = UDim2.new(1, -12 - w, 0, 50)
			small.holder.Position = UDim2.new(1, -2, 0, top)
			small.holder.Size = UDim2.fromOffset(w, 50)
			height = top + 52
		elseif slim then
			small.holder.Position = UDim2.new(1, -2, 0, 72)
			small.holder.Size = UDim2.new(1, -4, 0, 46)
			height = 120
		else
			small.holder.Position = UDim2.new(1, -2, 0, 12)
			small.holder.Size = UDim2.fromOffset(button, 50)
			height = 72
		end
		holder.Size = UDim2.fromOffset(width, height)
	end

	local function progress(share, color)
		fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		fill.Visible = share > 0.01
		fillColor.Color = Kit.paint(color)
	end

	-- the quest of the last open world
	local function questRow(world, done)
		local quest = Config.Quests[world]
		title.TextColor3 = YELLOW
		if quest then
			fit(title, Config.questText(world), titleSpace, 17)
			count.Text = math.min(done, quest.need) .. " / " .. quest.need
			progress(done / quest.need, P.Green)
		else
			fit(title, T.allDone, titleSpace, 17)
			count.Text = ""
			progress(1, P.Green)
		end
	end

	-- the arrow moves between the messages of the server like the real one, see Tug
	local shown = nil
	function self.tap()
		if shown and shown.mood ~= "high" then
			shown.value = math.min(1, shown.value + Config.Tug.tap)
			shown.hit = 1
		end
	end
	function self.step(dt, now)
		if aimed and aimBar.Visible then
			local place = aimed.place or Aim.at(now - aimed.from)
			aimArrow.Position = UDim2.fromScale(0.015 + place * 0.97, 0.5)
			local pop = aimed.till and math.clamp((aimed.till - now - 0.5) / 0.3, 0, 1) or 0        -- a stopped arrow jumps once
			aimArrow.Size = UDim2.fromOffset(16 + pop * 6, 52 + pop * 12)
		end
		if not (shown and tug.Visible) then
			return
		end
		local kind = Config.Tug.kinds[shown.rarity]
		local v = shown.value + (shown.jerk and Config.Tug.jerk or -kind.fall) * dt
		shown.value = math.clamp(v + (shown.server - v) * math.min(1, dt * 6), 0, 1)
		shown.hit = math.max(0, shown.hit - dt * 7)
		local k = math.min(1, dt * 12)
		shown.low, shown.high = shown.low + (shown.toLow - shown.low) * k, shown.high + (shown.toHigh - shown.high) * k
		good.Position, good.Size = UDim2.fromScale(shown.low, 0), UDim2.fromScale(shown.high - shown.low, 1)
		hot.Position, hot.Size = UDim2.fromScale(shown.high - 0.03, 0), UDim2.fromScale(1.03 - shown.high, 1)
		local shake = shown.jerk and math.sin(now * 60) * 2.5 or shown.mood == "high" and math.sin(now * 45) * 1.5 or 0
		arrow.Position = UDim2.new(0.015 + shown.value * 0.97, shake, 0.5, 0)
		arrow.Size = UDim2.fromOffset(16 + shown.hit * 3, 46 + shown.hit * 7)
		tugLine.Color = shown.mood == "high" and math.sin(now * 18) > 0 and RED or C.Ink
		walker.Rotation = math.sin(now * (shown.jerk and 30 or 9)) * 14
	end

	-- s: { place = "base" | "edge", world, quest, training, strength, goal = the chosen world, line = attributes of the thrown rope or nil }
	function self.show(s)
		if s.line and s.line.state == "reel" then
			local pet = Config.Pets[s.line.pet]
			local line = s.line
			local stop = line.jerk or line.mood == "high"
			rows("reel", "tug", on.pull, stop and T.stop or T.pull, on.cancel, T.cancel)
			big.label.Text = stop and T.stop or T.pull
			if bigStop ~= stop then
				bigStop = stop
				big.setColor(stop and P.Red or P.Green)
			end
			if not shown or shown.id ~= line.id then
				shown = { id = line.id, rarity = pet.rarity, value = line.tension, low = line.low, high = line.high, hit = 0 }
			end
			shown.server, shown.toLow, shown.toHigh, shown.jerk, shown.mood = line.tension, line.low, line.high, line.jerk, line.mood
			title.Text = pet.name
			title.TextColor3 = Config.Rarity[pet.rarity].color
			local far = math.max(0, line.length - Config.Catch.near)
			value.Text = string.format("%d м", math.ceil(far))
			local near = math.clamp(1 - far / math.max(1, line.max - Config.Catch.near), 0.03, 0.97)
			wayFill.Size = UDim2.fromScale(near, 1)
			walker.Position = UDim2.fromScale(near, 0.5)
			local worn = string.format(T.tugWorn, math.max(0, math.ceil((1 - line.strain) * 100)))
			note.Text = line.jerk and T.jerk or line.mood == "high" and T.tugHigh .. "  " .. worn or line.waited < 1.5 and T.hooked
				or line.mood == "low" and T.tugLow or line.strain > 0.05 and T.tugGood .. "  " .. worn or T.tugGood
			note.TextColor3 = stop and RED or line.mood == "low" and YELLOW or GREEN
			return
		end
		shown = nil
		aimed = s.aim
		if s.aim then
			rows("aim", "aim", on.throw, T.aimThrow, s.line and on.cancel or on.stopAim, s.line and T.cancel or T.aimCancel)
			local quality = Aim.quality(s.aim.place or Aim.at(s.now - s.aim.from))
			big.label.Text = s.aim.place and T.aimDone or T.aimThrow
			title.Text = string.format(T.aimTitle, s.aim.world)
			title.TextColor3 = YELLOW
			value.Text = string.format(T.aimLuck, Aim.luck(quality))
			if s.aim.place then
				local word, color, where = Aim.word(quality)
				note.Text, note.TextColor3 = word .. "  " .. where, color
			else
				note.Text, note.TextColor3 = T.aimHint, C.Text
			end
			return
		end
		note.TextColor3 = C.Text
		if s.line then
			rows("wait", "text", nil, nil, on.cancel, T.cancel)
			title.TextColor3 = YELLOW
			local rest = s.line.waited - s.line.flight            -- seconds on the ground
			title.Text = rest < 0 and string.format(T.throwFlying, s.line.world) or T.glades[s.line.glade]
			note.Text = rest < 0 and Aim.word(s.line.quality) or s.line.guests > 0 and string.format(T.running, s.line.guests) or rest > 6 and T.nobody or T.waiting
			return
		end
		if s.training then
			local bar = Config.Bars[s.training]
			rows("train", "text", nil, nil, on.leave, T.getOff)
			title.Text = bar.name
			title.TextColor3 = YELLOW
			note.Text = string.format(T.barLevel, short(bar.gain), Config.level(s.strength))
			return
		end
		if s.boss and s.place == "edge" then
			local b = s.boss
			local stop = b.jerk or b.state == "come"
			rows("boss", "bar", on.boss, T.pull, on.home, T.home)
			big.label.Text = b.state == "come" and T.bossWait or b.jerk and T.stop or T.pull
			if bigStop ~= stop then
				bigStop = stop
				big.setColor(b.jerk and P.Red or stop and P.Gray or P.Green)
			end
			fit(title, string.format(T.bossTitle, b.name), width * 0.78 - 50, 17)
			title.TextColor3 = RED
			value.Text = b.left
			count.Text = math.ceil(b.health * 100) .. "%"
			progress(b.health, P.Red)
			note.Text = b.state == "come" and T.bossComesHint or b.jerk and T.bossJerk or b.pulls and string.format(T.bossShare, b.share or 0) or T.bossJoin
			note.TextColor3 = b.jerk and RED or b.pulls and GREEN or C.Text
			return
		end
		bigStop = nil
		if s.boss then                                       -- he is here, but the player is not
			rows("base", "quest", nil, nil, on.go, T.goWorld)
			fit(title, T.bossGo, titleSpace, 17)
			title.TextColor3 = RED
			count.Text = s.boss.left
			progress(s.boss.health, P.Red)
			fit(note, T.bossGoHint, noteSpace, 13)
			return
		end
		local quest = Config.Quests[s.world]
		questRow(s.world, s.quest)
		if s.place == "edge" then
			rows("edge", "pick", on.aim, T.throwNow, on.home, T.home)
			fit(worldText, string.format(T.throwWorld, s.goal, MapConfig.Worlds[s.goal].name), (width - 120) , 19)
			local many = s.world > 1                             -- there is something to choose
			sides[-1].setColor(many and P.Blue or P.Gray)
			sides[1].setColor(many and P.Blue or P.Gray)
		else
			rows("base", "quest", nil, nil, on.go, T.goWorld)
			fit(note, quest and string.format(T.questOf, s.world) or T.allDoneHint, noteSpace, 13)
		end
	end

	Layout.bind(function(info)
		scale.Scale = info.scale * (info.phone and 0.9 or 1)
		if info.phone then
			-- at the top, between the big buttons on the left and the one on the right
			local side = info.narrow and 8 or 14 + 201 * info.hud + 14
			width = math.clamp((info.width - side * 2) / scale.Scale, 226, 372)
			holder.AnchorPoint = Vector2.new(0.5, 0)
			holder.Position = UDim2.new(0.5, 0, 0, 6)
		else
			width = 430
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Position = UDim2.new(0.5, 0, 1, -math.floor(90 * info.hud + 12))
		end
		mode = nil                                          -- the size is set again with the next show()
	end)

	local function visibility()
		holder.Visible = SettingsStore.get("showInterface")
	end
	SettingsStore.bind("showInterface", visibility)
	return self
end

return PlayHud
