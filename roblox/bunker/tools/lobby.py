"""The lobby of the game: a yard at night, the way into the bunker and the hall with six lifts.

z > 0 is the yard, players start at z = 58 and look along -z at the entrance (z = 0); the hall lies at z from -4 to -118.
"""
import math
import random

from scene import CF, Node, RX, RY, RZ, T, label

CONCRETE, DARK, LIGHTC = (112, 114, 108), (78, 81, 79), (138, 139, 130)
STEEL, IRON, BLACK = (84, 90, 96), (46, 50, 54), (24, 25, 28)
RUST, YELLOW, RED, OLIVE = (120, 72, 42), (226, 170, 28), (255, 48, 36), (66, 78, 54)
WARM, COLD, GREEN = (255, 190, 112), (190, 222, 255), (70, 230, 110)
PAINT = (58, 80, 68)
LIFTS_Z = (-26, -58, -90)
rnd = random.Random(365)


def shade(c, a):
    return tuple(max(0, min(255, v * (1 + a))) for v in c)


def hazard(g, cf, length, width, depth, name="Stripe"):
    """a yellow and black band along Y of the frame, it faces +Z"""
    n = max(1, round(length / width))
    h = length / n
    for i in range(n):
        y = -length / 2 + h * (i + 0.5)
        a, b = (YELLOW, BLACK) if i % 2 == 0 else (BLACK, YELLOW)
        g.wedge(name, (depth, h, width), cf * T(0, y, 0) * RY(90), a, "Metal", solid=False, shadow=False)
        g.wedge(name, (depth, h, width), cf * T(0, y, 0) * RZ(180) * RY(90), b, "Metal", solid=False, shadow=False)


SEG = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg"}


def digits(g, text, cf, h, color, thick, deep=0.5, name="Digit"):
    """numbers of neon tubes, read from +Z"""
    w = h * 0.55
    step = w + thick * 2.2
    for k, ch in enumerate(text):
        x0 = (k - (len(text) - 1) / 2) * step
        place = {"a": (0, h / 2, 1), "g": (0, 0, 1), "d": (0, -h / 2, 1), "b": (w / 2, h / 4, 0), "c": (w / 2, -h / 4, 0), "f": (-w / 2, h / 4, 0), "e": (-w / 2, -h / 4, 0)}
        for s in SEG[ch]:
            x, y, flat = place[s]
            size = (w - thick * 0.7, thick, deep) if flat else (thick, h / 2 - thick * 0.3, deep)
            g.box(name, size, cf * T(x0 + x, y, 0), color, "Neon", solid=False, shadow=False)


# ================================================================ things
def barrel(g, x, z, color, y=0, lying=None, name="Barrel"):
    m = g.model(name, T(x, y, z) * RY(rnd.uniform(0, 360)) if lying is None else T(x, y + 1.35, z) * RY(lying) * RZ(90) * T(0, -2, 0))
    m.cyl("Body", 4, 2.6, (0, 2, 0), color, "Metal")
    for h in (0.12, 1.4, 2.6, 3.88):
        m.cyl("Ring", 0.2, 2.8, (0, h, 0), shade(color, -0.25), "Metal")
    m.cyl("Lid", 0.1, 2.4, (0, 4.0, 0), shade(color, -0.4), "Metal", solid=False)
    m.cyl("Cap", 0.16, 0.5, (0.6, 4.08, 0.2), IRON, "Metal", solid=False)
    return m


def crate(g, x, y, z, s, turn=0, color=(112, 84, 54), name="Crate"):
    m = g.model(name, T(x, y + s / 2, z) * RY(turn))
    m.box("Body", (s - 0.24, s - 0.24, s - 0.24), (0, 0, 0), shade(color, -0.2), "WoodPlanks")
    e = s / 2 - 0.15
    for a in (-e, e):
        for b in (-e, e):
            m.box("Edge", (0.36, s, 0.36), (a, 0, b), color, "Wood", solid=False)
            m.box("Edge", (s - 0.72, 0.34, 0.34), (0, a, b), color, "Wood", solid=False)
            m.box("Edge", (0.34, 0.34, s - 0.72), (b, a, 0), color, "Wood", solid=False)
    return m


def army_box(g, x, y, z, turn=0, size=(4, 1.6, 2), color=OLIVE, text="ПАТРОНЫ"):
    m = g.model("ArmyBox", T(x, y, z) * RY(turn))
    w, h, d = size
    m.box("Body", size, (0, h / 2, 0), color, "Metal")
    m.box("Lid", (w + 0.12, 0.3, d + 0.12), (0, h - 0.2, 0), shade(color, -0.2), "Metal", solid=False)
    for s in (-1, 1):
        m.box("Lock", (0.36, 0.6, 0.12), (s * w * 0.28, h * 0.72, d / 2 + 0.1), IRON, "Metal", solid=False)
    f = m.box("Label", (w * 0.5, h * 0.34, 0.06), (0, h * 0.32, d / 2 + 0.03), shade(color, -0.3), "Metal", solid=False, shadow=False)
    f.sign("Back", [label(text, color=(214, 206, 160))], glow=0)
    return m


def tin(g, x, y, z, color, s=1.0):
    g.cyl("Tin", 0.9 * s, 0.7 * s, (x, y + 0.45 * s, z), (170, 172, 170), "Metal", solid=False, shadow=False)
    g.cyl("Paper", 0.56 * s, 0.73 * s, (x, y + 0.45 * s, z), color, "SmoothPlastic", solid=False, shadow=False)


def shelf(g, at, w=7, fill="tins"):
    """stands with the back to -Z of its frame"""
    m = g.model("Shelf", at)
    for x in (-w / 2, w / 2):
        for z in (-0.95, 0.95):
            m.box("Post", (0.25, 8.6, 0.25), (x, 4.3, z), IRON, "Metal", solid=False)
    m.box("Solid", (w, 8.6, 2), (0, 4.3, 0), (0, 0, 0), "SmoothPlastic", t=1)
    tins = [(196, 60, 44), (62, 116, 72), (214, 164, 48), (70, 96, 150), (150, 90, 54)]
    for i, y in enumerate((0.5, 2.9, 5.3, 7.7)):
        m.box("Board", (w + 0.3, 0.2, 2.2), (0, y, 0), STEEL, "Metal", solid=False)
        x = -w / 2 + 0.7
        while x < w / 2 - 0.5:
            r = rnd.random()
            if r < 0.72 and i < 3 or i == 3 and r < 0.4:
                c = tins[rnd.randrange(5)]
                for z in (-0.45, 0.45):
                    if rnd.random() < 0.85:
                        tin(m, x, y + 0.1, z, c)
                        if i < 3 and rnd.random() < 0.4:
                            tin(m, x, y + 1.0, z, c)
                x += 0.85
            elif r < 0.9 and x < w / 2 - 1.4:
                m.box("Box", (1.5, 1.2, 1.5), T(x + 0.45, y + 0.7, 0) * RY(rnd.uniform(-9, 9)), (138, 108, 70), "Fabric", solid=False)
                x += 1.9
            else:
                x += 0.8
    return m


def bunk(g, at):
    m = g.model("Bunk", at)
    for x in (-3.4, 3.4):
        for z in (-1.5, 1.5):
            m.box("Post", (0.3, 7.4, 0.3), (x, 3.7, z), IRON, "Metal", solid=False)
    for y, c in ((1.6, (84, 92, 74)), (5.2, (70, 78, 92))):
        m.box("Frame", (6.8, 0.3, 3), (0, y, 0), STEEL, "Metal")
        m.box("Mattress", (6.4, 0.55, 2.7), (0, y + 0.42, 0), (150, 146, 130), "Fabric")
        m.box("Blanket", (4.2, 0.24, 2.86), (0.9, y + 0.74, 0), c, "Fabric", solid=False)
        m.box("Pillow", (1.3, 0.4, 2), T(-2.4, y + 0.85, 0) * RZ(4), (190, 186, 172), "Fabric", solid=False)
    for y in (0.9, 2.6, 3.5, 4.4):
        m.rod("Step", (3.4, y, 1.7), (1.9, y, 1.7), 0.16, STEEL, solid=False)
    m.rod("Rail", (1.9, 0, 1.7), (1.9, 6.4, 1.7), 0.16, STEEL, solid=False)
    return m


def poster(g, at, w, h, lines, paper=(190, 176, 136), glow=0.12):
    """hangs on a wall behind it (-Z of its frame)"""
    p = g.box("Poster", (w, h, 0.08), at, paper, "SmoothPlastic", solid=False, shadow=False)
    p.sign("Back", lines, glow=glow)
    return p


def radiation(g, cf, d, deep=0.14):
    """the sign of radiation: black blades on a yellow disk, seen from +Z"""
    g.cyl("Sign", deep, d, cf, YELLOW, "Metal", axis="z", solid=False, shadow=False)
    g.cyl("Dot", deep, d * 0.2, cf * T(0, 0, 0.05), BLACK, "Metal", axis="z", solid=False, shadow=False)
    for a in (0, 120, 240):
        for turn, r, w in ((-19, 0.29, 0.13), (0, 0.29, 0.16), (19, 0.29, 0.13)):
            g.box("Blade", (d * w, d * 0.27, deep), cf * RZ(a + turn) * T(0, d * r, 0.03 + (turn == 0) * 0.01), BLACK, "Metal", solid=False, shadow=False)


