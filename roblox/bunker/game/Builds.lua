--!strict
-- Everything that can be built: rooms, things, levels. ReplicatedStorage.Bunker.Builds
-- cost: money; use: power that it takes; give: power that it makes; need: what must stand before; day: not earlier than this day
local Builds = {}

local function room(id: string, name: string, cost: number, info: string): any
	return { id = id, name = name, cost = cost, info = info, room = true }
end

local list: { any } = {
	room("storage", "Отсек «Склад»", 60, "Место для полок"),
	{ id = "shelf1", in_ = "storage", name = "Стеллаж", cost = 45, info = "Склад +15 мест" },
	room("generator", "Отсек «Генераторная»", 130, "Здесь делают электричество"),
	{ id = "gen1", in_ = "generator", name = "Генератор", cost = 150, give = 10, diesel = true, info = "+10 энергии. Ест топливо" },
	{ id = "lamps", name = "Свет в убежище", cost = 80, use = 2, need = "gen1", info = "Светло и спокойно" },
	{ id = "map", name = "Карта местности", cost = 140, info = "Кнопка «Карта»: дома, дроп, скупщик" },
	{ id = "spikes", name = "Колья у ворот", cost = 170, day = 2, info = "Ранят зомби у ворот" },
	{ id = "shelf2", in_ = "storage", name = "Стеллаж", cost = 180, need = "shelf1", info = "Склад +15 мест" },
	{ id = "turret1", name = "Турель", cost = 320, use = 3, need = "gen1", info = "Сама стреляет по зомби" },

	room("kitchen", "Отсек «Столовая»", 380, "Еда каждый день"),
	{ id = "stove", in_ = "kitchen", name = "Плита", cost = 260, use = 2, info = "Еда сытнее на 40%" },
	{ id = "fridge", in_ = "kitchen", name = "Холодильник", cost = 340, use = 2, info = "Утром +1 еда на склад" },
	room("bedroom", "Отсек «Спальня»", 520, "Отдых и здоровье"),
	{ id = "bunk1", in_ = "bedroom", name = "Койки", cost = 300, info = "Сон лечит полностью" },
	{ id = "sink", in_ = "kitchen", name = "Мойка", cost = 420, info = "Утром +1 вода на склад" },
	{ id = "wire", name = "Колючая проволока", cost = 480, need = "spikes", info = "Зомби у ворот медленнее" },
	{ id = "dining", in_ = "kitchen", name = "Обеденный стол", cost = 520, info = "Голод медленнее на 20%" },
	{ id = "wardrobe", in_ = "bedroom", name = "Шкафчики", cost = 560, info = "Рюкзак +1 место" },
	{ id = "panel", in_ = "generator", name = "Электрощит", cost = 640, info = "+4 энергии" , give = 4 },
	{ id = "shower", in_ = "bedroom", name = "Душ", cost = 700, use = 1, info = "Жажда медленнее на 20%" },
	{ id = "tank", in_ = "generator", name = "Бак с топливом", cost = 760, info = "Топлива влезает вдвое больше" },

	room("workshop", "Отсек «Мастерская»", 950, "Оружие и патроны"),
	{ id = "bench", in_ = "workshop", name = "Верстак", cost = 600, info = "Можно улучшать урон оружия" },
	room("medbay", "Отсек «Медблок»", 1200, "Лечение"),
	{ id = "couch", in_ = "medbay", name = "Кушетка", cost = 700, use = 1, info = "Лечит бесплатно" },
	{ id = "turret2", name = "Вторая турель", cost = 1300, use = 3, need = "turret1", info = "Сама стреляет по зомби" },
	{ id = "press", in_ = "workshop", name = "Патронный пресс", cost = 1200, use = 2, info = "Утром +24 патрона 9 мм каждому" },
	{ id = "sofa", name = "Диван", cost = 900, need = "lamps", info = "Здоровье быстрее растёт" },
	{ id = "gen2", in_ = "generator", name = "Большой генератор", cost = 1700, give = 16, diesel = true, need = "gen1", info = "+16 энергии. Ест топливо" },
	{ id = "medcab", in_ = "medbay", name = "Шкаф с лекарствами", cost = 1500, info = "Через день аптечка на склад" },
	{ id = "shelf3", in_ = "storage", name = "Стеллаж", cost = 1500, need = "shelf2", info = "Склад +25 мест" },
	{ id = "lathe", in_ = "workshop", name = "Токарный станок", cost = 1900, use = 3, info = "Утром дробь и 7,62 каждому" },

	room("water", "Отсек «Фильтрационная»", 2300, "Чистая вода"),
	{ id = "filter1", in_ = "water", name = "Фильтр", cost = 1300, use = 2, info = "Утром +2 воды" },
	room("farm", "Отсек «Ферма»", 2800, "Своя еда"),
	{ id = "crop1", in_ = "farm", name = "Грядка: кукуруза", cost = 1200, use = 1, info = "Урожай каждое утро" },
	{ id = "lab", in_ = "medbay", name = "Лаборатория", cost = 2400, use = 2, info = "Можно улучшать здоровье" },
	{ id = "flood", name = "Прожекторы", cost = 2600, use = 3, need = "turret2", info = "Ночью светло, зомби медленнее" },
	{ id = "crop2", in_ = "farm", name = "Грядка: морковь", cost = 1900, use = 1, need = "crop1", info = "Урожай каждое утро" },
	{ id = "filter2", in_ = "water", name = "Второй фильтр", cost = 2300, use = 2, need = "filter1", info = "Утром +2 воды" },
	{ id = "toolwall", in_ = "workshop", name = "Стена инструментов", cost = 2900, info = "Утром ворота чинятся на 30%" },
	{ id = "jukebox", name = "Музыкальный автомат", cost = 2600, use = 1, need = "sofa", info = "Утренний доход +5%" },
	{ id = "crop3", in_ = "farm", name = "Грядка: картошка", cost = 2700, use = 1, need = "crop2", info = "Урожай каждое утро" },

	room("radio", "Отсек «Комната управления»", 4600, "Связь с миром"),
	{ id = "station", in_ = "radio", name = "Радиостанция", cost = 2600, use = 2, info = "Скупщик платит на 20% больше" },
	room("armory", "Отсек «Оружейная»", 5600, "Оружие всегда рядом"),
	{ id = "rack", in_ = "armory", name = "Стойка с оружием", cost = 3300, info = "Покупай оружие и патроны в бункере" },
	{ id = "gen3", in_ = "generator", name = "Дизельная станция", cost = 5200, give = 24, diesel = true, need = "gen2", info = "+24 энергии. Ест топливо" },
	{ id = "turret3", name = "Третья турель", cost = 5400, use = 4, need = "turret2", info = "Сама стреляет по зомби" },
	{ id = "ammostore", in_ = "armory", name = "Ящики для патронов", cost = 4200, info = "Патронов влезает вдвое больше" },
	{ id = "cameras", in_ = "radio", name = "Камеры", cost = 4800, use = 2, info = "Зомби видны на карте" },
	{ id = "crop4", in_ = "farm", name = "Грядка: яблони", cost = 4300, use = 1, need = "crop3", info = "Урожай каждое утро" },
	{ id = "armor", in_ = "armory", name = "Бронежилеты", cost = 6200, info = "Урон от зомби -20%" },
	{ id = "antenna", in_ = "radio", name = "Антенна", cost = 5600, use = 1, info = "В дропе на 3 вещи больше" },
	{ id = "shelf4", in_ = "storage", name = "Стеллаж", cost = 5000, need = "shelf3", info = "Склад +25 мест" },
	{ id = "beacon", in_ = "radio", name = "Маяк", cost = 6500, use = 1, info = "У скупщика больше товара" },

	room("battery", "Отсек «Аккумуляторная»", 9500, "Энергия без топлива"),
	{ id = "batt1", in_ = "battery", name = "Аккумуляторы", cost = 5400, info = "Топлива уходит на треть меньше" },
	room("gym", "Отсек «Спортзал»", 11500, "Сила и скорость"),
	{ id = "treadmill", in_ = "gym", name = "Беговая дорожка", cost = 6800, use = 1, info = "Бег быстрее" },
	{ id = "solar", in_ = "battery", name = "Солнечные панели", cost = 9800, give = 20, info = "+20 энергии без топлива" },
	{ id = "weights", in_ = "gym", name = "Штанга", cost = 8600, info = "Бита и мачете бьют на 50% сильнее" },
	{ id = "flame", name = "Огнемёты у ворот", cost = 12500, use = 3, need = "flood", info = "Жгут зомби у ворот" },
	{ id = "crop5", in_ = "farm", name = "Грядка: груши", cost = 9000, use = 1, need = "crop4", info = "Урожай каждое утро" },
	{ id = "bag", in_ = "gym", name = "Боксёрская груша", cost = 11000, info = "Здоровье +25" },
	{ id = "batt2", in_ = "battery", name = "Ещё аккумуляторы", cost = 12000, need = "batt1", info = "Топлива уходит ещё на треть меньше" },
	{ id = "pantry", in_ = "kitchen", name = "Кладовая", cost = 11000, info = "Склад +30 мест" },
	{ id = "filter3", in_ = "water", name = "Третий фильтр", cost = 12000, use = 2, need = "filter2", info = "Утром +3 воды" },
	{ id = "wind", in_ = "battery", name = "Ветряки", cost = 17500, give = 26, need = "solar", info = "+26 энергии без топлива" },
	{ id = "turret4", name = "Четвёртая турель", cost = 19000, use = 4, need = "turret3", info = "Сама стреляет по зомби" },

	room("mine", "Отсек «Шахта»", 26000, "Деньги из-под земли"),
	{ id = "drill1", in_ = "mine", name = "Бур", cost = 17000, use = 4, info = "Доход каждое утро" },
	{ id = "bunk2", in_ = "bedroom", name = "Ещё койки", cost = 15000, need = "bunk1", info = "Здоровье +25" },
	{ id = "drill2", in_ = "mine", name = "Второй бур", cost = 27000, use = 4, need = "drill1", info = "Доход каждое утро" },
	{ id = "compost", in_ = "farm", name = "Компост и полив", cost = 21000, info = "Урожай вдвое больше" },
	{ id = "cistern", in_ = "water", name = "Цистерна", cost = 20000, info = "Большая вода каждое утро" },
	{ id = "tv", in_ = "bedroom", name = "Телевизор", cost = 22000, use = 1, info = "Утренний доход +10%" },
	{ id = "pallet", in_ = "storage", name = "Поддоны с ящиками", cost = 24000, need = "shelf4", info = "Склад +50 мест" },
	{ id = "drill3", in_ = "mine", name = "Большой бур", cost = 42000, use = 6, need = "drill2", info = "Доход каждое утро" },
	{ id = "crop6", in_ = "farm", name = "Грядка: апельсины", cost = 26000, use = 1, need = "crop5", info = "Урожай каждое утро" },
	{ id = "safe", in_ = "storage", name = "Сейф", cost = 30000, info = "Деньги не пропадают, если ночь проиграна" },

	room("reactor", "Отсек «Реактор»", 80000, "Энергия на всё"),
	{ id = "core", in_ = "reactor", name = "Реактор", cost = 90000, give = 150, info = "+150 энергии без топлива" },
	{ id = "control", in_ = "reactor", name = "Пульт управления", cost = 120000, use = 8, need = "core", info = "Турели стреляют вдвое чаще" },
	{ id = "cooling", in_ = "reactor", name = "Охлаждение", cost = 160000, use = 8, need = "core", info = "Турели бьют вдвое сильнее" },
}

