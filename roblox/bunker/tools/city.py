"""The city of Zarechny: one planned town around the bunker. Studs; the gate of the bunker looks along +Z, +X lies on the left hand.

            x  330          190 | 150        32 | 0 | -32      -150 | -190         -330
   z   0..90     wood, chapel         BUNKER, closed ground            petrol station, motel, city sign
   z     110  ------------------------------ Bunkernaya ------------------------------
   z 130..230   private houses   | houses, lane  | houses, lane     | garages, car service        (suburb)
   z     250  ------------------------------ Sadovaya --------------------------------
   z 270..368   yard, 5 storeys  | 9 storeys     | PARK             | supermarket, small shops
   z     400  ============================== prospect Mira ===========================
   z 432..520   towers, yard     | offices       | town hall square | shopping mall               (centre)
   z     540  ------------------------------ Zavodskaya ----------- broken flyover ----
   z 560..660   works, stacks    | warehouses    | containers, crane| hangars, oil, power         (industry)
   z     675  ............................... railway, station .......................
"""
import hashlib
import math
import os
import pickle

import flicker
import street
from arch import (BLUE, CONCRETE, DARK, GREEN, HOLE, IRON, PLANK, RED, RUST, SP, STEEL, TAR, WHITE, WOOD, YELLOW, bench, classic, cornice, flat_roof, flats, glass_tower, heap, ivy, pick, rnd, seed, shade, shop,
                  soft, spot, vary, wall, window)
from places import (cart, compound, container, fountain, gantry, hangar, machine, mall, park, parking, racks, silo, smokestack, tank_farm, water_tower, workshop, yard)
from props import (LEAF, bin_, billboard, block, bus, bus_stop, bush, car, cone, dumpster, fence, hedge, hedgehog, kiosk, lamp, litter, park_lamp, playground, pointer, power_pole, road_sign, sandbags,
                   traffic_light, trash_yard, tree, truck, tuft, wagon, wire)
from scene import CF, PARTS, RX, RY, RZ, T, Node, label, walk

NS = {170: 13, 0: 22, -170: 13}                                        # roads along z: x -> half of the roadway
EW = {110: 13, 250: 13, 400: 22, 540: 13}
SIDE = {13: 7, 22: 10}                                                 # the pavement
EDGE = 330                                                             # the last blocks end here
Z_END = 694
STREETS = {110: "Бункерная", 250: "Садовая", 400: "пр. Мира", 540: "Заводская"}
SLOTS = ((112, 42, 0, 1), (292, 44, 0, 1), (-292, 44, 0, 1), (-306, 204, 90, 1), (-91, 453, 0, 0), (0, 590, 0, 0), (-126, 636, 0, 0))   # free places of 40 x 40: x, z, turn, is it a wild place: something new lies there every three days

# the map of a player: name, kind, x1, x2, z1, z2
DISTRICTS = (("БУНКЕР", "army", -80, 80, 0, 90), ("ЛЕС", "green", 82, 330, 0, 90), ("ВЪЕЗД", "shop", -330, -82, 0, 90), ("ПРИГОРОД", "home", -150, 330, 130, 230), ("ГАРАЖИ", "work", -330, -190, 130, 230),
             ("ЖИЛОЙ РАЙОН", "flat", 32, 330, 270, 368), ("ПАРК", "green", -150, -32, 270, 368), ("МАГАЗИНЫ", "shop", -330, -190, 270, 368), ("БАШНИ", "flat", 190, 330, 432, 520),
             ("ЦЕНТР", "centre", -150, 150, 432, 520), ("ТОРГОВЫЙ ЦЕНТР", "shop", -330, -190, 432, 520), ("ПРОМЗОНА", "work", -330, 330, 560, 660))


# ================================================================ roads
def plates(g, name, x1, x2, z1, z2, y, h, c, mat, step=34, spread=0.04, **k):
    """a long strip in pieces with slightly different colours"""
    along = x2 - x1 >= z2 - z1
    n = max(1, round((x2 - x1 if along else z2 - z1) / step))
    for i in range(n):
        if along:
            w = (x2 - x1) / n
            g.box(name, (w, h, z2 - z1), (x1 + (i + 0.5) * w, y, (z1 + z2) / 2), vary(c, spread), mat, **k)
        else:
            w = (z2 - z1) / n
            g.box(name, (x2 - x1, h, w), ((x1 + x2) / 2, y, z1 + (i + 0.5) * w), vary(c, spread), mat, **k)


ASPHALT, PAVE, KERB, PAINT = (70, 72, 76), (138, 136, 130), (164, 162, 154), (188, 186, 172)


def dash(g, x, z, long, along_x, w=0.6, c=PAINT):
    if rnd.random() < 0.88:                                             # some paint is gone
        soft(g, "box", "Line", (long, 0.05, w) if along_x else (w, 0.05, long), (x, 0.15, z), vary(c, 0.12), SP)