def alarm(g, at, name="Alarm"):
    """a red lamp that turns (moved by the client)"""
    m = g.model(name, at)
    m.cyl("Base", 0.5, 1.7, (0, 0.25, 0), IRON, "Metal")
    lamp = m.cyl("Glow", 1.2, 1.1, (0, 1.1, 0), RED, "Neon", solid=False, shadow=False)
    lamp.light("PointLight", RED, 1.6, 20)
    m.cyl("Glass", 1.5, 1.45, (0, 1.2, 0), (255, 90, 80), "Glass", t=0.6, solid=False, shadow=False)
    m.cyl("Top", 0.2, 1.6, (0, 2.0, 0), IRON, "Metal", solid=False)
    return m


def pine(g, x, z, h, tone, y=0):
    m = g.model("Pine", T(x, y, z) * RY(rnd.uniform(0, 90)))
    m.cyl("Trunk", h * 0.4, h * 0.055 + 0.3, (0, h * 0.2, 0), (52, 40, 32), "Wood", solid=False, shadow=False)
    n = 7
    for i in range(n):
        w = h * 0.46 * (1 - i / n) ** 1.15 + 0.5
        m.box("Needles", (w, h * 0.13, w), T(0, h * (0.2 + i * 0.124), 0) * RY(i * 38) * RZ(rnd.uniform(-3, 3)), shade(tone, i * 0.07), "Grass", solid=False, shadow=False)


def dead_tree(g, x, z, h, y=0):
    m = g.model("DeadTree", T(x, y, z) * RY(rnd.uniform(0, 360)))
    bark = (58, 50, 44)
    p, tip = (0, -0.5, 0), (h * 0.05, h * 0.5, 0.2)
    m.rod("Trunk", p, tip, h * 0.075, bark, "Wood")
    top = (h * 0.0, h * 0.82, -h * 0.05)
    m.rod("Trunk", tip, top, h * 0.05, bark, "Wood", solid=False)
    for i in range(6):
        a, k = i * 2.2 + rnd.uniform(-0.4, 0.4), rnd.uniform(0.35, 0.95)
        base = tuple((p if k < 0.5 else tip)[j] + ((tip if k < 0.5 else top)[j] - (p if k < 0.5 else tip)[j]) * ((k * 2) % 1.0001) for j in range(3))
        r = h * rnd.uniform(0.16, 0.28)
        end = (base[0] + math.cos(a) * r, base[1] + r * 0.62, base[2] + math.sin(a) * r)
        m.rod("Branch", base, end, h * 0.024, bark, "Wood", solid=False, shadow=False)
        b = a + rnd.choice((-0.8, 0.8))
        m.rod("Twig", end, (end[0] + math.cos(b) * r * 0.6, end[1] + r * 0.5, end[2] + math.sin(b) * r * 0.6), h * 0.012, bark, "Wood", solid=False, shadow=False)


def lamp_post(g, x, z, side, broken=False, name="LampPost"):
    m = g.model("Flicker" if broken else name, T(x, 0, z) * RY(0 if side > 0 else 180))
    m.box("Foot", (1.8, 0.8, 1.8), (0, 0.4, 0), DARK, "Concrete")
    m.cyl("Pole", 13, 0.55, (0, 7, 0), IRON, "Metal")
    m.rod("Arm", (0, 13.2, 0), (-3.4, 13.9, 0), 0.4, IRON, solid=False)
    m.box("Head", (2.8, 0.5, 1.3), T(-4.2, 14, 0) * RZ(-6), IRON, "Metal", solid=False)
    b = m.box("Glow", (2.3, 0.16, 0.95), T(-4.24, 13.68, 0) * RZ(-6), COLD, "Neon", solid=False, shadow=False)
    b.light("SpotLight", COLD, 3.2, 34, angle=105, shadows=not broken)
    b.light("PointLight", COLD, 0.5, 12)


def sandbags(g, at, n, rows):
    m = g.model("Sandbags", at)
    for r in range(rows):
        for i in range(n - r % 2):
            x = (i - (n - 1) / 2 + (r % 2) * 0.5) * 2.3
            m.box("Bag", (2.24, 0.95, 1.5), T(x, 0.45 + r * 0.86, rnd.uniform(-0.12, 0.12)) * RY(rnd.uniform(-5, 5)) * RZ(rnd.uniform(-3, 3)), shade((124, 112, 82), rnd.uniform(-0.12, 0.08)), "Fabric")


def block(g, x, z, turn, w=8):
    """a concrete road block"""
    m = g.model("RoadBlock", T(x, 0, z) * RY(turn))
    m.box("Foot", (w, 1, 2.6), (0, 0.5, 0), LIGHTC)
    m.wedge("Side", (w, 1, 0.7), T(0, 1.5, 0.95) * RY(180), LIGHTC)
    m.wedge("Side", (w, 1, 0.7), T(0, 1.5, -0.95), LIGHTC)
    m.box("Body", (w, 2.6, 1.2), (0, 2.3, 0), LIGHTC)
    hazard(m, T(0, 2.9, 0.62) * RZ(90), w - 0.6, 0.9, 0.08)


def hedgehog(g, x, z, turn):
    m = g.model("Hedgehog", T(x, 1.75, z) * RY(turn))
    for a in (RZ(45) * RX(20), RZ(-45) * RX(-35), RX(55) * RZ(8)):
        m.box("Beam", (0.6, 5.6, 0.6), a, RUST, "CorrodedMetal")


# ================================================================ the yard
def yard(root):
    g = root.folder("Yard")
    ground = g.folder("Ground")
    ground.box("Earth", (420, 4, 330), (0, -2, 161), (58, 54, 46), "Ground")
    for _ in range(46):
        x, z = rnd.uniform(-84, 84), rnd.uniform(6, 128)
        if abs(x) < 14:
            continue
        ground.cyl("Patch", 0.12, rnd.uniform(9, 24), (x, 0.02 + rnd.random() * 0.03, z), rnd.choice(((60, 60, 46), (52, 50, 42), (66, 60, 50))), rnd.choice(("Grass", "Mud", "Ground")), solid=False, shadow=False)
    road = g.folder("Road")
    road.box("Asphalt", (20, 0.4, 116), (0, 0.0, 61), (52, 53, 55), "Asphalt")
    for s in (-1, 1):
        road.box("Edge", (0.5, 0.06, 116), (s * 9.2, 0.23, 61), (150, 146, 128), "Concrete", solid=False, shadow=False)
        road.box("Curb", (0.9, 0.55, 112), (s * 10.4, 0.2, 63), DARK)
    for z in range(14, 118, 9):
        if rnd.random() < 0.85 and not 48 < z < 68:
            road.box("Line", (0.5, 0.06, 4.4 - rnd.random() * 1.4), (0, 0.23, z), (176, 168, 140), "Concrete", solid=False, shadow=False)
    for x, z, d in ((-4, 71, 6.4), (5.6, 39, 7.6), (-6, 24, 5), (3, 98, 6), (30, 24, 9), (-26, 44, 8)):
        road.cyl("Puddle", 0.08, d, (x, 0.2 if abs(x) < 10 else 0.12, z), (30, 38, 46), "Glass", refl=0.25, solid=False, shadow=False)
        road.cyl("Puddle", 0.08, d * 0.6, (x + d * 0.36, 0.19 if abs(x) < 10 else 0.11, z + d * 0.22), (30, 38, 46), "Glass", refl=0.25, solid=False, shadow=False)
    # where the players start
    pad = g.folder("Start")
    pad.box("Pad", (14, 0.3, 14), (0, 0.12, 58), (72, 76, 76), "DiamondPlate")
    hazard(pad, T(-6.6, 0.3, 58) * RX(-90), 14, 0.8, 0.06)
    hazard(pad, T(6.6, 0.3, 58) * RX(-90), 14, 0.8, 0.06)
    for x in (-3.4, 0, 3.4):
        for z in (55.5, 60):
            pad._part("SpawnLocation", "Spawn", (3, 0.2, 3), T(x, 0.3, z), (80, 80, 80), "SmoothPlastic", t=1, solid=False)

    fence(g)
    forest(g)
    tower(g.folder("Tower"), T(-45, 0, 34))
    van(g.folder("Van"), T(27, 0, 45) * RY(152))
    camp(g.folder("Camp"), -31, 71)
    for x, z, s, bad in ((13.5, 74, 1, False), (-13.5, 52, -1, True), (13.5, 28, 1, False), (-13.5, 92, -1, False)):
        lamp_post(g, x, z, s, bad)
    things = g.folder("Things")
    block(things, -23, 17, 12)
    block(things, 21.5, 17, -14)
    block(things, -32, 20.5, 32)
    sandbags(things, T(33, 0, 13) * RY(-18), 6, 3)
    sandbags(things, T(-38, 0, 17) * RY(14), 5, 3)
    for x, z, a in ((40, 24, 10), (47, 30, 50), (53, 22, 95), (-19, 104, 30), (20, 106, 70), (-54, 62, 15)):
        hedgehog(things, x, z, a)
    for x, z, c in ((22.2, 8.4, RUST), (25.4, 9.4, YELLOW), (24.2, 12, OLIVE), (-29.4, 9.2, OLIVE), (-32.4, 10.4, RUST), (46, 66, RUST), (49, 68, OLIVE)):
        barrel(things, x, z, c)
    barrel(things, 43, 70, YELLOW, lying=35)
    crate(things, -34, 0, 52, 4, 12)
    crate(things, -34.4, 4, 52, 3, 34)
    crate(things, -38.8, 0, 53.4, 3.4, -8)
    army_box(things, 36, 0, 17.6, -12)
    army_box(things, 36.3, 1.6, 17.6, -4, text="ПАЙКИ")
    guide(things, T(-13.4, 0, 31) * RY(28))
    m = things.model("RoadSign", T(13.6, 0, 88) * RY(-14))
    for x in (-2.8, 2.8):
        m.cyl("Pole", 9, 0.35, (x, 4.5, 0), IRON)
    b = m.box("Board", (8, 4, 0.3), (0, 7.2, 0.3), (40, 62, 48), "Metal", solid=False)
    b.sign("Back", [label("БУНКЕР  90 м", 0.05, 0.08, 0.9, 0.4), label("ГОРОД  закрыт", 0.05, 0.52, 0.9, 0.38, (255, 120, 90))], glow=0.25)
    gate(g.folder("Gate"))


