--!strict
-- The bunker: gate, pads, builds, power, what it gives in the morning. ServerScriptService.Story.Base
local ServerStorage = game:GetService("ServerStorage")

local Base = {}
local S: any
local Builds: any, Foes: any, Goods: any, Config: any

local shelter: Folder, models: Folder, pads: Folder
local leaves: { { part: BasePart, home: CFrame, side: number } } = {}
local block: BasePart
local slide, wanted = 0, 0                                       -- 0 = the gate is shut, 1 = open
local prompts: { [string]: { ProximityPrompt } } = {}
local standing: { [Player]: { id: string, since: number, bought: boolean } } = {}
Base.places = {} :: { [string]: { Vector3 } }                    -- where the bed, the stash ... are

function Base.on(id: string): boolean
	return S.have[id] == true and (not Builds.ById[id].use or S.power)
end

local function encode(t: { [string]: any }): string
	local out = {}
	for id, v in pairs(t) do
		table.insert(out, v == true and id or id .. ":" .. v)
	end
	table.sort(out)
	return table.concat(out, ",")
end

-- ---------------------------------------------------------------- numbers
function Base.gateMax(): number
	return math.floor(420 * 1.17 ^ (S.level.gate or 0))
end
function Base.slots(): number
	return 3 + (S.level.pack or 0) + (S.have.wardrobe and 1 or 0)
end
function Base.room(): number
	local n = 20
	for id, more in pairs({ shelf1 = 15, shelf2 = 15, shelf3 = 25, shelf4 = 25, pantry = 30, pallet = 50 }) do
		n += S.have[id] and more or 0
	end
	return n
end
function Base.damage(): number
	return 1.13 ^ (S.level.damage or 0)
end
function Base.health(): number
	return 100 + (S.level.health or 0) * 10 + (S.have.bag and 25 or 0) + (S.have.bunk2 and 25 or 0)
end
function Base.fuelMax(): number
	return S.have.tank and 200 or 100
end
function Base.trade(): number                                    -- the sale price of the machine in the hall
	local _, _, pay = Foes.power(S.day)
	return pay * 1.06 ^ (S.level.price or 0)
end
function Base.ammoMax(kind: string): number
	return Goods.AmmoMax[kind] * (S.have.ammostore and 2 or 1)
end

-- ---------------------------------------------------------------- power
local function lights()
	for _, model in ipairs(models:GetChildren()) do
		for _, o in ipairs(model:GetDescendants()) do
			if o:IsA("Light") then
				o.Enabled = S.power
				local part = o.Parent
				if part and part:IsA("BasePart") then
					part.Material = S.power and Enum.Material.Neon or Enum.Material.SmoothPlastic
				end
			end
		end
	end
end

function Base.power(quiet: boolean?)
	local before = S.power
	local give, use = Builds.power(S.have, S.fuel > 0)
	S.power = give > 0 and give >= use
	S.set("Give", give)
	S.set("Use", use)
	S.set("Power", S.power)
	S.set("Fuel", math.ceil(S.fuel))
	S.set("FuelMax", Base.fuelMax())
	if before ~= S.power then
		lights()
		if not quiet and before ~= nil then
			S.note(nil, S.power and "Свет снова есть" or "Свет погас: кончилось топливо. Нужна канистра")
		end
	end
end

function Base.burn(dt: number)
	if S.fuel <= 0 then
		return
	end
	local rate = (S.have.gen1 and 12 or 0) + (S.have.gen2 and 16 or 0) + (S.have.gen3 and 22 or 0)
	rate *= (S.have.batt1 and 0.67 or 1) * (S.have.batt2 and 0.67 or 1)
	if rate > 0 then
		local old = math.ceil(S.fuel)
		S.fuel = math.max(0, S.fuel - rate * dt / 200)
		if S.fuel == 0 then
			Base.power()
		elseif math.ceil(S.fuel) ~= old then
			S.set("Fuel", math.ceil(S.fuel))
		end
	end
end

