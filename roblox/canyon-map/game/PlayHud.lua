-- PlayHud: one panel for the game itself. It shows the strength of the player and what happens now:
--   base   strength and the way to the next pull-up bar        train  the same with the big button
--   world  a hint how to throw                                 wait   the bait is thrown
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

local PlayHud = {}

-- the bar that is right for this strength
local function barFor(strength)
	for i, bar in ipairs(Config.Bars) do
		if strength < bar.to then
			return bar, i
		end
	end
	return Config.Bars[#Config.Bars], #Config.Bars
end

-- on: pull(), cancel(), leave(), home()
function PlayHud.create(gui, on)
	local holder, panel = Kit.panel(gui, { Name = "Play" }, 14)
	local scale = Kit.make("UIScale", {}, holder)
	local icon = Kit.make("Frame", { Name = "IconBox", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(26, 26) }, panel)
	Icons.new("dumbbell", 26, icon)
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
	local width = 380
	local mode = nil

	-- which rows are seen; the height follows them
	local function rows(name, hasTrack, bigAction, bigText, leaveAction, leaveText)
		action, smallAction = bigAction, leaveAction
		if mode == name then
			return
		end
		mode = name
		holder:SetAttribute("Mode", name)
		track.Visible = hasTrack
		big.holder.Visible = bigAction ~= nil
		small.holder.Visible = leaveAction ~= nil
		big.label.Text = bigText or ""
		small.label.Text = leaveText or ""
		local slim = width < 300
		big.label.TextSize = slim and 15 or 18
		local hint = not hasTrack                          -- a text of two lines and one button
		title.Size = hint and UDim2.new(1, slim and -56 or -186, 0, 18) or UDim2.new(0.6, -44, 0, 18)
		value.Visible = not hint
		note.TextWrapped = hint
		note.TextXAlignment = hint and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
		note.Position = UDim2.fromOffset(12, hint and 30 or 44)
		note.Size = UDim2.new(1, hint and not slim and -154 or -24, 0, hint and 32 or 18)
		local height = 66
		if not hint then
			local w = slim and #leaveText < 16 and 78 or 104
			big.holder.Position = UDim2.fromOffset(12, 66)
			big.holder.Size = UDim2.new(1, -30 - w, 0, 46)
			small.holder.Position = UDim2.new(1, -12, 0, 66)
			small.holder.Size = UDim2.fromOffset(w, 46)
			height = bigAction and 122 or 68
		elseif slim then
			small.holder.Position = UDim2.new(1, -12, 0, 66)
			small.holder.Size = UDim2.new(1, -24, 0, 46)
			height = 122
		else
			small.holder.Position = UDim2.new(1, -12, 0, 10)
			small.holder.Size = UDim2.fromOffset(122, 48)
			height = 70
		end
		holder.Size = UDim2.fromOffset(width, height)
	end

	local function progress(share, color)
		fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		fill.BackgroundColor3 = color
	end

	local function strengthRow(strength, bar)
		title.Text = T.strength
		title.TextColor3 = RED
		if bar.to == math.huge then
			value.Text = short(strength)
			progress(1, RED)
		else
			value.Text = short(strength) .. " / " .. short(bar.to)
			progress((strength - bar.from) / (bar.to - bar.from), RED)
		end
	end

	-- s: { place = "base" | "world", strength, training, rope (is it in the hands), line = attributes of the thrown rope or nil }
	function self.show(s)
		if s.line and s.line.state == "reel" then
			local pet = Config.Pets[s.line.pet]
			rows("reel", true, on.pull, T.pull, on.cancel, T.cancel)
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
			rows("wait", false, nil, nil, on.cancel, T.cancel)
			title.Text = s.line.bait
			title.TextColor3 = ORANGE
			note.Text = s.line.guests > 0 and string.format(T.running, s.line.guests) or s.line.waited > 6 and T.nobody or T.waiting
			return
		end
		local bar, index = barFor(s.strength)
		if s.training then
			local now = Config.Bars[s.training]
			rows("train", true, on.pull, T.pullUp, on.leave, T.getOff)
			strengthRow(s.strength, now)
			local gain = string.format(T.barGain, short(now.gain))
			note.Text = width < 300 and gain or now.name .. "  ·  " .. gain
		elseif s.place == "world" then
			rows("world", false, nil, nil, on.home, T.home)
			title.Text = T.strength .. " " .. short(s.strength)
			title.TextColor3 = RED
			note.Text = s.rope and T.hintThrow or T.hintCast
		else
			rows("base", true, nil, nil, nil, "")
			strengthRow(s.strength, bar)
			local nextBar = Config.Bars[index + 1]
			note.Text = nextBar and string.format(T.next, nextBar.name, short(nextBar.from - s.strength)) or bar.name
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
			width = 380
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
