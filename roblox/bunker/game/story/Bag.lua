--!strict
-- The players: backpack, weapons, ammunition, food and water, wounds. ServerScriptService.Story.Bag
-- The interface reads attributes of the player: Bag "id,id", Guns "id:rounds,id:rounds", Held 0..2, Ammo "n,n,n", Food, Water, Reload
local Debris = game:GetService("Debris")

local Bag = {}
local S: any
local Goods: any, Config: any, World: any
local tools: { [string]: Tool } = {}

-- ---------------------------------------------------------------- the attributes
local function show(player: Player)
	local P = S.players[player]
	if not P then
		return
	end
	player:SetAttribute("Bag", table.concat(P.bag, ","))
	local guns = {}
	for i = 1, 2 do
		guns[i] = P.guns[i] and P.guns[i].id .. ":" .. P.guns[i].mag or "-"
	end
	player:SetAttribute("Guns", table.concat(guns, ","))
	player:SetAttribute("Held", P.held)
	player:SetAttribute("Ammo", P.ammo.small .. "," .. P.ammo.shell .. "," .. P.ammo.big)
	player:SetAttribute("Food", math.ceil(P.food))
	player:SetAttribute("Water", math.ceil(P.water))
end

local function stash()
	local out = {}
	for id, n in pairs(S.stash) do
		table.insert(out, id .. ":" .. n)
	end
	table.sort(out)
	S.set("Stash", table.concat(out, ","))
end
Bag.show, Bag.stash = show, stash

function Bag.used(): number
	local n = 0
	for _, count in pairs(S.stash) do
		n += count
	end
	return n
end

-- puts things into the common stash; returns how many went in
function Bag.store(id: string, n: number): number
	local put = math.min(n, S.Base.room() - Bag.used())
	if put > 0 then
		S.stash[id] = (S.stash[id] or 0) + put
		stash()
	end
	return math.max(0, put)
end

local function away(id: string): boolean                        -- one thing out of the stash
	if not S.stash[id] then
		return false
	end
	S.stash[id] -= 1
	if S.stash[id] <= 0 then
		S.stash[id] = nil
	end
	stash()
	return true
end

-- ---------------------------------------------------------------- weapons
local function hold(player: Player)
	local P, humanoid = S.players[player], S.human(player)
	local character = player.Character
	if not P or not humanoid or not character then
		return
	end
	local gun = P.guns[P.held]
	local old = character:FindFirstChildOfClass("Tool")
	if old and gun and old.Name == gun.id then
		return
	end
	humanoid:UnequipTools()
	local pack = player:FindFirstChildOfClass("Backpack")
	if pack then
		pack:ClearAllChildren()
	end
	if gun and tools[gun.id] then
		local tool = tools[gun.id]:Clone()
		tool.Parent = pack or character
		humanoid:EquipTool(tool)
	end
end

function Bag.hold(player: Player, slot: number)
	local P = S.players[player]
	if slot ~= 0 and not P.guns[slot] then
		return
	end
	if P.held == slot then
		slot = 0
	end
	P.held, P.loading = slot, 0
	player:SetAttribute("Reload", nil)
	hold(player)
	show(player)
end

-- a weapon goes into a free slot, else instead of the one in the hands; returns the old one
function Bag.arm(player: Player, id: string, mag: number?): string?
	local P, old = S.players[player], nil
	for i = 1, 2 do
		if P.guns[i] and P.guns[i].id == id then                   -- the second one of the same kind is not needed
			return id
		end
	end
	local slot = not P.guns[1] and 1 or not P.guns[2] and 2 or math.max(1, P.held)
	if P.guns[slot] then
		old = P.guns[slot].id
	end
	P.guns[slot] = { id = id, mag = mag or Goods.Items[id].mag or 0 }
	P.held, P.loading = slot, 0
	hold(player)
	show(player)
	return old
end

function Bag.ammo(player: Player, kind: string, n: number): number
	local P = S.players[player]
	local put = math.clamp(S.Base.ammoMax(kind) - P.ammo[kind], 0, n)
	P.ammo[kind] += put
	show(player)
	return put
end
function Bag.ammoAll(kind: string, n: number)
	for player in pairs(S.players) do
		Bag.ammo(player, kind, n)
	end
end

