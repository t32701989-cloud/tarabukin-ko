-- GameServer: wild pets, catching with a rope and a bait, pull-up bars, pens and their income.
-- Players stay on the spawn: a rope is thrown from the strip on its edge (Config.Edge) into any open world, the quality of the throw
-- (Aim) chooses the glade. While the rope is out the player stands still and looks through the camera of PlayClient.
-- The server moves everything as plain numbers: a wild pet is one invisible part with attributes, every client draws
-- the model itself (PlayClient). Clients only send wishes through the RemoteEvent Play:
--   "cast", world, quality of the throw (Aim)   "tap"   "cancel"   "bar", number   "rep"   "off"   "home"   "go"   "shop"   "gym"
--   "boss": one click on the rope of the boss (BossFight)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Tug = require(Shop:WaitForChild("Tug"))
local Aim = require(Shop:WaitForChild("Aim"))
local Play = Shop:WaitForChild("Play")
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))
local Data = require(ServerScriptService:WaitForChild("PlayerData"))
local BossFight = require(ServerScriptService:WaitForChild("BossFight"))

local STEP = 0.1
local ROAM = Config.Glades.radius - 3          -- pets walk inside the shining edge of their glade
local CATCH = Config.Catch
local random = Random.new()

local place = workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn")
local gym = place:WaitForChild("Gym")
local pens = place:WaitForChild("Pens")

