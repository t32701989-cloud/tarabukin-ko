"""How long does the game take? Plays it with the real numbers of game/Config.lua: python3 economy.py <luau binary>

The player is an ordinary one: 3 clicks a second, throws the rope to the glade that suits the quest, buys what helps most, trains on
the best bar only when the pets are too strong, holds the scale of the rope in the green zone most of the time and takes the daily rewards. The time is an average of several random games. It is a model, not a real player.
"""
import json
import os
import random
import statistics
import subprocess
import sys
import tempfile

GAME = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game")
DUMP = """
local function j(v)
  if type(v) == "table" then
    if #v > 0 then local t = {} for _, x in ipairs(v) do t[#t+1] = j(x) end return "[" .. table.concat(t, ",") .. "]" end
    local t = {} for k, x in pairs(v) do t[#t+1] = string.format("%q:", tostring(k)) .. j(x) end return "{" .. table.concat(t, ",") .. "}"
  elseif type(v) == "string" then return '"' .. v .. '"'
  elseif v == math.huge then return "1e300" end
  return tostring(v)
end
print(j({ goods = C.Goods, bars = C.Bars, tug = C.Tug, aim = C.Aim, daily = C.Daily, pets = C.Pets, rarity = C.Rarity, quests = C.Quests, catch = C.Catch, money = C.StartMoney,
  places = C.PenPlaces, life = C.PetLife, count = C.PetsInGlade, glades = C.Glades }))
"""


def config(luau):
    read = lambda n: open(os.path.join(GAME, n + ".lua"), encoding="utf-8").read()
    code = ('Vector3 = { new = function() return 0 end }\nColor3 = { fromRGB = function() return 0 end }\nlocal Mods = {}\nlocal script = { Parent = { WaitForChild = function(_, n) return n end } }\n'
            'local require = function(n) return Mods[n] or {} end\nMods.PetData = (function()\n%s\nend)()\nlocal C = (function()\n%s\nend)()\n%s' % (read("PetData"), read("Config"), DUMP))
    with tempfile.NamedTemporaryFile("w", suffix=".lua", encoding="utf-8", delete=False) as f:
        f.write(code)
    try:
        return json.loads(subprocess.run([luau, f.name], stdout=subprocess.PIPE, text=True, check=True).stdout)
    finally:
        os.remove(f.name)


CLICKS, NEXT, TRIP = 3.0, 4.5, 30.0            # clicks a second; seconds for the scale and between two throws; to the stalls or the bars and back
GREEN = 0.85                                   # part of the time in the green zone
THROW = (0.2, 0.5, 0.85)                       # an ordinary throw to the near, middle and far glade, see game/Aim.lua
HELD, SKILL = (1.0, 0.98, 0.95, 0.7), (0.05, 0.15, 0.7, 2.0)      # chance to hold a pet of every rarity at ratio 1.5 and how it falls


