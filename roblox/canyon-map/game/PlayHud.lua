-- PlayHud: one panel for the game itself. It shows what happens now:
--   base   the quest of the last open world and the way there  train  the pull-up bar (its round button is in PullUp)
--   world  the quest and a hint how to throw                   wait   the bait is thrown
--   reel   a pet is on the rope: how far it is, who is stronger, the big button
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

local T = Config.Text
local C, P = Look.Colors, Look.Paint
local short = NumberFormat.short
local RED, YELLOW = Color3.fromRGB(255, 104, 88), Color3.fromRGB(255, 222, 60)

-- the biggest letters with which a line of text fits into this width
local function fit(label, text, space, size)
	label.Text = text
	label.TextSize = math.clamp(math.floor(space / math.max(1, utf8.len(text)) / 0.66), 10, size)
end

local PlayHud = {}

-- on: pull(), cancel(), leave(), home(), go()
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
	local mode = nil

	-- which rows are seen; the height follows them. kind: "bar" title, value, bar, note, two buttons
	-- "quest" the same bar with a number in it and one button at the side; "text" a title, a note and one button
	local function rows(name, kind, bigAction, bigText, leaveAction, leaveText)
		action, smallAction = bigAction, leaveAction
		small.label.Text = leaveText
		if mode == name then
			return
		end
		mode = name
		holder:SetAttribute("Mode", name)
		small.setColor(name == "base" and P.Green or name == "world" and P.Orange or P.Red)
		local slim = width < 300
		local text, quest = kind == "text", kind == "quest"
		track.Visible = not text
		value.Visible = kind == "bar"
		count.Visible = quest
		big.holder.Visible = bigAction ~= nil
		big.label.Text = bigText or ""
		local wide = width >= 400
		local button = wide and 122 or quest and 88 or 112
		local side = not slim and bigAction == nil and button + 12 or 0      -- place of the button at the side
		local from = quest and not wide and 4 or 50                          -- a phone has no place for the icon
		icon.Visible = from == 50
		dumbbell.Visible, paw.Visible = name == "train", name ~= "train"
		title.TextSize = 17
		note.TextSize = 13
		titleSpace, noteSpace = width - from - 4 - side, width - from - 4 - side
		title.Position = UDim2.fromOffset(from, 4)
		title.Size = kind == "bar" and UDim2.new(0.6, -from, 0, 20) or UDim2.new(1, -from - 4 - side, 0, 20)
		track.Position = UDim2.fromOffset(from, 28)
		track.Size = UDim2.new(1, -from - 4 - side, 0, 18)
		note.TextWrapped = text
		note.Position = UDim2.fromOffset(from, text and 26 or 50)
		note.Size = UDim2.new(1, -from - 4 - side, 0, text and not bigAction and 34 or 18)
		local height
		if bigAction then
			local top, w = text and 52 or 74, slim and #leaveText < 16 and 78 or 112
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

	-- s: { place = "base" | "world", here (number of the world), world, quest, training, strength, rope (is it in the hands), line = attributes of the thrown rope or nil }
	function self.show(s)
		if s.line and s.line.state == "reel" then
			local pet = Config.Pets[s.line.pet]
			rows("reel", "bar", on.pull, T.pull, on.cancel, T.cancel)
			title.Text = pet.name
			title.TextColor3 = Config.Rarity[pet.rarity].color
			local far = math.max(0, s.line.length - Config.Catch.near)
			value.Text = string.format("%d м", math.ceil(far))
			local ratio = s.line.pull / math.max(0.001, s.line.need)
			local color = ratio >= 1 and P.Green or ratio >= 0.5 and P.Yellow or P.Red
			progress(1 - far / math.max(1, s.line.max - Config.Catch.near), color)
			note.Text = s.line.jerk and T.jerk or s.line.waited < 1.5 and T.hooked or string.format(T.power, short(s.line.pull), short(s.line.need))
			note.TextColor3 = s.line.jerk and RED or C.Text
			return
		end
		note.TextColor3 = C.Text
		if s.line then
			rows("wait", "text", nil, nil, on.cancel, T.cancel)
			title.Text = s.line.bait
			title.TextColor3 = YELLOW
			note.Text = s.line.guests > 0 and string.format(T.running, s.line.guests) or s.line.waited > 6 and T.nobody or T.waiting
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
		local quest = Config.Quests[s.world]
		questRow(s.world, s.quest)
		if s.place == "world" then
			rows("world", "quest", nil, nil, on.home, T.home)
			fit(note, quest and s.here ~= s.world and string.format(T.questGo, s.world) or s.rope and T.hintThrow or T.hintCast, noteSpace, 13)
		else
			local last = math.min(s.world, #Config.Quests)
			rows("base", "quest", nil, nil, on.go, string.format(T.goWorld, last))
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
