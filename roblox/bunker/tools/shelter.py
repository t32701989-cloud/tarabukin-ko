"""The bunker of the story: gate, guard room, hall, corridor, 14 rooms and every thing that can be built in them.

The gate is at z = 0, the street is at z > 0, the bunker lies at z from -1 to -254. A room has its own frame: the door is at +Z,
x from -13.5 to 13.5, z from -17.5 to 17.5. The prices are in game/Builds.lua, the names must be the same there.
"""
import math
import random

import lobby
from lobby import BLACK, CONCRETE, DARK, IRON, LIGHTC, OLIVE, PAINT, RED, RUST, STEEL, WARM, YELLOW, alarm, barrel, crate, digits, hazard, poster, radiation, sandbags, shade, tin
from scene import CF, Node, RX, RY, RZ, T, label

SP = "SmoothPlastic"
WOOD, PLANK, WHITE, SCREEN = (104, 74, 48), (140, 102, 66), (226, 224, 214), (60, 220, 170)
HALL, STEP, FIRST, H = 40, 28, -57, 13
ROOMS = ["storage", "generator", "kitchen", "bedroom", "workshop", "medbay", "water", "farm", "radio", "armory", "battery", "gym", "mine", "reactor"]
TITLE = dict(storage="СКЛАД", generator="ГЕНЕРАТОРНАЯ", kitchen="КУХНЯ", bedroom="СПАЛЬНЯ", workshop="МАСТЕРСКАЯ", medbay="МЕДПУНКТ", water="ВОДООЧИСТКА", farm="ФЕРМА",
             radio="РАДИОРУБКА", armory="ОРУЖЕЙНАЯ", battery="АККУМУЛЯТОРНАЯ", gym="СПОРТЗАЛ", mine="ШАХТА", reactor="РЕАКТОР")
FLOOR = dict(kitchen=(168, 150, 128), medbay=(196, 206, 202), farm=(96, 82, 62), bedroom=(126, 96, 68), gym=(70, 78, 92), mine=(92, 82, 72), reactor=(84, 98, 92))
WALLS = dict(kitchen=(172, 160, 136), medbay=(186, 204, 198), bedroom=(142, 132, 116), farm=(118, 128, 104), mine=(104, 94, 84), reactor=(96, 116, 108), water=(108, 128, 138))
rnd = random.Random(9)


def soft(g, how, *a, **k):
    k.setdefault("shadow", False)
    return getattr(g, how)(*a, solid=False, **k)


def lamp(g, x, y, z, turn=0, color=(255, 236, 206), power=1.5, reach=34):
    m = g.model("Lamp", T(x, y, z) * RY(turn))
    soft(m, "box", "Case", (7, 0.4, 1.4), (0, 0, 0), IRON, "Metal")
    b = soft(m, "box", "Bulb", (6.4, 0.16, 0.9), (0, -0.26, 0), color, "Neon")
    b.light("PointLight", color, power, reach)


def use(g, name, x, y, z):
    g.box("Use_" + name, (1, 1, 1), (x, y, z), (0, 0, 0), SP, t=1, solid=False, shadow=False)


# ================================================================ the walls
def room_frame(i):
    side, k = (-1 if i % 2 == 0 else 1), i // 2
    return T(side * 26, 0, FIRST - STEP / 2 - k * STEP) * RY(90 if side < 0 else -90)


def shell(root):
    g = root.folder("Shell")
    g.box("Floor", (92, 1, 254), (0, -0.4, -128), (104, 104, 98), shadow=False)
    f = g.folder("Front")
    c = (118, 118, 110)
    # the wall of the gate with two loopholes on each side
    for s in (-1, 1):
        f.box("Wall", (4, 14, 3), (s * 9, 7, -0.5), c)
        f.box("Wall", (4, 14, 3), (s * 24, 7, -0.5), c)
        f.box("Wall", (11, 4, 3), (s * 16.5, 2, -0.5), c)
        f.box("Wall", (11, 7.4, 3), (s * 16.5, 10.3, -0.5), c)
        f.box("Wall", (1, 2.6, 3), (s * 16.5, 5.3, -0.5), c)
        soft(f, "box", "Lip", (11.6, 0.4, 3.8), (s * 16.5, 4.0, -0.4), IRON, "Metal")
        soft(f, "box", "Lip", (11.6, 0.4, 3.8), (s * 16.5, 6.7, -0.4), IRON, "Metal")
        hazard(f, T(s * 8.1, 6, 1.06), 12, 1.6, 0.1)
        p = f.box("Pylon", (5, 22, 6), (s * 28.5, 11, 0), DARK)
        soft(p.children and f or f, "box", "Cap", (5.8, 1, 6.8), (s * 28.5, 22.4, 0), c, shadow=True)
        a = f.model("WallLamp", T(s * 11.4, 11, 1.4))
        soft(a, "box", "Case", (1.6, 0.6, 1.4), (0, 0, 0), IRON, "Metal")
        b = soft(a, "box", "Bulb", (1.2, 0.2, 1), (0, -0.36, 0), WARM, "Neon")
        b.light("SpotLight", WARM, 3, 30, angle=110)
    f.box("Lintel", (52, 6, 5), (0, 17, -0.6), DARK)
    f.box("Wall", (14.2, 3.4, 2.6), (0, 12.6, -0.7), c)
    soft(f, "box", "Edge", (54, 1, 6), (0, 20.4, -0.4), c, shadow=True)
    b = soft(f, "box", "Board", (17, 4, 0.4), (0, 17, 2.1), (18, 20, 22), "Metal")
    b.sign("Back", [label("БУНКЕР", 0.04, 0.06, 0.56, 0.88, (236, 232, 220)), label("365", 0.62, 0.06, 0.34, 0.88, (255, 70, 50), name="Day")], glow=1)
    for s in (-1, 1):
        radiation(f, T(s * 14, 17, 2.0), 4.4)
    # the hill
    hill = g.folder("Hill")
    for s in (-1, 1):
        x = 31.0
        while x < 146:
            w, h = rnd.uniform(13, 20), rnd.uniform(24, 40)
            hill.box("Cliff", (w + 5, h, 22), T(s * (x + w / 2), h / 2 - 2, -8 + rnd.uniform(-2.5, 1.5)) * RY(rnd.uniform(-9, 9)) * RZ(rnd.uniform(-4, 4)), shade((112, 106, 96), rnd.uniform(-0.12, 0.08)), "Rock")
            hill.box("Cliff", (w * 0.7, h * 0.4, 9), T(s * (x + w * rnd.uniform(0.2, 0.8)), h * 0.14, 3) * RY(rnd.uniform(-24, 24)) * RZ(rnd.uniform(-8, 8)), shade((118, 112, 100), rnd.uniform(-0.12, 0.08)), "Rock")
            soft(hill, "box", "Leaf", (w + 7, 2.4, 21), T(s * (x + w / 2), h - 2.4, -8) * RY(rnd.uniform(-9, 9)) * RZ(rnd.uniform(-4, 4)), (84, 98, 62), "Grass")
            x += w
    hill.box("Top", (110, 20, 30), (0, 30, -18), (108, 102, 92), "Rock")
    hill.box("Top", (64, 12, 20), T(6, 44, -20) * RZ(3), (114, 108, 98), "Rock")
    soft(hill, "box", "Leaf", (112, 2, 31), (0, 40.4, -18), (84, 98, 62), "Grass")
    for i in range(11):
        lobby.pine(hill, -96 + i * 19 + rnd.uniform(-5, 5), -14, rnd.uniform(15, 24), (62, 92, 58), 28 if abs(-96 + i * 19) > 56 else 41)

    # guard room, hall
    inner = g.folder("Inner")
    grey, dark = (124, 124, 114), (86, 90, 86)
    for s in (-1, 1):
        inner.box("Wall", (1, H, 56), (s * 25.5, H / 2, -30), grey)
        soft(inner, "box", "Paint", (0.1, 4, 39), (s * 24.96, 2.2, -37), PAINT, "Concrete")
        soft(inner, "box", "Line", (0.12, 0.3, 39), (s * 24.95, 4.3, -37), YELLOW, SP)
        inner.box("Wall", (17, H, 1), (s * 16.5, H / 2, -17.5), grey)
        inner.box("Wall", (17, H, 1), (s * 16.5, H / 2, FIRST - 0.5), grey)
        soft(inner, "box", "Frame", (0.8, 10.4, 1.6), (s * 7.6, 5.2, -17.5), YELLOW, "Metal")
        soft(inner, "box", "Frame", (0.8, 10.4, 1.6), (s * 7.6, 5.2, FIRST - 0.5), YELLOW, "Metal")
    for z in (-17.5, FIRST - 0.5):
        inner.box("Wall", (16, 3, 1), (0, H - 1.5, z), grey)
    inner.box("Ceiling", (52, 1, 57), (0, H + 0.5, -29.5), dark)
    for z in (-6, -24, -36, -48):
        soft(inner, "box", "Beam", (50, 0.8, 1), (0, H - 0.4, z), IRON, "Metal")
    for x, col in ((-22, RUST), (-20.8, (62, 96, 120)), (22, PAINT)):
        soft(inner, "rod", "Pipe", (x, 11.6, -18.2), (x, 11.6, FIRST), 0.8, col, "Metal")
        for z in (-26, -40, -52):
            soft(inner, "box", "Clamp", (1, 1, 0.4), (x, 11.6, z), IRON, "Metal")
    rug = soft(inner, "box", "Tiles", (14, 0.1, 39), (0, 0.14, -37.4), (84, 88, 90), "DiamondPlate")
    for s in (-1, 1):
        soft(inner, "box", "Stripe", (0.4, 0.1, 39), (s * 7.2, 0.15, -37.4), YELLOW, SP)
    l = inner.model("Emergency", T(0, H - 0.6, -37))
    e = soft(l, "box", "Bulb", (3, 0.2, 1), (0, 0, 0), (255, 196, 130), "Neon")
    e.light("PointLight", (255, 190, 120), 1.1, 44)
    a = inner.model("Emergency", T(0, H - 0.6, -9))
    e = soft(a, "box", "Bulb", (3, 0.2, 1), (0, 0, 0), (255, 196, 130), "Neon")
    e.light("PointLight", (255, 190, 120), 0.9, 34)

    # the corridor and the rooms (they are there from the beginning, the shutters hide them)
    cor = g.folder("Corridor")
    n = len(ROOMS) // 2
    long = n * STEP
    cor.box("Ceiling", (92, 1, long + 1), (0, H + 0.5, FIRST - long / 2 - 0.5), dark)
    cor.box("End", (90, H, 1), (0, H / 2, FIRST - long - 0.5), grey)
    for s in (-1, 1):
        cor.box("Outer", (1, H, long), (s * 44.5, H / 2, FIRST - long / 2 - 0.5), grey)
        for k in range(n):
            zc = FIRST - STEP / 2 - k * STEP
            for q in (-1, 1):
                cor.box("Wall", (1, H, 9.5), (s * 7.5, H / 2, zc + q * 9.25), grey)
            cor.box("Wall", (1, 3.6, 9), (s * 7.5, H - 1.8, zc), grey)
            for q in (-1, 1):
                soft(cor, "box", "Frame", (1.5, 9.6, 0.6), (s * 7.5, 4.8, zc + q * 4.4), YELLOW, "Metal")
            room_id = ROOMS[k * 2 + (s > 0)]
            p = soft(cor, "box", "Name", (0.2, 1.7, 8.6), (s * 6.92, 11, zc), (20, 24, 26), "Metal")
            p.sign("Right" if s < 0 else "Left", [label("%d" % (k * 2 + (s > 0) + 1), 0.02, 0.08, 0.13, 0.84, BLACK, back=YELLOW), label(TITLE[room_id], 0.17, 0.06, 0.8, 0.88, (236, 232, 220))], glow=0.7)
            if k > 0:
                cor.box("Between", (36, H, 1), (s * 26, H / 2, FIRST - k * STEP), grey)
        soft(cor, "rod", "Pipe", (s * 5.8, 12, FIRST), (s * 5.8, 12, FIRST - long), 0.7, RUST if s > 0 else (62, 96, 120), "Metal")
    for k in range(n):
        lamp(cor, 0, H - 0.4, FIRST - STEP / 2 - k * STEP, 90, power=1.1, reach=30)
        soft(cor, "box", "Tiles", (9, 0.1, STEP - 0.6), (0, 0.14, FIRST - STEP / 2 - k * STEP), (84, 88, 90), "DiamondPlate")


