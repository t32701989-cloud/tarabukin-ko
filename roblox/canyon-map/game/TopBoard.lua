-- TopBoard: the leader boards on the spawn: the best players of all servers and of all time. Used by ShopServer.
-- The biggest number a player has ever had is kept in session.best (PlayerData saves it) and in the ordered data stores
-- Top_Money_1, Top_Coins_1, Top_Strength_1; the last number is Config.TopVersion. Without the data stores (Studio without access) the boards
-- show the players of this server.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shop"):WaitForChild("Config"))
local Data = require(ServerScriptService:WaitForChild("PlayerData"))
local NumberFormat = require(ReplicatedStorage:WaitForChild("GameGui"):WaitForChild("NumberFormat"))

local ROWS = 8
local WRITE, READ = 120, 60      -- seconds between two times
local MOST = 9e18                -- an ordered data store keeps whole numbers up to 2^63

local TopBoard = {}
local stores, top = {}, {}       -- stat -> ordered data store; stat -> { { id, value } }
local mine = {}                  -- player -> { id, best = session.best, sent = { stat = value } }
local names = {}                 -- UserId -> name

for _, stat in ipairs(Data.TOP) do
	top[stat] = {}
	pcall(function()
		stores[stat] = DataStoreService:GetOrderedDataStore("Top_" .. stat .. "_" .. Config.TopVersion)
	end)
end

-- the numbers of the players who are here now
local function measure()
	for _, player in ipairs(Players:GetPlayers()) do
		local session = Data.get(player)
		if session then
			mine[player] = mine[player] or { id = player.UserId, best = session.best, sent = {} }
			names[player.UserId] = player.DisplayName
			for _, stat in ipairs(Data.TOP) do
				session.best[stat] = math.max(session.best[stat] or 0, math.floor(math.clamp(Data.stat(player, stat), 0, MOST)))
			end
		end
	end
end

local function write(record)
	if record.id <= 0 then                                    -- a test player of Studio
		return
	end
	for _, stat in ipairs(Data.TOP) do
		local value = record.best[stat] or 0
		if stores[stat] and value > (record.sent[stat] or 0) then
			local ok = pcall(function()
				stores[stat]:UpdateAsync(tostring(record.id), function(old)
					return math.max(type(old) == "number" and old or 0, value)      -- never smaller
				end)
			end)
			if ok then
				record.sent[stat] = value
			end
		end
	end
end

local function nameOf(id)
	if not names[id] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(id)
		end)
		if not ok then
			return "Игрок"                                      -- asked again next time
		end
		names[id] = name
	end
	return names[id]
end

local function read()
	for _, stat in ipairs(Data.TOP) do
		pcall(function()
			local list = {}
			for _, entry in ipairs(stores[stat]:GetSortedAsync(false, ROWS):GetCurrentPage()) do
				local id = tonumber(entry.key)
				if id then
					nameOf(id)
					table.insert(list, { id = id, value = entry.value })
				end
			end
			top[stat] = list
		end)
	end
end

local function fill(folder)
	for _, board in ipairs(folder:GetChildren()) do
		local rows = board:FindFirstChild("Rows")
		local gui = rows and rows:FindFirstChild("List")
		local label = gui and gui:FindFirstChild("Label")
		if label and top[board.Name] then
			local list, place = {}, {}
			for _, entry in ipairs(top[board.Name]) do
				place[entry.id] = { id = entry.id, value = entry.value }
				table.insert(list, place[entry.id])
			end
			for player, record in pairs(mine) do                  -- the players of this server are always up to date
				local value = record.best[board.Name] or 0
				if player.Parent and value > 0 then
					if place[record.id] then
						place[record.id].value = math.max(place[record.id].value, value)
					else
						table.insert(list, { id = record.id, value = value })
					end
				end
			end
			table.sort(list, function(a, b)
				if a.value ~= b.value then
					return a.value > b.value
				end
				return a.id < b.id
			end)
			local lines = { Config.Text.topAll }
			for i = 1, ROWS do
				local entry = list[i]
				lines[i + 1] = i .. ".  " .. (entry and (names[entry.id] or "Игрок") .. "  " .. NumberFormat.short(entry.value) or "—")
			end
			label.Text = table.concat(lines, "\n")
		end
	end
end

function TopBoard.start(folder)
	Players.PlayerRemoving:Connect(function(player)
		local record = mine[player]
		mine[player] = nil
		if record then
			write(record)
		end
	end)
	game:BindToClose(function()
		measure()
		local waiting = 0
		for _, record in pairs(mine) do
			waiting = waiting + 1
			task.spawn(function()
				write(record)
				waiting = waiting - 1
			end)
		end
		while waiting > 0 do
			task.wait()
		end
	end)
	task.spawn(function()
		while true do
			measure()
			fill(folder)
			task.wait(3)
		end
	end)
	task.spawn(function()
		while true do
			read()
			task.wait(READ)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(WRITE)
			for _, record in pairs(table.clone(mine)) do
				write(record)
			end
		end
	end)
end

return TopBoard
