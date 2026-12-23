-- PlayClient: draws the game for this player and sends wishes to the server.
--   * wild pets and pets in the pens are models made here (PetModel); the server only moves invisible parts
--   * ropes, their flight and the camera that follows them are in Rope, fast running is in Sprint
--   * barriers between the worlds and boards with pets are in ZoneView
--   * the wheel of fortune is in WheelWindow, the lesson for new players in Tutorial, the music in Music
--   * the boss is in Boss, the pet beside every player and the titles in Company, fences, floors and fountains of the pens in Decor,
--     short sounds in Sfx; exchange, rebirth and decorations have their own windows, they open from the window of the pets
--   * animations: PetMoves (pets), PullUp (bars), Fx (small flying blocks), Show (big moments on the screen)
--   * on the edge of the spawn the player chooses a world; the button or a click with the rope shows the scale of the throw (Aim), the
--     next one throws the rope into this world; then clicks pull
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local PetMoves = require(Shop:WaitForChild("PetMoves"))
local Aim = require(Shop:WaitForChild("Aim"))
local Rope = require(Shop:WaitForChild("Rope"))
local PullUp = require(Shop:WaitForChild("PullUp"))
local Fx = require(Shop:WaitForChild("Fx"))
local Sfx = require(Shop:WaitForChild("Sfx"))
local Company = require(Shop:WaitForChild("Company"))
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))
local Play = Shop:WaitForChild("Play")
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Kit = require(Gui:WaitForChild("Kit"))
local Look = require(Gui:WaitForChild("Config"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))

local T = Config.Text
local short = NumberFormat.short
local player = Players.LocalPlayer

local SEE = 230                  -- studs from the camera where pets are drawn
local FORGET = 270

local gui = player:WaitForChild("PlayerGui")
gui:WaitForChild("GameWindows"):WaitForChild("Toast")
local hudGui = gui:WaitForChild("GameHud")

local place = Workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn")
local stage = Workspace:WaitForChild("CanyonPlay")
local wildFolder, lineFolder = stage:WaitForChild("Wild"), stage:WaitForChild("Lines")
local drawn = Instance.new("Folder")
drawn.Name = "PlayModels"
drawn.Parent = Workspace
Fx.start(drawn)
local show = require(Shop:WaitForChild("Show")).create(gui)
local startedAt = os.clock()
Sfx.start()
Kit.pressed = function() Sfx.play("click") end
for name, sound in pairs({ levelUp = "level", worldDone = "world", allDone = "world", rebirth = "world" }) do      -- big moments are heard too
	local first = show[name]
	show[name] = function(...)
		Sfx.play(sound)
		first(...)
	end
end

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

-- ------------------------------------------------------------------ names over pets

local function tag(model, pet, text, height)
	local root = model.PrimaryPart
	local board = make("BillboardGui", {
		Name = "Tag", Size = UDim2.fromScale(9, 2.6), StudsOffsetWorldSpace = Vector3.new(0, height + 1.7, 0), MaxDistance = 85, LightInfluence = 0,
		DistanceLowerLimit = 26,                                -- a name does not grow any more when the camera is close
		Adornee = root,
	}, model)
	local function line(name, value, color, y, h)
		local label = make("TextLabel", {
			Name = name, Text = value, TextColor3 = color, Font = Look.Font.Heavy, TextScaled = true, BackgroundTransparency = 1,
			Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, h),
		}, board)
		make("UIStroke", { Color = Look.Item.Outline, Thickness = 2 }, label)
		return label
	end
	line("PetName", pet.name, Config.petColor(pet), 0, 0.46)
	line("Info", text, Color3.new(1, 1, 1), 0.46, 0.36)
	return board
end

-- a drawn pet; PetMoves moves it. most: a taller one is made so small
local function newView(pet, cf, text, most)
	local model = PetModel.build(pet.index, nil, pet.shiny)
	if most and (model:GetAttribute("Height") or 0) > most then
		model:Destroy()
		model = PetModel.build(pet.index, most, pet.shiny)
	end
	local view = PetMoves.new(model, pet, cf)
	view.height, view.size = model:GetAttribute("Height") or 4, model:GetAttribute("Size")
	view.board = tag(model, pet, text, view.height)
	view.root.CFrame = cf
	model.Parent = drawn
	return view
end

local function rarityColors(pet)
	return { Config.petColor(pet), Color3.new(1, 1, 1), Config.petColor(pet) }
end

-- "!" over a pet that has bitten
local function surprise(view)
	local board = make("BillboardGui", {
		Name = "Surprise", Size = UDim2.fromScale(4, 4), StudsOffsetWorldSpace = Vector3.new(0, view.height + 2, 0), MaxDistance = 160, LightInfluence = 0, AlwaysOnTop = true,
		Adornee = view.root,
	}, view.model)
	local label = make("TextLabel", {
		Name = "Mark", Text = "!", TextColor3 = Color3.fromRGB(255, 214, 60), Font = Look.Font.Heavy, TextScaled = true, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
	}, board)
	local ink = make("UIStroke", { Color = Color3.fromRGB(150, 20, 30), Thickness = 4 }, label)
	Kit.tween(board, 0.3, { StudsOffsetWorldSpace = Vector3.new(0, view.height + 4, 0) }, Enum.EasingStyle.Back)
	task.delay(0.75, function()
		Kit.tween(label, 0.25, { TextTransparency = 1 })
		Kit.tween(ink, 0.25, { Transparency = 1 })
		task.wait(0.3)
		board:Destroy()
	end)