-- ---------------------------------------------------------------- the gate
local function gateText()
	for _, p in ipairs(prompts.gate or {}) do
		p.ActionText = S.closed and "Открыть ворота" or "Закрыть ворота"
		p.Enabled = not S.broken
	end
	for _, p in ipairs(prompts.repair or {}) do
		p.Enabled = S.gate < Base.gateMax()
		p.ActionText = "Починить за " .. Base.repairPrice()
	end
	S.set("Closed", S.closed)
	S.set("Broken", S.broken)
	S.set("Gate", math.ceil(S.gate))
	S.set("GateMax", Base.gateMax())
end

function Base.repairPrice(): number
	local _, _, pay = Foes.power(S.day)
	return math.max(1, math.ceil((1 - S.gate / Base.gateMax()) * 45 * pay * (S.broken and 1.3 or 1)))
end

local moving = false
local function move()
	if moving then
		return
	end
	moving = true
	task.spawn(function()
		while slide ~= wanted do
			slide = wanted > slide and math.min(wanted, slide + 0.08) or math.max(wanted, slide - 0.08)
			for _, l in ipairs(leaves) do
				l.part.CFrame = l.home + Vector3.new(l.side * 7.2 * slide, 0, 0)
			end
			task.wait(0.05)
		end
		moving = false
	end)
end

function Base.gate(closed: boolean): boolean
	if S.broken or S.closed == closed then
		return false
	end
	if closed then                                              -- nobody is squeezed between the leaves
		for player in pairs(S.players) do
			local root = S.root(player)
			if root and math.abs(root.Position.Z + 2.7) < 1.6 and math.abs(root.Position.X) < 7.4 then
				S.note(player, "Отойди от ворот")
				return false
			end
		end
	end
	S.closed = closed
	block.CanCollide, wanted = closed, closed and 0 or 1
	move()
	gateText()
	S.say(nil, "gate", closed)
	return true
end

function Base.hurt(amount: number)
	if not S.closed or S.broken then
		return
	end
	S.gate = math.max(0, S.gate - amount)
	if S.gate == 0 then
		S.broken, S.closed = true, false
		block.CanCollide, wanted = false, 1
		move()
		S.note(nil, "ВОРОТА СЛОМАНЫ! Почини их у жёлтой кнопки")
		S.say(nil, "broken")
	end
	gateText()
end

function Base.repair(player: Player?, part: number?)
	local max = Base.gateMax()
	if S.gate >= max then
		return
	end
	if player then
		local price = Base.repairPrice()
		if S.money < price then
			S.note(player, "Не хватает " .. price - S.money .. " монет")
			return
		end
		S.pay(-price)
		S.gate = max
		S.say(nil, "repair")
	else
		S.gate = math.min(max, S.gate + max * (part or 1))
	end
	S.broken = false
	gateText()
end

-- ---------------------------------------------------------------- building
local function prompt(part: BasePart, name: string, action: string, thing: string, key: Enum.KeyCode, hold: number, fn: (Player) -> ())
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText, p.ObjectText = action, thing
	p.KeyboardKeyCode, p.HoldDuration = key, hold
	p.MaxActivationDistance, p.RequiresLineOfSight = 11, false
	p.Parent = part
	prompts[name] = prompts[name] or {}
	table.insert(prompts[name], p)
	Base.places[name] = Base.places[name] or {}
	table.insert(Base.places[name], part.Position)
	p.Triggered:Connect(function(player)
		if S.players[player] and S.root(player) then
			fn(player)
		end
	end)
	return p
end

