-- PlayClient: draws the game for this player and sends wishes to the server.
--   * wild pets and pets in the pens are models made here (PetModel); the server only moves invisible parts
--   * the rope is a chain of thin parts between the hand and the bait or the pet
--   * barriers between the worlds and boards with pets are in ZoneView
--   * animations: PetMoves (pets), PullUp (bars), Fx (small flying blocks), Show (big moments on the screen)
--   * a click with the rope shows the scale of the throw (Aim), the next one throws the bait; then clicks pull, clicks with a weapon shoot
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
local PullUp = require(Shop:WaitForChild("PullUp"))
local Fx = require(Shop:WaitForChild("Fx"))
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
Fx.start(drawn)
local show = require(Shop:WaitForChild("Show")).create(gui)
local startedAt = os.clock()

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

-- a drawn pet; PetMoves moves it
local function newView(pet, cf, text)
	local model = PetModel.build(pet.index)
	local view = PetMoves.new(model, pet, cf)
	view.height = model:GetAttribute("Height") or 4
	view.energy = tag(model, pet, text, view.height)
	view.root.CFrame = cf
	model.Parent = drawn
	return view
end

local function rarityColors(pet)
	return { Config.Rarity[pet.rarity].color, Color3.new(1, 1, 1), Config.Rarity[pet.rarity].color }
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
local flying = {}                -- views of pets that have just been caught
local fresh = setmetatable({}, { __mode = "k" })   -- pets that have come a moment ago
wildFolder.ChildAdded:Connect(function(part)
	fresh[part] = os.clock()
end)

local function chest(owner)
	local root = owner and owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	return root and root.Position + Vector3.new(0, 1, 0)
end

-- the server has taken a wild pet away: it was caught or it has just left
local function goodbye(view, eye)
	local owner = view.owner
	view.model.Tag:Destroy()
	if view.state == "hooked" and chest(owner) and (view.position - eye).Magnitude < 160 then
		local colors = rarityColors(view.pet)
		Fx.ring(view.position + Vector3.new(0, 0.4, 0), colors, 7, 18)
		Fx.burst(view.position + Vector3.new(0, 3, 0), colors, 8 + view.pet.rarity * 5, 14)
		table.insert(flying, { view = view, owner = owner, from = view.position, age = 0 })
		return
	end
	if (view.position - eye).Magnitude < 120 then
		Fx.puff(view.position, 3)
	end
	view.model:Destroy()
end

local function drawFlying(now, dt)
	for i = #flying, 1, -1 do
		local f = flying[i]
		f.age = f.age + dt
		local to = chest(f.owner) or f.from
		PetMoves.fly(f.view, f.from, to, math.min(1, f.age / 1.15), now)
		if f.age >= 1.15 then
			Fx.burst(to, rarityColors(f.view.pet), 12, 12)
			Fx.puff(to, 2)
			f.view.model:Destroy()
			table.remove(flying, i)
		end
	end
end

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
			PetMoves.step(view, part.Position, part.CFrame.LookVector, now, dt, state, d)
		end
	end
	for part, view in pairs(wildViews) do
		if part.Parent ~= wildFolder then
			wildViews[part] = nil
			goodbye(view, eye)
		elseif (part.Position - eye).Magnitude >= FORGET then
			wildViews[part] = nil
			view.model:Destroy()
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
							gain(view)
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
	local view = { model = model, links = {}, colors = {}, heat = 0, born = os.clock(), bait = baitModel(part:GetAttribute("Bait") or "", model) }
	for i = 1, LINKS do
		view.colors[i] = i % 2 == 0 and color or color:Lerp(Color3.new(0, 0, 0), 0.2)
		view.links[i] = solid({ Name = "Link", Size = Vector3.new(0.22, 0.22, 1), Color = view.colors[i] }, model)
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
			if petView then
				petView.owner = owner
			elseif age >= 0.45 and not view.landed then        -- the bait touches the ground
				view.landed = true
				Fx.ring(part.Position + Vector3.new(0, 0.3, 0), { Color3.fromRGB(255, 226, 110), Color3.new(1, 1, 1) }, 3.5, 12)
				Fx.puff(part.Position, 1.6)
			end
			if petView then                                    -- tight rope to the mouth of the pet
				to = petView.at and petView.at * Vector3.new(0, 1.7, -1.6) or petView.position
				local tension, high = part:GetAttribute("Tension") or 0.5, part:GetAttribute("High") or 1
				sag = 0.1 + 3 * math.max(0, 0.7 - tension)       -- a loose rope hangs, a tight one gets red
				local heat = math.clamp((tension - high) * 6, 0, 1)
				if view.heat ~= heat then
					view.heat = heat
					for i, piece in ipairs(view.links) do
						piece.Color = view.colors[i]:Lerp(Color3.fromRGB(255, 40, 30), heat)
					end
				end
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
				point = Vector3.new(point.X, math.max(point.Y, part.Position.Y + 0.15), point.Z)       -- lies on the ground, not under it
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
	local ends = {}
	for _, part in ipairs(parts) do
		local position = part.Position + Vector3.new(0, 2, 0)
		table.insert(ends, position)
		Fx.burst(position, color, 7, 14)
	end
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

