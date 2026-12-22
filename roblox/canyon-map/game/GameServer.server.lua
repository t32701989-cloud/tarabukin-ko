-- GameServer: wild pets, catching with a rope and a bait, weapons, pull-up bars, pens and their income.
-- The server moves everything as plain numbers: a wild pet is one invisible part with attributes, every client draws
-- the model itself (PlayClient). Clients only send wishes through the RemoteEvent Play:
--   "cast", position, quality of the throw (Aim)   "tap"   "cancel"   "hit", position   "bar", number   "rep"   "off"   "home"   "go"   "shop"   "gym"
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

local states = {}                -- player -> { line, training, pen, last = { action = time } }
local wild = {}                  -- list of wild pets
local lines = {}                 -- player -> thrown rope

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root and humanoid and humanoid.Health > 0 and root or nil
end

local function goodPosition(p)
	return typeof(p) == "Vector3" and p.X == p.X and p.Y == p.Y and p.Z == p.Z and p.Magnitude < 1e5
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

local function roll(world)
	local total = 0
	for _, rarity in ipairs(Config.Rarity) do
		total = total + rarity.chance
	end
	local n = random:NextNumber(0, total)
	for i, rarity in ipairs(Config.Rarity) do
		n = n - rarity.chance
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

local function setEnergy(w, value)
	w.energy = value
	w.part:SetAttribute("Energy", value)
end

local function addWild(world, glade)
	local pet = roll(world.id)
	local position = spotIn(world, glade)
	local part = invisible(pet.name, position)
	local w = {
		part = part, pet = pet, world = world, glade = glade, position = position, goal = nil, waitUntil = os.clock() + random:NextNumber(0, 4),
		energy = 1, hitAt = 0, dieAt = os.clock() + between(Config.PetLife), line = nil,
	}
	part:SetAttribute("Pet", pet.index)
	setEnergy(w, 1)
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
	if w.energy < 1 and now - w.hitAt > Config.RestTime then
		setEnergy(w, 1)
	end
	if w.state == "stun" then
		if now >= w.waitUntil then
			release(w)
		end
		return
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
	line.part:Destroy()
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
	local root = rootOf(line.player)
	line.state = "reel"
	line.length = flat(w.position - root.Position).Magnitude
	line.start = line.length
	line.max = line.rope.length + CATCH.spare
	line.jerkAt = now + between(CATCH.calm)
	line.jerkEnd = 0
	line.endAt = now + CATCH.time
	line.breakAt = nil
	line.tug = Tug.new(w.pet.rarity, 1, random)
	line.taps = 0
	showTug(line, false, "good")
	local p = line.part
	p:SetAttribute("Pet", w.pet.index)
	p:SetAttribute("Max", line.max)
	p:SetAttribute("Length", line.length)
	p:SetAttribute("Start", line.start)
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
	return pull / (w.pet.power * w.energy), pull
end

local function stepReel(line, root, now)
	local w = line.pet
	local ratio, pull = ratioOf(line)
	if ratio < CATCH.weak then                       -- far too strong: the rope breaks after a short jerk
		line.breakAt = line.breakAt or now + 1.2
		if now >= line.breakAt then
			endLine(line, "tooStrong", w.pet.index, pull, w.pet.power * w.energy)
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
	-- the pet hangs on the rope: it is always at this distance from the player, but not inside the walls
	local d = flat(w.position - root.Position)
	d = d.Magnitude > 0.1 and d.Unit or Vector3.new(0, 0, 1)
	local at = root.Position + d * math.max(line.length, 4)
	w.position = Vector3.new(math.clamp(at.X, -39, 39), w.world.floorY, math.clamp(at.Z, w.world.startZ + 2, w.world.endZ - 2))
	w.part.CFrame = CFrame.lookAt(w.position, w.position + ((jerk or closer < 0) and d or -d))
	local p = line.part
	p:SetAttribute("Length", line.length)
	p:SetAttribute("Pull", pull)
	p:SetAttribute("Need", w.pet.power * w.energy)
	showTug(line, jerk, mood)
	if line.length <= CATCH.near then
		local pet, player = w.pet, line.player
		line.pet = nil
		endLine(line)
		w.line = nil
		if Data.get(player) and Data.addPet(player, pet) then
			removeWild(w, between({ 4, 8 }))
			Play:FireClient(player, "caught", pet.index)
			local finished = Data.caught(player, pet)
			if finished then
				Play:FireClient(player, "finished", finished)
			end
		else
			release(w)
			Play:FireClient(player, "penFull")
		end
	elseif line.length > line.max or now >= line.endAt then
		endLine(line, "escaped", w.pet.index)
	end
end

local function stepLine(line, now)
	local root = rootOf(line.player)
	local far = root and flat(root.Position - (line.pet and line.pet.position or line.position)).Magnitude
	if not root or far > line.rope.length + CATCH.spare + 25 then
		endLine(line, "escaped", line.pet and line.pet.pet.index)
	elseif line.state == "reel" then
		stepReel(line, root, now)
	else
		stepWaiting(line, now)
	end
end

-- ------------------------------------------------------------------ wishes of the players

local wishes = {}
local waits = { cast = 0.5, tap = CATCH.tapWait, cancel = 0.2, hit = 0, bar = 0.4, rep = Config.RepWait, off = 0.2, home = 2, go = 2, shop = 2, gym = 2 }