local function uses(root: Instance)
	for _, o in ipairs(root:GetDescendants()) do
		if o:IsA("BasePart") and string.sub(o.Name, 1, 4) == "Use_" then
			local what = string.sub(o.Name, 5)
			if what == "gate" then
				prompt(o, "gate", "Закрыть ворота", "Ворота", Enum.KeyCode.E, 0, function()
					Base.gate(not S.closed)
				end)
				local second = prompt(o, "repair", "Починить", "Ворота", Enum.KeyCode.R, 0.6, function(player)
					Base.repair(player)
				end)
				second.UIOffset = Vector2.new(0, 74)
			elseif what == "bed" then
				prompt(o, "bed", "Лечь спать", "Кровать", Enum.KeyCode.E, 0.4, S.sleep)
			elseif what == "stash" then
				prompt(o, "stash", "Открыть", "Общий склад", Enum.KeyCode.E, 0, function(player)
					S.say(player, "open", "stash")
				end)
			elseif what == "sell" then
				prompt(o, "sell", "Продать вещи", "Автомат", Enum.KeyCode.E, 0, function(player)
					S.say(player, "open", "sell")
				end)
			elseif what == "shop" then
				prompt(o, "shop", "Купить оружие", "Стойка", Enum.KeyCode.E, 0, function(player)
					S.say(player, "open", "shop")
				end)
			elseif what == "map" then
				prompt(o, "map", "Посмотреть", "Карта", Enum.KeyCode.E, 0, function(player)
					S.say(player, "open", "map")
				end)
			elseif what == "fuel" then
				prompt(o, "fuel", "Залить канистру", "Генератор", Enum.KeyCode.E, 0.4, function(player)
					S.Bag.refuel(player)
				end)
			elseif what == "heal" then
				prompt(o, "heal", "Лечиться", "Кушетка", Enum.KeyCode.E, 1, function(player)
					local humanoid = S.human(player)
					if not Base.on("couch") then
						S.note(player, "Нет электричества")
					elseif humanoid then
						humanoid.Health = humanoid.MaxHealth
						S.say(player, "heal")
					end
				end)
			end
		end
	end
end

local store: Folder
local function stand(id: string)
	local source = store:FindFirstChild(id)
	if source then
		local model = source:Clone()
		model.Parent = models
		uses(model)
		S.Horde.wall(id)
	end
	local one = Builds.ById[id]
	if one.room then
		local door = shelter:FindFirstChild("Plugs"):FindFirstChild("Door_" .. id)
		if door then
			door:Destroy()
		end
		S.Horde.door(id)
		for k = 1, Builds.depth(S.have) - 1 do
			local rock = shelter:FindFirstChild("Plugs"):FindFirstChild("Rock_" .. k)
			if rock then
				rock:Destroy()
				S.Horde.rock(k)
			end
		end
	end
end

local function publish()
	S.set("Have", encode(S.have))
	S.set("Levels", encode(S.level))
	S.set("Slots", Base.slots())
	S.set("Room", Base.room())
end

function Base.buy(player: Player, id: string): boolean
	local one = Builds.ById[id]
	if not one or not table.find(Builds.open(S.have, S.level, S.day), id) then
		return false
	end
	local level = S.level[id] or 0
	local price = Builds.price(id, level)
	if S.money < price then
		S.say(player, "poor", price - S.money)
		return false
	end
	if one.use then
		local give, use = Builds.power(S.have, true)
		if give < use + one.use then
			S.note(player, "Не хватает энергии: нужно ещё " .. use + one.use - give .. ". Построй генератор")
			return false
		end
	end
	S.pay(-price)
	if one.level then
		S.level[id] = level + 1
		if id == "gate" then
			S.gate = S.broken and S.gate or S.gate + Base.gateMax() - math.floor(420 * 1.17 ^ level)
			gateText()
		end
	else
		S.have[id] = true
		stand(id)
		if id == "gen1" then
			S.fuel = math.max(S.fuel, 60)
		end
		Base.power(true)
		lights()
	end
	S.built += 1
	publish()
	S.Bag.refresh()
	S.say(nil, "built", id, player.DisplayName)
	return true
end

-- whoever steps on a pad buys; for levels it goes on while he stands there
function Base.step()
	for player in pairs(S.players) do
		local root = S.root(player)
		local on: string? = nil
		if root and root.Position.Z < 0 and root.Position.Y < 8 then
			for _, pad in ipairs(pads:GetChildren()) do
				local p = (pad :: BasePart).Position
				if math.abs(p.X - root.Position.X) < 2.6 and math.abs(p.Z - root.Position.Z) < 2.6 then
					on = string.sub(pad.Name, 5)
					break
				end
			end
		end
		local was = standing[player]
		if not on then
			standing[player] = nil
		elseif not was or was.id ~= on then
			standing[player] = { id = on, since = os.clock(), bought = false }
		elseif not was.bought and os.clock() - was.since > 0.25 then
			was.bought = true
			local done = Base.buy(player, on)
			if done and Builds.ById[on].level then
				was.since, was.bought = os.clock() + 0.7, false
			end
		end
	end
