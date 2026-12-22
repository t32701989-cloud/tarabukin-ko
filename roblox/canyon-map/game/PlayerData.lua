-- PlayerData: everything the server knows about a player, and saving. Used by ShopServer and GameServer.
--   * money and strength are player attributes Money and Strength (or leaderstats with the same names)
--   * bought things are names in session.items; the chosen rope and bait are attributes Rope and Bait
--   * pets are Folders in player.Pets with attributes Index, Slot, SellPrice
--   * quests: World is the last open world, Quest what is done of its quest, Album the names of all kinds ever caught
--   * clients see the list of bought things in the attribute Gear: names with "|" between them, the bought pull-up bars in
--     Bars: "1|2"
--   * daily rewards: DailyFrom is the time (GetServerTimeNow) from which the seconds of this day are counted, DailyTaken the
--     numbers of the rewards that are already taken: "1|2"
--   * the wheel: WheelNext is the time of the next free spin (0: now), Spins the bought spins, BoostMoney and BoostStrength the
--     times until which the number is doubled. Tutor is true while a new player learns the game
--   * Rebirths is how often the player has started again; Life are the kinds caught since then (nil before the first rebirth: all
--     kinds of Album count). Follow is the slot of the pet that runs beside the player
--   * decorations of the pen: Decor are the bought ones, DecorFence, DecorFloor and DecorFountain the chosen ones
--   * AwayMoney and AwaySeconds: what the pets have earned while the player was away, it is already added
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Items = Shop:WaitForChild("Items")

local SAVE_EVERY = 120
local DAY = 24 * 60 * 60
local FIRST_ROPE, FIRST_BAIT = Config.Goods.rope[1].name, Config.Goods.bait[1].name

local Data = {}
local random = Random.new()
Data.busy = function() return false end          -- GameServer: is this player training or is the rope out

-- not available in Studio until "Enable Studio Access to API Services" is on, and in an unpublished place
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("Shop_v1")
end)

local sessions = {}        -- player -> { items = { name = true }, bars = { number = true }, daily, ready, saves, busy }

-- the session of a player whose progress is already loaded
function Data.get(player)
	local session = sessions[player]
	return session and session.ready and session or nil
end

local function statValue(player, name)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return value and value:IsA("ValueBase") and value or nil
end

function Data.stat(player, name)
	local value = statValue(player, name)
	local n = value and value.Value or player:GetAttribute(name)
	return type(n) == "number" and n == n and n or 0
end

function Data.add(player, name, amount)
	local value = statValue(player, name)
	if value then
		value.Value = value.Value + amount
	else
		player:SetAttribute(name, Data.stat(player, name) + amount)
	end
end

-- money and strength from training and from pets, with all bonuses: see Config.boost
function Data.earn(player, name, amount)
	Data.add(player, name, amount * Config.boost(player, name, workspace:GetServerTimeNow()))
end

function Data.toolsNamed(player, name)
	local found = {}
	for _, container in ipairs({ player:FindFirstChildOfClass("Backpack") or false, player.Character or false }) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") and tool.Name == name then
					table.insert(found, tool)
				end
			end
		end
	end
	return found
end

-- names of the things of this kind the player has
local function owned(session, kind)
	local names = {}
	for _, item in ipairs(Config.Goods[kind]) do
		if session.items[item.name] then
			table.insert(names, item.name)
		end
	end
	return names
end

-- the chosen rope, when it is not in the backpack or in the hands
function Data.giveTools(player)
	local session = Data.get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not (session and backpack) then
		return
	end
	local rope = player:GetAttribute("Rope")
	for _, item in ipairs(Config.Goods.rope) do
		if item.name ~= rope then
			for _, tool in ipairs(Data.toolsNamed(player, item.name)) do
				tool:Destroy()
			end
		end
	end
	local model = Items:FindFirstChild(rope)
	if model and #Data.toolsNamed(player, rope) == 0 then
		model:Clone().Parent = backpack
	end
end

function Data.setItem(player, name, has)
	local session = sessions[player]
	session.items[name] = has or nil
	local names = {}
	for _, kind in ipairs({ "rope", "bait" }) do
		for _, n in ipairs(owned(session, kind)) do
			table.insert(names, n)
		end
	end
	player:SetAttribute("Gear", table.concat(names, "|"))
end

-- chooses a bought rope or bait
function Data.choose(player, item)
	player:SetAttribute(item.kind == "rope" and "Rope" or "Bait", item.name)
	Data.giveTools(player)
