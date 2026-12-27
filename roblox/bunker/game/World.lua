--!strict
-- The city stands for ever; every three days the weather, the things and what lies on the free places change.
-- The same numbers give the same picture on the server and on the map of a player. ReplicatedStorage.Bunker.World
local Town = require(script.Parent:WaitForChild("Town")) :: any
local World = {}

World.Days = 3                                                 -- it changes every three days
World.Town = Town
World.X0, World.Z0, World.CELL = -344, -258, 2                 -- the grid for the zombies
World.NX, World.NZ = 344, 476
World.Left, World.Top = Town.Left, Town.Top                    -- x from -Left to Left, z up to Top

-- lots: what lies on the free places, name -> weight; ground, leaf, sky: colours
World.Themes = {
	{ id = "suburb", name = "Ясные дни", ground = { 96, 104, 72 }, leaf = { 84, 108, 56 }, sky = { 170, 188, 204 }, fog = 0.24,
		lots = { wreck = 4, camp = 4, forest = 3, containers = 2, army = 1 } },
	{ id = "forest", name = "Буйная зелень", ground = { 78, 98, 58 }, leaf = { 66, 106, 48 }, sky = { 156, 178, 176 }, fog = 0.3,
		lots = { forest = 6, camp = 4, wreck = 3, swamp = 2, crash = 1 } },
	{ id = "city", name = "Серое небо", ground = { 100, 100, 82 }, leaf = { 92, 98, 58 }, sky = { 182, 180, 172 }, fog = 0.3,
		lots = { wreck = 6, containers = 3, army = 3, camp = 2, forest = 2 } },
	{ id = "industry", name = "Смог", ground = { 98, 92, 76 }, leaf = { 108, 100, 58 }, sky = { 192, 172, 142 }, fog = 0.38,
		lots = { containers = 6, wreck = 5, camp = 2, crash = 2 } },
	{ id = "village", name = "Золотая осень", ground = { 118, 108, 66 }, leaf = { 176, 116, 44 }, sky = { 204, 186, 150 }, fog = 0.24,
		lots = { camp = 5, forest = 4, wreck = 3, graves = 2, containers = 1 } },
	{ id = "army", name = "Военное положение", ground = { 108, 104, 78 }, leaf = { 98, 104, 60 }, sky = { 186, 186, 170 }, fog = 0.3,
		lots = { army = 9, crash = 3, containers = 2, wreck = 1 } },
	{ id = "swamp", name = "Сырой туман", ground = { 74, 84, 56 }, leaf = { 86, 96, 52 }, sky = { 132, 150, 134 }, fog = 0.46,
		lots = { swamp = 6, graves = 2, wreck = 3, crash = 2, camp = 2 } },
	{ id = "winter", name = "Снегопад", ground = { 214, 222, 230 }, leaf = { 206, 216, 224 }, roof = { 224, 230, 236 }, sky = { 204, 214, 226 }, fog = 0.38, snow = true,
		lots = { camp = 5, wreck = 4, forest = 3, containers = 2, army = 2 } },
	{ id = "graves", name = "Тёмные дни", ground = { 84, 82, 66 }, leaf = { 104, 88, 50 }, sky = { 146, 146, 158 }, fog = 0.44,
		lots = { graves = 6, crash = 3, wreck = 4, camp = 2 } },
	{ id = "waste", name = "Пыльная буря", ground = { 146, 124, 86 }, leaf = { 140, 120, 62 }, sky = { 214, 184, 138 }, fog = 0.42,
		lots = { wreck = 6, crash = 4, containers = 3, army = 2 } },
} :: { any }

World.Names = { containers = "Груз", army = "Военные", wreck = "Авария", forest = "Роща", camp = "Лагерь", swamp = "Болото", graves = "Могилы", crash = "Вертолёт" }
World.Colors = {
	containers = { 90, 130, 180 }, army = { 118, 140, 76 }, wreck = { 226, 186, 70 }, forest = { 66, 122, 66 }, camp = { 206, 122, 66 }, swamp = { 86, 128, 104 },
	graves = { 116, 116, 128 }, crash = { 200, 90, 50 },
}
local WILD = { forest = true, swamp = true, graves = true }     -- not between the houses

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
	if round == 0 then                                          -- the first days are the friendly ones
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
	local names = {}
	for name in pairs(theme.lots) do
		table.insert(names, name)
	end
	table.sort(names)
	local lots, count = {}, {} :: { [string]: number }
	for _, slot in ipairs(Town.Slots) do
		local sum = 0
		local function weight(name: string): number                -- the same thing does not come again and again
			return WILD[name] and not slot.wild and 0 or theme.lots[name] / (1 + 3 * (count[name] or 0))
		end
		for _, name in ipairs(names) do
			sum += weight(name)
		end
		local at, free = rng:NextNumber() * sum, rng:NextNumber() > 0.86
		local turn = (slot.turn + rng:NextInteger(0, 1) * 180) % 360
		if not free then
			for _, name in ipairs(names) do
				at -= weight(name)
				if at < 0 then
					count[name] = (count[name] or 0) + 1
					table.insert(lots, { name = name, x = slot.x, z = slot.z, turn = turn })
					break
				end
			end
		end
	end
	return { theme = theme, lots = lots, block = block }
end

function World.cell(x: number, z: number): (number, number)
	return math.floor((x - World.X0) / World.CELL), math.floor((z - World.Z0) / World.CELL)
end

function World.inside(x: number, z: number): boolean             -- in the bunker
	return z < -1 and z > -222 and math.abs(x) < 128
end

-- the height of the floor: 0 in the street and in the lock, then the slope, then the rooms that lie deep
World.Deep, World.RampA, World.RampB = 18, -20, -56            -- the same numbers as in tools/plan.py
function World.floor(z: number): number
	return -World.Deep * math.clamp((World.RampA - z) / (World.RampA - World.RampB), 0, 1)
end

return World