function Bag.reload(player: Player)
	local P = S.players[player]
	local gun = P.guns[P.held]
	local info = gun and Goods.Items[gun.id]
	if not info or not info.mag or gun.mag >= info.mag or P.loading > os.clock() then
		return
	end
	if P.ammo[info.ammo] <= 0 then
		S.note(player, "Нет патронов: " .. Goods.AmmoNames[info.ammo])
		return
	end
	P.loading = os.clock() + info.reload
	player:SetAttribute("Reload", workspace:GetServerTimeNow() + info.reload)
	local mine = P.loading
	task.delay(info.reload, function()
		if S.players[player] ~= P or P.loading ~= mine or P.guns[P.held] ~= gun then
			return
		end
		local n = math.min(info.mag - gun.mag, P.ammo[info.ammo])
		gun.mag += n
		P.ammo[info.ammo] -= n
		P.loading = 0
		player:SetAttribute("Reload", nil)
		show(player)
	end)
end

-- a shot or a blow: the client says whom it hit, the server checks weapon, time, rounds and distance
function Bag.fire(player: Player, ids: any, aim: any)
	local P, root = S.players[player], S.root(player)
	local gun = P and P.guns[P.held]
	local info = gun and Goods.Items[gun.id]
	local now = os.clock()
	if not root or not info or type(ids) ~= "table" or typeof(aim) ~= "Vector3" or aim ~= aim or now < P.shot or now < P.loading then
		return
	end
	if info.mag then
		if gun.mag <= 0 then
			Bag.reload(player)
			return
		end
		gun.mag -= 1
	end
	P.shot = math.max(P.shot + 1 / info.rate, now) - 0.03             -- a small tolerance for the way of the message
	local hits, done = {}, {} :: { [number]: boolean }
	for i = 1, math.min(#ids, info.hits or 1) do
		local id = ids[i]
		local foe = type(id) == "number" and not done[id] and S.Horde.find(id)
		if foe then
			done[id] = true
			local d = math.sqrt((foe.x - root.Position.X) ^ 2 + (foe.z - root.Position.Z) ^ 2)
			if d <= info.range + foe.kind.wide + 6 and (not info.melee or math.abs(root.Position.Y - S.World.floor(root.Position.Z) - 3) < 8) then
				local v = info.damage * S.Base.damage() * (i == 1 and 1 or 0.6)
				if info.melee and S.have.weights then
					v *= 1.5
				elseif info.id == "shotgun" then
					v *= math.clamp(1.25 - d / info.range, 0.35, 1)
				end
				local lucky = S.rng:NextNumber() < 0.12
				if lucky then
					v *= 2
				end
				local dead = S.Horde.damage(foe, v, player)
				table.insert(hits, { foe.id, math.max(1, math.floor(v)), lucky, dead })
			end
		end
	end
	if #hits > 0 then
		S.say(player, "hits", hits)
	end
	for other in pairs(S.players) do
		if other ~= player then
			S.say(other, "shot", player, info.id, aim)
		end
	end
	show(player)
	if info.mag and gun.mag == 0 then
		Bag.reload(player)
	end
end

-- ---------------------------------------------------------------- things
-- a thing from the ground; returns true when it is taken
function Bag.take(player: Player, id: string): boolean
	local P, info = S.players[player], Goods.Items[id]
	if info.kind == "ammo" then
		local n = Bag.ammo(player, info.ammo, info.n)
		if n == 0 then
			S.note(player, "Патронов больше не влезает")
			return false
		end
		S.say(player, "got", id, n)
		return true
	elseif info.kind == "gun" then
		for i = 1, 2 do
			if P.guns[i] and P.guns[i].id == id then
				S.note(player, "Такое оружие уже есть")
				return false
			end
		end
		local old = Bag.arm(player, id)
		if old then
			local root = S.root(player)
			if root then
				S.Street.put(old, root.CFrame * CFrame.new(0, -2.9, -3))
			end
		end
		S.say(player, "got", id, 1)
		return true
	end
	if #P.bag >= S.Base.slots() then
		S.note(player, "Рюкзак полон. Отнеси вещи на склад или продай")
		return false
	end
	table.insert(P.bag, id)
	show(player)
	S.say(player, "got", id, 1)
	return true
end

-- eats, drinks, heals; returns true when the thing is gone
function Bag.eat(player: Player, id: string): boolean
	local P, info, humanoid = S.players[player], Goods.Items[id], S.human(player)
	if not info or not humanoid or humanoid.Health <= 0 or not (info.food or info.water or info.hp or info.run) then
		return false
	end
	if info.kind == "med" and humanoid.Health >= humanoid.MaxHealth and not info.run then
		S.note(player, "Ты и так здоров")
		return false
	end
	P.food = math.clamp(P.food + (info.food or 0) * (S.Base.on("stove") and 1.4 or 1), 0, 100)
	P.water = math.clamp(P.water + (info.water or 0), 0, 100)
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + (info.hp or 0))
	if info.run then
		P.run = os.clock() + info.run
	end
	S.say(player, "eat", id)
	show(player)
	return true
end

