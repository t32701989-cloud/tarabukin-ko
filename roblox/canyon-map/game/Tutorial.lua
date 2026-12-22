-- Tutorial: shows a new player the whole game once: a bar, training, a throw, the first pet, the pen, a new rope or bait, the
-- wheel. A card says what to do now, shining arrows run over the ground to the place, a big arrow hangs over it. Nothing is
-- blocked: the player may do anything else, the card waits. The server says who needs it (the attribute Tutor), saves it and
-- gives the reward (PlayerData.endTutor).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local SettingsStore = require(Gui.Controllers:WaitForChild("SettingsStore"))

local T, P = Config.Text, Look.Paint
local YELLOW, ORANGE = Color3.fromRGB(255, 214, 40), Color3.fromRGB(255, 132, 32)
local GAP, MARKS = 5, 12                                    -- studs between the arrows on the ground, how many
local FAR = CFrame.new(0, -500, 0)

local Tutorial = {}

local function flatDistance(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- o: hud = the ScreenGui, models = folder for the arrows, point(on) lets the button of the wheel blink, done(money)
function Tutorial.create(o)
	local player = Players.LocalPlayer
	local place = Workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn")

	-- ---------------------------------------------------------------- the card
	local holder = Kit.make("Frame", { Name = "Tutorial", BackgroundTransparency = 1, Visible = false }, o.hud)
	local scale = Kit.make("UIScale", {}, holder)
	local box = Kit.box(holder, { Name = "Card", BackgroundColor3 = Color3.fromRGB(22, 26, 64), BackgroundTransparency = 0.12, Size = UDim2.fromScale(1, 1) }, 4, 9)
	local icon = Icons.new("target", 36, box, nil, 3)
	icon.AnchorPoint, icon.Position = Vector2.new(0, 0.5), UDim2.new(0, 11, 0.5, 0)
	local title = ItemStyle.text(box, { Name = "Title", Text = "", TextSize = 13, TextColor3 = YELLOW, Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -170, 0, 16) }, 2)
	local text = ItemStyle.text(box, {
		Name = "Text", Text = "", TextSize = 16, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Position = UDim2.fromOffset(58, 22), Size = UDim2.new(1, -66, 0, 42),
	}, 2.5)
	local asking = false
	local function finish(what)
		if asking then
			return
		end
		asking = true
		task.spawn(function()
			local ok, done, info = pcall(function()
				return Shop.Action:InvokeServer("tutor", what)
			end)
			if ok and done and info.money > 0 then
				o.done(info.money)
			elseif not (ok and done) then
				task.wait(2)                                     -- the server is busy: once more a little later
			end
			asking = false
		end)
	end
	local skip = Kit.button(holder, {
		name = "Skip", text = T.tutorSkip, textSize = 12, paint = P.Red, holder = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.fromOffset(104, 40), ZIndex = 3 },
		onClick = function() finish("skip") end,
	})

	-- ---------------------------------------------------------------- arrows in the world
	local folder = nil
	local marks, big = {}, {}
	local function part(size, color)
		local q = Instance.new("Part")
		q.Name = "TutorArrow"
		q.Anchored, q.CanCollide, q.CanTouch, q.CanQuery, q.CastShadow = true, false, false, false, false
		q.Material = Enum.Material.Neon
		q.Size, q.Color, q.CFrame = size, color, FAR
		q.Parent = folder
		return q
	end
	local function build()
		folder = Instance.new("Folder")
		folder.Name = "Tutorial"
		folder.Parent = o.models
		for i = 1, MARKS do
			local color = YELLOW:Lerp(ORANGE, i % 2 * 0.6)
			marks[i] = { part(Vector3.new(0.7, 0.2, 2.2), color), part(Vector3.new(0.7, 0.2, 2.2), color) }
		end
		-- the arrow over the place looks down
		big = {
			{ part(Vector3.new(1.5, 3.4, 1.5), YELLOW), CFrame.new(0, 3.5, 0) },
			{ part(Vector3.new(1.5, 3.6, 1.5), YELLOW), CFrame.new(-1.05, 1.15, 0) * CFrame.Angles(0, 0, math.rad(45)) },
			{ part(Vector3.new(1.5, 3.6, 1.5), YELLOW), CFrame.new(1.05, 1.15, 0) * CFrame.Angles(0, 0, math.rad(-45)) },
		}
	end
	local function hide()
		for _, m in ipairs(marks) do
			m[1].CFrame, m[2].CFrame = FAR, FAR
		end
		for _, b in ipairs(big) do
			b[1].CFrame = FAR
		end
	end

	-- ---------------------------------------------------------------- the steps
	local function attribute(name, default)
		return player:GetAttribute(name) or default
	end
	local function part3(...)                                    -- a part of the spawn that may be not loaded yet
		local at = place
		for _, name in ipairs({ ... }) do
			at = at and at:FindFirstChild(name)
		end
		return at and at.Position
	end
	local function caught()
		return attribute("Album", "|") ~= "|"
	end
	local function things()
		return #string.split(attribute("Gear", ""), "|")
	end
	local function pen()
		local area = part3("Pens", "Pen" .. attribute("Pen", 0), "Area")
		return area and area + Vector3.new(area.X > 0 and -50 or 50, 0, 0)
	end
	local function bar()
		return "Bar" .. (Config.bestBar(attribute("Bars", "")) or 1)
	end
	local EDGE = Config.Edge.spot
	-- done(s): this step is behind the player; show(s) returns the text and the place for the arrows.
	-- s = { root, atEdge, line = state of the own rope, aim, training }
	local steps = {
		{
			done = function() return attribute("Bars", "") ~= "" end,
			show = function() return T.tutorBar, part3("Gym", "Bar1", "Pad", "Plate") end,
		},
		{
			done = function() return attribute("Strength", 0) >= Config.Tutor.strength or caught() end,
			show = function(s)
				if s.training then
					return string.format(T.tutorPull, attribute("Strength", 0), Config.Tutor.strength)
				end
				return T.tutorTrain, part3("Gym", bar(), "Spot")
			end,
		},
		{
			done = function(s) return s.line == "reel" or caught() end,
			show = function(s)
				if s.training then
					return T.tutorGetOff
				elseif s.line then
					return T.tutorWait
				elseif s.aim then
					return T.tutorAim
				elseif s.atEdge then
					return T.tutorThrow
				end
				return T.tutorEdge, EDGE
			end,
		},
		{
			done = caught,
			show = function(s)
				if s.line == "reel" then
					return T.tutorReel
				elseif s.line then
					return T.tutorWait
				elseif s.aim then
					return T.tutorAim
				elseif s.atEdge then
					return T.tutorThrow
				end
				return T.tutorEdge, EDGE
			end,
		},
		{
			done = function(s)
				local at = pen()
				return things() > 2 or at ~= nil and s.root ~= nil and flatDistance(s.root.Position, at) < 30
			end,
			show = function() return T.tutorHome, pen() end,
		},
		{
			done = function() return things() > 2 end,
			show = function()
				local cheapest = math.min(Config.Goods.rope[2].price, Config.Goods.bait[2].price)
				local missing = cheapest - attribute("Money", 0)
				if missing > 0 then
					return string.format(T.tutorSave, NumberFormat.short(missing))
				end
				return T.tutorShop, part3("Shops", "RopeShop", "Zone")
			end,
		},
		{
			done = function() return attribute("WheelNext", 0) > 0 end,
			show = function() return T.tutorWheel, nil, true end,
		},
	}

	local self = {}
	local step, target, pointing, beside = 1, nil, false, false

	-- ten times a second, s: see steps
	function self.show(s)
		local on = player:GetAttribute("Tutor") == true
		holder:SetAttribute("Step", on and step or nil)
		if not on then
			if holder.Visible then
				holder.Visible = false
				o.point(false)
				pointing = false
			end
			if folder then
				folder:Destroy()
				folder, target, marks, big = nil, nil, {}, {}
			end
			return
		end
		local before = step
		while steps[step] and steps[step].done(s) do
			step = step + 1
		end
		if not steps[step] then
			step = #steps
			finish("done")
		end
		local words, at, point = steps[step].show(s)
		target = at
		title.Text = string.format(T.tutorTitle, step, #steps)
		text.Text = words
		if s.training ~= beside then                           -- on an upright phone the big button for training stands here
			beside = s.training
			self.place()
		end
		if point ~= pointing then
			pointing = point == true
			o.point(pointing)
		end
		holder.Visible = SettingsStore.get("showInterface")
		if not folder then
			build()
		end
		if before ~= step then                                   -- the card jumps when something new begins
			scale.Scale = self.base * 1.12
			Kit.tween(scale, 0.35, { Scale = self.base }, Enum.EasingStyle.Back)
		end
	end

	-- every frame: the arrows run
	function self.step(now)
		if not folder then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (root and target) then
			hide()
			return
		end
		local from = root.Position - Vector3.new(0, 2.6, 0)
		local way = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
		local far = way.Magnitude
		local dir = far > 0.1 and way / far or Vector3.new(0, 0, 1)
		for i, m in ipairs(marks) do
			local d = (i - 1 + now * 1.6 % 1) * GAP + 4
			if d < far - 3 then
				local at = CFrame.lookAt(from + dir * d, from + dir * (d + 1))
				m[1].CFrame = at * CFrame.new(-0.62, 0, 0) * CFrame.Angles(0, math.rad(-45), 0)
				m[2].CFrame = at * CFrame.new(0.62, 0, 0) * CFrame.Angles(0, math.rad(45), 0)
			else
				m[1].CFrame, m[2].CFrame = FAR, FAR
			end
		end
		local over = CFrame.new(target.X, from.Y + 8 + math.sin(now * 4) * 0.9, target.Z) * CFrame.Angles(0, now * 1.5, 0)
		for _, b in ipairs(big) do
			b[1].CFrame = over * b[2]
		end
	end

	self.base = 1
	function self.place()
		local info = Layout.get()
		local phone = info.phone
		self.base = info.scale * (phone and 0.86 or 1)
		scale.Scale = self.base
		holder.AnchorPoint = Vector2.new(0.5, phone and 1 or 0)
		local width = math.min(phone and not info.narrow and 380 or 470, info.width / self.base - 20)
		local aside = 0
		if phone and info.narrow and beside then
			local slim = info.width * 0.63 / self.base
			aside = (slim - width) / 2 * self.base
			width = slim
		end
		holder.Size = UDim2.fromOffset(width, 70)
		skip.holder.Size = UDim2.fromOffset(104, info.touch and 48 or 40)
		skip.holder.Position = UDim2.new(1, -6, 0, info.touch and -5 or 0)
		if not phone then
			holder.Position = UDim2.new(0.5, 0, 0, math.floor(80 * info.scale))
		elseif info.narrow then
			holder.Position = UDim2.new(0.5, aside, 1, -math.floor(238 * info.hud / 0.62))
		else
			holder.Position = UDim2.new(0.5, 0, 1, -math.floor(112 * info.hud))
		end
	end
	Layout.bind(self.place)
	return self
end

return Tutorial