end

-- ------------------------------------------------------------------ wild pets and pets in the pens

local wildViews = {}             -- part of the server -> view
local rope = nil                 -- see Rope
local boss = nil                 -- see Boss
local fresh = setmetatable({}, { __mode = "k" })   -- pets that have come a moment ago
wildFolder.ChildAdded:Connect(function(part)
	fresh[part] = os.clock()
end)

local chest = Rope.chest

-- the server has taken a wild pet away: it was caught or it has just left
local function goodbye(view, eye)
	local owner = view.owner
	view.model.Tag:Destroy()
	if view.state == "hooked" and chest(owner) then
		rope.bring(view, owner)
		return
	end
	if (view.position - eye).Magnitude < 120 then
		Fx.puff(view.position, 3)
	end
	view.model:Destroy()
end

-- eye: the camera, focus: where the own rope is flying to, so that the pets are ready when the camera comes
local function drawWild(eye, focus, now, dt)
	local new = 0
	local mine = rope.hooked()
	for _, part in ipairs(wildFolder:GetChildren()) do
		local view = wildViews[part]
		if view and part:GetAttribute("State") ~= "hooked" and boss.covers(part.Position) then      -- small ones hide from the giant
			Fx.puff(view.position, 3)
			view.model:Destroy()
			wildViews[part], view = nil, nil
		end
		if view and view.pet.shiny ~= (part:GetAttribute("Shiny") or 0) then       -- a golden hour has turned it golden
			Fx.burst(view.position + Vector3.new(0, 2, 0), { Config.Shiny[1].color, Color3.new(1, 1, 1) }, 14, 13)
			view.model:Destroy()
			wildViews[part], view = nil, nil
		end
		local d = (part.Position - eye).Magnitude
		if focus then
			d = math.min(d, (part.Position - focus).Magnitude + 60)
		end
		if not view and d < SEE and new < 3 and not boss.covers(part.Position) then
			new = new + 1
			local pet = Config.Pets[part:GetAttribute("Pet")]
			if pet then
				pet = Config.variant(pet, part:GetAttribute("Shiny"))
				view = newView(pet, part.CFrame, string.format(T.petInfo, short(pet.power)))
				wildViews[part] = view
				if now - startedAt > 3 and now - (fresh[part] or 0) < 1 then
					PetMoves.act(view, "rise")
					Fx.puff(part.Position, 3)
				end
			end
		end
		if view and d < FORGET then
			local state = part:GetAttribute("State")
			if state ~= view.state then
				if state == "hooked" and view.state then
					PetMoves.act(view, "start")
					surprise(view)
					Fx.burst(view.position + Vector3.new(0, 2, 0), Color3.fromRGB(255, 214, 60), 8, 12)
				end
				view.state = state
			end
			view.board.Enabled = not mine or mine == view
			PetMoves.step(view, part.Position, part.CFrame.LookVector, now, dt, state, d)
		end
	end
	for part, view in pairs(wildViews) do
		if part.Parent ~= wildFolder then
			wildViews[part] = nil
			goodbye(view, eye)
		elseif (part.Position - eye).Magnitude >= FORGET and not (focus and (part.Position - focus).Magnitude < SEE) then
			wildViews[part] = nil
			view.model:Destroy()
		end
	end
end

