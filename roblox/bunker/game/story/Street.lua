--!strict
-- The city: its colours, what lies on the free places, things to take, the airdrop. ServerScriptService.Story.Street
local ServerStorage = game:GetService("ServerStorage")

local Street = {}
local S: any
local World: any, Goods: any

local map: Folder, ground: Folder, city: Folder, lots: Folder, loot: Folder
type Spot = { part: BasePart, place: string }
local always: { Spot } = {}                                     -- places in the city
local spots: { Spot } = {}                                      -- and in the things on the free places
local shownBlock = -1
Street.plan = nil :: any

local function rgb(c: any): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- ---------------------------------------------------------------- things
-- puts a thing on the ground (cf = the point under it) with a prompt to take it
function Street.put(id: string, cf: CFrame, free: boolean?): Model?
	local info = Goods.Items[id]
	local source = info and S.art:FindFirstChild(info.kind == "gun" and "Weapons" or "Items"):FindFirstChild(id)
	if not source then
		return nil
	end
	local model = source:Clone() :: Model
	local first: BasePart? = nil
	local size = info.kind == "gun" and 1.25 or 1.15
	local turn = info.kind == "gun" and CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)) or CFrame.new(0, 0.05, 0)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local c = part.CFrame                                      -- the models stand at zero
			part.CFrame = cf * turn * (c.Rotation + c.Position * size)
			part.Size *= size
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
			first = first or part
		end
	end
	if not first then
		return nil
	end
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText = "Взять", info.name
	p.MaxActivationDistance, p.RequiresLineOfSight, p.HoldDuration = 8, false, 0
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Parent = first
	model:SetAttribute("Kind", info.kind)
	model:SetAttribute("Id", id)
	model.Parent = loot
	local taken = false
	p.Triggered:Connect(function(player)
		if not taken and S.players[player] and S.root(player) then
			taken = true
			if S.Bag.take(player, id) then
				S.taken += 1
				model:Destroy()
			else
				taken = false
			end
		end
	end)
	return model
end

