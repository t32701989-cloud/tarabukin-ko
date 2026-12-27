--!strict
-- The street: which buildings stand where. The same numbers give the same street on the server and on the map of a player.
-- ReplicatedStorage.Bunker.World
local World = {}

World.Days = 3                                                 -- the street changes every three days
World.X0, World.Z0, World.CELL = -150, -258, 2                 -- the grid for the zombies
World.NX, World.NZ = 150, 294

local X = { -118, -74, -30, 30, 74, 118 }
local Z = { 60, 100, 168, 208, 248, 288 }

-- lots: name -> weight; edge: what stands far away; ground, leaf, sky: colours
World.Themes = {
	{ id = "suburb", name = "Пригород", edge = "Forest", ground = { 96, 104, 72 }, leaf = { 78, 106, 56 }, sky = { 170, 188, 204 }, fog = 0.3,
		lots = { house = 7, brickhouse = 6, cottage = 3, playground = 2, shop = 2, pharmacy = 1.5, garage = 2, forest = 1.5, gas = 1 } },
	{ id = "forest", name = "Лес", edge = "Forest", ground = { 74, 92, 58 }, leaf = { 62, 94, 50 }, sky = { 156, 178, 176 }, fog = 0.38,
		lots = { forest = 10, camp = 4, cottage = 3, swamp = 2, crash = 1, wreck = 1, army = 1 } },
	{ id = "city", name = "Город", edge = "City", ground = { 104, 102, 94 }, leaf = { 92, 98, 58 }, sky = { 182, 180, 172 }, fog = 0.36,
		lots = { ruin = 7, shop = 4, pharmacy = 3, square = 2, garage = 2, wreck = 4, gas = 2, playground = 1 } },
	{ id = "industry", name = "Промзона", edge = "City", ground = { 98, 90, 78 }, leaf = { 108, 100, 58 }, sky = { 192, 172, 142 }, fog = 0.42,
		lots = { hangar = 6, containers = 6, power = 3, garage = 4, ruin = 2, gas = 2, wreck = 2 } },
	{ id = "village", name = "Деревня", edge = "Forest", ground = { 118, 112, 66 }, leaf = { 128, 112, 48 }, sky = { 204, 186, 150 }, fog = 0.28,
		lots = { cottage = 7, barn = 5, house = 2, chapel = 1.5, camp = 1, forest = 2, graves = 1, shop = 1 } },
	{ id = "army", name = "Военная база", edge = "Dead", ground = { 112, 106, 80 }, leaf = { 98, 104, 60 }, sky = { 186, 186, 170 }, fog = 0.34,
		lots = { army = 8, hangar = 4, containers = 3, crash = 2, gas = 1, wreck = 2, power = 1 } },
	{ id = "swamp", name = "Болото", edge = "Dead", ground = { 70, 78, 54 }, leaf = { 86, 96, 52 }, sky = { 132, 150, 134 }, fog = 0.52,
		lots = { swamp = 9, cottage = 3, graves = 2, forest = 3, crash = 1.5, camp = 2 } },
	{ id = "winter", name = "Зимний посёлок", edge = "Forest", ground = { 214, 222, 230 }, leaf = { 206, 216, 224 }, roof = { 224, 230, 236 }, sky = { 204, 214, 226 }, fog = 0.44, snow = true,
		lots = { house = 5, brickhouse = 4, cottage = 5, shop = 2, chapel = 1, garage = 2, forest = 3, gas = 1 } },
	{ id = "graves", name = "Старое кладбище", edge = "Dead", ground = { 82, 80, 66 }, leaf = { 104, 88, 50 }, sky = { 146, 146, 158 }, fog = 0.5,
		lots = { graves = 9, chapel = 3, swamp = 2, forest = 2, cottage = 2, ruin = 1 } },
	{ id = "waste", name = "Пустошь", edge = "Dead", ground = { 150, 124, 84 }, leaf = { 140, 120, 62 }, sky = { 214, 184, 138 }, fog = 0.44,
		lots = { wreck = 6, crash = 3, ruin = 4, gas = 3, containers = 3, army = 2, power = 2 } },
} :: { any }