def guide(g, at):
    """the board that tells how to play"""
    m = g.model("Guide", at)
    for x in (-4.6, 4.6):
        m.box("Post", (0.6, 9.6, 0.6), (x, 4.8, 0), IRON, "Metal")
    m.box("Back", (10.4, 6.6, 0.4), (0, 6, 0.1), DARK, "Metal")
    b = m.box("Board", (9.8, 6, 0.12), (0, 6, 0.36), (18, 22, 24), "SmoothPlastic", solid=False)
    rows = [label("КАК ИГРАТЬ", 0.05, 0.04, 0.9, 0.2, YELLOW)]
    for i, s in enumerate(("1  Спустись в бункер и зайди в лифт", "2  Выбери, сколько вас и кого пускать", "3  Дождись отправления", "4  Выживи 365 дней")):
        rows.append(label(s, 0.07, 0.28 + i * 0.17, 0.86, 0.14, (232, 236, 230), "body", "Left"))
    b.sign("Back", rows, glow=1)
    m.box("Lamp", (8, 0.2, 0.5), (0, 9.7, 0.9), WARM, "Neon", solid=False, shadow=False).light("SpotLight", WARM, 1.5, 14, angle=120)
    m.box("Roof", (10.6, 0.3, 1.8), (0, 9.95, 0.5), IRON, "Metal", solid=False)


def fence(g):
    f = g.folder("Fence")
    def run(a, b):
        n = max(1, round(math.dist(a, b) / 9))
        turn = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
        for i in range(n + 1):
            x, z = a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n
            f.box("Post", (0.6, 10, 0.6), T(x, 5, z) * RY(turn), IRON, "Metal", solid=False)
            f.rod("Bend", (x, 9.9, z), T(x, 11.6, z).point(RY(turn).point((0, 0, 1.2 if a[0] == b[0] and a[0] > 0 or a[1] == b[1] else -1.2))), 0.3, IRON, solid=False, shadow=False)
            if i < n:
                cx, cz, w = x + (b[0] - a[0]) / n / 2, z + (b[1] - a[1]) / n / 2, math.dist(a, b) / n
                p = f.model("Net", T(cx, 0, cz) * RY(turn))
                for k in range(1, 9):
                    p.box("Wire", (0.09, 8.4, 0.09), T(-w / 2 + w * k / 9, 5, 0) * RZ(0), (92, 98, 100), "Metal", solid=False, shadow=False)
                for y in (0.9, 3, 5, 7, 9.2):
                    p.box("Wire", (w, 0.1, 0.1), (0, y, 0), (92, 98, 100), "Metal", solid=False, shadow=False)
                if rnd.random() < 0.3:
                    s = p.box("Plate", (3, 2.2, 0.12), T(0, 6, 0.14 if a[0] >= 0 and a[0] != b[0] else 0.14) * RZ(rnd.uniform(-5, 5)), YELLOW, "Metal", solid=False, shadow=False)
                    for face in ("Back", "Front"):
                        s.sign(face, [label("ОПАСНО", 0.05, 0.08, 0.9, 0.46, BLACK), label("РАДИАЦИЯ", 0.05, 0.56, 0.9, 0.34, BLACK)], glow=0.15)
    run((-68, 8), (-68, 116))
    run((68, 8), (68, 116))
    run((-68, 116), (-14, 116))
    run((14, 116), (68, 116))
    # nobody leaves the yard
    w = g.folder("Walls")
    for size, at in (((2, 60, 124), (-69.5, 30, 60)), ((2, 60, 124), (69.5, 30, 60)), ((142, 60, 2), (0, 30, 117.6))):
        w.box("Wall", size, at, (0, 0, 0), "SmoothPlastic", t=1)


def gate(g):
    for s in (-1, 1):
        g.box("Pillar", (3.4, 14, 3.4), (s * 13, 7, 116), CONCRETE)
        g.box("Cap", (4, 0.8, 4), (s * 13, 14.4, 116), DARK)
        alarm(g, T(s * 13, 14.8, 116))
        leaf = g.model("Leaf", T(s * 5.8, 0, 115.6))
        leaf.box("Sheet", (11, 9.6, 0.4), (0, 5.4, 0), (74, 78, 72), "CorrodedMetal")
        for x in (-5.3, 0, 5.3):
            leaf.box("Bar", (0.6, 10.4, 0.8), (x, 5.4, 0), IRON, "Metal")
        for y in (0.6, 5.4, 10.4):
            leaf.box("Bar", (11.2, 0.6, 0.9), (0, y, 0), IRON, "Metal")
    b = g.box("Board", (15, 4.4, 0.3), (0, 7.6, 114.6), (150, 30, 26), "Metal", solid=False)
    b.sign("Front", [label("КАРАНТИН", 0.04, 0.05, 0.92, 0.52), label("ВЫХОДА НЕТ", 0.04, 0.58, 0.92, 0.36, (255, 220, 120))], glow=0.35)
    g.rod("Chain", (-5, 5, 114.8), (5, 4.4, 114.8), 0.34, (130, 132, 130), solid=False)


def forest(g):
    f = g.folder("Forest")
    tones = ((26, 38, 32), (30, 44, 36), (22, 34, 30))
    spots = []
    tries = 0
    while len(spots) < 104 and tries < 9000:
        tries += 1
        x, z = rnd.uniform(-150, 150), rnd.uniform(4, 180)
        if abs(x) < 74 and z < 121 or abs(x) < 9 and z < 165:
            continue
        if all((x - a) ** 2 + (z - b) ** 2 > 74 for a, b in spots):
            spots.append((x, z))
            far = max(abs(x) - 68, z - 116)
            if rnd.random() < 0.2:
                dead_tree(f, x, z, rnd.uniform(15, 24))
            else:
                pine(f, x, z, rnd.uniform(18, 26) + far * 0.18, rnd.choice(tones))
    for x, z, h in ((-58, 46, 17), (57, 84, 19), (-54, 98, 16), (60, 40, 14), (38, 100, 18), (-62, 20, 15)):
        dead_tree(f, x, z, h)
    for _ in range(26):
        x, z = rnd.uniform(-64, 64), rnd.uniform(18, 112)
        if abs(x) > 16:
            s = rnd.uniform(0.8, 2.6)
            f.box("Stone", (s * 1.4, s, s), T(x, s * 0.25, z) * RY(rnd.uniform(0, 360)) * RZ(rnd.uniform(-20, 20)), shade((86, 88, 86), rnd.uniform(-0.2, 0.1)), "Slate", solid=s > 1.6, shadow=False)
    for _ in range(90):                                                # dry grass
        x, z = rnd.uniform(-66, 66), rnd.uniform(6, 114)
        if abs(x) > 12:
            for k in range(3):
                f.box("Grass", (0.14, rnd.uniform(1, 2.2), 0.14), T(x + rnd.uniform(-0.6, 0.6), 0.7, z + rnd.uniform(-0.6, 0.6)) * RZ(rnd.uniform(-24, 24)) * RX(rnd.uniform(-24, 24)), (104, 96, 62), "Grass", solid=False, shadow=False)


def tower(g, at):
    g.at = g.at * at
    legs = [(-4, -4), (4, -4), (4, 4), (-4, 4)]
    wood = (86, 70, 54)
    for x, z in legs:
        g.rod("Leg", (x * 1.25, 0, z * 1.25), (x, 20, z), 0.9, wood, "Wood", square=True)
        g.box("Foot", (2.2, 0.8, 2.2), (x * 1.25, 0.3, z * 1.25), DARK)
    for i in range(4):
        a, b = legs[i], legs[(i + 1) % 4]
        for y0, y1 in ((1, 9.6), (10.4, 18.6)):
            k0, k1 = 1.25 - 0.25 * y0 / 20, 1.25 - 0.25 * y1 / 20
            g.rod("Brace", (a[0] * k0, y0, a[1] * k0), (b[0] * k1, y1, b[1] * k1), 0.42, shade(wood, -0.2), "Wood", square=True, solid=False)
            g.rod("Belt", (a[0] * k1, y1 + 0.3, a[1] * k1), (b[0] * k1, y1 + 0.3, b[1] * k1), 0.5, wood, "Wood", square=True, solid=False)
    g.box("Floor", (11, 0.6, 11), (0, 20.2, 0), shade(wood, -0.1), "WoodPlanks")
    for i in range(4):
        side = g.model("Rail", RY(i * 90))
        for k in range(6):
            side.box("Plank", (1.72, 3, 0.25), (-4.5 + k * 1.8, 22, 5.3), shade(wood, rnd.uniform(-0.2, 0.05)), "WoodPlanks")
        side.box("Top", (11, 0.3, 0.6), (0, 23.6, 5.3), wood, "Wood")
        side.box("Pole", (0.6, 8, 0.6), (5, 24.4, 5), wood, "Wood")
        side.wedge("Roof", (12.4, 2.6, 6.4), T(0, 29.6, 3.15) * RY(180), (66, 60, 56), "CorrodedMetal", solid=False)
    for y in range(1, 21):
        g.box("Rung", (2, 0.2, 0.2), (0, y - 0.13, 5.6 - 0.02 * y), wood, "Wood", solid=False, shadow=False)
    for x in (-1.1, 1.1):
        g.rod("Ladder", (x, 0, 5.75), (x, 23.4, 5.4), 0.26, wood, "Wood", square=True, solid=False)
    # the searchlight: the client turns the model Search around its part Axis
    s = g.model("Search", T(3.2, 24.8, -4.2) * RY(-120) * RX(-26))
    s.box("Axis", (0.6, 0.6, 0.6), (0, 0, 0), IRON, "Metal", solid=False)
    s.cyl("Case", 2.6, 2.8, (0, 0, 0), IRON, "Metal", axis="z", solid=False)
    s.cyl("Rim", 0.4, 3.2, (0, 0, -1.4), STEEL, "Metal", axis="z", solid=False)
    s.cyl("Glow", 0.2, 2.6, (0, 0, -1.55), (240, 248, 255), "Neon", axis="z", solid=False, shadow=False)
    src = s.box("Source", (1, 1, 0.2), (0, 0, -1.8), (255, 255, 255), "SmoothPlastic", t=1, solid=False)
    src.light("SpotLight", (226, 240, 255), 7, 60, angle=26, face="Front")
    for i in range(3):                                                # a soft beam
        s.cyl("Beam", 74, 2.2 + i * 1.5, (0, 0, -38.7), (214, 232, 255), "Neon", axis="z", t=0.98, solid=False, shadow=False)
    g.box("Stand", (0.5, 1.6, 0.5), (3.2, 23.8, -4.2), IRON, "Metal", solid=False)


