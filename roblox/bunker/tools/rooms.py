"""What stands in every room of the bunker from the beginning. Coordinates are those of tools/plan.py (the floor is y = 0)."""
import math

import city
import furnish as f
from furnish import *
from lobby import army_box, barrel, crate, digits, hazard, radiation, sandbags
from plan import *
from scene import CF, Node, RX, RY, RZ, T, label

rnd = f.rnd


class Inside:
    """the folders of a room: things, light, details (far away they are hidden: game/Detail.lua) and what the scripts need always"""

    def __init__(self, room, folder):
        self.r = room
        g = folder.folder("Интерьер")
        self.always = folder.folder("Игровое") if room.id in ("hall", "storage") else None
        self.things, self.light, self.small = g.folder("Мебель"), g.folder("Свет"), g.folder("Детали")

    def put(self, name, at, fn, *a, **k):
        m = self.things.model(name, at)
        fn(m, *a, **k)
        return m

    def wall(self, name, side, u, depth, fn, *a, **k):
        return self.put(name, self.r.side(side, u, depth), fn, *a, **k)

    def hang(self, name, side, u, fn, *a, **k):
        m = self.small.model(name, self.r.side(side, u, 0))
        fn(m, *a, **k)
        return m

    def alarm(self, side, u, y=9.4, power=0.9, reach=22):
        f.alarm(self.light, self.r.side(side, u, 0, y), power, reach)


def use(g, name, x, y, z):
    g.box("Use_" + name, (1, 1, 1), (x, y, z), (0, 0, 0), SP, t=1, solid=False, shadow=False)


def big_number(o, side, u, y=8.6, s=3.4):
    """the number of the room, painted on the wall"""
    b = soft(o.small, "box", "Номер_на_стене", (s * 1.5, s, 0.05), o.r.side(side, u, 0, y), tuple(v * 0.97 for v in o.r.wall), "Concrete")
    b.sign("Back", [label("%02d" % o.r.no, 0, 0, 1, 1, tuple(v * 0.45 for v in o.r.paint))], glow=0)


def arrow(o, at, rows, w=11, h=None, back=(22, 40, 58), chain=1.6):
    """a hanging pointer that can be read from both sides: rows = (text, side) with side < or >"""
    h = h or 1.25 * len(rows) + 0.3
    m = o.small.model("Указатель", at)
    p = soft(m, "box", "Щит", (w, h, 0.4), (0, 0, 0), back, "Metal")
    n = len(rows)

    def lines(flip):
        out = []
        for i, (text, side) in enumerate(rows):
            s = side if not flip else {"<": ">", ">": "<", "^": "^"}[side]
            y = 0.04 + i * 0.92 / n
            out.append(label({"<": "<", ">": ">", "^": "^"}[s], 0.02 if s == "<" else 0.88, y, 0.1, 0.92 / n, YELLOW))
            out.append(label(text, 0.13 if s == "<" else 0.03, y + 0.1 / n, 0.84, 0.74 / n, INK, align="Left" if s == "<" else "Right"))
        return out
    p.sign("Back", lines(False), glow=0.8)
    p.sign("Front", lines(True), glow=0.8, name="Sign2")
    for s in (-1, 1):
        soft(m, "box", "Подвес", (0.14, chain, 0.14), (s * w * 0.4, h / 2 + chain / 2, 0), IRON, "Metal")


def guide_line(o, x0, x1, z0, z1, c):
    soft(o.small, "box", "Линия_на_полу", (abs(x1 - x0), 0.06, abs(z1 - z0)), ((x0 + x1) / 2, 0.035, (z0 + z1) / 2), c, SP)


# ================================================================ 01: the lock on the level of the street
def lock(o, deep):
    """the guard room behind the gate. This room does not lie deep: `deep` lifts it to the street"""
    r = o.r
    o.put("Рамка_контроля", T(0, 0, -8.4), detector)
    o.wall("Пост_охраны", "e", -6.4, 2.8, desk, 6)
    o.put("Стул_охраны", T(22.9, 0, -11.2) * RY(150), office_chair)
    o.wall("Шкафчики_охраны", "w", -7.2, 1.9, lockers, 3, (84, 96, 76))
    o.hang("Телефон", "e", -12.4, phone)
    o.hang("Огнетушитель", "w", -12.6, extinguisher)
    o.hang("Инструкция", "s", -17.2, f.poster, 6, 4.4, 8, [label("НОЧЬЮ", 0.06, 0.08, 0.88, 0.3, (178, 40, 34)), label("ВОРОТА ЗАКРЫТЫ", 0.05, 0.42, 0.9, 0.22, (50, 46, 40)), label("стреляй через бойницы", 0.05, 0.7, 0.9, 0.17, (50, 46, 40), "body")])
    o.hang("Правила", "s", 17.2, f.poster, 6, 4.4, 8, [label("ШЛЮЗ 01", 0.06, 0.08, 0.88, 0.3, (40, 70, 110)), label("проверь рюкзак", 0.05, 0.44, 0.9, 0.2, (50, 46, 40), "body"), label("пройди очистку", 0.05, 0.68, 0.9, 0.2, (50, 46, 40), "body")])
    sandbags(o.things, T(-16.5, 0, -4.4), 4, 1)
    sandbags(o.things, T(16.5, 0, -4.4), 4, 1)
    army_box(o.things, 23.6, 0, -15.4, 90)
    army_box(o.things, 23.6, 1.7, -15.2, 84)
    for x in (-13, 13):
        f.lamp(o.light, x, 12.2, -9.4, 0, COLD, 1.2, 28)
    o.alarm("s", -10.2, 10.6, 0.8, 20)
    o.alarm("s", 10.2, 10.6, 0.8, 20)
    pipe(o.small, (-23.4, 11.6, -1.4), (-23.4, 11.6, -16.6), 0.8, RUST)
    pipe(o.small, (-22.2, 11.6, -1.4), (-22.2, 11.6, -16.6), 0.6, BLUE)
    tray(o.small, (23, 11.4, -1.4), (23, 11.4, -16.6))


