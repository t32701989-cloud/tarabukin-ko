"""How long there is something to buy: a middling player goes through 365 days. python3 tests/economy.py <luau binary> [items a minute]"""
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(n):
    with open(os.path.join(ROOT, "game", n + ".lua"), encoding="utf-8") as f:
        return f.read()


code = "local Random = nil :: any\n" + "".join("local %s = (function()\n%s\nend)()\n" % (n, read(n).replace("--!strict", "")) for n in ("Goods", "Foes", "Builds"))
code += r"""
local PACE = %s                                              -- things picked up in a minute of walking about
local have, level, money, built = {}, {}, 50, 0
local spent, months, last, firsts = 0, {}, 0, {}
local loot, w = 0, 0
local function worth(day)                                   -- the middle price of a thing that is sold
	local sum, all = 0, 0
	for _, one in ipairs(Goods.List) do
		if one.kind == "loot" and (one.day or 1) <= day then
			local k = one.w * (one.price >= 30 and 1 + day / 120 or 1)
			sum += one.price * k all += k
		end
	end
	return sum / all * 0.75                                  -- some of it is food and drink
end
for day = 1, 365 do
	local _, _, pay = Foes.power(day)
	local slots = 3 + (level.pack or 0) + (have.wardrobe and 1 or 0)
	local time, things = day == 1 and 240 or 135, 0
	while time > 25 do                                         -- one way out and back: 16 seconds and the things
		local n = math.min(slots, math.floor((time - 16) / (60 / PACE)))
		things += n time -= 16 + n * 60 / PACE
	end
	local eaten = have.farm and 1 or 3
	local income = math.max(0, things - eaten) * worth(day) * pay * 1.06 ^ (level.price or 0)
	local mix, sum, zombies = Foes.mix(day), 0, 0
	for _, m in ipairs(mix) do sum += m[2] end
	for _, m in ipairs(mix) do zombies += m[2] / sum * m[1].pay * pay / select(3, Foes.power(m[1].day)) end
	zombies *= Foes.night(day, 1) + math.min(4, Foes.day(day, 1))
	income += zombies + (14 + math.min(day, 60) * 0.6) * pay
	for id, v in pairs({ drill1 = 120, drill2 = 160, drill3 = 260 }) do if have[id] then income += v * pay end end
	income -= 18 * pay + (day %% 7 == 0 and 60 * pay or 0)       -- repairs, now and then the trader
	money += income
	while true do                                              -- buys the cheapest thing that there is
		local best, cost = nil, 1e18
		for _, id in ipairs(Builds.open(have, level, day)) do
			local one = Builds.ById[id]
			local give, use = Builds.power(have, true)
			local p = Builds.price(id, level[id] or 0)
			if p < cost and not (one.use and give < use + one.use) then best, cost = id, p end
		end
		if not best or cost > money then break end
		money -= cost spent += cost built += 1 last = day
		if Builds.ById[best].level then level[best] = (level[best] or 0) + 1 else have[best] = true firsts[best] = day end
	end
	if day %% 15 == 0 or day <= 5 then
		print(string.format("day %%3d  income %%9.0f  bought %%3d  money %%9.0f  pack %%d gate %%d damage %%d health %%d price %%d", day, income, built, money, level.pack or 0, level.gate or 0, level.damage or 0, level.health or 0, level.price or 0))
	end
end
local rooms = {}
for _, id in ipairs(Builds.Rooms) do table.insert(rooms, id .. " " .. tostring(firsts[id] or "-")) end
print("rooms: " .. table.concat(rooms, ", ")) print("reactor things: ", firsts.core, firsts.control, firsts.cooling, "last purchase on day " .. last)
-- does the weapon keep up: seconds of fire for the middle zombie, share of the gate that one blow takes
for _, day in ipairs({ 1, 11, 31, 61, 101, 201, 301, 361 }) do
	local hp, gate = Foes.power(day)
	local best = Goods.Weapons[1] for _, g in ipairs(Goods.Weapons) do if g.day <= day and not g.melee and g.id ~= "sniper" then best = g end end
	local mix, sum, h, b = Foes.mix(day), 0, 0, 0
	for _, m in ipairs(mix) do sum += m[2] h += m[2] * m[1].hp * hp / Foes.power(m[1].day) b += m[2] * m[1].gate * gate / select(2, Foes.power(m[1].day)) end
	print(string.format("day %%3d %%-8s zombies %%d, health %%7.0f, damage a second without levels %%4.0f, one blow against the gate %%6.0f", day, best.id, Foes.night(day, 1), h / sum, best.damage * best.rate, b / sum))
end
""" % (sys.argv[2] if len(sys.argv) > 2 else "9")
with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False, encoding="utf-8") as f:
    f.write(code)
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True)
os.remove(f.name)
print(r.stdout + r.stderr)
sys.exit(r.returncode)
