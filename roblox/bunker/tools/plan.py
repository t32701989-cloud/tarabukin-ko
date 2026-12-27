"""The plan of the bunker: rooms, doors, and the builder of walls, floors, ceilings and door frames.

The gate and the lock stand on the level of the street (y = 0). A slope leads DEEP studs down, everything else lies there.
x grows to the right for one who looks from the gate into the bunker. North is the side of the gate (+z).

                     gate z = 0
                 [ 01 lock ]
                    slope
                 [ disinfection ]
   [10 rest ][04 dining ][ 02 hall ][05 store ][06 medical]     z  -76..-114 (the hall ..-132)
   ======= corridor of living =====  ===== corridor of service ====     z -114..-128
   [11 wash ]|[03 sleep ][ 08 control ][07 generator]|[09 filters]      z -128..-170
   ================ corridor of the sector B =====================      z -170..-184
        [16][14][12][13][15][17][18]  seven rooms that are opened later   z -184..-220
"""
from scene import CF, RY, RZ, T, label

DEEP, RAMP_A, RAMP_B = 18, -20, -56                                 # the slope: from z = RAMP_A down to z = RAMP_B
T_WALL = 0.7                                                      # every room has its own wall, two of them make one

SP = "SmoothPlastic"
IRON, STEEL, BLACK, YELLOW = (46, 50, 54), (98, 104, 110), (24, 25, 28), (226, 170, 28)
COLD, WARM, RED = (214, 230, 255), (255, 204, 148), (255, 52, 38)
CONC, INK = (146, 147, 142), (236, 234, 224)
BLUE, GREEN, ORANGE = (62, 104, 150), (70, 128, 92), (206, 112, 44)


class Room:
    def __init__(self, id, no, title, x0, x1, z0, z1, h=13, paint=(98, 116, 110), line=YELLOW, floor=((112, 114, 112), "Concrete"), wall=CONC, sector=None):
        self.id, self.no, self.title, self.x0, self.x1, self.z0, self.z1, self.h = id, no, title, x0, x1, z0, z1, h
        self.paint, self.line, self.floor, self.wall, self.sector = paint, line, floor, wall, sector

    @property
    def folder(self):
        return ("%02d_" % self.no if self.no else "") + self.title.replace(" ", "_")

    def side(self, s, u, d=0.0, y=0.0):
        """the frame of a thing that stands with its back to a wall: u along the wall, d = its depth; the front is +Z"""
        w = T_WALL + 0.06 + d / 2
        return {"n": T(u, y, self.z1 - w) * RY(180), "s": T(u, y, self.z0 + w), "w": T(self.x0 + w, y, u) * RY(90), "e": T(self.x1 - w, y, u) * RY(-90)}[s]


