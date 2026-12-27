"""Bigger places of the city: private houses with their yards, the park, the mall, the works, the ground in front of the bunker."""
import math

import arch
from arch import (BLUE, CLOTH, CONCRETE, DARK, GREEN, HOLE, IRON, MOSS, PANES, PLANK, RED, RUST, SP, STEEL, TAR, WHITE, WOOD, YELLOW, balcony, bed, bench, cabinet, cased, conditioner, cornice, crate, dish, face,
                  flat_roof, heap, ivy, lift_room, pick, rnd, seed, shade, shop, soft, spot, stand, table, vary, wall, water_tank, window)
from props import LEAF, bin_, block, bush, car, dumpster, fence, hedge, hedgehog, lamp, litter, park_lamp, power_pole, sandbags, tree, truck, tuft, wire
from scene import CF, RX, RY, RZ, T, label


# ================================================================ private houses
def shell(g, w, d, h, front, back, left, right, c, mat="Concrete", trim=None, floor=(118, 92, 66), thick=0.8):
    g.box("Base", (w + 0.8, 0.7, d + 0.8), (0, 0.1, 0), (118, 114, 106), "Slate", shadow=False)
    g.box("Floor", (w - 0.4, 0.2, d - 0.4), (0, 0.52, 0), floor, "WoodPlanks", shadow=False)
    trim = trim or WHITE
    for at, long, holes in ((T(0, 0.4, d / 2 - thick / 2), w, front), (T(0, 0.4, -d / 2 + thick / 2) * RY(180), w, back),
                            (T(-w / 2 + thick / 2, 0.4, 0) * RY(-90), d - 2 * thick, left), (T(w / 2 - thick / 2, 0.4, 0) * RY(90), d - 2 * thick, right)):
        wall(g, at, long, h, holes, c, mat, thick=thick, trim=trim)


def pitched(g, w, d, y, rise, c, over=1.8, wallc=WHITE, mat="Slate", holes=1, turn=0, matw="Concrete"):
    """a roof with its crest along X, with laths, a gutter, moss and a hole or two"""
    r = g.model("RoofPart", T(0, y, 0) * RY(turn))
    half = d / 2 + over
    a, long = math.degrees(math.atan2(rise, half)), math.hypot(rise, half)
    low = over * rise / half
    for s in (-1, 1):
        f = r.model("Slope", T(0, rise - low, 0) * RX(s * a) if s > 0 else T(0, rise - low, 0) * RY(180) * RX(a))
        f.box("Roof", (w + 2 * over, 0.45, long + 0.2), (0, 0.2, long / 2), c, mat)
        n = max(3, round(long / 3.2))
        for i in range(1, n + 1):
            soft(f, "box", "Lath", (w + 2 * over + 0.1, 0.16, 0.3), (0, 0.48, i * long / n - 0.3), shade(c, -0.18), mat)
        for _ in range(holes):
            if rnd.random() < 0.75:
                q = rnd.uniform(2.4, 4.6)
                soft(f, "box", "Hole", (q, 0.5, q * 0.8), T(rnd.uniform(-0.34, 0.34) * w, 0.22, rnd.uniform(0.3, 0.7) * long) * RY(rnd.uniform(-20, 20)), HOLE, SP)
        for _ in range(2):
            soft(f, "box", "Leaf2", (rnd.uniform(2, 5), 0.2, rnd.uniform(1.4, 3)), T(rnd.uniform(-0.4, 0.4) * w, 0.46, rnd.uniform(0.2, 0.95) * long) * RY(rnd.uniform(0, 40)), MOSS, "Grass")
        soft(f, "box", "Gutter", (w + 2 * over + 0.3, 0.5, 0.5), (0, -0.1, long + 0.2), IRON, "Metal")
    soft(r, "box", "Crest", (w + 2 * over + 0.2, 0.5, 1), (0, rise - low + 0.5, 0), shade(c, -0.25), mat)
    peak = rise - low
    for s in (-1, 1):
        for q in (0, 180):
            r.wedge("Gable", (0.8, peak, d / 2), T(s * (w / 2 - 0.4), peak / 2, d / 4 * (1 if q else -1)) * RY(q), wallc, matw, solid=False)
        f = r.model("Top", T(s * w / 2, 0, 0) * RY(90 * s))
        if peak > 5:
            cased(f, 0, peak * 0.4, 2.6, min(3.4, peak * 0.42), WHITE, 0.02, ruin=0.4, cross=1)
    return r


def chimney(g, x, z, y, h=6):
    g.box("Chimney", (2.2, h, 2.2), (x, y + h / 2, z), (136, 78, 62), "Brick", solid=False)
    soft(g, "box", "Chimney", (2.7, 0.5, 2.7), (x, y + h, z), (108, 104, 98), "Concrete")


def rooms(g, w, d, n=4):
    """what is inside: a wall across, a bedroom, a kitchen, a living room"""
    m = g.model("Inside", T(0, 0.6, 0))
    paper = pick(((176, 160, 128), (138, 152, 142), (168, 138, 122), (156, 158, 170)))
    wall(m, T(w * 0.1, 0, 0) * RY(90), d - 1.8, 9.6, ((d * 0.16, 4.4, 0, 7.8),), paper, thick=0.5, trim=(150, 128, 100))
    x1, x2 = -w / 2 + 1, w * 0.1 - 0.4                                     # the big room
    x3, x4 = w * 0.1 + 0.4, w / 2 - 1
    s = m.model("Sofa", T(x1 + 3.6, 0, -d / 2 + 2.6))
    c = pick(((92, 112, 90), (130, 72, 62), (84, 96, 124), (150, 130, 100)))
    s.box("Seat", (6.6, 1.5, 2.8), (0, 0.8, 0), c, "Fabric")
    s.box("Back", (6.8, 2.8, 0.8), (0, 2, -1.5), shade(c, -0.1), "Fabric", solid=False)
    for k in (-1, 1):
        soft(s, "box", "Arm", (0.7, 2.2, 3.1), (k * 3.5, 1.3, 0.1), shade(c, -0.14), "Fabric")
    spot(s, 1, 1.6, 0.2)
    soft(m, "box", "Rug", (8, 0.08, 6), T((x1 + x2) / 2, 0.06, 0) * RY(rnd.uniform(-8, 8)), pick(((136, 58, 52), (76, 92, 122), (150, 126, 84))), "Fabric")
    table(m, T(x1 + 3, 0, d / 2 - 5.4), 3.8, 3, spots=1, kind="Food")
    for k in (-1, 1):
        soft(m, "box", "Chair", (1.5, 0.3, 1.5), T(x1 + 3 + k * 3.2, 1.6, d / 2 - 5.4) * RZ(0 if k > 0 else 0), WOOD, "Wood")
        soft(m, "box", "Chair", (1.4, 1.5, 1.2), (x1 + 3 + k * 3.2, 0.8, d / 2 - 5.4), shade(WOOD, -0.2), "Wood")
    if (x2 - x1) > 13:
        cabinet(m, T(x2 - 2.6, 0, -d / 2 + 2.2), 3.4, 6, kind="Tool")
    bed(m, T(x4 - 2.2, 0, -d / 2 + 5), pick(((92, 110, 140), (140, 74, 66), (96, 122, 84))))
    k = m.model("Kitchen", T(x4 - 1.1, 0, d / 2 - 5.6) * RY(-90))
    k.box("Counter", (6.4, 3, 2), (0, 1.5, 0), (198, 192, 178), "Wood")
    soft(k, "box", "Top", (6.6, 0.24, 2.2), (0, 3.1, 0), (92, 84, 76), "Slate")
    soft(k, "box", "Cupboard", (6, 2.4, 1.4), (0, 7.2, -0.3), (186, 178, 160), "Wood")
    k.box("Fridge", (2.4, 6, 2.2), (-4.6, 3, 0), (212, 212, 204), "Metal")
    spot(k, 1.6, 3.3, 0, pick(("Food", "Drink")))
    spot(m, x3 + 1.6, 0.05, -d / 2 + 2, pick(("Med", "", "Tool")))
    for _ in range(4):
        soft(m, "box", "Litter", (rnd.uniform(0.6, 1.6), 0.06, rnd.uniform(0.6, 1.4)), T(rnd.uniform(-0.4, 0.4) * w, 0.06, rnd.uniform(-0.3, 0.3) * d) * RY(rnd.uniform(0, 90)), pick(((190, 186, 170), (120, 92, 66))), SP)


def steps(g, x, z, w=6, deep=4, roof=True, c=WHITE):
    p = g.model("Porch", T(x, 0, z))
    p.box("Step", (w, 0.62, deep), (0, 0.31, deep / 2), (136, 132, 124), "Concrete")
    soft(p, "box", "Step", (w - 1, 0.3, 1.2), (0, 0.15, deep + 0.6), (128, 124, 116), "Concrete")
    if roof:
        for s in (-1, 1):
            p.box("Post", (0.5, 8.4, 0.5), (s * (w / 2 - 0.4), 4.8, deep - 0.5), c, "Wood")
        for s in (-1, 1):
            soft(p, "box", "Roof", (w / 2 + 1.2, 0.35, deep + 0.8), T(s * (w / 4 + 0.1), 9.9, deep / 2) * RZ(-s * 24), (92, 66, 56), "Slate", shadow=True)