-- every morning other things
function Street.fill()
	loot:ClearAllChildren()
	local rng = S.rng
	local more = math.min(0.08, S.day * 0.0015)
	local n = 0
	for _, list in ipairs({ always, spots }) do
		for _, spot in ipairs(list) do
			local p = spot.part.CFrame.Position
			if rng:NextNumber() < (p.Z < 270 and 0.42 or 0.27) + more then
				Street.put(Goods.roll(rng, spot.place, S.day), CFrame.new(p.X, p.Y - 0.1, p.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
				n += 1
				if n % 24 == 0 then
					task.wait()                                            -- not everything in one moment
				end
			end
		end
	end
	if S.day <= 2 then                                             -- the first steps are easy: something lies right in front of the gate
		for i, id in ipairs(S.day == 1 and { "water", "scrap", "beans", "tools", "bread", "bandage" } or { "water", "clock", "stew" }) do
			Street.put(id, CFrame.new(-22 + i * 6.4, 0.15, 24 + i % 2 * 7))
		end
	end
end

-- ---------------------------------------------------------------- the buildings
-- the colours of the weather. A part that is painted only in winter remembers how it was
local usual: { [BasePart]: { color: Color3, material: Enum.Material } } = {}
local SHADE = { Leaf = 1, Leaf2 = 0.86, Leaf3 = 1.12 }
local ROOFS = { Roof = true, Deck = true }
local PAVED = { Road = true, Pavement = true, Yard = true, Gravel = true, Kerb = true }
local PINE = Color3.fromRGB(58, 84, 54)

local function paint(theme: any)
	local soil, leaf = rgb(theme.ground), rgb(theme.leaf)
	local roof = theme.roof and rgb(theme.roof)
	local n = 0
	for _, root in ipairs({ ground, city, lots }) do
		for _, o in ipairs(root:GetDescendants()) do
			if not o:IsA("BasePart") then
				continue
			end
			local name = o.Name
			local color, material: Enum.Material? = nil :: Color3?, nil
			if SHADE[name] then
				local k = SHADE[name]
				color = Color3.new(math.min(1, leaf.R * k), math.min(1, leaf.G * k), math.min(1, leaf.B * k))
				material = theme.snow and Enum.Material.Snow or nil
			elseif name == "Leaf_" then
				color = theme.snow and PINE:Lerp(leaf, 0.7) or PINE:Lerp(leaf, 0.25)
				material = theme.snow and Enum.Material.Snow or nil
			elseif name == "Ground" and root == ground or name == "Lawn" then
				color, material = soil, theme.snow and Enum.Material.Snow or Enum.Material.Grass
			elseif ROOFS[name] or PAVED[name] then
				local was = usual[o]
				if roof then
					was = was or { color = o.Color, material = o.Material }
					usual[o] = was
					color = was.color:Lerp(roof, ROOFS[name] and 1 or 0.55)
					material = ROOFS[name] and Enum.Material.Snow or was.material
				elseif was then
					color, material = was.color, was.material
					usual[o] = nil
				end
			end
			if color and not material and usual[o] then
				material = usual[o].material
				usual[o] = nil
			elseif material == Enum.Material.Snow and not usual[o] and name ~= "Ground" and name ~= "Lawn" then
				usual[o] = { color = o.Color, material = o.Material }
			end
			if color then
				o.Color = color
				if material then
					o.Material = material
				end
				n += 1
				if n % 700 == 0 then
					task.wait()
				end
			end
		end
	end
end

local function collect(root: Instance, list: { Spot })
	for _, part in ipairs(root:GetDescendants()) do
		if part:IsA("BasePart") and string.sub(part.Name, 1, 4) == "Spot" and not string.find(part.Name, "_") then
			table.insert(list, { part = part, place = string.sub(part.Name, 5) })
		end
	end
end

function Street.build()
	local block = World.block(S.day)
	if block == shownBlock then
		return
	end
	shownBlock = block
	local plan = World.plan(S.seed, S.day)
	Street.plan = plan
	lots:ClearAllChildren()
	table.clear(spots)
	for part in pairs(usual) do
		if not part.Parent then
			usual[part] = nil
		end
	end
	local source = (ServerStorage:FindFirstChild("StoryMap") :: Instance):FindFirstChild("Lots") :: Instance
	for _, lot in ipairs(plan.lots) do
		local model = (source:FindFirstChild(lot.name) :: Instance):Clone()
		local at = CFrame.new(lot.x, 0, lot.z) * CFrame.Angles(0, math.rad(lot.turn), 0)
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CFrame = at * part.CFrame
			end
		end
		collect(model, spots)
		model.Parent = lots
	end
	S.Horde.street(plan)
	S.set("Block", block)
	S.set("Theme", plan.theme.id)
	S.set("Place", plan.theme.name)
	task.spawn(paint, plan.theme)
end

-- ---------------------------------------------------------------- the airdrop
local drop: Model? = nil
local function shift(model: Model, by: Vector3)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CFrame += by
		end
	end
end

function Street.noDrop()
	if drop then
		drop:Destroy()
		drop = nil
	end
	S.set("Drop", nil)
end

function Street.airdrop()
	Street.noDrop()
	local rng = S.rng
	local x, z = 0, 60
	for _ = 1, 80 do                                              -- a free place that can be reached
		local tx, tz = rng:NextNumber(-230, 230), rng:NextNumber(104, 440)
		if S.Horde.clear(tx - 5, tz, tx + 5, tz) and S.Horde.clear(tx, tz - 5, tx, tz + 5) then
			x, z = tx, tz
			break
		end
	end
	local model = S.art:FindFirstChild("Figures"):FindFirstChild("drop"):Clone() :: Model
	drop = model
	model.Name = "Drop"
	shift(model, Vector3.new(x, 190, z))
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = map
	S.set("Drop", string.format("%d,%d", x, z))
	S.note(nil, "Летит дроп! Ищи столб красного дыма")
	S.say(nil, "drop", x, z)
	task.spawn(function()
		for _ = 1, 190 do
			if drop ~= model then
				return
			end
			shift(model, Vector3.new(0, -1, 0))
			task.wait(0.07)
		end
		if drop ~= model then
			return
		end
		local chute = model:FindFirstChild("Parachute")
		if chute then
			chute:Destroy()
		end
		local seat: BasePart? = nil
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and (not seat or part.Size.Magnitude > seat.Size.Magnitude) then
				seat = part
			end
		end
		local p = Instance.new("ProximityPrompt")
		p.ActionText, p.ObjectText, p.HoldDuration, p.RequiresLineOfSight, p.MaxActivationDistance = "Открыть", "Дроп", 1.5, false, 12
		p.Parent = seat
		p.Triggered:Connect(function(player)
			if drop ~= model or not S.players[player] then
				return
			end
			Street.noDrop()
			local n = 5 + (S.Base.on("antenna") and 3 or 0)
			local best = { "Med", "Ammo", "Ammo", "", "Food", "Drink", "", "Ammo" }
			for i = 1, n do
				local a = i * 6.28 / n
				Street.put(Goods.roll(rng, best[i], S.day + 12), CFrame.new(x + math.cos(a) * 4.4, 0.15, z + math.sin(a) * 4.4))
			end
			local guns = {}
			for _, gun in ipairs(Goods.Weapons) do
				if gun.day <= S.day + 10 and gun.day > 1 then
					table.insert(guns, gun.id)
				end
			end
			Street.put(guns[rng:NextInteger(math.max(1, #guns - 2), #guns)], CFrame.new(x, 0.15, z))
			local money = math.floor(90 * S.Base.trade())
			S.pay(money)
			S.say(nil, "opened", player.DisplayName, money)
		end)
	end)
end

function Street.start(state: any)
	S = state
	World, Goods = S.World, S.Goods
	map = Instance.new("Folder")
	map.Name = "Street"
	local store = ServerStorage:WaitForChild("StoryMap")
	ground = store:WaitForChild("Ground") :: Folder              -- the city is not copied, it moves: it is big
	ground.Parent = map
	city, lots, loot = Instance.new("Folder"), Instance.new("Folder"), Instance.new("Folder")
	city.Name, lots.Name, loot.Name = "City", "Lots", "Loot"
	city.Parent, lots.Parent, loot.Parent = map, map, map
	map.Parent = workspace
	Street.map = map
	local source = store:WaitForChild("City")
	for _, block in ipairs(source:GetChildren()) do
		block.Parent = city
		collect(block, always)
		task.wait()                                                  -- one block of houses in one frame
	end
end

return Street