-- the standard animation script of Roblox swings the hand when a StringValue "toolanim" appears in the Tool
local function swing(tool)
	make("StringValue", { Name = "toolanim", Value = "Slash" }, tool)
end

-- a player with a pet on the rope leans back and pulls with the arm
local pulling = {}               -- player -> { character, waist, arm }
local function drawPulling(now)
	local still = {}
	for _, part in ipairs(lineFolder:GetChildren()) do
		local owner = part:GetAttribute("State") == "reel" and Players:GetPlayerByUserId(part:GetAttribute("Owner") or 0)
		local character = owner and owner.Character
		if character then
			local p = pulling[owner]
			if not p or p.character ~= character then
				p = { character = character, waist = PullUp.joint(character, "UpperTorso", "Waist"), arm = PullUp.joint(character, "RightUpperArm", "RightShoulder") }
				pulling[owner] = p
			end
			still[owner] = true
			local jerk = part:GetAttribute("Jerk") and 1 or 0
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
local aim = nil                                           -- { from, target, tool } while the arrow runs, then { place, quality, till } too
local function stopAim()
	aim = nil
end
local function throw(target)
	local now = os.clock()
	if not aim or aim.place or now - aim.from < 0.25 then      -- a double click is not a throw
		return
	end
	aim.place = Aim.at(now - aim.from)
	aim.quality, aim.till = Aim.quality(aim.place), now + 0.8
	swing(aim.tool)
	Play:FireServer("cast", target or aim.target, aim.quality)
	if aim.quality >= 1 then
		local hand = handOf(player.Character)
		if hand then
			Fx.burst(hand + Vector3.new(0, 1, 0), { Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 226, 90) }, 14, 14)
		end
	end
end
local function startAim(tool, target)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local pets = player:FindFirstChild("Pets")
	if not (root and MapConfig.worldAt(root.Position)) then
		Kit.toast(T.notHere)
	elseif pets and #pets:GetChildren() >= Config.PenPlaces then
		Kit.toast(T.penFull)
	else
		aim = { from = os.clock(), target = target, tool = tool }
		show.quiet()
	end
end
local function checkAim(now, inWorld)                     -- the rope is not in the hands any more, or the bait is thrown
	if aim and (aim.till and now > aim.till or not aim.till and (aim.tool.Parent ~= player.Character or not inWorld or myLine())) then
		aim = nil
	end
end
local function tug()                                      -- one click while a pet is on the rope
	hud.tap()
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
	throw = function() throw(nil) end,
	stopAim = stopAim,
	leave = function() Play:FireServer("off") end,
	home = function() Play:FireServer("home") end,
	go = function() Play:FireServer("go") end,
})

-- the big buttons, the windows behind them and texts next to the numbers
local windowsGui = gui:WaitForChild("GameWindows")
local indexWindow = require(Shop:WaitForChild("IndexWindow")).create(windowsGui)
local petsWindow = require(Shop:WaitForChild("PetsWindow")).create(windowsGui)
local dailyWindow = nil
local robuxWindow = require(Shop:WaitForChild("RobuxWindow")).create(windowsGui)
local side = require(Shop:WaitForChild("SideButtons")).start(hudGui, {
	shop = function() Play:FireServer("shop") end,
	index = indexWindow.toggle,
	pets = petsWindow.toggle,
	daily = function() dailyWindow.toggle() end,
	robux = robuxWindow.toggle,
})
dailyWindow = require(Shop:WaitForChild("DailyWindow")).create(windowsGui, {
	button = side.setDaily,
	ready = function() Kit.toast(T.dailyReady) end,
	taken = function(info)
		local tool = info.weapon and Items:FindFirstChild(info.weapon)
		if tool then
			dailyWindow.close()
			show.prize(tool, T.dailyWeapon, info.weapon)
		else
			Kit.toast(string.format(T.dailySum, short(info.money or 0)))
		end
	end,
})
local StatsPanel = require(Gui:WaitForChild("Components"):WaitForChild("StatsPanel"))
StatsPanel.setPlus("Strength", function() Play:FireServer("gym") end)
StatsPanel.setPlus("Money", robuxWindow.open)

local function showRope()                                 -- the rope adds its power to the strength
	local rope = Config.find(player:GetAttribute("Rope"))
	StatsPanel.setExtra("Strength", rope and string.format(T.ropeExtra, short(rope.power)) or "")