def slope(g):
    """the way down: a tunnel between the lock (y = DEEP here) and the disinfection (y = 0)"""
    w = g.folder("Стены")
    c = (132, 133, 128)
    length = RAMP_A - RAMP_B
    a = math.degrees(math.atan2(DEEP, length))
    run = math.hypot(length, DEEP)
    mid = T(0, DEEP / 2, (RAMP_A + RAMP_B) / 2) * RX(-a)                 # +Z goes up to the gate
    w.box("Ramp", (19, 1, run + 0.4), mid * T(0, -0.5, 0), (112, 114, 112), "Concrete", shadow=False)
    w.box("Floor", (19, 1, 2.7), (0, DEEP - 0.5, -18.75), (112, 114, 112), "Concrete", shadow=False)
    w.box("Floor", (19, 1, 2.3), (0, -0.5, -57.05), (112, 114, 112), "Concrete", shadow=False)
    top = 12.4
    w.box("Ceiling", (19, 1, run + 1.4), mid * T(0, top + 0.5, 0), (100, 101, 97), "Concrete")
    w.box("Ceiling", (19, 1, 6), (0, DEEP + 13.5, -20.5), (100, 101, 97), "Concrete")
    w.box("Ceiling", (19, 1, 5), (0, 14.4, -56.6), (100, 101, 97), "Concrete")
    w.box("Wall", (19, 3, 1), (0, 13, -57.5), c, "Concrete")
    for s in (-1, 1):
        w.box("Wall", (1, DEEP + 15, 40.6), (s * 9.6, DEEP / 2 + 6.5, -37.7), c, "Concrete")
    d = g.folder("Интерьер")
    f_ = d.folder("Детали")
    light = d.folder("Свет")
    for i in range(12):                                                 # strips against slipping
        soft(f_, "box", "Рифление", (9, 0.1, 0.5), mid * T(0, 0.03, -run / 2 + (i + 0.5) * run / 12), (76, 80, 82), "DiamondPlate")
    for s in (-1, 1):
        soft(f_, "box", "Краска", (0.1, 4, run), mid * T(s * 9.06, 2.2, 0), (98, 116, 110), "Concrete")
        soft(f_, "box", "Полоса", (0.12, 0.3, run), mid * T(s * 9.05, 4.3, 0), YELLOW, SP)
        soft(f_, "rod", "Поручень", mid.point((s * 8.3, 3.3, -run / 2 + 1)), mid.point((s * 8.3, 3.3, run / 2 - 1)), 0.26, YELLOW)
        for i in range(6):
            p = mid.point((s * 8.3, 0, -run / 2 + 1.6 + i * (run - 3.2) / 5))
            soft(f_, "box", "Стойка", (0.24, 3.4, 0.24), (p[0], p[1] + 1.6, p[2]), YELLOW, "Metal")
        for i in range(4):                                             # ribs of the tunnel
            z = -run / 2 + 5 + i * (run - 10) / 3
            soft(f_, "box", "Ребро", (0.7, top, 1.2), mid * T(s * 8.8, top / 2, z), (112, 113, 109), "Concrete", shadow=True)
        soft(f_, "rod", "Рельс", mid.point((s * 2.2, 0.06, -run / 2)), mid.point((s * 2.2, 0.06, run / 2)), 0.24, STEEL, "Metal", square=True)
        pipe(f_, mid.point((s * 7.6, 11.4, -run / 2 + 1)), mid.point((s * 7.6, 11.4, run / 2 - 1)), 0.8, BLUE if s < 0 else RUST)
    for i in range(4):
        z = -run / 2 + 5 + i * (run - 10) / 3
        soft(f_, "box", "Ребро", (18, 0.8, 1.2), mid * T(0, top - 0.4, z), (112, 113, 109), "Concrete")
    for i in range(3):
        p = mid.point((0, top - 1.1, -run / 2 + 11.7 + i * (run - 20) / 3))
        f.lamp(light, *p, 0, COLD, 1.3, 30)
    for i, y in enumerate((14, 9, 4)):
        p = mid.point((-9.0, 7.6, (y - DEEP / 2) / DEEP * run))
        b = soft(f_, "box", "Глубина", (4.4, 1.7, 0.1), T(*p) * RY(90), (22, 27, 32), "Metal")
        b.sign("Back", [label("-%d М" % (18 - y), 0.05, 0.08, 0.9, 0.84, YELLOW)], glow=0.8)
    p = mid.point((9.0, 8.2, 5.3))
    b = soft(f_, "box", "Надпись", (7.4, 1.5, 0.1), T(*p) * RY(-90), (22, 27, 32), "Metal")
    b.sign("Back", [label("ВНИЗ: УБЕЖИЩЕ", 0.03, 0.1, 0.94, 0.8, INK)], glow=0.8)


def decon(o):
    for i, z in enumerate((-63, -70.4)):
        o.put("Арка_очистки_%d" % (i + 1), T(0, 0, z), spray, 13)
    o.wall("Защитные_костюмы", "w", -66.6, 1.8, suits, 3)
    o.wall("Умывальник", "e", -62.6, 2, basin)
    o.wall("Шкаф_дезинфекции", "e", -69, 1.8, med_cabinet, 4)
    o.hang("Огнетушитель", "n", -9.6, extinguisher)
    o.hang("Памятка", "n", 9.8, f.poster, 4.6, 4.2, 6.6, [label("СТОЙ", 0.06, 0.06, 0.88, 0.36, (178, 40, 34)), label("жди очистки", 0.06, 0.46, 0.88, 0.2, (50, 46, 40), "body"), label("10 секунд", 0.06, 0.7, 0.88, 0.2, (50, 46, 40), "body")])
    f.lamp(o.light, 0, 11.2, -66.8, 0, COLD, 1.5, 30, 9)
    o.alarm("n", -7.9, 10.6, 0.7, 18)
    o.alarm("n", 7.9, 10.6, 0.7, 18)
    pipe(o.small, (-11.6, 10.8, -59), (-11.6, 10.8, -75), 0.7, BLUE)
    pipe(o.small, (11.6, 10.8, -59), (11.6, 10.8, -75), 0.7, GREEN)
    soft(o.small, "box", "Слив", (2, 0.07, 14), (0, 0.045, -67), IRON, "DiamondPlate")