def van(g, at):
    """an old van; its nose looks along -Z of its frame"""
    g.at = g.at * at
    body, low = (132, 140, 128), (64, 82, 70)
    glass = (34, 46, 54)
    g.box("Frame", (6.6, 0.6, 16), (0, 1.5, 0), BLACK, "Metal")
    g.box("Low", (7.6, 2.4, 13.2), (0, 3, 1.6), low, "CorrodedMetal")
    g.box("Nose", (7.4, 2.7, 3.2), (0, 2.95, -6.6), low, "CorrodedMetal")
    g.wedge("Hood", (7.2, 0.9, 3.1), (0, 4.7, -6.6), body, "Metal")
    g.box("Belt", (7.72, 0.24, 13.28), (0, 4.25, 1.6), (196, 190, 170), "Metal", solid=False)
    g.box("Roof", (7.3, 0.5, 11.9), (0, 8.35, 2.2), body, "Metal")
    g.wedge("Front", (7.1, 3.8, 1.5), (0, 6.2, -4.4), glass, "Glass", refl=0.1)
    g.box("RoofEdge", (7.2, 0.36, 0.9), (0, 8.1, -3.9), body, "Metal", solid=False)
    for s in (-1, 1):
        g.rod("Pillar", (s * 3.5, 4.4, -5.1), (s * 3.5, 8.2, -3.7), 0.36, body, square=True, solid=False)
        g.box("Upper", (0.3, 0.7, 11.8), (s * 3.55, 7.8, 2.2), body, "Metal")
        for z, w in ((-3.55, 0.4), (-0.6, 0.5), (3.6, 0.5), (7.9, 0.6)):
            g.box("Pillar", (0.32, 3.8, w), (s * 3.55, 6.2, z), body, "Metal")
        g.box("Window", (0.14, 3, 2.5), (s * 3.5, 5.9, -2.1), glass, "Glass", refl=0.1)
        g.cyl("Ring", 0.16, 1.55, (s * 2.5, 3.5, -8.22), STEEL, axis="z", solid=False)
        g.box("Tail", (0.7, 1.1, 0.16), (s * 3.2, 3.6, 8.26), (150, 24, 20), "Glass", solid=False)
        for z in (-5, 4.8):
            flat = s < 0 and z > 0
            g.cyl("Tyre", 1.1, 2.9, (s * 3.35, 1.15 if flat else 1.42, z), (28, 28, 30), "Fabric", axis="x")
            g.cyl("Disk", 1.16, 1.5, (s * 3.35, 1.15 if flat else 1.42, z), (130, 128, 120), "CorrodedMetal", axis="x", solid=False)
            g.box("Arch", (0.24, 0.4, 3.5), (s * 3.86, 3.1, z), shade(low, -0.3), "Metal", solid=False)
    good = g.model("Flicker")
    lamp = good.cyl("Glow", 0.24, 1.25, (2.5, 3.5, -8.28), (255, 226, 170), "Neon", axis="z", solid=False, shadow=False)
    src = good.box("Source", (0.8, 0.8, 0.2), (2.5, 3.5, -8.5), (255, 255, 255), "SmoothPlastic", t=1, solid=False)
    src.light("SpotLight", (255, 222, 160), 3.5, 34, angle=62, face="Front")
    lamp.light("PointLight", (255, 222, 160), 0.7, 9)
    g.cyl("Dead", 0.2, 1.25, (-2.5, 3.5, -8.26), (92, 94, 92), "Glass", axis="z", solid=False)
    g.box("Panel", (0.28, 3.1, 3.7), (-3.5, 5.9, 5.75), body, "CorrodedMetal")
    g.box("Panel", (0.28, 3.1, 3.7), (3.5, 5.9, 5.75), body, "Metal")
    g.box("Panel", (0.28, 3.1, 3.7), (3.5, 5.9, 1.5), body, "CorrodedMetal")
    g.box("Door", (0.3, 5.4, 3.9), (-4.02, 5.2, 5.4), shade(body, -0.1), "CorrodedMetal")       # slid open
    g.box("Handle", (0.2, 0.2, 0.9), (-4.24, 5, 4), IRON, "Metal", solid=False)
    g.box("BackDoors", (7.1, 3.6, 0.26), (0, 6.1, 8.14), body, "Metal")
    g.box("Gap", (0.14, 5.6, 0.1), (0, 5.1, 8.3), BLACK, "Metal", solid=False)
    for s in (-1, 1):
        g.box("Glass", (2.3, 1.7, 0.1), (s * 1.75, 6.5, 8.3), glass, "Glass", solid=False)
    g.box("Bumper", (8, 0.8, 0.6), (0, 1.9, -8.5), IRON, "Metal")
    g.box("Bumper", (8, 0.8, 0.6), (0, 1.9, 8.5), IRON, "Metal")
    g.box("Grille", (3.2, 1.2, 0.14), (0, 3.4, -8.24), BLACK, "Metal", solid=False)
    for k in range(5):
        g.box("Slat", (3, 0.1, 0.1), (0, 2.95 + k * 0.23, -8.34), STEEL, "Metal", solid=False, shadow=False)
    n = g.box("Plate", (1.9, 0.6, 0.1), (0, 1.9, -8.84), (220, 220, 210), "Metal", solid=False)
    n.sign("Front", [label("Б 365 УН", color=BLACK)], glow=0.1)
    inside = g.box("InsideLamp", (1.6, 0.14, 0.5), (0, 8.04, 1.5), WARM, "Neon", solid=False, shadow=False)
    inside.light("PointLight", WARM, 1.3, 13)
    g.box("InnerFloor", (7, 0.14, 11), (0, 4.28, 2.4), (70, 60, 48), "WoodPlanks", solid=False)
    # things on the roof: a rack, bags, a spare wheel
    for x in (-3.3, 3.3):
        g.box("Rack", (0.2, 0.2, 10.4), (x, 9.3, 2.4), IRON, "Metal", solid=False)
        for z in (-2.4, 0.8, 4, 7.2):
            g.box("Rack", (0.2, 0.8, 0.2), (x, 8.9, z), IRON, "Metal", solid=False)
    for z in (-2.4, 0.8, 4, 7.2):
        g.box("Rack", (6.8, 0.16, 0.2), (0, 8.9, z), IRON, "Metal", solid=False)
    crate(g, -1.4, 9, 5.4, 2.4, 6)
    g.box("Bag", (3.4, 1.7, 2.4), T(1.3, 9.8, 2.2) * RY(12), (92, 84, 58), "Fabric", solid=False)
    g.box("Bag", (2.6, 1.3, 3), T(-1.5, 9.6, 1.5) * RY(-8), (74, 86, 96), "Fabric", solid=False)
    g.cyl("Spare", 1, 2.8, (1.2, 9.5, 5.6), (28, 28, 30), "Fabric", solid=False)
    g.cyl("SpareDisk", 1.06, 1.4, (1.2, 9.5, 5.6), (130, 128, 120), "CorrodedMetal", solid=False)
    for a, b in (((-3.9, 3, -1), 2.2), ((3.9, 2.8, 3), 2.8)):
        g.box("Rust", (0.06, 1.2, b), a, RUST, "CorrodedMetal", solid=False, shadow=False)


