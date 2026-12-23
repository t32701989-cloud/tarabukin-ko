-- Config: every number and text of the game: goods, pull-up bars, pets, catching.
-- Models of ropes and baits are Tools in the folder Items next to this module; pets are in PetData, the scale of
-- the rope is counted in Tug.
local PetData = require(script.Parent:WaitForChild("PetData"))

local Config = {}

Config.StartMoney = 250          -- given once, to a new player
Config.Reach = 24                -- studs from the middle of a stall; checked by the server
Config.Circle = 15               -- the window opens inside the light circle

Config.Goods = {
	-- power is added to the strength of the player
	rope = {
		{ name = "Бечёвка", price = 0, power = 5 },
		{ name = "Верёвка", price = 150, power = 20 },
		{ name = "Морской канат", price = 1500, power = 65 },
		{ name = "Живая лиана", price = 7000, power = 250 },
		{ name = "Стальной трос", price = 25000, power = 900 },
		{ name = "Ледяная цепь", price = 90000, power = 3500 },
		{ name = "Лавовый трос", price = 320000, power = 14000 },
		{ name = "Кристальная нить", price = 1100000, power = 55000 },
		{ name = "Звёздный трос", price = 3500000, power = 200000 },
		{ name = "Драконий ус", price = 11000000, power = 800000 },
	},
	-- power: from how far pets notice the bait (studs) and how fast they bite; luck: how eagerly rare pets come
	bait = {
		{ name = "Хлебная корочка", price = 0, power = 24, luck = 1 },
		{ name = "Морковка", price = 120, power = 27, luck = 1.3 },
		{ name = "Сыр", price = 1200, power = 30, luck = 1.7 },
		{ name = "Лесные ягоды", price = 5600, power = 33, luck = 2.2 },
		{ name = "Рыбка", price = 20000, power = 36, luck = 2.8 },
		{ name = "Сахарная косточка", price = 72000, power = 40, luck = 3.6 },
		{ name = "Горшочек мёда", price = 260000, power = 44, luck = 4.6 },
		{ name = "Волшебный кекс", price = 880000, power = 48, luck = 6 },
		{ name = "Звёздный фрукт", price = 2800000, power = 54, luck = 8 },
		{ name = "Золотое яблоко", price = 8800000, power = 60, luck = 11 },
	},
}

-- there were weapons in older versions. Whoever has bought one gets the whole price back, once
Config.Removed = {
	["Каменный нож"] = 80, ["Рогатка"] = 400, ["Золотой нож"] = 1800, ["Ледяной кинжал"] = 30000, ["Огненный клинок"] = 380000, ["Звёздный нож"] = 4200000,
	["Лук"] = 100, ["Арбалет"] = 1500, ["Снежкомёт"] = 9000, ["Дробовик"] = 60000, ["Огнемёт"] = 260000, ["Плазменный бластер"] = 1100000,
	["Лазерная винтовка"] = 4500000, ["Драконья пушка"] = 17000000,
}

-- daily rewards: minutes in the game on this day (UTC) and money. Money grows with the last open world: see Config.dailyMoney.
Config.Daily = {
	{ minutes = 5, money = 100 },
	{ minutes = 15, money = 200 },
	{ minutes = 25, money = 350 },
	{ minutes = 35, money = 500 },
	{ minutes = 45, money = 700 },
	{ minutes = 60, money = 1000 },
	{ minutes = 75, money = 1400 },
	{ minutes = 90, money = 1900 },
	{ minutes = 105, money = 2500 },
	{ minutes = 120, money = 10000 },
}

-- stall in workspace.CanyonMap["00_FarmSpawn"].Shops -> what it does
Config.Stalls = {
	RopeShop = { mode = "buy", kind = "rope", title = "Магазин тросов", hint = "Тросы для сильных питомцев", paint = "Red", icon = "cart" },
	BaitShop = { mode = "buy", kind = "bait", title = "Магазин приманок", hint = "Редкие питомцы любят вкусное", paint = "Purple", icon = "cart" },
	SellPets = { mode = "sellPet", title = "Продать питомцев", hint = "Освободи место в загоне", paint = "Orange", icon = "paw" },
}

-- where the button "Магазин" brings the player: between the stalls with ropes and baits, outside of their circles
Config.ShopSpot = { at = Vector3.new(90, 4, -92), look = Vector3.new(96, 4, -60) }

-- pull-up bars: models Bar1..Bar6 in the folder Gym of the spawn. A bar is bought once for money, by standing on the yellow
-- pad in front of it, and works for ever; there is no limit of strength. Every pull-up adds gain. old: the strength that opened
-- the bar before it cost money, see PlayerData
Config.Bars = {
	{ name = "Деревянный турник", price = 50, gain = 2, old = 1 },
	{ name = "Железный турник", price = 1200, gain = 10, old = 1000 },
	{ name = "Ледяной турник", price = 25000, gain = 70, old = 10000 },
	{ name = "Лавовый турник", price = 250000, gain = 500, old = 100000 },
	{ name = "Кристальный турник", price = 2500000, gain = 3500, old = 1000000 },
	{ name = "Драконий турник", price = 25000000, gain = 25000, old = 10000000 },
}
Config.RepWait = 0.28            -- the fastest pull-ups
Config.AutoRep = 1.2             -- without clicks the player still pulls up, slowly
Config.BarReach = 21             -- from the bar; its pad is 14 studs in front of it
Config.BarPad = { ahead = 14, radius = 4.4 }     -- the same numbers as in tools/farm.py

-- the yellow and orange strip on the edge of the spawn: ropes are thrown only from here, into any open world
Config.Edge = { z0 = -14, z1 = 2, half = 44, spot = Vector3.new(0, 4, -6) }

-- rarities: chance = share of pets in a world, bite = chance to bite in one second near the bait
Config.Rarity = {
	{ name = "Обычный", color = Color3.fromRGB(196, 206, 224), chance = 56, bite = 0.55, power = 1, income = 1 },
	{ name = "Редкий", color = Color3.fromRGB(92, 176, 255), chance = 26, bite = 0.24, power = 2.2, income = 3 },
	{ name = "Эпический", color = Color3.fromRGB(196, 118, 255), chance = 13, bite = 0.10, power = 5, income = 9 },
	{ name = "Легендарный", color = Color3.fromRGB(255, 196, 60), chance = 5, bite = 0.05, power = 12, income = 30 },
}

-- round glades where the pets live: three in every world, the same places as in tools/zones.py
-- studs from the start of the world. rare: so many times more often a pet of the glade is better than an ordinary one
Config.Glades = { centers = { 54, 124, 196 }, radius = 23, rare = { 0.6, 1, 1.8 } }
Config.PetsInGlade = 4
Config.PetLife = { 150, 300 }    -- seconds before a wild pet is replaced by another one
Config.PenPlaces = 18            -- 6 x 3 places in a pen

