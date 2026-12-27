--!strict
-- Things and weapons. ReplicatedStorage.Bunker.Goods
-- food, water, hp: what it gives; price: the sale price on day 1; day: from this day on it lies in the street; w: how often
local Goods = {}

local list: { any } = {
	-- food
	{ "stew", "Тушёнка", "food", food = 45, price = 14, w = 8 },
	{ "beans", "Фасоль", "food", food = 32, price = 9, w = 10 },
	{ "corn", "Кукуруза", "food", food = 26, price = 8, w = 10 },
	{ "peas", "Горошек", "food", food = 24, price = 7, w = 9 },
	{ "soup", "Суп в банке", "food", food = 34, water = 12, price = 11, w = 8 },
	{ "sardines", "Сардины", "food", food = 28, water = -4, price = 9, w = 9 },
	{ "pineapple", "Ананасы", "food", food = 22, water = 14, price = 12, w = 6 },
	{ "bread", "Хлеб", "food", food = 30, water = -4, price = 6, w = 9 },
	{ "baguette", "Багет", "food", food = 26, water = -4, price = 6, w = 6 },
	{ "crackers", "Сухари", "food", food = 18, water = -6, price = 4, w = 9 },
	{ "cheese", "Сыр", "food", food = 28, price = 11, w = 5 },
	{ "sausage", "Колбаса", "food", food = 36, water = -3, price = 13, w = 5 },
	{ "apple", "Яблоко", "food", food = 12, water = 6, price = 4, w = 8 },
	{ "pear", "Груша", "food", food = 12, water = 7, price = 4, w = 7 },
	{ "orange", "Апельсин", "food", food = 11, water = 10, price = 5, w = 7 },
	{ "carrot", "Морковь", "food", food = 10, water = 3, price = 3, w = 6 },
	{ "potato", "Картошка", "food", food = 16, price = 3, w = 6 },
	{ "cookies", "Печенье", "food", food = 18, water = -4, price = 6, w = 7 },
	{ "chocolate", "Шоколад", "food", food = 20, run = 12, price = 10, w = 6 },
	{ "chips", "Чипсы", "food", food = 16, water = -8, price = 5, w = 7 },
	{ "noodles", "Лапша", "food", food = 30, price = 8, w = 7 },
	{ "buckwheat", "Гречка", "food", food = 40, price = 10, w = 5 },
	{ "honey", "Мёд", "food", food = 24, hp = 10, price = 18, w = 3 },
	{ "jam", "Варенье", "food", food = 20, price = 10, w = 5 },
	{ "ration", "Армейский паёк", "food", food = 80, water = 15, price = 30, w = 2, day = 4 },
	-- drinks
	{ "water", "Вода", "drink", water = 40, price = 7, w = 14 },
	{ "bigwater", "Большая вода", "drink", water = 80, price = 15, w = 4 },
	{ "cola", "Кола", "drink", water = 26, food = 4, run = 8, price = 8, w = 9 },
	{ "lemonade", "Лимонад", "drink", water = 28, food = 4, price = 8, w = 8 },
	{ "orangeade", "Апельсиновая", "drink", water = 28, food = 4, price = 8, w = 8 },
	{ "energy", "Энергетик", "drink", water = 16, run = 40, price = 16, w = 4 },
	{ "applejuice", "Яблочный сок", "drink", water = 34, food = 6, price = 9, w = 8 },
	{ "tomatojuice", "Томатный сок", "drink", water = 32, food = 8, price = 9, w = 6 },
	{ "milk", "Молоко", "drink", water = 30, food = 12, price = 9, w = 7 },
	{ "kefir", "Кефир", "drink", water = 28, food = 12, price = 8, w = 5 },
	{ "tea", "Холодный чай", "drink", water = 34, price = 7, w = 7 },
	{ "coffee", "Кофе", "drink", water = 14, run = 25, price = 12, w = 5 },
	{ "mineral", "Минералка", "drink", water = 42, price = 9, w = 7 },
	{ "kvass", "Квас", "drink", water = 36, food = 6, price = 9, w = 6 },
	{ "compote", "Компот", "drink", water = 38, food = 6, price = 10, w = 5 },
	{ "flask", "Фляга", "drink", water = 60, price = 20, w = 2, day = 3 },
	-- medicine
	{ "bandage", "Бинт", "med", hp = 30, price = 10, w = 12 },
	{ "medkit", "Аптечка", "med", hp = 80, price = 28, w = 5 },
	{ "pills", "Таблетки", "med", hp = 45, price = 16, w = 8 },
	{ "adrenaline", "Адреналин", "med", hp = 25, run = 60, price = 32, w = 3, day = 6 },
	-- useful
	{ "fuel", "Канистра", "fuel", price = 18, w = 7 },
	{ "battery", "Аккумулятор", "loot", price = 24, w = 5 },
	{ "ammo_small", "Патроны 9 мм", "ammo", ammo = "small", n = 24, price = 10, w = 10 },
	{ "ammo_shell", "Дробь", "ammo", ammo = "shell", n = 10, price = 12, w = 6, day = 3 },
	{ "ammo_big", "Патроны 7,62", "ammo", ammo = "big", n = 18, price = 14, w = 6, day = 6 },
	-- things that are only sold
	{ "scrap", "Металлолом", "loot", price = 12, w = 12 },
	{ "wires", "Провода", "loot", price = 14, w = 11 },
	{ "tools", "Инструменты", "loot", price = 22, w = 8 },
	{ "radio", "Приёмник", "loot", price = 26, w = 6 },
	{ "clock", "Часы", "loot", price = 20, w = 7 },
	{ "camera", "Камера", "loot", price = 34, w = 4, day = 3 },
	{ "phone", "Телефон", "loot", price = 32, w = 5, day = 2 },
	{ "laptop", "Ноутбук", "loot", price = 55, w = 3, day = 5 },
	{ "chip", "Микросхема", "loot", price = 38, w = 4, day = 5 },
	{ "coins", "Монеты", "loot", price = 30, w = 5 },
	{ "book", "Книга", "loot", price = 11, w = 8 },
	{ "bear", "Мишка", "loot", price = 15, w = 6 },
	{ "medal", "Медаль", "loot", price = 60, w = 2, day = 8 },
	{ "gold", "Слиток", "loot", price = 110, w = 1, day = 12 },
}