World.Names = {
	house = "Дом", brickhouse = "Дом", cottage = "Изба", shop = "Продукты", pharmacy = "Аптека", gas = "АЗС", garage = "Гаражи", ruin = "Руины", hangar = "Склад",
	containers = "Контейнеры", army = "Военные", wreck = "Авария", forest = "Лес", camp = "Лагерь", swamp = "Болото", graves = "Кладбище", playground = "Площадка",
	crash = "Вертолёт", barn = "Амбар", power = "Подстанция", square = "Площадь", chapel = "Часовня",
}
World.Colors = {
	house = { 214, 168, 106 }, brickhouse = { 196, 112, 86 }, cottage = { 170, 120, 78 }, shop = { 222, 74, 60 }, pharmacy = { 70, 196, 120 }, gas = { 240, 150, 50 },
	garage = { 150, 130, 118 }, ruin = { 150, 148, 142 }, hangar = { 120, 146, 156 }, containers = { 90, 130, 180 }, army = { 118, 140, 76 }, wreck = { 226, 186, 70 },
	forest = { 66, 122, 66 }, camp = { 206, 122, 66 }, swamp = { 86, 128, 104 }, graves = { 116, 116, 128 }, playground = { 230, 130, 160 }, crash = { 200, 90, 50 },
	barn = { 176, 66, 52 }, power = { 230, 206, 84 }, square = { 170, 176, 186 }, chapel = { 206, 206, 226 },
}

function World.block(day: number): number
	return math.floor((day - 1) / World.Days)
end

-- the theme does not repeat one of the last nights: ten themes go round in an order that is different for every game
function World.theme(seed: number, block: number): any
	local round, at = math.floor(block / #World.Themes), block % #World.Themes
	local rng, order = Random.new(seed * 31 + round * 7919), {}
	for i = 1, #World.Themes do
		order[i] = i
	end
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	if round == 0 then                                          -- the first street is the friendly one
		local k = table.find(order, 1) :: number
		order[1], order[k] = order[k], order[1]
	end
	return World.Themes[order[at + 1]]
end

-- { theme, lots = { { name, x, z, turn } } }
function World.plan(seed: number, day: number): any
	local block = World.block(day)
	local theme = World.theme(seed, block)
	local rng = Random.new(seed * 131 + block * 104729 + 17)
	local names, sum = {}, 0
	for name, w in pairs(theme.lots) do
		table.insert(names, name)
		sum += w
	end
	table.sort(names)
	local lots, count = {}, {} :: { [string]: number }
	for row, z in ipairs(Z) do
		for column, x in ipairs(X) do
			if rng:NextNumber() < 0.76 then
				local name = names[1]
				for _ = 1, 4 do                                       -- not the same one again and again
					local at = rng:NextNumber() * sum
					for _, n in ipairs(names) do
						at -= theme.lots[n]
						if at < 0 then
							name = n
							break
						end
					end
					if (count[name] or 0) < theme.lots[name] then
						break
					end
				end
				count[name] = (count[name] or 0) + 1
				local turn = rng:NextInteger(0, 3) * 90
				if math.abs(x) < 40 then
					turn = x > 0 and 270 or 90                         -- the front looks at the road
				end
				table.insert(lots, { name = name, x = x, z = z, turn = turn, row = row, column = column })
			end
		end
	end
	return { theme = theme, lots = lots, block = block }
end

function World.cell(x: number, z: number): (number, number)
	return math.floor((x - World.X0) / World.CELL), math.floor((z - World.Z0) / World.CELL)
end

function World.inside(x: number, z: number): boolean             -- in the bunker
	return z < -1 and z > -256 and math.abs(x) < 45
end

return World