end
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
		if aim and not line then
			throw(mouse.Hit.Position)
		elseif not line then
			startAim(tool, mouse.Hit.Position)
		elseif line:GetAttribute("State") == "reel" then
			tug()
		end
	elseif Config.weapons[tool.Name] then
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
		pull()
	elseif input.KeyCode == Enum.KeyCode.E and myLine() then
		tug()
	elseif input.KeyCode == Enum.KeyCode.E and aim then
		throw(mouse.Hit.Position)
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
		local spot = bar:WaitForChild("Spot")
		local prompt, hint = spot:WaitForChild("Train"), spot:WaitForChild("Title"):WaitForChild("Hint")
		local function price()                                -- a new bar: hold the key to buy it
			local own, info = Config.has(player:GetAttribute("Bars"), i), Config.Bars[i]
			prompt.ActionText = own and T.barTrain or string.format(T.barBuy, short(info.price))
			prompt.HoldDuration = own and 0 or 0.6
			hint.Text = own and string.format(T.barOwned, short(info.gain)) or string.format(T.barPrice, short(info.price), short(info.gain))
		end
		price()
		player:GetAttributeChangedSignal("Bars"):Connect(price)
		prompt.Triggered:Connect(function()
			Play:FireServer("bar", i)
		end)
		player:GetAttributeChangedSignal("Training"):Connect(function()
			prompt.Enabled = player:GetAttribute("Training") == nil
		end)
	end)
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
	caught = function(index)
		local pet = Config.Pets[index]
		show.caught(pet, not kinds[pet.name])
		kinds[pet.name] = true
	end,
	finished = function(world)
		local reward = Config.Quests[world].reward
		if Config.Quests[world + 1] then
			show.worldDone(world, reward, party)
		else
			show.allDone(reward, party)
		end
	end,
	hit = drawHit,
}
local messages = {
	locked = function(world) return string.format(T.locked, world) end,
	tooStrong = function(index, pullNow, need) return string.format(T.tooStrong, Config.Pets[index].name, short(need), short(pullNow)) end,
	snapped = function() return T.snapped end,
	escaped = function(index) return index and string.format(T.escaped, Config.Pets[index].name) or T.noBite end,
	noBite = function() return T.noBite end,
	penFull = function() return T.penFull end,
	notHere = function() return T.notHere end,
	barMoney = function(index) return string.format(T.barMoney, Config.Bars[index].name, short(Config.Bars[index].price)) end,
	barBought = function(index) return string.format(T.barBought, Config.Bars[index].name) end,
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

-- the name of a world at its entrance
local lastWorld, worldSince, titled = nil, 0, {}
local function showWorld(here, now)
	if here ~= lastWorld then
		lastWorld, worldSince = here, now
	end
	local world = MapConfig.Worlds[here]
	if world and now - worldSince > 0.4 and now - (titled[here] or -100) > 45 and here <= (player:GetAttribute("World") or 1) and not aim and not show.busy() then
		show.worldTitle(world)
	end
	if world and now - worldSince > 0.4 then
		titled[here] = now                                  -- not again while the player is here
	end
end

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
			length = part:GetAttribute("Length") or 0, max = part:GetAttribute("Max") or 1, jerk = part:GetAttribute("Jerk") == true, waited = now - waitedFrom,
			id = part, tension = part:GetAttribute("Tension") or Config.Tug.start, low = part:GetAttribute("Low") or 0.4, high = part:GetAttribute("High") or 0.7,
			luck = part:GetAttribute("Luck") or 1, strain = part:GetAttribute("Strain") or 0, mood = part:GetAttribute("Mood") or "good",
		}
	end
	local here = root and math.floor(root.Position.Z / MapConfig.WORLD_LEN) + 1 or 0
	showWorld(here, now)
	checkAim(now, MapConfig.Worlds[here] ~= nil)
	hud.show({
		place = root and root.Position.Z > 0 and "world" or "base", here = here, strength = player:GetAttribute("Strength") or 0,
		world = player:GetAttribute("World") or 1, quest = player:GetAttribute("Quest") or 0, training = player:GetAttribute("Training"),
		rope = tool ~= nil and tool.Name == player:GetAttribute("Rope"), line = line, aim = aim, now = now,
	})
end

local hudAt = 0
local eye = Vector3.zero
RunService.Stepped:Connect(function()                      -- after the animations, so that the arms stay on the bar
	local now = os.clock()
	bars.pose(now, eye)
	drawPulling(now)
end)
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	bars.frame(now, dt)
	local camera = Workspace.CurrentCamera
	eye = camera and camera.CFrame.Position or Vector3.zero
	drawWild(eye, now, dt)
	drawFlying(now, dt)
	drawPens(eye, now, dt)
	drawLines(now)
	Fx.step(dt)
	show.step(dt)
	hud.step(dt, now)
	side.shake(now)
	if now >= hudAt then
		hudAt = now + 0.1
		showHud(now)
		if zoneView then
			zoneView.step(eye)
		end
	end
end)
