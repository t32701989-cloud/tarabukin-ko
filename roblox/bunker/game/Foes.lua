--!strict
-- The zombies: a new kind every ten days, up to the boss of the last day. ReplicatedStorage.Bunker.Foes
local Foes = {}

-- hp, hit (a player), break_ (the gate) are for the day when the kind comes; speed in studs per second
Foes.Kinds = {
	{ id = "walker", name = "Зомби", day = 1, hp = 60, speed = 9, hit = 9, gate = 6, pay = 4, height = 5.4, wide = 1.4, reach = 4.2 },
	{ id = "walker2", name = "Зомби", day = 4, hp = 66, speed = 10, hit = 9, gate = 6, pay = 4, height = 5.4, wide = 1.4, reach = 4.2 },
	{ id = "strong", name = "Силач", day = 11, hp = 150, speed = 9.5, hit = 15, gate = 14, pay = 9, height = 7, wide = 2, reach = 5 },
	{ id = "mutant", name = "Мутант", day = 21, hp = 190, speed = 12, hit = 18, gate = 16, pay = 13, height = 6.4, wide = 1.8, reach = 5.4 },
	{ id = "runner", name = "Бегун", day = 31, hp = 90, speed = 19, hit = 13, gate = 8, pay = 11, height = 5, wide = 1.3, reach = 4.2 },
	{ id = "armored", name = "Броненосец", day = 41, hp = 330, speed = 9, hit = 18, gate = 18, pay = 18, height = 6, wide = 1.6, reach = 4.6 },
	{ id = "toxic", name = "Плевун", day = 51, hp = 170, speed = 10, hit = 14, gate = 20, pay = 18, height = 5.8, wide = 1.6, reach = 34, spit = true },
	{ id = "nightmare", name = "Кошмар", day = 61, hp = 260, speed = 16, hit = 22, gate = 22, pay = 24, height = 7.6, wide = 1.7, reach = 5.4 },
	{ id = "golem", name = "Голем", day = 71, hp = 950, speed = 7.5, hit = 34, gate = 60, pay = 60, height = 10, wide = 2.8, reach = 6.6 },
	{ id = "boss", name = "ХОЗЯИН ГОРОДА", day = 365, hp = 60000, speed = 10, hit = 45, gate = 260, pay = 5000, height = 18, wide = 5, reach = 11, boss = true },
} :: { any }
Foes.ById = {} :: { [string]: any }
for i, kind in ipairs(Foes.Kinds) do
	kind.index = i
	Foes.ById[kind.id] = kind
end

Foes.Tiers = { "обычные зомби", "силачи", "мутанты", "бегуны", "броненосцы", "плевуны", "кошмары", "големы" }

function Foes.tier(day: number): number
	return math.floor((day - 1) / 10)
end

-- how much stronger everything is on this day: hp; the blow against the gate; the money
function Foes.power(day: number): (number, number, number)
	local t = Foes.tier(day)
	return 1.13 ^ t, 1.12 ^ t, 1.1 ^ t
end

-- the blow against a player grows slowly: the health of a player does not grow a hundred times
function Foes.hit(kind: any, day: number): number
	return kind.hit * (1 + math.min(1.2, Foes.tier(day) * 0.035))
end

-- the kinds of this day with their weights: the newest one comes most often
function Foes.mix(day: number): { { any } }
	local out: { { any } } = {}
	for _, kind in ipairs(Foes.Kinds) do
		if not kind.boss and kind.day <= day then
			local age = math.floor((day - kind.day) / 10)
			local w = age == 0 and 5 or age == 1 and 4 or 2.4
			if kind.id == "walker" or kind.id == "walker2" then
				w = day <= 10 and 5 or math.max(0.6, 4 - age * 0.5)
			elseif kind.id == "golem" then
				w = 0.8
			end
			table.insert(out, { kind, w })
		end
	end
	return out
end

function Foes.pick(rng: Random, day: number): any
	local mix, sum = Foes.mix(day), 0
	for _, one in ipairs(mix) do
		sum += one[2]
	end
	local at = rng:NextNumber() * sum
	for _, one in ipairs(mix) do
		at -= one[2]
		if at < 0 then
			return one[1]
		end
	end
	return mix[1][1]
end

-- how many come in the night, how many walk about in the day (for the number of players)
function Foes.night(day: number, players: number): number
	local blood = day % 10 == 0 and 1.5 or 1                   -- every tenth night is a red one
	return math.floor((5 + math.min(45, day * 0.45 + math.sqrt(day) * 1.4)) * (1 + 0.45 * (players - 1)) * blood)
end

function Foes.day(day: number, players: number): number
	return math.floor(math.min(16, 3 + day * 0.12) + (players - 1) * 2)
end

Foes.Alive = 26                                                -- at the same time

return Foes