local function near(player: Player, what: string, reach: number?): boolean
	local root = S.root(player)
	for _, p in ipairs(root and S.Base.places[what] or {}) do
		if ((root :: BasePart).Position - p).Magnitude < (reach or 16) then
			return true
		end
	end
	return false
end
Bag.near = near

function Bag.refuel(player: Player)
	if S.fuel > S.Base.fuelMax() - 8 then
		S.note(player, "Бак полный")
		return
	end
	local P = S.players[player]
	local i = table.find(P.bag, "fuel")
	if i then
		table.remove(P.bag, i)
	elseif not away("fuel") then
		S.note(player, "Нет канистры. Ищи на заправках и в гаражах")
		return
	end
	S.fuel = math.min(S.Base.fuelMax(), S.fuel + 40)
	S.Base.power()
	show(player)
	S.say(player, "fuel")
end

function Bag.price(id: string): number
	return math.max(1, math.floor(Goods.Items[id].price * S.Base.trade() + 0.5))
end

-- the wishes of a client. what: a word, a: number of the place in the backpack or the name of a thing
function Bag.wish(player: Player, what: string, a: any)
	local P = S.players[player]
	local spot = type(a) == "number" and P.bag[a] or nil
	local kept = type(a) == "string" and S.stash[a] and a or nil
	if what == "use" and spot then
		if spot == "fuel" and near(player, "fuel") then
			Bag.refuel(player)
		elseif Bag.eat(player, spot) then
			table.remove(P.bag, a)
			show(player)
		end
	elseif what == "drop" and spot then
		local root = S.root(player)
		if root then
			table.remove(P.bag, a)
			S.Street.put(spot, root.CFrame * CFrame.new(0, -2.9, -3))
			show(player)
		end
	elseif what == "keep" and near(player, "stash") then         -- one thing or everything
		local all = a == "all"
		for i = #P.bag, 1, -1 do
			if all or i == a then
				if Bag.store(P.bag[i], 1) == 0 then
					S.note(player, "Склад полон. Построй стеллаж")
					break
				end
				table.remove(P.bag, i)
			end
		end
		show(player)
	elseif what == "back" and kept and near(player, "stash") then
		if #P.bag >= S.Base.slots() then
			S.note(player, "Рюкзак полон")
		elseif Goods.Items[kept].kind == "gun" then
			if away(kept) then
				local old = Bag.arm(player, kept)
				if old then
					Bag.store(old, 1)
				end
			end
		elseif away(kept) then
			table.insert(P.bag, kept)
			show(player)
		end
	elseif what == "usestash" and kept and near(player, "stash") then
		if Bag.eat(player, kept) then
			away(kept)
		end
	elseif what == "sell" and near(player, "sell") then
		local sum = 0
		if a == "all" then                                          -- everything that is good for nothing else
			for i = #P.bag, 1, -1 do
				if Goods.Items[P.bag[i]].kind == "loot" then
					sum += Bag.price(table.remove(P.bag, i) :: string)
				end
			end
			for id, n in pairs(table.clone(S.stash)) do
				if Goods.Items[id].kind == "loot" then
					sum += Bag.price(id) * n
					S.stash[id] = nil
				end
			end
			stash()
		elseif spot then
			table.remove(P.bag, a)
			sum = Bag.price(spot)
		elseif kept and away(kept) then
			sum = Bag.price(kept)
		end
		if sum > 0 then
			S.pay(sum)
			S.sold += sum
			S.say(player, "sold", sum)
		end
		show(player)
	elseif what == "hold" and type(a) == "number" and (a == 0 or a == 1 or a == 2) then
		Bag.hold(player, a)
	elseif what == "reload" then
		Bag.reload(player)
	end
end

-- ---------------------------------------------------------------- the body
function Bag.hurt(player: Player, amount: number)
	local humanoid = S.human(player)
	if humanoid and humanoid.Health > 0 then
		humanoid:TakeDamage(amount * (S.have.armor and 0.8 or 1))
		S.players[player].hurtAt = os.clock()
		S.say(player, "ouch")
	end
end

function Bag.refresh()                                          -- something was built: health, places
	for player in pairs(S.players) do
		local humanoid = S.human(player)
		if humanoid then
			local max = S.Base.health()
			if humanoid.MaxHealth ~= max then
				humanoid.Health += max - humanoid.MaxHealth
				humanoid.MaxHealth = max
			end
		end
		show(player)
	end
end