Builds.List = list
Builds.ById = {} :: { [string]: any }
Builds.Rooms = { "storage", "generator", "kitchen", "bedroom", "workshop", "medbay", "water", "farm", "radio", "armory", "battery", "gym", "mine", "reactor" }
for i, one in ipairs(list) do
	one.order = i
	Builds.ById[one.id] = one
end

-- levels: the price is a * g ^ level
Builds.Levels = {
	{ id = "pack", name = "Рюкзак", max = 17, a = 45, g = 1.64, info = "+1 место в рюкзаке каждому" },
	{ id = "gate", name = "Ворота", max = 40, a = 70, g = 1.25, info = "Ворота прочнее" },
	{ id = "price", name = "Торговля", max = 20, a = 110, g = 1.5, info = "Продажа дороже на 6%" },
	{ id = "damage", name = "Урон оружия", max = 40, a = 260, g = 1.24, need = "bench", info = "Всё оружие и турели сильнее" },
	{ id = "health", name = "Здоровье", max = 10, a = 1500, g = 1.65, need = "lab", info = "+10 здоровья каждому" },
} :: { any }
for _, one in ipairs(Builds.Levels) do
	one.level = true
	Builds.ById[one.id] = one
end

function Builds.price(id: string, level: number): number
	local one = Builds.ById[id]
	if not one.level then
		return one.cost
	end
	local v = one.a * one.g ^ level
	local step = 10 ^ math.max(0, math.floor(math.log10(v)) - 1)
	return math.floor(v / step + 0.5) * step
