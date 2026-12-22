-- Trade: two players of one server exchange pets. Used by ShopServer: clients call Action:InvokeServer("trade", { op = ... }), the
-- server answers with Play:FireClient(player, "trade", what). Everything is checked here, nothing is taken from a client on trust:
--   * every change of an offer takes away "ready" of both sides, and for some seconds nobody can press it again
--   * "ready" is pressed for the exchange that the player SEES (its number), a changed one is refused
--   * both ready: a countdown, during which everybody may still stop; then all pets change their owner in one moment
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Play = Shop:WaitForChild("Play")
local Data = require(ServerScriptService:WaitForChild("PlayerData"))

local C = Config.Trade
local Trade = {}

local trades = {}                -- player -> { sides = { player, player }, offers = { [player] = { object } }, ready = {}, number, openAt }
local asks = {}                  -- player who asks -> { to, at }

local function other(trade, player)
	return trade.sides[1] == player and trade.sides[2] or trade.sides[1]
end

local function slots(player, list)
	local out = {}
	for i, object in ipairs(list) do
		out[i] = object:GetAttribute("Slot")
	end
	return table.concat(out, "|")
end

-- both see the same: own pets are slots, the pets of the other one too (his folder Pets is seen by every client)
local function tell(trade)
	for _, player in ipairs(trade.sides) do
		local with = other(trade, player)
		Play:FireClient(player, "trade", {
			with = with.UserId, mine = slots(player, trade.offers[player]), theirs = slots(with, trade.offers[with]), number = trade.number,
			ready = trade.ready[player] == true, their = trade.ready[with] == true, openAt = trade.openAt, doneAt = trade.doneAt,
		})
	end
end

local function finish(trade, why)
	for _, player in ipairs(trade.sides) do
		if trades[player] == trade then
			trades[player] = nil
			if player.Parent then
				Play:FireClient(player, "tradeEnd", why)
			end
		end
	end
	for _, connection in ipairs(trade.connections) do
		connection:Disconnect()
	end
end

local function changed(trade)
	trade.number = trade.number + 1
	trade.ready = {}
	trade.doneAt = nil
	trade.openAt = workspace:GetServerTimeNow() + C.wait
	tell(trade)
end

local function mayTrade(player)
	return player:GetAttribute("TradeOpen") == true
end

-- all or nothing, without a pause in between
local function exchange(trade)
	local a, b = trade.sides[1], trade.sides[2]
	local give = {}
	for _, player in ipairs(trade.sides) do
		if not (Data.get(player) and Data.keeps(player)) then
			return finish(trade, "off")
		end
		local pets = player:FindFirstChild("Pets")
		give[player] = {}
		for _, object in ipairs(trade.offers[player]) do
			local pet = object.Parent == pets and Config.petByName[object.Name]
			if not pet then
				return finish(trade, "off")
			end
			table.insert(give[player], pet)
		end
	end
	for _, player in ipairs(trade.sides) do
		if #Data.pets(player) - #give[player] + #give[other(trade, player)] > Config.PenPlaces then
			return finish(trade, "full")
		end
	end
	for _, connection in ipairs(trade.connections) do       -- the pets that leave now must not stop the exchange
		connection:Disconnect()
	end
	for _, player in ipairs(trade.sides) do
		for _, object in ipairs(trade.offers[player]) do
			object:Destroy()
		end
	end
	for _, player in ipairs(trade.sides) do
		for _, pet in ipairs(give[other(trade, player)]) do
			Data.receivePet(player, pet)
		end
	end
	Data.saveNow(a)
	Data.saveNow(b)
	finish(trade, "done")
end

local function begin(a, b)
	local trade = { sides = { a, b }, offers = { [a] = {}, [b] = {} }, ready = {}, number = 1, openAt = workspace:GetServerTimeNow() + C.wait, connections = {} }
	for _, player in ipairs(trade.sides) do
		trades[player] = trade
		table.insert(trade.connections, player.Pets.ChildRemoved:Connect(function(object)      -- sold in the meantime
			local i = table.find(trade.offers[player], object)
			if i and trades[player] == trade then
				table.remove(trade.offers[player], i)
				changed(trade)
			end
		end))
	end
	tell(trade)
