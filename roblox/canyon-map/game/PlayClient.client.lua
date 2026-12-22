-- PlayClient: draws the game for this player and sends wishes to the server.
--   * wild pets and pets in the pens are models made here (PetModel); the server only moves invisible parts
--   * the rope is a chain of thin parts between the hand and the bait or the pet
--   * barriers between the worlds and boards with pets are in ZoneView
--   * clicks with the rope throw the bait and pull, clicks with a weapon hit
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))
local Items = Shop:WaitForChild("Items")
local Play = Shop:WaitForChild("Play")
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Kit = require(Gui:WaitForChild("Kit"))
local Look = require(Gui:WaitForChild("Config"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))

local T = Config.Text
local short = NumberFormat.short
local player = Players.LocalPlayer
local mouse = player:GetMouse()

local SEE = 230                  -- studs from the camera where pets are drawn
local FORGET = 270
local LINKS = 12                 -- parts of one rope

local gui = player:WaitForChild("PlayerGui")
gui:WaitForChild("GameWindows"):WaitForChild("Toast")
local hudGui = gui:WaitForChild("GameHud")

local place = Workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn")
local stage = Workspace:WaitForChild("CanyonPlay")
local wildFolder, lineFolder = stage:WaitForChild("Wild"), stage:WaitForChild("Lines")
local drawn = Instance.new("Folder")
drawn.Name = "PlayModels"
drawn.Parent = Workspace

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function solid(props, parent)
	props.Anchored, props.CanCollide, props.CanTouch, props.CanQuery, props.CastShadow = true, false, false, false, false
	props.Material = props.Material or Enum.Material.SmoothPlastic
	return make("Part", props, parent)
end

-- ------------------------------------------------------------------ names over pets