end

-- ---------------------------------------------------------------- the morning
local CROPS = { crop1 = "corn", crop2 = "carrot", crop3 = "potato", crop4 = "apple", crop5 = "pear", crop6 = "orange" }

-- returns lines for the report
function Base.morning(): { string }
	local lines = {}
	local _, _, pay = Foes.power(S.day)
	local income = 0
	for id, sum in pairs({ drill1 = 120, drill2 = 160, drill3 = 260 }) do
		if Base.on(id) then
			income += sum * pay
		end
	end
	local extra = (Base.on("jukebox") and 0.05 or 0) + (Base.on("tv") and 0.1 or 0)
	income = math.floor(income * (1 + extra) + S.nightMoney * extra)
	if income > 0 then
		S.pay(income)
		table.insert(lines, "Доход бункера: +" .. income)
	end
	local got = {}
	local function give(id: string, n: number)
		local put = S.Bag.store(id, n)
		if put > 0 then
			table.insert(got, Goods.Items[id].name .. " ×" .. put)
		end
	end
	for id, crop in pairs(CROPS) do
		if Base.on(id) then
			give(crop, S.have.compost and 2 or 1)
		end
	end
	if Base.on("fridge") then
		give(({ "sausage", "cheese", "soup", "milk" })[S.day % 4 + 1], 1)
	end
	local water = (Base.on("sink") and 1 or 0) + (Base.on("filter1") and 2 or 0) + (Base.on("filter2") and 2 or 0) + (Base.on("filter3") and 3 or 0)
	if water > 0 then
		give("water", water)
	end
	if S.have.cistern then
		give("bigwater", 1)
	end
	if S.have.medcab and S.day % 2 == 0 then
		give("medkit", 1)
	end
	if #got > 0 then
		table.insert(lines, "На склад: " .. table.concat(got, ", "))
	end
	if Base.on("press") then
		S.Bag.ammoAll("small", 24)
	end
	if Base.on("lathe") then
		S.Bag.ammoAll("shell", 8)
		S.Bag.ammoAll("big", 18)
	end
	if S.have.toolwall and S.gate < Base.gateMax() then
		Base.repair(nil, 0.3)
	end
	gateText()
	return lines
end

function Base.day()                                             -- the number of the day on the boards
	for _, o in ipairs(shelter:GetDescendants()) do
		if o:IsA("TextLabel") and o.Name == "Day" then
			o.Text = tostring(S.day)
		end
	end
	publish()
	gateText()
	Base.power(true)
end

function Base.start(state: any)
	S = state
	Builds, Foes, Goods, Config = S.Builds, S.Foes, S.Goods, S.Config
	store = ServerStorage:WaitForChild("StoryMap"):WaitForChild("Builds") :: Folder
	shelter = ServerStorage.StoryMap:WaitForChild("Shelter"):Clone()
	models = Instance.new("Folder")
	models.Name = "Builds"
	models.Parent = shelter
	pads = shelter:FindFirstChild("Pads") :: Folder
	local gate = shelter:FindFirstChild("Gate") :: Instance
	block = gate:FindFirstChild("Block") :: BasePart
	for name, side in pairs({ GateL = -1, GateR = 1 }) do
		for _, o in ipairs((gate:FindFirstChild(name) :: Instance):GetDescendants()) do
			if o:IsA("BasePart") then
				table.insert(leaves, { part = o, home = o.CFrame, side = side })
			end
		end
	end
	uses(shelter)
	shelter.Parent = workspace
	for _, one in ipairs(Builds.List) do
		if S.have[one.id] then
			stand(one.id)
		end
	end
	S.gate = math.clamp(S.gate or Base.gateMax(), 1, Base.gateMax())
	S.closed, S.broken = true, false
	Base.power(true)
	lights()
	publish()
	gateText()
end

function Base.gone(player: Player)
	standing[player] = nil
end

return Base
