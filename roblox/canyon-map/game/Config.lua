-- Config: every number and text of the game: goods, pull-up bars, pets, catching.
-- Models of weapons, ropes and baits are Tools in the folder Items next to this module; pets are in PetData.
local PetData = require(script.Parent:WaitForChild("PetData"))

local Config = {}

Config.StartMoney = 250          -- given once, to a new player
Config.SellShare = 0.5           -- a weapon is bought back for a half of its price
Config.Reach = 24                -- studs from the middle of a stall; checked by the server
Config.Circle = 15               -- the window opens inside the light circle

-- power: how much one hit weakens a pet. range: studs. wait: seconds between hits.
-- targets: how many pets one shot can hit. splash: also hits pets around the target.
Config.Starter = {
	{ name = "Деревянный меч", power = 2, range = 12, wait = 0.6 },
	{ name = "Нож", power = 1.5, range = 10, wait = 0.35 },
	{ name = "Молот", power = 3, range = 12, wait = 1 },
}

Config.Goods = {
	weapon = {
		{ name = "Каменный нож", price = 80, power = 3, range = 11, wait = 0.4 },
		{ name = "Рогатка", price = 400, power = 14, range = 45, wait = 0.8, gun = true },
		{ name = "Золотой нож", price = 1800, power = 40, range = 11, wait = 0.4 },
		{ name = "Арбалет", price = 8400, power = 220, range = 60, wait = 1, gun = true },
		{ name = "Ледяной кинжал", price = 30000, power = 600, range = 12, wait = 0.4 },
		{ name = "Дробовик", price = 110000, power = 3500, range = 36, wait = 1.1, gun = true, targets = 3, spread = 9 },
		{ name = "Огненный клинок", price = 380000, power = 9000, range = 13, wait = 0.4 },
		{ name = "Плазменный бластер", price = 1300000, power = 45000, range = 75, wait = 0.5, gun = true },
		{ name = "Звёздный нож", price = 4200000, power = 140000, range = 14, wait = 0.35 },
		{ name = "Драконья пушка", price = 17000000, power = 800000, range = 70, wait = 1.3, gun = true, targets = 5, spread = 14 },
	},
	-- power is added to the strength of the player; length: how far the bait flies
	rope = {
		{ name = "Бечёвка", price = 0, power = 5, length = 36 },
		{ name = "Верёвка", price = 150, power = 20, length = 40 },
		{ name = "Морской канат", price = 1500, power = 65, length = 44 },
		{ name = "Живая лиана", price = 7000, power = 250, length = 48 },
		{ name = "Стальной трос", price = 25000, power = 900, length = 52 },
		{ name = "Ледяная цепь", price = 90000, power = 3500, length = 56 },
		{ name = "Лавовый трос", price = 320000, power = 14000, length = 60 },
		{ name = "Кристальная нить", price = 1100000, power = 55000, length = 64 },
		{ name = "Звёздный трос", price = 3500000, power = 200000, length = 68 },
		{ name = "Драконий ус", price = 11000000, power = 800000, length = 75 },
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

-- stall in workspace.CanyonMap["00_FarmSpawn"].Shops -> what it does
Config.Stalls = {
	WeaponShop = { mode = "buy", kind = "weapon", title = "Магазин оружия", hint = "Ослабь питомца перед ловлей", paint = "Blue", icon = "sword" },
	RopeShop = { mode = "buy", kind = "rope", title = "Магазин тросов", hint = "Крепкий трос держит сильных питомцев", paint = "Red", icon = "cart" },
	BaitShop = { mode = "buy", kind = "bait", title = "Магазин приманок", hint = "Редкие питомцы любят вкусное", paint = "Purple", icon = "cart" },
	SellWeapons = { mode = "sellWeapon", title = "Продать оружие", hint = "Ненужное оружие — в деньги", paint = "Green", icon = "cash" },
	SellPets = { mode = "sellPet", title = "Продать питомцев", hint = "Освободи место в загоне", paint = "Orange", icon = "paw" },
}

-- where the button "Магазин" brings the player: between the stalls with weapons and ropes, outside of their circles
Config.ShopSpot = { at = Vector3.new(83, 4, -94), look = Vector3.new(83, 4, -60) }

-- pull-up bars: models Bar1..Bar6 in the folder Gym of the spawn. A bar works while the strength is between
-- from and to; every pull-up adds gain.
Config.Bars = {
	{ name = "Деревянный турник", from = 0, to = 1000, gain = 2 },
	{ name = "Железный турник", from = 1000, to = 10000, gain = 10 },
	{ name = "Ледяной турник", from = 10000, to = 100000, gain = 70 },
	{ name = "Лавовый турник", from = 100000, to = 1000000, gain = 500 },
	{ name = "Кристальный турник", from = 1000000, to = 10000000, gain = 3500 },
	{ name = "Драконий турник", from = 10000000, to = math.huge, gain = 25000 },
}
Config.RepWait = 0.28            -- the fastest pull-ups
Config.AutoRep = 1.2             -- without clicks the player still pulls up, slowly
Config.BarReach = 14

-- rarities: chance = share of pets in a world, bite = chance to bite in one second near the bait
Config.Rarity = {
	{ name = "Обычный", color = Color3.fromRGB(196, 206, 224), chance = 56, bite = 0.55, power = 1, income = 1 },
	{ name = "Редкий", color = Color3.fromRGB(92, 176, 255), chance = 26, bite = 0.24, power = 2.2, income = 3 },
	{ name = "Эпический", color = Color3.fromRGB(196, 118, 255), chance = 13, bite = 0.10, power = 5, income = 9 },
	{ name = "Легендарный", color = Color3.fromRGB(255, 196, 60), chance = 5, bite = 0.05, power = 12, income = 30 },
}

-- round glades where the pets live: three in every world, the same places as in tools/zones.py
Config.Glades = { centers = { 54, 124, 196 }, radius = 23 }      -- studs from the start of the world
Config.PetsInGlade = 4
Config.PetLife = { 150, 300 }    -- seconds before a wild pet is replaced by another one
Config.PenPlaces = 18            -- 6 x 3 places in a pen
Config.MinEnergy = 0.3            -- a weapon cannot weaken a pet below this part of its power
Config.RestTime = 40             -- a pet that was not hit for so long is strong again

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
	{ kind = "any", need = 40, reward = 180000 },
	{ kind = "rarity", rarity = 3, need = 12, reward = 400000 },
	{ kind = "kinds", need = 8, reward = 900000 },
	{ kind = "rarity", rarity = 2, need = 30, reward = 1800000 },
	{ kind = "rarity", rarity = 3, need = 18, reward = 4000000 },
	{ kind = "rarity", rarity = 4, need = 5, reward = 8000000 },
	{ kind = "pet", pet = "Золотой дракон", need = 1, reward = 25000000 },
}

-- catching. pull = strength + rope power; ratio = pull / (power of the pet * its energy)
Config.Catch = {
	reel = 1.5,                  -- studs per second at ratio 1, by itself
	tap = 0.75,                  -- studs for one click at ratio 1
	maxRatio = 3,                -- a stronger player is not faster than this
	weak = 0.2,                  -- below this ratio the rope breaks at once
	jerk = 3.2,                  -- studs per second lost while the pet jerks, at ratio 1
	calm = { 2.2, 3.6 },         -- seconds between jerks
	jerkTime = { 0.8, 1.3 },
	near = 6,                    -- the pet is caught at this distance
	spare = 16,                  -- the pet escapes when it is so much farther than the length of the rope
	time = 75,
	waitBite = 25,               -- the bait comes back if nobody bites
	tapWait = 0.09,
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
	weaponInfo = "Сила %s",
	ropeInfo = "Сила +%s",
	baitInfo = "Сила %s · удача x%s",
	noWeapons = "Продавать пока нечего",
	noWeaponsHint = "Здесь появится оружие из магазина. Стартовое не продаётся.",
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
	allDoneHint = "Собери всех питомцев каньона",
	locked = "Мир %d закрыт. Сначала выполни задание",
	lockedQuest = "%s  ·  %d из %d",
	lockedFar = "Закрыто: сначала выполни задание мира %d",
	goWorld = "В мир %d",
	albumDone = "Поймано: %d из %d",
	barWeak = "Нужно силы: %s",
	barDone = "Этот турник стал лёгким. Иди на «%s»!",
	getOff = "Слезть",
	pull = "ТЯНИ!",
	jerk = "РЫВОК! ДЕРЖИ!",
	cancel = "Смотать трос",
	waiting = "Приманка брошена. Ждём, кто клюнет…",
	running = "К приманке бегут: %d",
	nobody = "Рядом нет питомцев. Брось ближе к ним",
	hooked = "Клюнул! Нажимай быстрее!",
	hintCast = "Возьми трос и нажми на поляну",
	hintThrow = "Нажми, куда бросить приманку",
	power = "Ты %s  ·  Питомец %s",
	tooStrong = "Трос порвался! %s сильнее: %s против %s",
	escaped = "%s сорвался и убежал",
	noBite = "Никто не клюнул. Попробуй другое место",
	penFull = "В загоне нет места. Продай кого-нибудь",
	notHere = "Бросай приманку в мирах каньона",
	home = "Домой",
	shopButton = "Магазин",
	indexButton = "Индекс",
	indexTitle = "Индекс · %d из %d",
	indexWorld = "Мир %d · %s",
	indexCount = "%d / %d",
	petsTitle = "Мои питомцы · %d из %d",
	petsIncome = "Доход: %s",
	petsNone = "Здесь будут твои питомцы",
	petsNoneHint = "Поймай питомца тросом на поляне, и он поселится в твоём загоне.",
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
	worldReward = "Награда: +$%s",
	worldTitle = "МИР %d",
	allDoneTitle = "ВСЕ МИРЫ ПРОЙДЕНЫ!",
}

-- the level is only a nice number for the strength: every next one needs a quarter more. It changes nothing in the game.
function Config.level(strength)
	return strength < 10 and 1 or math.floor(math.log(strength / 10) / math.log(1.25) + 1e-6) + 2
end

Config.byName = {}               -- name -> item; item.kind is weapon, rope or bait
Config.weapons = {}              -- everything that can hit, starter weapons too
for kind, list in pairs(Config.Goods) do
	for i, item in ipairs(list) do
		item.kind, item.order = kind, i
		Config.byName[item.name] = item
		if kind == "weapon" then
			Config.weapons[item.name] = item
		end
	end
end
for _, item in ipairs(Config.Starter) do
	Config.weapons[item.name] = item
end

function Config.find(name)
	return type(name) == "string" and Config.byName[name] or nil
end

function Config.sellPrice(item)
	return math.floor(item.price * Config.SellShare)
end

local function round(n)          -- two leading digits: 45, 97, 210, 1 900
	local step = 10 ^ math.max(0, math.floor(math.log10(math.max(1, n))) - 1)
	return math.floor(n / step + 0.5) * step
end

-- pets: name, world and rarity come from PetData, the numbers grow from world to world.
-- Epic pets give strength, all others give money.
Config.Pets = {}
Config.petByName = {}
Config.petsOfWorld = {}
for i, data in ipairs(PetData) do
	local rarity = Config.Rarity[data.rarity]
	local pet = {
		index = i, name = data.name, world = data.world, rarity = data.rarity, hover = data.hover == true,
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
		or quest.kind == "pet" and pet.name == quest.pet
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