-- fast running: a button and the key Shift. The scale is empty after "seconds" of running and full again after "rest"
Config.Sprint = { speed = 34, seconds = 9, rest = 7, again = 0.2 }

-- the next world opens when the quest of the last open one is done. Only pets of that world count.
--   any: any pets   kinds: different pets   rarity: pets of this rarity or better   pet: exactly this pet
Config.Quests = {
	{ kind = "any", need = 6, reward = 200 },
	{ kind = "kinds", need = 6, reward = 600 },
	{ kind = "rarity", rarity = 2, need = 6, reward = 1500 },
	{ kind = "any", need = 20, reward = 4000 },
	{ kind = "kinds", need = 7, reward = 8000 },
	{ kind = "rarity", rarity = 2, need = 15, reward = 20000 },
	{ kind = "rarity", rarity = 3, need = 6, reward = 45000 },
	{ kind = "kinds", need = 8, reward = 90000 },
	{ kind = "any", need = 30, reward = 180000 },
	{ kind = "rarity", rarity = 3, need = 9, reward = 400000 },
	{ kind = "kinds", need = 8, reward = 900000 },
	{ kind = "rarity", rarity = 2, need = 22, reward = 1800000 },
	{ kind = "rarity", rarity = 3, need = 12, reward = 4000000 },
	{ kind = "rarity", rarity = 4, need = 4, reward = 8000000 },
	{ kind = "pet", pet = "Золотой дракон", need = 1, reward = 25000000 },
}

-- catching. pull = strength + rope power; ratio = pull / power of the pet
Config.Catch = {
	weak = 0.2,                  -- below this ratio the rope breaks at once
	calm = { 2.2, 3.6 },         -- seconds between jerks
	jerkTime = { 0.8, 1.3 },
	start = 24,                  -- so many studs the pet is dragged over the ground,
	near = 6,                    -- at this number it is caught and flies home on the rope
	max = 42,                    -- and here it has run away
	time = 75,
	waitBite = 25,               -- the bait comes back if nobody bites
	tapWait = 0.09,
}

-- the scale before a throw, see Aim
Config.Aim = {
	period = 1.8,                -- seconds for the way of the arrow there and back
	perfect = 0.07,              -- half of the green middle, the whole scale is 1
	luck = 2.5,                  -- rare pets bite so many times more often after a perfect throw
	reach = 0.3,                 -- and the bait is noticed from so much farther away
	glades = { 0, 0.35, 0.7 },   -- from this quality the rope flies to the near, the middle and the far glade
	flight = { 1.5, 0.13 },      -- seconds of the flight into world 1, and so much more for every next world
	words = {
		{ from = 0.999, text = "ИДЕАЛЬНЫЙ БРОСОК!", where = "Дальняя поляна", color = Color3.fromRGB(140, 255, 60) },
		{ from = 0.7, text = "Отличный бросок!", where = "Дальняя поляна", color = Color3.fromRGB(255, 222, 60) },
		{ from = 0.35, text = "Неплохой бросок", where = "Средняя поляна", color = Color3.fromRGB(255, 170, 60) },
		{ from = 0, text = "Слабый бросок", where = "Ближняя поляна", color = Color3.fromRGB(255, 104, 88) },
	},
}

-- shining pets: every wild pet may be a golden or a rainbow one of its kind. It is as strong as the usual one, but earns more.
-- mark stands before the name, income: so many times more, chance: of one wild pet. Snow pets are only prizes of the season
Config.Shiny = {
	{ mark = "★ ", word = "золотой", income = 5, chance = 0.02, color = Color3.fromRGB(255, 214, 50) },
	{ mark = "★★ ", word = "радужный", income = 15, chance = 0.003, color = Color3.fromRGB(255, 130, 220) },
	{ mark = "❄ ", word = "снежный", income = 8, chance = 0, color = Color3.fromRGB(150, 232, 255) },
}

-- coins: they cannot be bought. For a finished world, a boss (for the full share), a daily reward, a legendary and a shining pet
Config.Coins = { world = 20, boss = 15, daily = 2, legend = 5, shiny = 5 }
-- what is sold for coins. rush: golden and rainbow pets are met so many times more often, for the whole server
Config.CoinShop = {
	{ kind = "boost", stat = "Money", minutes = 15, price = 20 },
	{ kind = "boost", stat = "Strength", minutes = 15, price = 20 },
	{ kind = "spins", spins = 1, price = 40 },
	{ kind = "rush", minutes = 10, times = 6, price = 60 },
	{ kind = "pet", rarity = 2, shiny = 1, price = 200 },
	{ kind = "pet", rarity = 3, shiny = 1, price = 450 },
}

-- the season: points for caught pets open 20 levels, every level has a free prize and one for owners of the golden pass.
-- For a new season write a new number (points and taken prizes start from 0), other prizes and the number of a NEW game pass.
-- ends = nil: no end yet; or the time in UTC: { year = 2027, month = 1, day = 31, hour = 15, min = 0 }
Config.Season = {
	number = 1, name = "Новогодний сезон", ends = nil,
	gamepass = 0, price = 299,   -- see Config.Robux
	points = { 10, 25, 60, 150 },                -- for a pet of every rarity
	shiny = { 3, 10, 1 },                        -- so many times more for a golden and a rainbow one
	world = 100, boss = 150,                     -- for a finished world and for the full share of a boss
	first = 100, more = 90,                      -- points for level 1, and so many more for every next level
	-- money grows with the last open world of the player; a pet comes from this world. The window shows exactly what comes: prizes of
	-- the golden pass are paid for, so there are no spins and nothing else random among them
	levels = {
		{ free = { kind = "money", money = 300 }, gold = { kind = "money", money = 1500 } },
		{ free = { kind = "coins", coins = 10 }, gold = { kind = "boost", stat = "Money", minutes = 30 } },
		{ free = { kind = "boost", stat = "Strength", minutes = 10 }, gold = { kind = "strength", reps = 300 } },
		{ free = { kind = "money", money = 500 }, gold = { kind = "money", money = 3000 } },
		{ free = { kind = "spins", spins = 1 }, gold = { kind = "pet", rarity = 2, shiny = 3 } },
		{ free = { kind = "strength", reps = 100 }, gold = { kind = "boost", stat = "Strength", minutes = 30 } },
		{ free = { kind = "coins", coins = 15 }, gold = { kind = "money", money = 4000 } },
		{ free = { kind = "boost", stat = "Money", minutes = 15 }, gold = { kind = "strength", reps = 500 } },
		{ free = { kind = "money", money = 800 }, gold = { kind = "boost", stat = "Money", minutes = 45 } },
		{ free = { kind = "pet", rarity = 2, shiny = 1 }, gold = { kind = "pet", rarity = 3, shiny = 3 } },
		{ free = { kind = "coins", coins = 20 }, gold = { kind = "money", money = 6000 } },
		{ free = { kind = "strength", reps = 200 }, gold = { kind = "boost", stat = "Strength", minutes = 45 } },
		{ free = { kind = "spins", spins = 1 }, gold = { kind = "strength", reps = 800 } },
		{ free = { kind = "money", money = 1200 }, gold = { kind = "money", money = 8000 } },
		{ free = { kind = "coins", coins = 30 }, gold = { kind = "pet", rarity = 3, shiny = 1 } },
		{ free = { kind = "boost", stat = "Money", minutes = 30 }, gold = { kind = "boost", stat = "Money", minutes = 60 } },
		{ free = { kind = "strength", reps = 300 }, gold = { kind = "money", money = 12000 } },
		{ free = { kind = "money", money = 2000 }, gold = { kind = "strength", reps = 1500 } },
		{ free = { kind = "spins", spins = 2 }, gold = { kind = "money", money = 16000 } },
		{ free = { kind = "pet", rarity = 3, shiny = 1 }, gold = { kind = "pet", rarity = 4, shiny = 3 } },
	},
}

