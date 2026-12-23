-- Show: big moments on the screen. Everything is drawn from Frames and letters with an outline and lies above the
-- buttons, but never takes clicks.
--   gain(text)            "+2 силы" flies away from the player while he trains
--   levelUp(level)        "НОВЫЙ УРОВЕНЬ!" with a white flash
--   caught(pet, new)      card of a caught pet with turning rays
--   worldDone(world, reward), allDone(reward)   banner with confetti
--   rebirth(count), boss(prize, pet), shout(title, text)   the same banner for a rebirth and for the end of the boss, a short one
--   worldTitle(world)     name of the world at its entrance
-- Cards, banners and titles wait for each other.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local Fx = require(Shop:WaitForChild("Fx"))
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemIcon = require(Gui:WaitForChild("Components"):WaitForChild("ItemIcon"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T = Config.Text
local short = NumberFormat.short
local GOLD, CYAN, WHITE = Color3.fromRGB(255, 214, 60), Color3.fromRGB(96, 236, 255), Color3.new(1, 1, 1)
local GREEN = Color3.fromRGB(120, 255, 70)
local INK = Color3.fromRGB(24, 18, 40)
local MIDDLE = Vector2.new(0.5, 0.5)
local GAINS, PAPERS = 9, 46

local Show = {}

local function ease(k)                   -- 0..1, fast at first
	k = math.clamp(k, 0, 1)
	return 1 - (1 - k) ^ 3
end
local function pop(k)                    -- grows a little over 1 and comes back
	k = math.clamp(k, 0, 1)
	return 1 + 2.7 * (k - 1) ^ 3 + 1.7 * (k - 1) ^ 2
end

function Show.create(playerGui)
	local gui = Kit.make("ScreenGui", {
		Name = "GameShow", ResetOnSpawn = false, DisplayOrder = 12, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	}, playerGui)
	local flashGui = Kit.make("ScreenGui", { Name = "GameFlash", ResetOnSpawn = false, DisplayOrder = 11, ScreenInsets = Enum.ScreenInsets.None }, playerGui)
	local flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = WHITE, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, flashGui)

	local size, wide = 1, 1                                  -- scale of small texts and of wide banners
	local width, height = 1280, 720
	local phone, low = false, false                          -- low: a phone held sideways, its quest panel is at the top
	local card = 1                                           -- scale of the card with a pet
	local moves = {}                                         -- { age, time, fn(k, age), done, dead }

	local function run(time, fn, done)
		local move = { age = 0, time = time, fn = fn, done = done }
		table.insert(moves, move)
		fn(0, 0)
		return move
	end

	-- letters with an outline in the middle of their place; fade(a): 0 = seen, 1 = gone
	local function letters(parent, name, text, textSize, color, y, ink)
		local label = Kit.label(parent, {
			Name = name, Text = text, TextSize = textSize, TextColor3 = color, Font = Look.Font.Heavy, TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.None, AnchorPoint = MIDDLE, Position = UDim2.new(0.5, 0, 0.5, y), Size = UDim2.fromOffset(900, textSize + 12),
		})
		local stroke = Kit.ink(label, ink or math.max(2.5, textSize / 13), INK)
		return label, function(a)
			label.TextTransparency = a
			stroke.Transparency = a
		end
	end
	local function holder(name, kind)
		local frame = Kit.make("Frame", { Name = name, BackgroundTransparency = 1, AnchorPoint = MIDDLE, Size = UDim2.fromOffset(900, 200) }, gui)
		local scale = Kit.make("UIScale", {}, frame)
		return frame, function(value)
			scale.Scale = math.max(0.01, value) * (kind == "wide" and wide or card)
		end
	end

	local function white(strength, time)
		flash.Visible = true
		run(time, function(k)
			flash.BackgroundTransparency = 1 - strength * (1 - k) ^ 2
		end, function()
			flash.Visible = false
		end)
	end

	-- ---------------------------------------------------------------- training

	local gains, nextGain = {}, 1
	for i = 1, GAINS do
		local label, fade = letters(gui, "Gain" .. i, "", 26, CYAN, 0, 3)
		label.Visible = false
		gains[i] = { label = label, fade = fade }
	end

	local self = {}

	function self.gain(text)
		local g = gains[nextGain]
		nextGain = nextGain % GAINS + 1
		local side = nextGain % 2 == 0 and 1 or -1
		local x, y = side * (0.05 + math.random() * 0.07) * math.min(width, height * 1.6), (0.47 + math.random() * 0.17) * height
		g.label.Text = text
		g.label.Visible = true
		g.move = run(0.95, function(k)
			g.label.TextSize = math.floor(27 * size * pop(math.min(1, k * 5)) + 0.5)
			g.label.Position = UDim2.new(0.5, x + side * ease(k) * 70 * size, 0, y - ease(k) * 62 * size)
			g.fade(math.clamp((k - 0.6) / 0.4, 0, 1))
		end)
		local mine = g.move
		mine.done = function()
			if g.move == mine then                           -- not used again in the meantime
				g.label.Visible = false
			end
		end
	end

	local level = nil
	function self.levelUp(number)
		if level then
			level.dead = true                                    -- the next one is already here
			level.done()
		end
		local frame, scale = holder("LevelUp", "wide")
		local _, fade1 = letters(frame, "Title", T.levelUp, 60, GOLD, -24, 6)
		local _, fade2 = letters(frame, "Level", string.format(T.level, number), 38, CYAN, 30, 4)
		white(0.5, 0.35)
		level = run(1.7, function(k, age)
			scale(0.4 + 0.6 * pop(age / 0.28))
			frame.Position = UDim2.new(0.5, 0, (low and 0.46 or 0.3) - (low and 0.05 or 0.1) * ease(k), 0)
			fade1(math.clamp((k - 0.7) / 0.3, 0, 1))
			fade2(math.clamp((k - 0.7) / 0.3, 0, 1))
		end, function()
			frame:Destroy()
			level = nil
		end)
	end

	-- ---------------------------------------------------------------- one after another

	local waiting, busy = {}, false
	local function nextOne()
		local item = table.remove(waiting, 1)
		busy = item ~= nil
		if item then
			item()
		end
	end
	local function queue(item)
		if #waiting < 4 then
			table.insert(waiting, item)
		end
		if not busy then
			nextOne()
		end
	end

	-- turning rays behind a picture or a text
	local function rays(parent, y, color, long)
		local list = {}
		for i = 1, 7 do
			list[i] = Kit.make("Frame", {
				Name = "Ray", BackgroundColor3 = color, AnchorPoint = MIDDLE, Position = UDim2.new(0.5, 0, 0.5, y), Size = UDim2.fromOffset(i % 2 == 0 and 26 or 40, long), ZIndex = 0,
			}, parent)
			Kit.corner(list[i], 20)
		end
		return function(age, a)
			for i, ray in ipairs(list) do
				ray.Rotation = (i / 7 * 180 + age * 34) % 360
				ray.BackgroundTransparency = 1 - (i % 2 == 0 and 0.3 or 0.16) * (1 - a)
			end
		end
	end

	function self.caught(pet, isNew)
		queue(function()
			local color = Config.petColor(pet)
			local frame, scale = holder("Caught", "small")
			frame.Size = UDim2.fromOffset(420, 330)
			local turn = rays(frame, -45, color, 360)
			local tool = PetModel.tool(pet)
			local picture = ItemIcon(tool, 190, frame)
			tool:Destroy()
			picture.AnchorPoint = MIDDLE
			local _, fade1 = letters(frame, "Title", T.shinyCaught[pet.shiny] or isNew and T.caughtNew or T.caughtTitle, 34, GOLD, -150)
			local _, fade2 = letters(frame, "PetName", pet.name, 34, color, 64)
			local _, fade3 = letters(frame, "Info", Config.rarityText(pet) .. "  ·  " .. Config.income(pet, short), 22, WHITE, 97)
			local _, fade4 = letters(frame, "Home", T.caughtHome, 18, GREEN, 124)
			local _, fade5 = letters(frame, "Points", string.format(T.points, Config.catchPoints(pet)), 16, CYAN, 147)
			local time = 2.1 + pet.rarity * 0.2
			run(time, function(k, age)
				local out = math.clamp((age - time + 0.35) / 0.35, 0, 1)
				scale(pop(age / 0.35) * (1 - out * 0.9))
				frame.Position = UDim2.new(0.5 + out * 0.42, 0, (low and 0.585 or phone and 0.5 or 0.4) + out * 0.05, 0)       -- flies to the button with the own pets
				picture.Position = UDim2.new(0.5, 0, 0.5, -45 - math.abs(math.sin(age * 5)) * 12 * (1 - out))
				turn(age, out)
				for _, fade in ipairs({ fade1, fade2, fade3, fade4, fade5 }) do
					fade(out)
				end
			end, function()
				frame:Destroy()
				nextOne()
			end)
		end)
	end

	-- pieces of paper over the whole screen
	local papers = {}
	local function confetti()
		if #papers == 0 then
			for i = 1, PAPERS do
				papers[i] = Kit.make("Frame", { Name = "Paper", BackgroundColor3 = Fx.PARTY[(i - 1) % #Fx.PARTY + 1], AnchorPoint = MIDDLE, ZIndex = 0, Visible = false }, gui)
				Kit.corner(papers[i], 2)
			end
		end
		local plan = {}
		for i, paper in ipairs(papers) do
			local side = i % 2 == 0 and 1 or -1                  -- two cannons: at the left and at the right edge
			plan[i] = {
				x = side > 0 and -20 or width + 20, y = height * (0.55 + math.random() * 0.25), vx = side * (0.25 + math.random() * 0.75) * width,
				vy = -(0.75 + math.random() * 0.75) * height, turn = math.random() * 360, spin = (math.random() - 0.5) * 900, w = (9 + math.random() * 8) * size,
			}
			paper.Visible = i <= (phone and 28 or PAPERS)
		end
		run(3, function(_, age)
			for i, p in ipairs(plan) do
				if papers[i].Visible then
					local slow = (1 - math.exp(-1.7 * age)) / 1.7           -- the air stops them
					papers[i].Position = UDim2.fromOffset(p.x + p.vx * slow * 1.5, p.y + p.vy * slow * 1.6 + height * 0.3 * age * age * 0.62)
					papers[i].Size = UDim2.fromOffset(p.w, p.w * (0.25 + 0.75 * math.abs(math.sin(age * 6 + i))))
					papers[i].Rotation = (p.turn + p.spin * age * 0.5) % 360
				end
			end
		end, function()
			for _, paper in ipairs(papers) do
				paper.Visible = false
			end
		end)
	end

	local function banner(title, textSize, lines, onStart)
		queue(function()
			local frame, scale = holder("WorldDone", "wide")
			local turn = rays(frame, -20, GOLD, 640)
			local fades = {}
			local _, fade = letters(frame, "Title", title, textSize, GOLD, -36, 6)
			fades[1] = fade
			for i, line in ipairs(lines) do
				_, fades[i + 1] = letters(frame, "Line" .. i, line[1], line[3], line[2], 0 + i * 42 - 22, 4)
			end
			white(0.75, 0.6)
			confetti()
			if onStart then
				onStart()
			end
			run(3.6, function(_, age)
				local out = math.clamp((age - 3.1) / 0.5, 0, 1)
				scale(0.3 + 0.7 * pop(age / 0.4) + math.sin(age * 5) * 0.012)
				frame.Position = UDim2.fromScale(0.5, (phone and 0.42 or 0.34) - out * 0.12)
				turn(age, out)
				for i, one in ipairs(fades) do                        -- the lines come one after another
					one(math.max(out, 1 - math.clamp((age - (i - 1) * 0.22) / 0.18, 0, 1)))
				end
			end, function()
				frame:Destroy()
				nextOne()
			end)
		end)
	end

	function self.worldDone(world, reward, onStart)
		local new = MapConfig.Worlds[world + 1]
		banner(string.format(T.worldDone, world), 62, {
			{ string.format(T.worldNext, new.id, new.name), CYAN, 34 }, { string.format(T.worldReward, short(reward), Config.Coins.world), GREEN, 34 },
		}, onStart)
	end
	function self.allDone(reward, onStart)
		banner(T.allDoneTitle, 48, { { T.allDone, CYAN, 34 }, { string.format(T.worldReward, short(reward), Config.Coins.world), GREEN, 34 } }, onStart)
	end

	function self.rebirth(count, onStart)
		local name = Config.title(count)
		banner(T.rebirthDone, 56, { { string.format(T.rebirthMulti, count + 1), GREEN, 34 }, { string.format(T.rebirthName, name.text), name.color, 34 } }, onStart)
	end
	-- prize: see BossFight; pet: the won pet or nil
	function self.boss(prize, pet, onStart)
		if prize.won then
			local lines = { { string.format(T.bossMoney, short(prize.money), prize.coins or 0), GREEN, 34 }, { string.format(T.bossPlace, prize.place, prize.count, prize.share), CYAN, 28 } }
			if pet then
				table.insert(lines, 2, { string.format(T.bossPet, pet.name), Config.Rarity[pet.rarity].color, 32 })
			end
			banner(T.bossWon, 58, lines, onStart)
		else
			self.shout(T.bossLost, string.format(T.bossMoney, short(prize.money), prize.coins or 0))
		end
	end
	function self.shout(text, hint)
		queue(function()
			local frame, scale = holder("Shout", "wide")
			local _, fade1 = letters(frame, "Title", text, 58, Color3.fromRGB(255, 110, 84), -24, 6)
			local _, fade2 = letters(frame, "Hint", hint, 30, WHITE, 30, 4)
			run(2.6, function(_, age)
				local out = math.clamp((age - 2.2) / 0.4, 0, 1)
				scale(0.4 + 0.6 * pop(age / 0.3) + math.sin(age * 9) * 0.015)
				frame.Position = UDim2.fromScale(0.5, phone and 0.62 or 0.3)
				fade1(out)
				fade2(out)
			end, function()
				frame:Destroy()
				nextOne()
			end)
		end)
	end

	local title = nil
	function self.quiet()                                       -- the name of the world leaves at once: the player needs the screen
		if title then
			title.age = math.max(title.age, 1.75)
		end
	end
	function self.worldTitle(world)
		if busy then
			return                                               -- something more important is on the screen
		end
		queue(function()
			local frame, scale = holder("WorldTitle", "wide")
			local _, fade1 = letters(frame, "Title", string.format(T.worldTitle, world.id), 30, CYAN, -34)
			local _, fade2 = letters(frame, "WorldName", world.name, 58, WHITE, 10, 5)
			local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = GOLD, AnchorPoint = MIDDLE, Position = UDim2.new(0.5, 0, 0.5, 50), Size = UDim2.fromOffset(0, 6) }, frame)
			Kit.corner(bar, 3)
			scale(1)
			title = run(2.2, function(_, age)
				local a = math.max(1 - math.clamp(age / 0.25, 0, 1), math.clamp((age - 1.75) / 0.45, 0, 1))
				frame.Position = UDim2.new(0.5, 0, phone and 0.46 or 0.3, (1 - ease(age / 0.4)) * 40)
				bar.Size = UDim2.fromOffset(340 * ease(age / 0.6), 6)
				bar.BackgroundTransparency = a
				fade1(a)
				fade2(a)
			end, function()
				title = nil
				frame:Destroy()
				nextOne()
			end)
		end)
	end

	function self.busy()
		return busy
	end

	function self.step(dt)
		for i = #moves, 1, -1 do
			local move = moves[i]
			if move.dead then
				table.remove(moves, i)
			else
				move.age = move.age + dt
				move.fn(math.min(1, move.age / move.time), math.min(move.age, move.time))
				if move.age >= move.time then
					table.remove(moves, i)
					if move.done then
						move.done()
					end
				end
			end
		end
	end

	Layout.bind(function(info)
		width, height, phone = info.width, info.height, info.phone
		low = phone and width > height
		size = info.phone and 0.78 or info.scale
		card = low and 0.64 or size
		wide = math.min(low and 0.64 or info.phone and 0.8 or info.scale, info.width / 880)       -- the longest line fits a phone held upright
	end)
	return self
end

return Show