-- "+$12" that flies up from a pet in the pen every second
local GAIN_COLOR = { Money = Color3.fromRGB(120, 255, 40), Strength = Color3.fromRGB(150, 196, 255) }
local function gain(view, owner)
	local g = view.gain
	if not g then
		local board = make("BillboardGui", { Name = "Gain", Size = UDim2.fromScale(5, 1.5), MaxDistance = 85, LightInfluence = 0, Adornee = view.root }, view.model)
		local label = make("TextLabel", {
			Name = "Label", Text = "", TextColor3 = GAIN_COLOR[view.pet.gives], Font = Look.Font.Heavy,
			TextScaled = true, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		}, board)
		g = { board = board, label = label, ink = make("UIStroke", { Color = Look.Colors.Ink, Thickness = 2 }, label) }
		view.gain = g
	end
	g.label.Text = (view.pet.gives == "Money" and "+$" or "+") .. short(view.pet.income * Config.boost(owner, view.pet.gives, Workspace:GetServerTimeNow()))
	local height = (view.model:GetAttribute("Height") or 4) * 0.6
	local x = (math.random() - 0.5) * 3
	g.board.StudsOffsetWorldSpace = Vector3.new(x, height, 0)
	g.label.TextTransparency, g.ink.Transparency = 0, 0
	Kit.tween(g.board, 0.9, { StudsOffsetWorldSpace = Vector3.new(x, height + 2.6, 0) })
	Kit.tween(g.label, 0.9, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Kit.tween(g.ink, 0.9, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

local penViews = {}              -- Folder in player.Pets -> view
local known = setmetatable({}, { __mode = "k" })   -- pets that already live in a pen; others fall from the sky when somebody sees it
local ownersAt = setmetatable({}, { __mode = "k" })
local places = {}                -- "pen_slot" -> { position, look }

local function penPlace(pen, slot)
	local key = pen .. "_" .. slot
	if places[key] == nil then
		local model = place.Pens:FindFirstChild("Pen" .. pen)
		local area = model and model:FindFirstChild("Area")
		if not area then
			return nil
		end
		local column, row = (slot - 1) % 6, math.floor((slot - 1) / 6)
		local side = area.Position.X > 0 and 1 or -1       -- the entrance looks to the middle, the first places are near it
		local size = area.Size
		places[key] = {
			position = Vector3.new(area.Position.X - side * (size.X / 2 - size.X / 12 * (column * 2 + 1)), area.Position.Y - size.Y / 2,
				area.Position.Z - size.Z / 2 + size.Z / 6 * (row * 2 + 1)),
			side = side,
		}
	end
	return places[key]
end

local function drawPens(eye, now, dt)
	local present = {}
	local me = chest(player)
	for _, owner in ipairs(Players:GetPlayers()) do
		local pen, pets = owner:GetAttribute("Pen"), owner:FindFirstChild("Pets")
		if pets and #pets:GetChildren() > 0 or pen then
			ownersAt[owner] = ownersAt[owner] or now
			if now - ownersAt[owner] < 6 then                     -- the old pets of a player who has just come
				for _, object in ipairs(pets and pets:GetChildren() or {}) do
					known[object] = true
				end
			end
		end
	end
	if eye.Z < 260 then
		for _, owner in ipairs(Players:GetPlayers()) do
			local pen, pets = owner:GetAttribute("Pen"), owner:FindFirstChild("Pets")
			local away = Company.petOf(owner)                    -- it runs beside its owner now
			if away and not penViews[away] then
				known[away] = true
			end
			for _, object in ipairs(pen and pets and pets:GetChildren() or {}) do
				local pet = object ~= away and Config.petByName[object.Name]
				local spot = pet and object:GetAttribute("Slot") and penPlace(pen, object:GetAttribute("Slot"))
				if spot then
					present[object] = true
					local view = penViews[object]
					if not view then
						view = newView(pet, CFrame.new(spot.position), Config.income(pet, short))
						view.nextWalk = 0
						view.goal = spot.position
						view.facing = Vector3.new(-spot.side, 0, 0)
						penViews[object] = view
						if not known[object] then
							known[object] = true
							PetMoves.act(view, "land", function()
								Fx.puff(view.position, 3.4)
								Fx.ring(view.position + Vector3.new(0, 0.4, 0), rarityColors(pet), 5, 12)
							end)
						end
					end
					local happy = owner == player and me and (view.position - me).Magnitude < 17
					if now >= (view.nextGain or 0) then
						view.nextGain = now + 1
						if view.shown and (view.position - eye).Magnitude < 85 then
							gain(view, owner)
						end
						if happy and not view.act and math.random() < 0.16 then
							PetMoves.act(view, "jump")
						end
						view.shown = true
					end
					if now >= view.nextWalk then               -- small walks around its own place
						view.nextWalk = now + 2 + math.random() * 5
						local goal = spot.position + Vector3.new((math.random() - 0.5) * 6, 0, (math.random() - 0.5) * 5)
						local way = goal - view.goal
						view.facing = way.Magnitude > 0.5 and way.Unit or view.facing
						view.goal = goal
						view.step = view.position
					end
					local way = view.goal - view.step
					local look = view.facing
					if happy then                                -- the owner is here: look at him
						local d = Vector3.new(me.X - view.position.X, 0, me.Z - view.position.Z)
						look = d.Magnitude > 1 and d.Unit or look
					elseif way.Magnitude > 0.05 then
						view.step = view.step + way.Unit * math.min(way.Magnitude, 3 * dt)
					end
					PetMoves.step(view, view.step, look, now, dt, nil, (view.position - eye).Magnitude, happy)
				end
			end
		end
	end
	for object, view in pairs(penViews) do
		if not present[object] then
			if object.Parent == nil and (view.position - eye).Magnitude < 120 then      -- sold
				Fx.puff(view.position, 3.4)
				Fx.burst(view.position + Vector3.new(0, 2, 0), { Color3.fromRGB(110, 255, 90), Color3.fromRGB(255, 214, 60) }, 10, 12)
			end
			view.model:Destroy()
			penViews[object] = nil
		end
	end
end

-- everybody is glad: pets of this player and wild pets around
local function party()
	local me = chest(player)
	for _, list in ipairs({ penViews, wildViews }) do
		for _, view in pairs(list) do
			if me and view.state ~= "hooked" and (view.position - me).Magnitude < 130 then
				task.delay(math.random() * 0.5, PetMoves.act, view, "joy")
			end
		end
	end
	if me then
		Fx.confetti(me + Vector3.new(0, 0, 0), 46, 16)
	end
end

-- ------------------------------------------------------------------ ropes

rope = Rope.create({ models = drawn, lines = lineFolder, view = function(part) return wildViews[part] end })
boss = require(Shop:WaitForChild("Boss")).create({
	stage = stage, models = drawn, items = Shop:WaitForChild("Items"), make = make, font = Look.Font.Heavy, ink = Look.Item.Outline, toast = Kit.toast,
	shout = function(title, text) show.shout(title, text) end,
})
local company = Company.create({ newView = newView, make = make, font = Look.Font.Heavy, ink = Look.Item.Outline })
local decor = require(Shop:WaitForChild("Decor")).create({ pens = place:WaitForChild("Pens"), models = drawn })

local function myLine()
	for _, part in ipairs(lineFolder:GetChildren()) do
		if part:GetAttribute("Owner") == player.UserId then
			return part
		end
	end
	return nil
end

-- the standard animation script of Roblox swings the hand when a StringValue "toolanim" appears in the Tool
local function swing(tool)
	make("StringValue", { Name = "toolanim", Value = "Slash" }, tool)
end

-- a player with a pet on the rope leans back and pulls with the arm
local pulling = {}               -- player -> { character, waist, arm }
local function drawPulling(now)
	local still = {}
	local list = {}                                         -- { player, jerk }: with a pet or with the boss on the rope
	for _, part in ipairs(lineFolder:GetChildren()) do
		if part:GetAttribute("State") == "reel" then
			table.insert(list, { Players:GetPlayerByUserId(part:GetAttribute("Owner") or 0), part:GetAttribute("Jerk") })
		end
	end
	for _, owner in ipairs(boss.pullers()) do
		table.insert(list, { owner, boss.jerk() })
	end
	for _, entry in ipairs(list) do
		local owner = entry[1]
		local character = owner and owner.Character
		if character then
			local p = pulling[owner]
			if not p or p.character ~= character then
				p = { character = character, waist = PullUp.joint(character, "UpperTorso", "Waist"), arm = PullUp.joint(character, "RightUpperArm", "RightShoulder") }
				pulling[owner] = p
			end
			still[owner] = true
			local jerk = entry[2] and 1 or 0
			local tug = math.max(0, math.sin(now * (jerk == 1 and 20 or 9)))
			if p.waist then
				p.waist.object.Transform = CFrame.Angles(jerk == 1 and -0.16 + tug * 0.08 or 0.12 + tug * 0.12, 0, 0)
			end
			if p.arm then
				p.arm.object.Transform = CFrame.Angles(1.45 + tug * 0.3, 0, 0)
			end
		end
	end
	for owner, p in pairs(pulling) do
		if not still[owner] then
			pulling[owner] = nil
			for _, joint in pairs({ p.waist, p.arm }) do
				joint.object.Transform = CFrame.new()
			end
		end
	end
end

-- ------------------------------------------------------------------ clicks and buttons

local bars, hud = nil, nil
local aim = nil                                           -- { from, world, tool } while the arrow runs, then { place, quality, till } too
local goal = nil                                          -- the chosen world
local function openWorld()
	return math.clamp(player:GetAttribute("World") or 1, 1, #MapConfig.Worlds)
end
player:GetAttributeChangedSignal("World"):Connect(function()     -- a new world is open: it is chosen at once
	goal = openWorld()
end)
local function choose(step)
	if not (aim or myLine()) then
		goal = ((goal or openWorld()) - 1 + step) % openWorld() + 1
	end
end
local function stopAim()
	aim = nil
end
local function throw()
	local now = os.clock()
	if not aim or aim.place or now - aim.from < 0.25 then      -- a double click is not a throw
		return
	end
	aim.place = Aim.at(now - aim.from)
	aim.quality, aim.till = Aim.quality(aim.place), now + 1.2
	swing(aim.tool)
	Sfx.play("throw")
	Play:FireServer("cast", aim.world, aim.quality)
	if aim.quality >= 1 then
		local hand = Rope.hand(player.Character)
		if hand then
			Fx.burst(hand + Vector3.new(0, 1, 0), { Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 226, 90) }, 14, 14)
		end
	end
end
-- the rope in the hands; when it is in the backpack, it is taken out
local function ropeTool()
	local name, character = player:GetAttribute("Rope"), player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = name and humanoid and character:FindFirstChild(name)
	if not tool then
		local backpack = player:FindFirstChildOfClass("Backpack")
		tool = name and humanoid and backpack and backpack:FindFirstChild(name)
		if tool then
			humanoid:EquipTool(tool)
		end
	end
	return tool
end
-- the boss, when he is here and this player stands at the edge
local function atBoss()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and Config.atEdge(root.Position) and not (myLine() or player:GetAttribute("Training")) and boss.info() or nil
end
local function tugBoss()
	local b = atBoss()
	if b and b.state == "fight" and not b.jerk then
		ropeTool()
		Sfx.play("pull", 1, 0.8 + math.random() * 0.25)
		Play:FireServer("boss")
	end
end
local function startAim()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local pets = player:FindFirstChild("Pets")
	if aim or myLine() or player:GetAttribute("Training") then
		return
	elseif atBoss() then
		tugBoss()
	elseif not (root and Config.atEdge(root.Position)) then
		Kit.toast(T.notHere)
	elseif pets and #pets:GetChildren() >= Config.PenPlaces then
		Kit.toast(T.penFull)
	else
		local tool = ropeTool()
		if tool then
			aim = { from = os.clock(), world = math.min(goal or openWorld(), openWorld()), tool = tool }
			show.quiet()
		end
	end
end
local function checkAim(now, atEdge)                      -- the rope is not in the hands any more, or it is thrown
	if aim and (not aim.till and atBoss() or aim.till and now > aim.till or not aim.till and (aim.tool.Parent ~= player.Character and now - aim.from > 0.5 or not atEdge or myLine())) then
		aim = nil
	end
end
local function tug()                                      -- one click while a pet is on the rope
	hud.tap()
	Sfx.play("pull", 1, 0.9 + math.random() * 0.25)
	Play:FireServer("tap")
end
local function pull()
	if player:GetAttribute("Training") then
		bars.tap()
		Play:FireServer("rep")
	else
		tug()
	end
end
bars = PullUp.create({ hud = hudGui, models = drawn, show = show, pull = pull })
hud = require(Shop:WaitForChild("PlayHud")).create(hudGui, {
	pull = pull,
	cancel = function() Play:FireServer("cancel") end,
	throw = throw,
	aim = startAim,
	choose = choose,
	stopAim = stopAim,
	leave = function() Play:FireServer("off") end,
	home = function() Play:FireServer("home") end,
	go = function() Play:FireServer("go") end,
	boss = tugBoss,
})

-- the big buttons, the windows behind them and texts next to the numbers
local windowsGui = gui:WaitForChild("GameWindows")
local indexWindow = require(Shop:WaitForChild("IndexWindow")).create(windowsGui)
local tradeWindow = require(Shop:WaitForChild("TradeWindow")).create(windowsGui)
local rebirthWindow = require(Shop:WaitForChild("RebirthWindow")).create(windowsGui)
local decorWindow = require(Shop:WaitForChild("DecorWindow")).create(windowsGui, function(_, bought)
	if bought then
		Sfx.play("buy")
	end
end)
local awayWindow = require(Shop:WaitForChild("AwayWindow")).create(windowsGui, function()
	Sfx.play("money")
end)
local following = false
local petsWindow = require(Shop:WaitForChild("PetsWindow")).create(windowsGui, {
	trade = tradeWindow.open, decor = decorWindow.open, rebirth = rebirthWindow.open,
	follow = function(object)
		if following then
			return
		end
		following = true
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer("follow", object)
		end)
		following = false
		if ok and done then
			Sfx.play("click")
			Kit.toast(string.format(info == "on" and T.followOn or T.followOff, object.Name))
		end
	end,
})
local dailyWindow, wheelWindow = nil, nil
local coinWindow = require(Shop:WaitForChild("CoinWindow")).create(windowsGui, function()
	Sfx.play("buy")
end)
local codeWindow = require(Shop:WaitForChild("CodeWindow")).create(windowsGui, function()
	Sfx.play("rare")
	local me = chest(player)
	if me then
		Fx.confetti(me, 30, 9)
	end
end)
local seasonWindow = nil
local robuxWindow = require(Shop:WaitForChild("RobuxWindow")).create(windowsGui)
local side = require(Shop:WaitForChild("SideButtons")).start(hudGui, {
	shop = function() Play:FireServer("shop") end,
	index = indexWindow.toggle,
	pets = petsWindow.toggle,
	daily = function() dailyWindow.toggle() end,
	robux = robuxWindow.toggle,
	wheel = function() wheelWindow.toggle() end,
	season = function() seasonWindow.toggle() end,
})
seasonWindow = require(Shop:WaitForChild("SeasonWindow")).create(windowsGui, {
	ready = side.setSeason, coins = coinWindow.open, code = codeWindow.open,
	level = function(level)
		Sfx.play("level")
		task.delay(show.busy() and 2.5 or 0, function() Kit.toast(string.format(T.seasonUp, level)) end)      -- after the picture of the caught pet
	end,
	taken = function()
		Sfx.play("money")
	end,
})
wheelWindow = require(Shop:WaitForChild("WheelWindow")).create(windowsGui, {
	button = side.setWheel,
	ready = function() Kit.toast(T.wheelReady) end,
	tick = function() Sfx.play("tick") end,
	spun = function()
		Sfx.play("rare")
		local me = chest(player)
		if me then
			Fx.confetti(me, 24, 9)
		end
	end,
})
dailyWindow = require(Shop:WaitForChild("DailyWindow")).create(windowsGui, {
	button = side.setDaily,
	ready = function() Kit.toast(T.dailyReady) end,
	taken = function(info)
		Sfx.play("money")
		Kit.toast(string.format(T.dailySum, short(info.money or 0), Config.Coins.daily))
	end,
})
local StatsPanel = require(Gui:WaitForChild("Components"):WaitForChild("StatsPanel"))
StatsPanel.setPlus("Strength", function() Play:FireServer("gym") end)
StatsPanel.setPlus("Money", robuxWindow.open)

-- "x2 14:59" while a bonus of the wheel works
local function boostText(stat)
	local left = (player:GetAttribute("Boost" .. stat) or 0) - Workspace:GetServerTimeNow()
	return left > 0 and string.format("x2 %d:%02d", math.floor(left / 60), math.floor(left % 60)) or nil
end
local shownBoost = nil
local function showRope()                                 -- the rope adds its power to the strength
	local rope = Config.find(player:GetAttribute("Rope"))
	local extra = rope and string.format(T.ropeExtra, short(rope.power)) or ""
	local boost = boostText("Strength")
	StatsPanel.setExtra("Strength", boost and extra .. " " .. boost or extra)
	boost = boostText("Money")
	if boost ~= shownBoost then                            -- the text of the last gain is not touched otherwise
		shownBoost = boost
		StatsPanel.setExtra("Money", boost)
	end
	side.setBoost(boost or player:GetAttribute("PassMoney") and T.boost)
end
task.spawn(function()
	while true do
		showRope()
		task.wait(1)
	end
end)
local function showAlert()                                -- is there money for something new
	local money, gear = player:GetAttribute("Money") or 0, player:GetAttribute("Gear")
	for _, list in pairs(Config.Goods) do
		for _, item in ipairs(list) do
			if item.price > 0 and item.price <= money and not Config.has(gear, item.name) then
				side.setAlert(true)
				return
			end
		end
	end
	side.setAlert(false)
end
player:GetAttributeChangedSignal("Rope"):Connect(showRope)
player:GetAttributeChangedSignal("Money"):Connect(showAlert)
player:GetAttributeChangedSignal("Gear"):Connect(showAlert)
for _, name in ipairs({ "BoostMoney", "BoostStrength", "PassMoney" }) do
	player:GetAttributeChangedSignal(name):Connect(showRope)
end
showAlert()
player:GetAttributeChangedSignal("Training"):Connect(function()
	side.setTraining(player:GetAttribute("Training") ~= nil)
end)
-- sounds of things that are bought and sold
for _, name in ipairs({ "Gear", "Bars" }) do
	local before = player:GetAttribute(name)
	player:GetAttributeChangedSignal(name):Connect(function()
		local new = player:GetAttribute(name)
		if before and new and #new > #before then
			Sfx.play("buy")
		end
		before = new
	end)
end
task.spawn(function()
	player:WaitForChild("Pets").ChildRemoved:Connect(function()
		if not tradeWindow.isOpen then
			Sfx.play("money")
		end
	end)
end)

local rebirths = player:GetAttribute("Rebirths")
player:GetAttributeChangedSignal("Rebirths"):Connect(function()
	local before = rebirths
	rebirths = player:GetAttribute("Rebirths")
	if before and rebirths and rebirths > before then
		show.rebirth(rebirths, party)
	end
end)
rebirthWindow.onReady = side.setPets
side.setPets((player:GetAttribute("World") or 1) > #Config.Quests)

-- what the pets have earned in the meantime: shown when the progress is loaded and the first pictures are there
task.spawn(function()
	while player:GetAttribute("WheelNext") == nil do
		task.wait(0.5)
	end
	task.wait(1.5)
	awayWindow.greet()
end)

require(Shop:WaitForChild("Music")).start()
local tutorial = require(Shop:WaitForChild("Tutorial")).create({
	hud = hudGui, models = drawn, point = side.pointWheel,
	done = function(money)
		Kit.toast(string.format(T.tutorDone, short(money)))
		local me = chest(player)
		if me then
			Fx.confetti(me, 40, 10)
		end
	end,
})

local zoneView = nil
task.spawn(function()
	zoneView = require(Shop:WaitForChild("ZoneView")).create(gui)
end)

local function use(tool)
	local item = Config.find(tool.Name)
	if player:GetAttribute("Training") or not (item and item.kind == "rope") then
		return
	end
	local line = myLine()
	if atBoss() then
		return                                                -- InputBegan has seen this click already
	elseif aim and not line then
		throw()
	elseif not line then
		startAim()
	elseif line:GetAttribute("State") == "reel" then
		tug()
	end
end

local watched = setmetatable({}, { __mode = "k" })
local function watch(character)
	local function tool(child)
		if child:IsA("Tool") and not watched[child] then
			watched[child] = true
			child.Activated:Connect(function()
				use(child)
			end)
		end
	end
	character.ChildAdded:Connect(tool)
	for _, child in ipairs(character:GetChildren()) do
		tool(child)
	end
end
player.CharacterAdded:Connect(watch)
if player.Character then
	watch(player.Character)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	local training = player:GetAttribute("Training")
	local press = input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	if training and (press or input.KeyCode == Enum.KeyCode.E) then
		pull()
	elseif press and atBoss() then
		tugBoss()
	elseif input.KeyCode == Enum.KeyCode.E and myLine() then
		tug()
	elseif input.KeyCode == Enum.KeyCode.E and aim then
		throw()
	elseif input.KeyCode == Enum.KeyCode.E then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and Config.atEdge(root.Position) then
			startAim()
		end
	end
end)
UserInputService.JumpRequest:Connect(function()
	if player:GetAttribute("Training") then
		Play:FireServer("off")
	end
end)

-- a bar is bought by standing on its yellow pad; the sign behind it shows the price, "!" over it: there is enough money
local pads = {}                                           -- { index, position, mark }
for i = 1, #Config.Bars do
	task.spawn(function()                                 -- a far bar may be not loaded yet
		local bar = place:WaitForChild("Gym"):WaitForChild("Bar" .. i)
		local spot = bar:WaitForChild("Spot")
		local prompt, sign, alert = spot:WaitForChild("Train"), bar:WaitForChild("Sign"), bar:WaitForChild("Mark"):WaitForChild("Alert")
		local plate, rim = bar:WaitForChild("Pad"):WaitForChild("Plate"), bar.Pad:WaitForChild("Rim")
		local info = Config.Bars[i]
		local function write(name, text, color)
			for _, gui in ipairs(sign:WaitForChild(name):GetChildren()) do
				local label = gui:FindFirstChildOfClass("TextLabel")
				if label then
					label.Text = text
					label.TextColor3 = color or label.TextColor3
				end
			end
		end
		local function price()
			local own = Config.has(player:GetAttribute("Bars"), i)
			prompt.ActionText = own and T.barTrain or string.format(T.barBuy, short(info.price))
			prompt.HoldDuration = own and 0 or 0.6
			write("Price", own and T.barMine or "$" .. short(info.price), own and Color3.fromRGB(140, 255, 60) or Color3.new(1, 1, 1))
			plate.Color = own and Color3.fromRGB(96, 206, 92) or Color3.fromRGB(255, 206, 40)
			rim.Color = own and Color3.fromRGB(36, 128, 62) or Color3.fromRGB(150, 72, 232)
			alert.Enabled = not own and (player:GetAttribute("Money") or 0) >= info.price
		end
		price()
		player:GetAttributeChangedSignal("Bars"):Connect(price)
		player:GetAttributeChangedSignal("Money"):Connect(price)
		prompt.Triggered:Connect(function()
			Play:FireServer("bar", i)
		end)
		player:GetAttributeChangedSignal("Training"):Connect(function()
			prompt.Enabled = player:GetAttribute("Training") == nil
		end)
		table.insert(pads, { index = i, position = plate.Position, alert = alert })
	end)
end

local onPad = nil
local function checkPads(root)                            -- one wish for every step on a pad
	local now = nil
	for _, pad in ipairs(root and not player:GetAttribute("Training") and pads or {}) do
		local d = root.Position - pad.position
		if d.X * d.X + d.Z * d.Z <= Config.BarPad.radius * Config.BarPad.radius and math.abs(d.Y) < 8 then
			now = pad.alert.Enabled and pad.index or -pad.index   -- enough money now: once more
		end
	end
	if now ~= onPad then
		onPad = now
		if now and not Config.has(player:GetAttribute("Bars"), math.abs(now)) then
			Play:FireServer("bar", math.abs(now))
		end
	end
end
local function shakeMarks(now)
	for _, pad in ipairs(pads) do
		if pad.alert.Enabled then
			pad.alert.StudsOffsetWorldSpace = Vector3.new(0, 3 + math.abs(math.sin(now * 3.2)) * 1.4, 0)
		end
	end
end

-- ------------------------------------------------------------------ messages of the server

local kinds = {}                 -- kinds that this player had before the last catch
local function readAlbum()
	for name in string.gmatch(player:GetAttribute("Album") or "", "[^|]+") do
		kinds[name] = true
	end
end
readAlbum()
player:GetAttributeChangedSignal("Album"):Connect(function()
	task.delay(1, readAlbum)
end)

-- big moments on the screen
local events = {
	caught = function(index, shiny)
		local pet = Config.variant(Config.Pets[index], shiny)
		Sfx.play((pet.rarity == 4 or pet.shiny > 0) and "legend" or pet.rarity > 1 and "rare" or "caught")
		show.caught(pet, not kinds[pet.kind])
		kinds[pet.kind] = true
		if pet.shiny > 0 then
			company.party(player)
		end
	end,
	finished = function(world)
		local reward = Config.Quests[world].reward
		if Config.Quests[world + 1] then
			show.worldDone(world, reward, party)
		else
			show.allDone(reward, party)
		end
	end,
	barBought = function(index)
		Kit.toast(string.format(T.barBought, Config.Bars[index].name))
		local me = chest(player)
		if me then
			Fx.confetti(me, 30, 9)
			Fx.ring(me - Vector3.new(0, 3.4, 0), { Color3.fromRGB(255, 206, 40), Color3.fromRGB(176, 110, 255) }, 8, 20)
		end
	end,
}
function events.paid()                                    -- something is bought for Robux
	Sfx.play("buy")
	Kit.toast(T.robuxThanks)
end
function events.shiny(name, index, shiny)                 -- somebody has caught a rainbow pet
	if name ~= player.DisplayName then
		Kit.toast(string.format(T.shinyNews, name, Config.variant(Config.Pets[index], shiny).name))
	end
end
function events.rush(name, times)
	Sfx.play("rare")
	Kit.toast(string.format(T.rushNews, name, times))
end
function events.friend(name)
	Kit.toast(string.format(T.friendCame, name, Config.Friends.bonus * 100))
	Sfx.play("bell")
end
function events.bossPrize(prize)
	Sfx.play(prize.won and "legend" or "money")
	show.boss(prize, prize.pet and Config.Pets[prize.pet], party)
end
function events.trade(state)
	tradeWindow.state(state)
end
function events.tradeAsk(from)
	Sfx.play("bell")
	tradeWindow.asked(from)
end
function events.tradeEnd(why)
	if why == "done" then
		Sfx.play("rare")
		company.party(player)
	end
	tradeWindow.finished(why)
end
function events.tradeRefused(from)
	tradeWindow.refused(from)
end
function events.snapped()
	Sfx.play("snap")
	Kit.toast(T.snapped)
end
local messages = {
	locked = function(world) return string.format(T.locked, world) end,
	tooStrong = function(index, pullNow, need) return string.format(T.tooStrong, Config.Pets[index].name, short(need), short(pullNow)) end,
	escaped = function(index) return index and string.format(T.escaped, Config.Pets[index].name) or T.noBite end,
	noBite = function() return T.noBite end,
	penFull = function() return T.penFull end,
	notHere = function() return T.notHere end,
	barMoney = function(index)
		local bar = Config.Bars[index]
		return string.format(T.barMoney, short(math.max(1, bar.price - (player:GetAttribute("Money") or 0))), bar.name)
	end,
}
Play.OnClientEvent:Connect(function(name, ...)
	if events[name] then
		events[name](...)
	elseif messages[name] then
		local text = messages[name](...)
		if text then
			Kit.toast(text)
		end
	end
end)

-- ------------------------------------------------------------------ every frame

-- the name of a world when the rope comes there
local lastWorld, worldSince, titled = nil, 0, {}
local function showWorld(here, now)
	if here ~= lastWorld then
		lastWorld, worldSince = here, now
	end
	local world = MapConfig.Worlds[here]
	if world and now - worldSince > 0.2 and here <= (player:GetAttribute("World") or 1) then
		if now - (titled[here] or -1000) < 300 then
			titled[here] = now                              -- not again while the player throws there
		elseif not (aim or show.busy()) then
			titled[here] = now
			show.worldTitle(world)
		end
	end
end

local waitedLine, waitedState, waitedFrom = nil, nil, 0
local landed = nil                                        -- the line whose bait has been heard
local function showHud(now)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local part = myLine()
	local line = nil
	local state = part and part:GetAttribute("State")
	if part ~= waitedLine or state ~= waitedState then         -- the seconds of this state
		waitedLine, waitedState, waitedFrom = part, state, now
		if state == "reel" then
			Sfx.play("bite")
			Sfx.play("bell")
		end
	end
	if part and state == "wait" and landed ~= part and now - waitedFrom >= (part:GetAttribute("Flight") or 0) then
		landed = part
		Sfx.play("land")
	end
	if part then
		line = {
			state = state, world = part:GetAttribute("World") or 1, glade = part:GetAttribute("Glade") or 1, flight = part:GetAttribute("Flight") or 0, pet = part:GetAttribute("Pet"), bait = part:GetAttribute("Bait"), guests = part:GetAttribute("Guests") or 0,
			length = part:GetAttribute("Length") or 0, max = part:GetAttribute("Max") or 1, jerk = part:GetAttribute("Jerk") == true, waited = now - waitedFrom,
			id = part, tension = part:GetAttribute("Tension") or Config.Tug.start, low = part:GetAttribute("Low") or 0.4, high = part:GetAttribute("High") or 0.7,
			quality = part:GetAttribute("Quality") or 0, strain = part:GetAttribute("Strain") or 0, mood = part:GetAttribute("Mood") or "good",
		}
	end
	local atEdge = root ~= nil and Config.atEdge(root.Position)
	-- in the middle of the flight comes the name of the world
	showWorld(line and (state ~= "wait" or line.waited > line.flight * 0.35) and line.world or 0, now)
	local view = line and line.world or rope.watching() and player:GetAttribute("ViewWorld") or nil
	if view ~= player:GetAttribute("ViewWorld") then
		player:SetAttribute("ViewWorld", view)               -- only on this client: see Graphics
	end
	checkAim(now, atEdge)
	checkPads(root)
	tutorial.show({ root = root, atEdge = atEdge, line = state, aim = aim ~= nil, training = player:GetAttribute("Training") ~= nil })
	hud.show({
		place = atEdge and "edge" or "base", goal = math.min(goal or openWorld(), openWorld()), strength = player:GetAttribute("Strength") or 0,
		world = player:GetAttribute("World") or 1, quest = player:GetAttribute("Quest") or 0, training = player:GetAttribute("Training"),
		line = line, aim = aim, now = now, boss = boss.info(),
	})
end

local sprint = require(Shop:WaitForChild("Sprint")).create(hudGui)
local hudAt = 0
local eye = Vector3.zero
RunService.Stepped:Connect(function()                      -- after the animations, so that the arms stay on the bar
	local now = os.clock()
	bars.pose(now, eye)
	drawPulling(now)
	rope.pose()
end)
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	if player:GetAttribute("Training") or myLine() then
		sprint.narrow()                                    -- before somebody else takes the camera
	end
	bars.frame(now, dt)
	local camera = Workspace.CurrentCamera
	eye = camera and camera.CFrame.Position or Vector3.zero
	drawWild(eye, rope.focus(), now, dt)
	drawPens(eye, now, dt)
	company.step(eye, now, dt)
	decor.step(eye, now)
	boss.step(eye, now, dt)
	rope.step(now, dt, aim ~= nil, aim ~= nil and aim.place ~= nil)
	sprint.step(dt, now)
	shakeMarks(now)
	Fx.step(dt)
	show.step(dt)
	hud.step(dt, now)
	side.shake(now)
	wheelWindow.step(now)
	tutorial.step(now)
	if now >= hudAt then
		hudAt = now + 0.1
		showHud(now)
		if zoneView then
			zoneView.step(eye)
		end
	end
end)