# ================================================================ 02: the hall
def hall(o, day):
    r, h = o.r, 18
    o.put("Гермодверь", T(0, 0, -76), vault)
    for i, (x, z) in enumerate(((-16, -92), (16, -92), (-16, -116), (16, -116))):
        m = o.things.model("Колонна_%d" % (i + 1), T(x, 0, z))
        m.box("Ствол", (3, h, 3), (0, h / 2, 0), (134, 135, 130), "Concrete")
        soft(m, "box", "База", (3.6, 1.2, 3.6), (0, 0.6, 0), (104, 105, 101), "Concrete", shadow=True)
        soft(m, "box", "Капитель", (4.4, 1.4, 4.4), (0, h - 1.6, 0), (118, 119, 114), "Concrete")
        for a in (0, 90, 180, 270):
            stripes(m, RY(a) * T(0, 1.7, 1.52), 3, 4)
            soft(m, "box", "Уголок", (0.3, 6, 0.3), RY(a) * T(1.45, 4.2, 1.45), YELLOW, "Metal")
        p = soft(m, "box", "Буква", (2.2, 2.2, 0.08), (0, 8.4, 1.52), (134, 135, 130), "Concrete")
        p.sign("Back", [label("АБВГ"[i], 0, 0, 1, 1, (60, 78, 74))], glow=0)
    # the post in the middle: a round desk with a pillar of pointers
    m = o.things.model("Инфостойка", T(0, 0, -104))
    for a in range(8):
        soft(m, "box", "Тумба", (3.4, 3.2, 1.0), RY(a * 45) * T(0, 1.6, 3.7), (84, 98, 104), "Metal", shadow=True)
        soft(m, "box", "Столешница", (3.9, 0.24, 1.8), RY(a * 45) * T(0, 3.3 + (a % 2) * 0.02, 3.7), (150, 112, 74), "Wood", shadow=True)
        soft(m, "box", "Подсветка", (3.3, 0.12, 0.1), RY(a * 45) * T(0, 0.3, 4.24), (110, 190, 240), "Neon")
    f.solid(m, (8.6, 3.4, 5.4), (0, 1.7, 0))
    f.solid(m, (5.4, 3.4, 8.6), (0, 1.7, 0))
    m.box("Опора", (1.8, 10, 1.8), (0, 5, 0), (62, 72, 80), "Metal")
    rows = {0: (("СЕКТОР Б", "^"), ("УПРАВЛЕНИЕ", "^"), ("ЖИЛОЙ СЕКТОР", ">"), ("СКЛАД · МЕДБЛОК", "<")), 180: (("ВЫХОД", "^"), ("ШЛЮЗ 01", "^"), ("СКЛАД · МЕДБЛОК", ">"), ("ЖИЛОЙ СЕКТОР", "<"))}
    for turn, list_ in rows.items():
        p = soft(m, "box", "Табло", (6.4, 5, 0.4), RY(turn) * T(0, 8.4, 2.35), (18, 24, 30), "Metal")
        p.sign("Back", [label(t if s != "<" else "< " + t, 0.05, 0.04 + i * 0.24, 0.9, 0.2, YELLOW if i == 0 else INK, align="Left" if s != ">" else "Right") if s != ">" else label(t + " >", 0.05, 0.04 + i * 0.24, 0.9, 0.2, INK, align="Right") for i, (t, s) in enumerate(list_)], glow=1)
    for a in (90, 270):
        monitor(m, RY(a) * T(0, 6.4, 2.6), 3.6, 2.6, "map", False)
    for a in (45, 225):
        monitor(m, RY(a) * T(0, 3.45, 3.6), 1.6, 1.0, "text")
    # the number of the day over the round door, seen by everybody who walks to the gate
    m = o.always.model("Табло_дня", r.side("n", 0, 0.5, 15.1))
    soft(m, "box", "Рама", (15, 3.6, 0.6), (0, 0, 0), IRON, "Metal", shadow=True)
    day(m, T(0, 0, 0.34))
    # along the walls
    o.wall("Стенд_объявлений", "n", -21, 0.4, notice, 9)
    o.wall("Скамья_1", "n", -21, 1.6, bench, 8)
    o.wall("Стенд_новостей", "n", 21, 0.4, notice, 9)
    o.wall("Скамья_2", "n", 21, 1.6, bench, 8)
    for x in (-29.6, -12.4, 12.4, 29.6):
        o.put("Растение", T(x, 0, -79), plant, 5)
    m = o.things.model("Стол_снаряжения", r.side("w", -108.4, 2.6))
    m.box("Верстак", (7, 3, 2.6), (0, 1.5, 0), (96, 104, 84), "Metal")
    soft(m, "box", "Доска", (7.2, 0.24, 2.9), (0, 3.1, 0), WOOD, "Wood", shadow=True)
    soft(m, "box", "Щит", (7, 4, 0.2), (0, 6.4, -1.2), (70, 80, 72), "Metal")
    for i, c in enumerate(((90, 104, 70), (150, 92, 52), (70, 96, 120))):
        x = -2.2 + i * 2.2
        soft(m, "box", "Рюкзак", (1.5, 1.9, 1.0), (x, 4.2, 0), c, "Fabric", shadow=True)
        soft(m, "box", "Карман", (1.1, 0.8, 0.4), (x, 3.8, 0.6), f.shade(c, -0.15), "Fabric")
        soft(m, "cyl", "Скатка", 1.6, 0.6, (x, 5.4, 0), f.shade(c, 0.25), "Fabric", axis="x")
    s = soft(m, "box", "Вывеска", (6, 1.2, 0.2), (0, 9.2, -1.1), (22, 27, 32), "Metal")
    s.sign("Back", [label("СНАРЯЖЕНИЕ", 0.04, 0.1, 0.92, 0.8, YELLOW)], glow=0.8)
    # the machine that buys everything
    m = o.always.model("Seller", r.side("e", -108, 4))
    m.box("Body", (6.4, 8, 4), (0, 4, 0), (62, 92, 78), "Metal")
    soft(m, "box", "Trim", (6.7, 0.5, 4.3), (0, 7.9, 0), YELLOW, "Metal")
    soft(m, "box", "Trim", (6.7, 0.5, 4.3), (0, 0.4, 0), IRON, "Metal")
    s = soft(m, "box", "Screen", (4.6, 1.8, 0.2), (0, 6.3, 2.04), (14, 30, 22), SP)
    s.sign("Back", [label("ПРОДАТЬ", 0.05, 0.06, 0.9, 0.52, (120, 255, 150)), label("деньги сразу", 0.05, 0.58, 0.9, 0.34, f.WHITE, "body")], glow=1)
    soft(m, "box", "Tray", (4.4, 1.8, 0.4), (0, 3.6, 2.0), BLACK, SP)
    soft(m, "box", "Shelf", (4.8, 0.3, 1.8), (0, 2.5, 2.6), STEEL, "Metal", shadow=True)
    for i, c in enumerate(((250, 196, 52), (240, 180, 40), (250, 206, 80))):
        soft(m, "cyl", "Coin", 0.16, 0.8, T(-1.2 + i * 1.1, 2.74 + i * 0.04, 2.8), c, "Metal")
    soft(m, "cyl", "Lamp", 0.7, 0.8, (2.4, 8.5, 0), (70, 230, 110), "Neon").light("PointLight", (90, 240, 130), 0.9, 14)
    use(m, "sell", 0, 3.6, 3)
    # light, ducts, lines on the floor
    for x in (-23, 0, 23):
        for z in (-86, -104.2, -122):
            if (x, z) != (0, -104.2):
                highbay(o.light, x, 15.6, z)
    o.alarm("n", -9.6, 12, 0.8, 24)
    o.alarm("n", 9.6, 12, 0.8, 24)
    for x in (-28.6, 28.6):
        duct(o.small, (x, 16, -77), (x, 16, -131), 3, 2)
    for x in (-10, 10):
        tray(o.small, (x, 16.6, -77), (x, 16.6, -131), 4)
    for s in (-1, 1):
        guide_line(o, s * 9, s * 9.4, -77.5, -121, BLUE if s < 0 else ORANGE)
        guide_line(o, s * 9, s * 34, -121.2, -120.8, BLUE if s < 0 else ORANGE)
        o.hang("Пожарный_шкаф", "s", s * 31, hose)
        soft(o.small, "box", "Балюстрада", (0.3, 1.6, 54), (s * 32.9, 13.2, -104), (92, 100, 104), "Metal")
    arrow(o, T(-26, 13, -112) * RY(90), (("СПАЛЬНЯ 03", "<"), ("ОТДЫХ 10 · ДУШ 11", "<")), 11, chain=3)
    for s in (-1, 1):
        b = soft(o.small, "box", "Сектор", (12, 2.4, 0.3), r.side("w" if s < 0 else "e", -121, 0.3, 13.6), BLUE if s < 0 else (120, 74, 40), "Metal")
        b.sign("Back", [label("ЖИЛОЙ СЕКТОР" if s < 0 else "СЛУЖЕБНЫЙ СЕКТОР", 0.03, 0.08, 0.94, 0.5, INK), label("03 · 04 · 10 · 11" if s < 0 else "05 · 06 · 07 · 09", 0.03, 0.6, 0.94, 0.32, YELLOW)], glow=0.8)
    b = soft(o.small, "box", "Название", (26, 3, 0.3), r.side("s", 0, 0.3, 14.2), (22, 27, 32), "Metal")
    b.sign("Back", [label("ЦЕНТРАЛЬНЫЙ ХОЛЛ", 0.16, 0.08, 0.8, 0.84, INK), label("02", 0.02, 0.08, 0.12, 0.84, BLACK, back=YELLOW)], glow=0.8)
    for i, x in enumerate((-7.2, -2.4, 2.4, 7.2)):
        o.always._part("SpawnLocation", "Spawn", (3, 0.2, 3), T(x, 0.3, -93.5 if i % 2 else -90), (80, 80, 80), SP, t=1, solid=False)