end

local ops = {}

function ops.ask(player, what)
	local to = type(what.to) == "number" and Players:GetPlayerByUserId(what.to)
	if not to or to == player or not Data.get(to) then
		return false, "gone"
	elseif not mayTrade(player) then
		return false, "tradeClosed"
	elseif not mayTrade(to) then
		return false, "tradeTheirs"
	elseif not Data.keeps(player) or not Data.keeps(to) then
		return false, "tradeNoSave"
	elseif trades[player] or trades[to] then
		return false, "tradeBusy"
	end
	local now = os.clock()
	local back = asks[to]
	if back and back.to == player and now - back.at < C.ask then      -- both have asked each other
		asks[to], asks[player] = nil, nil
		begin(to, player)
		return true
	end
	if asks[player] and now - asks[player].at < C.again then
		return false, "wait"
	end
	asks[player] = { to = to, at = now }
	Play:FireClient(to, "tradeAsk", player.UserId)
	return true
end

function ops.answer(player, what)
	local from = type(what.to) == "number" and Players:GetPlayerByUserId(what.to)
	local ask = from and asks[from]
	if not ask or ask.to ~= player then
		return false, "gone"
	end
	asks[from] = nil
	if os.clock() - ask.at > C.ask + 2 or not Data.get(from) then
		return false, "gone"
	elseif what.yes ~= true then
		Play:FireClient(from, "tradeRefused", player.UserId)
		return true
	elseif trades[player] or trades[from] then
		return false, "tradeBusy"
	end
	begin(from, player)
	return true
end

-- puts a pet into the offer or takes it back
function ops.pet(player, what)
	local trade = trades[player]
	local object = what.pet
	if not trade or typeof(object) ~= "Instance" or object.Parent ~= player:FindFirstChild("Pets") or not Config.petByName[object.Name] then
		return false, "gone"
	end
	local offer = trade.offers[player]
	local i = table.find(offer, object)
	if i then
		table.remove(offer, i)
	elseif #offer >= C.places then
		return false, "tradeLimit"
	else
		table.insert(offer, object)
	end
	changed(trade)
	return true
end

function ops.ready(player, what)
	local trade = trades[player]
	if not trade then
		return false, "gone"
	end
	if what.on ~= true then
		if trade.ready[player] then
			trade.ready, trade.doneAt = {}, nil
			tell(trade)
		end
		return true
	end
	local with = other(trade, player)
	if what.number ~= trade.number or workspace:GetServerTimeNow() < trade.openAt - 0.15 then
		return false, "wait"
	elseif #trade.offers[player] + #trade.offers[with] == 0 then
		return false, "tradeEmpty"
	end
	for _, side in ipairs(trade.sides) do
		if #Data.pets(side) - #trade.offers[side] + #trade.offers[other(trade, side)] > Config.PenPlaces then
			return false, "tradeFull"
		end
	end
	trade.ready[player] = true
	if trade.ready[with] and not trade.doneAt then
		local mine = workspace:GetServerTimeNow() + C.count
		trade.doneAt = mine
		task.delay(C.count, function()
			if trades[player] == trade and trade.doneAt == mine and trade.ready[player] and trade.ready[with] then
				exchange(trade)
			end
		end)
	end
	tell(trade)
	return true
end

function ops.stop(player)
	if trades[player] then
		finish(trades[player], "off")
	end
	return true
end

function Trade.act(player, _, what)
	local op = type(what) == "table" and type(what.op) == "string" and ops[what.op]
	if not op then
		return false, "gone"
	end
	return op(player, what)
end

Players.PlayerRemoving:Connect(function(player)
	asks[player] = nil
	if trades[player] then
		finish(trades[player], "off")
	end
end)

-- pets may come from spins that were bought for Robux: where such things must not be exchanged, there is no exchange at all
function Trade.allow(player, policy)
	player:SetAttribute("TradeOpen", policy.IsPaidItemTradingAllowed == true)
end

return Trade