-- the boards on the spawn show the best players of all servers and of all time. Before the game comes out write another number: the
-- boards become empty, the numbers of the tests are not shown any more
Config.TopVersion = 1

-- the shop for Robux. The number of a purchase comes from the page of the game (Creator Dashboard, Monetization): gamepass = a Pass,
-- product = a Developer Product, with the same price. While a number is 0 nothing can be bought: a button shows the text robuxSoon.
-- Only in Studio such a button gives the thing for free, to try it out. random: closed where random prizes must not be sold
-- kind: pass = works for ever, rope = one of Config.Goods.rope (stays after a rebirth), money = a pack of money
Config.Robux = {
	{ kind = "pass", pass = "PassMoney", name = "x2 денег", note = "Навсегда", icon = "cash", price = 199, hit = true, gamepass = 0 },
	{ kind = "pass", pass = "PassLuck", name = "x2 улов", note = "Чаще редкие", icon = "clover", price = 249, hit = true, gamepass = 0, random = true },
	{ kind = "rope", name = "Лавовый трос", price = 79, product = 0 },
	{ kind = "rope", name = "Звёздный трос", price = 149, product = 0 },
	{ kind = "rope", name = "Драконий ус", price = 399, product = 0 },
	{ kind = "money", money = 5000, price = 25, product = 0 },
	{ kind = "money", money = 50000, price = 49, product = 0 },
	{ kind = "money", money = 500000, price = 99, product = 0 },
	{ kind = "money", money = 5000000, price = 199, product = 0 },
	{ kind = "money", money = 50000000, price = 399, product = 0 },
}

-- the wheel of fortune: one free spin in 24 hours, more spins for Robux (Config.Spins). chance is in percent, together 100; the
-- window shows these numbers to the player. Amounts grow with the last open world and with the best bar, see Config.wheelPrize
Config.Wheel = {
	{ kind = "money", money = 400, chance = 27, color = Color3.fromRGB(74, 190, 92) },
	{ kind = "boost", stat = "Strength", minutes = 15, chance = 11, color = Color3.fromRGB(58, 118, 240) },
	{ kind = "pet", rarity = 2, chance = 8, color = Color3.fromRGB(72, 176, 255) },
	{ kind = "strength", reps = 100, chance = 22, color = Color3.fromRGB(255, 146, 48) },
	{ kind = "bait", chance = 3, color = Color3.fromRGB(240, 92, 160) },
	{ kind = "money", money = 2000, chance = 12, color = Color3.fromRGB(34, 158, 74) },
	{ kind = "pet", rarity = 3, chance = 3, color = Color3.fromRGB(166, 88, 246) },
	{ kind = "boost", stat = "Money", minutes = 15, chance = 11, color = Color3.fromRGB(44, 196, 196) },
	{ kind = "rope", chance = 2, color = Color3.fromRGB(232, 70, 66) },
	{ kind = "pet", rarity = 4, chance = 1, color = Color3.fromRGB(255, 200, 40) },
}
Config.WheelWait = 24 * 60 * 60  -- seconds between two free spins
Config.WheelTime = 5             -- so long the wheel turns; the prize is given after that

-- spins for Robux, the same rules as for Config.Robux
Config.Spins = {
	{ kind = "spins", spins = 1, price = 19, product = 0, random = true },
	{ kind = "spins", spins = 5, price = 79, product = 0, random = true },
	{ kind = "spins", spins = 15, price = 199, product = 0, random = true },
}

-- rebirth: after the last world a player may start again. Every rebirth makes all earned money and strength bigger for ever:
-- x2 after the first one, x3 after the second... keep: what is NOT taken away; pets, the index, decorations and spins always stay
Config.Rebirth = {
	keep = { rope = false, bait = false, bars = false },
	titles = {                   -- over the head; the last one stays for all next rebirths
		{ text = "Следопыт", color = Color3.fromRGB(120, 230, 120) },
		{ text = "Укротитель", color = Color3.fromRGB(96, 200, 255) },
		{ text = "Мастер каньона", color = Color3.fromRGB(206, 130, 255) },
		{ text = "Гроза драконов", color = Color3.fromRGB(255, 120, 90) },
		{ text = "Легенда каньона", color = Color3.fromRGB(255, 210, 60) },
	},
}

-- every friend on the same server: so much more money from pets
Config.Friends = { bonus = 0.1, max = 5 }

-- pets earn money while the player is away: share of their usual income, not longer than so many hours, seconds: after a shorter
-- pause nothing is counted
Config.Away = { share = 0.25, hours = 8, from = 5 * 60 }

-- the boss: a giant pet comes to the edge every 30 minutes by the clock of Roblox, on all servers at the same time
Config.Boss = {
	every = 30 * 60, come = 10,  -- seconds between two bosses and from the message to the fight
	time = 120,                  -- so long he stays
	each = 210,                  -- clicks (of a player of level 1) that every player on the rope adds to his strength
	level = 0.02,                -- a click is so much stronger for every level of the player
	calm = { 5, 8 }, jerkTime = { 1.4, 2 },      -- seconds between jerks and of a jerk: then clicks do not count
	tapWait = 0.09,
	height = 48,                 -- studs
	at = { 64, 50 },             -- studs from the start of world 1: where he comes and to where he is pulled
	reward = 900,                -- money for the full share in world 1; grows with the worlds like the daily rewards
	first = 1.5,                 -- the player with the biggest share gets so many times more
	lost = 0.2,                  -- part of the money when he runs away
	pet = 0.25,                  -- chance of an epic pet of the last open world for everybody with at least a half of the full share
}