def house(g, kind="brick", c=None, roof=None):
    """the front looks along +Z, the plot is about 28 x 22"""
    roof = roof or pick(((112, 58, 46), (84, 72, 66), (70, 84, 92), (96, 78, 58), (74, 88, 70)))
    if kind == "brick":
        c = c or pick(((164, 106, 82), (178, 134, 96), (150, 96, 80)))
        w, d = 26, 22
        shell(g, w, d, 10, ((-6, 6, 3, 7.8), (2, 4.6, 0, 7.8), (9, 4.4, 3, 7.8)), ((-6, 6, 3, 7.8), (8, 4, 3, 7.8)), ((0, 5, 3, 7.8),), ((4, 4.6, 0, 7.8),), c, "Brick")
        rooms(g, w, d)
        pitched(g, w, d, 10.4, 9, roof, wallc=c, matw="Brick")
        chimney(g, 6, -4, 15)
        steps(g, 2, d / 2)
        a = g.model("Garage", T(-19, 0, -1))
        wall(a, T(0, 0, -8.6) * RY(180), 12, 8.4, (), c, "Brick", thick=0.8)
        wall(a, T(-5.6, 0, 0) * RY(90), 16.4, 8.4, (), c, "Brick", thick=0.8)
        a.box("Lintel", (12, 1.6, 0.8), (0, 7.6, 8.4), c, "Brick")
        a.box("Roof", (13, 0.6, 18.4), T(0.2, 8.8, 0) * RZ(-3), shade(roof, -0.1), "CorrodedMetal")
        a.box("Floor", (11, 0.2, 17), (0, 0.12, 0), (116, 114, 108), "Concrete", shadow=False, solid=False)
        soft(a, "box", "Gate", (5.4, 6.6, 0.24), T(-7.6, 3.5, 10.4) * RY(58), (96, 112, 104), "CorrodedMetal", shadow=True)
        table(a, T(0, 0, -6.6), 7, 2.4, spots=2, kind="Tool")
    elif kind == "two":
        c = c or pick(((212, 196, 158), (196, 206, 196), (216, 180, 150), (190, 200, 214)))
        w, d = 24, 20
        shell(g, w, d, 10.4, ((-6.5, 5, 3, 7.8), (2, 4.6, 0, 7.8), (8.4, 4, 3, 7.8)), ((-6, 5, 3, 7.8), (6, 5, 3, 7.8)), ((0, 5, 3, 7.8),), ((0, 5, 3, 7.8),), c)
        rooms(g, w, d)
        g.box("Upper", (w, 9.6, d), (0, 15.8, 0), shade(c, 0.05), "Concrete")
        soft(g, "box", "Belt", (w + 0.7, 0.7, d + 0.7), (0, 10.9, 0), WHITE, "Concrete", shadow=True)
        for side, cols in ((0, 3), (180, 3), (90, 2), (-90, 2)):
            span, off = (w, d / 2) if side in (0, 180) else (d, w / 2)
            f = g.model("Face", RY(side) * T(0, 0, off))
            for i in range(cols):
                if side == 0 and i == 1:
                    window(f, 0.6, 15.4, 4, 7, 0, ruin=0.4)
                    balcony(f, 0.6, 11.2, 8, "rail", c, 3.6, 0)
                else:
                    cased(f, -span / 2 + (i + 0.5) * span / cols, 16, 4, 4.8, WHITE, ruin=0.35)
        pitched(g, w, d, 20.6, 8, roof, wallc=shade(c, 0.05))
        chimney(g, -6, 3, 24)
        steps(g, 2, d / 2, roof=False)
        ivy(g.model("Ivy", T(-w / 2, 0, 2) * RY(-90)), 0, 0, 8, 17, 0.1)
    elif kind == "siding":
        c = c or pick(((148, 170, 178), (206, 200, 176), (156, 172, 142), (196, 160, 132)))
        w, d = 28, 20
        shell(g, w, d, 10, ((-8, 5, 3, 7.8), (0, 4.6, 0, 7.8), (8.4, 5, 3, 7.8)), ((-7, 5, 3, 7.8), (3, 4.4, 0, 7.8)), ((0, 5, 3, 7.8),), ((0, 5, 3, 7.8),), c, "WoodPlanks")
        rooms(g, w, d)
        pitched(g, w, d, 10.4, 7.4, roof, wallc=c, matw="WoodPlanks")
        chimney(g, 9, 2, 14, 5)
        v = g.model("Veranda", T(0, 0, d / 2))
        v.box("Deck", (w, 0.6, 7), (0, 0.32, 3.5), (128, 100, 72), "WoodPlanks", solid=True)
        for x in (-13.4, -6, 6, 13.4):
            v.box("Post", (0.6, 8, 0.6), (x, 4.6, 6.5), WHITE, "Wood")
        v.box("Roof", (w + 2, 0.4, 8.6), T(0, 9.3, 3.8) * RX(13), roof, "Slate", solid=False)
        for x in (-9.7, 9.7):
            soft(v, "box", "Rail", (7, 0.3, 0.3), (x, 3.2, 6.5), WHITE, "Wood")
            for k in range(5):
                soft(v, "box", "Bar", (0.24, 2.6, 0.24), (x - 2.8 + k * 1.4, 1.9, 6.5), WHITE, "Wood")
        soft(v, "box", "Step", (5, 0.3, 1.4), (0, 0.15, 7.6), (128, 100, 72), "WoodPlanks")
        soft(v, "box", "Swing", (5, 0.4, 1.8), T(9, 2, 3) * RZ(9), PLANK, "WoodPlanks", shadow=True)
    elif kind == "dacha":
        c = c or pick(((150, 112, 72), (122, 88, 60), (110, 124, 104)))
        w, d = 20, 20
        shell(g, w, d, 9.6, ((-5, 4.4, 3, 7.6), (4, 4.4, 0, 7.8)), ((0, 5, 3, 7.6),), ((0, 5, 3, 7.6),), ((0, 5, 3, 7.6),), c, "WoodPlanks", trim=(96, 140, 168))
        rooms(g, w, d)
        for y in range(5):
            for s in (-1, 1):
                for q in (-1, 1):
                    soft(g, "cyl", "Log", 1.6, 1.5, (s * (w / 2), 1.6 + y * 1.9, q * (d / 2 + 0.5)), shade(c, -0.12), "Wood", axis="z")
        pitched(g, d, w, 10, 12.4, roof, wallc=c, turn=90, matw="WoodPlanks")
        chimney(g, -4, -3, 16, 8)
        steps(g, 4, d / 2, 6, 4)
    elif kind == "modern":
        c = c or (214, 212, 204)
        w, d = 30, 20
        shell(g, w, d, 10, ((-8, 11, 1, 8.4), (3, 4.6, 0, 8), (10.6, 5, 3, 7.8)), ((-6, 9, 1, 8.4), (8, 4, 3, 7.8)), ((0, 8, 1, 8.4),), ((0, 5, 3, 7.8),), c, trim=(52, 54, 56))
        rooms(g, w, d)
        g.box("Slab", (w + 3, 0.8, d + 4), (0, 10.8, 1), (96, 98, 100), "Concrete")
        g.box("Upper", (18, 9.4, 16), (-5, 15.9, -1), (128, 94, 66), "WoodPlanks")
        f = g.model("Face", T(-5, 0, 7))
        window(f, -3, 15.6, 9, 6, 0, (52, 54, 56), 0.3)
        window(f, 6, 15.6, 3, 6, 0, (52, 54, 56), 0.3, 1)
        for s in (-1, 1):
            window(g.model("Face", T(-5 + s * 9, 0, -1) * RY(90 * s)), 0, 15.6, 6, 5, 0, (52, 54, 56), 0.4)
        g.box("Slab", (20, 0.7, 18.6), (-5, 20.9, -0.6), (96, 98, 100), "Concrete")
        for x in (3, 8, 13):
            soft(g, "box", "Panel", (4.2, 0.2, 7), T(x + 1, 12.4, -2) * RX(-20), (36, 48, 74), "Glass", shadow=True)
        soft(g, "box", "Rail", (12, 0.2, 0.2), (9.6, 14, 11.6), IRON, "Metal")
        steps(g, 3, d / 2, 6, 3, roof=False)
        for s in (-1, 1):
            g.box("Post", (0.5, 9.8, 0.5), (s * 14.6 + 0, 5.3, 12.4), (70, 72, 74), "Metal")
    else:                                                             # burnt down
        c = (92, 80, 72)
        w, d = 26, 20
        g.box("Base", (w + 0.8, 0.7, d + 0.8), (0, 0.1, 0), (70, 66, 62), "Slate", shadow=False)
        for at, long, n in ((T(0, 0.4, 9.6), w, 6), (T(0, 0.4, -9.6), w, 6), (T(-12.6, 0.4, 0) * RY(90), 18, 4), (T(12.6, 0.4, 0) * RY(90), 18, 4)):
            f = g.model("Wall", at)
            for i in range(n):
                if (at.p[2] > 0 and i == 3):
                    continue
                h = rnd.uniform(1.6, 10)
                f.box("Wall", (long / n - 0.06, h, 0.9), (-long / 2 + (i + 0.5) * long / n, h / 2, 0), vary(c, 0.2), "Brick")
        g.box("Chimney", (3.6, 17, 3), (5, 8.5, -3), (120, 78, 64), "Brick")
        for i in range(9):
            g.rod("Beam", (rnd.uniform(-11, 11), 0.8, rnd.uniform(-7, 7)), (rnd.uniform(-11, 11), rnd.uniform(3, 9), rnd.uniform(-8, 8)), 0.7, (38, 34, 32), "Wood", square=True, solid=False)
        for i in range(8):
            soft(g, "box", "Ash", (rnd.uniform(2, 5), 0.5, rnd.uniform(2, 4)), T(rnd.uniform(-10, 10), 0.6, rnd.uniform(-7, 7)) * RY(rnd.uniform(0, 90)) * RZ(rnd.uniform(-9, 9)), vary((58, 54, 52), 0.2), "Slate")
        spot(g, -6, 0.7, 2, "Tool")
        spot(g, 8, 0.7, 4)


