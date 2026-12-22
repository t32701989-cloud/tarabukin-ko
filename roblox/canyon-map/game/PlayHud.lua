-- PlayHud: one panel for the game itself. It shows what happens now:
--   base   the quest of the last open world and the way there  train  the pull-up bar and the big button
--   world  the quest and a hint how to throw                   wait   the bait is thrown
--   reel   a pet is on the rope: how far it is, who is stronger, the big button
-- On a computer it stands above the equipment bar, on a phone in the upper right corner.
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
local C, I = Look.Colors, Look.Item
local short = NumberFormat.short
local RED, ORANGE, GREEN = Color3.fromRGB(255, 112, 92), Color3.fromRGB(255, 178, 62), Color3.fromRGB(96, 214, 108)

-- the biggest letters with which a line of text fits into this width
local function fit(label, text, space, size)
	label.Text = text
	label.TextSize = math.clamp(math.floor(space / math.max(1, utf8.len(text)) / 0.66), 10, size)
end

local PlayHud = {}

-- on: pull(), cancel(), leave(), home(), go()
function PlayHud.create(gui, on)
	local holder, panel = Kit.panel(gui, { Name = "Play" }, 14)
	local scale = Kit.make("UIScale", {}, holder)
	local icon = Kit.make("Frame", { Name = "IconBox", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(26, 26) }, panel)
	local dumbbell, paw = Icons.new("dumbbell", 26, icon), Icons.new("paw", 26, icon)
	local title = ItemStyle.text(panel, { Name = "Title", Text = "", TextSize = 15, Position = UDim2.fromOffset(44, 7), Size = UDim2.new(0.55, -44, 0, 18) })
	local value = ItemStyle.text(panel, {
		Name = "Value", Text = "", TextSize = 15, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 7), Size = UDim2.new(0.45, -12, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = Kit.make("Frame", { Name = "Track", BackgroundColor3 = C.Track, Position = UDim2.fromOffset(44, 28), Size = UDim2.new(1, -56, 0, 12) }, panel)
	Kit.corner(track, 6)
	Kit.stroke(track, 0.3, I.Outline, 1.5)
	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = RED, Size = UDim2.fromScale(0, 1) }, track)
	Kit.corner(fill, 6)
	local count = ItemStyle.text(track, {
		Name = "Count", Text = "", TextSize = 13, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3, Visible = false,
	})
	local note = Kit.label(panel, {
		Name = "Note", Text = "", TextSize = 13, TextColor3 = C.TextDim, Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local action = nil                                     -- what the big button does now
	local big = ItemStyle.button(panel, {
		name = "Big", text = "", textSize = 18, color = GREEN, holder = { Position = UDim2.fromOffset(12, 66), Size = UDim2.new(1, -134, 0, 46) },
		onClick = function()
			if action then
				action()
			end
		end,
	})
	local smallAction = nil
	local small = ItemStyle.button(panel, {
		name = "Small", text = "", textSize = 13, color = I.Unequip,
		holder = { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 66), Size = UDim2.fromOffset(104, 46) },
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
		small.setColor(name == "base" and GREEN or I.Unequip)
		local slim = width < 300
		local text, quest = kind == "text", kind == "quest"
		track.Visible = not text
		value.Visible = kind == "bar"
		count.Visible = quest
		big.holder.Visible = bigAction ~= nil
		big.label.Text = bigText or ""
		big.label.TextSize = slim and 15 or 18
		local wide = width >= 400
		local button = wide and 122 or quest and 84 or 108
		local side = not slim and bigAction == nil and button + 12 or 0      -- place of the button at the side
		local from = quest and not wide and not slim and 14 or 44            -- a phone has no place for the icon
		icon.Visible = from == 44
		dumbbell.Visible, paw.Visible = name == "train", name ~= "train"
		title.TextSize = 15
		note.TextSize = 13
		titleSpace, noteSpace = width - from - 12 - side, width - (side > 0 and from or 12) - 12 - side
		title.Position = UDim2.fromOffset(from, 7)
		title.Size = kind == "bar" and UDim2.new(0.6, -44, 0, 18) or UDim2.new(1, -from - 12 - side, 0, 18)
		track.Position = UDim2.fromOffset(from, quest and 27 or 28)
		track.Size = UDim2.new(1, -from - 12 - side, 0, quest and 17 or 12)
		note.TextWrapped = text
		note.TextXAlignment = side > 0 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
		local left = quest and side > 0 and from or 12
		note.Position = UDim2.fromOffset(left, text and 28 or quest and 46 or 44)
		note.Size = UDim2.new(1, -left - 12 - side, 0, text and (bigAction and 18 or 34) or 18)
		local height
		if bigAction then
			local top, w = text and 52 or 66, slim and #leaveText < 16 and 78 or 104
			big.holder.Position = UDim2.fromOffset(12, top)
			big.holder.Size = UDim2.new(1, -30 - w, 0, 46)
			small.holder.Position = UDim2.new(1, -12, 0, top)
			small.holder.Size = UDim2.fromOffset(w, 46)
			height = top + 56
		elseif slim then
			small.holder.Position = UDim2.new(1, -12, 0, 68)
			small.holder.Size = UDim2.new(1, -24, 0, 44)
			height = 122
		else
			small.holder.Position = UDim2.new(1, -12, 0, 11)
			small.holder.Size = UDim2.fromOffset(button, 48)
			height = 72
		end
		holder.Size = UDim2.fromOffset(width, height)
	end

	local function progress(share, color)
		fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		fill.BackgroundColor3 = color
	end

	-- the quest of the last open world
	local function questRow(world, done)
		local quest = Config.Quests[world]
		title.TextColor3 = ORANGE
		if quest then
			fit(title, Config.questText(world), titleSpace, 15)
			count.Text = math.min(done, quest.need) .. " / " .. quest.need
			progress(done / quest.need, GREEN)
		else
			fit(title, T.allDone, titleSpace, 15)
			count.Text = ""
			progress(1, GREEN)
		end
	end

	-- s: { place = "base" | "world", here (number of the world), world, quest, training, rope (is it in the hands), line = attributes of the thrown rope or nil }
	function self.show(s)
		if s.line and s.line.state == "reel" then
			local pet = Config.Pets[s.line.pet]
			rows("reel", "bar", on.pull, T.pull, on.cancel, T.cancel)
			title.Text = pet.name
			title.TextColor3 = Config.Rarity[pet.rarity].color
			local far = math.max(0, s.line.length - Config.Catch.near)
			value.Text = string.format("%d м", math.ceil(far))
			local ratio = s.line.pull / math.max(0.001, s.line.need)
			local color = ratio >= 1 and GREEN or ratio >= 0.5 and ORANGE or RED
			progress(1 - far / math.max(1, s.line.max - Config.Catch.near), color)
			note.Text = s.line.jerk and T.jerk or s.line.waited < 1.5 and T.hooked or string.format(T.power, short(s.line.pull), short(s.line.need))
			note.TextColor3 = s.line.jerk and RED or C.TextDim
			return
		end
		note.TextColor3 = C.TextDim
		if s.line then
			rows("wait", "text", nil, nil, on.cancel, T.cancel)
			title.Text = s.line.bait
			title.TextColor3 = ORANGE
			note.Text = s.line.guests > 0 and string.format(T.running, s.line.guests) or s.line.waited > 6 and T.nobody or T.waiting
			return
		end
		if s.training then
			local bar = Config.Bars[s.training]
			rows("train", "text", on.pull, T.pullUp, on.leave, T.getOff)
			title.Text = bar.name
			title.TextColor3 = RED
			note.Text = string.format(T.barGain, short(bar.gain))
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
			local s = scale.Scale
			-- to the right of the buttons, or under them when the phone is held upright
			local left = info.narrow and 130 or 8 + 262 * info.scale + 12
			width = math.clamp((info.width - left - 10) / s, 226, 330)
			holder.AnchorPoint = Vector2.new(1, 0)
			holder.Position = UDim2.new(1, -8, 0, info.narrow and math.floor(8 + 54 * info.scale + 10) or 8)
		else
			width = 430
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Position = UDim2.new(0.5, 0, 1, -math.floor(10 + 122 * info.scale))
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