local function tag(model, pet, text, height)
	local root = model.PrimaryPart
	local board = make("BillboardGui", {
		Name = "Tag", Size = UDim2.fromScale(9, 2.6), StudsOffsetWorldSpace = Vector3.new(0, height + 1.7, 0), MaxDistance = 85, LightInfluence = 0,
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
	line("PetName", pet.name, Config.Rarity[pet.rarity].color, 0, 0.46)
	line("Info", text, Color3.new(1, 1, 1), 0.46, 0.36)
	local track = make("Frame", {
		Name = "Energy", BackgroundColor3 = Look.Item.Outline, BorderSizePixel = 0, Position = UDim2.fromScale(0.2, 0.86), Size = UDim2.fromScale(0.6, 0.14),
		Visible = false,
	}, board)
	local fill = make("Frame", { Name = "Fill", BackgroundColor3 = Color3.fromRGB(255, 196, 60), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, track)
	return function(energy)
		track.Visible = energy < 1
		fill.Size = UDim2.fromScale(energy, 1)
	end
end

-- a drawn pet; position and turn follow the goal smoothly
local function newView(pet, cf, text)
	local model = PetModel.build(pet.index)
	local view = { model = model, root = model.PrimaryPart, pet = pet, position = cf.Position, look = cf.LookVector, seed = math.random() * 10, moving = 0 }
	view.energy = tag(model, pet, text, model:GetAttribute("Height") or 4)
	view.root.CFrame = cf
	model.Parent = drawn
	return view
end

local function moveView(view, goal, look, now, dt, state)
	local k = 1 - math.exp(-10 * dt)
	local before = view.position
	view.position = before:Lerp(goal, k)
	local speed = dt > 0 and (view.position - before).Magnitude / dt or 0
	view.moving = view.moving + (math.clamp(speed / 6, 0, 1) - view.moving) * k
	local turned = view.look:Lerp(look, k)
	view.look = turned.Magnitude > 0.05 and turned.Unit or look
	local t = now + view.seed
	local y, pitch, tilt = 0, 0, 0
	if view.pet.hover then
		y = 1.3 + math.sin(t * 2.4) * 0.35
	else
		y = math.abs(math.sin(t * 9)) * 0.75 * view.moving
		tilt = math.sin(t * 9) * 0.09 * view.moving
	end
	if state == "hooked" then
		tilt = math.sin(t * 22) * 0.16
		pitch = 0.12
	elseif state == "stun" then
		tilt = math.sin(t * 6) * 0.22
	elseif state == "sniff" then
		pitch = -0.18 + math.sin(t * 7) * 0.1
	elseif view.moving < 0.1 then
		pitch = math.sin(t * 1.7) * 0.03
	end
	view.at = CFrame.lookAt(view.position, view.position + view.look) * CFrame.new(0, y, 0)
	view.root.CFrame = view.at * CFrame.Angles(pitch, 0, tilt)
end

-- ------------------------------------------------------------------ wild pets and pets in the pens

local wildViews = {}             -- part of the server -> view

local function drawWild(eye, now, dt)
	for _, part in ipairs(wildFolder:GetChildren()) do
		local view = wildViews[part]
		local d = (part.Position - eye).Magnitude
		if not view and d < SEE then
			local pet = Config.Pets[part:GetAttribute("Pet")]
			if pet then
				view = newView(pet, part.CFrame, string.format(T.weaponInfo, short(pet.power)))
				view.energy(part:GetAttribute("Energy") or 1)
				part:GetAttributeChangedSignal("Energy"):Connect(function()
					if wildViews[part] == view then
						view.energy(part:GetAttribute("Energy") or 1)
					end
				end)
				wildViews[part] = view
			end
		end
		if view and d < FORGET then
			moveView(view, part.Position, part.CFrame.LookVector, now, dt, part:GetAttribute("State"))
		end
	end
	for part, view in pairs(wildViews) do
		if part.Parent ~= wildFolder or (part.Position - eye).Magnitude >= FORGET then
			view.model:Destroy()
			wildViews[part] = nil
		end
	end
end

-- "+$12" that flies up from a pet in the pen every second
local GAIN_COLOR = { Money = Color3.fromRGB(120, 255, 40), Strength = Color3.fromRGB(150, 196, 255) }
local function gain(view)
	local g = view.gain
	if not g then
		local board = make("BillboardGui", { Name = "Gain", Size = UDim2.fromScale(5, 1.5), MaxDistance = 85, LightInfluence = 0, Adornee = view.root }, view.model)
		local label = make("TextLabel", {
			Name = "Label", Text = (view.pet.gives == "Money" and "+$" or "+") .. short(view.pet.income), TextColor3 = GAIN_COLOR[view.pet.gives], Font = Look.Font.Heavy,
			TextScaled = true, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		}, board)
		g = { board = board, label = label, ink = make("UIStroke", { Color = Look.Colors.Ink, Thickness = 2 }, label) }
		view.gain = g
	end
	local height = (view.model:GetAttribute("Height") or 4) * 0.6
	local x = (math.random() - 0.5) * 3
	g.board.StudsOffsetWorldSpace = Vector3.new(x, height, 0)
	g.label.TextTransparency, g.ink.Transparency = 0, 0
	Kit.tween(g.board, 0.9, { StudsOffsetWorldSpace = Vector3.new(x, height + 2.6, 0) })
	Kit.tween(g.label, 0.9, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Kit.tween(g.ink, 0.9, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

local penViews = {}              -- Folder in player.Pets -> view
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
	if eye.Z < 260 then
		for _, owner in ipairs(Players:GetPlayers()) do
			local pen, pets = owner:GetAttribute("Pen"), owner:FindFirstChild("Pets")
			for _, object in ipairs(pen and pets and pets:GetChildren() or {}) do
				local pet = Config.petByName[object.Name]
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
					end
					if now >= (view.nextGain or 0) then
						view.nextGain = now + 1
						if view.shown and (view.position - eye).Magnitude < 85 then
							gain(view)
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
					if way.Magnitude > 0.05 then
						view.step = view.step + way.Unit * math.min(way.Magnitude, 3 * dt)
					end
					moveView(view, view.step, view.facing, now, dt, nil)
				end
			end
		end
	end
	for object, view in pairs(penViews) do
		if not present[object] then
			view.model:Destroy()
			penViews[object] = nil
		end
	end
end

-- ------------------------------------------------------------------ ropes

local lineViews = {}

local function handOf(character)
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") or character:FindFirstChild("HumanoidRootPart"))
	return hand and hand.Position
end

local function baitModel(name, parent)
	local tool = Items:FindFirstChild(name)
	local handle = tool and tool:FindFirstChild("Handle")
	local parts = {}
	for _, child in ipairs(handle and tool:GetChildren() or {}) do
		if child:IsA("BasePart") and child ~= handle then
			local copy = child:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.Parent = parent
			table.insert(parts, { part = copy, offset = handle.CFrame:ToObjectSpace(child.CFrame) })
		end
	end
	return parts
end

local function newLine(part)
	local model = make("Model", { Name = "Rope" }, drawn)
	local tool = Items:FindFirstChild(part:GetAttribute("Rope") or "")
	local color = tool and tool:FindFirstChild("GuiColor") and tool.GuiColor.Value or Color3.fromRGB(214, 170, 110)
	local view = { model = model, links = {}, born = os.clock(), bait = baitModel(part:GetAttribute("Bait") or "", model) }
	for i = 1, LINKS do
		view.links[i] = solid({ Name = "Link", Size = Vector3.new(0.22, 0.22, 1), Color = i % 2 == 0 and color or color:Lerp(Color3.new(0, 0, 0), 0.2) }, model)
	end
	return view
end

local function drawLines(now)
	for _, part in ipairs(lineFolder:GetChildren()) do
		local owner = Players:GetPlayerByUserId(part:GetAttribute("Owner") or 0)
		local from = owner and handOf(owner.Character)
		local view = lineViews[part]
		if from and not view then
			view = newLine(part)
			lineViews[part] = view
		end
		if from and view then
			local to, sag = part.Position + Vector3.new(0, 0.3, 0), 2.2
			local age = now - view.born
			local link = part:FindFirstChild("PetPart")
			local petView = link and link.Value and wildViews[link.Value]
			if petView then                                    -- tight rope to the mouth of the pet
				to = petView.at and petView.at * Vector3.new(0, 1.7, -1.6) or petView.position
				sag = part:GetAttribute("Jerk") and 0.1 or 0.7
			elseif age < 0.45 then                             -- the bait flies in an arc
				local k = age / 0.45
				to = from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * 7, 0)
				sag = 0.4
			end
			if not petView then
				local cf = CFrame.new(to) * CFrame.Angles(0, now * 1.5, 0)
				for _, b in ipairs(view.bait) do
					b.part.CFrame = cf * b.offset
				end
			elseif #view.bait > 0 then
				for _, b in ipairs(view.bait) do
					b.part:Destroy()
				end
				view.bait = {}
			end
			local last = from
			for i, piece in ipairs(view.links) do
				local k = i / LINKS
				local point = from:Lerp(to, k) - Vector3.new(0, math.sin(k * math.pi) * sag, 0)
				local length = (point - last).Magnitude
				if length > 0.01 then
					piece.Size = Vector3.new(0.22, 0.22, length + 0.08)
					piece.CFrame = CFrame.lookAt((last + point) / 2, point)
				end
				last = point
			end
		end
	end
	for part, view in pairs(lineViews) do
		if part.Parent ~= lineFolder then
			view.model:Destroy()
			lineViews[part] = nil
		end
	end
end

local function myLine()
	for _, part in ipairs(lineFolder:GetChildren()) do
		if part:GetAttribute("Owner") == player.UserId then
			return part
		end
	end
	return nil
end

-- ------------------------------------------------------------------ hits

local function sparks(position, color)
	for _ = 1, 7 do
		local p = solid({ Name = "Spark", Size = Vector3.new(0.5, 0.5, 0.5), Color = color, Material = Enum.Material.Neon, CFrame = CFrame.new(position) }, drawn)
		local way = Vector3.new(math.random() - 0.5, math.random() * 0.7, math.random() - 0.5) * 7
		Kit.tween(p, 0.35, { Position = position + way, Size = Vector3.new(0.1, 0.1, 0.1) })
		task.delay(0.36, p.Destroy, p)
	end
end

local function drawHit(from, weapon, far, parts)
	local character = from and from.Character
	local hand = handOf(character)
	if not hand then
		return
	end
	local color = Color3.fromRGB(255, 224, 120)
	local item = Items:FindFirstChild(weapon)
	if item and item:FindFirstChild("GuiColor") then
		color = item.GuiColor.Value
	end
	local info = Config.weapons[weapon]
	local ends = {}
	for _, part in ipairs(parts) do
		local position = part.Position + Vector3.new(0, 2, 0)
		table.insert(ends, position)
		sparks(position, color)
	end
	if info and info.gun then
		if #ends == 0 then
			ends[1] = Vector3.new(far.X, hand.Y, far.Z)
		end
		for _, to in ipairs(ends) do
			local d = (to - hand).Magnitude
			if d > 0.5 then
				local ray = solid({
					Name = "Shot", Size = Vector3.new(0.3, 0.3, d), Color = color, Material = Enum.Material.Neon, CFrame = CFrame.lookAt((hand + to) / 2, to),
				}, drawn)
				Kit.tween(ray, 0.18, { Transparency = 1 })
				task.delay(0.2, ray.Destroy, ray)
			end
		end
	end
end

-- the standard animation script of Roblox swings the hand when a StringValue "toolanim" appears in the Tool
local function swing(tool)
	make("StringValue", { Name = "toolanim", Value = "Slash" }, tool)
end

-- ------------------------------------------------------------------ hands on the bar

local pulls = {}                 -- player -> time of the last pull-up

local function pose(character, up)
	local torso = character:FindFirstChild("Torso")
	for _, side in ipairs({ "Right", "Left" }) do
		local upper = character:FindFirstChild(side .. "UpperArm")
		local joint = upper and upper:FindFirstChild(side .. "Shoulder")
		if joint and joint:IsA("Motor6D") then
			joint.Transform = CFrame.Angles(math.rad(162 - up * 30), 0, 0)
		end
		local old = torso and torso:FindFirstChild(side .. " Shoulder")
		if old and old:IsA("Motor6D") then
			old.Transform = CFrame.Angles(0, 0, math.rad(side == "Right" and 162 or -162))
		end
	end
end

local function drawTraining(now)
	for _, other in ipairs(Players:GetPlayers()) do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local index = other:GetAttribute("Training")
		local p = pulls[other]
		if index and root then
			if not p then
				p = { at = -10, base = root.CFrame, reps = other:GetAttribute("Reps") }
				pulls[other] = p
			end
			if p.reps ~= other:GetAttribute("Reps") then
				p.reps, p.at = other:GetAttribute("Reps"), now
			end
			local k = math.clamp((now - p.at) / 0.45, 0, 1)
			local up = math.sin(k * math.pi)
			root.CFrame = p.base + Vector3.new(0, up * 1.3, 0)
			pose(character, up)
		elseif p then
			pulls[other] = nil
		end
	end
end

-- ------------------------------------------------------------------ clicks and buttons

local function pull()
	Play:FireServer(player:GetAttribute("Training") and "rep" or "tap")
end
local hud = require(Shop:WaitForChild("PlayHud")).create(hudGui, {
	pull = pull,
	cancel = function() Play:FireServer("cancel") end,
	leave = function() Play:FireServer("off") end,
	home = function() Play:FireServer("home") end,
	go = function() Play:FireServer("go") end,
})

-- the big buttons, the windows behind them and texts next to the numbers
local windowsGui = gui:WaitForChild("GameWindows")
local indexWindow = require(Shop:WaitForChild("IndexWindow")).create(windowsGui)
local petsWindow = require(Shop:WaitForChild("PetsWindow")).create(windowsGui)
local side = require(Shop:WaitForChild("SideButtons")).start(hudGui, {
	shop = function() Play:FireServer("shop") end,
	index = indexWindow.toggle,
	pets = petsWindow.toggle,
})
local StatsPanel = require(Gui:WaitForChild("Components"):WaitForChild("StatsPanel"))
StatsPanel.setPlus("Strength", function() Play:FireServer("gym") end)

local function showRope()                                 -- the rope adds its power to the strength
	local rope = Config.find(player:GetAttribute("Rope"))
	StatsPanel.setExtra("Strength", rope and string.format(T.ropeExtra, short(rope.power)) or "")
end
local function showAlert()                                -- is there money for something new
	local money, gear = player:GetAttribute("Money") or 0, "|" .. (player:GetAttribute("Gear") or "") .. "|"
	for _, list in pairs(Config.Goods) do
		for _, item in ipairs(list) do
			if item.price > 0 and item.price <= money and not string.find(gear, "|" .. item.name .. "|", 1, true) then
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
showRope()
showAlert()

local zoneView = nil
task.spawn(function()
	zoneView = require(Shop:WaitForChild("ZoneView")).create(gui)
end)

local function use(tool)
	if player:GetAttribute("Training") then
		return
	end
	local item = Config.find(tool.Name)
	if item and item.kind == "rope" then
		local line = myLine()
		if not line then
			Play:FireServer("cast", mouse.Hit.Position)
		elseif line:GetAttribute("State") == "reel" then
			Play:FireServer("tap")
		end
	elseif Config.weapons[tool.Name] then
		if not Config.weapons[tool.Name].gun then
			swing(tool)
		end
		Play:FireServer("hit", mouse.Hit.Position)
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
		Play:FireServer("rep")
	elseif input.KeyCode == Enum.KeyCode.E and myLine() then
		Play:FireServer("tap")
	end
end)
UserInputService.JumpRequest:Connect(function()
	if player:GetAttribute("Training") then
		Play:FireServer("off")
	end
end)

for i = 1, #Config.Bars do
	task.spawn(function()                                 -- a far bar may be not loaded yet
		local bar = place:WaitForChild("Gym"):WaitForChild("Bar" .. i)
		local prompt = bar:WaitForChild("Spot"):WaitForChild("Train")
		prompt.Triggered:Connect(function()
			Play:FireServer("bar", i)
		end)
		player:GetAttributeChangedSignal("Training"):Connect(function()
			prompt.Enabled = player:GetAttribute("Training") == nil
		end)
	end)
end

-- ------------------------------------------------------------------ messages of the server

local messages = {
	caught = function(index)
		local pet = Config.Pets[index]
		return string.format(T.caught, pet.name, Config.income(pet, short))
	end,
	finished = function(world)
		local quest = Config.Quests[world]
		return Config.Quests[world + 1] and string.format(T.worldOpen, world + 1, short(quest.reward)) or T.allDone .. " +$" .. short(quest.reward)
	end,
	locked = function(world) return string.format(T.locked, world) end,
	tooStrong = function(index, pullNow, need) return string.format(T.tooStrong, Config.Pets[index].name, short(need), short(pullNow)) end,
	escaped = function(index) return index and string.format(T.escaped, Config.Pets[index].name) or T.noBite end,
	noBite = function() return T.noBite end,
	penFull = function() return T.penFull end,
	notHere = function() return T.notHere end,
	barWeak = function(index) return string.format(T.barWeak, short(Config.Bars[index].from)) end,
	barDone = function(index) return Config.Bars[index + 1] and string.format(T.barDone, Config.Bars[index + 1].name) end,
}
Play.OnClientEvent:Connect(function(name, ...)
	if name == "hit" then
		drawHit(...)
	elseif messages[name] then
		local text = messages[name](...)
		if text then
			Kit.toast(text)
		end
	end
end)

-- ------------------------------------------------------------------ every frame

local waitedLine, waitedState, waitedFrom = nil, nil, 0
local function showHud(now)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local tool = character and character:FindFirstChildOfClass("Tool")
	local part = myLine()
	local line = nil
	local state = part and part:GetAttribute("State")
	if part ~= waitedLine or state ~= waitedState then         -- the seconds of this state
		waitedLine, waitedState, waitedFrom = part, state, now
	end
	if part then
		line = {
			state = state, pet = part:GetAttribute("Pet"), bait = part:GetAttribute("Bait"), guests = part:GetAttribute("Guests") or 0,
			length = part:GetAttribute("Length") or 0, max = part:GetAttribute("Max") or 1, pull = part:GetAttribute("Pull") or 0,
			need = part:GetAttribute("Need") or 1, jerk = part:GetAttribute("Jerk") == true, waited = now - waitedFrom,
		}
	end
	hud.show({
		place = root and root.Position.Z > 0 and "world" or "base", here = root and math.floor(root.Position.Z / MapConfig.WORLD_LEN) + 1 or 0,
		world = player:GetAttribute("World") or 1, quest = player:GetAttribute("Quest") or 0, training = player:GetAttribute("Training"),
		rope = tool ~= nil and tool.Name == player:GetAttribute("Rope"), line = line,
	})
end

local hudAt = 0
RunService.Stepped:Connect(function()                      -- after the animations, so that the arms stay on the bar
	drawTraining(os.clock())
end)
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position or Vector3.zero
	drawWild(eye, now, dt)
	drawPens(eye, now, dt)
	drawLines(now)
	if now >= hudAt then
		hudAt = now + 0.1
		showHud(now)
		if zoneView then
			zoneView.step(eye)
		end
	end
end)
