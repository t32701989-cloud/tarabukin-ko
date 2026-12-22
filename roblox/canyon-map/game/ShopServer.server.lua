-- ShopServer: buying, choosing and selling at the stalls, daily rewards, the wheel of fortune and its spins for Robux, decorations of the
-- pen, rebirth, exchange of pets (Trade), friends on the server, the leader boards and the stand with the next update. The server owns the prices, the
-- money and the list of bought things; a client only says what it wants.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Action, Play = Shop:WaitForChild("Action"), Shop:WaitForChild("Play")
local Data = require(ServerScriptService:WaitForChild("PlayerData"))
local Trade = require(ServerScriptService:WaitForChild("Trade"))
local NumberFormat = require(ReplicatedStorage:WaitForChild("GameGui"):WaitForChild("NumberFormat"))

local BOARD_ROWS = 8

local place = workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn")
local stalls = place:WaitForChild("Shops")

-- true when the player stands at a stall that does this (and sells this kind of goods)
local function near(player, mode, kind)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for name, stall in pairs(Config.Stalls) do
		local model = stall.mode == mode and stall.kind == kind and stalls:FindFirstChild(name)
		local zone = model and model:FindFirstChild("Zone")
		if root and zone and (root.Position - zone.Position).Magnitude <= Config.Reach then
			return true
		end
	end
	return false
end

local actions = {}

-- buys a thing; a rope or a bait that is already bought is chosen
function actions.buy(player, session, name)
	local item = Config.find(name)
	if not item then
		return false, "gone"
	end
	if not near(player, "buy", item.kind) then
		return false, "far"
	end
	if session.items[name] then
		Data.choose(player, item)
		return true, "chosen"
	end
	if Data.stat(player, "Money") < item.price then
		return false, "money_low"
	end
	Data.add(player, "Money", -item.price)
	Data.setItem(player, name, true)
	Data.choose(player, item)
	return true, "bought"
end

function actions.sellPet(player, _, object)
	if typeof(object) ~= "Instance" or object.Parent ~= player:FindFirstChild("Pets") then
		return false, "gone"
	end
	local pet = Config.petByName[object.Name]
	if not pet then
		return false, "gone"
	end
	if not near(player, "sellPet") then
		return false, "far"
	end
	object:Destroy()
	Data.add(player, "Money", pet.price)
	return true, pet.price
end

function actions.daily(player, _, index)
	return Data.takeDaily(player, index)
end

function actions.spin(player)
	return Data.spin(player)
end

function actions.tutor(player, _, what)
	return Data.endTutor(player, what == "done")
end

function actions.decor(player, _, name)
	return Data.takeDecor(player, name)
end

function actions.follow(player, _, object)
	return Data.follow(player, object)
end

function actions.rebirth(player)
	return Data.rebirth(player)
end

actions.trade = Trade.act

Action.OnServerInvoke = function(player, mode, what)
	local action = type(mode) == "string" and actions[mode]
	if not action then
		return false, "gone"
	end
	local session = Data.get(player)
	if not session or session.busy then
		return false, "wait"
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

-- ------------------------------------------------------------------ spins for Robux

-- Roblox calls this for every paid developer product and asks again later until the answer is PurchaseGranted. A game may have
-- only one ProcessReceipt: products of other scripts have to be added here
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	for _, pack in ipairs(Config.Spins) do
		if player and pack.product ~= 0 and pack.product == receipt.ProductId and Data.buySpins(player, receipt.PurchaseId, pack.spins) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- in some countries random prizes must not be sold: the attribute SpinShop allows the client to show the buttons. The exchange of pets
-- (TradeOpen) is closed where bought things must not be exchanged
local function askPolicy(player)
	for try = 1, 3 do
		local ok, policy = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok then
			player:SetAttribute("SpinShop", not policy.ArePaidRandomItemsRestricted)
			Trade.allow(player, policy)
			return
		end
		task.wait(try * 2)
	end
end
Players.PlayerAdded:Connect(askPolicy)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(askPolicy, player)
end

-- ------------------------------------------------------------------ friends on this server: more money for both

local friends = {}               -- player -> { [other player] = true }

local function countFriends(player)
	local count = 0
	for other in pairs(friends[player] or {}) do
		count = count + (other.Parent and 1 or 0)
	end
	player:SetAttribute("Friends", count)
end

local function askFriends(player)
	local mine = friends[player] or {}
	friends[player] = mine
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and not mine[other] then
			local ok, yes = pcall(function()
				return player:IsFriendsWithAsync(other.UserId)
			end)
			if ok and yes and player.Parent and other.Parent and not mine[other] then
				friends[other] = friends[other] or {}
				mine[other], friends[other][player] = true, true
				countFriends(player)
				countFriends(other)
				Play:FireClient(player, "friend", other.DisplayName)
				Play:FireClient(other, "friend", player.DisplayName)
			end
		end
	end
end
Players.PlayerAdded:Connect(askFriends)
Players.PlayerRemoving:Connect(function(player)
	local list = friends[player]
	friends[player] = nil
	for other in pairs(list or {}) do
		if friends[other] then
			friends[other][player] = nil
			countFriends(other)
		end
	end
end)
task.spawn(function()
	while true do                                              -- somebody may become a friend during the game
		for _, player in ipairs(Players:GetPlayers()) do
			askFriends(player)
		end
		task.wait(180)
	end
end)

-- ------------------------------------------------------------------ boards

-- leader boards of the players on this server
local function fillBoards()
	for _, board in ipairs(place.Leaderboards:GetChildren()) do
		local rows = board:FindFirstChild("Rows")
		local gui = rows and rows:FindFirstChild("List")
		local label = gui and gui:FindFirstChild("Label")
		if label then
			local list = {}
			for _, player in ipairs(Players:GetPlayers()) do
				table.insert(list, { name = player.DisplayName, value = Data.stat(player, board.Name) })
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

-- the stand with the time until the next update, see Config.Update
local function writeUpdate()
	local model = place:FindFirstChild("UpdateStand")
	local stand = model and model:FindFirstChild("Stand")
	if not stand then
		return
	end
	local left = Config.Update.date and math.max(0, os.time(Config.Update.date) - os.time()) or 0
	local days, h, m, s = math.floor(left / 86400), math.floor(left / 3600) % 24, math.floor(left / 60) % 60, left % 60
	local clock = days > 0 and string.format(Config.Text.updateDays, days, h, m, s) or string.format("%02d:%02d:%02d", h, m, s)
	for name, text in pairs({ Title = Config.Update.title, Time = clock, Sub = Config.Update.hint }) do
		local board = stand:FindFirstChild(name)
		local gui = board and board:FindFirstChildOfClass("SurfaceGui")
		local label = gui and gui:FindFirstChildOfClass("TextLabel")
		if label and label.Text ~= text then
			label.Text = text
		end
	end
end
task.spawn(function()
	while true do
		writeUpdate()
		task.wait(1)
	end
end)

task.spawn(function()
	place:WaitForChild("Leaderboards")
	while true do
		fillBoards()
		task.wait(3)
	end
end)