def yard(g, kind, w, d, car_=True, c=None):
    """a plot of w x d: the street is at +Z. The house stands a little to the back"""
    kinds = ("wood", "picket", "mesh")
    front = pick(("picket", "wood", "picket"))
    hz = d / 2 - 25
    h = g.model("House", T(3 if kind == "brick" else -2 if car_ else 0, 0, hz))
    house(h, kind, c)
    x = w / 2
    way = -x + 6 if kind == "brick" else x - 6                              # the drive
    hx = {"brick": 5, "two": 0, "siding": -2, "dacha": 2, "modern": 1, "burnt": -2}[kind]
    fz = d / 2 - 1
    fence(g, (-x + 1, fz), (min(way, hx) - 4.5, fz), front, 4 if front == "picket" else 5.4, 0.1) if min(way, hx) - 4.5 > -x + 5 else None
    if abs(way - hx) > 13:
        fence(g, (min(way, hx) + 4.5, fz), (max(way, hx) - 4.5, fz), front, 4 if front == "picket" else 5.4, 0.1)
    if max(way, hx) + 4.5 < x - 5:
        fence(g, (max(way, hx) + 4.5, fz), (x - 1, fz), front, 4 if front == "picket" else 5.4, 0.1)
    soft(g, "box", "Path", (3.6, 0.14, fz - hz - 14), (hx, 0.07, (fz + hz + 14) / 2), (150, 144, 132), "Cobblestone")
    long = 18 if kind != "brick" else fz - hz - 8
    g.box("Drive", (8.6, 0.16, long), (way, 0.06, fz + 0.6 - long / 2), (128, 126, 120), "Concrete", solid=False, shadow=False)
    if car_:
        car(g, T(way, 0.1, fz - 8.5) * RY(rnd.choice((0, 180)) + rnd.uniform(-5, 5)), kind=pick(("sedan", "hatch", "pickup", "van")))
    back = -d / 2
    r = rnd.random()
    if r < 0.4:                                                         # beds of the kitchen garden, a greenhouse
        for i in range(3):
            soft(g, "box", "Bed", (9, 0.5, 2.4), (-x + 8, 0.2, back + 4 + i * 4), (92, 70, 50), "Ground")
            for k in range(4):
                soft(g, "box", ("Leaf", "Leaf2")[k % 2], (1, 1.4, 0.9), T(-x + 5 + k * 2.1, 0.9, back + 4 + i * 4) * RY(k * 30), vary(LEAF[k % 3]), "LeafyGrass")
        m = g.model("Greenhouse", T(x - 9, 0, back + 8))
        for k in range(4):
            soft(m, "box", "Arc", (9.4, 0.24, 0.24), (0, 7, -5 + k * 3.4), WHITE, "Metal")
            for s in (-1, 1):
                soft(m, "box", "Arc", (0.24, 7, 0.24), (s * 4.6, 3.5, -5 + k * 3.4), WHITE, "Metal")
        for s in (-1, 1):
            m.box("Pane", (0.12, 6, 10), (s * 4.6, 3.4, 0), (170, 190, 190), "Glass", t=0.6)
        m.box("Pane", (9, 0.12, 6), T(0, 7.1, 2) * RX(2), (170, 190, 190), "Glass", t=0.6, solid=False)
        spot(m, 0, 0.1, 0, "Food")
    elif r < 0.75:                                                      # a shed, wood, a swing for the children
        m = g.model("Shed", T(x - 8, 0, back + 7) * RY(pick((0, -6))))
        c2 = vary((112, 92, 70), 0.15)
        wall(m, T(0, 0, 4.6), 10, 7.4, ((0, 4, 0, 6.6),), c2, "WoodPlanks", thick=0.5)
        wall(m, T(0, 0, -4.6) * RY(180), 10, 7.4, (), c2, "WoodPlanks", thick=0.5)
        for s in (-1, 1):
            wall(m, T(s * 4.75, 0, 0) * RY(90), 8.7, 7.4, (), c2, "WoodPlanks", thick=0.5)
        m.box("Roof", (11.4, 0.4, 11.4), T(0, 8, 0) * RX(8), (96, 86, 78), "CorrodedMetal")
        spot(m, -2, 0.1, -2, "Tool")
        spot(m, 2.4, 0.1, -1, "Tool")
        for i in range(3):
            for k in range(5 - i):
                soft(g, "cyl", "Wood", 3, 1.1, (x - 17 - k * 1.1 - i * 0.55, 0.6 + i * 0.95, back + 4), vary((132, 98, 66)), "Wood", axis="z")
    else:                                                               # linen, a table under a tree
        for s in (-6, 6):
            soft(g, "rod", "Post", (s, 0, back + 7), (s, 7, back + 7), 0.4, WOOD, "Wood")
        soft(g, "rod", "Line", (-6, 6.8, back + 7), (6, 6.8, back + 7), 0.1, WHITE, SP)
        for k in range(4):
            soft(g, "box", "Laundry", (2.2, rnd.uniform(2.4, 3.6), 0.08), T(-4.2 + k * 2.8, 5.2, back + 7) * RX(rnd.uniform(-6, 6)), pick(CLOTH), "Fabric")
        table(g, T(-x + 8, 0, back + 9), 6, 3, PLANK, 2, "Food")
        spot(g, x - 8, 0.1, back + 8, "Drink")
    for k in range(3):
        tree(g, rnd.uniform(-x + 5, x - 5), back + rnd.uniform(3, 7) if k < 2 else fz - 4, rnd.uniform(13, 21), pick(("lime", "birch", "lime", "dead")))
        if k == 2:
            break
    for _ in range(3):
        bush(g, rnd.uniform(-x + 3, x - 3), pick((back + 2, hz - 14, fz - 3)), rnd.uniform(1.8, 2.8))
    for _ in range(7):
        tuft(g, rnd.uniform(-x + 2, x - 2), rnd.uniform(back + 2, fz - 2), rnd.uniform(0.9, 1.5))


# ================================================================ the park
def fountain(g, x, z):
    f = g.model("Fountain", T(x, 0, z))
    f.cyl("Wall", 2.2, 20, (0, 1.1, 0), (164, 160, 150), "Marble")
    soft(f, "cyl", "Water", 0.2, 18, (0, 2.14, 0), (74, 96, 62), "Glass")
    f.cyl("Foot", 5, 5, (0, 3, 0), (150, 146, 138), "Marble", solid=False)
    f.cyl("Bowl", 1, 10, (0, 5.6, 0), (164, 160, 150), "Marble", solid=False)
    soft(f, "cyl", "Column", 5, 2.2, (0, 8, 0), (150, 146, 138), "Marble", shadow=True)
    soft(f, "cyl", "Bowl", 0.8, 5.4, (0, 10.6, 0), (164, 160, 150), "Marble", shadow=True)
    soft(f, "ball", "Ball", 2.2, (0, 12, 0), (164, 160, 150), "Marble")
    for i in range(12):
        p = RY(i * 30).point((9.6, 0, 0))
        soft(f, "box", "Stone", (1.4, 0.5, 5.2), T(p[0], 2.4, p[2]) * RY(i * 30), vary((176, 172, 160)), "Marble")
    for i in range(6):
        p = RY(i * 63).point((rnd.uniform(4, 8), 0, 0))
        soft(f, "box", ("Leaf", "Leaf3")[i % 2], (1.6, 0.1, 1.6), T(p[0], 2.3, p[2]) * RY(i * 20), LEAF[i % 3], "LeafyGrass")


def wheel(g, x, z, turn=0, r=25):
    """the big wheel: it stopped on the last day"""
    m = g.model("FerrisWheel", T(x, 0, z) * RY(turn))
    y = r + 6
    m.box("Base", (26, 1, 18), (0, 0.4, 0), (138, 134, 126), "Concrete")
    for s in (-1, 1):
        for q in (-1, 1):
            m.rod("Leg", (q * 11, 0.8, s * 6.4), (0, y, s * 2.6), 1.1, (176, 180, 178), "Metal", solid=False)
        soft(m, "box", "Cross", (11.4, 0.6, 0.6), (0, y * 0.5, s * 4.5), (176, 180, 178), "Metal")
    soft(m, "cyl", "Axle", 7.4, 2, (0, y, 0), IRON, axis="z", shadow=True)
    n = 12
    for s in (-1, 1):
        for i in range(n):
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            p, e = (math.cos(a) * r, y + math.sin(a) * r, s * 2), (math.cos(b) * r, y + math.sin(b) * r, s * 2)
            soft(m, "rod", "Rim", p, e, 0.6, (196, 164, 70), "Metal", shadow=True)
            soft(m, "rod", "Spoke", (0, y, s * 2), p, 0.3, (170, 172, 168), "Metal", shadow=s > 0)
    for i in range(n):
        a = 2 * math.pi * i / n
        px, py = math.cos(a) * r, y + math.sin(a) * r
        c = ((206, 170, 52), (178, 62, 50), (70, 112, 150), (92, 134, 82))[i % 4]
        soft(m, "rod", "Pin", (px, py, -2.2), (px, py, 2.2), 0.4, IRON)
        if i == 7:
            continue                                                 # one has fallen down
        tilt = RZ(rnd.uniform(-7, 7))
        b = m.model("Cabin", T(px, py - 3.4, 0) * tilt)
        soft(b, "cyl", "Tub", 2.6, 4.6, (0, -0.8, 0), c, "Metal", shadow=True)
        for q in (-1, 1):
            soft(b, "rod", "Bar", (q * 2, 0.4, 0), (q * 0.4, 3.2, 0), 0.24, STEEL)
        soft(b, "cyl", "Hat", 0.4, 5.2, (0, 2.8, 0), shade(c, -0.15), "Metal", shadow=True)
    b = m.model("Cabin", T(9, 1.6, 9) * RZ(64) * RY(20))
    b.cyl("Tub", 2.6, 4.6, (0, 0, 0), (178, 62, 50), "Metal")
    k = m.model("Booth", T(-15, 0, 6))
    k.box("Body", (5, 8, 5), (0, 4, 0), (196, 164, 70), "Metal")
    soft(k, "box", "Window", (3.4, 2.6, 0.1), (0, 5, 2.52), HOLE, SP)
    soft(k, "box", "Top", (6.2, 0.5, 6.2), (0, 8.2, 0), (178, 62, 50), "Metal", shadow=True)
    p = soft(k, "box", "Board", (4.6, 1.2, 0.2), (0, 7.2, 2.6), WHITE, SP)
    p.sign("Back", [label("КАССА", color=RED)], glow=0.2)
    spot(k, 0, 0.3, 4, "")