Goods.Items = {} :: { [string]: any }
Goods.List = list
for i, one in ipairs(list) do
	one.id, one.name, one.kind, one.order = one[1], one[2], one[3], i
	Goods.Items[one.id] = one
end

-- melee: reach and cone; guns: magazine, shots per second, seconds of reload, pellets, range. day: from this day on it can be found
Goods.Weapons = {
	{ id = "bat", name = "Бита", melee = true, damage = 26, rate = 1.7, range = 8.5, hits = 2, price = 20, day = 1, sound = "swing" },
	{ id = "machete", name = "Мачете", melee = true, damage = 38, rate = 2.1, range = 8.5, hits = 3, price = 90, day = 3, sound = "swing" },
	{ id = "pistol", name = "Пистолет", ammo = "small", damage = 24, rate = 4.5, mag = 12, reload = 1.3, range = 130, price = 120, day = 2, sound = "pistol" },
	{ id = "revolver", name = "Револьвер", ammo = "small", damage = 62, rate = 2.1, mag = 6, reload = 1.9, range = 150, price = 260, day = 7, sound = "revolver" },
	{ id = "shotgun", name = "Дробовик", ammo = "shell", damage = 120, rate = 1.15, mag = 6, reload = 2.3, range = 42, hits = 3, price = 420, day = 10, sound = "shotgun" },
	{ id = "smg", name = "ПП", ammo = "small", damage = 21, rate = 11, mag = 32, reload = 1.8, range = 110, price = 700, day = 16, sound = "smg" },
	{ id = "rifle", name = "Автомат", ammo = "big", damage = 40, rate = 8.5, mag = 30, reload = 2.1, range = 190, price = 1300, day = 25, sound = "rifle" },
	{ id = "sniper", name = "Снайперская", ammo = "big", damage = 290, rate = 1, mag = 5, reload = 2.6, range = 320, hits = 4, price = 2400, day = 40, sound = "sniper" },
} :: { any }
for i, gun in ipairs(Goods.Weapons) do
	gun.kind, gun.order = "gun", 100 + i
	Goods.Items[gun.id] = gun
end

Goods.AmmoNames = { small = "9 мм", shell = "дробь", big = "7,62" }
Goods.AmmoMax = { small = 180, shell = 50, big = 150 }
Goods.AmmoKinds = { "small", "shell", "big" }

-- what lies in a place: the letters after "Spot" in the name of the part
Goods.Places = {
	Food = { food = 7, drink = 3, loot = 1 },
	Drink = { drink = 8, food = 2 },
	Med = { med = 8, drink = 1 },
	Tool = { loot = 6, fuel = 4, ammo = 1 },
	Ammo = { ammo = 9, med = 1, gun = 1 },
	[""] = { loot = 9, food = 3, drink = 3, ammo = 2, med = 1, fuel = 1 },
} :: { [string]: { [string]: number } }

local LOOT_OF_TOOL = { scrap = true, wires = true, tools = true, battery = true, chip = true }

local function pick(rng: Random, weights: { [any]: number }, order: { any }): any
	local sum = 0
	for _, k in ipairs(order) do
		sum += weights[k] or 0
	end
	local at = rng:NextNumber() * sum
	for _, k in ipairs(order) do
		at -= weights[k] or 0
		if at < 0 then
			return k
		end
	end
	return order[1]
end

local KINDS = { "food", "drink", "med", "fuel", "ammo", "loot", "gun" }

-- a thing for a place on this day
function Goods.roll(rng: Random, place: string, day: number): string
	local kind = pick(rng, Goods.Places[place] or Goods.Places[""], KINDS)
	local pool, weights = {}, {} :: { [any]: number }
	if kind == "gun" then
		for _, gun in ipairs(Goods.Weapons) do
			if gun.day <= day and gun.id ~= "bat" then
				table.insert(pool, gun.id)
				weights[gun.id] = 1
			end
		end
		if #pool == 0 then
			kind = "ammo"
		end
	end
	if kind ~= "gun" then
		for _, one in ipairs(list) do
			if one.kind == kind and (one.day or 1) <= day and (place ~= "Tool" or kind ~= "loot" or LOOT_OF_TOOL[one.id]) then
				table.insert(pool, one.id)
				weights[one.id] = one.w * (one.price >= 30 and 1 + day / 120 or 1)       -- later there are more dear things
			end
		end
	end
	return pick(rng, weights, pool)
end

return Goods