end

-- how many steps of the corridor are open: the next one opens when both rooms of the last one are built
function Builds.depth(have: { [string]: any }): number
	for k = 1, #Builds.Rooms / 2 do
		if not have[Builds.Rooms[k * 2 - 1]] or not have[Builds.Rooms[k * 2]] then
			return k
		end
	end
	return #Builds.Rooms / 2
end

-- the pads that are seen now: everything whose room and neighbour stand
function Builds.open(have: { [string]: any }, level: { [string]: number }, day: number): { string }
	local out, depth = {}, Builds.depth(have)
	for i, id in ipairs(Builds.Rooms) do
		if not have[id] and math.ceil(i / 2) <= depth then
			table.insert(out, id)
		end
	end
	local few = 0
	for _, one in ipairs(list) do
		if not one.room and not have[one.id] and (not one.in_ or have[one.in_]) and (not one.need or have[one.need]) and (one.day or 1) <= day then
			table.insert(out, one.id)
			few += 1
		end
	end
	for _, one in ipairs(Builds.Levels) do
		if (not one.need or have[one.need]) and (level[one.id] or 0) < one.max then
			table.insert(out, one.id)
		end
	end
	return out
end

-- power: gives and takes. fuel = false: the diesels stand still
function Builds.power(have: { [string]: any }, fuel: boolean): (number, number)
	local give, use = 0, 0
	for _, one in ipairs(list) do
		if have[one.id] then
			use += one.use or 0
			if not one.diesel or fuel then
				give += one.give or 0
			end
		end
	end
	return give, use
end

return Builds