def line(g, a, b, at, along_x, step=0, long=6, c=PAINT, w=0.6):
    if not step:
        n = max(1, round((b - a) / 40))
        for i in range(n):
            q = (b - a) / n
            soft(g, "box", "Line", (q * 0.98, 0.05, w) if along_x else (w, 0.05, q * 0.98), (a + (i + 0.5) * q, 0.15, at) if along_x else (at, 0.15, a + (i + 0.5) * q), vary(c, 0.1), SP)
        return
    n = int((b - a) // step)
    for i in range(n):
        p = a + (i + 0.5) * (b - a) / n
        dash(g, p, at, long, True, w, c) if along_x else dash(g, at, p, long, False, w, c)


def roads(g):
    r = g.folder("Asphalt")
    m = g.folder("Marks")
    zs = sorted(EW)
    for z, h in EW.items():
        plates(r, "Road", -EDGE - 14, EDGE + 14, z - h, z + h, 0.0, 0.24, ASPHALT, "Asphalt", 44, shadow=False)
    ends = {0: (90, 612), 170: (97, Z_END - 40), -170: (97, Z_END - 40)}
    for x, h in NS.items():
        a = ends[x][0]
        for z in zs + [None]:
            b = z - EW[z] if z else ends[x][1]
            if b - a > 4:
                plates(r, "Road", x - h, x + h, a, b, 0.0, 0.24, ASPHALT, "Asphalt", 44, shadow=False)
            if z:
                a = z + EW[z]
    # lines between the crossings
    xs = sorted(NS)
    for z, h in EW.items():
        stops = [-EDGE - 10] + [v for x in xs for v in (x - NS[x] - 11, x + NS[x] + 11)] + [EDGE + 10]
        for a, b in zip(stops[::2], stops[1::2]):
            if h == 22:
                line(m, a, b, z - 11, True, 15)
                line(m, a, b, z + 11, True, 15)
                median(g, a + 2, b - 2, z, True)
            else:
                line(m, a, b, z, True, 13)
            for s in (-1, 1):
                line(m, a, b, z + s * (h - 0.8), True, w=0.4)
    for x, h in NS.items():
        stops = [ends[x][0] + (2 if x == 0 else 14 + 15)] if x == 0 else []
        for z in zs:
            stops += [z - EW[z] - 11, z + EW[z] + 11]
        if x:
            stops = stops[1:]
        stops += [ends[x][1]]
        for a, b in zip(stops[::2], stops[1::2]):
            if b - a < 6:
                continue
            if h == 22:
                line(m, a, b, x - 11, False, 15)
                line(m, a, b, x + 11, False, 15)
                if b - a > 30:
                    median(g, a + 2, b - 2, x, False)
            else:
                line(m, a, b, x, False, 13)
            for s in (-1, 1):
                line(m, a, b, x + s * (h - 0.8), False, w=0.4)
    # zebra crossings and stop lines
    for x, hx in NS.items():
        for z, hz in EW.items():
            for along_x, s in ((True, -1), (True, 1), (False, -1), (False, 1)):
                if not along_x and z == 110 and s < 0:
                    if x:
                        continue
                    continue
                half = hz if along_x else hx                                    # crossing the road that has this width
                n = int(half * 2 // 3.2)
                for i in range(n):
                    q = -half + (i + 0.5) * half * 2 / n
                    if rnd.random() < 0.86:
                        if along_x:                                                     # stripes along x across the road along x
                            soft(m, "box", "Zebra", (6, 0.05, 1.7), (x + s * (hx + 5), 0.15, z + q), vary(PAINT, 0.12), SP)
                        else:
                            soft(m, "box", "Zebra", (1.7, 0.05, 6), (x + q, 0.15, z + s * (hz + 5)), vary(PAINT, 0.12), SP)
                side = s
                if along_x:
                    soft(m, "box", "Stop", (0.9, 0.05, half - 1.6), (x + s * (hx + 9.6), 0.15, z + side * half / 2), PAINT, SP)
                else:
                    soft(m, "box", "Stop", (half - 1.6, 0.05, 0.9), (x - side * half / 2, 0.15, z + s * (hz + 9.6)), PAINT, SP)
    # holes, cracks, repaired places, grass, drains
    d = g.folder("Wear")
    for i in range(210):
        if rnd.random() < 0.5:
            x = pick(xs)
            u, v = x + rnd.uniform(-1, 1) * (NS[x] - 2), rnd.uniform(100, 610 if x == 0 else 650)
        else:
            z = pick(zs)
            u, v = rnd.uniform(-EDGE, EDGE), z + rnd.uniform(-1, 1) * (EW[z] - 2)
        k = i % 7
        if k < 3:                                                           # a crack of three pieces, with grass
            a = rnd.uniform(0, 180)
            p = (u, v)
            for q in range(3):
                e = rnd.uniform(3, 6)
                soft(d, "box", "Crack", (e, 0.05, rnd.uniform(0.2, 0.5)), T(p[0], 0.115, p[1]) * RY(a), (38, 38, 40), SP)
                p = (p[0] + math.cos(math.radians(a)) * e * 0.85, p[1] - math.sin(math.radians(a)) * e * 0.85)
                a += rnd.uniform(-50, 50)
            tuft(d, u, v, rnd.uniform(0.6, 1.1))
        elif k < 5:
            soft(d, "box", "Patch", (rnd.uniform(5, 11), 0.05, rnd.uniform(4, 8)), T(u, 0.112, v) * RY(pick((0, 90, 4, -5))), shade(ASPHALT, pick((-0.18, -0.1, 0.1))), "Asphalt")
        elif k == 5:                                                        # a hole
            s = rnd.uniform(3, 5)
            soft(d, "cyl", "Hole", 0.1, s, (u, 0.1, v), (52, 46, 40), "Ground")
            for q in range(5):
                w = RY(q * 72 + i).point((s * 0.52, 0, 0))
                soft(d, "box", "Chunk", (rnd.uniform(0.6, 1.3), 0.4, rnd.uniform(0.5, 1)), T(u + w[0], 0.2, v + w[2]) * RY(q * 50) * RZ(14), shade(ASPHALT, 0.05), "Asphalt")
        else:
            soft(d, "box", "Lid", (2, 0.06, 2), (u, 0.13, v), (48, 50, 52), "DiamondPlate")


def median(g, a, b, at, along_x):
    """the strip between two directions: kerb, grass, bushes, low rail"""
    m = g.folder("Median")
    plates(m, "Kerb", *((a, b, at - 2, at + 2) if along_x else (at - 2, at + 2, a, b)), 0.2, 0.7, KERB, "Concrete", 40)
    plates(m, "Lawn", *((a + 0.6, b - 0.6, at - 1.4, at + 1.4) if along_x else (at - 1.4, at + 1.4, a + 0.6, b - 0.6)), 0.4, 0.5, (96, 104, 72), "Grass", 200, shadow=False)
    n = int((b - a) // 13)
    for i in range(n):
        p = a + (i + 0.5) * (b - a) / n
        x, z = (p, at) if along_x else (at, p)
        if i % 4 == 1:
            tree(m, x, z, rnd.uniform(15, 20), pick(("birch", "lime", "dead", "lime")))
        elif rnd.random() < 0.7:
            bush(m, x, z, rnd.uniform(1.6, 2.4), 0.5)
        else:
            tuft(m, x, z, 1.4, 0.5)


COLS = {"A": (190, EDGE), "B": (32, 150), "C": (-150, -32), "D": (-EDGE, -190)}
ROWS = {1: (130, 230), 2: (270, 368), 3: (432, 520), 4: (560, 660)}


def pavement(g, col, row):
    """kerbs and slabs around a block, with lamps, trees, bins"""
    m = g.folder("Pavement")
    x1, x2 = COLS[col]
    z1, z2 = ROWS[row]
    ex1 = x1 - (0 if col == "D" else 10 if col == "B" else 7)
    ex2 = x2 + (0 if col == "A" else 10 if col == "C" else 7)
    ez1 = z1 - (10 if row == 3 else 7)
    ez2 = z2 + (0 if row == 4 else 10 if row == 2 else 7)
    if row == 4 and col in "BC":
        ez2 = z2
    paved = row in (2, 3)
    c = PAVE if paved else shade(PAVE, -0.06)
    sides = [(ex1, ex2, ez1, z1, True, -1)]
    if ez2 > z2:
        sides.append((ex1, ex2, z2, ez2, True, 1))
    if ex1 < x1:
        sides.append((ex1, x1, z1, z2, False, -1))
    if ex2 > x2:
        sides.append((x2, ex2, z1, z2, False, 1))
    for a1, a2, b1, b2, along, s in sides:
        plates(m, "Pavement", a1, a2, b1, b2, 0.15, 0.7, c, "Concrete" if not paved else "Pavement_", 26, 0.05, shadow=False) if False else plates(m, "Pavement", a1, a2, b1, b2, 0.15, 0.7, c, "Concrete" if not paved else "Slate", 26, 0.05, shadow=False)
        w = (b2 - b1) if along else (a2 - a1)
        edge = (b1 if s < 0 else b2) if along else (a1 if s < 0 else a2)
        lo, hi = (a1, a2) if along else (b1, b2)
        if along:
            plates(m, "Kerb", lo, hi, edge - 0.35, edge + 0.35, 0.17, 0.74, KERB, "Concrete", 60, shadow=False)
        else:
            plates(m, "Kerb", edge - 0.35, edge + 0.35, lo, hi, 0.17, 0.74, KERB, "Concrete", 60, shadow=False)
        near = edge - s * 2.2                                                 # the row of lamps and trees
        n = max(2, round((hi - lo) / 46))
        turn = (180 if s < 0 else 0) if along else (-90 if s < 0 else 90)
        for i in range(n):
            p = lo + (i + 0.5) * (hi - lo) / n
            x, z = (p, near) if along else (near, p)
            if (i + (s > 0)) % 2 == 0 or w > 8:
                lamp(m, x, z, turn)
            q = lo + (i + 1) * (hi - lo) / n
            if i < n - 1 and row in (2, 3):
                x, z = (q, near) if along else (near, q)
                soft(m, "box", "Grate", (4, 0.1, 4), (x, 0.52, z), (74, 62, 48), "Ground")
                tree(m, x, z, rnd.uniform(14, 21), pick(("lime", "lime", "birch", "dead")), 0.5)
            r = lo + (i + 0.27) * (hi - lo) / n
            if rnd.random() < 0.4:
                x, z = (r, near) if along else (near, r)
                bin_(m, x, z)
        for _ in range(round((hi - lo) / 22)):                                # grass between the slabs, litter
            p, q = rnd.uniform(lo, hi), rnd.uniform(0.1, 0.95) * w
            x, z = (p, edge - s * q) if along else (edge - s * q, p)
            if rnd.random() < 0.55:
                tuft(m, x, z, rnd.uniform(0.6, 1.1), 0.5)
            else:
                litter(m, x - 2, x + 2, z - 1, z + 1, 1, 0.54)


def furniture(g):
    """lights, signs, stops, boards"""
    m = g.folder("Signals")
    for x, hx in NS.items():
        for z, hz in EW.items():
            px, pz = hx + 2, hz + 2
            if x == 0 or z == 400:
                traffic_light(m, x - px, z + pz, 0, 10 if hx == 22 else 0)                       # for those who come from -Z ... looks along +Z
                traffic_light(m, x + px, z - pz, 180, 10 if hx == 22 else 0)
                traffic_light(m, x + px, z + pz, 90, 10 if hz == 22 else 0)
                if z != 110:
                    traffic_light(m, x - px, z - pz, -90, 10 if hz == 22 else 0)
            else:
                road_sign(m, x - px, z + pz, "stop", 0)
                road_sign(m, x + px, z + pz, "main", 90)
                if z != 110:
                    road_sign(m, x + px, z - pz, "stop", 180)
                road_sign(m, x - px, z - pz if z != 110 else z + pz + 3, "main", -90)
            if x:
                road_sign(m, x + px + 14, z + pz, "walk", 90)
    for x, z, kind, turn in ((24.4, 172, "slow", 180), (-24.4, 200, "slow", 0), (184.6, 330, "kids", 180), (155.4, 170, "slow", 0), (-155.4, 190, "kids", 180), (-184.6, 470, "park", 0), (-250, 379.4, "park", 180), (100, 264.4, "slow", 90),
                             (24.4, 470, "no", 180), (-24.4, 340, "walk", 0), (322, 124.6, "dead", -90), (-322, 264.6, "danger", 90), (322, 264.6, "dead", -90), (260, 554.4, "danger", -90), (24.4, 575, "danger", 180)):
        road_sign(m, x, z, kind, turn)
    pointer(m, 27, 136, 180, ("↑  ЦЕНТР · ПАРК", "←  ПРИГОРОД", "→  ГАРАЖИ"))
    pointer(m, -27, 362, 180, ("↑  ВОКЗАЛ · ПРОМЗОНА", "→  СУПЕРМАРКЕТ"))
    pointer(m, 27, 500, 0, ("↓  БУНКЕР №365", "2 КМ · НЕ СТОЯТЬ"), 22, (150, 56, 44))
    for x, z, turn, name in ((-27.6, 318, -90, "ПАРК"), (27.6, 212, 90, "САДОВАЯ"), (72, 372.6, 0, "ПРОСПЕКТ МИРА"), (-238, 427.4, 180, "ТЦ ГАЛАКТИКА"), (27.6, 566, 90, "ЗАВОД"), (250, 233.6, 0, "ДАЧНАЯ")):
        bus_stop(m, x, z, turn, name)
    billboard(m, 28, 232, 180, "МЫ СТРОИМ БУДУЩЕЕ", "ГОРОД ЗАРЕЧНЫЙ · 50 ЛЕТ", (52, 92, 134))
    billboard(m, -36, 126, 180, "ВЫХОД ЕСТЬ", "БУНКЕР №365 · ВСЕГО 100 М", (150, 52, 44))
    billboard(m, -186, 238, 90, "КОЛА? ВОДА!", "ПЕЙ ДО КОНЦА СВЕТА", (208, 150, 46), DARK)
    billboard(m, 188, 526, -90, "СДАЁТСЯ", "КВАРТИРЫ · НЕДОРОГО", (92, 128, 88))


def traffic(g):
    """cars that were left: a jam on the prospect towards the bunker, wrecks at the crossings"""
    m = g.folder("Traffic")
    def row(xs, z0, z1, step, turn, share):
        z = z0
        while z < z1:
            for x in xs:
                if rnd.random() < share and all(abs(z - k) > EW[k] + 4 or rnd.random() < 0.4 for k in EW):
                    car(m, T(x + rnd.uniform(-1.4, 1.4), 0.1, z + rnd.uniform(-3, 3)) * RY(turn + rnd.uniform(-8, 8)), spots=rnd.random() < 0.4, kind=pick(("sedan", "hatch", "sedan", "van", "pickup", "taxi")))
            z += step
    row((6.4, 15.6), 132, 360, 21, 0, 0.42)                                # they all wanted to the bunker (-Z)
    row((-15.6,), 140, 360, 40, 180, 0.4)
    row((6.4, 15.6), 440, 520, 24, 0, 0.45)
    row((-7, -15.6), 440, 600, 44, 180, 0.35)
    row((160.4,), 135, 225, 30, 0, 0.7)
    row((179.6, 160.4), 272, 370, 28, 180, 0.55)
    row((-179.6,), 272, 520, 40, 180, 0.6)
    row((-160.4,), 440, 520, 30, 0, 0.6)
    def across(zs, x0, x1, step, turn, share):
        x = x0
        while x < x1:
            for z in zs:
                if rnd.random() < share and all(abs(x - k) > NS[k] + 6 for k in NS):
                    car(m, T(x + rnd.uniform(-4, 4), 0.1, z + rnd.uniform(-1, 1)) * RY(turn + rnd.uniform(-8, 8)), spots=rnd.random() < 0.4, kind=pick(("sedan", "hatch", "sedan", "van", "pickup")))
            x += step
    across((393, 384), -320, 320, 34, 90, 0.32)
    across((407, 416), -320, 320, 34, -90, 0.32)
    across((241.6,), -320, 320, 46, 90, 0.5)
    across((101.6,), 60, 320, 60, 90, 0.4)
    across((547, 531), 40, 320, 60, 90, 0.4)
    car(m, T(-8, 0.1, 246) * RY(38), kind="police", spots=1)
    car(m, T(3, 0.1, 255) * RY(120), (150, 54, 44), state="burnt")
    car(m, T(12, 0.1, 402) * RY(70), kind="taxi")
    car(m, T(-29, 0.5, 452) * RY(24), kind="police")
    car(m, T(-172, 0.1, 108) * RY(66), kind="pickup")
    bus(m, T(-17, 0.1, 391) * RY(74))
    bus(m, T(164, 0.1, 452) * RY(6), (92, 124, 150))
    bus(m, T(230, 0.1, 543) * RY(97), burnt=True)
    truck(m, T(-100, 0.1, 256) * RY(82), body="box")
    truck(m, T(-10, 0.1, 556) * RY(20), (150, 60, 50), "tanker")
    truck(m, T(174, 0.1, 604) * RY(176), (150, 120, 60), "dump")
    truck(m, T(18, 0.1, 118) * RY(24), (92, 104, 70), "tent")
    for x, z in ((-14, 236), (-10, 233), (10, 262), (24, 246), (-32, 384), (18, 386), (6, 120), (-6, 122)):
        cone(m, x, z)
    # the last line of the soldiers on the prospect
    sandbags(m, 11, 131, 14, 0)
    sandbags(m, -12, 134, 12, 0)
    hedgehog(m, -4, 137)
    hedgehog(m, 20, 139)
    # shut ends of the roads
    for s in (-1, 1):
        for z, h in EW.items():
            block(m, s * (EDGE + 9), z, 90, 3 if h == 13 else 5)
            hedgehog(m, s * (EDGE + 3), z - h * 0.5)
            soft(m, "box", "Trash", (3, 2.4, 3), T(s * (EDGE + 5), 1.2, z + h * 0.6) * RY(20), pick(((92, 70, 52), (60, 66, 72))), "WoodPlanks", shadow=True)
        truck(m, T(s * (EDGE + 3), 0.1, 400 + s * 6) * RY(8), pick(((120, 60, 50), (70, 90, 110))), "box", spots=0)


# ================================================================ the blocks
HOUSES = []                                                           # (x1, x2, z1, z2, kind) for the map of a player
NOT_HOUSES = ("Fallen", "Parking", "Yard", "Playground", "Trash", "Bins", "Drive", "Park", "Gantry", "Containers", "Ground365", "Stele", "Tanks", "Power", "StackA", "StackB", "WaterTower", "Silos")


def outline(m, kind):
    """where the walls of a house stand"""
    m = next((c for c in m.children if c.name == "House"), m)
    lo, hi = [1e9, 1e9], [-1e9, -1e9]
    for n, _, _ in walk(m):
        if n.cls in PARTS and n.name in ("Core", "Wall", "Body", "Roof", "Floor") and n.props["size"][0] * n.props["size"][2] > 3:
            cf, size = n.props["cf"], n.props["size"]
            for i, a in enumerate((0, 2)):
                h = sum(abs(cf.R[a][k]) * size[k] / 2 for k in range(3))
                lo[i], hi[i] = min(lo[i], cf.p[a] - h), max(hi[i], cf.p[a] + h)
    if lo[0] < hi[0]:
        HOUSES.append((lo[0], hi[0], lo[1], hi[1], kind))


class Block:
    def __init__(self, root, name):
        self.g = root.add(Node("Folder", name))

    def put(self, name, x, z, turn, fn, y=0):
        seed(self.g.name + name)
        m = self.g.model(name, T(x, y, z) * RY(turn))
        fn(m)
        if name.rstrip("0123456789") not in NOT_HOUSES and name not in NOT_HOUSES:
            outline(m, {"1": "home", "2": "flat", "3": "centre", "4": "work"}.get(self.g.name[-1], "shop") if self.g.name[0] != "D" or self.g.name[-1] in "14" else "shop")
        return m


def floor(g, col, row, c, mat, name="Yard"):
    x1, x2 = COLS[col]
    z1, z2 = ROWS[row]
    plates(g, name, x1, x2, z1, z2, -0.02, 0.2, c, mat, 60, 0.03 if name == "Yard" else 0, shadow=False)


def green(g, spots, tufts=(), size=(18, 26), kinds=("lime", "birch", "lime", "dead", "lime")):
    m = g.model("Green", CF())
    for x, z in spots:
        tree(m, x, z, rnd.uniform(*size), pick(kinds))
    for x1, x2, z1, z2, n in tufts:
        for _ in range(n):
            tuft(m, rnd.uniform(x1, x2), rnd.uniform(z1, z2), rnd.uniform(0.9, 1.6))


def lane(g, x, z1, z2, w=14):
    m = g.model("Lane", CF())
    plates(m, "Road", x - w / 2, x + w / 2, z1, z2, 0.0, 0.3, (92, 90, 86), "Asphalt", 30, shadow=False)
    for i in range(int((z2 - z1) // 11)):
        tuft(m, x + rnd.uniform(-1.5, 1.5), z1 + 5 + i * 11, 0.8)
    return m


def suburb(root):
    kinds = {"A": (("brick", "two", "dacha"), ("siding", "modern", "brick")), "B": (("two", "siding"), ("burnt", "dacha")), "C": (("dacha", "brick"), ("modern", "two"))}
    for col, rows in kinds.items():
        b = Block(root, col + "1")
        floor(b.g, col, 1, (96, 104, 72), "Grass", "Lawn")
        xs = {"A": (213, 260, 307), "B": (54, 128), "C": (-54, -128)}[col]
        for side, names in enumerate(rows):
            for x, kind in zip(xs, names):
                b.put("%s%d" % (kind, side), x, 155 if side == 0 else 205, 180 if side == 0 else 0, lambda m, k=kind: yard(m, k, 44, 50))
        if col != "A":
            x = 91 if col == "B" else -91
            seed(col)
            lane(b.g, x, 130, 230)
            for i in range(4):
                power_pole(b.g, x + 9.4, 140 + i * 27, 0)
            for i in range(3):
                for k in (-3, 3):
                    wire(b.g, (x + 9.4 + k, 23.4, 140 + i * 27), (x + 9.4 + k, 23.4, 167 + i * 27))
            for z in (150, 200):
                car(b.g, T(x - 4, 0.15, z) * RY(pick((0, 180))), kind=pick(("hatch", "van")))
            dumpster(b.g, x + 11, 182, 90)
            hedge(b.g, (x - 11, 134), (x - 11, 176))
            hedge(b.g, (x - 11, 186), (x - 11, 226))
        fence(b.g, (COLS[col][0] + 1, 180), (COLS[col][1] - 1, 180), "wood", 5.4, 0.08) if col == "A" else None


def garage_row(g, n, open_=()):
    """boxes 12 x 18, the doors look along +Z"""
    c = pick(((158, 108, 84), (150, 146, 136)))
    w = 12
    g.box("Wall", (n * w + 0.8, 9, 0.8), (0, 4.5, -8.6), c, "Brick")
    for i in range(n + 1):
        g.box("Wall", (0.8, 9, 17.4), (-n * w / 2 + i * w, 4.5, 0.3), c, "Brick")
    for i in range(n):
        x = -n * w / 2 + (i + 0.5) * w
        col = pick(((92, 110, 100), (118, 78, 62), (96, 104, 122), (134, 122, 92), (84, 92, 84)))
        g.box("Lintel", (w - 0.8, 1.6, 0.8), (x, 8.2, 8.6), c, "Brick")
        g.box("Roof", (w + 0.1, 0.5, 19.4), T(x, 9.4, 0) * RX(2.5), vary((104, 98, 92), 0.12), "CorrodedMetal")
        soft(g, "box", "Number", (1.6, 1.2, 0.1), (x, 8.2, 9.06), WHITE, SP).sign("Back", [label(str(41 + i), color=DARK)], glow=0.1)
        if i in open_:
            for s in (-1, 1):
                soft(g, "box", "Gate", (5.3, 7.2, 0.3), T(x + s * 7, 3.7, 10.6) * RY(s * 58), col, "CorrodedMetal", shadow=True)
            street.table(g, T(x - 1, 0.1, -6.4), 7, 2.4, spots=2, kind="Tool")
            soft(g, "box", "Shelf", (0.9, 0.3, 9), (x + 5, 5.4, -2), WOOD, "Wood")
            for k in range(3):
                soft(g, "cyl", "Tyre", 0.9, 2.4, (x - 4, 0.5 + k * 0.95, 2), DARK, SP)
            spot(g, x + 3, 0.1, 1, "Tool")
        else:
            for s in (-1, 1):
                g.box("Gate", (w / 2 - 0.5, 7.3, 0.3), (x + s * (w / 4 - 0.22), 3.7, 8.5), vary(col, 0.05), "CorrodedMetal")
            soft(g, "box", "Lock", (1, 0.8, 0.3), (x, 3.8, 8.8), IRON, "Metal")


def garages(root):
    b = Block(root, "D1")
    floor(b.g, "D", 1, (112, 104, 88), "Ground")
    b.put("RowA", -240, 176, 0, lambda m: garage_row(m, 7, (1, 5)))
    b.put("RowB", -240, 214, 180, lambda m: garage_row(m, 7, (2, 3)))
    b.put("Yard", -240, 195, 0, lambda m: (plates(m, "Road", -48, 48, -9, 9, 0.02, 0.2, (96, 94, 90), "Asphalt", 32, shadow=False), car(m, T(-20, 0.1, 1) * RY(80), state="stripped"), car(m, T(22, 0.1, -2) * RY(100), kind="van"),
                                               litter(m, -44, 44, -8, 8, 8), [tuft(m, rnd.uniform(-46, 46), rnd.uniform(-8, 8), 1.1) for _ in range(9)]))
    def service(m):
        shop(m, T(0, 0, 0), 34, 24, 12, "АВТОСЕРВИС", "Tool", (52, 74, 110), WHITE, (176, 172, 160), door=-12)
        for x in (3, 12):
            for s in (-1, 1):
                m.box("Lift", (0.8, 8, 0.8), (x + s * 3.6, 4, 9), (196, 70, 50), "Metal")
        car(m, T(3, 3.6, 9), (92, 110, 134), state="stripped", spots=0)
        car(m, T(12, 0.1, 9) * RY(180), kind="pickup")
        for k in range(4):
            soft(m, "cyl", "Tyre", 0.9, 2.6, (-7 + (k == 3) * 1.4, 0.5 + (k % 3) * 0.95, 4), DARK, SP)
        spot(m, 7.4, 0.2, 11, "Tool")
    b.put("Service", -212, 142, 180, service)
    b.put("Wash", -268, 152, 180, lambda m: workshop(m, 34, 26, 13, (132, 146, 152), "МОЙКА · ШИНЫ", "flat", (-8, 8)))
    fence(b.g, (-329, 131), (-329, 180), "concrete", 7)
    fence(b.g, (-329, 226), (-329, 229), "concrete", 7)
    fence(b.g, (-300, 131), (-329, 131), "concrete", 7)
    fence(b.g, (-329, 229), (-196, 229), "concrete", 7, 0.1)
    green(b.g, ((-312, 146), (-318, 166), (-292, 222), (-194, 196)), ((-328, -290, 134, 180, 12), (-328, -200, 224, 229, 8)), kinds=("lime", "dead", "birch"))
    dumpster(b.g, -192.6, 212, 90)


def flats_a(root):
    """five storeys around a yard"""
    b = Block(root, "A2")
    floor(b.g, "A", 2, (96, 104, 72), "Grass", "Lawn")
    brick, sand, mint = (156, 110, 86), (196, 176, 132), (166, 178, 162)
    b.put("South", 240, 284.6, 180, lambda m: flats(m, [5, 5, 5], sw=32, d=26, c=(182, 176, 160), accent=(120, 92, 74), balc=(0, 2), yard=-1, open_=(1,), bback=(3,), back=False, first=1))
    b.put("East", 315, 321, -90, lambda m: flats(m, [5, 5], sw=32, d=26, kind="brick", c=brick, trim=(206, 196, 176), accent=(188, 180, 160), balc=(0, 3), yard=1, open_=(0,), back=False, first=4, tank=True))
    b.put("North", 226, 353, 0, lambda m: flats(m, [5, 5], sw=34, d=26, kind="panel", c=sand, accent=(122, 74, 58), balc=(1,), bkind="rail", yard=-1, back=False, first=6,
                                                shops=[("ХЛЕБ", "Food", (176, 112, 48)), ("АПТЕКА", "Med", (48, 116, 78))]))
    def yard_(m):
        plates(m, "Road", 196, 296, 299, 309, 0.02, 0.22, (94, 92, 88), "Asphalt", 40, shadow=False)
        plates(m, "Road", 288, 297, 309, 368, 0.02, 0.22, (94, 92, 88), "Asphalt", 40, shadow=False)
        for x in (208, 232, 262):
            car(m, T(x, 0.1, 306) * RY(90 + rnd.uniform(-7, 7)))
        car(m, T(292, 0.1, 352) * RY(178), kind="van")
    b.put("Drive", 0, 0, 0, yard_)
    b.put("Playground", 262, 324, 0, lambda m: playground(m, 0, 0))
    b.put("Trash", 207, 321, 90, lambda m: trash_yard(m, 0, 0))
    green(b.g, ((226, 316), (238, 332), (282, 336), (212, 334), (274, 358), (282, 362), (196, 336), (324, 284), (304, 284)), ((196, 296, 311, 338, 22), (264, 290, 342, 366, 8), (194, 300, 270.6, 271.6, 9)))
    heap(b.g, 276, 348, 4, 2, n=7)


def flats_b(root):
    """nine storeys, one section has fallen down; an office house on the corner"""
    b = Block(root, "B2")
    floor(b.g, "B", 2, (128, 126, 120), "Concrete")
    b.put("Nine", 98, 285, 180, lambda m: flats(m, [4, 9, 9], sw=32, d=26, c=(176, 182, 180), accent=(84, 118, 142), balc=(1, 2), yard=-1, open_=(1,), back=False, ruin=0.3, first=1, tank=True))
    b.put("Fallen", 137, 312, 0, lambda m: heap(m, 0, 0, 9, 7, (166, 170, 168), 22))
    b.put("Fallen2", 143, 296, 0, lambda m: heap(m, 0, 0, 4, 3, (166, 170, 168), 9))
    b.put("Tower", 55, 346, 0, lambda m: glass_tower(m, 40, 36, 9, glass=(64, 78, 74), frame=(176, 162, 138), name="ГОРБАНК"))
    b.put("House", 114, 353, 0, lambda m: classic(m, 66, 27, 3, (190, 146, 112), (224, 212, 190), 8, shops=[("КНИГИ", "", (92, 62, 48)), ("КАФЕ «ВСТРЕЧА»", "Cafe", (60, 92, 74)), ("ОБУВЬ", "Wear", (60, 66, 90))]))
    b.put("Parking", 84, 319, 0, lambda m: parking(m, 78, 34, ((9, 1), (-9, -1)), 0.4))
    b.put("Bins", 146, 328, -90, lambda m: (dumpster(m, 0, 0), dumpster(m, 8, 0, 6, (58, 84, 116))))
    green(b.g, ((36, 304), (36, 318), (128, 332), (40, 274)), ((34, 44, 300, 326, 8), (46, 146, 298, 302, 9)))


def park_c(root):
    b = Block(root, "C2")
    b.put("Park", -91, 319, 180, lambda m: park(m, 118, 98))


def shops_d(root):
    b = Block(root, "D2")
    floor(b.g, "D", 2, (128, 126, 120), "Concrete")
    def market(m):
        shop(m, T(0, 0, 21), 86, 42, 17, "СУПЕРМАРКЕТ «ПОЛНАЯ ЧАША»", "Food", (188, 62, 46), WHITE, (196, 188, 170), door=22, rows=4)
        m.box("Canopy", (88, 0.8, 8), (0, 12.6, 25.4), (188, 62, 46), "Metal", solid=False)
        for x in (-42, -21, 0, 14, 30, 42):
            m.box("Post", (0.9, 12.2, 0.9), (x, 6.1, 28.4), STEEL, "Metal")
        for x in (-28, -8, 12, 32):
            soft(m, "box", "Skylight", (9, 1.4, 14), (x, 18, -4), (120, 146, 156), "Glass", t=0.35)
        for x in range(-36, 40, 12):
            soft(m, "box", "Tube", (0.8, 0.3, 7), (x, 16.3, 0), WHITE, SP)
        for k in range(4):
            cart(m, rnd.uniform(-30, 34), rnd.uniform(28, 33))
        for s in (-1, 1):
            ivy(m.model("Ivy", T(s * 43, 0, 4) * RY(90 * s)), 0, 0, 10, 12, 0.1, 5)
        f = m.model("Back", T(0, 0, -21) * RY(180))
        for x in (-24, 0, 24):
            soft(f, "box", "Dock", (10, 9, 0.4), (x, 5.4, 0.2), (112, 118, 120), "CorrodedMetal")
            soft(f, "box", "Step", (11, 1, 3), (x, 0.5, 1.6), CONCRETE, "Concrete")
    b.put("Supermarket", -238, 293, 0, market)
    def lot(m):
        parking(m, 92, 48, ((-10, 1), (14, -1)), 0.42)
        for x in (-30, 0, 30):
            lamp(m, x, 2.4, 0, double=True)
        for k in range(5):
            cart(m, rnd.uniform(-40, 40), rnd.uniform(-20, 20))
        k = m.model("CartRoof", T(-41, 0, 2))
        for s in (-1, 1):
            k.box("Side", (0.2, 3, 10), (s * 2.4, 1.7, 0), STEEL, "DiamondPlate", t=0.3)
        soft(k, "box", "Top", (5.6, 0.3, 10.6), (0, 7, 0), (188, 62, 46), "Metal", shadow=True)
        for s in (-1, 1):
            for q in (-1, 1):
                soft(k, "box", "Post", (0.3, 7, 0.3), (s * 2.4, 3.5, q * 4.8), STEEL, "Metal")
    b.put("Parking", -238, 343, 0, lot)
    def row(m):
        for i, (n, kind, back, c) in enumerate((("МЯСО · РЫБА", "Food", (150, 50, 44), (186, 168, 140)), ("ОХОТНИК", "Ammo", (74, 88, 56), (150, 140, 118)), ("ИНСТРУМЕНТЫ", "Tool", (60, 82, 118), (168, 172, 170)), ("РЕМОНТ ОБУВИ", "Wear", (120, 84, 52), (190, 160, 128)))):
            shop(m, T(-36 + i * 24, 0, 0), 23.6, 22, 11.4 + i % 2 * 1.6, n, kind, back, WHITE, c, awning=(back if i % 2 == 0 else None))
            soft(m, "box", "Chimney", (2, 3, 2), (-42 + i * 24, 14, -16), (140, 86, 68), "Brick", shadow=True)
        for x in (-46, -12, 14, 46):
            tuft(m, x, 2, 1.1)
        bin_(m, -24, 3)
        bench(m.model("Bench", T(0, 0, 4)))
    b.put("Row", -306, 321, 90, row)
    kiosk(b.g, -196, 338, 90, "ШАУРМА", (150, 60, 44))
    kiosk(b.g, -196, 322, 90, "ЦВЕТЫ · ГАЗЕТЫ", (64, 110, 84), "")
    truck(b.g, T(-262, 0.1, 275) * RY(92), (150, 146, 138), "box")
    green(b.g, ((-196, 360), (-287, 364), (-196, 308)), ((-286, -194, 316, 320, 7), (-290, -192, 364, 367, 9)))


def towers(root):
    b = Block(root, "A3")
    floor(b.g, "A", 3, (96, 104, 72), "Grass", "Lawn")
    b.put("TowerA", 212, 449, 180, lambda m: flats(m, [12], sw=36, d=28, c=(188, 170, 144), accent=(136, 74, 58), balc=(0, 3), bback=(1, 2), yard=-1, open_=(0,), first=1, ruin=0.22))
    b.put("TowerB", 270, 503, 0, lambda m: flats(m, [13], sw=36, d=28, c=(170, 180, 186), accent=(70, 104, 132), balc=(0, 3), bback=(1, 2), yard=-1, open_=(), first=1, ruin=0.22))
    b.put("Long", 315, 474, -90, lambda m: flats(m, [9, 6], sw=36, d=26, c=(180, 176, 150), accent=(112, 128, 84), balc=(1, 2), yard=1, open_=(0,), back=False, first=1))
    def yard_(m):
        plates(m, "Road", 236, 298, 434, 446, 0.02, 0.22, (94, 92, 88), "Asphalt", 40, shadow=False)
        plates(m, "Road", 238, 250, 446, 520, 0.02, 0.22, (94, 92, 88), "Asphalt", 40, shadow=False)
        for i in range(5):
            soft(m, "box", "Line", (0.4, 0.05, 9), (254 + i * 9.6, 0.16, 440), PAINT, SP)
        for x in (258.6, 278, 287.4):
            car(m, T(x, 0.1, 440) * RY(rnd.uniform(-5, 5)))
        car(m, T(243, 0.1, 506) * RY(4), kind="van")
    b.put("Drive", 0, 0, 0, yard_)
    b.put("Playground", 272, 466, 90, lambda m: playground(m, 0, 0))
    b.put("Trash", 205, 506, 180, lambda m: trash_yard(m, 0, 0))
    b.put("Booth", 222, 484, 90, lambda m: garage_row(m, 3, (1,)))
    green(b.g, ((196, 474), (200, 488), (234, 476), (254, 480), (296, 452), (296, 512), (232, 516), (292, 484)), ((192, 236, 466, 518, 14), (252, 296, 450, 486, 12)))


def flag(g, x, z, c):
    m = g.model("Flag", T(x, 0, z))
    m.cyl("Pole", 24, 0.4, (0, 12, 0), STEEL)
    for k in range(3):
        soft(m, "box", "Cloth", (2.2, 4 - k * 0.7, 0.1), T(1.2 + k * 2, 21.4 - k * 0.7, 0.2 * (k % 2)) * RY((-1) ** k * 16) * RZ(-9 * k), c, "Fabric")


def centre_b(root):
    b = Block(root, "B3")
    floor(b.g, "B", 3, (140, 136, 128), "Slate")
    b.put("TowerWest", 58, 457, 180, lambda m: glass_tower(m, 46, 40, 15, broken=3, name="БИЗНЕС-ЦЕНТР"))
    b.put("TowerEast", 124, 500, 0, lambda m: glass_tower(m, 42, 32, 10, glass=(70, 92, 88), frame=(206, 200, 184), name="ГОСТРАХ", holes=0.18))
    b.put("Hotel", 117, 446, 180, lambda m: classic(m, 62, 26, 5, (204, 180, 136), (228, 218, 196), 8, shops=[("ГОСТИНИЦА", "", (110, 44, 44)), ("РЕСТОРАН", "Cafe", (52, 60, 52)), ("ПОДАРКИ", "Wear", (120, 66, 92))]))
    b.put("Fallen", 74, 497, 0, lambda m: (heap(m, 0, 0, 8, 5, n=18), [soft(m, "box", "Frame", (0.6, 0.6, 16), T(rnd.uniform(-8, 8), rnd.uniform(1, 4), rnd.uniform(-6, 6)) * RY(rnd.uniform(0, 180)) * RX(rnd.uniform(-24, 24)), (188, 192, 194), "Metal", shadow=True) for _ in range(6)]))
    b.put("Yard", 0, 0, 0, lambda m: (car(m, T(46, 0.1, 500) * RY(12)), car(m, T(56, 0.1, 502) * RY(-6), kind="van"), dumpster(m, 92, 472, 0), dumpster(m, 100, 472, 4), litter(m, 40, 100, 482, 518, 9),
                                         kiosk(m, 42, 514, 90, "ПРЕССА", (62, 84, 118), "")))
    for i, x in enumerate((36, 80)):
        q = b.g.model("Planter", T(x, 0, 434))
        q.box("Edge", (6, 2, 3), (0, 1, 0), (150, 146, 136), "Marble")
        bush(q, 0, 0, 2.6, 2)
    green(b.g, ((36, 488), (96, 484), (100, 514)), ((36, 100, 480, 518, 12),))


def town_hall(g):
    """the house with the clock: stairs, six columns, a tower"""
    w, d, c, trim = 78, 30, (206, 190, 154), (230, 222, 204)
    classic(g, w, d, 2, c, trim, 10, roof=(86, 110, 100))
    p = g.model("Portico", T(0, 0, d / 2))
    for k in range(4):
        p.box("Step", (38 - k * 2, 0.7, 13 - k * 2), (0, 0.35 + k * 0.7, 6.5 - k), vary((160, 156, 146), 0.05), "Marble")
    for i in range(6):
        x = -14 + i * 5.6
        p.cyl("Column", 27, 2.4, (x, 16.3, 8), trim, "Marble")
        soft(p, "box", "Base", (3.2, 1, 3.2), (x, 3.3, 8), trim, "Marble")
        soft(p, "box", "Head", (3.4, 1.2, 3.4), (x, 30, 8), trim, "Marble")
    p.box("Beam", (35, 2.6, 10.6), (0, 32, 5), trim, "Marble", solid=False)
    for s in (-1, 1):
        soft(p, "box", "Pediment", (19.4, 1, 11.4), T(s * 9, 36.6, 5) * RZ(-s * 20), shade(trim, -0.1), "Marble", shadow=True)
        p.wedge("Tympan", (1, 6, 17), T(s * 8.5, 36.2, 9.4) * RY(-90 * s), c, "Concrete", solid=False)
    q = soft(p, "box", "Board", (22, 2, 0.3), (0, 32, 10.4), trim, "Marble")
    q.sign("Back", [label("ГОРОДСКАЯ УПРАВА", 0.02, 0.04, 0.96, 0.92, (96, 78, 50))], glow=0.1)
    p.box("Door", (6, 9, 0.5), (0, 7.4, 0.3), (92, 62, 42), "Wood", solid=False)
    soft(p, "box", "Tape", (9, 0.6, 0.1), T(0, 7, 0.8) * RZ(24), YELLOW, SP)
    soft(p, "box", "Tape", (9, 0.6, 0.1), T(0, 7, 0.86) * RZ(-22), YELLOW, SP)
    t = g.model("ClockTower", T(0, 43, -2))
    t.box("Body", (14, 20, 14), (0, 8, 0), c, "Concrete", solid=False)
    cornice(t, 14, 14, 18, trim, 1)
    for a in (0, 90, 180, 270):
        f = t.model("Face", RY(a) * T(0, 0, 7))
        soft(f, "cyl", "Clock", 0.4, 8.6, (0, 11, 0.2), trim, SP, axis="z")
        soft(f, "cyl", "Clock", 0.3, 7.6, (0, 11, 0.4), (44, 48, 50), SP, axis="z")
        for k in range(12):
            u = math.radians(k * 30)
            soft(f, "box", "Mark", (0.3, 0.9, 0.1), T(math.cos(u) * 3.1, 11 + math.sin(u) * 3.1, 0.6) * RZ(k * 30 - 90), (220, 206, 160), SP)
        soft(f, "box", "Hand", (0.5, 2.4, 0.1), T(-0.6, 11.9, 0.64) * RZ(32), (220, 206, 160), SP)
        soft(f, "box", "Hand", (0.36, 3.4, 0.1), T(1.2, 11.9, 0.7) * RZ(-55), (220, 206, 160), SP)
        soft(f, "box", "Slot", (3, 4, 0.1), (0, 3, 0.05), HOLE, SP)
    for k in range(4):
        soft(t, "box", "Spire", (11 - k * 3, 3.4, 11 - k * 3), (0, 21 + k * 3.4, 0), (86, 110, 100), "Metal", shadow=True)
    soft(t, "rod", "Needle", (0, 34, 0), (0, 44, 0), 0.5, YELLOW)


def cinema(g):
    w, d, c = 40, 26, (120, 60, 56)
    g.box("Body", (w, 11, d), (0, 18.5, 0), c, "Concrete")
    shop(g, T(0, 0, d / 2), w, d, 13, "КИНОТЕАТР «РАССВЕТ»", "Cafe", (40, 32, 44), (246, 204, 92), (176, 162, 140), roof=False)
    for i in range(7):
        soft(g, "box", "Fin", (0.9, 14, 2), (-w / 2 + 3 + i * 5.7, 20, d / 2 + 0.8), (214, 200, 170), "Concrete", shadow=True)
    g.box("Canopy", (30, 1.6, 8), (0, 14.4, d / 2 + 4), (214, 200, 170), "Metal", solid=False)
    p = soft(g, "box", "Film", (28, 1.4, 0.2), (0, 14.4, d / 2 + 8.1), WHITE, SP)
    p.sign("Back", [label("СЕГОДНЯ: ПОСЛЕДНИЙ ЧЕЛОВЕК · 19:00", 0.02, 0.06, 0.96, 0.88, (150, 40, 36))], glow=0.3)
    for s in (-1, 1):
        g.box("Post", (0.7, 13.6, 0.7), (s * 14, 6.8, d / 2 + 7.4), STEEL, "Metal")
    for i in range(3):
        soft(g, "ball", "Bulb", 0.6, (-12 + i * 12, 13.4, d / 2 + 6), (240, 220, 160), SP)
    v = soft(g, "box", "Neon_", (3, 20, 4), (w / 2 - 1, 24, d / 2 + 2), (40, 32, 44), "Metal", shadow=True)
    v.sign("Right", [label(t, 0.1, i / 4, 0.8, 0.25, (246, 204, 92)) for i, t in enumerate("КИНО")], glow=0.4)
    v.sign("Left", [label(t, 0.1, i / 4, 0.8, 0.25, (246, 204, 92)) for i, t in enumerate("КИНО")], glow=0.4)
    flat_roof(g, w, d, 24, c, 3)


def centre_c(root):
    b = Block(root, "C3")
    floor(b.g, "C", 3, (150, 142, 130), "Cobblestone")
    b.put("TownHall", -91, 503, 180, town_hall)
    b.put("Cinema", -136, 456, 90, cinema)
    b.put("Corner", -45.6, 458, -90, lambda m: classic(m, 44, 24, 4, (176, 122, 104), (222, 210, 190), 6, shops=[("ПОЧТА", "", (54, 76, 120)), ("АПТЕКА №1", "Med", (48, 116, 78))]))
    for x in (-116, -66):
        flag(b.g, x, 478, (150, 48, 44) if x < -100 else (60, 92, 134))
    for i, (x, z) in enumerate(((-110, 435), (-72, 435), (-110, 474), (-72, 474))):
        bench(b.g.model("Bench", T(x, 0, z) * RY(180 if z > 450 else 0)))
        park_lamp(b.g, x + 6, z)
        q = b.g.model("Planter", T(x - 6.4, 0, z))
        q.box("Edge", (4, 1.8, 4), (0, 0.9, 0), (150, 146, 136), "Marble")
        tree(q, x - 6.4, z, 13, pick(("lime", "birch")), 1.6) if False else bush(q, 0, 0, 2.8, 2)
    green(b.g, (), ((-114, -62, 434, 476, 16),))
    litter(b.g, -114, -62, 434, 476, 10)
    spot(b.g, -118, 0.2, 480, "Food")
    spot(b.g, -64, 0.2, 480, "Med")


def mall_d(root):
    b = Block(root, "D3")
    floor(b.g, "D", 3, (128, 126, 120), "Concrete")
    b.put("Mall", -258, 492, 180, lambda m: mall(m, 112, 54))
    b.put("Parking", -258, 445, 0, lambda m: (parking(m, 138, 25, ((-4, 1),), 0.55), [cart(m, rnd.uniform(-50, 50), rnd.uniform(4, 11)) for _ in range(4)], [lamp(m, x, 11, 180) for x in (-52, 40)]))
    kiosk(b.g, -195, 470, 90, "МОРОЖЕНОЕ", (90, 140, 160), "Drink")
    dumpster(b.g, -322, 476, 90)
    dumpster(b.g, -322, 486, 86, (58, 84, 116))
    truck(b.g, T(-196, 0.1, 500) * RY(4), (188, 62, 46), "box")
    green(b.g, ((-324, 512), (-324, 462)), ((-328, -316, 460, 518, 8), (-200, -192, 480, 518, 6)))


def works(root):
    b = Block(root, "A4")
    floor(b.g, "A", 4, (118, 112, 100), "Ground")
    def factory(m):
        workshop(m, 80, 48, 22, name="ЗАВОД «ПРОГРЕСС»", gates=(-20, 16))
        for x, z, t in ((-26, -8, 0), (-10, -8, 0), (6, -8, 0), (22, -8, 0), (-4, 10, 180), (30, 8, 90)):
            machine(m, x, z, t, pick(((74, 108, 96), (92, 100, 116), (120, 110, 70))))
        for x in (-13, 13):
            for z in (-12, 12):
                m.box("Column", (1.4, 22, 1.4), (x, 11, z), IRON, "Metal")
        m.box("Crane", (76, 1.6, 2), (0, 18, 2), YELLOW, "Metal", solid=False)
        soft(m, "rod", "Rope", (10, 17, 2), (10, 9, 2), 0.2, DARK)
        soft(m, "box", "Hook", (2, 1.4, 1), (10, 8.6, 2), RED, "Metal")
    b.put("Factory", 238, 600, 180, factory)
    b.put("StackA", 206, 644, 0, lambda m: smokestack(m, 0, 0, 104, 11))
    b.put("StackB", 230, 648, 0, lambda m: smokestack(m, 0, 0, 82, 10))
    b.put("Silos", 256, 640, 0, lambda m: (silo(m, 0, 0, 32, 13), silo(m, 15, 0, 32, 13), silo(m, 30, 0, 26, 13), [soft(m, "rod", "Pipe", (k * 15, 33, 0), (-18, 24, -14), 1.2, RUST, "CorrodedMetal", shadow=True) for k in range(2)]))
    b.put("WaterTower", 310, 586, 0, lambda m: water_tower(m, 0, 0, 50))
    b.put("Office", 312, 636, -90, lambda m: flats(m, [3], sw=36, d=24, kind="brick", c=(150, 104, 84), trim=(204, 196, 178), balc=(), yard=1, open_=(0,), back=False, first=1))
    b.put("Yard", 0, 0, 0, lambda m: (truck(m, T(278, 0.1, 574) * RY(80), (150, 120, 60), "dump"), [street.barrel(m, 290 + k % 3 * 2.4, 606 + k // 3 * 2.4) for k in range(6)], street.crate(m, 288, 620, 4, 14), street.crate(m, 293, 622, 3.4, 40),
                                         spot(m, 288, 4.1, 620, "Tool"), litter(m, 192, 328, 564, 574, 9)))
    fence(b.g, (190, 561), (214, 561), "concrete", 8, 0)
    fence(b.g, (232, 561), (250, 561), "concrete", 8, 0)
    fence(b.g, (268, 561), (329, 561), "concrete", 8, 0.1)
    green(b.g, ((196, 618), (300, 566)), ((192, 328, 564, 572, 12), (284, 300, 590, 656, 10)), kinds=("dead", "birch"))


def stores(root):
    b = Block(root, "B4")
    floor(b.g, "B", 4, (128, 124, 116), "Concrete")
    def store(m, name, c):
        workshop(m, 48, 60, 20, c, name, "flat", (-11, 11))
        for z in (-19, -8, 3, 14):
            racks(m, -9 if z in (-19, 3) else 9, z, 0, 18)
        street.crate(m, 18, 22, 4, 10)
        spot(m, 18, 4.1, 22, "Tool")
    b.put("StoreA", 61, 616, 180, lambda m: store(m, "СКЛАД №1", (112, 132, 146)))
    b.put("StoreB", 119, 616, 180, lambda m: store(m, "СКЛАД №2", (158, 132, 92)))
    b.put("Yard", 0, 0, 0, lambda m: (truck(m, T(72, 0.1, 570) * RY(184), body="box"), truck(m, T(112, 0.1, 573) * RY(172), (150, 60, 50), "box"), street.crate(m, 90, 580, 4, 12), street.crate(m, 91, 586, 3.4, 50), litter(m, 40, 146, 562, 584, 8),
                                         dumpster(m, 90, 598, 90), dumpster(m, 90, 606, 86)))
    green(b.g, ((90, 640),), ((86, 94, 590, 658, 7), (34, 148, 561, 566, 8)), kinds=("dead", "birch"))


def yard_c(root):
    b = Block(root, "C4")
    floor(b.g, "C", 4, (122, 118, 110), "Concrete")
    b.put("Gantry", -84, 612, 0, lambda m: gantry(m, 0, 0, 58, 38))
    def boxes(m):
        n = 0
        for x, z, t, h in ((-106, 588, 0, 2), (-96, 588, 0, 1), (-86, 588, 1, 3), (-64, 590, 0, 2), (-106, 612, 0, 1), (-94, 634, 90, 2), (-66, 634, 90, 2), (-64, 612, 0, 1), (-54, 612, 2, 1), (-40, 590, 0, 2), (-40, 640, 0, 1)):
            for k in range(h):
                container(m, x, z, t + rnd.uniform(-2, 2) if k else t, None, k * 8.46, open_=(k == 0 and n % 3 == 1))
            n += 1
        truck(m, T(-120, 0.1, 580) * RY(170), (64, 96, 130), "box")
    b.put("Containers", 0, 0, 0, boxes)
    fence(b.g, (-150, 561), (-112, 561), "mesh", 8)
    fence(b.g, (-94, 561), (-33, 561), "mesh", 8, 0.12)
    fence(b.g, (-149, 561), (-149, 616), "mesh", 8, 0.1)
    green(b.g, (), ((-148, -34, 563, 574, 14), (-60, -34, 600, 656, 8)))


def hangars(root):
    b = Block(root, "D4")
    floor(b.g, "D", 4, (118, 112, 100), "Ground")
    def one(m, name, c):
        hangar(m, 44, 58, c, name)
        racks(m, -12, -14, 90, 18)
        racks(m, 12, -10, 90, 18)
        street.crate(m, 0, -22, 4.4, 8)
        spot(m, 0, 4.5, -22, "Ammo")
        truck(m, T(2, 0.3, 6) * RY(174), (92, 104, 70), "tent")
    b.put("HangarA", -218, 612, 180, lambda m: one(m, "АНГАР 1", (126, 136, 134)))
    b.put("HangarB", -268, 612, 180, lambda m: one(m, "АНГАР 2", (150, 128, 96)))
    b.put("Tanks", -316, 584, 90, lambda m: tank_farm(m, -10, 0))
    b.put("Power", -311, 636, 0, street.LOTS["power"])
    fence(b.g, (-191, 561), (-204, 561), "concrete", 8, 0)
    fence(b.g, (-234, 561), (-252, 561), "concrete", 8, 0)
    fence(b.g, (-284, 561), (-329, 561), "concrete", 8, 0.1)
    green(b.g, ((-243, 648), (-194, 652)), ((-328, -192, 563, 578, 14), (-246, -240, 590, 650, 6)), kinds=("dead", "birch"))


def station(root):
    b = Block(root, "Station")
    plates(b.g, "Yard", -32, 32, 612, 660, -0.02, 0.24, (146, 140, 128), "Cobblestone", 40, shadow=False)
    def house_(m):
        classic(m, 54, 22, 1, (202, 172, 120), (228, 218, 198), 8, shops=[("КАССЫ", "", (60, 76, 100)), ("БУФЕТ", "Food", (140, 60, 46)), ("БАГАЖ", "Tool", (86, 74, 60))], roof=(120, 66, 54))
        p = soft(m, "box", "Board", (30, 3.4, 0.6), (0, 27.6, 12.6), (44, 60, 88), "Metal", shadow=True)
        p.sign("Back", [label("ВОКЗАЛ ЗАРЕЧНЫЙ", 0.03, 0.08, 0.94, 0.84, WHITE)], glow=0.3)
        soft(m, "cyl", "Clock", 0.6, 5.4, (0, 33, 11.4), WHITE, SP, axis="z", shadow=True)
        soft(m, "box", "Hand", (0.3, 1.8, 0.1), (0, 33.8, 11.76), DARK, SP)
        soft(m, "box", "Hand", (1.4, 0.3, 0.1), (0.6, 33, 11.76), DARK, SP)
    b.put("House", 0, 640, 180, house_)
    m = b.g.folder("Railway")
    seed("rail")
    plates(m, "Gravel", -EDGE - 14, EDGE + 14, 661, 692, 0.0, 0.3, (116, 108, 98), "Pebble", 60, shadow=False)
    m.box("Platform", (150, 2.2, 8), (0, 1.1, 660), (150, 146, 136), "Concrete")
    soft(m, "box", "Edge", (150, 0.1, 0.8), (0, 2.24, 663.4), YELLOW, SP)
    for x in range(-60, 61, 30):
        soft(m, "box", "Post", (0.8, 11, 0.8), (x, 7, 659), (70, 92, 86), "Metal", shadow=True)
    for x in (-45, -15, 15, 45):
        soft(m, "box", "Roof", (29.6, 0.4, 9), T(x, 12.6, 660) * RX(-6 if x < 40 else 24), (104, 116, 110), "CorrodedMetal", shadow=True)
    for z in (670, 684):
        for s in (-2.4, 2.4):
            plates(m, "Rail", -EDGE - 14, EDGE + 14, z + s - 0.2, z + s + 0.2, 0.55, 0.5, (128, 96, 76), "CorrodedMetal", 90, 0.08, solid=False)
        for i in range(98):
            soft(m, "box", "Sleeper", (1.4, 0.3, 8), (-EDGE - 8 + i * 6.9, 0.22, z), vary((84, 68, 54), 0.14), "Wood")
    for x, z, c, kind in ((-22, 670, (110, 66, 52), "box"), (20, 670, (84, 98, 84), "box"), (62, 670, (166, 160, 146), "tank"), (-150, 684, (166, 160, 146), "tank"), (-192, 684, (112, 74, 56), "box"), (150, 684, (92, 104, 116), "box"), (250, 670, (112, 74, 56), "box")):
        wagon(m, T(x, 0.5, z) * RY(90), c, kind)
    wagon(m, T(196, 2.4, 681) * RY(74) * RZ(24), (84, 98, 84), "box")
    for x in range(-300, 301, 100):
        soft(m, "box", "Mast", (0.7, 26, 0.7), (x, 13, 677), IRON, "Metal", shadow=True)
        soft(m, "box", "Mast", (0.4, 0.4, 16), (x, 24, 677), IRON, "Metal")
        if x < 300:
            for z in (670, 684):
                wire(m, (x, 23.6, z), (x + 100, 23.6, z), 2, 0.14)


def flyover(root):
    """the bridge over Zavodskaya street: it broke in the middle"""
    b = Block(root, "Flyover")
    g, y, z0 = b.g, 31, 540
    seed("flyover")
    def deck(x, w, at=None, cars=0):
        m = g.model("Deck", at or T(x, y, z0))
        m.box("Road", (w - 0.3, 1.6, 27), (0, 0, 0), vary((92, 92, 94)), "Asphalt", solid=False)
        for s in (-1, 1):
            m.box("Beam", (w - 0.3, 3.6, 2.2), (0, -2.5, s * 9), vary(CONCRETE), "Concrete", solid=False)
            m.box("Side", (w - 0.3, 3.4, 0.8), (0, 1.4, s * 13.4), vary((158, 156, 148), 0.08), "Concrete", solid=False)
            soft(m, "box", "Rail", (w, 0.3, 0.3), (0, 4.2, s * 13.4), IRON, "Metal")
        for k in range(int(w // 14)):
            soft(m, "box", "Line", (6, 0.06, 0.5), (-w / 2 + 7 + k * 14, 0.84, 0), PAINT, SP)
        for k in range(2):
            if rnd.random() < 0.7:
                ivy(m.model("Ivy", T(rnd.uniform(-0.4, 0.4) * w, -9, pick((-13.8, 13.8)))), 0, 0, 7, 11, 0, 5)
        for _ in range(cars):
            car(m, T(rnd.uniform(-0.3, 0.3) * w, 0.85, pick((-6, 6))) * RY(90 + rnd.uniform(-10, 10)), spots=0)
    def pier(x, h=y - 4.4):
        m = g.model("Pier", T(x, 0, z0))
        for s in (-1, 1):
            m.box("Column", (4, h, 4), (0, h / 2, s * 16.6), vary(CONCRETE, 0.06), "Concrete")
            soft(m, "box", "Foot", (6, 1.6, 6), (0, 0.8, s * 16.6), shade(CONCRETE, -0.12), "Concrete")
            for k in range(3):
                soft(m, "box", "Stripe", (4.1, 1, 4.1), (0, 2.4 + k * 2, s * 16.6), YELLOW if k % 2 == 0 else DARK, SP)
        m.box("Beam", (5, 3.4, 40), (0, h + 1.2, 0), vary(CONCRETE, 0.06), "Concrete", solid=False)
    for i in range(7):
        x = -322 + i * 42
        deck(x, 42, cars=i % 2)
        pier(x + 21)
    pier(-342)
    deck(0, 40, T(-32, 17.4, z0) * RZ(-36))                                 # the broken piece leans on the last pier
    heap(g, -12, z0 + 4, 8, 4.6, n=14)
    heap(g, -8, z0 - 14, 4, 2.4, n=8)
    pier(62)
    deck(62, 30)
    for s in (-1, 1):                                                       # torn edges
        for k in range(7):
            z = z0 - 11 + k * 3.7
            x = 62 + s * 15
            soft(g, "rod", "Rebar", (x - s, y, z), (x + s * rnd.uniform(2, 5), y - rnd.uniform(-1, 3), z + rnd.uniform(-1, 1)), 0.24, RUST, "CorrodedMetal")
    heap(g, 84, z0 + 15, 4, 2.6, n=9, solid=False)


# ================================================================ outside of the blocks
def petrol(g):
    """a big petrol station: 80 x 60, the front looks along +Z"""
    red = (186, 60, 46)
    g.box("Yard", (84, 0.2, 60), (0, 0.02, 0), (112, 112, 112), "Concrete", solid=False, shadow=False)
    m = g.model("Roof", T(-6, 0, 8))
    m.box("Slab", (46, 2.2, 26), (0, 17, 0), WHITE, "Metal", solid=False)
    for s in (-1, 1):
        soft(m, "box", "Band", (46.4, 1.2, 0.3), (0, 17, s * 13.1), red, "Metal")
        soft(m, "box", "Band", (0.3, 1.2, 26.4), (s * 23.1, 17, 0), red, "Metal")
    p = soft(m, "box", "Name", (18, 2, 0.3), (0, 17, 13.4), red, "Metal")
    p.sign("Back", [label("ТОПЛИВО 24", 0.03, 0.05, 0.94, 0.9, WHITE)], glow=0.4)
    for x in (-12, 12):
        m.box("Column", (2, 16, 2), (x, 8, 0), WHITE, "Metal")
        m.box("Island", (12, 0.8, 4), (x, 0.4, 0), KERB, "Concrete")
        for q in (-3.6, 3.6):
            u = m.model("Pump", T(x + q, 0.8, 0) * RZ(rnd.choice((0, 0, 7))))
            u.box("Body", (2.2, 6, 1.7), (0, 3, 0), red, "Metal")
            soft(u, "box", "Screen", (1.7, 1.7, 0.1), (0, 4.4, 0.9), DARK, "Glass")
            soft(u, "box", "Screen", (1.7, 1.7, 0.1), (0, 4.4, -0.9), DARK, "Glass")
            soft(u, "rod", "Hose", (1.2, 4, 0), (1.8, 0.6, 0.6), 0.24, DARK, SP)
        for s in (-1, 1):
            soft(m, "box", "Tube", (0.8, 0.2, 7), (x + s * 5, 15.8, 0), (230, 228, 214), SP)
    car(g, T(6, 0.1, 15) * RY(88), kind="pickup")
    car(g, T(-20, 0.1, 1) * RY(92), state="burnt")
    shop(g, T(2, 0, -12), 36, 18, 11.6, "МАГАЗИН · КОФЕ", "Drink", red, WHITE, (196, 190, 176), rows=2)
    s = g.model("Price", T(36, 0, 24))
    for q in (-1, 1):
        s.box("Post", (0.7, 18, 0.7), (q * 3, 9, 0), STEEL, "Metal")
    p = s.box("Board", (8.4, 13, 0.7), (0, 14, 0), red, "Metal", solid=False)
    lines = [label("ТОПЛИВО", 0.05, 0.03, 0.9, 0.16, WHITE)] + [label(t, 0.08, 0.24 + i * 0.18, 0.84, 0.15, (246, 214, 90)) for i, t in enumerate(("АИ-92  999", "АИ-95  НЕТ", "ДТ     НЕТ", "ГАЗ    ---"))]
    p.sign("Back", lines, glow=0.3)
    p.sign("Front", lines, glow=0.3)
    for k in range(3):
        soft(g, "cyl", "Tank", 7, 2, (27 + k * 2.4, 3.5, -18), (196, 196, 188), "Metal")
    dumpster(g, -24, -16, 10)
    for x, z in ((-38, 26), (-38, -22), (38, -10)):
        for _ in range(3):
            tuft(g, x + rnd.uniform(-3, 3), z + rnd.uniform(-3, 3), 1.3)
    spot(g, -16, 0.2, -12, "Tool")


def motel(g):
    """two storeys of rooms with a gallery"""
    w, d, c = 74, 20, (188, 152, 116)
    for j in range(2):
        g.box("Core", (w, 10, d), (0, 5 + j * 10.4, -2), vary(c, 0.04), "Concrete")
        g.box("Slab", (w + 1, 0.5, 6), (0, 10.4 + j * 10.4, 10.6), CONCRETE, "Concrete", solid=False)
        for i in range(6):
            x = -w / 2 + 6 + i * 12.4
            soft(g, "box", "Door", (3.6, 7.4, 0.2), (x - 2.6, 3.9 + j * 10.6, 8.1), vary((112, 60, 48), 0.12), "Wood")
            window(g.model("Face", T(x + 2.8, 0, 8)), 0, 5 + j * 10.6, 5, 4.4, 0, WHITE, 0.4)
            soft(g, "box", "Number", (1, 0.7, 0.1), (x - 2.6, 8.3 + j * 10.6, 8.1), YELLOW, SP)
        if j:
            for y in (11.8, 13.4):
                soft(g, "box", "Rail", (w + 1, 0.2, 0.2), (0, y, 13.4), IRON, "Metal")
            for i in range(20):
                soft(g, "box", "Bar", (0.16, 3, 0.16), (-w / 2 + 2 + i * 3.7, 12, 13.4), IRON, "Metal")
    for i in range(7):
        g.box("Post", (0.7, 21, 0.7), (-w / 2 + i * w / 6, 10.5, 13.2), WHITE, "Metal")
    g.box("Roof", (w + 3, 0.7, d + 9), T(0, 21.4, 2) * RX(2), (112, 70, 58), "CorrodedMetal")
    s = g.model("Sign", T(w / 2 + 6, 0, 16))
    s.box("Post", (1.2, 26, 1.2), (0, 13, 0), IRON, "Metal")
    p = s.box("Board", (13, 6, 0.8), T(0, 23, 0.8) * RZ(-7), (150, 52, 60), "Metal", solid=False)
    p.sign("Back", [label("МОТЕЛЬ", 0.05, 0.06, 0.9, 0.56, (250, 214, 120)), label("ЕСТЬ МЕСТА", 0.1, 0.64, 0.8, 0.28, WHITE)], glow=0.5)
    p.sign("Front", [label("МОТЕЛЬ", 0.05, 0.2, 0.9, 0.56, (250, 214, 120))], glow=0.5)
    parking(g.model("Parking", T(0, 0, 24)), 78, 18, ((0, 1),), 0.4)
    dumpster(g, -w / 2 - 6, 4, 90)
    for x in (-20, 12, 28):
        spot(g, x, 0.4, 11, pick(("Food", "Drink", "Med", "")))


def outside(root):
    """on both sides of the ground of the bunker"""
    w = Block(root, "Wood")
    plates(w.g, "Lawn", 82, EDGE + 14, 2, 97, -0.03, 0.2, (90, 100, 66), "Grass", 300, 0, shadow=False)
    w.put("Chapel", 208, 48, 0, street.LOTS["chapel"])
    seed("wood")
    taken = [(x, z, 24) for x, z, *_ in SLOTS] + [(208, 48, 22)]
    n = 0
    while n < 46:
        x, z = rnd.uniform(86, EDGE + 4), rnd.uniform(8, 92)
        if all(abs(x - a) > r or abs(z - b) > r for a, b, r in taken) and not (abs(x - 208) < 6 and z > 60):
            tree(w.g, x, z, rnd.uniform(24, 38), pick(("pine", "pine", "pine", "birch", "dead")))
            taken.append((x, z, 5))
            n += 1
    for _ in range(26):
        tuft(w.g, rnd.uniform(84, EDGE), rnd.uniform(8, 95), rnd.uniform(1.2, 2))
    for x, z in ((150, 80), (170, 20), (250, 76), (255, 20)):
        street.rock(w.g, x, z, rnd.uniform(4, 7))
    b = Block(root, "Entry")
    plates(b.g, "Lawn", -EDGE - 14, -82, 2, 97, -0.03, 0.2, (90, 100, 66), "Grass", 300, 0, shadow=False)
    b.put("Petrol", -128, 56, 0, petrol)
    b.put("Motel", -222, 50, 0, motel)
    def stele(m):
        m.box("Base", (18, 1.4, 6), (0, 0.7, 0), (150, 146, 136), "Marble")
        for i in range(3):
            m.box("Slab", (2.6, 20 - i * 4, 3), (-6 + i * 3, 11 - i * 2, 0), ((186, 60, 46), WHITE, (62, 96, 140))[i], "Concrete")
        p = m.box("Name", (22, 4.4, 1), (6, 5.4, 1.2), WHITE, "Concrete", solid=False)
        p.sign("Back", [label("ЗАРЕЧНЫЙ", 0.04, 0.08, 0.92, 0.84, (52, 84, 128))], glow=0.2)
        soft(m, "box", "Scrawl", (12, 1.5, 0.1), T(8, 2.4, 1.8) * RZ(4), (150, 146, 136), "Marble").sign("Back", [label("НЕ ВХОДИ · ОНИ СЛЫШАТ", 0.02, 0.02, 0.96, 0.96, RED)], glow=0.1)
    b.put("Stele", -292, 86, 0, stele)
    seed("entry")
    for x, z in ((-90, 90), (-176, 84), (-176, 20), (-262, 84), (-320, 78), (-316, 20), (-262, 14), (-90, 18), (-326, 50), (-172, 52), (-266, 50)):
        tree(b.g, x, z, rnd.uniform(18, 30), pick(("lime", "birch", "pine", "dead")))
    for _ in range(24):
        tuft(b.g, rnd.uniform(-EDGE, -84), rnd.uniform(8, 94), rnd.uniform(1, 1.7))
    billboard(b.g, -262, 91, 0, "ТОПЛИВО ЧЕРЕЗ 100 М", "ПОСЛЕДНЯЯ ЗАПРАВКА", (186, 60, 46))
    c = Block(root, "Compound")
    c.put("Ground365", 0, 0, 0, compound)


def far(root):
    """hills with a forest, a mountain over the bunker, a dead skyline: nobody can go there"""
    g = root.add(Node("Folder", "Far"))
    seed("far")
    def hill(x, z, w, h, d, turn, c=(88, 98, 66), mat="Grass", name="Lawn"):
        for s in (0, 180):
            g.wedge(name, (w, h, d), T(x, h / 2 - 1, z) * RY(turn + s) * T(0, 0, d / 2 - 0.1) * RY(180), c if name == "Lawn" else vary(c), mat, solid=False)
    for i in range(9):                                                       # both sides
        z = 20 + i * 82
        for s in (-1, 1):
            hill(s * (416 + rnd.uniform(0, 20)), z, 96, rnd.uniform(26, 58), 58, 90)
            for k in range(3):
                tree(g, s * rnd.uniform(352, 372), z + rnd.uniform(-38, 38), rnd.uniform(26, 40), pick(("pine", "pine", "dead")))
            for k in range(2):
                tree(g, s * rnd.uniform(380, 400), z + rnd.uniform(-38, 38), rnd.uniform(28, 42), "pine", rnd.uniform(8, 16))
    for i in range(12):                                                      # rocks beside the gate wall
        for s in (-1, 1):
            x = s * (152 + i * 19)
            h = rnd.uniform(30, 64)
            g.box("Rock", (30, h, 26), T(x, h / 2 - 5, -14 - rnd.uniform(0, 8)) * RY(rnd.uniform(-30, 30)) * RZ(rnd.uniform(-10, 10)), vary((112, 106, 96), 0.09), "Rock")
            if i % 2:
                tree(g, x, -30, rnd.uniform(24, 34), "pine", h * 0.6)
    for i in range(15):                                                      # the skyline behind the railway
        x = -400 + i * 57 + rnd.uniform(-8, 8)
        z = rnd.uniform(740, 800)
        w, h = rnd.uniform(30, 46), rnd.uniform(60, 170)
        c = vary((118, 120, 122), 0.12)
        m = g.model("Tower", T(x, 0, z))
        soft(m, "box", "Block", (w, h, 26), (0, h / 2, 0), c, "Concrete")
        soft(m, "box", "Block", (w * 0.5, h * 0.22, 18), T(-w * 0.2, h * 1.08, 0) * RZ(rnd.uniform(-7, 7)), shade(c, -0.08), "Concrete")
        y = 10
        while y < h - 6:
            soft(m, "box", "Windows", (w * 0.86, 3.4, 0.4), (0, y, -13.1), (56, 64, 72), SP)
            y += 9.4
    hill(0, 735, 900, 22, 34, 0)
    for i in range(22):
        tree(g, -390 + i * 37 + rnd.uniform(-9, 9), rnd.uniform(702, 716), rnd.uniform(18, 32), pick(("pine", "dead", "lime")))


def ground():
    g = Node("Folder", "Ground")
    g.box("Ground", (1000, 4, 851.5), (0, -2.1, 424.25), (96, 104, 72), "Grass")
    for s in (-1, 1):                                               # behind the hill only at the sides: the bunker lies there
        g.box("Ground", (360, 4, 48.5), (s * 320, -2.1, -25.75), (96, 104, 72), "Grass")
    w = g.folder("Walls")
    x, z = EDGE + 12, Z_END
    for size, at in (((2, 120, z + 20), (-x, 60, z / 2)), ((2, 120, z + 20), (x, 60, z / 2)), ((2 * x + 4, 120, 2), (0, 60, z))):
        w.box("Wall", size, at, (0, 0, 0), SP, t=1)
    return g


BUILD = (suburb, garages, flats_a, flats_b, park_c, shops_d, towers, centre_b, centre_c, mall_d, works, stores, yard_c, hangars, station, flyover, outside, far)


def pavements(root):
    for col in "ABCD":
        for row in ROWS:
            seed("pave%s%d" % (col, row))
            g = [c for c in root.children if c.name == col + str(row)][0]
            pavement(g, col, row)


def small(p):
    """parts that nobody misses from far away"""
    s = sorted(p["size"])
    return not p["solid"] and s[1] < 1.3 and s[2] < 7 or not p["solid"] and s[2] < 2.6


def sort(root):
    """every building becomes Main and Detail: the client takes the details of far buildings away"""
    out = Node("Folder", "City")
    for b in root.children:
        chunks = {}
        for n, _, _ in walk(b):
            if n.cls not in PARTS:
                continue
            p = n.props
            cell = (int(p["cf"].p[0] // 60), int(p["cf"].p[2] // 60)) if b.name != "Far" else "far"
            chunks.setdefault(cell, []).append(n)
        d = out.add(Node("Folder", b.name))
        for cell, parts in sorted(chunks.items(), key=str):
            c = d.add(Node("Folder", "C%s_%s" % cell if cell != "far" else "Far"))
            detail = c.add(Node("Folder", "Detail"))
            for n in parts:
                (detail if cell != "far" and small(n.props) and not n.name.startswith("Spot") else c).add(n)
    return out


FLAT = ("Road", "Pavement", "Kerb", "Lawn", "Yard", "Gravel", "Rail", "Way")
_done = []


def _file():
    """the city takes some seconds: it is kept until a tool changes"""
    here = os.path.dirname(os.path.abspath(__file__))
    h = hashlib.sha1()
    for n in ("arch", "props", "places", "city", "street", "scene", "flicker"):
        with open(os.path.join(here, n + ".py"), "rb") as f:
            h.update(f.read())
    return os.path.join(here, "__pycache__", "city.%s.pickle" % h.hexdigest()[:12])


def _load():
    try:
        with open(_file(), "rb") as f:
            done, houses = pickle.load(f)
        HOUSES[:] = houses
        return done
    except (OSError, EOFError, pickle.UnpicklingError):
        return []


def _save(done):
    folder = os.path.dirname(_file())
    os.makedirs(folder, exist_ok=True)
    for n in os.listdir(folder):
        if n.startswith("city.") and n.endswith(".pickle"):
            os.remove(os.path.join(folder, n))
    with open(_file() + ".new", "wb") as f:
        pickle.dump((done, HOUSES), f)
    os.replace(_file() + ".new", _file())


def build(raw=False):
    """the ground and the city (parts in chunks of 60 studs)"""
    if not _done:
        _done.extend(_load())
    if not _done:
        root = Node("Folder", "City")
        for f in BUILD:
            seed(f.__name__)
            f(root)
        pavements(root)
        s = Block(root, "Streets")
        for f in (roads, furniture, traffic):
            seed(f.__name__)
            f(s.g)
        for b in root.children:
            left = flicker.fix([n for n, _, _ in walk(b) if n.cls in PARTS])
            if left:
                print("city: %s still has %d flickering faces" % (b.name, left))
        flicker.fix([n for n, _, _ in walk(root) if n.cls in PARTS and n.name in FLAT])      # the borders of the blocks
        _done.extend((ground(), root, sort(root)))
        _save(_done)
    return (_done[0], _done[1]) if raw else (_done[0], _done[2])


if __name__ == "__main__":
    import sys
    g, root = build(True)
    total = 0
    for b in root.children:
        parts = [n for n, _, _ in walk(b) if n.cls in PARTS]
        total += len(parts)
        print("%-10s %5d parts %4d places  details %d" % (b.name, len(parts), sum(n.name.startswith("Spot") for n in parts), sum(small(n.props) for n in parts)))
    print("all", total, "solid", sum(n.props.get("solid", False) for n, _, _ in walk(root)), "shadow", sum(bool(n.props.get("shadow")) for n, _, _ in walk(root)))