def camp(g, x, z):
    g.at = g.at * T(x, 0, z)
    for i in range(10):
        a = i * math.pi / 5
        g.box("Stone", (1.1, 0.9, 0.8), T(math.cos(a) * 2.2, 0.3, math.sin(a) * 2.2) * RY(-math.degrees(a)), shade((92, 92, 90), rnd.uniform(-0.2, 0.1)), "Slate")
    g.cyl("Ash", 0.2, 3.8, (0, 0.12, 0), (34, 32, 32), "Sand", solid=False)
    for i in range(5):
        a = i * 1.256
        g.rod("Log", (math.cos(a) * 1.7, 0.3, math.sin(a) * 1.7), (math.cos(a) * -0.2, 1.7, math.sin(a) * -0.2), 0.42, (60, 42, 32), "Wood", solid=False)
    fire = g.model("Fire")
    for i, (d, h, c) in enumerate(((1.5, 1.6, (255, 96, 24)), (1.0, 2.4, (255, 150, 40)), (0.5, 3, (255, 216, 110)))):
        fire.box("Flame", (d, h, d), T(0, 0.3 + h / 2, 0) * RY(20 + i * 30), c, "Neon", t=0.25, solid=False, shadow=False)
    heart = fire.box("Heart", (1.4, 0.3, 1.4), (0, 0.5, 0), (255, 90, 30), "Neon", solid=False, shadow=False)
    heart.light("PointLight", (255, 140, 60), 5, 38, shadows=True)
    for px, pz, a in ((-6, 1, 80), (1, 6.4, -10), (5.6, -3.4, 62)):
        g.cyl("Seat", 6, 1.5, T(px, 0.7, pz) * RY(a), (78, 58, 42), "Wood", axis="x")
    tent = g.model("Tent", T(-13, 0, -8) * RY(-55))
    for s in (-1, 1):
        tent.box("Side", (0.25, 8.2, 11), T(s * 2.75, 3, 0) * RZ(s * 42), (74, 84, 58), "Fabric")
    tent.rod("Ridge", (0, 5.95, -5.8), (0, 5.95, 5.8), 0.3, (90, 72, 54), "Wood", solid=False)
    for zz in (-5.4, 5.4):
        tent.rod("Pole", (0, 0, zz), (0, 6, zz), 0.3, (90, 72, 54), "Wood", solid=False)
    tent.box("Mat", (6, 0.3, 9), (0, 0.2, 0), (92, 78, 60), "Fabric", solid=False)
    tent.box("Bed", (2.2, 0.6, 6), (-1.3, 0.6, 0), (60, 72, 96), "Fabric", solid=False)
    army_box(g, 7.4, 0, 5, 30, text="ПАЙКИ")
    crate(g, -9, 0, 6, 2.6, 24)
    lantern = g.model("Lantern", T(-9, 2.6, 6))
    lantern.cyl("Base", 0.3, 0.9, (0, 0.15, 0), IRON)
    lantern.cyl("Glow", 0.8, 0.6, (0, 0.7, 0), WARM, "Neon", solid=False, shadow=False).light("PointLight", WARM, 0.9, 10)
    lantern.cyl("Top", 0.25, 0.9, (0, 1.2, 0), IRON, solid=False)


# ================================================================ the entrance
def rocks(root):
    g = root.folder("Hill")
    def rock(x, y, z, w, h, d):
        g.box("Rock", (w, h, d), T(x, y, z) * RY(rnd.uniform(-14, 14)) * RZ(rnd.uniform(-5, 5)) * RX(rnd.uniform(-4, 4)), shade((72, 74, 74), rnd.uniform(-0.2, 0.14)), "Slate")
    # at the sides the rock goes down to the ground, over the hall it lies on the roof
    for s in (-1, 1):
        for i in range(6):
            x = 41 + i * 10.5
            rock(s * x, 9, -7 - i * 0.6 + rnd.uniform(-1.5, 1), 14, 26, 15)
            rock(s * (x + 3), 23, -14, 15, 18, 16)
            rock(s * (x - 1), 35, -23, 16, 18, 18)
        rock(s * 37, 24, -8.5, 10, 20, 8)
        rock(s * 66, 5, -1, 12, 14, 10)
        rock(s * 52, 3.4, 1.4, 9, 9, 7)
        rock(s * 40, 2, 4.4, 5, 6, 5)
    for i in range(7):
        x = (i - 3) * 13
        rock(x, 35, -12 - abs(i - 3) * 0.6, 16, 13, 13)
        rock(x + 5, 44, -23, 17, 16, 17)
        rock(x - 4, 53, -36, 19, 18, 20)
    for i in range(11):
        x = (i - 5) * 15
        rock(x, 46 + rnd.uniform(-3, 6) - abs(x) * 0.12, -44, 21, 22, 22)
    tones = ((26, 38, 32), (30, 44, 36), (22, 34, 30))
    for x, y, z, h in ((-60, 42, -22, 19), (-44, 43, -24, 23), (-30, 50, -24, 16), (30, 51, -25, 20), (50, 43, -23, 22), (66, 42, -22, 18), (-82, 41, -22, 21), (84, 42, -22, 19), (-14, 61, -36, 18), (4, 61, -37, 24), (20, 60, -36, 19), (-52, 30, -13, 13), (57, 30, -13, 14), (-72, 30, -14, 15), (76, 30, -14, 14)):
        pine(g, x, z, h, rnd.choice(tones), y)
    mast = g.model("Mast", T(38, 50, -30))
    for i in range(6):
        for a in range(3):
            k0, k1 = 2.4 - i * 0.34, 2.4 - (i + 1) * 0.34
            p = lambda k, a, y: (math.cos(a * 2.094) * k, y, math.sin(a * 2.094) * k)
            mast.rod("Leg", p(k0, a, i * 6), p(k1, a, i * 6 + 6), 0.34, (150, 60, 50) if i % 2 else (190, 190, 186), solid=False, shadow=False)
            mast.rod("Cross", p(k0, a, i * 6), p(k1, a + 1, i * 6 + 6), 0.18, IRON, solid=False, shadow=False)
    mast.rod("Tip", (0, 36, 0), (0, 41, 0), 0.24, IRON, solid=False, shadow=False)
    mast.ball("Blink", 1.5, (0, 41.4, 0), RED, "Neon", solid=False, shadow=False).light("PointLight", RED, 2, 26)


def entrance(root):
    g = root.folder("Entrance")
    # the front wall with an opening 24 x 17
    for s in (-1, 1):
        g.box("Wall", (22, 26, 4), (s * 23, 13, -2), CONCRETE)
        g.box("Pylon", (6, 27, 9), (s * 30, 13.5, 3.5), DARK)
        g.box("PylonCap", (7, 1.4, 10), (s * 30, 27.7, 3.5), CONCRETE)
        g.box("PylonFoot", (7, 2.4, 10), (s * 30, 1.2, 3.5), CONCRETE)
        hazard(g, T(s * 30, 9, 8.08), 13, 2, 0.16)
        alarm(g, T(s * 30, 28.4, 4.5))
        g.wedge("Wing", (3, 12, 12), T(s * 34.4, 6, 8) * RY(180), CONCRETE)
        sp = g.box("Flood", (2.4, 1.2, 1), T(s * 26.4, 19.2, 5) * RX(0), IRON, "Metal", solid=False)
        fl = g.box("FloodGlow", (2, 0.2, 0.8), (s * 26.4, 18.5, 5), WARM, "Neon", solid=False, shadow=False)
        fl.light("SpotLight", WARM, 3, 30, angle=95, shadows=True)
        radiation(g, T(s * 18.6, 9.4, 3.05), 6)
        # the big doors, open
        d = g.model("BlastDoor", T(s * 18.6, 0, 1.6))
        d.box("Leaf", (12.8, 17.4, 2.2), (0, 8.9, 0), (74, 82, 80), "Metal")
        for y in (0.9, 5, 13.6, 16.9):
            d.box("Rib", (12.9, 0.9, 0.5), (0, y, 1.2), IRON, "Metal", solid=False)
        for x in (-6, 6):
            d.box("Rib", (0.9, 17.3, 0.56), (x, 8.9, 1.2), IRON, "Metal", solid=False)
        for x in (-6, 0, 6):
            for y in (0.9, 5, 13.6, 17):
                d.cyl("Bolt", 0.2, 0.5, (x, y, 1.54), STEEL, axis="z", solid=False, shadow=False)
        hazard(d, T(-s * 6.44, 8.9, 0) * RY(-90 * s), 17.4, 2.1, 0.12)
    g.box("Lintel", (54, 9, 4), (0, 22.5, -2), CONCRETE)
    g.box("Beam", (54, 7, 7), (0, 23.6, 3.4), DARK)
    g.box("BeamCap", (54, 1, 8), (0, 27.6, 3.4), CONCRETE)
    g.box("Rail", (50, 0.8, 1), (0, 18.4, 2.6), IRON, "Metal", solid=False)
    g.box("Threshold", (24, 0.3, 9), (0, 0.13, -0.2), (70, 74, 76), "DiamondPlate")
    hazard(g, T(0, 0.27, 3.6) * RX(-90) * RZ(90), 24, 1.2, 0.08)
    b = g.box("Name", (30, 5.4, 0.4), (0, 23.6, 7.1), (30, 34, 34), "Metal", solid=False)
    b.sign("Back", [label("БУНКЕР", 0.02, 0.0, 0.96, 1, (240, 236, 220))], glow=0.75)
    for x in (-15.2, 15.2):
        g.box("NameEdge", (0.5, 5.8, 0.6), (x, 23.6, 7.1), YELLOW, "Metal", solid=False)
    for x in (-12, 0, 12):
        g.rod("LampArm", (x, 27.8, 7), (x, 28.2, 9.6), 0.24, IRON, solid=False, shadow=False)
        g.box("NameLamp", (2.2, 0.4, 0.8), (x, 28.1, 9.8), IRON, "Metal", solid=False, shadow=False)
    big = g.model("Big365", T(0, 34.6, 5.4))
    digits(big, "365", CF(), 8, RED, 1.05, 0.7)
    big.box("Heart", (1, 1, 1), (0, 0, 1.6), RED, "SmoothPlastic", t=1, solid=False).light("PointLight", RED, 2.6, 34)
    for x in (-7.6, -1.4, 1.4, 7.6):
        big.rod("Prop", (x, -6.6, -0.5), (x, 4, -0.9), 0.3, IRON, solid=False)
    for y in (-3.2, 3.2):
        big.rod("Prop", (-9, y, -0.75), (9, y, -0.75), 0.3, IRON, solid=False)
    for s in (-1, 1):                                                # lamps on the ground light the front
        m = g.model("GroundFlood", T(s * 13.6, 0, 11) * RY(s * 10))
        m.box("Foot", (2.6, 0.5, 1.6), (0, 0.3, 0), IRON, "Metal")
        m.box("Case", (2.4, 1.5, 0.8), T(0, 1.3, 0) * RX(48), IRON, "Metal", solid=False)
        m.box("Glow", (2.1, 1.2, 0.1), T(0, 1.3, 0) * RX(48) * T(0, 0, -0.45), WARM, "Neon", solid=False, shadow=False).light("SpotLight", WARM, 3.4, 44, angle=88, face="Front")
    # the ceiling of the short passage
    g.box("PassageLamp", (10, 0.3, 1), (0, 17.0, 1.4), WARM, "Neon", solid=False, shadow=False).light("SpotLight", WARM, 2, 26, angle=120)