-- twice a second
function Bag.step(dt: number)
	local now = os.clock()
	for player, P in pairs(S.players) do
		local humanoid = S.human(player)
		if humanoid and humanoid.Health > 0 and P.ready then
			local calm = S.phase == "end" and 0 or 1
			P.food = math.max(0, P.food - 0.17 * dt * calm * (S.have.dining and 0.8 or 1))
			P.water = math.max(0, P.water - 0.23 * dt * calm * (S.Base.on("shower") and 0.8 or 1))
			if P.food <= 0 or P.water <= 0 then
				humanoid:TakeDamage(1.2 * dt)
				if now > (P.warned or 0) then
					P.warned = now + 14
					S.note(player, P.water <= 0 and "Ты умираешь от жажды! Выпей что-нибудь" or "Ты умираешь от голода! Поешь")
				end
			elseif P.food > 25 and P.water > 25 and now - (P.hurtAt or 0) > 5 then
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + (S.have.sofa and 2.4 or 1.5) * dt * humanoid.MaxHealth / 100)
			end
			local speed = (17 + (S.Base.on("treadmill") and 2 or 0) + (now < P.run and 5 or 0)) * ((P.food <= 0 or P.water <= 0) and 0.75 or 1)
			if humanoid.WalkSpeed ~= speed then
				humanoid.WalkSpeed = speed
			end
			show(player)
		end
	end
end

local function drops(player: Player, at: Vector3)               -- the dead one leaves the backpack
	local P = S.players[player]
	for i, id in ipairs(P.bag) do
		local a = i * 2.4
		S.Street.put(id, CFrame.new(at.X + math.cos(a) * (2 + i * 0.3), S.World.floor(at.Z) + 0.15, at.Z + math.sin(a) * (2 + i * 0.3)))
	end
	if #P.bag > 0 then
		S.note(player, "Рюкзак остался там, где ты упал")
	end
	table.clear(P.bag)
	show(player)
end

function Bag.born(player: Player, character: Model)
	local P = S.players[player]
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not P or not humanoid or not root then
		return
	end
	humanoid.MaxHealth = S.Base.health()
	humanoid.Health = humanoid.MaxHealth
	P.food, P.water, P.loading, P.sleep = math.max(P.food, 45), math.max(P.water, 45), 0, false
	if not P.guns[P.held] then
		P.held = P.guns[1] and 1 or 0
	end
	P.ready = true
	humanoid.Died:Connect(function()
		if player.Character == character and S.players[player] == P then
			P.ready = false
			drops(player, root.Position)
			S.died(player)
		end
	end)
	task.wait(0.2)
	if S.players[player] == P and player.Character == character then
		hold(player)
		show(player)
	end
end

function Bag.new(saved: any): any
	local P = { food = 90, water = 90, bag = {}, guns = {}, held = 1, ammo = { small = 0, shell = 0, big = 0 }, run = 0, shot = 0, loading = 0, ready = false, sleep = false }
	if type(saved) == "table" then
		P.food, P.water = tonumber(saved.food) or 90, tonumber(saved.water) or 90
		for i = 1, 2 do
			local g = saved.guns and saved.guns[i]
			if type(g) == "table" and Goods.Items[g.id] and Goods.Items[g.id].kind == "gun" then
				table.insert(P.guns, { id = g.id, mag = tonumber(g.mag) or 0 })
			end
		end
		for _, kind in ipairs(Goods.AmmoKinds) do
			P.ammo[kind] = saved.ammo and tonumber(saved.ammo[kind]) or 0
		end
		for _, id in ipairs(saved.bag or {}) do
			if Goods.Items[id] then
				table.insert(P.bag, id)
			end
		end
	end
	if #P.guns == 0 then
		P.guns[1] = { id = "bat", mag = 0 }
	end
	return P
end

function Bag.pack(P: any): any                                   -- for the save
	return { food = math.ceil(P.food), water = math.ceil(P.water), bag = table.clone(P.bag), ammo = table.clone(P.ammo), guns = table.clone(P.guns) }
end

function Bag.start(state: any)
	S = state
	Goods, Config, World = S.Goods, S.Config, S.World
	for _, model in ipairs(S.art:WaitForChild("Weapons"):GetChildren()) do
		local tool = Instance.new("Tool")
		tool.Name, tool.CanBeDropped, tool.RequiresHandle = model.Name, false, true
		local copy = model:Clone()
		local handle = copy:FindFirstChild("Handle") :: BasePart
		for _, part in ipairs(copy:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.Massless = false, false, true
				if part ~= handle then
					local weld = Instance.new("WeldConstraint")
					weld.Part0, weld.Part1 = handle, part
					weld.Parent = part
				end
				part.Parent = tool
			end
		end
		copy:Destroy()
		tools[model.Name] = tool
	end
	for id, n in pairs(S.stash) do                               -- a thing that is not in the game any more
		if not Goods.Items[id] or type(n) ~= "number" then
			S.stash[id] = nil
		end
	end
	stash()
end

return Bag