class Player:
    def __init__(self, c, rng):
        self.c, self.rng, self.t = c, rng, 0.0
        self.money, self.strength = float(c["money"]), 0.0
        self.has = {"rope": 0, "bait": 0}
        self.pen, self.world = [], 1
        self.trained, self.log, self.failed = 0.0, [], 0
        self.bars, self.rewards = [], 0
        self.wild = {}

    def item(self, kind):
        return self.c["goods"][kind][self.has[kind]]

    def wait(self, s):
        self.t += s
        d = self.c["daily"]
        while self.rewards < len(d) and self.t >= d[self.rewards]["minutes"] * 60:      # one day: later rewards are left out
            self.money += d[self.rewards]["money"] * 1.75 ** (self.world - 1)
            self.rewards += 1
        self.money += s * sum(p["income"] for p in self.pen if p["gives"] == "Money")
        self.strength += s * sum(p["income"] for p in self.pen if p["gives"] == "Strength")
        for g in self.wild:
            for w in self.wild[g]:
                w[1] -= s
            self.wild[g] = [w for w in self.wild[g] if w[1] > 0]
        self.fill()

    def fill(self):
        r, pets = self.c["rarity"], [p for p in self.c["pets"] if p["world"] == self.world]
        for g, list_ in self.wild.items():
            while len(list_) < self.c["count"]:
                k = self.rng.choices(range(4), [x["chance"] * (self.c["glades"]["rare"][g] if i else 1) for i, x in enumerate(r)])[0] + 1
                list_.append([self.rng.choice([p for p in pets if p["rarity"] == k]), self.rng.uniform(*self.c["life"])])

    def pull(self):
        return self.strength + self.item("rope")["power"]

    def ratio(self, pet):
        return self.pull() / pet["power"]

    def catch(self, glade):
        """one throw; returns the caught pet or None"""
        c, bait, aim = self.c["catch"], self.item("bait"), self.c["aim"]
        self.wait(NEXT + aim["flight"][0] + aim["flight"][1] * (self.world - 1))
        lucky = 1 + (aim["luck"] - 1) * THROW[glade] ** 2
        first, pet = 1e9, None                                # all pets of the glade run to the bait, the first bite counts
        for w in self.wild[glade]:
            k = self.c["rarity"][w[0]["rarity"] - 1]["bite"]
            luck = lucky if w[0]["rarity"] > 1 else 1
            t = self.rng.expovariate(2 * min(0.95, k * bait["luck"] * 2 * luck)) + 1.2 + self.rng.expovariate(min(0.95, k * bait["luck"] ** 0.5 * bait["power"] / 24 * luck))
            if t < first:
                first, pet = t, w[0]
        self.wait(min(c["waitBite"], first))
        if first > c["waitBite"]:
            return None
        ratio, tug = self.ratio(pet), self.c["tug"]
        calm, jerk = sum(c["calm"]) / 2, sum(c["jerkTime"]) / 2
        speed = tug["reel"] * min(ratio, tug["maxRatio"]) ** 0.6 * GREEN * (calm + 0.3 * jerk) / (calm + jerk)
        if ratio < c["weak"]:
            self.wait(1.5)
            self.failed += 1
            return None
        if self.rng.random() < 1 - min(1.0, HELD[pet["rarity"] - 1] * min(1.0, ratio / 1.5) ** SKILL[pet["rarity"] - 1]):
            self.wait(9)
            self.failed += 1
            return None
        self.wait((c["start"] - c["near"]) / speed + 1.25 + min(1.5, 240 * (self.world - 0.5) / 1500))
        if len(self.pen) >= self.c["places"]:
            low = min(self.pen, key=lambda p: p["price"])
            self.pen.remove(low)
            self.money += low["price"]
        self.pen.append(pet)
        self.wild[glade] = [w for w in self.wild[glade] if w[0] is not pet]
        self.fill()
        return pet

    def bar(self):
        return self.bars[-1] if self.bars else None

    def shopping(self):
        bought = False
        while True:
            options = []
            for kind, list_ in self.c["goods"].items():
                i = self.has[kind] + 1
                if i < len(list_) and list_[i]["price"] <= self.money:
                    options.append((list_[i]["price"], kind))
            bars = self.c["bars"]
            if len(self.bars) < len(bars) and bars[len(self.bars)]["price"] <= self.money:
                options.append((bars[len(self.bars)]["price"], "bar"))
            if not options:
                return bought
            price, kind = min(options)
            self.money -= price
            if kind == "bar":
                self.bars.append(self.c["bars"][len(self.bars)])
            else:
                self.has[kind] += 1
            bought = True

    def cheapest(self):
        left = [l[self.has[k] + 1]["price"] for k, l in self.c["goods"].items() if self.has[k] + 1 < len(l)]
        left += [b["price"] for b in self.c["bars"][len(self.bars):][:1]]
        return min(left) if left else 1e300

    def play(self):
        for world, quest in enumerate(self.c["quests"], 1):
            self.world, self.wild = world, {0: [], 1: [], 2: []}
            self.fill()
            start, trained, done, kinds = self.t, self.trained, 0, set()
            trip = True
            while done < quest["need"]:
                assert self.t - start < 20 * 3600, "stuck in world %d" % world
                if trip or self.money >= self.cheapest() * 1.5:
                    self.wait(TRIP)
                    self.shopping()
                    trip = False
                def good(p):
                    if quest["kind"] == "kinds":
                        return p["name"] not in kinds
                    if quest["kind"] == "rarity":
                        return p["rarity"] >= quest["rarity"]
                    return quest["kind"] == "any" or p["name"] == quest["pet"]
                pets = [p for p in self.c["pets"] if p["world"] == world]
                target = min((p for p in pets if good(p)), key=lambda p: p["power"])
                if self.ratio(target) < 0.7:                          # too strong for now: train until it can be caught
                    need = 0.9 * target["power"] - self.item("rope")["power"]
                    self.wait(TRIP)
                    self.shopping()
                    while self.strength < need:
                        b = self.bar()
                        s = 10.0
                        self.strength += b["gain"] * CLICKS * s if b else 0
                        self.wait(s)
                        self.trained += s
                    self.shopping()
                    continue
                rare = min(p["power"] for p in pets if p["rarity"] == 2)
                pet = self.catch(2 if target["rarity"] > 1 or self.pull() > rare else 0)
                if pet and good(pet):
                    done += 1
                    kinds.add(pet["name"])
            self.money += quest["reward"]
            self.log.append((self.t - start, self.trained - trained, self.money, self.strength, dict(self.has, bar=len(self.bars) - 1), sum(p["income"] for p in self.pen if p["gives"] == "Money")))
        return self


def main():
    c = config(sys.argv[1])
    games = [Player(c, random.Random(i)).play() for i in range(30)]
    mean = lambda f: statistics.mean(f(g) for g in games)
    print("world  minutes  of them training   money/s   money left   strength   rope bait  bar")
    for i in range(len(c["quests"])):
        col = lambda k: mean(lambda g: g.log[i][k])
        has = lambda k: mean(lambda g: g.log[i][4][k] + 1)
        print("%5d %8.1f %12.1f %13.0f %12.0f %12.0f %6.1f %4.1f %4.1f" % (i + 1, col(0) / 60, col(1) / 60, col(5), col(2), col(3), has("rope"), has("bait"), has("bar")))
    print("total %.1f hours, shortest %.1f, longest %.1f" % tuple(f(g.t for g in games) / 3600 for f in (statistics.mean, min, max)))


if __name__ == "__main__":
    main()