# ================================================================ 04: the canteen
def kitchen(o):
    r = o.r
    o.wall("Холодильник_1", "n", -76.6, 3.2, big_fridge)
    o.wall("Холодильник_2", "n", -71.8, 3.2, big_fridge, True)
    o.wall("Стеллаж_кухни", "n", -66.4, 1.8, rack, 5, 8, "tins", 1.8)
    o.wall("Плита_большая", "w", -85, 3, range_)
    for z in (-85, -96, -106):
        o.hang("Вытяжка", "w", z, hood, 9)
    for z, w, d in ((-92.6, 7.4, 3), (-100, 6.4, 3), (-107.4, 4, 3.2)):
        o.hang("Место_под_оборудование", "w", z, lambda g, w=w, d=d: bay_front(g, w, d))
    o.put("Раздача", T(-66.4, 0, -92) * RY(90), serving, 22)
    duct(o.small, (-77.4, 11.6, -77.5), (-77.4, 11.6, -112.5), 2.2, 1.5)
    n = 0
    for x, z in ((-57.4, -82.4), (-47, -82.4), (-58, -106.4)):
        n += 1
        o.put("Стол_%d" % n, T(x, 0, z), mess_table, 7.2)
        pendant(o.light, x, 9.4, z, 3.6)
    pendant(o.light, -42, 9.4, -106.6, 3.6)
    f.lamp(o.light, -71.4, 12.2, -94, 90, (255, 236, 210), 1.2, 26)
    f.lamp(o.light, -46, 12.2, -95, 90, (255, 226, 190), 1.1, 28)
    m = o.wall("Меню", "s", -66, 0.2, lambda g: None)
    b = soft(m, "box", "Доска", (6, 4.6, 0.2), (0, 7.4, 0), (34, 44, 40), "Wood")
    b.sign("Back", [label("МЕНЮ", 0.08, 0.05, 0.84, 0.24, YELLOW), label("каша · тушёнка", 0.06, 0.34, 0.88, 0.17, INK, "body"), label("чай · сухари", 0.06, 0.54, 0.88, 0.17, INK, "body"), label("сегодня без добавки", 0.06, 0.76, 0.88, 0.15, (240, 150, 110), "body")], glow=0.3)
    o.hang("Часы", "s", -40, clock)
    o.hang("Огнетушитель", "s", -58, extinguisher)
    o.hang("Плакат_хлеб", "n", -52, f.poster, 5, 5.4, 7.6, [label("БЕРЕГИ ЕДУ", 0.05, 0.1, 0.9, 0.26, (178, 60, 34)), label("её нет наверху", 0.05, 0.72, 0.9, 0.16, (50, 46, 40), "body")])
    o.hang("Вентиляция", "e", -82, lambda g: grille(g, T(0, 10, 0)))
    o.wall("Кулер", "e", -110.6, 1.6, cooler)
    big_number(o, "n", -58.6)


def bay_front(g, w, d):
    bay_ = g.model("Разметка", T(0, 0, d / 2 + 0.1))
    f.bay(bay_, w, d)


def cooler(g):
    soft(g, "box", "Корпус", (1.5, 3.4, 1.4), (0, 1.7, 0), (214, 220, 222), SP, shadow=True)
    soft(g, "cyl", "Бутыль", 1.7, 1.2, (0, 4.3, 0), (96, 170, 220), "Glass", t=0.25)
    for x, c in ((-0.3, BLUE), (0.3, RED)):
        soft(g, "box", "Кран", (0.2, 0.3, 0.3), (x, 2.5, 0.8), c, SP)