def gazebo(g, x, z):
    m = g.model("Gazebo", T(x, 0, z))
    m.cyl("Base", 0.8, 16, (0, 0.4, 0), (150, 146, 136), "Concrete")
    for i in range(6):
        p, q = RY(i * 60).point((6.6, 0, 0)), RY(i * 60 + 60).point((6.6, 0, 0))
        m.box("Post", (0.8, 8.6, 0.8), (p[0], 5, p[2]), WHITE, "Wood")
        if i != 1:
            soft(m, "rod", "Rail", (p[0], 3.4, p[2]), (q[0], 3.4, q[2]), 0.3, WHITE, "Wood")
            soft(m, "rod", "Rail", (p[0], 1.8, p[2]), (q[0], 1.8, q[2]), 0.3, WHITE, "Wood")
        soft(m, "box", "Roof", (8.6, 0.4, 9), T(0, 0, 0) * RY(i * 60 + 30) * T(0, 11.4, 4.2) * RX(30), (84, 104, 96), "Metal", shadow=True)
    table(m, T(0, 0.8, 0), 4, 4, PLANK, 1, "Food")


def park(g, w, d):
    """w x d, the gate looks at -X (the avenue) and +Z (the square)"""
    path, stone = (166, 154, 128), (150, 146, 136)
    x, z = w / 2, d / 2
    cx, cz = -8, 4
    g.box("Lawn", (w, 0.16, d), (0, 0.04, 0), (92, 112, 62), "Grass", shadow=False)
    soft(g, "cyl", "Plaza", 0.24, 44, (cx, 0.13, cz), stone, "Cobblestone")
    for a, b in (((-x, cz), (cx - 20, cz)), ((cx + 20, cz), (x - 20, cz)), ((cx, -z), (cx, cz - 20)), ((cx, cz + 20), (cx, z))):
        long = math.dist(a, b)
        horizontal = a[1] == b[1]
        soft(g, "box", "Path", (long, 0.22, 8) if horizontal else (8, 0.22, long), ((a[0] + b[0]) / 2, 0.1, (a[1] + b[1]) / 2), path, "Sand")
    fountain(g, cx, cz)
    for a in (45, 135, 225, 315):
        p = RY(a).point((17, 0, 0))
        b = g.model("Bench", T(cx + p[0], 0.1, cz + p[2]) * RY(a - 90))
        bench(b)
        if a % 90 == 45:
            spot(b, 1.4, 1.9, 0, pick(("Food", "Drink", "", "Med")))
    for a in (0, 90, 180, 270):
        p = RY(a + 22).point((19.4, 0, 0))
        park_lamp(g, cx + p[0], cz + p[2])
    wheel(g, x - 27, -z + 22, 24)
    gazebo(g, -x + 20, -z + 20)
    # the pond
    m = g.model("Pond", T(x - 26, 0, z - 22))
    soft(m, "cyl", "Shore", 0.18, 36, (0, 0.12, 0), (132, 116, 84), "Sand")
    soft(m, "cyl", "Water", 0.2, 32, (0, 0.16, 0), (62, 84, 78), "Glass")
    for i in range(14):
        p = RY(i * 26).point((rnd.uniform(15.5, 17.5), 0, 0))
        soft(m, "rod", "Reed", (p[0], 0, p[2]), (p[0] + rnd.uniform(-0.5, 0.5), rnd.uniform(2.6, 4.4), p[2]), 0.2, (142, 134, 76), "Grass")
    b = m.model("Boat", T(-7, 0.6, 3) * RY(40) * RZ(16))
    b.box("Bottom", (3.4, 0.4, 9), (0, 0, 0), (84, 110, 128), "WoodPlanks")
    for s in (-1, 1):
        b.box("Side", (0.3, 1.6, 9), T(s * 1.8, 0.8, 0) * RZ(-s * 14), (84, 110, 128), "WoodPlanks", solid=False)
    spot(b, 0, 0.4, 0, "Tool")
    # a memorial: a figure on a stone
    s = g.model("Statue", T(-x + 22, 0, z - 20))
    s.box("Step", (12, 0.8, 12), (0, 0.4, 0), stone, "Marble")
    s.box("Stone", (6, 8, 6), (0, 4.8, 0), (122, 82, 74), "Marble")
    for size, at in (((1.3, 4, 1.4), (-0.8, 10.8, 0)), ((1.3, 4, 1.4), (0.8, 10.8, 0.3)), ((3.4, 4, 1.8), (0, 14.6, 0)), ((1.7, 1.9, 1.8), (0, 17.6, 0)), ((1, 4.4, 1), (-2.3, 14.4, 0))):
        soft(s, "box", "Figure", size, at, (96, 116, 104), "Metal", shadow=True)
    soft(s, "box", "Figure", (1, 4.6, 1), T(2.4, 17.4, 0) * RZ(-18), (96, 116, 104), "Metal", shadow=True)
    p = soft(s, "box", "Plate", (4, 2, 0.2), (0, 4.6, 3.1), YELLOW, "Metal")
    p.sign("Back", [label("СТРОИТЕЛЯМ", 0.05, 0.08, 0.9, 0.42, DARK), label("ГОРОДА", 0.05, 0.52, 0.9, 0.4, DARK)], glow=0.1)
    # trees along the ways, hedges, the fence
    for tx, tz in ((-46, -8), (-46, 16), (-32, -14), (-32, 18), (24, 14), (36, -8), (4, -34), (-20, -34), (4, 34), (-22, 36), (-52, -40), (-34, -42), (50, 6), (16, 42), (56, 44), (-54, 44), (20, -14), (-54, 2)):
        tree(g, tx + rnd.uniform(-2, 2), tz + rnd.uniform(-2, 2), rnd.uniform(19, 29), pick(("lime", "lime", "birch", "lime", "dead")))
    for a, b in (((-x + 4, cz - 7), (cx - 24, cz - 7)), ((-x + 4, cz + 7), (cx - 24, cz + 7)), ((cx - 7, -z + 4), (cx - 7, cz - 24)), ((cx + 7, z - 4), (cx + 7, cz + 24))):
        hedge(g, a, b)
    fence(g, (-x + 0.6, -z + 1), (-x + 0.6, cz - 7), "bars", 6)
    fence(g, (-x + 0.6, cz + 7), (-x + 0.6, z - 1), "bars", 6)
    fence(g, (-x + 1, z - 0.6), (cx - 7, z - 0.6), "bars", 6)
    fence(g, (cx + 7, z - 0.6), (x - 1, z - 0.6), "bars", 6)
    q = g.model("Gate", T(-x + 0.6, 0, cz) * RY(-90))
    for s in (-1, 1):
        q.box("Pillar", (2.4, 13, 2.4), (s * 7, 6.5, 0), (170, 160, 140), "Concrete")
        soft(q, "ball", "Ball", 2.2, (s * 7, 14, 0), (170, 160, 140), "Concrete")
    soft(q, "box", "Arch", (15, 1, 0.8), (0, 12.4, 0), (44, 50, 48), "Metal", shadow=True)
    p = soft(q, "box", "Board", (12, 2.6, 0.4), (0, 14, 0), (52, 92, 66), "Metal", shadow=True)
    p.sign("Back", [label("ПАРК ПОБЕДЫ", 0.03, 0.1, 0.94, 0.8, (232, 214, 150))], glow=0.2)
    for _ in range(12):
        bush(g, rnd.uniform(-x + 4, x - 4), pick((-z + 3, z - 4, -z + 3, rnd.uniform(-z, z))) if rnd.random() < 0.8 else z - 4, rnd.uniform(1.8, 3))
    for _ in range(46):
        tuft(g, rnd.uniform(-x + 2, x - 2), rnd.uniform(-z + 2, z - 2), rnd.uniform(0.9, 1.7))
    for lx, lz in ((-40, cz + 5.6), (cx - 5.6, -38), (cx + 5.4, 40)):
        park_lamp(g, lx, lz)