# ================================================================ the hall
def lift(root, n, side, z):
    """walk along -Z of the frame to go in; the frame stands on the floor in the middle of the doorway"""
    m = root.model("Lift%d" % n, T(side * 30, 0, z) * RY(-90 * side))
    # the frame of the doors
    for s in (-1, 1):
        m.box("Post", (1.6, 14.4, 1.6), (s * 7.9, 7.2, 0.1), IRON, "Metal")
        hazard(m, T(s * 7.9, 6.6, 0.96), 13, 1.3, 0.14)
        m.box("Jamb", (0.4, 13, 0.5), (s * 7.1, 6.5, -0.95), STEEL, "Metal")
    m.box("Header", (17.4, 1.2, 1.7), (0, 13.6, 0.1), IRON, "Metal")
    m.box("Lamp", (13, 0.36, 0.3), (0, 12.86, 0.86), GREEN, "Neon", solid=False, shadow=False).light("SurfaceLight", GREEN, 1.4, 14, angle=100, face="Back")
    m.box("Case", (16.4, 4.2, 1), (0, 16.4, 2.2), IRON, "Metal")
    for s in (-1, 1):
        m.rod("Bracket", (s * 7, 14, 0.6), (s * 7, 15, 1.9), 0.4, STEEL, square=True, solid=False)
    m.box("CaseTop", (16.8, 0.3, 1.2), (0, 18.6, 2.2), STEEL, "Metal", solid=False)
    s = m.box("Screen", (15.6, 3.6, 0.16), (0, 16.4, 2.76), (8, 14, 14), "SmoothPlastic", solid=False, shadow=False)
    s.sign("Back", [
        label(str(n), 0.012, 0.06, 0.165, 0.88, (20, 22, 24), name="Number", back=YELLOW),
        label("СВОБОДНО", 0.2, 0.08, 0.52, 0.46, GREEN, name="Title", align="Left"),
        label("Зайди внутрь", 0.2, 0.56, 0.52, 0.34, (200, 208, 204), "body", "Left", "Line"),
        label("0/6", 0.73, 0.08, 0.25, 0.84, (236, 240, 236), name="Count"),
    ], glow=1, back=(8, 14, 14))
    # the doors, open: the client closes them
    for s in (-1, 1):
        d = m.model("DoorL" if s < 0 else "DoorR", T(s * 10.4, 0, -1.6))
        d.box("Leaf", (6.9, 12.9, 0.5), (0, 6.5, 0), (92, 98, 100), "Metal", solid=False)
        for y in (3.6, 9.8):
            d.box("Rib", (6.8, 0.5, 0.14), (0, y, 0.3), IRON, "Metal", solid=False, shadow=False)
        hazard(d, T(0, 1.4, 0.28) * RZ(90), 6.8, 1.3, 0.12)
        d.box("Slit", (1.4, 3.4, 0.12), (-s * 1.6, 7, 0.28), (30, 40, 44), "Glass", solid=False, shadow=False)
    # the cabin
    metal = (104, 110, 110)
    m.box("Floor", (14.4, 0.5, 13.9), (0, -0.16, -9.25), (88, 92, 94), "DiamondPlate")
    m.box("Sill", (14.2, 0.3, 2.3), (0, -0.05, -1.1), STEEL, "DiamondPlate")
    m.box("Ceiling", (14.4, 0.6, 13.9), (0, 12.9, -9.25), IRON, "Metal")
    m.box("Front", (14.44, 1.8, 0.8), (0, 13.92, -1.7), IRON, "Metal")
    m.box("BackWall", (14.4, 12.8, 0.6), (0, 6.3, -16.3), metal, "Metal")
    for s in (-1, 1):
        m.box("SideWall", (0.6, 12.8, 14), (s * 7.3, 6.3, -9.2), metal, "Metal")
        for k in range(3):
            m.box("Panel", (0.14, 6.4, 3.9), (s * 6.95, 8.6, -4.7 - k * 4.5), shade(PAINT, 0.12), "Metal", solid=False, shadow=False)
            m.box("Kick", (0.16, 2.2, 3.9), (s * 6.95, 1.5, -4.7 - k * 4.5), IRON, "DiamondPlate", solid=False, shadow=False)
        m.rod("Rail", (s * 6.4, 4, -3.4), (s * 6.4, 4, -15.4), 0.28, YELLOW, solid=False)
        for k in range(3):
            m.rod("RailArm", (s * 6.4, 4, -4 - k * 5.4), (s * 7, 4, -4 - k * 5.4), 0.2, IRON, solid=False, shadow=False)
        m.box("Strip", (0.2, 11.6, 0.3), (s * 6.9, 6.2, -15.8), WARM, "Neon", solid=False, shadow=False)
        m.box("PanelB", (6.2, 6.4, 0.14), (s * 3.3, 8.6, -15.95), shade(PAINT, 0.12), "Metal", solid=False, shadow=False)
        m.box("KickB", (6.2, 2.2, 0.16), (s * 3.3, 1.5, -15.95), IRON, "DiamondPlate", solid=False, shadow=False)
    lamp = m.box("CabinLamp", (7, 0.24, 7), (0, 12.52, -9.4), (255, 224, 176), "Neon", solid=False, shadow=False)
    lamp.light("PointLight", (255, 214, 160), 2.4, 24, shadows=False)
    for k in range(3):
        m.box("LampBar", (7.6, 0.3, 0.3), (0, 12.42, -7 - k * 2.4), IRON, "Metal", solid=False, shadow=False)
    p = m.model("Buttons", T(6.75, 5.6, -3.2) * RY(-90))
    p.box("Case", (1.5, 3, 0.3), (0, 0, 0), STEEL, "Metal", solid=False)
    for k in range(3):
        p.cyl("Button", 0.2, 0.5, (0, 0.8 - k * 0.8, 0.2), (GREEN, YELLOW, RED)[k], "Neon", axis="z", solid=False, shadow=False)
    d = m.box("Depth", (7.6, 2.6, 0.16), (0, 8.8, -15.84), (12, 16, 16), "SmoothPlastic", solid=False, shadow=False)
    d.sign("Back", [label("ГЛУБИНА", 0.04, 0.08, 0.92, 0.3, (170, 178, 172), "body"), label("0 м", 0.04, 0.38, 0.92, 0.58, YELLOW, name="Depth")], glow=1)
    # used by the scripts
    m.box("Zone", (13.4, 11, 12.8), (0, 5.8, -9.3), (0, 255, 0), "SmoothPlastic", t=1, solid=False)
    m.box("Block", (14.2, 13, 0.8), (0, 6.5, -1.6), (255, 0, 0), "SmoothPlastic", t=1, solid=False)
    m.box("Exit", (4, 1, 4), T(0, 3, 6.5), (0, 0, 255), "SmoothPlastic", t=1, solid=False)
    f = m.box("FloorMark", (9, 0.06, 5), (0, 0.12, 6), (64, 67, 66), "Concrete", solid=False, shadow=False)
    f.sign("Top", [label("▲", 0.36, 0.0, 0.28, 0.3, YELLOW), label("ЛИФТ %d" % n, 0.05, 0.3, 0.9, 0.68, YELLOW)], glow=0.25)