-- pets are exchanged by two players on the same server
Config.Trade = { places = 6, wait = 3, count = 3, ask = 20, again = 8 }        -- seconds: after every change, before the exchange, to answer, before the next question

-- decorations of the own pen: bought once, one of every kind is chosen. Colours and shapes are in Decor
Config.DecorKinds = { "fence", "floor", "fountain" }
Config.Decor = {
	fence = {
		{ name = "Деревянный забор", price = 0 },
		{ name = "Белый забор", price = 2500 },
		{ name = "Кирпичный забор", price = 40000 },
		{ name = "Ледяной забор", price = 600000 },
		{ name = "Неоновый забор", price = 8000000 },
		{ name = "Золотой забор", price = 100000000 },
	},
	floor = {
		{ name = "Зелёная трава", price = 0 },
		{ name = "Тёплый песок", price = 2000 },
		{ name = "Дощатый пол", price = 30000 },
		{ name = "Шахматный пол", price = 450000 },
		{ name = "Звёздный пол", price = 6000000 },
		{ name = "Золотой пол", price = 80000000 },
	},
	fountain = {
		{ name = "Без фонтана", price = 0 },
		{ name = "Каменный фонтан", price = 5000 },
		{ name = "Цветочный фонтан", price = 60000 },
		{ name = "Ледяной фонтан", price = 900000 },
		{ name = "Лавовый фонтан", price = 12000000 },
		{ name = "Золотой фонтан", price = 150000000 },
	},
}

-- the tutorial for new players, see Tutorial: strength for the first throw and the money at the end
Config.Tutor = { strength = 30, reward = 300 }

-- calm music, one track after another in a random order. All of them are free tracks of APM Music, the official library of
-- Roblox. volume: 0 to 1, the slider "Музыка" in the settings makes it quieter for every player
Config.Music = {
	volume = 0.35,
	tracks = {
		{ id = 9043887091, name = "Lo-fi Chill A" },
		{ id = 1848354536, name = "Relaxed Scene" },
		{ id = 1843404009, name = "Happy Song" },
		{ id = 9047876673, name = "Happy Adventure" },
		{ id = 1845341094, name = "Chill Jazz" },
	},
}

-- sounds: free ones of Roblox and of Pro Sound Effects and APM Music, whose libraries belong to every Roblox game. The slider
-- "Эффекты" changes them all. speed: higher or lower; id = 0 switches a sound off
Config.Sounds = {
	click = { id = 15675059323, volume = 0.35 },                       -- every button
	throw = { id = 12222200, volume = 0.7, speed = 0.8 },              -- the rope whistles
	land = { id = 9117946658, volume = 0.45 },                         -- the bait falls
	bite = { id = 9125703162, volume = 0.8 },                          -- a pet has bitten: a splash and a bell
	bell = { id = 12221990, volume = 0.5 },
	pull = { id = 12221976, volume = 0.25 },                           -- one click on the rope
	snap = { id = 12222140, volume = 0.8 },                            -- the rope breaks
	caught = { id = 9126073001, volume = 0.6 },
	rare = { id = 9116394545, volume = 0.8 },                          -- a rare or an epic pet
	legend = { id = 1844584698, volume = 0.8 },                        -- fanfare for a legendary pet
	world = { id = 1845411858, volume = 0.8 },                         -- a world is done, rebirth
	money = { id = 127645268874265, volume = 0.6 },                    -- coins ring
	buy = { id = 9113728756, volume = 0.5 },                           -- a cash register
	level = { id = 9126073318, volume = 0.5 },
	tick = { id = 15675032796, volume = 0.3 },                         -- the wheel
	roar = { id = 9113985604, volume = 0.9 },                          -- the boss
	fall = { id = 3149249837, volume = 0.7, speed = 0.7 },
}

-- the stand on the spawn. date = nil shows 00:00:00. To start the clock write the time of the update in UTC (Moscow minus 3
-- hours): date = { year = 2027, month = 1, day = 15, hour = 15, min = 0 }
Config.Update = { title = "ОБНОВЛЕНИЕ ЧЕРЕЗ", hint = "Следи за временем!", date = nil }

-- the scale of the rope, see Tug: 0 = it hangs, 1 = it is about to break
Config.Tug = {
	start = 0.45,
	middle = 0.55,               -- the middle of the green zone
	tap = 0.13,                 -- one click lifts the value so much
	jerk = 0.48,                 -- so much a second the pet lifts it during a jerk
	reel = 2.8,                  -- studs per second in the green zone at ratio 1
	maxRatio = 3,                -- a stronger player is not faster than this
	run = 3.4,                   -- studs per second lost under the zone at ratio 1
	grace = 1.2,                 -- seconds at the beginning when the pet does not run away
	rest = 0.45,                 -- the rope recovers so much a second
	-- for every rarity: width of the zone, how fast the value falls, seconds over the zone until the rope breaks, how far
	-- and how fast the zone moves
	kinds = {
		{ width = 0.36, fall = 0.36, hold = 2.4, move = 0.00, speed = 0 },
		{ width = 0.32, fall = 0.38, hold = 2.2, move = 0.04, speed = 0.8 },
		{ width = 0.29, fall = 0.40, hold = 2.0, move = 0.07, speed = 0.9 },
		{ width = 0.27, fall = 0.42, hold = 1.8, move = 0.10, speed = 1.0 },
	},
}