# ================================================================ the mall
def mall(g, w=112, d=54):
    """two storeys, a glass front. Inside one can walk through a gallery with small shops"""
    c, blue = (196, 192, 182), (74, 104, 132)
    h, f0 = 28, 13
    g.box("Floor", (w - 1, 0.4, d - 1), (0, 0.2, 0), (170, 164, 152), "Marble", shadow=False)
    z = d / 2
    for s in (-1, 1):
        g.box("Wall", (1, h, d - 2), (s * (w / 2 - 0.5), h / 2, 0), c)
    g.box("Wall", (w, h, 1), (0, h / 2, -z + 0.5), c)
    for x1, x2 in ((-w / 2, -w / 2 + 34), (w / 2 - 34, w / 2)):
        m = (x1 + x2) / 2
        g.box("Wall", (x2 - x1, h - f0, 1), (m, f0 + (h - f0) / 2, z - 0.5), c)
        for i in range(4):
            xx = x1 + (i + 0.5) * (x2 - x1) / 4
            g.box("Post", (1.6, f0, 1.4), (x1 + i * (x2 - x1) / 4 + 0.8, f0 / 2, z - 0.6), shade(c, -0.1), "Marble")
            g.box("Low", (6.8, 1.4, 1), (xx + 0.8, 0.7, z - 0.5), shade(c, -0.25))
            if rnd.random() < 0.6:
                g.box("Pane", (6.8, f0 - 1.6, 0.2), (xx + 0.8, 1.4 + (f0 - 1.6) / 2, z - 0.5), (120, 150, 164), "Glass", t=0.5)
        for i in range(6):
            soft(g, "box", "Panel", ((x2 - x1) / 6 - 0.3, h - f0 - 1, 0.3), (x1 + (i + 0.5) * (x2 - x1) / 6, f0 + (h - f0) / 2, z + 0.14), vary(blue if i % 3 == 1 else shade(c, 0.06), 0.05), "Metal")
    # the glass middle, 44 wide, higher than the rest
    a = 22
    for i in range(12):
        x = -a + i * 4
        soft(g, "box", "Rib", (0.4, h + 4, 1), (x, (h + 4) / 2 + (0 if abs(x) > 7 else 5), z + 1.6) if abs(x) > 7 else (x, h / 2 + 7.5, z + 1.6), WHITE, "Metal", shadow=True) if abs(x) > 7 else soft(g, "box", "Rib", (0.4, h - 7, 1), (x, 11 + (h - 7) / 2, z + 1.6), WHITE, "Metal")
    for j in range(4):
        for i in range(11):
            x, y = -a + 2 + i * 4, 4 + j * 7.4
            if j == 0 and abs(x) < 7:
                continue
            r = rnd.random()
            if r < 0.7:
                g.box("Pane", (3.6, 7, 0.2), (x, y + 0.4, z + 1.6), pick(PANES), "Glass", t=0.35 if j < 2 else 0.2, solid=j == 0)
            elif r < 0.85:
                g.wedge("Shard", (0.2, 4, 3), T(x, y - 1, z + 1.6) * RY(90), (120, 150, 160), "Glass", t=0.3, solid=False)
        soft(g, "box", "Rail", (44.4, 0.5, 0.8), (0, 8 + j * 7.4, z + 1.6), WHITE, "Metal")
    for s in (-1, 1):
        g.box("Pylon", (3, h + 8, 5), (s * 23.4, (h + 8) / 2, z), blue, "Metal")
    g.box("Canopy", (20, 0.8, 9), (0, 9.4, z + 6), (92, 96, 100), "Metal", solid=False)
    for s in (-1, 1):
        g.box("Post", (0.8, 9, 0.8), (s * 9, 4.5, z + 9.6), STEEL, "Metal")
    p = soft(g, "box", "Board", (38, 6, 0.8), (0, h + 6.6, z + 1.4), (30, 40, 52), "Metal", shadow=True)
    p.sign("Back", [label("ТЦ «ГАЛАКТИКА»", 0.03, 0.08, 0.94, 0.84, (240, 196, 84))], glow=0.35)
    # the roof with a hole over the hall
    for x1, x2 in ((-w / 2, -14), (14, w / 2)):
        g.box("Roof", (x2 - x1, 0.8, d), ((x1 + x2) / 2, h + 0.3, 0), TAR, "Asphalt")
    g.box("Roof", (28, 0.8, 16), (0, h + 0.3, -z + 8), TAR, "Asphalt")
    for k in range(5):
        soft(g, "box", "Truss", (28, 0.8, 0.5), (0, h + 0.4, -8 + k * 8), WHITE, "Metal", shadow=True)
        if k % 2:
            soft(g, "box", "Skylight", (12, 0.2, 7), T(-6, h + 0.9, -8 + k * 8) * RZ(4), (120, 150, 160), "Glass", t=0.4)
    for x, zz in ((-42, -10), (-28, 8), (34, -6), (46, 10)):
        soft(g, "box", "Cooler", (7, 4, 5), (x, h + 2.6, zz), (178, 180, 176), "Metal", shadow=True)
    # inside: the second floor as a gallery, columns, shops along the back
    for s in (-1, 1):
        g.box("Gallery", (w / 2 - 15, 0.8, d - 3), (s * (w / 4 + 7), f0 + 0.4, 0), (156, 152, 142), "Concrete")
        soft(g, "box", "Rail", (0.2, 3, d - 4), (s * 14.4, f0 + 2.3, 0), (130, 156, 164), "Glass", t=0.5)
        for zz in (-14, 0, 14):
            g.box("Column", (2.2, f0, 2.2), (s * 15.6, f0 / 2, zz), (184, 180, 170), "Marble")
        e = g.model("Escalator", T(s * 5.6, 0, 2))
        e.box("Ramp", (4, 1.2, 25), T(0, f0 / 2, 0) * RX(31), (74, 76, 78), "DiamondPlate", solid=False)
        for q in (-1, 1):
            soft(e, "box", "Side", (0.4, 3, 25), T(q * 2, f0 / 2 + 1.4, 0) * RX(31), (120, 124, 128), "Metal", shadow=True)
        e.box("Solid", (5, 8, 13), (0, 4, -6), (0, 0, 0), SP, t=1)
    names = (("СПОРТ", BLUE, "Tool"), ("ЭЛЕКТРО", (60, 60, 70), "Tool"), ("ИГРУШКИ", (190, 90, 60), ""), ("ОПТИКА", (70, 120, 110), "Med"), ("ФУДКОРТ", RED, "Food"), ("КНИГИ", (110, 80, 60), ""))
    for i, (n, col, kind) in enumerate(names):
        x = (-46, -32, -19.6, 19.6, 32, 46)[i]
        m = g.model("Unit", T(x, 0.4, -z + 9))
        for s in (-1, 1):
            m.box("Wall", (0.5, f0 - 0.6, 16), (s * 6.2, (f0 - 0.6) / 2, 0), (186, 182, 172))
        m.box("Lintel", (12, 3, 0.6), (0, 11, 7.8), col, "Metal", solid=False)
        soft(m, "box", "Sign", (10, 2, 0.2), (0, 11, 8.2), col, SP).sign("Back", [label(n, 0.04, 0.05, 0.92, 0.9, WHITE)], glow=0.3)
        if i % 3 == 1:
            for k in range(3):
                m.box("Shutter", (11.8, 1.6, 0.2), (0, 8.6 - k * 1.7, 7.8), (150, 152, 150), "CorrodedMetal", solid=False)
        stand(m, T(-3.4, 0, 1) * RY(90), 8, kind or "Food", 0.7)
        cabinet(m, T(3.6, 0, -6), 3.4, 6, (170, 160, 140), kind)
    for x, zz, kind in ((-24, 14, "Drink"), (26, 16, "Food")):
        k = g.model("Island", T(x, 0.4, zz))
        k.box("Counter", (7, 3.4, 5), (0, 1.7, 0), pick(((150, 60, 50), (70, 110, 100))), "WoodPlanks")
        soft(k, "box", "Top", (7.6, 0.3, 5.6), (0, 3.5, 0), WHITE, "Marble")
        spot(k, 1, 3.7, 1.4, kind)
        spot(k, -2, 3.7, 0, "Food")
    for i in range(9):
        soft(g, "box", "Litter", (rnd.uniform(1, 2.4), 0.08, rnd.uniform(0.8, 1.8)), T(rnd.uniform(-48, 48), 0.44, rnd.uniform(-6, 22)) * RY(rnd.uniform(0, 90)), pick(((190, 186, 170), (150, 110, 80))), SP)
    heap(g, -4, -10, 5, 3, n=9)
    for s, y0 in ((-1, 12), (1, 18)):
        ivy(g.model("Ivy", T(s * w / 2, 0, 6) * RY(90 * s)), 0, 0, 14, y0, 0.1, 6)


