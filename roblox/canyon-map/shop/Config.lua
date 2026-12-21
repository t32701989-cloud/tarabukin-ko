-- Shop: goods, prices and texts. Models of the knives are Tools in the folder Items next to this module.
local Config = {}

Config.StartMoney = 250          -- given once, to a new player
Config.SellShare = 0.5           -- a knife is bought back for a half of its price
Config.Reach = 24                -- studs from the middle of a stall; checked by the server
Config.Circle = 15               -- the window opens inside the light circle

Config.Goods = {
	{ name = "Каменный нож", price = 100 },
	{ name = "Золотой нож", price = 500 },
	{ name = "Ледяной кинжал", price = 2500 },
	{ name = "Огненный клинок", price = 10000 },
	{ name = "Звёздный нож", price = 50000 },
}

-- stall in workspace.CanyonMap["00_FarmSpawn"].Shops -> what it does
Config.Stalls = {
	KnifeShop = { mode = "buy", title = "Магазин ножей" },
	SellKnives = { mode = "sellKnife", title = "Продать ножи" },
	SellPets = { mode = "sellPet", title = "Продать питомцев" },
}

Config.Text = {
	money = "Деньги: %s",
	moneyShort = "$%s",              -- narrow screens
	buy = "Купить",
	owned = "Куплено",
	sell = "Продать",
	expensive = "Не хватает",
	noKnives = "Продавать пока нечего",
	noKnivesHint = "Здесь появятся ножи из магазина. Стартовое оружие не продаётся.",
	noPets = "Питомцев пока нет",
	noPetsHint = "Когда они появятся, их можно будет продать здесь.",
	bought = "Куплено: %s",
	sold = "Продано за %s",
	money_low = "Не хватает денег",
	far = "Подойди ближе к лавке",
	wait = "Подожди немного",
	gone = "Этого предмета уже нет",
}

function Config.find(name)
	for _, item in ipairs(Config.Goods) do
		if item.name == name then
			return item
		end
	end
	return nil
end

function Config.sellPrice(item)
	return math.floor(item.price * Config.SellShare)
end

-- The price of a pet is the attribute SellPrice of the object in player.Pets.
function Config.petPrice(pet)
	local price = pet:GetAttribute("SellPrice")
	if type(price) == "number" and price > 0 and price < math.huge then
		return math.floor(price)
	end
	return nil
end

return Config