def gate(root):
    """two leaves that stand closed here and slide 7.4 studs to the sides"""
    g = root.folder("Gate")
    for name, s in (("GateL", -1), ("GateR", 1)):
        m = g.model(name)
        m.box("Leaf", (7.1, 11, 1.2), (s * 3.55, 5.5, -2.7), (104, 110, 104), "Metal")
        for y in (0.7, 5.5, 10.3):
            soft(m, "box", "Rib", (7, 0.8, 0.3), (s * 3.55, y, -2.0), IRON, "Metal")
        for x in (0.5, 6.6):
            soft(m, "box", "Rib", (0.7, 11, 0.32), (s * x, 5.5, -1.99), IRON, "Metal")
        hazard(m, T(s * 3.55, 3.1, -1.98) * RZ(90), 5.4, 1.4, 0.1)
        for y in (1.8, 4.4, 6.6, 9.2):
            for x in (1.2, 5.9):
                soft(m, "cyl", "Bolt", 0.3, 0.5, (s * x, y, -1.95), STEEL, "Metal", axis="z")
        soft(m, "box", "Window", (2.4, 0.7, 1.3), (s * 3.55, 8, -2.7), (150, 190, 200), "Glass", t=0.35)
        soft(m, "cyl", "Wheel", 0.3, 2.4, (s * 3.2, 5, -3.5), RUST, "Metal", axis="z")
    g.box("Block", (14.2, 11, 1), (0, 5.5, -2.7), (0, 0, 0), SP, t=1)
    a = alarm(g, T(-7.2, 12.2, 1.4) * RX(90))
    alarm(g, T(7.2, 12.2, 1.4) * RX(90))
    for name, x, z, turn in (("In", 9.4, -2.4, 180), ("Out", 11.4, 1.3, 0)):
        p = g.model("Panel" + name, T(x, 4.6, z) * RY(turn))
        soft(p, "box", "Case", (1.8, 2.6, 0.5), (0, 0, 0), YELLOW, "Metal")
        soft(p, "cyl", "Button", 0.3, 0.9, (0, 0.5, 0.32), (70, 220, 90), "Neon", axis="z")
        soft(p, "cyl", "Button", 0.3, 0.9, (0, -0.6, 0.32), RED, "Neon", axis="z")
        use(p, "gate", 0, 0, 0.6)


