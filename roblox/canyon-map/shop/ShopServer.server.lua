-- ShopServer: buying and selling. The server owns the prices, the money and the list of bought knives;
-- a client only says what it wants. Bought knives come back after every respawn.
--   * money is player attribute Money (or leaderstats.Money when the game has it)
--   * pets for sale are the children of player.Pets with a number attribute SellPrice
--   * money and knives are kept in a DataStore
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Items = Shop:WaitForChild("Items")
local Action = Shop:WaitForChild("Action")
local NumberFormat = require(ReplicatedStorage:WaitForChild("GameGui"):WaitForChild("NumberFormat"))

local BOARD_ROWS = 8
local SAVE_EVERY = 120

local place = workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn")
local stalls = place:WaitForChild("Shops")

-- not available in Studio until "Enable Studio Access to API Services" is on, and in an unpublished place
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("Shop_v1")
end)

local sessions = {}        -- player -> { knives = { name = true }, ready, saves, busy }

local function statValue(player, name)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return value and value:IsA("ValueBase") and value or nil
end

local function getStat(player, name)
	local value = statValue(player, name)
	local n = value and value.Value or player:GetAttribute(name)
	return type(n) == "number" and n == n and n or 0
end

local function addMoney(player, amount)
	local value = statValue(player, "Money")
	if value then
		value.Value = value.Value + amount
	else
		player:SetAttribute("Money", getStat(player, "Money") + amount)
	end
end

local function toolsNamed(player, name)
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

-- every bought knife that is not in the backpack or in the hands
local function giveKnives(player)
	local session = sessions[player]
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not (session and session.ready and backpack) then
		return
	end
	for _, item in ipairs(Config.Goods) do
		local model = session.knives[item.name] and Items:FindFirstChild(item.name)
		if model and #toolsNamed(player, item.name) == 0 then
			model:Clone().Parent = backpack
		end
	end
end

local function load(player)
	local session = { knives = {}, ready = false, saves = false, busy = false }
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
	local money = Config.StartMoney
	if type(data) == "table" then
		money = type(data.money) == "number" and data.money == data.money and data.money or 0
		for _, name in ipairs(type(data.knives) == "table" and data.knives or {}) do
			if Config.find(name) then
				session.knives[name] = true
			end
		end
	end
	addMoney(player, money)
	session.ready = true
	giveKnives(player)
end

local function save(player, session)
	if not (session and session.ready and session.saves) then
		return
	end
	local knives = {}
	for _, item in ipairs(Config.Goods) do
		if session.knives[item.name] then
			table.insert(knives, item.name)
		end
	end
	local data = { money = getStat(player, "Money"), knives = knives }
	local ok, message = pcall(function()
		store:SetAsync("p" .. player.UserId, data)
	end)
	if not ok then
		warn("ShopServer: progress of " .. player.Name .. " was not saved: " .. tostring(message))
	end
end

local function near(player, mode)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for name, stall in pairs(Config.Stalls) do
		local model = stall.mode == mode and stalls:FindFirstChild(name)
		local zone = model and model:FindFirstChild("Zone")
		if root and zone and (root.Position - zone.Position).Magnitude <= Config.Reach then
			return true
		end
	end
	return false
end

local actions = {}

function actions.buy(player, session, name)
	local item = type(name) == "string" and Config.find(name)
	if not item or session.knives[name] or not Items:FindFirstChild(name) then
		return false, "gone"
	end
	if getStat(player, "Money") < item.price then
		return false, "money_low"
	end
	addMoney(player, -item.price)
	session.knives[name] = true
	giveKnives(player)
	return true
end

function actions.sellKnife(player, session, name)
	local item = type(name) == "string" and Config.find(name)
	if not item or not session.knives[name] then
		return false, "gone"
	end
	session.knives[name] = nil
	for _, tool in ipairs(toolsNamed(player, name)) do
		tool:Destroy()
	end
	addMoney(player, Config.sellPrice(item))
	return true, Config.sellPrice(item)
end

function actions.sellPet(player, _, pet)
	local pets = player:FindFirstChild("Pets")
	if typeof(pet) ~= "Instance" or not pets or pet.Parent ~= pets then
		return false, "gone"
	end
	local price = Config.petPrice(pet)
	if not price then
		return false, "gone"
	end
	pet:Destroy()
	addMoney(player, price)
	return true, price
end

Action.OnServerInvoke = function(player, mode, what)
	local session = sessions[player]
	local action = type(mode) == "string" and actions[mode]
	if not action then
		return false, "gone"
	end
	if not (session and session.ready) or session.busy then
		return false, "wait"
	end
	if not near(player, mode) then
		return false, "far"
	end
	session.busy = true
	local ok, done, info = pcall(action, player, session, what)
	session.busy = false
	if not ok then
		warn("ShopServer: " .. tostring(done))
		return false, "wait"
	end
	return done, info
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
		giveKnives(player)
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

-- leader boards of the players on this server
local function fillBoards()
	for _, board in ipairs(place.Leaderboards:GetChildren()) do
		local rows = board:FindFirstChild("Rows")
		local gui = rows and rows:FindFirstChild("List")
		local label = gui and gui:FindFirstChild("Label")
		if label then
			local list = {}
			for _, player in ipairs(Players:GetPlayers()) do
				table.insert(list, { name = player.DisplayName, value = getStat(player, board.Name) })
			end
			table.sort(list, function(a, b)
				if a.value ~= b.value then
					return a.value > b.value
				end
				return a.name < b.name
			end)
			local lines = {}
			for i = 1, BOARD_ROWS do
				lines[i] = i .. ".  " .. (list[i] and (list[i].name .. "  " .. NumberFormat.short(list[i].value)) or "—")
			end
			label.Text = table.concat(lines, "\n")
		end
	end
end
task.spawn(function()
	place:WaitForChild("Leaderboards")
	while true do
		fillBoards()
		task.wait(3)
	end
end)