local function folder(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local stage = folder("CanyonPlay", nil)
local wildFolder, lineFolder = folder("Wild", stage), folder("Lines", stage)
stage.Parent = workspace
BossFight.start(stage)

local states = {}                -- player -> { line, training, pen, last = { action = time } }
local wild = {}                  -- list of wild pets
local lines = {}                 -- player -> thrown rope

Data.busy = function(player)
	return lines[player] ~= nil or states[player] ~= nil and states[player].training ~= nil
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root and humanoid and humanoid.Health > 0 and root or nil
end

local function between(range)
	return random:NextNumber(range[1], range[2])
end

local function invisible(name, position)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(1, 1, 1)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CFrame = CFrame.new(position)
	return part
end

-- ------------------------------------------------------------------ wild pets

-- a random pet of this world; on a far glade better ones are met more often
local function roll(world, glade)
	local chances, total = {}, 0
	for i, rarity in ipairs(Config.Rarity) do
		chances[i] = rarity.chance * (i > 1 and Config.Glades.rare[glade] or 1)
		total = total + chances[i]
	end
	local n = random:NextNumber(0, total)
	for i, chance in ipairs(chances) do
		n = n - chance
		if n <= 0 then
			local same = {}
			for _, pet in ipairs(Config.petsOfWorld[world]) do
				if pet.rarity == i then
					table.insert(same, pet)
				end
			end
			return same[random:NextInteger(1, #same)]
		end
	end
	return Config.petsOfWorld[world][1]
end

local function centerOf(world, glade)
	return Vector3.new(0, world.floorY, world.startZ + Config.Glades.centers[glade])
end

local function spotIn(world, glade)
	local angle, far = random:NextNumber(0, math.pi * 2), ROAM * math.sqrt(random:NextNumber())
	return centerOf(world, glade) + Vector3.new(math.sin(angle) * far, 0, math.cos(angle) * far)
end

-- the nearest place inside the glade of this pet
local function inside(w, position)
	local center = centerOf(w.world, w.glade)
	local d = flat(position - center)
	return center + (d.Magnitude > ROAM and d.Unit * ROAM or d)
end

local function setState(w, state)
	if w.state ~= state then
		w.state = state
		w.part:SetAttribute("State", state)
	end
end

-- a few pets shine: golden and rainbow ones, more of them during a golden hour (the shop for coins)
local function polish(pet)
	local times = 1
	if (stage:GetAttribute("RushUntil") or 0) > workspace:GetServerTimeNow() then
		for _, item in ipairs(Config.CoinShop) do
			times = item.kind == "rush" and item.times or times
		end
	end
	local n = random:NextNumber()
	for k = #Config.Shiny, 1, -1 do
		n = n - Config.Shiny[k].chance * times
		if n < 0 then
			return Config.variant(pet, k)
		end
	end
	return pet
end

local function addWild(world, glade)
	local pet = polish(roll(world.id, glade))
	local position = spotIn(world, glade)
	local part = invisible(pet.name, position)
	local w = {
		part = part, pet = pet, world = world, glade = glade, position = position, goal = nil, waitUntil = os.clock() + random:NextNumber(0, 4),
		dieAt = os.clock() + between(Config.PetLife), line = nil,
	}
	part:SetAttribute("Pet", pet.index)
	part:SetAttribute("Shiny", pet.shiny)
	setState(w, "roam")
	part.Parent = wildFolder
	table.insert(wild, w)
	return w
end

local function removeWild(w, again)
	local i = table.find(wild, w)
	if i then
		table.remove(wild, i)
		w.part:Destroy()
		task.delay(again, addWild, w.world, w.glade)
	end
end

-- a golden hour begins: in every world one pet turns golden at once
stage:GetAttributeChangedSignal("RushUntil"):Connect(function()
	local done = {}
	for _, w in ipairs(wild) do
		if not done[w.world.id] and w.state == "roam" and not w.line and w.pet.shiny == 0 then
			done[w.world.id] = true
			w.pet = Config.variant(w.pet, 1)
			w.part:SetAttribute("Shiny", 1)
		end
	end
end)

-- moves a pet; true when it has come
local function walk(w, goal, speed, near)
	local d = flat(goal - w.position)
	local distance = d.Magnitude
	if distance <= near then
		return true
	end
	local direction = d / distance
	w.position = w.position + direction * math.min(speed * STEP, distance)
	w.part.CFrame = CFrame.lookAt(w.position, w.position + direction)
	return false
end

local function release(w)
	w.line = nil
	w.goal = nil
	w.waitUntil = os.clock() + 1.5
	setState(w, "roam")
end

local function scare(w, from)
	release(w)
	local away = flat(w.position - from)
	away = away.Magnitude > 0.1 and away.Unit or Vector3.new(1, 0, 0)
	local to = w.position + away * 20
	w.waitUntil = 0
	w.goal = inside(w, to)
	w.fast = true
end

local function stepWild(w, now)
	if w.state == "hooked" or w.line then
		return                                       -- moved by the rope
	end
	if now >= w.dieAt then
		removeWild(w, 1)
	elseif w.goal then
		if walk(w, w.goal, w.fast and 17 or 6 + w.pet.rarity, 0.6) then
			w.goal, w.fast = nil, nil
			w.waitUntil = now + random:NextNumber(1.5, 5)
		end
	elseif now >= w.waitUntil then
		w.goal = inside(w, w.position + Vector3.new(random:NextNumber(-20, 20), 0, random:NextNumber(-20, 20)))
	end
end

-- ------------------------------------------------------------------ the rope

local function endLine(line, message, ...)
	if lines[line.player] ~= line then
		return
	end
	lines[line.player] = nil
	for w in pairs(line.guests) do
		release(w)
	end
	if line.pet then
		scare(line.pet, line.position)
	end
	line.player.ReplicationFocus = nil
	line.part:Destroy()
	if line.root.Parent then
		line.root.Anchored = false
	end
	if message then
		Play:FireClient(line.player, message, ...)
	end
end

-- what the player sees on the scale
local function showTug(line, jerk, mood)
	local p, tug = line.part, line.tug
	p:SetAttribute("Jerk", jerk)
	p:SetAttribute("Tension", tug.value)
	p:SetAttribute("Low", tug.low)
	p:SetAttribute("High", tug.high)
	p:SetAttribute("Strain", tug.strain)
	p:SetAttribute("Mood", mood)
end

local function hook(line, w)
	line.guests[w] = nil
	for other in pairs(line.guests) do
		scare(other, line.position)
	end
	line.guests = {}
	line.pet, w.line = w, line
	setState(w, "hooked")
	local now = os.clock()
	line.state = "reel"
	line.length = CATCH.start
	line.from = w.position                           -- the pet is dragged from here to the spawn
	line.way = flat(line.root.Position - w.position).Unit
	line.jerkAt = now + between(CATCH.calm)
	line.jerkEnd = 0
	line.endAt = now + CATCH.time
	line.breakAt = nil
	line.tug = Tug.new(w.pet.rarity, 1, random)
	line.taps = 0
	showTug(line, false, "good")
	local p = line.part
	p:SetAttribute("Pet", w.pet.index)
	p:SetAttribute("Max", CATCH.max)
	p:SetAttribute("Length", line.length)
	p:SetAttribute("Start", CATCH.start)
	p:SetAttribute("State", "reel")
	local link = Instance.new("ObjectValue")         -- clients draw the rope to this pet
	link.Name = "PetPart"
	link.Value = w.part
	link.Parent = p
	Play:FireClient(line.player, "hooked", w.pet.index)
end

local function stepWaiting(line, now)
	if now < line.landAt then
		return
	end
	local count = 0
	for _ in pairs(line.guests) do
		count = count + 1
	end
	for _, w in ipairs(wild) do
		local rarity = Config.Rarity[w.pet.rarity]
		if w.world == line.world and w.state == "roam" and not w.line and not line.guests[w] and count < 5
			and flat(w.position - line.position).Magnitude <= line.reach
			and random:NextNumber() < math.min(0.95, rarity.bite * line.bait.luck * 2 * (w.pet.rarity > 1 and line.luck or 1)) * STEP * 2 then
			line.guests[w] = random:NextNumber(12, 16)       -- its speed
			w.line = line
			setState(w, "chase")
			count = count + 1
		end
	end
	for w, speed in pairs(line.guests) do
		if w.state == "chase" then
			if walk(w, line.position, speed, 3.4) then
				setState(w, "sniff")
			end
		elseif w.state == "sniff" then
			local rarity = Config.Rarity[w.pet.rarity]
			local chance = math.min(0.95, rarity.bite * math.sqrt(line.bait.luck) * line.bait.power / 24 * (w.pet.rarity > 1 and line.luck or 1))
			if random:NextNumber() < chance * STEP then
				hook(line, w)
				return
			end
		end
	end
	if count ~= line.count then
		line.count = count
		line.part:SetAttribute("Guests", count)
	end
	if now >= line.endAt then
		endLine(line, "noBite")
	end
end

local function ratioOf(line)
	local w = line.pet
	local pull = Data.stat(line.player, "Strength") + line.rope.power
	return pull / w.pet.power, pull
end

local function stepReel(line, now)
	local w = line.pet
	local ratio, pull = ratioOf(line)
	if ratio < CATCH.weak then                       -- far too strong: the rope breaks after a short jerk
		line.breakAt = line.breakAt or now + 1.2
		if now >= line.breakAt then
			endLine(line, "tooStrong", w.pet.index, pull, w.pet.power)
			return
		end
	end
	local jerk = now < line.jerkEnd
	if not jerk and now >= line.jerkAt then
		jerk = true
		line.jerkEnd = now + between(CATCH.jerkTime)
		line.jerkAt = line.jerkEnd + between(CATCH.calm)
	end
	local tug = line.tug
	local closer, mood = Tug.step(tug, ratio, line.taps, jerk, STEP)
	line.taps = 0
	line.length = math.max(line.length - closer, 0)
	if tug.strain >= 1 then
		endLine(line, "snapped")
		return
	end
	-- the scale decides how far the pet is dragged; it does not leave its world on the ground and does not go into the walls
	local at = line.from + line.way * (CATCH.start - line.length)
	w.position = Vector3.new(math.clamp(at.X, -39, 39), w.world.floorY, math.clamp(at.Z, w.world.startZ + 2, w.world.endZ - 2))
	w.part.CFrame = CFrame.lookAt(w.position, w.position + ((jerk or closer < 0) and -line.way or line.way))
	local p = line.part
	p:SetAttribute("Length", line.length)
	p:SetAttribute("Pull", pull)
	p:SetAttribute("Need", w.pet.power)
	showTug(line, jerk, mood)
	if line.length <= CATCH.near then
		local pet, player = w.pet, line.player
		line.pet = nil
		endLine(line)
		w.line = nil
		if Data.get(player) and Data.addPet(player, pet) then
			removeWild(w, between({ 4, 8 }))
			Play:FireClient(player, "caught", pet.index, pet.shiny)
			if pet.shiny == 2 then                              -- everybody hears about a rainbow one
				Play:FireAllClients("shiny", player.DisplayName, pet.index, pet.shiny)
			end
			local finished = Data.caught(player, pet)
			if finished then
				Play:FireClient(player, "finished", finished)
			end
		else
			release(w)
			Play:FireClient(player, "penFull")
		end
	elseif line.length >= CATCH.max or now >= line.endAt then
		endLine(line, "escaped", w.pet.index)
	end
end

local function stepLine(line, now)
	if rootOf(line.player) ~= line.root then
		endLine(line, "escaped", line.pet and line.pet.pet.index)
	elseif line.state == "reel" then
		stepReel(line, now)
	else
		stepWaiting(line, now)
	end
end

-- ------------------------------------------------------------------ wishes of the players

local wishes = {}
local waits = { cast = 0.5, tap = CATCH.tapWait, cancel = 0.2, bar = 0.4, rep = Config.RepWait, off = 0.2, home = 2, go = 2, shop = 2, gym = 2, boss = Config.Boss.tapWait }

-- the last world this player may enter
local function openWorld(player)
	return math.min(player:GetAttribute("World") or 1, #MapConfig.Worlds)
end

local function heldTool(player)
	return player.Character and player.Character:FindFirstChildOfClass("Tool")
end

function wishes.cast(player, state, root, id, quality)
	local rope = Config.find(player:GetAttribute("Rope"))
	local bait = Config.find(player:GetAttribute("Bait"))
	local tool = heldTool(player)
	local world = type(id) == "number" and MapConfig.Worlds[id]
	if lines[player] or state.training or not (rope and bait and world and tool and tool.Name == rope.name) then
		return
	end
	if not Config.atEdge(root.Position) then
		Play:FireClient(player, "notHere")
		return
	end
	if world.id > openWorld(player) then
		Play:FireClient(player, "locked", world.id)
		return
	end
	if #Data.pets(player) >= Config.PenPlaces then
		Play:FireClient(player, "penFull")
		return
	end
	quality = Aim.clean(quality)
	local glade, along = Aim.landing(quality)
	local position = centerOf(world, glade) + Vector3.new(root.Position.X / Config.Edge.half * 12, 0, along)
	local now, flight = os.clock(), Aim.flight(world.id)
	local luck = Aim.luck(quality) * (player:GetAttribute("PassLuck") and 2 or 1)
	local part = invisible("Line", position)
	part:SetAttribute("Owner", player.UserId)
	part:SetAttribute("Rope", rope.name)
	part:SetAttribute("Bait", bait.name)
	part:SetAttribute("World", world.id)
	part:SetAttribute("Glade", glade)
	part:SetAttribute("Flight", flight)
	part:SetAttribute("Guests", 0)
	part:SetAttribute("Luck", luck)
	part:SetAttribute("Quality", quality)
	part:SetAttribute("State", "wait")
	part.Parent = lineFolder
	player.ReplicationFocus = part                   -- with StreamingEnabled the client gets this far world too
	-- the player stands still and looks into the canyon
	root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(0, 0, 1))
	root.Anchored = true
	lines[player] = {
		player = player, root = root, rope = rope, bait = bait, world = world, position = position, part = part, state = "wait", guests = {}, count = 0,
		taps = 0, landAt = now + flight, endAt = now + flight + CATCH.waitBite, luck = luck, reach = bait.power * (1 + Config.Aim.reach * quality),
	}
end

function wishes.tap(player)
	local line = lines[player]
	if line and line.state == "reel" then
		line.taps = math.min(line.taps + 1, 2)
	end
end

function wishes.cancel(player)
	if lines[player] then
		endLine(lines[player])
	end
end

local function stopTraining(player, state)
	if state.training then
		state.training = nil
		player:SetAttribute("Training", nil)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = false
		end
	end
end

function wishes.bar(player, state, root, index)
	local bar = type(index) == "number" and Config.Bars[index]
	local model = bar and gym:FindFirstChild("Bar" .. index)
	if not model or state.training or lines[player] then
		return
	end
	local spot = model:FindFirstChild("Spot")
	if not spot or (spot.Position - root.Position).Magnitude > Config.BarReach then
		return
	end
	if not Config.has(player:GetAttribute("Bars"), index) then       -- a new bar is bought first
		if Data.stat(player, "Money") < bar.price then
			Play:FireClient(player, "barMoney", index)
			return
		end
		Data.add(player, "Money", -bar.price)
		Data.addBar(player, index)
		Play:FireClient(player, "barBought", index)
		return
	end
	local others = 0
	for _, other in pairs(states) do
		if other.training and other.training.index == index then
			others = others + 1
		end
	end
	local shift = ({ 0, 2.2, -2.2 })[others % 3 + 1]
	player.Character:FindFirstChildOfClass("Humanoid"):UnequipTools()
	state.training = { index = index, bar = bar, character = player.Character, last = os.clock() }
	root.Anchored = true
	-- the player hangs right behind the crossbar, with the feet above the ground
	local at = spot.Position + Vector3.new(shift, 0.9, -0.7)
	root.CFrame = CFrame.lookAt(at, at + Vector3.new(0, 0, 1))
	player:SetAttribute("Training", index)
end

local function rep(player, state)
	local training = state.training
	training.last = os.clock()
	Data.earn(player, "Strength", training.bar.gain)
	player:SetAttribute("Reps", (player:GetAttribute("Reps") or 0) + 1)
end

function wishes.rep(player, state)
	if state.training then
		rep(player, state)
	end
end

function wishes.off(player, state)
	stopTraining(player, state)
end

-- back to the spawn, to the entrance of the own pen
function wishes.home(player, state, root)
	if state.training then
		return
	end
	if lines[player] then
		endLine(lines[player])
	end
	local pen = state.pen and pens:FindFirstChild("Pen" .. state.pen)
	local area = pen and pen:FindFirstChild("Area")
	local at = place.Spawn.SpawnLocation.Position
	local look = at + Vector3.new(0, 0, 1)
	if area then
		local side = area.Position.X > 0 and 1 or -1
		at = Vector3.new(area.Position.X - side * (area.Size.X / 2 + 14), 0, area.Position.Z)
		look = at + Vector3.new(side, 0, 0)
	end
	player.Character:PivotTo(CFrame.lookAt(at, look) + Vector3.new(0, 4, 0))
end

local function bring(player, at, look)
	if lines[player] then
		endLine(lines[player])
	end
	player.Character:PivotTo(CFrame.lookAt(at, look))
end

function wishes.boss(player, state, root)
	if not (lines[player] or state.training) and Config.atEdge(root.Position) then
		BossFight.tap(player)
	end
end

-- to the edge of the spawn, where ropes are thrown
function wishes.go(player, state)
	if not state.training then
		bring(player, Config.Edge.spot, Config.Edge.spot + Vector3.new(0, 0, 1))
	end
end

-- to the stalls
function wishes.shop(player, state)
	if not state.training then
		bring(player, Config.ShopSpot.at, Config.ShopSpot.look)
	end
end

-- to the best pull-up bar of the player, or to the first one
function wishes.gym(player, state)
	if state.training then
		return
	end
	local model = gym:FindFirstChild("Bar" .. (Config.bestBar(player:GetAttribute("Bars")) or 1))
	local spot = model and model:FindFirstChild("Spot")
	if spot then
		local at = Vector3.new(spot.Position.X, 4, spot.Position.Z - Config.BarPad.ahead - Config.BarPad.radius - 3)
		bring(player, at, at + Vector3.new(0, 0, 1))
	end
end

-- there is an invisible wall on the edge; whoever still comes into the worlds is brought back
local function guard(player, root)
	if Data.get(player) and root.Position.Z > Config.Edge.z1 + 2 then
		bring(player, Config.Edge.spot, Config.Edge.spot + Vector3.new(0, 0, 1))
		Play:FireClient(player, "notHere")
	end
end

Play.OnServerEvent:Connect(function(player, name, what, more)
	local wish = type(name) == "string" and wishes[name]
	local state = states[player]
	if not (wish and state and Data.get(player)) then
		return
	end
	local now = os.clock()
	if now - (state.last[name] or -100) < waits[name] * 0.9 then
		return
	end
	local root = rootOf(player)
	if root then
		state.last[name] = now
		wish(player, state, root, what, more)
	end
end)

-- ------------------------------------------------------------------ pens

local function signOf(number)
	local pen = pens:FindFirstChild("Pen" .. number)
	local sign = pen and pen:FindFirstChild("Sign")
	local board = sign and sign:FindFirstChild("Board")
	local gui = board and board:FindFirstChildOfClass("SurfaceGui")
	return gui and gui:FindFirstChildOfClass("TextLabel")
end

local function join(player)
	if states[player] then
		return
	end
	local state = { last = {} }
	states[player] = state
	local taken = {}
	for _, other in pairs(states) do
		if other.pen then
			taken[other.pen] = true
		end
	end
	for i = 1, 6 do
		if not taken[i] and pens:FindFirstChild("Pen" .. i) then
			state.pen = i
			player:SetAttribute("Pen", i)
			local label = signOf(i)
			if label then
				label.Text = player.DisplayName
			end
			break
		end
	end
	player.CharacterRemoving:Connect(function()
		stopTraining(player, state)
	end)
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
	local state = states[player]
	states[player] = nil
	if lines[player] then
		endLine(lines[player])
	end
	local label = state and state.pen and signOf(state.pen)
	if label then
		label.Text = string.format(Config.Text.penFree, state.pen)
	end
end)
for _, player in ipairs(Players:GetPlayers()) do
	join(player)
end

local function income(player)
	local gives = { Money = 0, Strength = 0 }
	for _, object in ipairs(Data.pets(player)) do
		local pet = Config.petByName[object.Name]
		if pet then
			gives[pet.gives] = gives[pet.gives] + pet.income
		end
	end
	for stat, amount in pairs(gives) do
		if amount > 0 then
			Data.earn(player, stat, amount)
		end
	end
end

-- ------------------------------------------------------------------ the clock of the game

for _, world in ipairs(MapConfig.Worlds) do
	for glade = 1, #Config.Glades.centers do
		for _ = 1, Config.PetsInGlade do
			addWild(world, glade)
		end
	end
end

local function step()
	local now = os.clock()
	local busy = { true, true }                      -- worlds that somebody sees: the first two from the edge, others with a rope in them
	for _, line in pairs(lines) do
		busy[line.world.id] = true
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local root = rootOf(player)
		if root then
			guard(player, root)
		end
	end
	for _, w in ipairs(table.clone(wild)) do
		if busy[w.world.id] then
			stepWild(w, now)
		end
	end
	for _, line in pairs(table.clone(lines)) do
		stepLine(line, now)
	end
	BossFight.step()
	for player, state in pairs(states) do
		local training = state.training
		if training then
			if training.character ~= player.Character or not rootOf(player) then
				stopTraining(player, state)
			elseif now - training.last >= Config.AutoRep then
				rep(player, state)
			end
		end
	end
end

task.spawn(function()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			if Data.get(player) then
				Data.checkDay(player)
				income(player)
			end
		end
	end
end)

while true do
	task.wait(STEP)
	local ok, message = pcall(step)
	if not ok then
		warn("GameServer: " .. tostring(message))
	end
end