def plugs(root):
    g = root.folder("Plugs")
    for i, r in enumerate(ROOMS):
        m = g.model("Door_" + r, room_frame(i) * T(0, 0, 18.5))
        m.box("Shutter", (9, 9.6, 0.7), (0, 4.8, 0), (96, 102, 100), "CorrodedMetal")
        for y in range(1, 10, 2):
            soft(m, "box", "Rib", (9, 0.3, 0.2), (0, y, 0.42), IRON, "Metal")
        s = soft(m, "box", "Sign", (5, 2.2, 0.1), (0, 5.2, 0.6), YELLOW, "Metal")
        s.sign("Back", [label("ЗАКРЫТО", 0.06, 0.1, 0.88, 0.8, BLACK)], glow=0.3)
    for k in range(1, len(ROOMS) // 2):
        m = g.model("Rock_%d" % k, T(0, 0, FIRST - k * STEP - 0.6))
        m.box("Wall", (14, H, 1.4), (0, H / 2, 0), (92, 90, 84), "Concrete")
        for _ in range(11):
            soft(m, "box", "Rubble", (rnd.uniform(1.4, 3.4), rnd.uniform(1, 2.6), 1.8), T(rnd.uniform(-6, 6), rnd.uniform(0.4, 4.6) * rnd.random() + 0.5, 1) * RZ(rnd.uniform(-30, 30)) * RY(rnd.uniform(-20, 20)), shade((110, 106, 98), rnd.uniform(-0.15, 0.1)), "Slate", shadow=True)
        s = soft(m, "box", "Sign", (8, 2, 0.14), T(0, 8.4, 0.86) * RZ(-3), YELLOW, "Metal")
        s.sign("Back", [label("ТУПИК: СТРОЙ ДАЛЬШЕ", 0.04, 0.12, 0.92, 0.76, BLACK)], glow=0.3)


def start(root):
    """what is in the first room from the beginning"""
    g = root.folder("Start")
    m = g.model("Bed", T(-19.6, 0, -50) * RY(90))
    m.box("Frame", (4, 1, 8), (0, 0.6, 0), STEEL, "Metal")
    soft(m, "box", "Mattress", (3.7, 0.6, 7.6), (0, 1.4, 0), (170, 164, 146), "Fabric", shadow=True)
    soft(m, "box", "Blanket", (4, 0.3, 5), T(0, 1.75, 1.2) * RY(3), (96, 70, 58), "Fabric")
    soft(m, "box", "Pillow", (2.6, 0.6, 1.4), T(0, 1.9, -2.9) * RY(6), WHITE, "Fabric")
    use(m, "bed", 0, 2, 0)
    m = g.model("Stash", T(-22.4, 0, -28) * RY(90))
    for x in (-5, 0, 5):
        soft(m, "box", "Post", (0.3, 8, 2.8), (x, 4, 0), IRON, "Metal", shadow=True)
    for y in (0.6, 3, 5.4, 7.8):
        soft(m, "box", "Board", (10.4, 0.24, 2.8), (0, y, 0), PLANK, "WoodPlanks", shadow=True)
    m.box("Solid", (10.4, 8, 2.8), (0, 4, 0), (0, 0, 0), SP, t=1)
    for x, y, c in ((-4, 0.7, OLIVE), (-1.6, 0.7, (150, 110, 66)), (3, 0.7, (70, 96, 120)), (-3.4, 3.1, (150, 110, 66)), (2.4, 5.5, (150, 110, 66))):
        soft(m, "box", "Box", (1.9, 1.5, 2), T(x, y + 0.85, 0) * RY(rnd.uniform(-9, 9)), c, "Fabric", shadow=True)
    for x in (0.8, 1.6, 2.4, 3.2):
        tin(m, x, 3.1, 0.3, (196, 60, 44))
    s = soft(m, "box", "Sign", (5.4, 1.2, 0.2), (0, 9, 1), (22, 26, 28), "Metal")
    s.sign("Back", [label("ОБЩИЙ СКЛАД", 0.05, 0.08, 0.9, 0.84, YELLOW)], glow=0.8)
    use(m, "stash", 0, 3, 2)
    # the machine that buys everything
    m = g.model("Seller", T(21.6, 0, -28) * RY(-90))
    m.box("Body", (6.4, 8, 4), (0, 4, 0), (62, 92, 78), "Metal")
    soft(m, "box", "Trim", (6.7, 0.5, 4.3), (0, 7.9, 0), YELLOW, "Metal")
    soft(m, "box", "Trim", (6.7, 0.5, 4.3), (0, 0.4, 0), IRON, "Metal")
    s = soft(m, "box", "Screen", (4.6, 1.8, 0.2), (0, 6.3, 2.04), (14, 30, 22), SP)
    s.sign("Back", [label("ПРОДАТЬ", 0.05, 0.06, 0.9, 0.52, (120, 255, 150)), label("деньги сразу", 0.05, 0.58, 0.9, 0.34, WHITE, "body")], glow=1)
    soft(m, "box", "Tray", (4.4, 1.8, 0.4), (0, 3.6, 2.0), BLACK, SP)
    soft(m, "box", "Shelf", (4.8, 0.3, 1.8), (0, 2.5, 2.6), STEEL, "Metal", shadow=True)
    for i, c in enumerate(((250, 196, 52), (240, 180, 40), (250, 206, 80))):
        soft(m, "cyl", "Coin", 0.16, 0.8, T(-1.2 + i * 1.1, 2.74 + i * 0.04, 2.8), c, "Metal")
    soft(m, "cyl", "Lamp", 0.7, 0.8, (2.4, 8.5, 0), (70, 230, 110), "Neon").light("PointLight", (90, 240, 130), 0.9, 14)
    use(m, "sell", 0, 3.6, 3)
    # a table with a lamp, posters, boxes
    m = g.model("Table", T(16.4, 0, -51))
    m.box("Top", (8, 0.35, 4), (0, 3, 0), WOOD, "Wood")
    for x in (-3.6, 3.6):
        for z in (-1.6, 1.6):
            soft(m, "box", "Leg", (0.4, 2.9, 0.4), (x, 1.45, z), WOOD, "Wood")
    soft(m, "box", "Paper", (2, 0.05, 1.5), T(-1, 3.2, 0.4) * RY(14), WHITE, SP)
    b = soft(m, "cyl", "Lamp", 0.9, 0.7, (2.4, 3.7, -0.4), (255, 200, 110), "Neon")
    b.light("PointLight", (255, 190, 100), 0.8, 16)
    tin(m, 0.6, 3.2, -0.8, (62, 116, 72))
    tin(m, 1.3, 3.2, -0.5, (214, 164, 48))
    for x, z in ((-2, 3.4), (2.4, 3.8)):
        soft(m, "cyl", "Stool", 1.8, 1.7, (x, 0.9, z), (120, 60, 50), "Metal")
    poster(g, T(24.9, 7.6, -40) * RY(-90), 5, 6.4, [label("365", 0.08, 0.06, 0.84, 0.36, (178, 40, 34)), label("ДНЕЙ", 0.12, 0.42, 0.76, 0.2, (50, 46, 40)), label("и ты свободен", 0.1, 0.7, 0.8, 0.13, (50, 46, 40), "body")])
    poster(g, T(-24.9, 7.6, -40) * RY(90), 5.6, 5, [label("НОЧЬЮ", 0.08, 0.08, 0.84, 0.28, (178, 40, 34)), label("закрывай ворота", 0.06, 0.4, 0.88, 0.22, (50, 46, 40), "body"), label("они придут", 0.08, 0.68, 0.84, 0.18, (50, 46, 40), "body")])
    d = soft(g, "box", "Days", (9, 4.4, 0.3), (0, 11, FIRST + 0.2), (16, 18, 20), "Metal")
    d.sign("Back", [label("ДЕНЬ", 0.06, 0.08, 0.36, 0.84, WHITE), label("1", 0.46, 0.04, 0.5, 0.92, (255, 70, 50), name="Day")], glow=1)
    crate(g, 21.6, 0, -20.4, 3.4, 8)
    crate(g, 18, 0, -20, 2.6, -14)
    barrel(g, -22.4, -20.6, (70, 96, 120))
    barrel(g, -22.2, -8, RUST)
    sandbags(g, T(-16.5, 0, -5) * RY(0), 4, 1)
    sandbags(g, T(16.5, 0, -5) * RY(0), 4, 1)
    army = lobby.army_box
    army(g, 21, 0, -9, -80)
    for i, x in enumerate((-9, -3, 3, 9)):
        g._part("SpawnLocation", "Spawn", (3, 0.2, 3), T(x * 0.8, 0.3, -43 if i % 2 else -39), (80, 80, 80), SP, t=1, solid=False)


# ================================================================ things to build
LEFT = lambda z: (T(-11, 0, z) * RY(90), (-5.6, z))
RIGHT = lambda z: (T(11, 0, z) * RY(-90), (5.6, z))
BACK = lambda x: (T(x, 0, -15.2), (x, -9.4))
MID = lambda z: (T(0, 0, z), (0, z + 5))


def shelf_big(g, c):
    for x in (-3.4, 3.4):
        soft(g, "box", "Post", (0.3, 9, 3), (x, 4.5, 0), IRON, "Metal", shadow=True)
    cs = (OLIVE, (150, 110, 66), (70, 96, 120), (140, 60, 48), (196, 170, 100))
    for i, y in enumerate((0.5, 3.4, 6.3)):
        soft(g, "box", "Board", (7, 0.26, 3), (0, y, 0), c, "Metal", shadow=True)
        for x in (-2.2, 0, 2.2):
            soft(g, "box", "Box", (1.8, rnd.uniform(1.2, 2.2), 2.2), T(x, y + 1.1, 0) * RY(rnd.uniform(-7, 7)), cs[rnd.randrange(5)], "Fabric")
    g.box("Solid", (7, 9, 3), (0, 4.5, 0), (0, 0, 0), SP, t=1)


def safe(g):
    g.box("Body", (4.4, 6, 3.6), (0, 3, 0), (70, 78, 84), "Metal")
    soft(g, "box", "Door", (3.8, 5.2, 0.3), (0, 3, 1.9), (90, 98, 104), "Metal")
    soft(g, "cyl", "Dial", 0.4, 1.4, (-0.4, 3.4, 2.2), STEEL, "Metal", axis="z")
    for a in (0, 60, 120):
        soft(g, "box", "Spoke", (2, 0.2, 0.2), T(0.8, 2, 2.2) * RZ(a), YELLOW, "Metal")


def pallet(g):
    g.box("Pallet", (7, 0.6, 5), (0, 0.3, 0), PLANK, "WoodPlanks")
    for x, y, z, s in ((-1.8, 0.6, 0, 3), (1.7, 0.6, 0.3, 3.2), (-0.2, 3.7, 0, 2.6)):
        g.box("Crate", (s, s, s), T(x, y + s / 2, z) * RY(rnd.uniform(-9, 9)), shade(PLANK, -0.1), "WoodPlanks")
    soft(g, "box", "Strap", (0.3, 6, 3.6), (-0.2, 3.4, 0.1), (214, 120, 40), "Fabric")


def generator(g, color, big=1.0):
    k = big
    g.box("Base", (8 * k, 0.6, 4.4), (0, 0.3, 0), IRON, "Metal")
    g.box("Engine", (4.6 * k, 3.6 * k, 3.4), (-1.4 * k, 0.6 + 1.8 * k, 0), color, "Metal")
    soft(g, "cyl", "Rotor", 2.6 * k, 3 * k, (2.3 * k, 0.6 + 1.8 * k, 0), STEEL, "Metal", axis="x", shadow=True)
    for i in range(4):
        soft(g, "box", "Fin", (0.3, 2.6 * k, 3.7), ((-3 + i * 0.9) * k, 0.6 + 1.8 * k, 0), shade(color, -0.25), "Metal")
    soft(g, "cyl", "Exhaust", H - 3.4 * k, 0.7, (-3 * k, 3.4 * k + (H - 3.4 * k) / 2, -0.8), RUST, "CorrodedMetal")
    p = soft(g, "box", "Panel", (1.8, 1.6, 0.3), (2.4 * k, 0.6 + 1.8 * k, 1.8 * k), BLACK, SP)
    p.sign("Back", [label("%d кВт" % (10 * k * k), 0.05, 0.2, 0.9, 0.6, (120, 255, 150))], glow=1)
    soft(g, "ball", "Light", 0.5, (1.0 * k, 4.4 * k, 1.5), (90, 240, 120), "Neon")


def gen1(g):
    generator(g, (196, 150, 40))
    use(g, "fuel", 0, 3, 2.6)


def tank(g):
    g.cyl("Body", 8, 4.6, (0, 3.4, 0), (170, 60, 46), "Metal", axis="x")
    for x in (-2.6, 2.6):
        g.box("Leg", (0.6, 1.6, 4), (x, 0.8, 0), IRON, "Metal")
        soft(g, "cyl", "Ring", 0.3, 4.8, (x, 3.4, 0), shade((170, 60, 46), -0.3), "Metal", axis="x")
    s = soft(g, "box", "Label", (3.4, 1.4, 0.1), (0, 3.4, 2.36), WHITE, SP)
    s.sign("Back", [label("ТОПЛИВО", 0.05, 0.1, 0.9, 0.8, (170, 40, 34))], glow=0.3)
    soft(g, "cyl", "Valve", 0.3, 1.2, (0, 6, 0), YELLOW, "Metal")


def panel(g, w=9, lamps=8):
    g.box("Body", (w, 8, 1.6), (0, 4, 0), (92, 104, 108), "Metal")
    cs = ((90, 240, 120), (250, 80, 60), (250, 200, 60), (90, 180, 250))
    for i in range(lamps):
        x = -w / 2 + w * (i + 0.5) / lamps
        soft(g, "ball", "Light", 0.45, (x, 6.9, 0.8), cs[i % 4], "Neon")
        soft(g, "box", "Dial", (0.8, 0.8, 0.1), (x, 5.5, 0.85), WHITE, SP)
        soft(g, "box", "Hand", (0.08, 0.5, 0.06), T(x, 5.6, 0.92) * RZ(rnd.uniform(-50, 50)), (200, 40, 30), SP)
        soft(g, "box", "Switch", (0.3, 0.8, 0.4), T(x, 3.6, 0.95) * RX(20 if i % 3 else -20), BLACK, SP)
    soft(g, "box", "Desk", (w, 0.4, 2), T(0, 2.4, 1.2) * RX(12), (70, 80, 84), "Metal", shadow=True)


def counter(g, w, c=(150, 116, 78)):
    g.box("Body", (w, 3, 2.6), (0, 1.5, 0), c, "WoodPlanks")
    soft(g, "box", "Top", (w + 0.3, 0.3, 2.9), (0, 3.15, 0), (90, 94, 96), "Marble", shadow=True)


def stove(g):
    counter(g, 7)
    g.box("Stove", (3, 3.36, 2.9), (0, 1.68, 0.05), WHITE, "Metal")
    for x in (-0.7, 0.7):
        for z in (-0.6, 0.6):
            soft(g, "cyl", "Ring", 0.1, 1, (x, 3.38, z), (255, 90, 40) if x > 0 else BLACK, "Neon" if x > 0 else SP)
    soft(g, "cyl", "Pot", 1, 1.3, (0.7, 3.9, 0.6), STEEL, "Metal")
    soft(g, "box", "Oven", (2.2, 1.4, 0.1), (0, 1.5, 1.5), (255, 150, 60), "Neon")
    soft(g, "box", "Hood", (3.6, 1, 2.8), (0, 8, 0), STEEL, "Metal")
    soft(g, "box", "Hood", (1.6, 4.6, 1.6), (0, 10.6, -0.4), STEEL, "Metal")


def fridge(g):
    g.box("Body", (3.6, 7.6, 3), (0, 3.8, 0), (214, 218, 220), "Metal")
    soft(g, "box", "Seam", (3.64, 0.12, 0.1), (0, 5, 1.52), IRON, SP)
    for y in (3.6, 6.2):
        soft(g, "box", "Handle", (0.2, 1.4, 0.3), (-1.3, y, 1.66), IRON, "Metal")
    for x, y, c in ((0.3, 6.6, (250, 200, 60)), (0.9, 6, (90, 180, 250)), (0.2, 4.2, (240, 90, 80))):
        soft(g, "box", "Magnet", (0.5, 0.5, 0.06), T(x, y, 1.55) * RZ(12), c, SP)


def sink(g):
    counter(g, 6)
    soft(g, "box", "Basin", (2.6, 0.1, 1.8), (0, 3.32, 0.1), (60, 90, 110), "Glass")
    soft(g, "rod", "Tap", (0, 3.3, -0.9), (0, 4.6, -0.9), 0.24, STEEL)
    soft(g, "rod", "Tap", (0, 4.6, -0.9), (0, 4.5, 0.2), 0.24, STEEL)
    for i in range(3):
        soft(g, "cyl", "Plate", 0.1, 1, (2, 3.4 + i * 0.12, 0), WHITE, SP)


def dining(g):
    g.box("Top", (9, 0.4, 4.4), (0, 3, 0), WOOD, "Wood")
    for x in (-4, 4):
        g.box("Leg", (0.6, 2.8, 3.6), (x, 1.4, 0), WOOD, "Wood", solid=False)
    soft(g, "box", "Cloth", (3, 0.06, 4.6), (0, 3.24, 0), (170, 52, 44), "Fabric")
    for z in (-3.6, 3.6):
        g.box("Bench", (8, 0.4, 1.4), (0, 1.8, z), PLANK, "WoodPlanks", solid=False)
        soft(g, "box", "Leg", (7, 1.6, 0.4), (0, 0.9, z), WOOD, "Wood")
    for x in (-3, 0, 3):
        soft(g, "cyl", "Plate", 0.1, 1.3, (x, 3.3, 1.2), WHITE, SP)
        soft(g, "cyl", "Mug", 0.6, 0.5, (x + 0.9, 3.5, 1), (200, 120, 50), SP)


def pantry(g):
    shelf_big(g, PLANK)
    for i in range(7):
        tin(g, -2.8 + i * 0.95, 9.1, 0.2, ((196, 60, 44), (62, 116, 72), (214, 164, 48))[i % 3])


def bunk(g, c):
    b = lobby.bunk(g, T(0, 0, 0))


def wardrobe(g):
    for x in (-2.4, 0, 2.4):
        g.box("Locker", (2.3, 8, 2.4), (x, 4, 0), (76, 96, 88), "Metal")
        for y in (6.4, 6.8, 7.2):
            soft(g, "box", "Slot", (1.2, 0.12, 0.1), (x, y, 1.22), BLACK, SP)
        soft(g, "box", "Handle", (0.2, 0.9, 0.2), (x + 0.7, 4, 1.28), STEEL, "Metal")


def shower(g):
    g.box("Tray", (5, 0.4, 5), (0, 0.2, 0), WHITE, "Marble")
    for x in (-2.5, 2.5):
        g.box("Glass", (0.2, 8, 5), (x, 4.2, 0), (160, 210, 220), "Glass", t=0.5)
    g.box("Back", (5, 8, 0.2), (0, 4.2, -2.4), (120, 170, 180), "Marble")
    soft(g, "rod", "Pipe", (0, 4, -2.2), (0, 7.6, -2.2), 0.24, STEEL)
    soft(g, "cyl", "Head", 0.2, 1.2, (0, 7.6, -1.6), STEEL, "Metal")


def tv(g):
    g.box("Stand", (6, 2, 2), (0, 1, 0), WOOD, "Wood")
    g.box("Body", (5, 3.6, 1.6), (0, 3.8, 0), BLACK, SP)
    s = soft(g, "box", "Screen", (4.4, 3, 0.1), (0, 3.8, 0.84), (60, 130, 200), "Neon")
    soft(g, "box", "Hill", (4.36, 0.96, 0.14), (0, 2.82, 0.86), (70, 180, 90), "Neon")
    soft(g, "cyl", "Sun", 0.14, 0.8, (1.2, 4.6, 0.86), (255, 220, 90), "Neon", axis="z")
    for x in (-1, 1):
        soft(g, "rod", "Antenna", (0, 5.6, 0), (x * 1.6, 7.6, 0), 0.1, STEEL)


def workbench(g):
    g.box("Top", (9, 0.6, 3), (0, 3.2, 0), WOOD, "WoodPlanks")
    for x in (-4, 4):
        g.box("Leg", (0.7, 3, 2.6), (x, 1.5, 0), IRON, "Metal")
    g.box("Board", (9, 4.6, 0.3), (0, 6.4, -1.3), (74, 88, 82), "Metal")
    for i, (h, c) in enumerate(((1.8, (200, 60, 44)), (2.2, YELLOW), (1.6, STEEL), (2.4, (60, 110, 170)), (1.9, STEEL))):
        x = -3.4 + i * 1.7
        soft(g, "box", "Handle", (0.3, h * 0.6, 0.2), (x, 6, -1.0), c, SP)
        soft(g, "box", "Tool", (0.8, h * 0.4, 0.2), (x, 6 + h * 0.5, -1.0), STEEL, "Metal")
    g.box("Vice", (1.4, 1, 1.6), (2.8, 4, 0.4), (60, 100, 140), "Metal", solid=False)
    soft(g, "box", "Gun", (2.4, 0.3, 0.4), T(-1.4, 3.7, 0.3) * RY(14), IRON, "Metal")
    b = soft(g, "box", "Lamp", (3, 0.2, 0.6), (0, 9.2, -0.4), (255, 226, 170), "Neon")
    b.light("PointLight", (255, 220, 160), 0.8, 14)


def press(g):
    g.box("Base", (5, 2.4, 3.4), (0, 1.2, 0), (84, 98, 62), "Metal")
    for x in (-1.8, 1.8):
        g.box("Post", (0.7, 6, 0.9), (x, 5, 0), IRON, "Metal")
    g.box("Head", (4.6, 1.4, 2.4), (0, 7.6, 0), (84, 98, 62), "Metal")
    soft(g, "cyl", "Ram", 2.6, 1.2, (0, 5.8, 0), STEEL, "Metal")
    for i in range(9):
        soft(g, "cyl", "Round", 0.8, 0.3, (-1.6 + i * 0.4, 2.8, 1.2), (196, 150, 66), "Metal")
    g.box("Box", (2, 1.6, 1.6), (3.4, 0.8, 1.4), OLIVE, "Metal")


def lathe(g):
    g.box("Bed", (8, 2.6, 2.6), (0, 1.3, 0), (76, 110, 96), "Metal")
    g.box("Head", (2.4, 2.4, 2.4), (-2.8, 3.8, 0), (76, 110, 96), "Metal")
    soft(g, "cyl", "Chuck", 0.8, 1.7, (-1.2, 3.8, 0), STEEL, "Metal", axis="x")
    soft(g, "cyl", "Work", 3.2, 0.7, (0.8, 3.8, 0), (196, 150, 66), "Metal", axis="x")
    g.box("Tail", (1.2, 1.8, 1.6), (3.2, 3.5, 0), IRON, "Metal")
    for i in range(3):
        soft(g, "cyl", "Gear", 0.3, 1.3 - i * 0.2, (2.4 + i * 0.2, 0.2 + i * 0.3, 2.2), STEEL, "Metal")


def toolwall(g):
    g.box("Rack", (7, 7, 0.4), (0, 5, -1), PLANK, "WoodPlanks")
    for i in range(6):
        x = -2.8 + i * 1.12
        soft(g, "box", "Handle", (0.26, 2.6, 0.2), (x, 4 + (i % 2) * 0.8, -0.7), ((200, 60, 44), YELLOW, WOOD)[i % 3], "Wood")
        soft(g, "box", "Tool", (0.9, 0.6, 0.24), (x, 5.6 + (i % 2) * 0.8, -0.7), STEEL, "Metal")
    g.box("Chest", (4, 2.6, 2), (0, 1.3, 0.4), (190, 50, 42), "Metal")
    for y in (0.8, 1.5, 2.2):
        soft(g, "box", "Drawer", (3.6, 0.1, 0.1), (0, y, 1.44), IRON, "Metal")


def couch(g):
    g.box("Bed", (3.4, 2.4, 7.4), T(0, 1.2, 0), (196, 210, 206), "Metal")
    soft(g, "box", "Soft", (3.46, 0.6, 7.46), (0, 2.62, 0), (90, 170, 150), "Fabric", shadow=True)
    soft(g, "box", "Pillow", (2.6, 0.5, 1.4), (0, 3.1, -2.7), WHITE, "Fabric")
    soft(g, "rod", "Pole", (2.4, 0, -2.6), (2.4, 7.4, -2.6), 0.2, STEEL)
    soft(g, "box", "Drip", (0.8, 1.2, 0.3), (2.4, 7.1, -2.36), (220, 90, 90), "Glass", t=0.2)
    m = soft(g, "box", "Monitor", (0.3, 1.6, 2.2), (-2.6, 5, -2.4), BLACK, SP)
    m.sign("Right", [label("♥ 100", 0.1, 0.2, 0.8, 0.6, (120, 255, 150))], glow=1)
    soft(g, "rod", "Pole", (-2.7, 0, -2.4), (-2.7, 4.4, -2.4), 0.2, STEEL)
    use(g, "heal", 0, 3, 2)


def medcab(g):
    g.box("Body", (6, 7, 2), (0, 3.5, 0), WHITE, "Metal")
    for x in (-1.5, 1.5):
        soft(g, "box", "Glass", (2.6, 4, 0.1), (x, 4.6, 1.04), (170, 220, 220), "Glass", t=0.2)
    for s in ((1.8, 0.5, 0.12), (0.5, 1.8, 0.14)):
        soft(g, "box", "Cross", s, (0, 1.4, 1.06), (214, 48, 44), SP)
    for i in range(5):
        soft(g, "cyl", "Bottle", 1, 0.6, (-2.2 + i * 1.1, 7.5, 0), ((250, 130, 60), WHITE, (90, 170, 230))[i % 3], "Glass")


def lab(g):
    counter(g, 8, WHITE)
    for i, c in enumerate(((120, 255, 150), (255, 110, 200), (110, 190, 255))):
        x = -2.8 + i * 1.5
        soft(g, "ball", "Flask", 1.2, (x, 3.9, 0), c, "Glass", t=0.15)
        soft(g, "cyl", "Neck", 0.8, 0.4, (x, 4.7, 0), c, "Glass", t=0.3)
    g.box("Scope", (1, 1.8, 1.4), (2.6, 4.2, 0), (60, 64, 70), "Metal", solid=False)
    soft(g, "rod", "Tube", (2.6, 5, 0.3), (2.6, 6.2, -0.4), 0.6, BLACK, SP)


def water_filter(g, c):
    g.cyl("Tank", 8, 5, (0, 4.4, 0), c, "Metal")
    soft(g, "ball", "Dome", 5, (0, 8.4, 0), shade(c, 0.12), "Metal", shadow=True)
    for y in (1, 4.4, 7.8):
        soft(g, "cyl", "Ring", 0.4, 5.2, (0, y, 0), IRON, "Metal")
    w = soft(g, "box", "Gauge", (0.8, 5, 0.2), (0, 4.4, 2.56), (90, 200, 255), "Neon")
    soft(g, "rod", "Pipe", (2.4, 1.4, 0), (4.6, 1.4, 0), 0.7, (62, 96, 120), "Metal")
    soft(g, "rod", "Pipe", (0, 10, 0), (0, H, 0), 0.8, (62, 96, 120), "Metal")
    soft(g, "cyl", "Valve", 0.3, 1.5, (3.4, 2.2, 0), RED, "Metal")


def cistern(g):
    g.box("Pool", (8, 5, 5), (0, 2.5, 0), (90, 130, 150), "Glass", t=0.3)
    soft(g, "box", "Water", (7.6, 4, 4.6), (0, 2.1, 0), (50, 130, 190), "Glass", t=0.2)
    for x in (-4, 4):
        for z in (-2.5, 2.5):
            soft(g, "box", "Post", (0.4, 5.4, 0.4), (x, 2.7, z), IRON, "Metal")
    s = soft(g, "box", "Label", (4, 1.2, 0.1), (0, 3, 2.62), WHITE, SP)
    s.sign("Back", [label("ПИТЬЕВАЯ", 0.05, 0.1, 0.9, 0.8, (40, 100, 160))], glow=0.3)


def plants(g, crop):
    g.box("Box", (7, 1.6, 4), (0, 0.8, 0), PLANK, "WoodPlanks")
    soft(g, "box", "Earth", (6.6, 0.2, 3.6), (0, 1.62, 0), (74, 54, 38), "Ground")
    for i in range(4):
        for z in (-0.9, 0.9):
            x = -2.4 + i * 1.6
            for a in (0, 90):
                soft(g, "box", "Plant", (1.1, 1.5, 0.2), T(x, 2.4, z) * RY(a + 20 * i), (86, 156, 66), "Grass")
            soft(g, "ball", "Fruit", 0.5, (x + 0.3, 2.6, z + 0.3), crop)
    for x in (-3.2, 3.2):
        soft(g, "box", "Post", (0.24, 6, 0.24), (x, 4.4, 0), IRON, "Metal")
    b = soft(g, "box", "Grow", (6.6, 0.24, 1), (0, 7.3, 0), (255, 120, 230), "Neon")
    b.light("PointLight", (255, 130, 230), 0.5, 12)


def compost(g):
    g.box("Bin", (4, 4, 4), (0, 2, 0), (84, 98, 62), "WoodPlanks")
    soft(g, "box", "Top", (3.6, 0.4, 3.6), (0, 4, 0), (74, 54, 38), "Ground")
    g.cyl("Tank", 5, 2.6, (3.8, 2.5, 0), (60, 110, 160), "Metal")
    soft(g, "rod", "Hose", (3.8, 5, 0), (0, 4.4, 0), 0.3, BLACK, SP)


def station(g):
    counter(g, 9, (92, 78, 62))
    for x, w in ((-2.6, 3), (0.8, 3.2)):
        g.box("Radio", (w, 2.6, 2), (x, 4.6, -0.2), (70, 82, 74), "Metal", solid=False)
        soft(g, "box", "Scale", (w * 0.7, 0.6, 0.1), (x, 5.3, 0.84), (250, 210, 120), "Neon")
        for k in range(3):
            soft(g, "cyl", "Knob", 0.24, 0.5, (x - w * 0.28 + k * w * 0.28, 4.2, 0.9), BLACK, SP, axis="z")
    soft(g, "box", "Mic", (0.4, 1.4, 0.4), T(3.4, 4, 0.4) * RX(-20), IRON, "Metal")
    soft(g, "cyl", "Chair", 2, 2, (0, 1, 3), (120, 60, 50), "Metal")


def antenna(g):
    g.box("Base", (4, 1, 4), (0, 0.5, 0), CONCRETE)
    for a in range(4):
        soft(g, "rod", "Leg", RY(a * 90).point((1.6, 1, 1.6)), (0, 9, 0), 0.3, STEEL)
    soft(g, "cyl", "Mast", H - 1.4, 0.4, (0, H / 2 + 0.6, 0), STEEL)
    soft(g, "cyl", "Dish", 0.4, 4.4, T(0, 8.4, 1) * RX(24), WHITE, "Metal", axis="z")
    soft(g, "ball", "Light", 0.6, (0, H - 0.4, 0), RED, "Neon")


def cameras(g):
    g.box("Rack", (9, 8, 1), (0, 5, -0.6), IRON, "Metal")
    for i in range(3):
        for k in range(2):
            s = soft(g, "box", "Screen", (2.6, 2, 0.2), (-2.9 + i * 2.9, 4 + k * 2.6, 0.1), (24, 60, 54), "Neon")
            soft(g, "box", "Ground", (2.5, 0.64, 0.26), (-2.9 + i * 2.9, 3.36 + k * 2.6, 0.1), (40, 110, 90), "Neon")
            soft(g, "box", "Shape", (0.4, 0.9, 0.32), (-3.5 + i * 3 + k * 0.4, 3.9 + k * 2.6, 0.1), (120, 255, 190), "Neon")
    g.box("Desk", (9, 0.4, 2.6), (0, 2.6, 1), (92, 78, 62), "Wood")


def beacon(g):
    g.cyl("Base", 1, 4, (0, 0.5, 0), YELLOW, "Metal")
    g.cyl("Body", 4, 2, (0, 3, 0), IRON, "Metal")
    b = soft(g, "cyl", "Lamp", 1.6, 1.8, (0, 5.8, 0), (255, 120, 40), "Neon")
    b.light("PointLight", (255, 130, 50), 0.9, 14)
    soft(g, "cyl", "Cap", 0.4, 2.2, (0, 6.8, 0), IRON, "Metal")


def rack(g):
    g.box("Back", (10, 8, 0.4), (0, 5, -1), (66, 78, 54), "Metal")
    for i in range(5):
        x = -4 + i * 2
        soft(g, "box", "Stock", (0.4, 1.8, 0.4), (x, 3.4, -0.5), (146, 84, 42), "Wood")
        soft(g, "box", "Body", (0.44, 1.6, 0.5), (x, 5, -0.5), IRON, "Metal")
        soft(g, "cyl", "Barrel", 2.4, 0.2, (x, 6.9, -0.5), BLACK, "Metal")
    g.box("Shelf", (10.1, 1.2, 2), (0, 1.8, 0), IRON, "Metal")
    use(g, "shop", 0, 4, 2)


def ammo_store(g):
    for x, y, c in ((-2.4, 0, OLIVE), (2.4, 0, OLIVE), (0, 2, (84, 98, 62)), (0, 4, OLIVE)):
        g.box("Case", (4.4, 1.9, 3), (x, y + 0.95, 0), c, "Metal")
        s = soft(g, "box", "Label", (2.4, 0.9, 0.1), (x, y + 0.9, 1.54), shade(c, -0.4), SP)
        s.sign("Back", [label("ПАТРОНЫ", 0.04, 0.1, 0.92, 0.8, (226, 210, 150))], glow=0.2)


def armor(g):
    for x in (-2.4, 2.4):
        soft(g, "cyl", "Stand", 5, 0.4, (x, 2.5, 0), IRON)
        g.box("Vest", (2.6, 2.8, 1.4), (x, 5, 0), (54, 64, 48), "Fabric")
        for k in (-0.7, 0.7):
            soft(g, "box", "Pouch", (0.9, 0.8, 0.4), (x + k, 4.4, 0.86), (70, 82, 60), "Fabric")
        soft(g, "ball", "Helmet", 1.9, (x, 7.4, 0), (54, 64, 48), "Metal", shadow=True)
    g.box("Base", (8, 0.4, 3), (0, 0.2, 0), IRON, "Metal")


def batteries(g):
    for i in range(3):
        for k in range(2):
            x, y = -2.7 + i * 2.7, 0.2 + k * 3.2
            g.box("Cell", (2.4, 2.8, 2.8), (x, y + 1.4, 0), (40, 46, 54), SP)
            soft(g, "box", "Band", (2.44, 0.5, 2.84), (x, y + 2.3, 0), (40, 130, 210), "Neon")
            soft(g, "cyl", "Pole", 0.3, 0.4, (x - 0.6, y + 2.95, 0.6), RED, "Metal")
            soft(g, "cyl", "Pole", 0.3, 0.4, (x + 0.6, y + 2.95, 0.6), YELLOW, "Metal")
    soft(g, "rod", "Cable", (-3, 6.6, 0.6), (3, 6.6, 0.6), 0.2, RED, SP)


def solar(g):
    """the switchboard inside; the panels stand on the hill"""
    panel(g, 6, 4)
    o = g.model("Outside", CF())
    o.at = CF()
    for i in range(4):
        x = -24 + i * 12
        m = o.model("Solar", T(x, 21, 1.6 if False else -1))
        m.box("Panel", (10, 0.4, 6), T(0, 3, 0) * RX(34), (34, 60, 130), "Glass", refl=0.1, solid=False)
        soft(m, "box", "Frame", (10.4, 0.3, 6.4), T(0, 2.8, -0.1) * RX(34), STEEL, "Metal")
        soft(m, "box", "Leg", (0.4, 3, 0.4), (0, 1.4, -1), IRON, "Metal")


def windmill(g):
    generator(g, (90, 150, 160), 0.9)
    o = g.model("Outside", CF())
    o.at = CF()
    for x in (-44, 44):
        m = o.model("Wind", T(x, 30, -8))
        m.cyl("Mast", 26, 1.2, (0, 13, 0), WHITE, "Metal", solid=False)
        soft(m, "box", "Head", (1.6, 1.6, 4), (0, 26, 0.6), WHITE, "Metal")
        b = m.model("Blades", T(0, 26, 3))
        b.box("Axis", (0.6, 0.6, 0.6), (0, 0, 0), IRON, "Metal", solid=False)
        for a in (0, 120, 240):
            soft(b, "box", "Blade", (1.1, 11, 0.3), RZ(a) * T(0, 6, 0), WHITE, "Metal", shadow=True)


def treadmill(g):
    g.box("Deck", (3.4, 0.7, 7), (0, 0.4, 0), IRON, "Metal")
    soft(g, "box", "Belt", (2.6, 0.1, 6.4), (0, 0.8, 0), BLACK, SP)
    for x in (-1.6, 1.6):
        soft(g, "rod", "Post", (x, 0.6, -3), (x, 5, -3.4), 0.3, STEEL)
        soft(g, "rod", "Rail", (x, 4, -3.2), (x, 4, -0.6), 0.3, YELLOW)
    s = soft(g, "box", "Screen", (3, 1.6, 0.3), T(0, 5.2, -3.4) * RX(-20), BLACK, SP)
    s.sign("Back", [label("БЕГИ", 0.1, 0.15, 0.8, 0.7, (120, 255, 150))], glow=1)


def weights(g):
    g.box("Bench", (2.4, 1.4, 6), (0, 1.4, 0), (190, 50, 42), "Fabric")
    for x in (-1.9, 1.9):
        soft(g, "box", "Post", (0.4, 5.4, 0.4), (x, 2.7, -2.2), IRON, "Metal")
    soft(g, "cyl", "Bar", 9, 0.3, (0, 5.4, -2.2), STEEL, "Metal", axis="x")
    for s in (-1, 1):
        for k, d in enumerate((3, 2.6, 2)):
            soft(g, "cyl", "Plate", 0.5, d, (s * (3 + k * 0.6), 5.4, -2.2), ((190, 50, 42), BLACK, YELLOW)[k], "Metal", axis="x", shadow=True)


def bag(g):
    soft(g, "rod", "Chain", (0, H, 0), (0, 9, 0), 0.24, STEEL)
    g.cyl("Bag", 6, 2.6, (0, 6, 0), (180, 48, 40), "Fabric")
    for y in (3.4, 8.6):
        soft(g, "cyl", "Band", 0.6, 2.7, (0, y, 0), BLACK, SP)
    soft(g, "box", "Mat", (8, 0.3, 6), (0, 0.16, 0), (60, 110, 170), "Fabric")


def drill(g, c):
    g.box("Frame", (5, 1, 5), (0, 0.5, 0), IRON, "Metal")
    for x in (-2, 2):
        g.box("Post", (0.6, 10, 0.6), (x, 5, 0), c, "Metal")
    g.box("Motor", (3.4, 3, 3), (0, 8.4, 0), c, "Metal")
    for i in range(6):
        soft(g, "cyl", "Screw", 0.8, 2.4 - i * 0.3, (0, 6.4 - i * 0.9, 0), STEEL if i % 2 else IRON, "Metal")
    for i in range(6):
        a = i * 1.05
        soft(g, "box", "Ore", (1.2, 1, 1.1), T(math.cos(a) * 3, 0.5, math.sin(a) * 3) * RY(i * 40) * RZ(20), (250, 196, 52) if i % 2 else (96, 90, 84), "Slate")


def reactor(g):
    g.cyl("Pit", 1.2, 13, (0, 0.6, 0), DARK, "Metal")
    g.cyl("Core", 8, 6, (0, 5, 0), (90, 110, 104), "Metal")
    b = soft(g, "cyl", "Glow", 5, 6.2, (0, 5, 0), (110, 255, 170), "Neon")
    b.light("PointLight", (110, 255, 170), 1.6, 30)
    for i in range(8):
        soft(g, "box", "Rib", (0.8, 8.4, 0.8), RY(i * 45) * T(0, 5, 3.2), IRON, "Metal", shadow=True)
    soft(g, "cyl", "Cap", 1.4, 7, (0, 9.6, 0), YELLOW, "Metal", shadow=True)
    for i in range(4):
        soft(g, "rod", "Pipe", RY(i * 90 + 45).point((2, 10, 0)), RY(i * 90 + 45).point((5.8, H, 0)), 1, RUST)
    radiation(g, T(0, 5, 3.3), 2.6)


def cooling(g):
    g.box("Body", (8, 6, 4), (0, 3, 0), (110, 130, 140), "Metal")
    for x in (-2, 2):
        soft(g, "cyl", "Fan", 0.3, 3.2, (x, 3.2, 2.05), BLACK, "Metal", axis="z")
        for a in (0, 60, 120):
            soft(g, "box", "Blade", (2.9, 0.5, 0.2), T(x, 3.2, 2.2) * RZ(a), STEEL, "Metal")
    soft(g, "rod", "Pipe", (-4, 5, 0), (-6.6, 5, 0), 0.8, (90, 180, 250), "Neon")


# ---- the hall
def map_table(g):
    g.box("Table", (8, 3, 5), (0, 1.5, 0), WOOD, "Wood")
    soft(g, "box", "Map", (7.4, 0.1, 4.4), (0, 3.06, 0), (190, 178, 132), SP)
    for x, z, w, d, c in ((-2.4, -1, 1.6, 1, (140, 78, 60)), (1.6, -1.2, 2, 0.8, (110, 122, 122)), (-1.2, 1.1, 1.2, 1.2, (84, 130, 60)), (2.4, 1, 1, 1.4, (60, 110, 170))):
        soft(g, "box", "House", (w, 0.3, d), (x, 3.2, z), c, SP)
    soft(g, "box", "Road", (0.4, 0.05, 4.4), (0.3, 3.12, 0), IRON, SP)
    soft(g, "cyl", "Pin", 0.9, 0.16, (1.6, 3.7, -1.2), RED, "Neon")
    b = soft(g, "box", "Lamp", (4, 0.3, 1.2), (0, 9, 0), (255, 226, 170), "Neon")
    b.light("SpotLight", (255, 226, 170), 2, 16, angle=80)
    use(g, "map", 0, 4, 0)


def hall_lamps(g):
    for z in (-24, -37, -50):
        for x in (-13, 13):
            lamp(g, x, H - 0.4, z, 0, power=1.3, reach=30)
    lamp(g, 0, H - 0.4, -9, 0, power=1.3, reach=30)


def sofa(g):
    g.box("Seat", (9, 1.6, 3.4), (0, 0.9, 0), (120, 62, 52), "Fabric")
    g.box("Back", (9, 3.6, 1), (0, 2.4, -1.5), (106, 54, 46), "Fabric")
    for x in (-4.6, 4.6):
        g.box("Arm", (1, 2.6, 3.6), (x, 1.4, 0), (106, 54, 46), "Fabric")
    for x, c in ((-2.6, (214, 164, 48)), (2.4, (70, 110, 150))):
        soft(g, "box", "Pillow", (1.8, 1.6, 0.6), T(x, 2.4, -0.7) * RX(-14) * RZ(10), c, "Fabric")
    soft(g, "box", "Rug", (12, 0.08, 7), (0, 0.24, 3), (150, 110, 70), "Fabric")


def jukebox(g):
    g.box("Body", (4, 5.4, 2.6), (0, 2.7, 0), (150, 60, 40), "Wood")
    g.cyl("Top", 2.6, 4, (0, 5.4, 0), (150, 60, 40), "Wood", axis="z", solid=False)
    for i, c in enumerate(((255, 90, 90), (255, 200, 70), (90, 230, 140))):
        soft(g, "cyl", "Arc", 0.2 + i * 0.05, 3.6 - i * 0.7, (0, 5.4, 1.24), c, "Neon", axis="z")
    soft(g, "box", "Grill", (3, 2, 0.1), (0, 1.8, 1.32), (240, 190, 90), "Fabric")


# ---- the street in front of the gate
def spikes(g):
    for s in (-1, 1):
        for i in range(4):
            x = s * (11 + i * 4)
            soft(g, "box", "Beam", (3.6, 0.5, 0.5), (x, 0.6, 9), WOOD, "Wood", shadow=True)
            for k in range(3):
                soft(g, "rod", "Spike", (x - 1.2 + k * 1.2, 0.3, 8.6), (x - 1.2 + k * 1.2, 2.6, 11.4), 0.36, PLANK, "Wood", shadow=True)
    for i in range(5):
        soft(g, "box", "Plate", (2.4, 0.16, 2.4), T(-5 + i * 2.5, 0.2, 11 + (i % 2) * 2.4), IRON, "Metal")
        for k in range(4):
            soft(g, "rod", "Nail", (-5.7 + i * 2.5 + (k % 2) * 1.3, 0.2, 10.4 + (i % 2) * 2.4 + (k // 2) * 1.2), (-5.7 + i * 2.5 + (k % 2) * 1.3, 1, 10.4 + (i % 2) * 2.4 + (k // 2) * 1.2), 0.16, STEEL)


def wire(g):
    for s in (-1, 1):
        for i in range(6):
            x = s * (12 + i * 3.4)
            soft(g, "rod", "Post", (x, 0, 16), (x, 4, 16), 0.3, IRON)
            for y in (1, 2.2, 3.4):
                for q in (-14, 14):
                    soft(g, "box", "Wire", (3.6, 0.12, 0.12), T(x + s * 1.7, y, 16) * RZ(q), STEEL, "Metal")
    for i in range(4):
        soft(g, "cyl", "Coil", 0.5, 2, (-4.5 + i * 3, 0.8, 16.4), STEEL, "Metal", axis="x", t=0.4)


def turret(g, x, y, z=0.6):
    m = g.model("Turret", T(x, y, z))
    m.box("Base", (3, 0.8, 3), (0, 0.4, 0), IRON, "Metal", solid=False)
    h = m.model("Head", T(0, 2, 0) * RY(180))
    h.box("Joint", (0.4, 0.4, 0.4), (0, 0, 0), BLACK, SP, solid=False)
    soft(h, "box", "Body", (2, 1.6, 2.6), (0, 0, 0), (96, 110, 72), "Metal", shadow=True)
    for q in (-0.5, 0.5):
        soft(h, "cyl", "Barrel", 2.8, 0.4, (q, 0.1, -2.4), BLACK, "Metal", axis="z")
    soft(h, "ball", "Eye", 0.6, (0, 0.8, -1.2), RED, "Neon")
    soft(h, "box", "Ammo", (1, 1.2, 1.4), (1.5, -0.1, 0.4), OLIVE, "Metal")


def floodlights(g):
    for s in (-1, 1):
        m = g.model("Flood", T(s * 28.5, 23, 1.6))
        soft(m, "box", "Leg", (0.5, 2, 0.5), (0, 0.8, 0), IRON, "Metal")
        soft(m, "box", "Case", (4, 2.6, 1.2), T(0, 2.8, 0.4) * RX(28), IRON, "Metal")
        b = soft(m, "box", "Bulb", (3.6, 2.2, 0.2), T(0, 2.6, 1.05) * RX(28), (255, 250, 230), "Neon")
        b.light("SpotLight", (255, 248, 226), 5, 60, angle=80, face="Back", shadows=True)


def flame(g):
    for s in (-1, 1):
        m = g.model("Flame", T(s * 9, 0, 3.4))
        soft(m, "cyl", "Tank", 3, 1.6, (s * 1.4, 1.6, -0.6), RUST, "Metal")
        soft(m, "rod", "Pipe", (s * 1.4, 2.6, -0.6), (0, 2.6, 1.4), 0.5, IRON)
        soft(m, "cyl", "Nozzle", 1, 0.9, (0, 2.6, 1.6), BLACK, "Metal", axis="z")
        soft(m, "ball", "Pilot", 0.5, (0, 2.6, 2.2), (255, 150, 50), "Neon")


COPPER, BLUE, GREEN2 = (170, 104, 62), (74, 118, 150), (84, 130, 96)
THINGS = {
    "storage": [("shelf1", LEFT(-9), lambda g: shelf_big(g, STEEL)), ("shelf2", RIGHT(-9), lambda g: shelf_big(g, STEEL)), ("shelf3", LEFT(3), lambda g: shelf_big(g, PLANK)),
                ("shelf4", RIGHT(3), lambda g: shelf_big(g, PLANK)), ("pallet", BACK(0), pallet), ("safe", RIGHT(13), safe)],
    "generator": [("gen1", LEFT(4), gen1), ("panel", BACK(0), panel), ("tank", RIGHT(5), tank), ("gen2", LEFT(-8), lambda g: generator(g, (62, 110, 150), 1.25)),
                  ("gen3", RIGHT(-7), lambda g: generator(g, (150, 60, 50), 1.5))],
    "kitchen": [("stove", LEFT(-6), stove), ("fridge", LEFT(3), fridge), ("sink", RIGHT(-6), sink), ("dining", MID(5), dining), ("pantry", BACK(0), pantry)],
    "bedroom": [("bunk1", LEFT(-8), lambda g: bunk(g, 0)), ("bunk2", RIGHT(-8), lambda g: bunk(g, 1)), ("wardrobe", BACK(0), wardrobe), ("shower", RIGHT(8), shower), ("tv", LEFT(8), tv)],
    "workshop": [("bench", BACK(0), workbench), ("press", LEFT(-4), press), ("lathe", RIGHT(-4), lathe), ("toolwall", LEFT(9), toolwall)],
    "medbay": [("couch", LEFT(-4), couch), ("medcab", BACK(0), medcab), ("lab", RIGHT(-2), lab)],
    "water": [("filter1", LEFT(-8), lambda g: water_filter(g, BLUE)), ("filter2", RIGHT(-8), lambda g: water_filter(g, GREEN2)), ("filter3", LEFT(6), lambda g: water_filter(g, COPPER)), ("cistern", RIGHT(6), cistern)],
    "farm": [("crop1", LEFT(-11), lambda g: plants(g, (238, 200, 62))), ("crop2", RIGHT(-11), lambda g: plants(g, (240, 140, 50))), ("crop3", LEFT(-2), lambda g: plants(g, (196, 158, 104))),
             ("crop4", RIGHT(-2), lambda g: plants(g, (206, 52, 44))), ("crop5", LEFT(7), lambda g: plants(g, (186, 204, 84))), ("crop6", RIGHT(7), lambda g: plants(g, (250, 150, 40))), ("compost", BACK(0), compost)],
    "radio": [("station", BACK(0), station), ("cameras", LEFT(-3), cameras), ("antenna", RIGHT(-6), antenna), ("beacon", RIGHT(7), beacon)],
    "armory": [("rack", BACK(0), rack), ("ammostore", LEFT(-3), ammo_store), ("armor", RIGHT(-3), armor)],
    "battery": [("batt1", LEFT(-7), batteries), ("batt2", RIGHT(-7), batteries), ("solar", BACK(0), solar), ("wind", LEFT(6), windmill)],
    "gym": [("treadmill", LEFT(-4), treadmill), ("weights", RIGHT(-4), weights), ("bag", BACK(0), bag)],
    "mine": [("drill1", LEFT(-7), lambda g: drill(g, YELLOW)), ("drill2", RIGHT(-7), lambda g: drill(g, (70, 120, 160))), ("drill3", MID(-6), lambda g: drill(g, (170, 60, 46)))],
    "reactor": [("core", (T(0, 0, -6), (0, 4.4)), reactor), ("control", LEFT(9), lambda g: panel(g, 8, 6)), ("cooling", RIGHT(9), cooling)],
}
# in the hall and in front of the gate: frame, the place of the pad in the world
HALL_THINGS = [
    ("map", T(15.4, 0, -39.4), (9.8, -39.4), map_table), ("lamps", CF(), (-10.4, -35), hall_lamps), ("sofa", T(-20.4, 0, -40) * RY(90), (-12.6, -42), sofa),
    ("jukebox", T(23, 0, -45.6) * RY(-90), (17.6, -45.6), jukebox),
    ("spikes", CF(), (-12, -9.6), spikes), ("wire", CF(), (-18, -9.6), wire), ("turret1", CF(), (12, -9.6), lambda g: turret(g, -14, 20.9)), ("turret2", CF(), (18, -9.6), lambda g: turret(g, 14, 20.9)),
    ("flood", CF(), (-12, -14.2), floodlights), ("flame", CF(), (-18, -14.2), flame), ("turret3", CF(), (12, -14.2), lambda g: turret(g, -24, 20.9)), ("turret4", CF(), (18, -14.2), lambda g: turret(g, 24, 20.9)),
]
# things with many levels: only a pad and a small board
LEVELS = [("gate", (8.4, -20.8)), ("pack", (-12.4, -22.6)), ("damage", None), ("health", None), ("price", (15, -33.4))]


def pad(g, name, at):
    m = g.box("Pad_" + name, (5, 0.3, 5), at * T(0, 0.26, 0), (70, 200, 90), "Neon", t=1, solid=False, shadow=False)


def builds(root):
    out = Node("Folder", "Builds")
    pads = root.folder("Pads")
    for i, r in enumerate(ROOMS):
        f = room_frame(i)
        side = -1 if i % 2 == 0 else 1
        pad(pads, r, T(side * 3.9, 0, f.p[2]))
        # the room itself: floor, paint, lamps
        m = out.add(Node("Model", r, f))
        c = WALLS.get(r, (120, 122, 112))
        soft(m, "box", "Floor", (26.6, 0.12, 35), (0, 0.15, 0), FLOOR.get(r, (112, 112, 106)), {"kitchen": "Marble", "bedroom": "WoodPlanks", "farm": "Ground", "mine": "Slate", "gym": "Fabric"}.get(r, "DiamondPlate" if r in ("generator", "reactor", "battery") else "Concrete"))
        for s in (-1, 1):
            soft(m, "box", "Paint", (0.08, 6, 34.8), (s * 13.44, 3.2, 0), c, "Concrete")
            soft(m, "box", "Line", (0.1, 0.3, 34.8), (s * 13.41, 6.3, 0), YELLOW, SP)
        soft(m, "box", "Paint", (26.8, 6, 0.1), (0, 3.2, -17.44), c, "Concrete")
        lamp(m, 0, H - 0.4, -8, 0, (255, 240, 216), 1.4, 36)
        lamp(m, 0, H - 0.4, 8, 0, (255, 240, 216), 1.4, 36)
        for name, (at, (px, pz)), fn in THINGS[r]:
            fn(out.add(Node("Model", name, f * at)))
            pad(pads, name, f * T(px, 0, pz))
    for name, at, (px, pz), fn in HALL_THINGS:
        fn(out.add(Node("Model", name, at)))
        pad(pads, name, T(px, 0, pz))
    for name, p in LEVELS:
        if p:
            pad(pads, name, T(p[0], 0, p[1]))
    pad(pads, "damage", room_frame(ROOMS.index("workshop")) * T(6.4, 0, -10.4))
    pad(pads, "health", room_frame(ROOMS.index("medbay")) * T(5.6, 0, 8))
    return out


def build():
    root = Node("Folder", "Shelter")
    shell(root)
    gate(root)
    plugs(root)
    start(root)
    return root, builds(root)


if __name__ == "__main__":
    from scene import PARTS, walk
    r, b = build()
    n = lambda q: sum(x.cls in PARTS for x, _, _ in walk(q))
    print({c.name: n(c) for c in r.children}, n(b))
    print({c.name: n(c) for c in b.children})
