-- ShopServer: buying, choosing and selling at the stalls, daily rewards, the wheel of fortune, decorations of the pen, rebirth, prizes of the
-- season, the shop for coins, promo codes (Codes), exchange of pets (Trade), purchases for Robux (Purchases), friends on the server, the
-- leader boards (TopBoard) and the stand with the next update. The server owns the prices, the
-- money and the list of bought things; a client only says what it wants.
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Action, Play = Shop:WaitForChild("Action"), Shop:WaitForChild("Play")
local Data = require(ServerScriptService:WaitForChild("PlayerData"))
local Trade = require(ServerScriptService:WaitForChild("Trade"))
local Purchases = require(ServerScriptService:WaitForChild("Purchases"))
local TopBoard = require(ServerScriptService:WaitForChild("TopBoard"))
local findCode = require(ServerScriptService:WaitForChild("Codes"))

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
actions.try = Purchases.try

function actions.season(player, _, what)
	return Data.takeSeason(player, what)
end

-- the shop for coins
function actions.coins(player, _, index)
	local item = type(index) == "number" and Config.CoinShop[index]
	if not item then
		return false, "gone"
	elseif Data.stat(player, "Coins") < item.price then
		return false, "coins_low"
	end
	local prize = Config.realPrize(item, player)
	if item.kind == "rush" then                                -- for the whole server: GameServer reads this attribute
		local stage = workspace:WaitForChild("CanyonPlay")
		local now = workspace:GetServerTimeNow()
		stage:SetAttribute("RushUntil", math.max(now, stage:GetAttribute("RushUntil") or 0) + item.minutes * 60)
		Play:FireAllClients("rush", player.DisplayName, item.times)
	elseif not Data.give(player, prize) then
		return false, "penFull"
	end
	Data.add(player, "Coins", -item.price)
	return true, prize
end

local codeAt = setmetatable({}, { __mode = "k" })           -- nobody may try all words one after another
function actions.code(player, _, text)
	local now = os.clock()
	if now - (codeAt[player] or -10) < 1.5 then
		return false, "wait"
	end
	codeAt[player] = now
	local name, code = findCode(text)
	if not name then
		return false, code
	end
	return Data.takeCode(player, name, code.prizes)
end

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

-- ------------------------------------------------------------------ rules of the countries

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
	TopBoard.start(place:WaitForChild("Leaderboards"))
end)
