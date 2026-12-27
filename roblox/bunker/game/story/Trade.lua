--!strict
-- The trader comes every seventh day and stands by the gate; the rack in the armoury sells weapons every day. ServerScriptService.Story.Trade
-- Attribute Offers of the state: "id:price:left,..."; Swap: "give:count:get"
local Trade = {}
local S: any
local Goods: any, World: any

local AT = CFrame.new(21, 0, 23) * CFrame.Angles(0, math.rad(35), 0)
local body: Folder? = nil
local offers: { { id: string, price: number, left: number } } = {}
local swap: { give: string, count: number, get: string }? = nil

local function publish()
	if not body then
		S.set("Offers", nil)
		S.set("Swap", nil)
		return
	end
	local out = {}
	for _, o in ipairs(offers) do
		table.insert(out, o.id .. ":" .. o.price .. ":" .. o.left)
	end
	S.set("Offers", table.concat(out, ","))
	S.set("Swap", swap and swap.give .. ":" .. swap.count .. ":" .. swap.get or nil)
end

-- what a weapon or a thing costs here
local function cost(id: string, times: number): number
	local _, _, pay = S.Foes.power(S.day)
	local v = Goods.Items[id].price * pay * times
	local step = v > 1000 and 50 or v > 100 and 5 or 1
	return math.max(1, math.floor(v / step + 0.5) * step)
end

function Trade.away()
	if body then
		body:Destroy()
		body = nil
	end
	table.clear(offers)
	swap = nil
	S.set("Trader", false)
	publish()
end

function Trade.come()
	Trade.away()
	local rng = S.rng
	local folder = Instance.new("Folder")
	folder.Name = "Trader"
	body = folder
	local spot: BasePart? = nil
	for name, at in pairs({ trader = AT, cart = AT * CFrame.new(5.5, 0, 1.5) }) do
		local model = S.art:FindFirstChild("Figures"):FindFirstChild(name):Clone() :: Model
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CFrame, part.Anchored = at * part.CFrame, true
				part.CanCollide = name == "cart" and part.Size.Magnitude > 4
				if name == "trader" and (not spot or part.Size.Magnitude > spot.Size.Magnitude) then
					spot = part
				end
			end
		end
		model.Parent = folder
	end
	-- the goods
	local more = S.Base.on("beacon") and 3 or 0
	local used = {}
	local function offer(id: string?, times: number, left: number)
		if id and not used[id] then
			used[id] = true
			table.insert(offers, { id = id, price = cost(id, times), left = left })
		end
	end
	local guns = {}
	for _, gun in ipairs(Goods.Weapons) do
		if gun.day <= S.day + 6 and gun.id ~= "bat" then
			table.insert(guns, gun.id)
		end
	end
	for _ = 1, 2 + (more > 0 and 1 or 0) do
		offer(guns[rng:NextInteger(math.max(1, #guns - 3), #guns)], 1.6, 1)
	end
	offer("ammo_small", 2, 6)
	if S.day >= 10 then
		offer(rng:NextNumber() < 0.5 and "ammo_shell" or "ammo_big", 2, 6)
	end
	offer("fuel", 2, 4)
	offer("medkit", 2, 2)
	for _ = 1, 2 + more do
		offer(Goods.roll(rng, rng:NextNumber() < 0.6 and "Food" or "Drink", S.day), 2.2, 3)
	end
	local gives, gets = { "scrap", "wires", "book", "clock", "tools" }, { "medkit", "adrenaline", "fuel", "ration", "battery" }
	swap = { give = gives[rng:NextInteger(1, #gives)], count = 2, get = gets[rng:NextInteger(1, #gets)] }
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText, p.RequiresLineOfSight, p.MaxActivationDistance = "Торговать", "Скупщик", false, 12
	p.Parent = spot
	p.Triggered:Connect(function(player)
		if S.players[player] then
			S.say(player, "open", "trader")
		end
	end)
	folder.Parent = S.Street.map
	S.set("Trader", true)
	S.note(nil, "Пришёл скупщик! Он ждёт слева от выхода")
	publish()
end

local function near(player: Player): boolean
	local root = S.root(player)
	return body ~= nil and root ~= nil and (root.Position - AT.Position).Magnitude < 20
end

-- the trader pays more than the machine
function Trade.price(id: string): number
	return math.floor(S.Bag.price(id) * (S.Base.on("station") and 1.68 or 1.4) + 0.5)
end

local function deliver(player: Player, id: string): boolean
	local info = Goods.Items[id]
	if info.kind == "gun" or info.kind == "ammo" then
		return S.Bag.take(player, id)
	end
	if #S.players[player].bag < S.Base.slots() then
		return S.Bag.take(player, id)
	elseif S.Bag.store(id, 1) == 1 then
		S.note(player, "Рюкзак полон, вещь отправлена на склад")
		return true
	end
	S.note(player, "Нет места ни в рюкзаке, ни на складе")
	return false
end

function Trade.rack(): { { id: string, price: number } }
	local out = {}
	for _, gun in ipairs(Goods.Weapons) do
		if gun.day <= S.day + 4 then
			table.insert(out, { id = gun.id, price = cost(gun.id, 2) })
		end
	end
	for _, id in ipairs({ "ammo_small", "ammo_shell", "ammo_big" }) do
		table.insert(out, { id = id, price = cost(id, 2.4) })
	end
	return out
end

function Trade.wish(player: Player, what: string, a: any)
	local P = S.players[player]
	if what == "buy" and near(player) and type(a) == "string" then
		for _, o in ipairs(offers) do
			if o.id == a and o.left > 0 then
				if S.money < o.price then
					S.say(player, "poor", o.price - S.money)
				elseif deliver(player, a) then
					S.pay(-o.price)
					o.left -= 1
					publish()
				end
			end
		end
	elseif what == "deal" and near(player) and type(a) == "number" and P.bag[a] then      -- sells one thing of the backpack
		local sum = Trade.price(table.remove(P.bag, a) :: string)
		S.pay(sum)
		S.sold += sum
		S.say(player, "sold", sum)
		S.Bag.show(player)
	elseif what == "swap" and near(player) and swap then
		local s = swap
		local have = {}
		for i, id in ipairs(P.bag) do
			if id == s.give then
				table.insert(have, i)
			end
		end
		if #have < s.count then
			S.note(player, "Нужно: " .. Goods.Items[s.give].name .. " ×" .. s.count .. " в рюкзаке")
			return
		end
		for i = s.count, 1, -1 do
			table.remove(P.bag, have[i])
		end
		table.insert(P.bag, s.get)
		S.say(player, "got", s.get, 1)
		S.Bag.show(player)
	elseif what == "rack" and S.have.rack and S.Bag.near(player, "shop") then
		for _, o in ipairs(Trade.rack()) do
			if o.id == a then
				if S.money < o.price then
					S.say(player, "poor", o.price - S.money)
				elseif S.Bag.take(player, o.id) then
					S.pay(-o.price)
				end
			end
		end
	end
end

function Trade.start(state: any)
	S = state
	Goods, World = S.Goods, S.World
	S.set("Trader", false)
end

function Trade.morning()
	local out = {}
	for _, o in ipairs(Trade.rack()) do
		table.insert(out, o.id .. ":" .. o.price .. ":9")
	end
	S.set("Rack", table.concat(out, ","))
end

return Trade