Config.Text = {
	money = "$%s",
	buy = "Купить",
	owned = "Куплено",
	take = "Выбрать",
	taken = "Выбрано",
	sell = "Продать",
	expensive = "Не хватает",
	free = "Бесплатно",
	petInfo = "Сила %s",
	ropeInfo = "Сила +%s",
	baitInfo = "Сила %s · удача x%s",
	noPets = "Питомцев пока нет",
	noPetsHint = "Поймай питомца тросом в любом мире, и его можно будет продать здесь.",
	bought = "Куплено: %s",
	chosen = "Выбрано: %s",
	sold = "Продано за %s",
	money_low = "Не хватает денег",
	far = "Подойди ближе к лавке",
	wait = "Подожди немного",
	gone = "Этого предмета уже нет",
	-- game
	quest = {
		any = "Поймай питомцев: %d",
		kinds = "Поймай разных видов: %d",
		rarity = { "Поймай питомцев: %d", "Поймай редких и лучше: %d", "Поймай эпических и лучше: %d", "Поймай легендарных: %d" },
		pet = "Поймай: %s",
	},
	questOf = "Задание мира %d",
	questGo = "Задание — в мире %d",
	allDone = "Все миры пройдены!",
	allDoneHint = "Переродись: кнопка с лапой справа",
	locked = "Мир %d закрыт. Сначала выполни задание",
	lockedQuest = "%s  ·  %d из %d",
	lockedFar = "Закрыто: сначала выполни задание мира %d",
	goWorld = "К обрыву",
	albumDone = "Поймано: %d из %d",
	barBuy = "Купить за $%s",
	barTrain = "Тренироваться",
	barMoney = "Не хватает $%s: «%s»",
	barMine = "КУПЛЕНО",
	barBought = "Куплено: %s. Тренируйся!",
	getOff = "Слезть",
	pull = "ТЯНИ!",
	stop = "НЕ ЖМИ!",
	jerk = "РЫВОК! НЕ ЖМИ!",
	tugLow = "Жми! Он убегает!",
	tugGood = "Так держать!",
	tugHigh = "Стой! Трос рвётся!",
	tugWorn = "Трос: %d%%",
	cancel = "Смотать трос",
	aimTitle = "Бросок в мир %d",
	aimHint = "Чем зеленее, тем дальше!",
	aimThrow = "БРОСАЙ!", aimDone = "ЛЕТИТ!",
	aimCancel = "Отмена",
	aimLuck = "Удача x%s",
	robuxButton = "Робуксы",
	robuxTitle = "Магазин за Робуксы",
	robuxHint = "Усиления, тросы и деньги",
	robuxSoon = "Покупки за Робуксы скоро откроются!",
	robuxHit = "ХИТ",
	robuxRope = "Сила +%s",
	robuxMoney = "Деньги",
	boost = "x2 ДЕНЕГ",
	boostOff = "ВЫКЛ",
	updateDays = "%d д %02d:%02d:%02d",
	waiting = "Приманка брошена. Ждём, кто клюнет…",
	running = "К приманке бегут: %d",
	nobody = "Рядом пока никого нет",
	hooked = "Клюнул! Держи стрелку в зелёном!",
	throwWorld = "Мир %d · %s",
	throwNow = "БРОСИТЬ",
	throwFlying = "Трос летит: мир %d",
	glades = { "Ближняя поляна", "Средняя поляна", "Дальняя поляна" },
	run = "БЕГ",
	tooStrong = "Трос порвался! %s сильнее: %s против %s",
	snapped = "Трос лопнул! Не жми, когда стрелка в красном",
	escaped = "%s сорвался и убежал",
	noBite = "Никто не клюнул. Попробуй ещё раз",
	penFull = "В загоне нет места. Продай кого-нибудь",
	notHere = "Бросай с жёлтой полосы у обрыва",
	home = "Домой",
	shopButton = "Магазин",
	indexButton = "Индекс",
	indexTitle = "Индекс · %d из %d",
	indexWorld = "Мир %d · %s",
	indexCount = "%d / %d",
	dailyTitle = "Ежедневные награды",
	dailyToday = "Сегодня в игре: %s",
	dailyReset = "Новые через %s",
	dailyMinutes = "%d мин",
	dailyTake = "Забрать",
	dailyTaken = "Получено",
	dailyReady = "Награда готова! Забери её",
	dailySum = "Награда: +$%s  ·  монет +%d",
	dailyNow = "Забрать!",
	dailyEnd = "Завтра ещё",
	petsTitle = "Мои питомцы · %d из %d",
	petsIncome = "Доход: %s",
	petsNone = "Здесь будут твои питомцы",
	petsNoneHint = "Поймай питомца тросом, и он поселится в твоём загоне.",
	ropeExtra = "(+%s)",
	incomeMoney = "+$%s/с",
	incomeStrength = "+%s силы/с",
	penFree = "ЗАГОН %d",
	-- big moments
	gainStrength = "+%s силы",
	levelUp = "НОВЫЙ УРОВЕНЬ!",
	level = "Уровень %d",
	barLevel = "+%s за подтягивание  ·  уровень %d",
	caughtTitle = "ПОЙМАН!",
	caughtNew = "НОВЫЙ ПИТОМЕЦ!",
	caughtHome = "Теперь он в твоём загоне",
	worldDone = "МИР %d ПРОЙДЕН!",
	worldNext = "Открыт мир %d: %s",
	worldReward = "Награда: +$%s  ·  монет +%d",
	worldTitle = "МИР %d",
	allDoneTitle = "ВСЕ МИРЫ ПРОЙДЕНЫ!",
	-- the wheel of fortune
	wheelTitle = "Колесо удачи",
	wheelFree = "Бесплатный прокрут готов!",
	wheelNext = "Бесплатно через %s",
	wheelHave = "Прокрутов: %d",
	wheelSpin = "КРУТИТЬ",
	wheelTurns = "КРУТИТСЯ…",
	wheelWait = "Бесплатный прокрут ещё не готов",
	wheelNow = "Крути!",
	wheelHours = "%d ч",
	wheelBuy = "Купить прокруты",
	wheelNoBuy = "В твоей стране покупка прокрутов закрыта",
	wheelBought = "Куплено прокрутов: %d",
	wheelReady = "Можно бесплатно крутить колесо!",
	wheelPrize = "ТВОЙ ПРИЗ!",
	wheelTake = "Забрать!",
	wheelWon = "Приз: %s",
	wheelFull = "Загон полон, вместо питомца деньги",
	wheelHome = "Он уже в твоём загоне",
	wheelTool = "Уже выбран, можно бросать",
	wheelBoost = "Время идёт, только пока ты в игре",
	prizeMoney = "$%s",
	prizeStrength = "+%s силы",
	prizeBoost = { Money = "x2 доход", Strength = "x2 сила" },
	prizeMinutes = "%s на %d мин",
	prizeSlim = "%s %d мин",
	prizePet = { "Питомец", "Редкий", "Эпический", "Легендарный" },
	prizePetLong = { "Питомец", "Редкий питомец", "Эпический питомец", "Легендарный питомец" },
	prizeThing = { rope = "Новый трос", bait = "Новая приманка" },
	prizeShort = { rope = "Трос", bait = "Приманка" },
	boostOn = "ВКЛ",
	-- the tutorial
	tutorTitle = "УРОК %d / %d",
	tutorBar = "Встань на жёлтую плиту и купи свой первый турник",
	tutorTrain = "Подойди к турнику и начни тренировку",
	tutorPull = "Жми чаще! Сила %d из %d",
	tutorEdge = "Беги к обрыву и встань на жёлтую полосу",
	tutorGetOff = "Сила есть! Слезь с турника",
	tutorThrow = "Нажми «БРОСИТЬ»",
	tutorAim = "Нажми, когда стрелка будет в зелёном!",
	tutorWait = "Приманка брошена. Жди, кто клюнет",
	tutorReel = "Жми «ТЯНИ!» и держи стрелку в зелёном",
	tutorHome = "Питомец в загоне! Нажми «Домой» или беги за стрелкой",
	tutorShop = "Питомцы приносят деньги. Купи новый трос или приманку",
	tutorSave = "Накопи ещё $%s: питомцы приносят деньги",
	tutorWheel = "Нажми на колесо и крути его бесплатно!",
	tutorSkip = "Пропустить",
	tutorDone = "Обучение пройдено! Награда: +$%s",
	-- own pets: the pet that runs beside the player, multipliers
	petsHint = "Нажми на питомца, и он побежит за тобой",
	petsAll = "x%s ко всему",
	petsFriends = "друзья +%d%%",
	followTag = "Питомец: %s",
	followOn = "%s бежит за тобой",
	followOff = "%s вернулся в загон",
	followMark = "РЯДОМ",
	friendCame = "Друг %s в игре! Доход +%d%%",
	-- while the player was away
	awayTitle = "Пока тебя не было",
	awayTime = "Тебя не было %s",
	awayText = "Питомцы заработали",
	awayHint = "Без тебя они дают %d%% дохода, не дольше %d ч",
	awayTake = "ОТЛИЧНО!",
	hoursText = "%d ч %d мин",
	minutesText = "%d мин",
	-- rebirth
	rebirthButton = "Перерождение",
	rebirthTitle = "Перерождение",
	rebirthNow = "Сейчас x%d",
	rebirthThen = "Станет x%d",
	rebirthWhat = "к деньгам и силе навсегда",
	rebirthName = "Титул: %s",
	rebirthLose = "Сбросится",
	rebirthKeep = "Останется",
	rebirthLost = { money = "Деньги и сила", worlds = "Миры: снова с первого", rope = "Тросы", bait = "Приманки", bars = "Турники" },
	rebirthKept = { pets = "Все питомцы", decor = "Украшения загона", index = "Индекс и прокруты", rope = "Тросы", bait = "Приманки", bars = "Турники" },
	rebirthDo = "ПЕРЕРОДИТЬСЯ",
	rebirthSure = "ТОЧНО? НАЖМИ ЕЩЁ РАЗ",
	rebirthLater = "Сначала пройди все миры: %d из %d",
	rebirthEarly = "Сначала пройди все миры",
	rebirthBusy = "Сначала смотай трос и слезь с турника",
	rebirthReady = "Можно переродиться!",
	rebirthDone = "ПЕРЕРОЖДЕНИЕ!",
	rebirthMulti = "x%d к деньгам и силе навсегда",
	-- decorations of the pen
	decorButton = "Украсить",
	decorTitle = "Украшение загона",
	decorTabs = { fence = "Заборы", floor = "Полы", fountain = "Фонтаны" },
	decorNoPen = "У тебя нет загона на этом сервере",
	-- exchange
	tradeButton = "Обмен",
	tradeTitle = "Обмен питомцами",
	tradeWith = "Обмен: %s",
	tradePets = "Питомцы: %d из %d",
	tradePick = "С кем меняемся?",
	tradeAsk = "Позвать",
	tradeAsked = "Ждём ответа",
	tradeNobody = "Ты пока один на сервере",
	tradeNobodyHint = "Позови друзей: с ними можно меняться, и каждый друг даёт +%d%% дохода.",
	tradeInvite = "Позвать друзей",
	tradeOffer = "%s зовёт тебя меняться питомцами",
	tradeYes = "Давай!",
	tradeNo = "Нет",
	tradeYou = "Ты отдаёшь",
	tradeThey = "%s отдаёт",
	tradeMine = "Твои питомцы: нажми, чтобы положить",
	tradeReady = "ГОТОВ",
	tradeWaitText = "Проверь: %d",
	tradeUnready = "ПЕРЕДУМАТЬ",
	tradeEmpty = "Положите питомцев",
	tradeGift = "Осторожно! Тебе ничего не дают",
	tradeOne = "Готов только ты. Ждём ответа",
	tradeOther = "%s уже готов",
	tradeCheck = "Проверь питомцев и нажми «Готов»",
	tradeSoon = "Обмен через %d…",
	tradeStop = "Отмена",
	tradePet = "%s · %s · %s",
	tradeDone = "Обмен состоялся!",
	tradeOff = "Обмен отменён",
	tradeRefused = "%s сейчас не хочет меняться",
	tradeBusy = "Этот игрок сейчас занят",
	tradeClosed = "Обмен недоступен в твоей стране",
	tradeTheirs = "Этому игроку обмен недоступен",
	tradeNoSave = "Прогресс не сохраняется, меняться нельзя",
	tradeFull = "Не хватит места в загоне",
	tradeLimit = "Больше %d питомцев за раз нельзя",
	-- the boss
	bossSoon = "БОСС ЧЕРЕЗ",
	bossHere = "БОСС ЗДЕСЬ!",
	bossMinute = "Через минуту придёт босс! Беги к обрыву",
	bossComes = "БОСС ИДЁТ!",
	bossComesHint = "Все к обрыву! Тянем его вместе",
	bossTitle = "БОСС: %s",
	bossJoin = "Жми «ТЯНИ!» вместе со всеми",
	bossShare = "Твой вклад: %d%%",
	bossJerk = "РЫВОК! НЕ ЖМИ!",
	bossWait = "ГОТОВЬСЯ…",
	bossGo = "Босс в каньоне!",
	bossGoHint = "Беги к обрыву и тяни его вместе со всеми",
	bossWon = "БОСС ПОВЕРЖЕН!",
	bossLost = "БОСС УШЁЛ",
	bossPlace = "Место %d из %d  ·  вклад %d%%",
	bossMoney = "Награда: +$%s  ·  монет +%d",
	bossPet = "И питомец: %s!",
	bossAgain = "Следующий через 30 минут",
	-- purchases
	robuxTest = "Проверка в Studio: получено бесплатно",
	robuxThanks = "Спасибо за покупку!",
	robuxMine = "Есть",
	robuxClosed = "В твоей стране эта покупка закрыта",
	-- shining pets
	shinyCaught = { "ЗОЛОТОЙ ПИТОМЕЦ!", "РАДУЖНЫЙ ПИТОМЕЦ!", "СНЕЖНЫЙ ПИТОМЕЦ!" },
	shinyNews = "%s ловит питомца: %s!",
	points = "+%d очков сезона",
	-- the season
	seasonButton = "Сезон",
	seasonLevel = "Уровень %d из %d",
	seasonNext = "%d / %d очков",
	seasonFull = "Все уровни открыты!",
	seasonHow = "Очки дают за пойманных питомцев, миры и боссов",
	seasonEnds = "До конца: %s",
	seasonOver = "Сезон закончился. Забери награды!",
	seasonDays = "%d д %d ч",
	seasonFree = "Бесплатно",
	seasonGold = "Золотой пропуск",
	seasonBuy = "Купить",
	seasonAll = "ЗАБРАТЬ ВСЁ",
	seasonNone = "Пока забирать нечего",
	seasonUp = "Сезон: уровень %d! Забери награду",
	seasonGot = "Получено: %s",
	seasonGotMany = "Получено наград: %d",
	seasonLocked = "Нужен уровень %d",
	seasonNeedGold = "Нужен золотой пропуск",
	seasonTaken = "Эта награда уже у тебя",
	seasonNow = "Забрать!",
	seasonAt = "Уровень %d",
	seasonPass = "С пропуском",
	topAll = "ЗА ВСЁ ВРЕМЯ",
	-- coins
	coinsButton = "Лавка монет",
	coinsTitle = "Лавка монет",
	coinsHint = "Монеты дают за миры, боссов, подарки и редких питомцев",
	coins_low = "Не хватает монет",
	coinsWord = "Монет: %s",
	prizeCoins = "+%d монет",
	prizeSpins = "Прокруты: %d",
	prizeRush = "Золотой час: %d мин",
	coinNotes = { boost = "Для тебя", spins = "Для колеса удачи", rush = "Блестящие чаще!\nДля всего сервера", pet = "Сразу в загон" },
	rushNews = "%s включает золотой час! Блестящие в %d раз чаще",
	rushHere = "ЗОЛОТОЙ ЧАС",
	-- codes
	codeButton = "Промокод",
	codeTitle = "Промокод",
	codeHint = "Введи код и нажми «Получить»",
	codeEmpty = "Код",
	codeTake = "ПОЛУЧИТЬ",
	codeWrong = "Такого кода нет",
	codeOld = "Этот код больше не работает",
	codeUsed = "Ты уже вводил этот код",
	codeGot = "Код принят! %s",
}