# ================================================================ 10: the lounge
def rest(o):
    r = o.r
    o.wall("Телевизор", "w", -95, 2.2, big_tv)
    f_ = o.small
    m = o.things.model("Ковёр", T(-114, 0, -95) * RY(90))
    rug(m, 18, 13)
    o.put("Диван_1", T(-107.4, 0, -95) * RY(-90), sofa, 9, (92, 110, 118))
    o.put("Кресло_1", T(-114.5, 0, -103.6) * RY(170), sofa, 4.4, (150, 88, 62))
    o.put("Кресло_2", T(-114.5, 0, -86.4) * RY(8), sofa, 4.4, (150, 88, 62))
    o.put("Столик", T(-114, 0, -95) * RY(90), low_table)
    o.hang("Окно_в_прошлое", "n", -103, window, 14)
    o.put("Бильярд", T(-91, 0, -85) * RY(0), pool_table)
    pendant(o.light, -93, 8.4, -85, 4.6, WARM, 0.8, 16)
    pendant(o.light, -89, 8.4, -85, 4.6, WARM, 0.8, 16)
    o.wall("Книжный_шкаф_1", "s", -121, 1.6, bookshelf, 5.4)
    o.wall("Книжный_шкаф_2", "s", -115, 1.6, bookshelf, 5.4)
    o.wall("Кофейный_уголок", "s", -90.6, 2.6, coffee)
    o.put("Торшер_1", T(-110.4, 0, -83.2), floor_lamp)
    o.put("Торшер_2", T(-123.4, 0, -79.4), floor_lamp)
    o.put("Торшер_3", T(-83, 0, -92.4), floor_lamp)
    for x, z in ((-123.4, -86), (-123.4, -104), (-83, -111.4)):
        o.put("Растение", T(x, 0, z), plant, 5)
    m = o.hang("Дартс", "e", -84, lambda g: None)
    for i, (d, c) in enumerate(((2.8, BLACK), (2.3, (226, 214, 180)), (1.7, (180, 50, 42)), (1.1, (226, 214, 180)), (0.5, (60, 130, 80)))):
        soft(m, "cyl", "Мишень", 0.1 + i * 0.04, d, (0, 6.6, 0.1), c, SP, axis="z")
    soft(m, "rod", "Дротик", (0.4, 6.9, 0.2), (0.5, 7.0, 1.0), 0.1, YELLOW)
    o.hang("Плакат_музыка", "e", -108.4, f.poster, 4, 5.4, 7.4, [label("ПЯТНИЦА", 0.05, 0.08, 0.9, 0.26, (178, 60, 34)), label("КИНО", 0.05, 0.38, 0.9, 0.3, (50, 46, 40)), label("20:00", 0.05, 0.74, 0.9, 0.18, (50, 46, 40), "body")])
    for i, (x, w, h, c) in enumerate(((-86.4, 3.4, 2.6, (120, 160, 190)), (-81.9, 2.2, 3, (190, 150, 90)))):
        p = soft(f_, "box", "Картина", (w, h, 0.2), r.side("n", x, 0.1, 7.4), WOOD, "Wood")
        soft(f_, "box", "Холст", (w - 0.4, h - 0.4, 0.06), r.side("n", x, 0.3, 7.4), c, SP)
    f.lamp(o.light, -103, 12.2, -102, 0, (255, 214, 164), 0.9, 28)
    m = o.put("Шахматы", T(-94.4, 0, -103.6), lambda g: None)
    m.cyl("Столик", 0.24, 3, (0, 2.8, 0), WOOD, "Wood", solid=False)
    soft(m, "cyl", "Нога", 2.7, 0.5, (0, 1.4, 0), IRON)
    soft(m, "box", "Доска", (1.7, 0.1, 1.7), (0, 2.97, 0), (226, 206, 160), "Wood")
    for i in range(8):
        soft(m, "box", "Клетка", (0.2, 0.04, 0.2), (-0.7 + (i % 4) * 0.4, 3.03, -0.7 + (i // 4) * 0.4 + (i % 2) * 0.2), BLACK, SP)
        soft(m, "cyl", "Фигура", 0.4, 0.16, (-0.7 + (i % 4) * 0.44, 3.2, 0.5 if i > 3 else -0.6), f.WHITE if i > 3 else (50, 40, 36), SP)
    for s in (-1, 1):
        chair(o.things.model("Стул", T(-94.4, 0, -103.6 + s * 2.5) * RY(180 if s > 0 else 0)), (150, 88, 62))
    big_number(o, "e", -98.6)


# ================================================================ 03: the bedroom
def bedroom(o):
    r = o.r
    blankets = ((74, 96, 124), (128, 70, 56), (84, 110, 78), (140, 116, 66))
    for i, z in enumerate((-133.2, -141.6, -150, -158.4)):
        m = o.things.model("Место_%d" % (i + 1), CF())
        b = m.model("Кровать", r.side("e", z - 1.2, 7.8))
        bed(b, blankets[i])
        use(b, "bed", 0, 3, 0)
        nightstand(m.model("Тумбочка", r.side("e", z + 2.3, 1.8)), i % 2 == 0)
        if i < 3:
            partition(m.model("Перегородка", T(-39.4, 0, z - 4.2) * RY(90)), 9.6, 6.4)
        p = soft(m, "box", "Табличка", (3, 1.1, 0.12), r.side("e", z - 1.2, 0.12, 6.4), (22, 27, 32), "Metal")
        p.sign("Back", [label("МЕСТО %d" % (i + 1), 0.05, 0.1, 0.9, 0.8, INK)], glow=0.6)
        for k in range(3):
            soft(m, "box", "Фото", (0.7, 0.9, 0.05), r.side("e", z + 1.0 + k * 0.9, 0.05, 5.4 + (k % 2) * 0.5), rnd.choice((f.WHITE, (236, 224, 150), (150, 180, 200))), SP)
        soft(m, "box", "Коврик", (4, 0.08, 2.4), (-44.6, 0.05, z - 1.2), blankets[(i + 1) % 4], "Fabric")
        soft(m, "box", "Сундук", (1.8, 1.3, 3), (-43.6, 0.65, z + 2.4), (104, 84, 58), "WoodPlanks", shadow=True)
        soft(m, "box", "Крышка", (1.9, 0.2, 3.1), (-43.6, 1.36, z + 2.4), (84, 66, 46), "Wood")
    o.wall("Шкафчики_1", "n", -46, 1.9, lockers, 5, (94, 112, 122), 1)
    o.wall("Книги", "n", -69, 1.6, bookshelf, 5)
    o.wall("Шкафчики_2", "n", -75.4, 1.9, lockers, 2, (94, 112, 122), 6)
    m = o.things.model("Ковёр", T(-61, 0, -146))
    rug(m, 15, 10, (62, 86, 112), (190, 176, 140))
    o.put("Стол", T(-61, 0, -146), mess_table, 7, (150, 112, 74))
    pendant(o.light, -61, 9.2, -146, 3.8, WARM, 1.0, 24)
    f.lamp(o.light, -48, 12.2, -139, 90, (255, 222, 184), 0.9, 24)
    f.lamp(o.light, -48, 12.2, -156, 90, (255, 222, 184), 0.9, 24)
    f.lamp(o.light, -70, 12.2, -156, 90, (255, 222, 184), 0.9, 26)
    for x in (-57.4, -67.6):
        o.hang("Место_под_койки", "s", x, lambda g: bay_front(g, 7.4, 3.6))
    o.hang("Плакат_сон", "s", -74.4, f.poster, 4.4, 5, 7.4, [label("ТИШИНА", 0.05, 0.1, 0.9, 0.28, (40, 70, 110)), label("смена спит", 0.05, 0.5, 0.9, 0.2, (50, 46, 40), "body")])
    o.hang("Часы", "w", -156.4, clock)
    o.wall("Скамья", "s", -46.4, 1.6, bench, 8)
    duct(o.small, (-79 + 1.8, 11.4, -129.2), (-79 + 1.8, 11.4, -168.8), 2.2, 1.5)
    big_number(o, "s", -50.4)


# ================================================================ 11: the wash room
def wash(o):
    r = o.r
    for i, x in enumerate((-119, -114.6, -110.2, -105.8)):
        o.wall("Раковина_%d" % (i + 1), "n", x, 2, basin)
    for i, z in enumerate((-139, -144.8, -150.6)):
        o.wall("Кабинка_%d" % (i + 1), "w", z, 5, stall)
    for i, x in enumerate((-119.6, -113.6)):
        o.wall("Душ_%d" % (i + 1), "s", x, 4.8, f.shower)
    o.hang("Место_под_душ", "s", -102.4, lambda g: bay_front(g, 5.4, 5.2))
    for i, z in enumerate((-133.4, -137)):
        o.wall("Стиральная_машина_%d" % (i + 1), "e", z, 2.8, washer)
    o.wall("Скамья", "e", -160.6, 1.6, bench, 6)
    o.hang("Полотенца", "e", -160.6, towels)
    soft(o.small, "box", "Слив", (24, 0.06, 0.8), (-110, 0.04, -160.6), IRON, "DiamondPlate")
    for x in (-116, -103):
        f.lamp(o.light, x, 12.2, -148, 90, (232, 242, 255), 1.1, 28)
    pipe(o.small, (-125, 11.4, -130), (-95, 11.4, -130), 0.6, BLUE)
    pipe(o.small, (-125, 10.6, -130), (-95, 10.6, -130), 0.6, RED)
    big_number(o, "s", -107.4, 9)


def towels(g):
    soft(g, "box", "Рейка", (6, 0.3, 0.2), (0, 7.4, 0.1), WOOD, "Wood")
    for i in range(4):
        soft(g, "box", "Полотенце", (1.0, 2.8, 0.16), (-2.2 + i * 1.46, 5.8, 0.3), ((220, 224, 224), (96, 150, 180), (206, 120, 80), (220, 224, 224))[i], "Fabric")


# ================================================================ 05: the store
def storage(o, stash):
    r = o.r
    stash(o.always.model("Stash", r.side("n", 41.4, 2.8)))
    o.wall("Стеллаж_1", "n", 54.4, 3, rack, 11)
    o.put("Стеллаж_2", T(56, 0, -88.4), rack, 14)
    o.put("Стеллаж_3", T(58, 0, -99.6), rack, 14)
    o.put("Поддон_с_коробками", T(49.2, 0, -105.4) * RY(-3), pallet, "box")
    o.put("Поддон_с_водой", T(66.4, 0, -105) * RY(4), pallet, "water")
    o.wall("Поддон_с_бочками", "s", 66.8, 4.4, pallet, "barrel")
    o.put("Рохля", T(46.4, 0, -94.6) * RY(80), jack)
    for z in (-84, -92, -100, -108):
        o.hang("Место_под_стеллаж", "e", z, lambda g: bay_front(g, 7.4, 3.2))
    o.hang("Место_под_сейф", "n", 71.4, lambda g: bay_front(g, 5, 3.8))
    crate(o.things, 37.4, 0, -110.6, 3.4, 8)
    crate(o.things, 37.6, 3.4, -110.8, 2.4, -14)
    for x, z in ((44, -104.6), (56, -94), (68.6, -94), (44, -86), (62, -106)):
        f.lamp(o.light, x, 12.2, z, 0, COLD, 1.35, 30)
    o.alarm("w", -86.2, 9.6, 0.6, 16)
    o.hang("Огнетушитель", "s", 49.6, extinguisher)
    o.hang("Учёт", "e", -78.4, f.poster, 2.4, 3.2, 6.4, [label("УЧЁТ", 0.05, 0.06, 0.9, 0.24, (40, 70, 110)), label("взял - запиши", 0.05, 0.4, 0.9, 0.2, (50, 46, 40), "body")])
    duct(o.small, (35.6, 11.6, -110), (79, 11.6, -110), 2.2, 1.5)
    stripes(o.small, T(52, 0.06, -94) * RX(-90), 26, 18, "Проезд")
    big_number(o, "s", 73.6)


# ================================================================ 06: the medical block
def medbay(o):
    r = o.r
    for i, x in enumerate((87.4, 96.4, 105.4)):
        o.wall("Кровать_%d" % (i + 1), "n", x, 7.6, med_bed)
        o.put("Капельница", T(x + 2.8, 0, -79), drip)
        o.put("Штора", T(x + 4.5, 0, -81.4), curtain, 8.4)
        if i != 1:
            o.put("Прибор", T(x - 2.9, 0, -78.6), vitals)
    o.hang("Место_под_кушетку", "n", 118, lambda g: bay_front(g, 6, 7.8))
    o.put("Операционная", T(103, 0, -95.8) * RY(90), surgery)
    o.wall("Шкаф_1", "w", -92.4, 1.8, med_cabinet, 5)
    o.wall("Шкаф_2", "s", 87.4, 1.8, med_cabinet, 5)
    o.wall("Раковина", "s", 92.6, 2, basin)
    o.wall("Стол_врача", "s", 117.4, 2.8, desk, 7)
    o.put("Стул_врача", T(116.4, 0, -109) * RY(200), office_chair, (120, 170, 160))
    o.hang("Снимки", "s", 117.4, lightbox)
    o.hang("Место_под_лабораторию", "w", -102.6, lambda g: bay_front(g, 8.4, 3))
    o.hang("Место_под_шкаф", "e", -98, lambda g: bay_front(g, 6.4, 2.4))
    m = o.hang("Крест", "e", -88, lambda g: None)
    soft(m, "box", "Круг", (3.4, 3.4, 0.1), (0, 8, 0.05), f.WHITE, SP)
    for s in ((2.6, 0.9, 0.16), (0.9, 2.6, 0.18)):
        soft(m, "box", "Крест", s, (0, 8, 0.08), (206, 44, 40), SP)
    for x, z in ((92, -88), (114, -88), (92, -104), (114, -104)):
        f.lamp(o.light, x, 12.2, z, 0, (232, 244, 255), 1.1, 26)
    soft(o.small, "box", "Линия_на_полу", (0.5, 0.06, 16), (103, 0.035, -105), GREEN, SP)
    o.hang("Огнетушитель", "s", 109.6, extinguisher)
    duct(o.small, (124, 11.6, -78), (124, 11.6, -112), 2, 1.4)
    big_number(o, "w", -83.4)


# ================================================================ 07: the generators
def generator(o):
    r = o.r
    o.put("Дизель_№1", T(59, 0, -149.6), big_diesel)
    o.wall("Щитовая_1", "n", 43.6, 2, switchboard, 5)
    o.wall("Щитовая_2", "n", 71.6, 2, switchboard, 4, True)
    o.wall("Трансформатор", "e", -160.4, 4, transformer)
    for side, u, w, d in (("w", -138.6, 8.6, 4.8), ("w", -150.4, 10.6, 5), ("s", 45.6, 12.6, 5), ("s", 64, 9.4, 2), ("e", -138.8, 8.6, 5)):
        o.hang("Место_под_агрегат", side, u, lambda g, w=w, d=d: bay_front(g, w, d))
    for i, (z, c) in enumerate(((-133, RUST), (-134.4, BLUE), (-135.8, (150, 120, 50)))):
        pipe(o.small, (35, 11.4, z), (79, 11.4, z), 0.8, c)
    pipe(o.small, (58, 12, -134), (58, 12, -168.8), 1.2, RUST)
    tray(o.small, (47, 11.8, -129.4), (47, 11.8, -169), 4)
    tray(o.small, (71, 11.8, -129.4), (71, 11.8, -169), 4)
    for i, c in enumerate((BLACK, (150, 56, 40), BLACK)):                 # cables on the floor
        soft(o.small, "box", "Кабель", (0.3, 0.2, 13), (66.6 + i * 0.5, 0.1, -137.4), c, SP)
    soft(o.small, "box", "Кожух", (2.4, 0.26, 3), (67.1, 0.13, -139), YELLOW, "DiamondPlate")
    valve(o.small, r.side("n", 61.8 + 1.2, 0, 5) * T(0, 0, 0.2))
    for x, z in ((48, -142), (70, -142), (48, -160), (68, -160)):
        f.lamp(o.light, x, 11.2, z, 0, COLD, 1.4, 30)
    o.alarm("n", 52.2, 10.9, 0.55, 18)
    o.alarm("s", 55, 9.6, 0.6, 20)
    o.alarm("w", -144.4, 9.6, 0.5, 18)
    o.alarm("e", -154, 10.8, 0.55, 18)
    o.hang("Пожарный_шкаф", "e", -167.4, hose)
    o.hang("Огнетушитель", "w", -132, extinguisher)
    b = soft(o.small, "box", "Предупреждение", (8, 2, 0.1), r.side("s", 73.6, 0.1, 8.8), YELLOW, SP)
    b.sign("Back", [label("ВЫСОКОЕ НАПРЯЖЕНИЕ", 0.03, 0.12, 0.94, 0.76, BLACK)], glow=0.2)
    big_number(o, "s", 36.8 + 1.4, 9, 2.8)


# ================================================================ 09: air and water
def water(o):
    r = o.r
    for i, x in enumerate((101, 113.4)):
        o.wall("Воздушный_фильтр_%d" % (i + 1), "s", x, 5, fan_unit)
    o.wall("Насос_1", "e", -156.6, 2.6, pump)
    o.wall("Насос_2", "e", -162.4, 2.6, pump, (150, 70, 50))
    o.wall("Барабан", "w", -160, 3.8, drum_filter)
    o.put("Линия_очистки_воды", T(108, 0, -153.6), water_line)
    o.wall("Пульт", "w", -136.6, 2.4, switchboard, 2)
    for x in (101.6, 109.8, 118):
        o.hang("Место_под_фильтр", "n", x, lambda g: bay_front(g, 5.4, 5.4))
    o.hang("Место_под_цистерну", "e", -146, lambda g: bay_front(g, 8.4, 5.4))
    for y, c in ((11.6, BLUE), (10.6, GREEN), (9.6, (150, 120, 50))):
        pipe(o.small, (95, y, -129.8), (125, y, -129.8), 0.7, c)
        pipe(o.small, (124.6, y, -130), (124.6, y, -168), 0.7, c)
    duct(o.small, (107, 11.6, -164.6), (107, 11.6, -131.6), 3, 1.8)
    for x in (100, 104, 116, 120):
        valve(o.small, T(x, 9.6, -130.4) * RY(180))
    for x, z in ((103, -141), (117, -152), (103, -156)):
        f.lamp(o.light, x, 12.0, z, 90, COLD, 1.0, 26)
    o.alarm("n", 97, 7.6, 1.0, 24)
    o.alarm("s", 107.2, 10.4, 1.0, 26)
    b = soft(o.small, "box", "Схема", (6, 3, 0.1), r.side("e", -136.6, 0.1, 7), (22, 40, 58), "Metal")
    b.sign("Back", [label("ВОЗДУХ · ВОДА", 0.04, 0.08, 0.92, 0.36, INK), label("грязно > фильтр > чисто", 0.04, 0.54, 0.92, 0.3, (120, 210, 250), "body")], glow=0.7)
    o.hang("Огнетушитель", "w", -155.6, extinguisher)


# ================================================================ 08: the control room
def surface_map(g, w=17, h=8.6):
    """the plan of the city of light on a dark wall; it is made from the plan of tools/city.py"""
    soft(g, "box", "Рама", (w + 0.8, h + 0.8, 0.5), (0, 7.6, 0.25), (58, 66, 74), "Metal", shadow=True)
    soft(g, "box", "Поле", (w, h, 0.1), (0, 7.6, 0.54), (10, 26, 34), SP)
    x0, x1, z0, z1 = -city.EDGE - 14, city.EDGE + 14, 0, city.Z_END
    k = min(w * 0.5 / (z1 - z0), (h - 0.5) / (x1 - x0))                # north of the city lies to the right
    fx, fy = (lambda z: -w * 0.47 + (z - z0) * k), (lambda x: 7.6 + x * k)
    c = (60, 190, 220)
    for z, half in city.EW.items():
        soft(g, "box", "Улица", (half * 2 * k, (x1 - x0) * k, 0.04), (fx(z), 7.6, 0.61), f.shade(c, -0.45), "Neon")
    for x, half in city.NS.items():
        soft(g, "box", "Улица", ((654 - 97) * k, half * 2 * k, 0.05), (fx((654 + 97) / 2), fy(x), 0.61), f.shade(c, -0.45), "Neon")
    city.build()
    cs = {}
    for a, b, p, q, kind in city.HOUSES:
        if (b - a) * (q - p) < 330:
            continue
        cs.setdefault(kind, ((90, 210, 240), (250, 170, 70), (130, 230, 150), (230, 110, 90), (190, 160, 240))[len(cs) % 5])
        soft(g, "box", "Дом", ((q - p) * k * 0.9, (b - a) * k * 0.9, 0.05), (fx((p + q) / 2), fy((a + b) / 2), 0.63), f.shade(cs[kind], -0.2), "Neon")
    soft(g, "box", "Бункер", (0.7, 0.7, 0.1), (fx(4), fy(0), 0.66), RED, "Neon")
    b = soft(g, "box", "Легенда", (w * 0.42, h - 0.6, 0.06), (w * 0.275, 7.6, 0.6), (16, 38, 48), SP)
    b.sign("Back", [label("ПОВЕРХНОСТЬ", 0.04, 0.03, 0.92, 0.12, (120, 220, 250)), label("город Заречный", 0.04, 0.17, 0.92, 0.09, INK, "body"), label("связи нет", 0.04, 0.34, 0.92, 0.1, (250, 120, 90)), label("радиация: норма", 0.04, 0.48, 0.92, 0.08, (130, 230, 150), "body"),
                     label("движение: много", 0.04, 0.6, 0.92, 0.08, (250, 180, 80), "body"), label("■ бункер", 0.04, 0.82, 0.92, 0.09, RED, "body")], glow=1)


def radio(o):
    r = o.r
    m = o.wall("Стена_экранов", "s", 0, 0.8, lambda g: None)
    soft(m, "box", "Каркас", (33, 9.6, 0.8), (0, 7.4, 0), (40, 46, 54), "Metal", shadow=True)
    monitor(m, T(0, 4.4, 0.5), 13, 7, "map", False)
    for s in (-1, 1):
        for i in range(2):
            for k in range(2):
                monitor(m, T(s * (9.3 + i * 4.8), 4.3 + k * 3.7, 0.5), 4.4, 3.2, ("graph", "bars", "cam", "text")[i * 2 + k], False, (SCREEN, (90, 240, 130), (250, 180, 70), (120, 170, 250))[(i + k + (s > 0)) % 4])
    b = soft(m, "box", "Надпись", (13, 1.2, 0.2), (0, 12.8, 0.1), (22, 27, 32), "Metal")
    b.sign("Back", [label("НАБЛЮДЕНИЕ ЗА ПОВЕРХНОСТЬЮ", 0.02, 0.08, 0.96, 0.84, (120, 220, 250))], glow=1)
    m.children[0].light("SurfaceLight", (120, 200, 240), 1.2, 22, face="Back", angle=110)
    o.wall("Карта_поверхности", "w", -145.6, 0.8, surface_map)
    o.wall("График_дежурств", "w", -158.8, 0.4, notice, 7)
    for i, (x, z, a) in enumerate(((-9.6, -157.4, 12), (0, -158.8, 0), (9.6, -157.4, -12))):
        o.put("Пульт_%d" % (i + 1), T(x, 0, z) * RY(a), console, 8.4)
        o.put("Кресло_%d" % (i + 1), T(x + a * 0.05, 0, z + 3.8) * RY(180 + a + (i - 1) * 16), office_chair)
    o.put("Место_под_стол_карты", T(0, 0, -143.4), f.bay, 9, 6)
    o.wall("Серверы", "w", -166.6 + 0.8, 2.6, server, 2)
    o.wall("Пульт_дежурного", "n", -12.6 + 1.6, 2.8, desk, 7)
    o.put("Кресло_дежурного", T(-11.6, 0, -138.4) * RY(20), office_chair)
    o.hang("Место_под_радио", "e", -149, lambda g: bay_front(g, 9.4, 3))
    o.hang("Место_под_камеры", "e", -160.2, lambda g: bay_front(g, 9.4, 3))
    o.hang("Телефон", "n", 15.8, phone)
    o.hang("Часы", "n", -16.2, clock)
    for x, z in ((-20, -146), (20, -146), (0, -150.4), (-18, -160), (18, -160)):
        f.lamp(o.light, x, 13.2, z, 0, (206, 226, 255), 1.5, 34)
    o.alarm("n", 28.6, 10, 0.7, 18)
    for x in (-15.6, 15.6):
        tray(o.small, (x, 12.6, -133), (x, 12.6, -169), 4)
    soft(o.small, "box", "Подиум", (32, 0.1, 8), (0, 0.06, -156.6), (54, 60, 68), "DiamondPlate")
    big_number(o, "e", -140.2, 9, 2.8)


# ================================================================ corridors
def corridor(o, along, stations, red=(), signs=(), line=BLUE):
    """lamps, pipes, cables, frames; along: x or z; stations: where the lamps hang"""
    r = o.r
    x = along == "x"
    a, b = (r.x0, r.x1) if x else (r.z0, r.z1)
    mid = (r.z0 + r.z1) / 2 if x else (r.x0 + r.x1) / 2
    P = (lambda u, y, v: (u, y, mid + v)) if x else (lambda u, y, v: (mid + v, y, u))
    for u in stations:
        f.lamp(o.light, *P(u, 12.2, 0), 0 if x else 90, COLD, 1.25, 28)
    for v, y, d, c in ((5.6, 11.8, 0.8, RUST), (5.6, 10.8, 0.5, BLUE)):
        pipe(o.small, P(a + 1, y, v), P(b - 1, y, v), d, c, 12)
    tray(o.small, P(a + 1, 11.4, -5.5), P(b - 1, 11.4, -5.5), 4)
    duct(o.small, P(a + 1, 11.7, 2.9), P(b - 1, 11.7, 2.9), 2, 1.2, step=10)
    soft(o.small, "box", "Дорожка", (b - a - 1.6, 0.05, 5) if x else (5, 0.05, b - a - 1.6), P((a + b) / 2, 0.03, 0), (86, 90, 92), "DiamondPlate")
    for v, c in ((-2.8, line), (2.8, line)):
        soft(o.small, "box", "Линия_на_полу", (b - a - 1.6, 0.06, 0.3) if x else (0.3, 0.06, b - a - 1.6), P((a + b) / 2, 0.035, v), c, SP)
    for side, u in red:
        o.alarm(side, u, 8.4, 0.9, 20)
    for u, turn, rows, w in signs:
        arrow(o, T(*P(u, 9.1, -0.6)) * RY(turn), rows, w, chain=2)


def cor_w(o):
    corridor(o, "x", (-41, -57, -73, -96, -112), signs=((-46, 90, (("04 СТОЛОВАЯ", ">"), ("03 СПАЛЬНЯ", "<"), ("10 ОТДЫХ · 11 ДУШ", "^")), 9.4), (-80, 90, (("10 ОТДЫХ", ">"), ("11 ДУШ · СЕКТОР Б", "<")), 9.4)))
    o.hang("Пожарный_шкаф", "s", -72.6, hose)
    o.hang("Огнетушитель", "n", -64, extinguisher)
    o.hang("Телефон", "s", -44, phone)
    o.wall("Скамья_1", "n", -74, 1.6, bench, 8)
    o.wall("Скамья_2", "s", -110, 1.6, bench, 8)
    o.wall("Растение", "w", -118, 2, plant, 5)
    o.wall("Растение_2", "w", -124, 2, plant, 5)
    o.hang("Плакат", "s", -110, f.poster, 7, 4.4, 7.8, [label("ДЕРЖИМСЯ ВМЕСТЕ", 0.04, 0.14, 0.92, 0.36, (178, 60, 34)), label("и дождёмся утра", 0.05, 0.6, 0.9, 0.24, (50, 46, 40), "body")])


def cor_e(o):
    corridor(o, "x", (41, 57, 73, 96, 112), (("s", 48.6), ("s", 66)), ((46, -90, (("05 СКЛАД", "<"), ("07 ГЕНЕРАТОРНАЯ", ">"), ("06 МЕДБЛОК", "^")), 9.4), (80, -90, (("06 МЕДБЛОК", "<"), ("09 ФИЛЬТРЫ · СЕКТОР Б", ">")), 9.4)), YELLOW)
    o.hang("Пожарный_шкаф", "s", 72.6, hose)
    o.hang("Огнетушитель", "n", 66, extinguisher)
    o.hang("Щиток", "s", 104, panel_small)
    o.wall("Каталка", "n", 114, 3.6, stretcher)
    army_box(o.things, 122.6, 0, -124.4, -80, text="МЕДИКАМЕНТЫ")
    army_box(o.things, 122.6, 0, -121, -96, text="ФИЛЬТРЫ")


def panel_small(g):
    soft(g, "box", "Щиток", (3, 4, 0.8), (0, 5.4, 0.4), (128, 138, 142), "Metal")
    soft(g, "box", "Дверца", (2.6, 3.6, 0.1), (0, 5.4, 0.84), (146, 156, 160), "Metal")
    soft(g, "box", "Знак", (0.9, 0.9, 0.06), (0, 6, 0.92), YELLOW, SP)
    for x in (-0.8, 0, 0.8):
        soft(g, "rod", "Кабель", (x, 7.4, 0.4), (x, 11.2, 0.4), 0.26, BLACK if x else (150, 56, 40), SP)


def stretcher(g):
    m = g.model("Каталка", RY(90))
    med_bed(m, 8)


def cor_kw(o):
    corridor(o, "z", (-136, -149, -162))
    o.hang("Плакат", "e", -138, f.poster, 5, 4, 7.6, [label("МОЙ РУКИ", 0.05, 0.14, 0.9, 0.4, (40, 70, 110)), label("воды мало, но надо", 0.05, 0.62, 0.9, 0.2, (50, 46, 40), "body")])
    o.hang("Огнетушитель", "e", -162, extinguisher)


def cor_ke(o):
    corridor(o, "z", (-136, -149, -162), (("w", -140.6), ("e", -140.6), ("w", -157.4), ("e", -157.4)), line=RED)
    o.hang("Щиток", "w", -164, panel_small)
    o.hang("Пожарный_шкаф", "e", -164, hose)


def cor_s(o):
    corridor(o, "x", (-84, -56, -28, 0, 28, 56, 84), (("s", -56), ("s", 56), ("s", 0), ("w", -174), ("e", -174)), ((-34, 90, (("ЖИЛОЙ СЕКТОР", "^"), ("УПРАВЛЕНИЕ", "^")), 9.4), (34, -90, (("СЛУЖЕБНЫЙ СЕКТОР", "^"),), 9.4)), RED)
    for x in (-70, -42, 14, 42, 70):
        o.hang("Щиток" if x > 0 else "Огнетушитель", "s", x, panel_small if x > 0 else extinguisher)
    b = soft(o.small, "box", "Сектор", (13, 2.6, 0.3), o.r.side("n", 24, 0.3, 7.6), (128, 44, 36), "Metal")
    b.sign("Back", [label("СЕКТОР Б", 0.04, 0.06, 0.92, 0.56, INK), label("отсеки 12 - 18", 0.04, 0.64, 0.92, 0.28, YELLOW)], glow=0.8)
    for x, z in ((-34, -172.4), (34, -172.2)):
        o.wall("Скамья", "n", x, 1.6, bench, 6)
    barrel(o.things, -95.4, -181.4, (62, 104, 150))
    crate(o.things, 95, 0, -181, 3, 10)


def sector_b(o):
    """the rooms that are opened later: pipes, a red lamp and dust, so that nothing hides the machines"""
    r = o.r
    x = (r.x0 + r.x1) / 2
    pipe(o.small, (r.x0 + 1.6, 11.8, r.z0 + 1.4), (r.x1 - 1.6, 11.8, r.z0 + 1.4), 0.8, RUST)
    pipe(o.small, (r.x0 + 1.6, 10.9, r.z0 + 1.4), (r.x1 - 1.6, 10.9, r.z0 + 1.4), 0.5, BLUE)
    tray(o.small, (r.x0 + 1.8, 11.4, r.z0 + 2), (r.x0 + 1.8, 11.4, r.z1 - 1.4), 3)
    duct(o.small, (r.x1 - 2.4, 11.6, r.z0 + 2.4), (r.x1 - 2.4, 11.6, r.z1 - 1.4), 2, 1.4)
    o.alarm("n", x - 9.4, 9.6, 0.7, 22)
    o.hang("Вентиляция", "n", x + 9.4, lambda g: grille(g, T(0, 9.4, 0)))


FILL = dict(decon=decon, kitchen=kitchen, rest=rest, bedroom=bedroom, wash=wash, medbay=medbay, generator=generator, water=water, radio=radio,
            cor_w=cor_w, cor_e=cor_e, cor_kw=cor_kw, cor_ke=cor_ke, cor_s=cor_s)
