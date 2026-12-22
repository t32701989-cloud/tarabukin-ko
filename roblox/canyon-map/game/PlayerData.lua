-- PlayerData: everything the server knows about a player, and saving. Used by ShopServer and GameServer.
--   * money and strength are player attributes Money and Strength (or leaderstats with the same names)
--   * bought things are names in session.items; the chosen rope and bait are attributes Rope and Bait
--   * pets are Folders in player.Pets with attributes Index, Slot, SellPrice
--   * quests: World is the last open world, Quest what is done of its quest, Album the names of all kinds ever caught
--   * clients see the list of bought things in the attribute Gear: names with "|" between them, the bought pull-up bars in
--     Bars: "1|2"
--   * daily rewards: DailyFrom is the time (GetServerTimeNow) from which the seconds of this day are counted, DailyTaken the
--     numbers of the rewards that are already taken: "1|2"
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Items = Shop:WaitForChild("Items")

local SAVE_EVERY = 120
local DAY = 24 * 60 * 60
local FIRST_ROPE, FIRST_BAIT = Config.Goods.rope[1].name, Config.Goods.bait[1].name

local Data = {}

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

-- names of the things of this kind the player has, gifts too
local function owned(session, kind)
	local names = {}
	for _, list in ipairs({ Config.Goods[kind], kind == "weapon" and Config.Gifts or {} }) do
		for _, item in ipairs(list) do
			if session.items[item.name] then
				table.insert(names, item.name)
			end
		end
	end
	return names
end

-- every bought weapon and the chosen rope that are not in the backpack or in the hands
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
	local wanted = owned(session, "weapon")
	table.insert(wanted, rope)
	for _, name in ipairs(wanted) do
		local model = Items:FindFirstChild(name)
		if model and #Data.toolsNamed(player, name) == 0 then
			model:Clone().Parent = backpack
		end
	end
end

function Data.setItem(player, name, has)
	local session = sessions[player]
	session.items[name] = has or nil
	local names = {}
	for _, kind in ipairs({ "weapon", "rope", "bait" }) do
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

-- takes a reward; returns true and { money = number } or { weapon = name }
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
	if reward.weapon and not session.items[reward.weapon] then
		Data.setItem(player, reward.weapon, true)
		Data.giveTools(player)
		return true, { weapon = reward.weapon }
	end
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

-- a caught pet: writes it into the album and counts it. Returns the world that is finished now (or nil)
function Data.caught(player, pet)
	local album = player:GetAttribute("Album") or "|"
	if not Config.inAlbum(album, pet.name) then
		album = album .. pet.name .. "|"
		player:SetAttribute("Album", album)
	end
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

-- ------------------------------------------------------------------ loading and saving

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
	local session = { items = {}, bars = {}, ready = false, saves = false, busy = false }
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
			elseif Config.Removed[name] then                    -- a knife of an older version: the money comes back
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
	player:SetAttribute("Album", album)
	player:SetAttribute("Quest", quest and math.min(done, quest.need - 1) or 0)
	player:SetAttribute("World", world)
	session.ready = true
	Data.giveTools(player)
end

local function save(player, session)
	if not (session and session.ready and session.saves) then
		return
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
		money = Data.stat(player, "Money"), strength = Data.stat(player, "Strength"), knives = owned(session, "weapon"),
		gear = gear, rope = player:GetAttribute("Rope"), bait = player:GetAttribute("Bait"), pets = pets,
		world = player:GetAttribute("World"), quest = player:GetAttribute("Quest"), album = string.split(player:GetAttribute("Album") or "", "|"),
		bars = numbers(session.bars, #Config.Bars),
		daily = {
			day = session.daily.day, seconds = math.floor(workspace:GetServerTimeNow() - session.daily.from), taken = numbers(session.daily.taken, #Config.Daily),
		},
	}
	local ok, message = pcall(function()
		store:SetAsync("p" .. player.UserId, data)
	end)
	if not ok then
		warn("PlayerData: progress of " .. player.Name .. " was not saved: " .. tostring(message))
	end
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
	player.CharacterAdded:Connect(function()
		task.wait()                             -- the new Backpack is filled from StarterPack first
		Data.giveTools(player)
	end)
	load(player)
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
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