-- the level is only a nice number for the strength: every next one needs a quarter more. It changes nothing in the game.
function Config.level(strength)
	return strength < 10 and 1 or math.floor(math.log(strength / 10) / math.log(1.25) + 1e-6) + 2
end

-- the name over the head of a player with so many rebirths (nil: no rebirth yet)
function Config.title(rebirths)
	return rebirths and rebirths > 0 and Config.Rebirth.titles[math.min(rebirths, #Config.Rebirth.titles)] or nil
end

Config.byName = {}               -- name -> item; item.kind is rope or bait
for kind, list in pairs(Config.Goods) do
	for i, item in ipairs(list) do
		item.kind, item.order = kind, i
		Config.byName[item.name] = item
	end
end

Config.decorByName = {}          -- name -> item; item.kind is fence, floor or fountain
Config.DecorAttribute = { fence = "DecorFence", floor = "DecorFloor", fountain = "DecorFountain" }       -- of a player: the chosen ones
for kind, list in pairs(Config.Decor) do
	for i, item in ipairs(list) do
		item.kind, item.order = kind, i
		Config.decorByName[item.name] = item
	end
end

function Config.find(name)
	return type(name) == "string" and Config.byName[name] or nil
end

local function round(n)          -- two leading digits: 45, 97, 210, 1 900
	local step = 10 ^ math.max(0, math.floor(math.log10(math.max(1, n))) - 1)
	return math.floor(n / step + 0.5) * step
end

-- an amount of world 1 for a player whose last open world is this one
function Config.worldMoney(amount, world)
	return round(amount * 1.75 ^ (math.clamp(world, 1, #Config.Quests) - 1))
end

-- money of a daily reward
function Config.dailyMoney(index, world)
	return Config.worldMoney(Config.Daily[index].money, world)
end

-- what a field of the wheel gives this player now: { kind = "money" | "strength" | "boost" | "pet" | "rope" | "bait", amount, name, rarity,
-- stat, minutes }. The server and the window count it from the same attributes
function Config.wheelPrize(index, player)
	local field = Config.Wheel[index]
	local function money(amount)
		return { kind = "money", amount = Config.worldMoney(amount, player:GetAttribute("World") or 1) }
	end
	if field.kind == "money" then
		return money(field.money)
	elseif field.kind == "strength" then
		return { kind = "strength", amount = Config.Bars[Config.bestBar(player:GetAttribute("Bars")) or 1].gain * field.reps }
	elseif field.kind == "boost" then
		return { kind = "boost", stat = field.stat, minutes = field.minutes }
	elseif field.kind == "pet" then
		return { kind = "pet", rarity = field.rarity }
	end
	for _, item in ipairs(Config.Goods[field.kind]) do              -- the cheapest one that the player does not have
		if not Config.has(player:GetAttribute("Gear"), item.name) then
			return { kind = field.kind, name = item.name }
		end
	end
	return money(2000)
end

-- a pet of this rarity and shine for a player: always the same one, so that a window can show it before
function Config.prizePet(rarity, shiny, world)
	for _, pet in ipairs(Config.petsOfWorld[math.clamp(world or 1, 1, #Config.Quests)]) do
		if pet.rarity == rarity then
			return Config.variant(pet, shiny)
		end
	end
	return nil
end

-- what a prize of the season, of a code or of the shop for coins is for this player now; the same fields as in Config.wheelPrize
function Config.realPrize(p, player)
	if p.kind == "money" then
		return { kind = "money", amount = Config.worldMoney(p.money, player:GetAttribute("World") or 1) }
	elseif p.kind == "strength" then
		return { kind = "strength", amount = Config.Bars[Config.bestBar(player:GetAttribute("Bars")) or 1].gain * p.reps }
	elseif p.kind == "pet" then
		local pet = Config.prizePet(p.rarity, p.shiny, player:GetAttribute("World"))
		return { kind = "pet", name = pet.name, rarity = pet.rarity }
	end
	return p
end

-- points of the season for a caught pet
function Config.catchPoints(pet)
	return Config.Season.points[pet.rarity] * (Config.Season.shiny[pet.shiny] or 1)
end

-- the finished level (0 to 20) for so many points, the points of the next level that are already there, and how many it needs (nil: all done)
function Config.seasonLevel(points)
	local S = Config.Season
	for level = 1, #S.levels do
		local need = S.first + S.more * (level - 1)
		if points < need then
			return level - 1, points, need
		end
		points = points - need
	end
	return #S.levels, 0, nil
end

-- seconds until the end of the season, nil: it has no end yet
function Config.seasonLeft(now)
	return Config.Season.ends and os.time(Config.Season.ends) - now or nil
end

-- the number of a purchase on the page of the game, 0 = not made yet
function Config.offerId(offer)
	return offer.gamepass or offer.product or 0
end

-- a purchase by its place: "Robux" or "Spins" and a number, "Season" = the golden pass
Config.SeasonPass = { kind = "pass", pass = "SeasonGold", gamepass = Config.Season.gamepass, price = Config.Season.price }
function Config.offer(list, index)
	if list == "Season" then
		return Config.SeasonPass
	end
	return (list == "Robux" or list == "Spins") and type(index) == "number" and Config[list][index] or nil
end

-- "$400", "+200 силы", "Редкий питомец"; format makes short numbers
function Config.prizeText(prize, format)
	local T = Config.Text
	if prize.kind == "money" then
		return string.format(T.prizeMoney, format(prize.amount))
	elseif prize.kind == "strength" then
		return string.format(T.prizeStrength, format(prize.amount))
	elseif prize.kind == "boost" then
		return string.format(T.prizeMinutes, T.prizeBoost[prize.stat], prize.minutes)
	elseif prize.kind == "pet" then
		return prize.name or T.prizePetLong[prize.rarity]
	elseif prize.kind == "coins" then
		return string.format(T.prizeCoins, prize.coins)
	elseif prize.kind == "spins" then
		return string.format(T.prizeSpins, prize.spins)
	elseif prize.kind == "rush" then
		return string.format(T.prizeRush, prize.minutes)
	end
	return prize.name
end

-- the part of the multiplier that friends give: 1.2 with two of them on the server
function Config.friends(player)
	return 1 + Config.Friends.bonus * math.min(player:GetAttribute("Friends") or 0, Config.Friends.max)
end

-- everything earned is so many times more: a bonus of the wheel, rebirths, and for "Money" friends on the server and the pass "x2 денег".
-- stat: "Money" or "Strength", now = workspace:GetServerTimeNow()
function Config.boost(player, stat, now)
	return ((player:GetAttribute("Boost" .. stat) or 0) > now and 2 or 1) * (1 + (player:GetAttribute("Rebirths") or 0)) * (stat == "Money" and Config.friends(player) * (player:GetAttribute("PassMoney") and 2 or 1) or 1)
end

-- names in the attributes Gear, Bars, DailyTaken, Album: "a|b|c"
function Config.has(list, name)
	return string.find("|" .. (list or "") .. "|", "|" .. name .. "|", 1, true) ~= nil
end

-- does somebody at this place stand on the strip for throwing
function Config.atEdge(position)
	local e = Config.Edge
	return position.Z >= e.z0 and position.Z <= e.z1 and math.abs(position.X) <= e.half
end

-- the best bar this player has bought (nil: none)
function Config.bestBar(owned)
	for i = #Config.Bars, 1, -1 do
		if Config.has(owned, i) then
			return i
		end
	end
	return nil
end

-- pets: name, world and rarity come from PetData, the numbers grow from world to world.
-- Epic pets give strength, all others give money.
Config.Pets = {}
Config.petByName = {}
Config.petsOfWorld = {}
for i, data in ipairs(PetData) do
	local rarity = Config.Rarity[data.rarity]
	local pet = {
		index = i, name = data.name, kind = data.name, shiny = 0, world = data.world, rarity = data.rarity, hover = data.hover == true,
		power = round(10 * 2.5 ^ (data.world - 1) * rarity.power),
		gives = data.rarity == 3 and "Strength" or "Money",
	}
	local income = 1.6 ^ (data.world - 1) * rarity.income
	pet.income = pet.gives == "Money" and round(income) or math.max(1, round(pet.power * 0.0001))
	pet.price = math.max(20, round(income * 45))
	Config.Pets[i] = pet
	Config.petByName[pet.name] = pet
	Config.petsOfWorld[pet.world] = Config.petsOfWorld[pet.world] or {}
	table.insert(Config.petsOfWorld[pet.world], pet)
	for k, shine in ipairs(Config.Shiny) do                  -- the same pet, but its name, income and price are its own
		local other = table.clone(pet)
		other.name, other.shiny = shine.mark .. pet.name, k
		other.income, other.price = pet.income * shine.income, pet.price * shine.income
		Config.petByName[other.name] = other
	end
end

-- shiny: 0 or nil = usual, 1 golden, 2 rainbow, 3 snow
function Config.variant(pet, shiny)
	local shine = shiny and Config.Shiny[shiny]
	return shine and Config.petByName[shine.mark .. pet.kind] or Config.petByName[pet.kind]
end

function Config.petColor(pet)
	return (Config.Shiny[pet.shiny] or Config.Rarity[pet.rarity]).color
end

-- "Редкий" or "Редкий, золотой"
function Config.rarityText(pet)
	local shine = Config.Shiny[pet.shiny]
	return Config.Rarity[pet.rarity].name .. (shine and ", " .. shine.word or "")
end

-- which one goes first: the stronger, then the one that earns more
function Config.better(a, b)
	if a.power ~= b.power then
		return a.power > b.power
	end
	return a.income > b.income
end

-- names of caught kinds are kept in the attribute Album: "|Щенок|Пчёлка|"
function Config.inAlbum(album, name)
	return string.find(album or "", "|" .. name .. "|", 1, true) ~= nil
end

function Config.kindsCaught(album, world)
	local count = 0
	for _, pet in ipairs(Config.petsOfWorld[world] or {}) do
		if Config.inAlbum(album, pet.name) then
			count = count + 1
		end
	end
	return count
end

-- does this pet count for the quest of a world
function Config.questCounts(world, pet)
	local quest = Config.Quests[world]
	if not quest or pet.world ~= world then
		return false
	end
	return quest.kind == "any" or quest.kind == "kinds" or quest.kind == "rarity" and pet.rarity >= quest.rarity
		or quest.kind == "pet" and pet.kind == quest.pet
end

function Config.questText(world)
	local quest = Config.Quests[world]
	if quest.kind == "pet" then
		return string.format(Config.Text.quest.pet, quest.pet)
	elseif quest.kind == "rarity" then
		return string.format(Config.Text.quest.rarity[quest.rarity], quest.need)
	end
	return string.format(Config.Text.quest[quest.kind], quest.need)
end

-- "+$3/с" or "+1 силы/с"; format makes short numbers
function Config.income(pet, format)
	return string.format(pet.gives == "Money" and Config.Text.incomeMoney or Config.Text.incomeStrength, format(pet.income))
end

return Config