def hall(root):
    g = root.folder("Hall")
    shell = g.folder("Shell")
    z0, z1 = -4, -118
    mid, length = (z0 + z1) / 2, z0 - z1
    shell.box("Base", (60.4, 2, length + 1), (0, -1.02, mid), (64, 67, 66))
    shell.box("Path", (13, 0.2, length), (0, 0.0, mid), (82, 86, 88), "DiamondPlate")
    for s in (-1, 1):
        shell.box("PathEdge", (0.7, 0.24, length), (s * 6.9, 0.0, mid), YELLOW, "Metal", solid=False, shadow=False)
        for i in range(14):
            for k in range(3):
                shell.box("Tile", (7.36, 0.12, 7.9), (s * (11.15 + k * 7.6), 0.0, z0 - 4.1 - i * 8.14), shade((104, 106, 100), rnd.uniform(-0.13, 0.08)), "Concrete", shadow=False)
        # walls between the lifts
        edges = [z0]
        for z in LIFTS_Z:
            edges += [z + 7.3, z - 7.3]
        edges.append(z1)
        for a, b in zip(edges[::2], edges[1::2]):
            shell.box("Wall", (1.2, 17.2, a - b), (s * 30.6, 8.5, (a + b) / 2), CONCRETE)
            shell.box("Dado", (0.24, 6, a - b - 1.9), (s * 29.92, 3.1, (a + b) / 2), PAINT, "Concrete", solid=False, shadow=False)
            shell.box("DadoLine", (0.3, 0.36, a - b - 1.9), (s * 29.9, 6.3, (a + b) / 2), (176, 150, 60), "Metal", solid=False, shadow=False)
        for z in LIFTS_Z:
            shell.box("Over", (1.2, 4, 14.6), (s * 30.6, 15.1, z), CONCRETE)
        shell.box("Slope", (13.4, 1, length), T(s * 25.0, 21.2, mid) * RZ(-s * 38.7), shade(CONCRETE, -0.08))
        for y, x, d, c in ((20.6, 23.9, 1.1, (122, 70, 46)), (18.9, 26.1, 0.8, (90, 98, 100)), (22.2, 21.6, 0.6, (70, 96, 84))):
            shell.cyl("Pipe", length - 1, d, (s * x, y, mid), c, "Metal", axis="z", solid=False)
            for i in range(8):
                shell.cyl("PipeRing", 0.5, d + 0.3, (s * x, y, z0 - 8 - i * 14.1), shade(c, -0.3), "Metal", axis="z", solid=False, shadow=False)
    shell.box("Ceiling", (41, 1, length), (0, 25.4, mid), shade(CONCRETE, -0.12))
    for z in (-10, -42, -74, -106):
        r = shell.model("Rib", T(0, 0, z))
        for s in (-1, 1):
            r.box("Pillar", (2.6, 17.4, 2.4), (s * 28.7, 8.7, 0), DARK)
            r.box("PillarFoot", (3.4, 1.6, 3.2), (s * 28.5, 0.8, 0), (62, 65, 64))
            hazard(r, T(s * 27.34, 4.4, 0) * RY(-90 * s), 5.6, 2.3, 0.14)
            r.box("Slope", (12.6, 1.6, 2), T(s * 24.5, 20.4, 0) * RZ(-s * 38.7), DARK, solid=False)
        r.box("Top", (39.6, 1.6, 2), (0, 24.3, 0), DARK, solid=False)
    for i, z in enumerate((-18, -34, -50, -66, -82, -98)):
        bad = i == 3
        for x in (-10, 10):
            m = g.model("Flicker" if bad and x > 0 else "HallLamp", T(x, 0, z))
            m.rod("Cord", (0, 25, 0), (0, 20.6, 0), 0.16, BLACK, solid=False, shadow=False)
            m.cyl("Shade", 1, 3.4, (0, 20.2, 0), (58, 78, 66), "Metal", solid=False, shadow=False)
            m.cyl("ShadeTop", 0.7, 1.8, (0, 20.9, 0), IRON, "Metal", solid=False, shadow=False)
            b = m.cyl("Glow", 0.3, 2.6, (0, 19.62, 0), WARM, "Neon", solid=False, shadow=False)
            src = m.box("Source", (0.4, 0.4, 0.4), (0, 19.2, 0), WARM, "SmoothPlastic", t=1, solid=False)
            src.light("SpotLight", WARM, 3.2, 32, angle=124, shadows=i % 2 == 0 and not bad)
        g.box("Bounce", (1, 1, 1), (0, 15, z), WARM, "SmoothPlastic", t=1, solid=False).light("PointLight", WARM, 1.1, 40)
    for z in (-30, -88):
        b = g.model("HangSign", T(0, 0, z))
        for x in (-6, 6):
            b.rod("Cord", (x, 25, 0), (x, 17.6, 0), 0.18, IRON, solid=False, shadow=False)
        p = b.box("Board", (15, 3.4, 0.5), (0, 16, 0), (26, 30, 30), "Metal", solid=False)
        for face in ("Back", "Front"):
            p.sign(face, [label("◄", 0.02, 0.1, 0.12, 0.8, YELLOW), label("ВЫБЕРИ ЛИФТ", 0.15, 0.06, 0.7, 0.88, (240, 238, 224)), label("►", 0.86, 0.1, 0.12, 0.8, YELLOW)], glow=0.9)
    lifts = root.folder("Lifts")
    k = 0
    for z in LIFTS_Z:
        for s in (-1, 1):
            k += 1
            lift(lifts, k, s, z)
    furniture(g.folder("Things"))
    vault(g.folder("Vault"), T(0, 0, z1))


def furniture(g):
    W = lambda s, z, x=28.4: T(s * x, 0, z) * RY(-90 * s)             # stands at a wall, looks at the middle of the hall
    shelf(g, W(-1, -38, 28.7), 5.6)
    shelf(g, W(-1, -46.4, 28.7), 5.6)
    bunk(g, W(1, -38.2, 28.1) * RY(0))
    m = g.model("Lockers", W(1, -46.6, 28.6))
    for k in range(3):
        m.box("Locker", (1.9, 7.6, 2), ((k - 1) * 1.96, 3.8, 0), shade(PAINT, 0.25 - 0.1 * k), "Metal")
        for j in range(3):
            m.box("Slot", (1, 0.14, 0.06), ((k - 1) * 1.96, 6.9 - j * 0.35, 1.02), BLACK, "Metal", solid=False, shadow=False)
        m.box("Knob", (0.2, 0.7, 0.16), ((k - 1) * 1.96 + 0.6, 4, 1.06), STEEL, "Metal", solid=False, shadow=False)
    # a generator
    m = g.model("Generator", W(-1, -70.3, 27.6))
    m.box("Base", (6.4, 0.7, 4), (0, 0.35, 0), IRON, "Metal")
    m.box("Engine", (3.4, 3, 3), (-1.2, 2.2, 0), (150, 112, 34), "Metal")
    m.cyl("Coil", 2.4, 2.7, (1.6, 2.1, 0), STEEL, "Metal", axis="x")
    for k in range(4):
        m.box("Fin", (0.16, 2.4, 3.16), (-2.4 + k * 0.7, 2.3, 0), IRON, "Metal", solid=False, shadow=False)
    m.cyl("Pipe", 5, 0.6, (-2, 6, -0.8), RUST, "CorrodedMetal", solid=False)
    m.cyl("Tank", 3.6, 1.7, (-0.4, 4.6, 0.3), (120, 40, 34), "Metal", axis="x", solid=False)
    m.box("Eye", (0.4, 0.4, 0.1), (0.1, 2.9, 1.56), GREEN, "Neon", solid=False, shadow=False)
    # water
    m = g.model("Water", W(-1, -78.2, 27.8))
    m.cyl("Tank", 7, 5, (0, 4.4, 0), (76, 104, 120), "Metal")
    for y in (1.2, 4.4, 7.6):
        m.cyl("Belt", 0.3, 5.2, (0, y, 0), IRON, "Metal", solid=False)
    for a in range(4):
        m.box("Leg", (0.5, 1, 0.5), RY(45 + a * 90) * T(2, 0.5, 0), IRON, "Metal", solid=False)
    m.box("Tag", (2.4, 1.3, 0.1), (0, 4.9, 2.56), (220, 226, 224), "SmoothPlastic", solid=False, shadow=False).sign("Back", [label("ВОДА", color=(24, 60, 100))], glow=0.1)
    # a table with a radio
    m = g.model("Desk", W(1, -70.2, 27.4))
    m.box("Top", (6.6, 0.4, 3.4), (0, 3.2, 0), (112, 88, 62), "WoodPlanks")
    for x in (-3, 3):
        for z in (-1.4, 1.4):
            m.box("Leg", (0.4, 3, 0.4), (x, 1.5, z), IRON, "Metal", solid=False)
    m.box("Radio", (2.6, 1.6, 1.3), (-1.7, 4.2, -0.6), OLIVE, "Metal", solid=False)
    m.box("Scale", (1.3, 0.5, 0.06), (-2.1, 4.55, 0.07), WARM, "Neon", solid=False, shadow=False)
    m.cyl("Dial", 0.14, 0.5, (-0.9, 4.4, 0.08), BLACK, axis="z", solid=False, shadow=False)
    m.rod("Aerial", (-0.7, 5, -0.9), (0.4, 7.8, -1), 0.08, STEEL, solid=False, shadow=False)
    m.box("Map", (2.6, 0.05, 2), T(1.6, 3.44, 0.3) * RY(8), (196, 184, 142), "SmoothPlastic", solid=False, shadow=False)
    m.box("Notebook", (0.9, 0.12, 1.2), T(-0.2, 3.46, 0.9) * RY(-14), (120, 34, 30), "Fabric", solid=False, shadow=False)
    m.cyl("Mug", 0.6, 0.5, (0.2, 3.7, -0.4), (190, 60, 50), "SmoothPlastic", solid=False, shadow=False)
    m.box("Stool", (1.8, 0.3, 1.8), (0.4, 2, 3), (112, 88, 62), "WoodPlanks")
    m.cyl("StoolLeg", 1.9, 0.5, (0.4, 0.95, 3), IRON, solid=False)
    m.rod("LampArm", (2.8, 3.4, -1), (2.4, 5.6, -0.6), 0.14, IRON, solid=False, shadow=False)
    m.box("DeskLamp", (1, 0.3, 1), (2.1, 5.6, -0.4), WARM, "Neon", solid=False, shadow=False).light("SpotLight", WARM, 1.6, 12, angle=110)
    # crates and barrels
    crate(g, 26.4, 0, -78.4, 3.6, 8)
    crate(g, 26.8, 3.6, -78.2, 2.6, -12)
    army_box(g, 23.4, 0, -80.2, 74, text="ПАЙКИ")
    for x, z, c in ((-26.6, -13.4, YELLOW), (-26.8, -16.6, YELLOW), (26.6, -14.6, OLIVE)):
        barrel(g, x, z, c)
    m = g.model("Pallet", T(22, 0, -109) * RY(-20))
    m.box("Wood", (6.4, 0.6, 5), (0, 0.4, 0), (120, 94, 62), "WoodPlanks")
    for i in range(3):
        for k in range(2):
            m.box("Sack", (2.05, 0.9, 2.4), T(-2.1 + i * 2.1, 1.15, -1.2 + k * 2.45) * RY(rnd.uniform(-5, 5)), shade((170, 152, 112), rnd.uniform(-0.1, 0.06)), "Fabric")
            if i < 2:
                m.box("Sack", (2.05, 0.9, 2.4), T(-1.1 + i * 2.1, 2.05, -1.2 + k * 2.45) * RY(rnd.uniform(-7, 7)), shade((170, 152, 112), rnd.uniform(-0.1, 0.06)), "Fabric")
    crate(g, -24, 0, -110, 4.4, 14)
    crate(g, -19.4, 0, -112, 3, -20)
    # posters
    P = lambda s, z, y: T(s * 29.76, y, z) * RY(-90 * s)
    dark, red = (40, 34, 30), (164, 30, 24)
    poster(g, P(-1, -12.6, 10.6), 4.6, 6, [label("НЕ ОТКРЫВАЙ", 0.06, 0.06, 0.88, 0.2, red), label("ДВЕРЬ", 0.06, 0.26, 0.88, 0.26, red), label("Там уже никого нет", 0.08, 0.74, 0.84, 0.16, dark, "body")])
    poster(g, P(1, -12.8, 10.6), 4.6, 6, [label("365", 0.06, 0.06, 0.88, 0.46, red), label("ДНЕЙ", 0.06, 0.5, 0.88, 0.2, dark), label("Ни днём меньше", 0.08, 0.76, 0.84, 0.15, dark, "body")])
    poster(g, P(-1, -78.6, 11.6), 4, 5, [label("ВОДА = ЖИЗНЬ", 0.06, 0.1, 0.88, 0.3, (28, 62, 104)), label("Два глотка в день", 0.08, 0.6, 0.84, 0.2, dark, "body")], (186, 190, 176))
    poster(g, P(1, -70, 11.4), 4.4, 5.4, [label("СЛЫШИШЬ СТУК?", 0.05, 0.08, 0.9, 0.26, red), label("Сиди тихо", 0.08, 0.42, 0.84, 0.2, dark), label("и не отвечай", 0.08, 0.66, 0.84, 0.16, dark, "body")])
    poster(g, P(-1, -101.6, 10.8), 4.4, 5.6, [label("ЭКОНОМЬ", 0.05, 0.08, 0.9, 0.28, (52, 74, 40)), label("ЕДУ", 0.05, 0.36, 0.9, 0.28, (52, 74, 40)), label("Банка на двоих", 0.08, 0.74, 0.84, 0.15, dark, "body")], (180, 182, 144))
    # somebody counted the days
    m = g.model("Days", T(29.78, 9.6, -101.4) * RY(-90))
    for r in range(4):
        for i in range(4):
            if r * 4 + i > 13:
                continue
            for k in range(4):
                m.box("Mark", (0.1, 1, 0.05), T(-3.2 + i * 1.75 + k * 0.27, 2.4 - r * 1.4, 0) * RZ(rnd.uniform(-6, 6)), (206, 204, 192), "SmoothPlastic", solid=False, shadow=False)
            m.box("Mark", (0.1, 1.5, 0.05), T(-2.8 + i * 1.75, 2.4 - r * 1.4, 0.02) * RZ(56), (206, 204, 192), "SmoothPlastic", solid=False, shadow=False)