end

-- ------------------------------------------------------------------ pull-up bars

local function numbers(set, last)
	local list = {}
	for i = 1, last do
		if set[i] then
			table.insert(list, i)
		end
	end
	return list
end

function Data.addBar(player, index)
	local session = sessions[player]
	session.bars[index] = true
	player:SetAttribute("Bars", table.concat(numbers(session.bars, #Config.Bars), "|"))
end

-- ------------------------------------------------------------------ daily rewards

local function today()
	return math.floor(workspace:GetServerTimeNow() / DAY)
end

local function startDay(player, session, day, seconds, taken)
	session.daily = { day = day, from = workspace:GetServerTimeNow() - seconds, taken = taken }
	player:SetAttribute("DailyFrom", session.daily.from)
	player:SetAttribute("DailyTaken", table.concat(numbers(taken, #Config.Daily), "|"))
end

-- a new day has begun: everything from the start
function Data.checkDay(player)
	local session = Data.get(player)
	if session and session.daily.day ~= today() then
		startDay(player, session, today(), 0, {})
	end
end

-- takes a reward; returns true and { money = number }
function Data.takeDaily(player, index)
	Data.checkDay(player)
	local session = Data.get(player)
	local reward = type(index) == "number" and Config.Daily[index]
	if not (session and reward) or session.daily.taken[index] then
		return false, "gone"
	end
	if workspace:GetServerTimeNow() - session.daily.from < reward.minutes * 60 then
		return false, "wait"
	end
	session.daily.taken[index] = true
	player:SetAttribute("DailyTaken", table.concat(numbers(session.daily.taken, #Config.Daily), "|"))
	local money = Config.dailyMoney(index, player:GetAttribute("World") or 1)
	Data.add(player, "Money", money)
	return true, { money = money }
end

-- ------------------------------------------------------------------ pets

function Data.pets(player)
	local folder = player:FindFirstChild("Pets")
	return folder and folder:GetChildren() or {}
end

-- false when the pen is full
function Data.addPet(player, pet)
	local folder = player:FindFirstChild("Pets")
	local taken, count = {}, 0
	for _, other in ipairs(Data.pets(player)) do
		taken[other:GetAttribute("Slot") or 0] = true
		count = count + 1
	end
	if not folder or count >= Config.PenPlaces then
		return false
	end
	local slot = 1
	while taken[slot] do
		slot = slot + 1
	end
	local object = Instance.new("Folder")
	object.Name = pet.name
	object:SetAttribute("Index", pet.index)
	object:SetAttribute("Slot", slot)
	object:SetAttribute("SellPrice", pet.price)
	object.Parent = folder
	return true
end

-- ------------------------------------------------------------------ quests

-- writes a kind into the album; returns the kinds that count for quests
local function meet(player, pet)
	for _, list in ipairs({ "Album", "Life" }) do
		local names = player:GetAttribute(list) or list == "Album" and "|"
		if names and not Config.inAlbum(names, pet.name) then
			player:SetAttribute(list, names .. pet.name .. "|")
		end
	end
	return player:GetAttribute("Life") or player:GetAttribute("Album")
end

-- a pet that was not caught: from the wheel, from another player, from the boss. False when the pen is full.
-- A new kind counts for the quest "different kinds", but only a caught pet finishes a quest
function Data.receivePet(player, pet)
	if not Data.addPet(player, pet) then
		return false
	end
	local album, world = meet(player, pet), player:GetAttribute("World") or 1
	local quest = Config.Quests[world]
	if quest and quest.kind == "kinds" then
		player:SetAttribute("Quest", math.min(Config.kindsCaught(album, world), quest.need - 1))
	end
	return true
end

-- a caught pet: writes it into the album and counts it. Returns the world that is finished now (or nil)
function Data.caught(player, pet)
	local album = meet(player, pet)
	local world = player:GetAttribute("World") or 1
	local quest = Config.Quests[world]
	if not quest or not Config.questCounts(world, pet) then
		return nil
	end
	local done = quest.kind == "kinds" and Config.kindsCaught(album, world) or (player:GetAttribute("Quest") or 0) + 1
	if done < quest.need then
		player:SetAttribute("Quest", done)
		return nil
	end
	player:SetAttribute("World", world + 1)
	player:SetAttribute("Quest", 0)
	Data.add(player, "Money", quest.reward)
	return world
end

-- ------------------------------------------------------------------ the wheel of fortune

local save = nil

local function showWheel(player, session)
	player:SetAttribute("WheelNext", session.wheel.next)
	player:SetAttribute("Spins", session.wheel.spins)
end

local function boost(player, stat, seconds)
	local now = workspace:GetServerTimeNow()
	player:SetAttribute("Boost" .. stat, math.max(now, player:GetAttribute("Boost" .. stat) or 0) + seconds)
end

-- gives the prize of the last spin, once: when the wheel stands still, before the next spin and before saving
local function settle(player, session)
	local prize = session.prize
	session.prize = nil
	if not prize then
		return
	elseif prize.kind == "money" then
		Data.add(player, "Money", prize.amount)
	elseif prize.kind == "strength" then
		Data.add(player, "Strength", prize.amount)
	elseif prize.kind == "boost" then
		boost(player, prize.stat, prize.minutes * 60)
	elseif prize.kind == "pet" then
		local pet = Config.petByName[prize.name]
		if not Data.receivePet(player, pet) then          -- the pen has become full while the wheel turned
			Data.add(player, "Money", pet.price)
		end
	else
		Data.setItem(player, prize.name, true)
		task.spawn(function()                               -- the rope is not changed while the old one is out
			while sessions[player] == session and Data.busy(player) do
				task.wait(0.5)
			end
			if sessions[player] == session then
				Data.choose(player, Config.find(prize.name))
			end
		end)
	end
end

-- one turn: the free one when it is ready, otherwise a bought one. Returns true and { index, prize, full = the pen has no place }
function Data.spin(player)
	local session = Data.get(player)
	local now = workspace:GetServerTimeNow()
	if session.prize then
		return false, "wait"
	end
	if now >= session.wheel.next then
		session.wheel.next = now + Config.WheelWait
	elseif session.wheel.spins > 0 then
		session.wheel.spins = session.wheel.spins - 1
	else
		return false, "wheelWait"
	end
	local roll, index = random:NextNumber(0, 100), #Config.Wheel
	for i, field in ipairs(Config.Wheel) do
		roll = roll - field.chance
		if roll < 0 then
			index = i
			break
		end
	end
	local prize, full = Config.wheelPrize(index, player), false
	if prize.kind == "pet" then
		local list = {}
		for _, pet in ipairs(Config.petsOfWorld[math.clamp(player:GetAttribute("World") or 1, 1, #Config.Quests)]) do
			if pet.rarity == prize.rarity then
				table.insert(list, pet)
			end
		end
		local pet = list[random:NextInteger(1, #list)]
		full = #Data.pets(player) >= Config.PenPlaces
		prize = full and { kind = "money", amount = pet.price } or { kind = "pet", name = pet.name, rarity = pet.rarity }
	end
	session.prize = prize
	showWheel(player, session)
	task.delay(Config.WheelTime, function()
		if sessions[player] == session and session.prize == prize then
			settle(player, session)
		end
	end)
	return true, { index = index, prize = prize, full = full }
end

-- bought spins. The same purchase may come twice: it is given once. Returns true when it is given AND saved
function Data.buySpins(player, purchase, count)
	local session = Data.get(player)
	if not session or not (session.saves or RunService:IsStudio()) then
		return false
	end
	if not table.find(session.receipts, purchase) then
		table.insert(session.receipts, purchase)
		if #session.receipts > 50 then
			table.remove(session.receipts, 1)
		end
		session.wheel.spins = session.wheel.spins + count
		showWheel(player, session)
	end
	return save(player, session) or RunService:IsStudio()
end

-- ------------------------------------------------------------------ the tutorial

-- done: every step was really made, there is a reward; otherwise the player has skipped it
function Data.endTutor(player, done)
	local session = Data.get(player)
	if not player:GetAttribute("Tutor") then
		return false, "gone"
	end
	if done and (session.wheel.next == 0 or player:GetAttribute("Bars") == "" or (player:GetAttribute("Album") or "|") == "|"
		or #string.split(player:GetAttribute("Gear") or "", "|") < 3) then
		return false, "wait"
	end
	player:SetAttribute("Tutor", nil)
	if done then
		Data.add(player, "Money", Config.Tutor.reward)
	end
	return true, { money = done and Config.Tutor.reward or 0 }
end

-- ------------------------------------------------------------------ the pet beside the player

-- session.follow: "auto" = the strongest, "none", or the name of a kind
local function showFollow(player, session)
	local best, chosen = nil, nil
	local now = player:GetAttribute("Follow")
	for _, object in ipairs(session.follow ~= "none" and Data.pets(player) or {}) do
		local pet, slot = Config.petByName[object.Name], object:GetAttribute("Slot")
		if pet and slot then
			if not best or pet.power > best.power or pet.power == best.power and slot < best.slot then
				best = { power = pet.power, slot = slot }
			end
			if object.Name == session.follow and (not chosen or slot == now) then
				chosen = slot
			end
		end
	end
	player:SetAttribute("Follow", chosen or best and best.slot or nil)
end

-- object: a Folder in player.Pets; the pet that already runs beside the player goes home
function Data.follow(player, object)
	local session = Data.get(player)
	if typeof(object) ~= "Instance" or object.Parent ~= player:FindFirstChild("Pets") or not Config.petByName[object.Name] then
		return false, "gone"
	end
	local off = object:GetAttribute("Slot") == player:GetAttribute("Follow")
	session.follow = off and "none" or object.Name
	player:SetAttribute("Follow", not off and object:GetAttribute("Slot") or nil)
	return true, off and "off" or "on"
end

-- ------------------------------------------------------------------ decorations of the pen

local function decorNames(session)
	local list = {}
	for _, kind in ipairs(Config.DecorKinds) do
		for _, item in ipairs(Config.Decor[kind]) do
			if session.decor[item.name] and item.price > 0 then
				table.insert(list, item.name)
			end
		end
	end
	return list
end

-- buys a decoration; one that is already bought (or free) is chosen
function Data.takeDecor(player, name)
	local session = Data.get(player)
	local item = type(name) == "string" and Config.decorByName[name]
	if not item then
		return false, "gone"
	end
	local new = item.price > 0 and not session.decor[name]
	if new then
		if Data.stat(player, "Money") < item.price then
			return false, "money_low"
		end
		Data.add(player, "Money", -item.price)
		session.decor[name] = true
		player:SetAttribute("Decor", table.concat(decorNames(session), "|"))
	end
	player:SetAttribute(Config.DecorAttribute[item.kind], name)
	return true, new and "bought" or "chosen"
end

-- ------------------------------------------------------------------ rebirth

function Data.rebirth(player)
	local session = Data.get(player)
	if (player:GetAttribute("World") or 1) <= #Config.Quests then
		return false, "rebirthEarly"
	end
	if Data.busy(player) then
		return false, "rebirthBusy"
	end
	if session.prize then
		return false, "wait"
	end
	local keep = Config.Rebirth.keep
	Data.add(player, "Money", Config.StartMoney - Data.stat(player, "Money"))
	Data.add(player, "Strength", -Data.stat(player, "Strength"))
	for kind, first in pairs({ rope = FIRST_ROPE, bait = FIRST_BAIT }) do
		if not keep[kind] then
			for _, item in ipairs(Config.Goods[kind]) do
				Data.setItem(player, item.name, item.name == first)
			end
			Data.choose(player, Config.find(first))
		end
	end
	if not keep.bars then
		session.bars = {}
		player:SetAttribute("Bars", "")
	end
	local count = (player:GetAttribute("Rebirths") or 0) + 1
	player:SetAttribute("Life", "|")
	player:SetAttribute("Quest", 0)
	player:SetAttribute("Rebirths", count)
	player:SetAttribute("World", 1)
	task.spawn(save, player, session)
	return true, { count = count }
end

-- ------------------------------------------------------------------ loading and saving

-- is the progress of this player really kept? In Studio without the data store everything is allowed
function Data.keeps(player)
	local session = Data.get(player)
	return session ~= nil and (session.saves or RunService:IsStudio())
end
function Data.saveNow(player)
	task.spawn(save, player, sessions[player])
end

local function number(value, default)
	return type(value) == "number" and value == value and math.abs(value) < math.huge and value or default
end

local function names(value)
	local list = {}
	for _, name in ipairs(type(value) == "table" and value or {}) do
		if type(name) == "string" then
			table.insert(list, name)
		end
	end
	return list
end

local function load(player)
	local session = { items = {}, bars = {}, ready = false, saves = false, busy = false, wheel = { next = 0, spins = 0 }, receipts = {}, decor = {}, follow = "auto" }
	sessions[player] = session
	local data, ok = nil, false
	if store then
		for try = 1, 3 do
			ok = pcall(function()
				data = store:GetAsync("p" .. player.UserId)
			end)
			if ok or sessions[player] ~= session then
				break
			end
			task.wait(try)
		end
	end
	if sessions[player] ~= session then
		return                                  -- the player has already left
	end
	-- if reading failed, nothing is written either: old progress must not be replaced by an empty one
	session.saves = ok
	local old = type(data) == "table"
	data = old and data or {}
	Data.add(player, "Money", old and number(data.money, 0) or Config.StartMoney)
	local strength = number(data.strength, 0)
	Data.add(player, "Strength", strength)
	Data.setItem(player, FIRST_ROPE, true)
	Data.setItem(player, FIRST_BAIT, true)
	for _, list in ipairs({ names(data.knives), names(data.gear) }) do
		for _, name in ipairs(list) do
			if Config.find(name) then
				Data.setItem(player, name, true)
			elseif Config.Removed[name] then                    -- a weapon of an older version: the money comes back, and the next save does not know it
				Data.add(player, "Money", Config.Removed[name])
			end
		end
	end
	-- progress from before the bars cost money: those that this strength had opened stay open
	player:SetAttribute("Bars", "")
	local bars = type(data.bars) == "table" and data.bars or nil
	for i, bar in ipairs(Config.Bars) do
		if bars and table.find(bars, i) or not bars and strength >= bar.old then
			Data.addBar(player, i)
		end
	end
	local daily = type(data.daily) == "table" and data.daily or {}
	local same, taken = daily.day == today(), {}
	for _, index in ipairs(same and type(daily.taken) == "table" and daily.taken or {}) do
		if type(index) == "number" and Config.Daily[index] then
			taken[index] = true
		end
	end
	startDay(player, session, today(), same and math.clamp(number(daily.seconds, 0), 0, DAY) or 0, taken)
	local function chosen(name, kind, default)
		local item = Config.find(name)
		return item and item.kind == kind and session.items[name] and name or default
	end
	player:SetAttribute("Rope", chosen(data.rope, "rope", FIRST_ROPE))
	player:SetAttribute("Bait", chosen(data.bait, "bait", FIRST_BAIT))
	for _, name in ipairs(names(data.pets)) do
		if Config.petByName[name] then
			Data.addPet(player, Config.petByName[name])
		end
	end
	-- progress from before the quests: the worlds of the pets in the pen stay open
	local album, world = "|", 1
	for _, list in ipairs({ names(data.album), names(data.pets) }) do
		for _, name in ipairs(list) do
			local pet = Config.petByName[name]
			if pet and not Config.inAlbum(album, name) then
				album = album .. name .. "|"
				world = math.max(world, pet.world)
			end
		end
	end
	world = math.clamp(math.floor(number(data.world, world)), 1, #Config.Quests + 1)
	local quest = Config.Quests[world]
	local done = math.max(0, math.floor(number(data.quest, 0)))
	if quest and quest.kind == "kinds" then
		done = Config.kindsCaught(album, world)
	end
	local rebirths = math.max(0, math.floor(number(data.rebirths, 0)))
	if rebirths > 0 then
		local life = "|"
		for _, name in ipairs(names(data.life)) do
			if Config.petByName[name] and not Config.inAlbum(life, name) then
				life = life .. name .. "|"
			end
		end
		player:SetAttribute("Life", life)
		if quest and quest.kind == "kinds" then
			done = Config.kindsCaught(life, world)
		end
	end
	player:SetAttribute("Rebirths", rebirths)
	player:SetAttribute("Album", album)
	player:SetAttribute("Quest", quest and math.min(done, quest.need - 1) or 0)
	player:SetAttribute("World", world)
	local now = workspace:GetServerTimeNow()
	local wheel = type(data.wheel) == "table" and data.wheel or {}
	session.wheel.next = math.clamp(number(wheel.next, 0), 0, now + Config.WheelWait)
	session.wheel.spins = math.max(0, math.floor(number(wheel.spins, 0)))
	session.receipts = names(data.receipts)
	showWheel(player, session)
	local boosts = type(data.boosts) == "table" and data.boosts or {}
	for _, stat in ipairs({ "Money", "Strength" }) do
		local seconds = math.clamp(number(boosts[stat], 0), 0, 30 * DAY)
		if seconds > 0 then
			boost(player, stat, seconds)
		end
	end
	player:SetAttribute("Tutor", (not old or data.tutor == "on") and true or nil)
	for _, name in ipairs(names(data.decor)) do
		if Config.decorByName[name] then
			session.decor[name] = true
		end
	end
	player:SetAttribute("Decor", table.concat(decorNames(session), "|"))
	for _, kind in ipairs(Config.DecorKinds) do
		local item = type(data[kind]) == "string" and Config.decorByName[data[kind]]
		local mine = item and item.kind == kind and (item.price == 0 or session.decor[item.name])
		player:SetAttribute(Config.DecorAttribute[kind], mine and item.name or Config.Decor[kind][1].name)
	end
	session.follow = type(data.follow) == "string" and data.follow or "auto"
	showFollow(player, session)
	-- the pets have worked while the player was away
	local away = now - number(data.seen, now)
	if away >= Config.Away.from then
		local income = 0
		for _, object in ipairs(Data.pets(player)) do
			local pet = Config.petByName[object.Name]
			income = income + (pet and pet.gives == "Money" and pet.income or 0)
		end
		local sum = math.floor(income * math.min(away, Config.Away.hours * 3600) * Config.Away.share * (1 + rebirths))
		if sum > 0 then
			Data.add(player, "Money", sum)
			player:SetAttribute("AwaySeconds", math.floor(away))
			player:SetAttribute("AwayMoney", sum)
		end
	end
	session.ready = true
	Data.giveTools(player)
end

-- returns true when everything is written
save = function(player, session)
	if not (session and session.ready and session.saves) then
		return false
	end
	if sessions[player] == session then
		settle(player, session)
	end
	local now = workspace:GetServerTimeNow()
	local function rest(stat)                                -- seconds of a bonus: they do not run while the player is away
		return math.max(0, math.floor((player:GetAttribute("Boost" .. stat) or 0) - now))
	end
	local gear = owned(session, "rope")
	for _, name in ipairs(owned(session, "bait")) do
		table.insert(gear, name)
	end
	local pets = {}
	for _, pet in ipairs(Data.pets(player)) do
		if Config.petByName[pet.Name] then
			table.insert(pets, pet.Name)
		end
	end
	local data = {
		money = Data.stat(player, "Money"), strength = Data.stat(player, "Strength"),
		gear = gear, rope = player:GetAttribute("Rope"), bait = player:GetAttribute("Bait"), pets = pets,
		world = player:GetAttribute("World"), quest = player:GetAttribute("Quest"), album = string.split(player:GetAttribute("Album") or "", "|"),
		bars = numbers(session.bars, #Config.Bars),
		daily = {
			day = session.daily.day, seconds = math.floor(workspace:GetServerTimeNow() - session.daily.from), taken = numbers(session.daily.taken, #Config.Daily),
		},
		wheel = { next = session.wheel.next, spins = session.wheel.spins }, receipts = table.clone(session.receipts),
		boosts = { Money = rest("Money"), Strength = rest("Strength") }, tutor = player:GetAttribute("Tutor") and "on" or "off",
		rebirths = player:GetAttribute("Rebirths") or 0, life = string.split(player:GetAttribute("Life") or "", "|"), seen = math.floor(now),
		decor = decorNames(session), fence = player:GetAttribute("DecorFence"), floor = player:GetAttribute("DecorFloor"), fountain = player:GetAttribute("DecorFountain"),
		follow = session.follow,
	}
	local ok, message = pcall(function()
		store:SetAsync("p" .. player.UserId, data)
	end)
	if not ok then
		warn("PlayerData: progress of " .. player.Name .. " was not saved: " .. tostring(message))
	end
	return ok
end

local function join(player)
	if sessions[player] then
		return
	end
	if not player:FindFirstChild("Pets") then
		local pets = Instance.new("Folder")
		pets.Name = "Pets"
		pets.Parent = player
	end
	local function pets()                       -- the pet beside the player may be sold, a better one may have come
		if Data.get(player) then
			showFollow(player, sessions[player])
		end
	end
	player.Pets.ChildAdded:Connect(pets)
	player.Pets.ChildRemoved:Connect(pets)
	player.CharacterAdded:Connect(function()
		task.wait()                             -- the new Backpack is filled from StarterPack first
		Data.giveTools(player)
	end)
	load(player)
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	if session and session.ready then
		settle(player, session)
	end
	sessions[player] = nil
	save(player, session)
end)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(join, player)
end
game:BindToClose(function()
	local waiting = 0
	for player, session in pairs(sessions) do
		waiting = waiting + 1
		task.spawn(function()
			save(player, session)
			waiting = waiting - 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
end)
task.spawn(function()
	while true do
		task.wait(SAVE_EVERY)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(save, player, sessions[player])
		end
	end
end)

return Data