-- the last world this player may enter
local function openWorld(player)
	return math.min(player:GetAttribute("World") or 1, #MapConfig.Worlds)
end

local function heldTool(player)
	return player.Character and player.Character:FindFirstChildOfClass("Tool")
end

function wishes.cast(player, state, root, target, quality)
	local rope = Config.find(player:GetAttribute("Rope"))
	local bait = Config.find(player:GetAttribute("Bait"))
	local tool = heldTool(player)
	if lines[player] or state.training or not (rope and bait and tool and tool.Name == rope.name) or not goodPosition(target) then
		return
	end
	if #Data.pets(player) >= Config.PenPlaces then
		Play:FireClient(player, "penFull")
		return
	end
	local d = flat(target - root.Position)
	if d.Magnitude < 1 then
		d = flat(root.CFrame.LookVector) * 12
	end
	if d.Magnitude > rope.length then
		d = d.Unit * rope.length
	end
	local at = root.Position + d
	local world = MapConfig.worldAt(at)
	if not world or not MapConfig.worldAt(root.Position) then
		Play:FireClient(player, "notHere")
		return
	end
	if world.id > openWorld(player) then
		Play:FireClient(player, "locked", world.id)
		return
	end
	local position = Vector3.new(math.clamp(at.X, -38, 38), world.floorY, at.Z)
	local now = os.clock()
	local part = invisible("Line", position)
	part:SetAttribute("Owner", player.UserId)
	part:SetAttribute("Rope", rope.name)
	part:SetAttribute("Bait", bait.name)
	part:SetAttribute("Guests", 0)
	quality = Aim.clean(quality)
	part:SetAttribute("Luck", Aim.luck(quality))
	part:SetAttribute("State", "wait")
	part.Parent = lineFolder
	lines[player] = {
		player = player, rope = rope, bait = bait, world = world, position = position, part = part, state = "wait", guests = {}, count = 0,
		taps = 0, landAt = now + 0.5, endAt = now + CATCH.waitBite, luck = Aim.luck(quality), reach = bait.power * (1 + Config.Aim.reach * quality),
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

-- one shot of the weapon in the hands: the pets in front lose a part of their power for a while
function wishes.hit(player, state, root, target)
	local tool = heldTool(player)
	local weapon = tool and Config.weapons[tool.Name]
	local now = os.clock()
	if not weapon or state.training or now < (state.hitAt or 0) or not goodPosition(target) then
		return
	end
	state.hitAt = now + weapon.wait * 0.9
	local aim = flat(target - root.Position)
	aim = aim.Magnitude > 0.1 and aim.Unit or flat(root.CFrame.LookVector)
	local found = {}
	for _, w in ipairs(wild) do
		local d = flat(w.position - root.Position)
		local along = d:Dot(aim)
		local side = (d - aim * along).Magnitude
		local good = along > 0 and along <= weapon.range and side <= (weapon.spread or 4)
		if good and (not w.line or w.line.player == player) then
			table.insert(found, { w = w, score = along + side * 2 })
		end
	end
	table.sort(found, function(a, b)
		return a.score < b.score
	end)
	local parts = {}
	for i = 1, math.min(#found, weapon.targets or 1) do
		local w = found[i].w
		local loss = weapon.share or math.clamp(weapon.power / w.pet.power, 0.01, 0.35)
		setEnergy(w, math.max(Config.MinEnergy, w.energy - loss))
		w.hitAt = now
		if not w.line then
			w.goal = nil
			w.waitUntil = now + 1.6
			setState(w, "stun")
		end
		table.insert(parts, w.part)
	end
	Play:FireAllClients("hit", player, weapon.name, root.Position + aim * weapon.range, parts)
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
	Data.add(player, "Strength", training.bar.gain)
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

-- to the entrance of the world with the quest
function wishes.go(player, state)
	if state.training then
		return
	end
	if lines[player] then
		endLine(lines[player])
	end
	local world = MapConfig.Worlds[openWorld(player)]
	local at = Vector3.new(0, world.floorY + 4, world.startZ + 10)
	player.Character:PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, 1)))
end

local function bring(player, at, look)
	if lines[player] then
		endLine(lines[player])
	end
	player.Character:PivotTo(CFrame.lookAt(at, look))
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
		local at = Vector3.new(spot.Position.X, 4, spot.Position.Z - 8)
		bring(player, at, at + Vector3.new(0, 0, 1))
	end
end

-- the barrier is opened by every client for itself, so the server looks too: nobody walks into a closed world
local function guard(player, root)
	if not Data.get(player) then
		return
	end
	local open = openWorld(player)
	local closed = MapConfig.Worlds[open + 1]
	if closed and root.Position.Z > closed.startZ + 4 then
		if lines[player] then
			endLine(lines[player])
		end
		local world = MapConfig.Worlds[open]
		local at = Vector3.new(math.clamp(root.Position.X, -30, 30), world.floorY + 4, world.endZ - 14)
		player.Character:PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, 1)))
		Play:FireClient(player, "locked", open + 1)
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
			Data.add(player, stat, amount)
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
	local busy = {}                                  -- worlds with players nearby; other worlds sleep
	for _, player in ipairs(Players:GetPlayers()) do
		local root = rootOf(player)
		if root then
			guard(player, root)
			local id = math.floor(root.Position.Z / MapConfig.WORLD_LEN) + 1
			busy[id - 1], busy[id], busy[id + 1] = true, true, true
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