LIVE, TECH, DUTY = (104, 122, 128), (112, 98, 82), (92, 112, 104)
ROOMS = [
    Room("decon", 0, "Дезинфекция", -13, 13, -76, -58, 12, (150, 164, 160), YELLOW, ((150, 156, 154), "DiamondPlate")),
    Room("hall", 2, "Центральный холл", -34, 34, -132, -76, 18, DUTY, YELLOW, ((118, 120, 118), "Concrete")),
    Room("kitchen", 4, "Столовая", -80, -34, -114, -76, 13, (176, 158, 124), ORANGE, ((158, 148, 132), "Marble"), (168, 164, 152)),
    Room("rest", 10, "Зона отдыха", -126, -80, -114, -76, 13, (126, 92, 74), ORANGE, ((158, 126, 92), "WoodPlanks"), (176, 170, 156)),
    Room("bedroom", 3, "Спальня", -80, -34, -170, -128, 13, (92, 112, 134), BLUE, ((146, 126, 102), "WoodPlanks"), (158, 156, 148)),
    Room("wash", 11, "Душевая", -126, -94, -170, -128, 13, (170, 196, 198), BLUE, ((176, 188, 188), "Marble"), (176, 180, 176)),
    Room("storage", 5, "Склад", 34, 80, -114, -76, 13, (112, 116, 96), YELLOW, ((108, 110, 108), "Concrete")),
    Room("medbay", 6, "Медблок", 80, 126, -114, -76, 13, (168, 200, 190), GREEN, ((192, 202, 198), "Marble"), (188, 194, 190)),
    Room("generator", 7, "Генераторная", 34, 80, -170, -128, 13, (124, 94, 56), RED, ((98, 100, 102), "DiamondPlate"), (132, 130, 124)),
    Room("water", 9, "Фильтрационная", 94, 126, -170, -128, 13, (72, 104, 122), RED, ((98, 104, 106), "DiamondPlate"), (132, 136, 136)),
    Room("radio", 8, "Комната управления", -34, 34, -170, -132, 14, (62, 74, 84), BLUE, ((112, 118, 126), "Metal"), (140, 146, 152)),
    Room("cor_w", 0, "Коридор жилой", -126, -34, -128, -114, 13, LIVE, BLUE, ((110, 112, 112), "Concrete")),
    Room("cor_e", 0, "Коридор служебный", 34, 126, -128, -114, 13, DUTY, YELLOW, ((110, 112, 112), "Concrete")),
    Room("cor_kw", 0, "Переход западный", -94, -80, -170, -128, 13, LIVE, BLUE, ((110, 112, 112), "Concrete")),
    Room("cor_ke", 0, "Переход восточный", 80, 94, -170, -128, 13, TECH, RED, ((110, 112, 112), "Concrete")),
    Room("cor_s", 0, "Коридор сектора Б", -98, 98, -184, -170, 13, TECH, RED, ((106, 108, 108), "Concrete")),
]
SECTOR_B = [("gym", 16, "Спортзал"), ("farm", 14, "Ферма"), ("workshop", 12, "Мастерская"), ("armory", 13, "Оружейная"), ("battery", 15, "Аккумуляторная"), ("mine", 17, "Шахта"), ("reactor", 18, "Реактор")]
PAINTB = dict(farm=(104, 122, 88), mine=(104, 94, 84), reactor=(88, 116, 106), workshop=(98, 108, 118), armory=(88, 96, 76), battery=(84, 98, 118), gym=(112, 96, 88))
for _i, (_id, _no, _title) in enumerate(SECTOR_B):
    ROOMS.append(Room(_id, _no, _title, -98 + _i * 28, -70 + _i * 28, -220, -184, 13, PAINTB[_id], YELLOW, ((104, 106, 104), "Concrete"), (136, 136, 130), "B"))
BY = {r.id: r for r in ROOMS}

# doors: room, side of this room, middle, width, height, kind (slide, hatch, wide, open, shutter), text seen from inside of the room
DOORS = [
    ("decon", "n", 0, 14, 10.6, "open", ""), ("hall", "n", 0, 14, 12, "vault", ""),
    ("kitchen", "e", -95, 12, 10, "wide", "ХОЛЛ"), ("kitchen", "s", -50, 9, 9.6, "slide", "КОРИДОР"), ("rest", "s", -103, 10, 9.6, "slide", "КОРИДОР"),
    ("bedroom", "n", -57, 9, 9.6, "slide", "КОРИДОР"), ("bedroom", "w", -149, 8, 9.6, "slide", "ДУШЕВАЯ"), ("wash", "e", -149, 8, 9.6, "slide", "СПАЛЬНЯ"),
    ("storage", "w", -95, 12, 10, "wide", "ХОЛЛ"), ("storage", "s", 57, 10, 9.6, "slide", "КОРИДОР"), ("medbay", "s", 103, 10, 9.6, "slide", "КОРИДОР"),
    ("generator", "n", 57, 9, 9.6, "hatch", "КОРИДОР"), ("generator", "e", -149, 8, 9.6, "hatch", "ФИЛЬТРАЦИЯ"), ("water", "w", -149, 8, 9.6, "hatch", "ГЕНЕРАТОРНАЯ"),
    ("radio", "n", 22, 9, 9.6, "slide", "ХОЛЛ"), ("radio", "n", -22, 9, 9.6, "slide", "ХОЛЛ"), ("radio", "s", -22, 9, 9.6, "slide", "СЕКТОР Б"),
    ("cor_w", "e", -121, 12, 11, "arch", ""), ("cor_e", "w", -121, 12, 11, "arch", ""), ("cor_kw", "n", -87, 12, 11, "arch", ""), ("cor_ke", "n", 87, 12, 11, "arch", ""),
    ("cor_kw", "s", -87, 12, 11, "arch", ""), ("cor_ke", "s", 87, 12, 11, "arch", ""),
] + [(i, "n", BY[i].x0 + 14, 9, 9.6, "shutter", "КОРИДОР") for i, _, _ in SECTOR_B]
WINDOWS = [("radio", "n", 0, 28, 3.6, 10.4)]                          # the control room looks into the hall
OPPOSITE = dict(n="s", s="n", e="w", w="e")