def parking(g, w, d, rows, cars=0.45, aisle=True):
    """asphalt with white lines. rows: (z, direction) - a row of places, 9 wide and 17 deep"""
    g.box("Asphalt", (w, 0.2, d), (0, 0.04, 0), (74, 75, 78), "Asphalt", shadow=False)
    for z, way in rows:
        n = int((w - 6) // 9.4)
        x0 = -n * 9.4 / 2
        for i in range(n + 1):
            soft(g, "box", "Line", (0.4, 0.05, 15), (x0 + i * 9.4, 0.16, z), (190, 188, 174), SP)
        for i in range(n):
            if rnd.random() < cars:
                car(g, T(x0 + (i + 0.5) * 9.4 + rnd.uniform(-0.6, 0.6), 0.1, z + rnd.uniform(-1, 1)) * RY((0 if way > 0 else 180) + rnd.uniform(-5, 5)), kind=pick(("sedan", "hatch", "sedan", "van", "pickup")))
    for _ in range(int(w * d / 700)):
        tuft(g, rnd.uniform(-w / 2, w / 2), rnd.uniform(-d / 2, d / 2), 0.9)


def cart(g, x, z):
    m = g.model("Cart", T(x, 0, z) * RY(rnd.uniform(0, 360)) * (CF() if rnd.random() < 0.6 else T(0, 1.4, 0) * RX(88)))
    for s in (-1, 1):
        soft(m, "box", "Side", (0.1, 1.6, 3), (s * 0.9, 2.6, 0), STEEL, "DiamondPlate", t=0.3)
    soft(m, "box", "Bottom", (1.8, 0.14, 3), (0, 1.8, 0), STEEL, "Metal")
    soft(m, "box", "Handle", (2, 0.2, 0.2), (0, 3.6, 1.8), RED, SP)
    for s in (-1, 1):
        soft(m, "rod", "Leg", (s * 0.8, 0.3, 1.3), (s * 0.8, 3.6, 1.8), 0.12, STEEL)
        soft(m, "rod", "Leg", (s * 0.8, 0.3, -1.2), (s * 0.8, 1.8, -1.2), 0.12, STEEL)


# ================================================================ the works
def smokestack(g, x, z, h=110, d=11):
    m = g.model("Smokestack", T(x, 0, z))
    m.box("Base", (d + 5, 8, d + 5), (0, 4, 0), (138, 84, 68), "Brick")
    n = 6
    for i in range(n):
        q = d * (1 - 0.07 * i)
        m.cyl("Stack", h / n + 0.1, q, (0, 8 + (i + 0.5) * h / n, 0), (150, 92, 74) if i < n - 2 else (WHITE if i == n - 1 else RED), "Brick" if i < n - 2 else "Concrete", solid=i == 0)
        soft(m, "cyl", "Ring", 0.8, q + 0.7, (0, 8 + (i + 1) * h / n - 0.6, 0), IRON, "Metal")
    soft(m, "cyl", "Hole", 0.2, d * 0.5, (0, h + 8.1, 0), HOLE, SP)
    soft(m, "box", "Ladder", (1.4, h - 8, 0.3), T(0, 12 + h / 2, d / 2 - 0.5) * RX(-1.7), IRON, "DiamondPlate")


def silo(g, x, z, h=34, d=14):
    m = g.model("Silo", T(x, 0, z))
    m.cyl("Body", h, d, (0, h / 2, 0), (166, 168, 164), "Metal")
    for i in range(6):
        soft(m, "cyl", "Ring", 0.4, d + 0.4, (0, 2 + i * h / 6, 0), (140, 128, 116), "CorrodedMetal")
    soft(m, "cyl", "Top", 1.6, d * 0.7, (0, h + 0.8, 0), (150, 152, 148), "Metal", shadow=True)
    soft(m, "cyl", "Top", 1.6, d * 0.3, (0, h + 2.2, 0), IRON, "Metal")
    soft(m, "box", "Rust", (3, h * 0.6, 0.2), (1, h * 0.55, d / 2), RUST, "CorrodedMetal")


def workshop(g, w, d, h=22, c=(150, 98, 78), name=None, roof="saw", gates=(0,), glass=True):
    """a big hall one can go into: pillars, high windows, saw roof or a sloping one"""
    front = [(x, 12, 0, 13) for x in gates]
    mat = "Brick"
    if roof != "saw":
        mat = "CorrodedMetal"
    g.box("Floor", (w - 0.6, 0.3, d - 0.6), (0, 0.12, 0), (120, 118, 112), "Concrete", shadow=False)
    wall(g, T(0, 0, d / 2 - 0.5), w, h, front, c, mat, trim=YELLOW)
    wall(g, T(0, 0, -d / 2 + 0.5) * RY(180), w, h, ((w * 0.3, 6, 0, 8),), c, mat, trim=IRON)
    for s in (-1, 1):
        g.box("Wall", (1, h, d - 2), (s * (w / 2 - 0.5), h / 2, 0), c, mat)
    for turn, long, off in ((0, w, d / 2), (180, w, d / 2), (90, d, w / 2), (-90, d, w / 2)):
        f = g.model("Face", RY(turn) * T(0, 0, off))
        n = max(2, round(long / 15))
        for i in range(n + 1):
            x = -long / 2 + i * long / n
            f.box("Pillar", (1.8, h + 0.6, 1.1), (max(-long / 2 + 0.9, min(long / 2 - 0.9, x)), h / 2, 0.5), shade(c, -0.14), mat, solid=False)
        soft(f, "box", "Belt", (long + 1.4, 1, 1), (0, h - 0.3, 0.6), shade(c, 0.12), "Concrete", shadow=True)
        if glass:
            for i in range(n):
                x = -long / 2 + (i + 0.5) * long / n
                y = h * 0.74 if turn == 0 else h * 0.6
                hh = h * 0.24 if turn == 0 else h * 0.44
                ww = long / n * 0.68
                window(f, x, y, ww, hh, 0, (72, 78, 78), ruin=0.45)
                for q in (-0.25, 0.25):
                    soft(f, "box", "Mullion", (0.2, hh, 0.2), (x + q * ww, y, 0.2), (72, 78, 78), "Metal")
        for i in range(2):
            soft(f, "box", "Rust", (rnd.uniform(1.4, 3), rnd.uniform(4, 9), 0.1), (rnd.uniform(-0.45, 0.45) * long, h * 0.3, 0.02 + i * 0.03), shade(c, -0.3), "CorrodedMetal")
    if roof == "saw":
        n = max(2, round(w / 15))
        sw = w / n
        for i in range(n):
            x = -w / 2 + (i + 0.5) * sw
            g.wedge("Roof", (d, 8, sw), T(x, h + 4, 0) * RY(90), (86, 84, 82), "Metal")
            f = g.model("Light", T(x + sw / 2, h, 0) * RY(90))
            for k in range(max(2, round(d / 12))):
                q = d / max(2, round(d / 12))
                window(f, -d / 2 + (k + 0.5) * q, 4, q - 1.4, 5.6, 0.02, (72, 78, 78), 0.5)
    else:
        a = math.degrees(math.atan2(7, w / 2))
        long = math.hypot(7, w / 2) + 1
        n = max(3, round(d / 9))
        for s in (-1, 1):
            for k in range(n):
                if rnd.random() < 0.9:
                    g.box("Roof", (long, 0.4, d / n - 0.12), T(s * w / 4, h + 3.9, -d / 2 + (k + 0.5) * d / n) * RZ(-s * a), vary((124, 126, 122), 0.09), "CorrodedMetal")
            for q in (0, 180):
                g.wedge("Gable", (0.9, 7, w / 2), T(s * w / 4, h + 3.5, (d / 2 - 0.5) * (1 if q else -1)) * RY(-90 * s), c, mat, solid=False)
        for k in range(4):
            soft(g, "box", "Truss", (w - 2, 0.6, 0.6), (0, h - 0.8, -d / 2 + (k + 0.5) * d / 4), IRON, "Metal")
    for x in gates:
        soft(g, "box", "Gate", (6.4, 12.4, 0.4), T(x - 9.6, 6.4, d / 2 + 0.9), (92, 112, 118), "CorrodedMetal", shadow=True)
        for q in (-1, 1):
            soft(g, "cyl", "Bollard", 3.4, 0.9, (x + q * 7.4, 1.7, d / 2 + 2.6), YELLOW, "Metal")
        soft(g, "box", "Ramp", (12, 0.3, 4), T(x, 0.1, d / 2 + 1.6) * RX(3), (128, 126, 120), "Concrete")
    if name:
        p = soft(g, "box", "Board", (min(w * 0.7, len(name) * 2.6), 3.6, 0.4), (0, h * 0.9 + 3.4 if roof == "saw" else h + 2.6, d / 2 + 0.7), (46, 58, 70), "Metal", shadow=True)
        p.sign("Back", [label(name, 0.03, 0.08, 0.94, 0.84, (226, 214, 180))], glow=0.2)


def machine(g, x, z, turn=0, c=(74, 108, 96)):
    m = g.model("Machine", T(x, 0.2, z) * RY(turn))
    m.box("Base", (9, 2.4, 4.4), (0, 1.2, 0), shade(c, -0.2), "Metal")
    m.box("Head", (3, 5, 3.6), (-2.6, 4.8, 0), c, "Metal")
    soft(m, "box", "Arm", (5, 1.4, 2), (1, 6.2, 0), c, "Metal", shadow=True)
    soft(m, "cyl", "Press", 2.6, 1.4, (2.6, 4.6, 0), STEEL)
    soft(m, "box", "Panel", (1.8, 2, 0.3), (-2.6, 5, 1.94), IRON, "Metal")
    for k in range(3):
        soft(m, "ball", "Button", 0.4, (-3.2 + k * 0.6, 5.2, 2.12), (RED, YELLOW, GREEN)[k], SP)
    spot(m, 2.6, 2.5, 1.2, "Tool")


def racks(g, x, z, turn=0, w=18):
    """high shelves of a store with boxes"""
    m = g.model("Racks", T(x, 0.2, z) * RY(turn))
    for s in (-1, 0, 1):
        for q in (-1, 1):
            soft(m, "box", "Post", (0.4, 14, 0.4), (s * w / 2, 7, q * 2), (62, 92, 130), "Metal", shadow=True)
    for y in (0.6, 5.2, 9.8):
        soft(m, "box", "Shelf", (w, 0.4, 4.4), (0, y, 0), (196, 116, 52), "Metal", shadow=True)
        for k in range(4):
            if rnd.random() < 0.62:
                s = rnd.uniform(2.4, 3.6)
                soft(m, "box", "Box", (s, s * rnd.uniform(0.7, 1), 3), T(-w / 2 + (k + 0.5) * w / 4, y + s * 0.42 + 0.2, 0) * RY(rnd.uniform(-9, 9)), pick(((168, 128, 86), (150, 116, 80), (120, 134, 140), (176, 150, 110))), "Fabric" if k % 2 else "WoodPlanks")
    m.box("Solid", (w, 5, 4.4), (0, 2.5, 0), (0, 0, 0), SP, t=1)
    spot(m, -w * 0.25, 0.9, 2.8, pick(("Tool", "Food", "")))
    spot(m, w * 0.25, 0.9, -2.8, pick(("Tool", "Ammo", "Drink")))


def container(g, x, z, turn=0, c=None, y=0, open_=False):
    c = c or pick(((160, 66, 52), (56, 96, 136), (190, 138, 50), (74, 112, 84), (150, 150, 144)))
    m = g.model("Container", T(x, y, z) * RY(turn))
    m.box("Floor", (7.9, 0.4, 19.9), (0, 0.3, 0), IRON, "Metal")
    m.box("Roof_", (8.1, 0.4, 20.1), (0, 8.24, 0), c, "Metal")
    for s in (-1, 1):
        m.box("Side", (0.4, 7.8, 19.6), (s * 3.8, 4.2, 0), c, "CorrodedMetal")
        for k in range(6):
            soft(m, "box", "Rib", (0.2, 7.4, 1.2), (s * 4.06, 4.2, -8 + k * 3.2), shade(c, -0.12), "Metal")
    m.box("Back", (7.2, 7.6, 0.4), (0, 4.2, -9.6), c, "CorrodedMetal")
    if open_:
        for s in (-1, 1):
            soft(m, "box", "Door", (3.8, 7.6, 0.3), T(s * 5.2, 4.2, 11) * RY(s * 50), shade(c, -0.1), "CorrodedMetal", shadow=True)
        crate(m, -1.6, -7, 3, 8, 0.5)
        spot(m, 1.6, 0.55, -7, "Food")
        spot(m, 1, 0.55, -2, "Tool")
        spot(m, -1.6, 3.6, -7, "Ammo")
    else:
        m.box("Door", (7.2, 7.6, 0.4), (0, 4.2, 9.6), shade(c, -0.1), "CorrodedMetal")
        for q in (-1.4, 1.4):
            soft(m, "box", "Bar", (0.2, 7.4, 0.2), (q, 4.2, 9.92), STEEL, "Metal")


def gantry(g, x, z, w=54, h=40, turn=0):
    m = g.model("Gantry", T(x, 0, z) * RY(turn))
    c = (206, 156, 46)
    for s in (-1, 1):
        for q in (-1, 1):
            m.rod("Leg", (s * w / 2, 0, q * 9), (s * (w / 2 - 1), h, q * 4), 1.6, c, "Metal", square=True)
        soft(m, "box", "Foot", (3, 2, 22), (s * w / 2, 1.2, 0), IRON, "Metal", shadow=True)
        soft(m, "box", "Tie", (1.2, 1.2, 13), (s * (w / 2 - 0.5), h * 0.5, 0), c, "Metal")
    for q in (-1, 1):
        m.box("Beam", (w + 26, 3, 1.4), (8, h + 1.2, q * 3.6), c, "Metal", solid=False)
        for k in range(9):
            soft(m, "rod", "Brace", (-w / 2 + k * 9, h + 2.6, q * 3.6), (-w / 2 + k * 9 + 4.5, h + 6, q * 3.6), 0.5, c)
            soft(m, "rod", "Brace", (-w / 2 + k * 9 + 4.5, h + 6, q * 3.6), (-w / 2 + k * 9 + 9, h + 2.6, q * 3.6), 0.5, c)
        soft(m, "box", "Rail", (w + 26, 0.6, 0.6), (8, h + 6.2, q * 3.6), c, "Metal", shadow=True)
    soft(m, "box", "Cabin", (6, 6, 6), (-6, h - 3, 0), (92, 110, 118), "Metal", shadow=True)
    for q in (-1, 1):
        soft(m, "rod", "Rope", (6, h, q * 2), (6.6, h - 17, q * 2), 0.2, DARK)
    soft(m, "box", "Hook", (9, 1, 5), T(6.6, h - 17.4, 0) * RY(14), RED, "Metal", shadow=True)
    p = soft(m, "box", "Board", (20, 3, 0.2), (0, h + 1.2, 4.42), c, SP)
    p.sign("Back", [label("КРАН №2 · 32 Т", 0.03, 0.05, 0.94, 0.9, DARK)], glow=0.1)


def water_tower(g, x, z, h=52):
    m = g.model("WaterTower", T(x, 0, z))
    c = (156, 160, 156)
    for a in range(4):
        p = RY(45 + a * 90).point((9, 0, 0))
        q = RY(45 + a * 90).point((5.4, 0, 0))
        m.rod("Leg", (p[0], 0, p[2]), (q[0], h, q[2]), 1.1, c, "Metal")
        p2 = RY(135 + a * 90).point((9, 0, 0))
        q2 = RY(135 + a * 90).point((5.4, 0, 0))
        for k in range(3):
            t, u = k / 3 + 0.02, (k + 1) / 3
            f = lambda b, e, t: tuple(b[i] + (e[i] - b[i]) * t for i in range(3))
            soft(m, "rod", "Brace", f((p[0], 0, p[2]), (q[0], h, q[2]), t), f((p2[0], 0, p2[2]), (q2[0], h, q2[2]), u), 0.4, c)
    m.cyl("Tank", 15, 19, (0, h + 7.5, 0), (132, 158, 166), "Metal", solid=False)
    soft(m, "cyl", "Ring", 0.7, 21.4, (0, h + 0.4, 0), IRON, "Metal", shadow=True)
    for y, d in ((15.6, 17), (17.2, 12), (18.6, 6)):
        soft(m, "cyl", "Top", 1.6, d, (0, h + y + 0.4, 0), (118, 78, 60), "CorrodedMetal", shadow=True)
    soft(m, "cyl", "Pipe", h, 2, (0, h / 2, 0), RUST, "CorrodedMetal")
    p = soft(m, "box", "Board", (13, 6, 0.4), (0, h + 7.5, 9.6), (132, 158, 166), "Metal")
    p.sign("Back", [label("ЗАРЕЧНЫЙ", 0.02, 0.2, 0.96, 0.6, WHITE)], glow=0.2)


def hangar(g, w=44, d=54, c=(126, 136, 134), name=""):
    """a round roof of plates on low walls"""
    r = w / 2
    g.box("Floor", (w - 1, 0.3, d - 1), (0, 0.12, 0), (118, 118, 114), "Concrete", shadow=False)
    n = 9
    for i in range(n):
        a, b = math.pi * i / n, math.pi * (i + 1) / n
        p, q = (math.cos(a) * r, math.sin(a) * r * 0.86 + 1), (math.cos(b) * r, math.sin(b) * r * 0.86 + 1)
        long, turn = math.dist(p, q), math.degrees(math.atan2(q[1] - p[1], q[0] - p[0]))
        k = 3
        for j in range(k):
            if rnd.random() < 0.93 or i in (0, n - 1):
                g.box("Roof", (long + 0.3, 0.5, d / k - 0.1), T((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, -d / 2 + (j + 0.5) * d / k) * RZ(turn), vary(c, 0.08), "CorrodedMetal")
        for z in (-d / 2, -d / 6, d / 6, d / 2):
            soft(g, "box", "Rib", (long + 0.5, 1.2, 1), T((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, z) * RZ(turn), IRON, "Metal", shadow=abs(z) > d / 3)
    # the ends: plates under the arch
    for z, gate in ((d / 2 - 0.6, True), (-d / 2 + 0.6, False)):
        m = 8
        for i in range(m):
            x = -r + (i + 0.5) * w / m
            top = math.sqrt(max(0, 1 - (x / r) ** 2)) * r * 0.86
            low = 13 if gate and 2 <= i <= 5 else 0
            if top - low > 0.5:
                g.box("Wall", (w / m - 0.05, top - low, 0.6), (x, low + (top - low) / 2, z), vary(shade(c, -0.1), 0.06), "CorrodedMetal")
        if gate:
            soft(g, "box", "Lintel", (w / 2 + 1, 1, 1.2), (0, 13, z + 0.3), YELLOW, "Metal", shadow=True)
            for s in (-1, 1):
                soft(g, "box", "Gate", (10, 12.6, 0.4), T(s * (w / 4 + 5), 6.4, z + 1), (92, 104, 108), "CorrodedMetal", shadow=True)
                g.box("Post", (1, 13, 1.2), (s * (w / 4 + 0.4), 6.5, z), IRON, "Metal")
    if name:
        p = soft(g, "box", "Board", (16, 3, 0.4), (0, 15.4, d / 2 + 0.2), (46, 58, 70), "Metal")
        p.sign("Back", [label(name, 0.03, 0.08, 0.94, 0.84, (226, 214, 180))], glow=0.2)


def tank_farm(g, x, z):
    for i, (dx, dz) in enumerate(((0, 0), (20, 0))):
        m = g.model("OilTank", T(x + dx, 0, z + dz))
        m.cyl("Body", 15, 17, (0, 7.6, 0), (190, 188, 178), "Metal")
        for y in (0.6, 7.6, 15):
            soft(m, "cyl", "Ring", 0.5, 17.4, (0, y, 0), (150, 140, 128), "CorrodedMetal")
        soft(m, "cyl", "Top", 0.8, 12, (0, 15.6, 0), (170, 168, 160), "Metal")
        for k in range(8):
            soft(m, "box", "Step", (2.4, 0.2, 1), RY(k * 11) * T(0, 1.6 + k * 1.7, 9.1), YELLOW, "DiamondPlate")
        p = soft(m, "box", "Board", (6, 4, 0.2), (0, 8, 8.5), YELLOW, SP)
        p.sign("Back", [label("ОГНЕ-", 0.05, 0.05, 0.9, 0.45, DARK), label("ОПАСНО", 0.05, 0.5, 0.9, 0.45, DARK)], glow=0.1)
    g.rod("Pipe", (x + 6, 2.4, z), (x + 14, 2.4, z), 1.2, RUST, "CorrodedMetal")


# ================================================================ at the gate of the bunker
def watchtower(g, x, z, turn=0):
    m = g.model("Watchtower", T(x, 0, z) * RY(turn))
    for a in (-1, 1):
        for b in (-1, 1):
            m.rod("Leg", (a * 5, 0, b * 5), (a * 3.6, 20, b * 3.6), 0.8, (92, 82, 66), "Wood", square=True)
        for y in (3, 11):
            soft(m, "rod", "Brace", (a * 4.8, y, -4.6), (a * 4, y + 7, 4), 0.4, (92, 82, 66), "Wood", square=True)
            soft(m, "rod", "Brace", (-4.6, y, a * 4.8), (4, y + 7, a * 4), 0.4, (92, 82, 66), "Wood", square=True)
    m.box("Deck", (10.4, 0.6, 10.4), (0, 20, 0), PLANK, "WoodPlanks")
    for a in (-1, 1):
        m.box("Side", (10.4, 3.4, 0.4), (0, 22, a * 5), (104, 112, 80), "WoodPlanks", solid=False)
        m.box("Side", (0.4, 3.4, 9.6), (a * 5, 22, 0), (104, 112, 80), "WoodPlanks", solid=False)
        for b in (-1, 1):
            soft(m, "box", "Post", (0.5, 8, 0.5), (a * 4.8, 24, b * 4.8), (92, 82, 66), "Wood")
        soft(m, "box", "Roof_", (6.8, 0.4, 13), T(a * 3, 29, 0) * RZ(-a * 20), (86, 94, 70), "CorrodedMetal", shadow=True)
    soft(m, "cyl", "Light", 1.4, 2.2, T(0, 24.6, 5.4) * RX(20), STEEL, "Metal", axis="z")
    soft(m, "cyl", "Lens", 0.2, 1.9, T(0, 24.3, 6.2) * RX(20), (232, 230, 210), "Glass", axis="z")
    for s in (-1, 1):
        soft(m, "rod", "Ladder", (s * 1, 0, -7), (s * 1, 20, -5.2), 0.3, (92, 82, 66), "Wood")
    for k in range(9):
        soft(m, "box", "Rung", (2, 0.24, 0.24), (0, 1.6 + k * 2.1, -6.86 + k * 0.19), PLANK, "Wood")


def tent(g, x, z, turn=0, w=16, d=24, c=(104, 112, 78), cross=False):
    m = g.model("Tent", T(x, 0, z) * RY(turn))
    a = 44
    long = w / 2 / math.cos(math.radians(a)) + 0.6
    rise = w / 2 * math.tan(math.radians(a))
    for s in (-1, 1):
        m.box("Side", (0.3, 4, d), (s * w / 2, 2, 0), shade(c, -0.08), "Fabric")
        m.box("Roof_", (long, 0.3, d + 1), T(s * w / 4, 4 + rise / 2, 0) * RZ(-s * a), c, "Fabric", solid=False)
        soft(m, "rod", "Rope", (s * w / 2, 4.4, d / 2 - 1), (s * (w / 2 + 3), 0, d / 2), 0.12, WHITE, SP)
        soft(m, "rod", "Rope", (s * w / 2, 4.4, -d / 2 + 1), (s * (w / 2 + 3), 0, -d / 2), 0.12, WHITE, SP)
    m.box("Back", (w, 4, 0.3), (0, 2, -d / 2), shade(c, -0.12), "Fabric")
    for q in (0, 180):
        m.wedge("Back", (0.3, rise, w / 2), T((1 if q else -1) * w / 4, 4 + rise / 2, -d / 2) * RY(90 if q == 0 else -90), shade(c, -0.12), "Fabric", solid=False)
    if cross:
        soft(m, "box", "Cross", (4.4, 0.1, 1.4), T(w / 4, 4 + rise / 2 + 0.24, 2) * RZ(-a), RED, SP)
        soft(m, "box", "Cross", (1.4, 0.12, 4.4), T(w / 4, 4 + rise / 2 + 0.24, 2) * RZ(-a), RED, SP)
    for i in range(3):
        b = m.model("Cot", T(-w / 2 + 3, 0, -d / 2 + 4 + i * 6.6))
        b.box("Frame", (3, 1.2, 6), (0, 0.9, 0), c, "Fabric")
        soft(b, "box", "Pillow", (2, 0.4, 1.2), (0, 1.7, -2.2), WHITE, "Fabric")
        if i == 1:
            spot(b, 0, 1.6, 1, "Med")
    table(m, T(w / 2 - 3, 0, 2) * RY(90), 6, 2.4, spots=2, kind="Med" if cross else "Ammo")
    crate(m, w / 2 - 3, -d / 2 + 4, 3, 12, 0, (104, 112, 78))
    spot(m, w / 2 - 3, 3.1, -d / 2 + 4, "Ammo")


def compound(g):
    """the closed ground in front of the bunker: x -80..80, z 3..90. Free: the way |x| < 14, the landing place (0, 30), the trader (21, 23)"""
    w, z1 = 80, 90
    g.box("Ground", (2 * w, 0.14, z1 - 2), (0, 0.02, 2 + (z1 - 2) / 2), (122, 112, 90), "Ground", shadow=False)
    g.box("Way", (26, 0.2, 90), (0, 0.06, 47), (150, 148, 140), "Concrete", shadow=False)
    for z in range(8, 90, 9):
        soft(g, "box", "Seam", (26, 0.04, 0.2), (0, 0.17, z), (104, 102, 96), SP)
    for s in (-1, 1):
        soft(g, "box", "Edge", (0.5, 0.05, 88), (s * 12.4, 0.17, 47), (196, 156, 48), SP)
    h = g.model("Helipad", T(0, 0, 34))
    soft(h, "cyl", "Pad", 0.24, 40, (0, 0.1, 0), (120, 120, 116), "Concrete")
    for i in range(18):
        p = RY(i * 20).point((18.4, 0, 0))
        soft(h, "box", "Ring", (0.6, 0.05, 4.4), T(p[0], 0.24, p[2]) * RY(i * 20), (206, 200, 180), SP)
    for size, at in (((1.4, 0.05, 13), (-4, 0.24, 0)), ((1.4, 0.05, 13), (4, 0.24, 0)), ((6.6, 0.05, 1.4), (0, 0.24, 0))):
        soft(h, "box", "Mark", size, at, (206, 200, 180), SP)
    fence(g, (-w, 4), (-w, z1), "concrete", 9, 0)
    fence(g, (w, z1), (w, 4), "concrete", 9, 0)
    fence(g, (-w, z1), (-44, z1), "concrete", 9, 0)
    fence(g, (-32, z1), (-15, z1), "concrete", 9, 0)
    fence(g, (15, z1), (50, z1), "concrete", 9, 0)
    fence(g, (62, z1), (w, z1), "concrete", 9, 0)
    heap(g, -38, z1 + 1, 4, 2.4, n=9, solid=False)                          # two gaps torn into the wall
    heap(g, 56, z1 + 1, 4, 2.4, n=9, solid=False)
    for x1, x2 in ((-w, -44), (-32, -15), (15, 50), (62, w)):
        n = round((x2 - x1) / 9)
        for i in range(n):
            soft(g, "rod", "Wire", (x1 + i * (x2 - x1) / n, 9.6, z1), (x1 + (i + 1) * (x2 - x1) / n, 9.6 + (i % 2) * 0.4, z1), 0.7, (128, 124, 120), "DiamondPlate", t=0.3)
    # the check point
    for s in (-1, 1):
        g.box("Pillar", (3, 14, 3), (s * 15, 7, z1), (150, 148, 140), "Concrete")
        for k in range(4):
            soft(g, "box", "Stripe", (3.1, 1.4, 3.1), (s * 15, 1.6 + k * 3, z1), YELLOW if k % 2 else DARK, SP)
    soft(g, "box", "Beam", (33, 2.4, 1.4), (0, 15, z1), (96, 100, 82), "Metal", shadow=True)
    p = soft(g, "box", "Board", (26, 4, 0.5), (0, 18, z1), (54, 62, 46), "Metal", shadow=True)
    p.sign("Back", [label("ОБЪЕКТ 365 · СТОЙ!", 0.03, 0.08, 0.94, 0.84, (236, 214, 120))], glow=0.35)
    p.sign("Front", [label("ГОРОД · ОСТОРОЖНО", 0.03, 0.08, 0.94, 0.84, (236, 120, 90))], glow=0.35)
    b = g.model("Booth", T(23, 0, z1 - 8))
    wall(b, T(0, 0, 4), 10, 9, ((0, 6, 3.4, 7.4),), (128, 134, 104), thick=0.6)
    wall(b, T(-4.7, 0, 0) * RY(-90), 7.4, 9, ((0, 4, 0, 7.6),), (128, 134, 104), thick=0.6)
    wall(b, T(4.7, 0, 0) * RY(90), 7.4, 9, (), (128, 134, 104), thick=0.6)
    wall(b, T(0, 0, -4) * RY(180), 10, 9, ((0, 5, 3.4, 7.4),), (128, 134, 104), thick=0.6)
    b.box("Roof", (12.4, 0.6, 11), (0, 9.4, 0), (84, 90, 70), "CorrodedMetal")
    table(b, T(1, 0, 2.2), 6, 2, spots=2, kind="Ammo")
    r = g.model("Bar", T(13, 0, z1 - 1) * RZ(-9))
    r.box("Foot", (1.6, 4, 1.6), (0, 2, 0), RED, "Metal")
    for k in range(6):
        soft(r, "box", "Bar", (4, 0.7, 0.5), (-2.4 - k * 4, 4, 0), RED if k % 2 else WHITE, "Metal", shadow=True)
    block(g, -20, 104 - 26, 90, 2)
    for x, z in ((-19, 66), (19, 60), (-24, 56)):
        hedgehog(g, x, z)
    sandbags(g, 20, 72, 14, 0)
    sandbags(g, -22, 84, 12, 0)
    sandbags(g, -30, 78, 10, 90)
    watchtower(g, -66, 78)
    watchtower(g, 68, 78)
    tent(g, -58, 26, 90)
    tent(g, -58, 50, 90, cross=True)
    tent(g, 62, 56, -90)
    truck(g, T(44, 0, 66) * RY(-70), (92, 104, 70), "tent")
    truck(g, T(-34, 0, 34) * RY(8), (92, 104, 70), "box")
    container(g, 66, 22, 0, (92, 104, 78), open_=True)
    container(g, 54, 16, 0, (92, 104, 78))
    for x, z, s, t in ((40, 40, 3.6, 10), (44, 42, 3, 40), (41, 37, 2.6, 0)):
        crate(g, x, z, s, t, 0, (104, 112, 78))
    spot(g, 40, 3.7, 40, "Ammo")
    m = g.model("Mast", T(74, 0, 38))
    for a in range(3):
        p = RY(a * 120).point((2, 0, 0))
        m.rod("Leg", (p[0], 0, p[2]), (p[0] * 0.3, 60, p[2] * 0.3), 0.4, (176, 70, 56), "Metal", solid=False)
    for k in range(9):
        soft(m, "cyl", "Ring", 0.3, 3.2 - k * 0.26, (0, 3 + k * 6.4, 0), WHITE if k % 2 else (176, 70, 56), "Metal")
    for y in (44, 52):
        soft(m, "cyl", "Dish", 0.5, 4, T(0, y, 1.6) * RX(8), WHITE, "Metal", axis="z")
    soft(m, "ball", "Lamp", 1, (0, 60.6, 0), RED, "Neon")
    for x, z in ((-76, 60), (76, 66), (-76, 14), (-40, 84), (36, 84)):
        for _ in range(3):
            tuft(g, x + rnd.uniform(-3, 3), z + rnd.uniform(-3, 3), 1.4)
    for z in (52, 76):
        for s in (-1, 1):
            lamp(g, s * 31, z, -90 * s, broken=z == 76 and s < 0)
    litter(g, -30, 30, 44, 88, 12, 0.18)