def vault(g, at):
    """the closed round door at the end of the hall; the frame stands on the floor at the wall and looks along +Z"""
    g.at = g.at * at
    g.box("Wall", (62, 27, 3), (0, 13, -1.5), shade(CONCRETE, -0.1))
    g.box("Collar", (27, 24.6, 1.4), (0, 11.7, 0.5), DARK)
    for s in (-1, 1):
        hazard(g, T(s * 12.9, 11.4, 1.24), 24, 1.6, 0.12)
        alarm(g, T(s * 17.6, 15.4, 0.6) * RX(90), "Alarm")
        fan = g.model("Fan", T(s * 22, 16.4, 0.1))
        fan.box("Case", (5, 5, 0.6), (0, 0, 0.1), IRON, "Metal", solid=False)
        fan.cyl("Hole", 0.2, 4.2, (0, 0, 0.42), (12, 12, 14), "SmoothPlastic", axis="z", solid=False, shadow=False)
        bl = fan.model("Blades")
        bl.cyl("Axis", 0.4, 0.9, (0, 0, 0.6), STEEL, axis="z", solid=False, shadow=False)
        for a in range(5):
            bl.box("Blade", (0.9, 1.7, 0.1), RZ(a * 72) * T(0, 1.15, 0.56) * RY(24), STEEL, "Metal", solid=False, shadow=False)
        for k in range(3):
            fan.box("Bar", (4.6, 0.16, 0.14), (0, -1.2 + k * 1.2, 0.84), IRON, "Metal", solid=False, shadow=False)
    c = T(0, 10.4, 0)
    g.cyl("Rim", 1.2, 19.6, c * T(0, 0, 1.4), (62, 66, 70), "Metal", axis="z")
    g.cyl("Door", 1.6, 17.4, c * T(0, 0, 1.9), (100, 108, 112), "Metal", axis="z")
    g.cyl("Disk", 0.5, 13.2, c * T(0, 0, 2.8), (78, 86, 90), "DiamondPlate", axis="z", solid=False)
    for i in range(16):
        a = math.radians(i * 22.5)
        g.cyl("Bolt", 0.6, 1.2, c * T(math.cos(a) * 7.65, math.sin(a) * 7.65, 2.9), IRON, "Metal", axis="z", solid=False, shadow=False)
        if i % 2 == 0:
            g.box("Tooth", (2.6, 2, 1.2), c * RZ(i * 22.5) * T(9.7, 0, 1.7), STEEL, "Metal", solid=False)
    wheel = g.model("Wheel", c * T(0, -0.6, 0))
    wheel.cyl("Hub", 1.8, 3, (0, 0, 3.6), IRON, "Metal", axis="z", solid=False)
    wheel.cyl("Cap", 0.3, 1.5, (0, 0, 4.6), YELLOW, "Metal", axis="z", solid=False, shadow=False)
    for i in range(5):
        a = math.radians(90 + i * 72)
        wheel.rod("Spoke", (0, 0, 4), (math.cos(a) * 4.2, math.sin(a) * 4.2, 4), 0.5, STEEL, solid=False)
    n = 20
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1.15) / n
        wheel.rod("Ring", (math.cos(a) * 4.3, math.sin(a) * 4.3, 4), (math.cos(b) * 4.3, math.sin(b) * 4.3, 4), 0.62, (170, 44, 34), solid=False)
    # a small window; something looks out of it (the client hides the eyes when somebody comes near)
    w = g.model("Window", c * T(0, 5.2, 0))
    w.cyl("Ring", 0.9, 3.2, (0, 0, 2.95), IRON, "Metal", axis="z", solid=False)
    w.cyl("Glass", 0.1, 2.5, (0, 0, 3.42), (24, 6, 6), "Glass", axis="z", solid=False, shadow=False)
    eyes = g.model("Eyes", c * T(0, 5.2, 0))
    for s in (-1, 1):
        eyes.ball("Eye", 0.34, (s * 0.46, 0.05, 3.44), (255, 70, 40), "Neon", solid=False, shadow=False)
    b = g.box("Counter", (24, 3, 0.5), (0, 22.6, 1.7), (14, 16, 18), "Metal", solid=False)
    b.sign("Back", [label("ДО ПОВЕРХНОСТИ", 0.03, 0.12, 0.5, 0.76, (210, 206, 190)), label("365 ДНЕЙ", 0.55, 0.04, 0.42, 0.92, (255, 70, 50))], glow=1)
    g.box("Glow", (1, 1, 1), (0, 19, 6), RED, "SmoothPlastic", t=1, solid=False).light("PointLight", RED, 1.5, 30)
    for i, (x, y) in enumerate(((9.8, 5.4), (10.5, 5.2), (11.2, 5.35), (-10.2, 4), (-10.9, 4.2))):      # scratches
        g.box("Scratch", (0.12, 3.6 - i * 0.3, 0.06), T(x, y, 1.23) * RZ(14), (30, 30, 30), "SmoothPlastic", solid=False, shadow=False)


def build():
    root = Node("Folder", "Lobby")
    yard(root)
    rocks(root)
    entrance(root)
    hall(root)
    return root


if __name__ == "__main__":
    from collections import Counter
    from scene import LIGHTS, PARTS, walk
    r = build()
    c = Counter(n.cls for n, _, _ in walk(r))
    print(dict(c), "parts", sum(c[k] for k in PARTS), "lights", sum(c[k] for k in LIGHTS))
    top = Counter(p.split(".")[0] for n, _, p in walk(r) if n.cls in PARTS)
    print(top)