def soft(g, how, *a, **k):
    k.setdefault("shadow", False)
    return getattr(g, how)(*a, solid=False, **k)


def line_of(r, s):
    """the line of a side: (axis, place, from, to)"""
    return {"n": ("z", r.z1, r.x0, r.x1), "s": ("z", r.z0, r.x0, r.x1), "w": ("x", r.x0, r.z0, r.z1), "e": ("x", r.x1, r.z0, r.z1)}[s]


def holes(r, s):
    """what is cut out of this side: (from, to, low, high)"""
    axis, at, a, b = line_of(r, s)
    out = []
    for id, side, u, w, h, *_ in DOORS:
        x = line_of(BY[id], side)
        if x[0] == axis and x[1] == at and a < u < b:
            out.append((u - w / 2, u + w / 2, 0, h))
    for id, side, u, w, y0, y1 in WINDOWS:
        x = line_of(BY[id], side)
        if x[0] == axis and x[1] == at and a < u < b:
            out.append((u - w / 2, u + w / 2, y0, y1))
    return sorted(out)


def lining(g, f, a, b, y0, y1, r, whole):
    """paint, line and joints on a piece of wall; f: frame of the wall, x along it, the face at z = 0 looks along +Z"""
    w, m = b - a, (a + b) / 2
    if whole and w > 0.6:
        soft(g, "box", "Paint", (w, 4.2, 0.08), f * T(m, 2.6, 0.02), r.paint, "Concrete")
        soft(g, "box", "Line", (w, 0.28, 0.1), f * T(m, 4.84, 0.02), r.line, SP)
        soft(g, "box", "Skirting", (w, 0.55, 0.24), f * T(m, 0.28, 0.05), IRON, "Metal")
    n = int(w // 9)
    for i in range(1, n + 1):
        x = a + w * i / (n + 1)
        low = 5.0 if whole else y0
        soft(g, "box", "Joint", (0.16, y1 - low, 0.06), f * T(x, (low + y1) / 2, 0.0), tuple(v * 0.62 for v in r.wall), "Concrete")
        if whole:
            for y in (6.2, y1 - 1.3):
                for s in (-0.9, 0.9):
                    soft(g, "cyl", "Hole", 0.08, 0.34, f * T(x + s, y, 0.0), tuple(v * 0.5 for v in r.wall), "Concrete", axis="z")


def walls(g, r):
    """floor, ceiling and the four walls of a room"""
    x0, x1, z0, z1, h = r.x0, r.x1, r.z0, r.z1, r.h
    w, d, cx, cz = x1 - x0, z1 - z0, (x0 + x1) / 2, (z0 + z1) / 2
    g.box("Floor", (w, 1, d), (cx, -0.5, cz), *r.floor, shadow=False)
    g.box("Ceiling", (w, 1, d), (cx, h + 0.5, cz), tuple(v * 0.86 for v in r.wall), "Concrete")
    c = tuple(v * 0.7 for v in r.floor[0])
    n = max(1, round(w / 8))
    for i in range(1, n):                                              # plates of the floor
        soft(g, "box", "Seam", (0.1, 0.04, d - 1.4), (x0 + w * i / n, 0.02, cz), c, SP)
    n = max(1, round(d / 8))
    for i in range(1, n):
        soft(g, "box", "Seam", (w - 1.4, 0.05, 0.1), (cx, 0.02, z0 + d * i / n), c, SP)
    n = max(2, round((w if w > d else d) / 11))
    for i in range(1, n):                                              # beams
        if w > d:
            soft(g, "box", "Beam", (1, 0.9, d - 1.4), (x0 + w * i / n, h - 0.45, cz), tuple(v * 0.86 for v in r.wall), "Concrete")
        else:
            soft(g, "box", "Beam", (w - 1.4, 0.9, 1), (cx, h - 0.45, z0 + d * i / n), tuple(v * 0.86 for v in r.wall), "Concrete")
    for s in "nsew":
        axis, at, a, b = line_of(r, s)
        t = T_WALL
        if axis == "x":
            a, b = a + t, b - t
        inner = at + (t if s in "sw" else -t)
        if axis == "z":
            f = T(0, 0, inner) if s == "s" else T(0, 0, inner) * RY(180)
            u = (lambda v: v) if s == "s" else (lambda v: -v)
        else:
            f = T(inner, 0, 0) * RY(90) if s == "w" else T(inner, 0, 0) * RY(-90)
            u = (lambda v: -v) if s == "w" else (lambda v: v)

        def piece(p, q, y0, y1, whole):
            if q - p < 0.02 or y1 - y0 < 0.02:
                return
            i, j = sorted((u(p), u(q)))
            g.box("Wall", (j - i, y1 - y0, t), f * T((i + j) / 2, (y0 + y1) / 2, -t / 2), r.wall, "Concrete")
            e = t if axis == "z" else 0
            i, j = max(i, min(u(a), u(b)) + e), min(j, max(u(a), u(b)) - e)
            lining(g, f, i, j, y0, y1, r, whole)
        x = a
        for p, q, lo, hi in holes(r, s):
            piece(x, p, 0, h, True)
            piece(p, q, hi, h, False)
            if lo:
                piece(p, q, 0, lo, False)
            x = q
        piece(x, b, 0, h, True)


def plate(g, f, no, text, w=8.4, h=1.7, back=(22, 27, 32), mark=YELLOW, ink=INK, name="Табличка"):
    """a lamp box with the number and the name of a room"""
    p = soft(g, "box", name, (w, h, 0.24), f, back, "Metal")
    rows = [label("%02d" % no if no else ">", 0.015, 0.08, 0.17, 0.84, BLACK, back=mark), label(text, 0.21, 0.1, 0.77, 0.8, ink)] if no else [label(text, 0.04, 0.1, 0.92, 0.8, ink)]
    p.sign("Back", rows, glow=0.85)
    return p


def stripes(g, f, w, n=5, name="Полоса"):
    """black and yellow marks along X"""
    for i in range(n):
        soft(g, "box", name, (w / n, 0.6, 0.06), f * T(-w / 2 + w * (i + 0.5) / n, 0, 0), YELLOW if i % 2 == 0 else BLACK, SP)


def door(g, d):
    """frame, leaves that stand open, number and name, a lamp and a keypad. +Z looks out of the room"""
    id, s, u, w, h, kind, back = d
    r = BY[id]
    axis, at, _, _ = line_of(r, s)
    turn = {"n": 0, "s": 180, "e": 90, "w": -90}[s]
    f = (T(u, 0, at) if axis == "z" else T(at, 0, u)) * RY(turn)
    tech = r.line == RED
    m = g.model("Дверь_%02d_%s" % (r.no, r.title.replace(" ", "_")) if r.no else "Проём_" + r.title.replace(" ", "_"), f)
    c = (120, 84, 44) if tech else (92, 100, 104)
    deep = 2.1 if kind != "arch" else 1.9
    for q in (-1, 1):
        m.box("Косяк", (0.7, h, deep), (q * (w / 2 - 0.05), h / 2, 0), c, "Metal", solid=False)
        soft(m, "box", "Угол", (1.5, 0.5, deep - 0.1), T(q * (w / 2 - 0.75), h - 0.55, 0) * RZ(-q * 45), c, "Metal")
        if kind != "arch":
            for y in (1.2, 3.6, 6.0, 8.4):
                for z in (-1, 1):
                    soft(m, "cyl", "Болт", 0.12, 0.3, (q * (w / 2 + 0.02), y, z * (deep / 2 + 0.04)), IRON, "Metal", axis="z")
    m.box("Перемычка", (w + 0.6, 0.8, deep + 0.02), (0, h - 0.1, 0), c, "Metal", solid=False)
    soft(m, "box", "Порог", (w - 0.8, 0.08, 1.7), (0, 0.04, 0), (84, 88, 90), "DiamondPlate")
    for z in (-1, 1):
        soft(m, "box", "Кромка", (w - 0.8, 0.09, 0.16), (0, 0.045, z * 0.93), YELLOW, SP)
    if kind == "arch":
        return
    if kind in ("slide", "wide"):
        for q in (-1, 1):
            leaf = 0.9 if kind == "slide" else 0.7
            soft(m, "box", "Створка", (leaf, h - 0.55, 0.5), (q * (w / 2 - 0.4 - leaf / 2), (h - 0.55) / 2 + 0.05, 0), (126, 134, 138), "Metal", shadow=True)
            soft(m, "box", "Уплотнитель", (0.14, h - 0.6, 0.54), (q * (w / 2 - 0.4 - leaf), (h - 0.6) / 2 + 0.05, 0), YELLOW if kind == "wide" else BLACK, SP)
    elif kind == "hatch":                                             # a heavy leaf with a wheel, it lies open against the wall of the corridor
        k = m.model("Люк", T(w - 0.1, 0, 1.1 + 0.36) if s != "e" else T(-w + 0.1, 0, 1.1 + 0.36))
        k.box("Полотно", (w - 1, h - 0.6, 0.55), (0, h / 2 - 0.1, 0), (132, 92, 48), "Metal")
        for y in (1.4, h / 2 - 0.1, h - 1.6):
            soft(k, "box", "Ребро", (w - 1.2, 0.5, 0.2), (0, y, 0.36), (104, 72, 38), "Metal")
        soft(k, "cyl", "Штурвал", 0.2, 2.2, (0, h / 2 + 1.1, 0.5), IRON, "Metal", axis="z")
        soft(k, "cyl", "Ступица", 0.3, 1.5, (0, h / 2 + 1.1, 0.52), (132, 92, 48), "Metal", axis="z")
        for a in (0, 60, 120):
            soft(k, "box", "Спица", (1.8, 0.2, 0.16), T(0, h / 2 + 1.1, 0.72) * RZ(a), IRON, "Metal")
    pw = min(9.4, w + 0.4)
    if r.no:
        plate(m, T(0, h + 1.25, 1.1), r.no, r.title.upper(), pw, mark=RED if tech else YELLOW)
        q = soft(m, "box", "Номер", (2.6, 2.6, 0.06), (-w / 2 - 2.3, 7.4, 0.78), RED if tech else r.line, SP)
        q.sign("Back", [label("%02d" % r.no, 0.06, 0.04, 0.88, 0.92, BLACK if r.line in (YELLOW, ORANGE) and not tech else INK)], glow=0.25)
    if back:
        plate(m, T(0, h + 1.1, -1.1) * RY(180), 0, back, pw * 0.72, 1.3)
    k = soft(m, "box", "Замок", (0.9, 1.3, 0.3), (w / 2 + 1.2, 4.6, 0.86), IRON, "Metal")
    soft(m, "box", "Экран", (0.6, 0.4, 0.08), (w / 2 + 1.2, 4.95, 1.04), (90, 240, 130) if kind != "shutter" else RED, "Neon")
    soft(m, "box", "Клавиши", (0.6, 0.5, 0.08), (w / 2 + 1.2, 4.35, 1.04), (150, 154, 156), SP)


def sill(g, d):
    """the window of the control room: glass, bars, a shelf"""
    id, s, u, w, y0, y1 = d
    r = BY[id]
    m = g.model("Окно_в_холл", T(u, 0, r.z1))
    for y in (y0 - 0.2, y1 + 0.2):
        soft(m, "box", "Рама", (w + 1, 0.6, 2), (0, y, 0), (70, 78, 86), "Metal", shadow=True)
    for i in range(5):
        soft(m, "box", "Стойка", (0.5, y1 - y0, 1.5), (-w / 2 + w * i / 4, (y0 + y1) / 2, 0), (70, 78, 86), "Metal")
    m.box("Стекло", (w, y1 - y0, 0.3), (0, (y0 + y1) / 2, 0), (150, 190, 206), "Glass", t=0.72, refl=0.08)


__all__ = [n for n in dir() if not n.startswith("__")]
