"""The buildings of the street. Every one stands on a lot of 40 x 40 studs (centre 0, 0) and is put down by game/World.lua.

Names that matter: Spot* - a place where a thing may lie; Leaf, Roof - parts that take the colours of the theme.
"""
import math
import random

from scene import CF, Node, RX, RY, RZ, T, label

IRON, STEEL, DARK, RUST = (62, 66, 70), (130, 134, 138), (30, 32, 35), (122, 74, 46)
CONCRETE, BRICK, PLASTER, WOOD, PLANK = (136, 136, 130), (140, 78, 60), (196, 184, 156), (104, 74, 48), (140, 102, 66)
YELLOW, RED, WHITE, GLASS = (226, 172, 40), (184, 48, 40), (226, 222, 210), (130, 170, 186)
SP = "SmoothPlastic"
rnd = random.Random(77)


def shade(c, a):
    return tuple(max(0, min(255, v * (1 + a))) for v in c)


def soft(g, how, *a, **k):
    k.setdefault("shadow", False)
    return getattr(g, how)(*a, solid=False, **k)


def spot(g, x, y, z, kind=""):
    g.box("Spot" + kind, (0.4, 0.2, 0.4), (x, y + 0.1, z), (0, 0, 0), SP, t=1, solid=False, shadow=False)


def wall(g, at, w, h, holes=(), color=PLASTER, mat="Concrete", thick=1.0, name="Wall", trim=None, glass=True):
    """a wall along X of its frame, its foot on y = 0. holes: (x, width, bottom, top)"""
    f = g.model(name, at)
    x = -w / 2
    for hx, hw, lo, hi in sorted(holes):
        a, b = hx - hw / 2, hx + hw / 2
        if a > x + 0.01:
            f.box("Wall", (a - x, h, thick), ((a + x) / 2, h / 2, 0), color, mat)
        if lo > 0:
            f.box("Wall", (hw, lo, thick), (hx, lo / 2, 0), color, mat)
        if hi < h:
            f.box("Wall", (hw, h - hi, thick), (hx, (h + hi) / 2, 0), color, mat)
        t = trim or shade(color, -0.35)
        if lo > 0:
            soft(f, "box", "Sill", (hw + 0.5, 0.24, thick + 0.5), (hx, lo + 0.06, 0), t, "Wood")
            if glass and rnd.random() < 0.6:
                soft(f, "box", "Pane", (hw * 0.5, (hi - lo) * 0.9, 0.1), (hx - hw * 0.24, (hi + lo) / 2, 0), GLASS, "Glass", t=0.4)
            soft(f, "box", "Frame", (0.2, hi - lo, 0.3), (hx, (hi + lo) / 2, 0), t, "Wood")
            if rnd.random() < 0.35:
                for k in range(2):
                    soft(f, "box", "Board", (hw + 1.4, 0.7, 0.16), T(hx, lo + (hi - lo) * (0.35 + 0.35 * k), thick / 2 + 0.14) * RZ(rnd.uniform(-12, 12)), PLANK, "WoodPlanks")
        else:
            for s in (-1, 1):
                soft(f, "box", "Frame", (0.3, hi, thick + 0.24), (hx + s * (hw / 2 + 0.1), hi / 2, 0), t, "Wood")
            soft(f, "box", "Frame", (hw + 0.6, 0.34, thick + 0.24), (hx, hi + 0.12, 0), t, "Wood")
        x = b
    if x < w / 2 - 0.01:
        f.box("Wall", (w / 2 - x, h, thick), ((w / 2 + x) / 2, h / 2, 0), color, mat)
    return f


def room(g, w, d, h, front=(), back=(), left=(), right=(), color=PLASTER, mat="Concrete", floor=(110, 84, 60), fmat="WoodPlanks", trim=None):
    """four walls, the front looks along +Z"""
    g.box("Floor", (w - 0.2, 0.3, d - 0.2), (0, 0.05, 0), floor, fmat, shadow=False)
    wall(g, T(0, 0, d / 2 - 0.5), w, h, front, color, mat, trim=trim)
    wall(g, T(0, 0, -d / 2 + 0.5) * RY(180), w, h, back, color, mat, trim=trim)
    wall(g, T(-w / 2 + 0.5, 0, 0) * RY(-90), d - 2, h, left, color, mat, trim=trim)
    wall(g, T(w / 2 - 0.5, 0, 0) * RY(90), d - 2, h, right, color, mat, trim=trim)


def gable(g, w, d, h, rise, color=(112, 58, 46), over=1.4, wallc=PLASTER):
    """a roof with the crest along X"""
    a = math.degrees(math.atan2(rise, d / 2 + over))
    long = math.hypot(rise, d / 2 + over) + 0.3
    for s in (-1, 1):
        g.box("Roof", (w + 2 * over, 0.5, long), T(0, h + rise / 2 - over * rise / (d / 2 + over) * 0.5 + 0.35, s * (d / 4 + over / 2)) * RX(s * a), color, "Slate")
    soft(g, "box", "Roof", (w + 2 * over + 0.3, 0.4, 1.1), (0, h + rise - 0.05, 0), shade(color, -0.25), "Slate")
    for s in (-1, 1):
        for q in (0, 180):
            g.wedge("Gable", (0.9, rise * d / (d + 2 * over), d / 2), T(s * (w / 2 - 0.5), h + rise * d / (d + 2 * over) / 2, (d / 4) * (1 if q else -1)) * RY(q), wallc, "Concrete")


def flat(g, w, d, h, color=(84, 84, 82)):
    g.box("Roof", (w + 0.6, 0.7, d + 0.6), (0, h + 0.35, 0), color, "Concrete")


# ---------------------------------------------------------------- furniture
def table(g, at, w=4, d=2.4, c=WOOD, spots=1, kind=""):
    m = g.model("Table", at)
    m.box("Top", (w, 0.3, d), (0, 2.7, 0), c, "Wood")
    for x in (-w / 2 + 0.3, w / 2 - 0.3):
        for z in (-d / 2 + 0.3, d / 2 - 0.3):
            m.box("Leg", (0.35, 2.6, 0.35), (x, 1.3, z), shade(c, -0.2), "Wood", solid=False)
    for i in range(spots):
        spot(m, (i - (spots - 1) / 2) * w / (spots + 0.3), 2.85, 0, kind)


def cabinet(g, at, w=3, h=5, c=WOOD, kind="", open_=True):
    m = g.model("Cabinet", at)
    m.box("Back", (w, h, 1.6), (0, h / 2, -0.2), shade(c, -0.25), "Wood")
    for i, y in enumerate((0.1, h * 0.5, h - 0.1)):
        soft(m, "box", "Board", (w + 0.2, 0.24, 2.2), (0, y, 0), c, "Wood")
    soft(m, "box", "Door", (w / 2, h - 0.4, 0.16), T(-w / 2 - 0.4, h / 2, 1.4) * RY(-60), c, "Wood")
    spot(m, 0, h + 0.05, 0.3, kind)


def bed(g, at, c=(92, 110, 140)):
    m = g.model("Bed", at)
    m.box("Frame", (3.4, 1.1, 6.6), (0, 0.6, 0), WOOD, "Wood")
    soft(m, "box", "Mattress", (3.2, 0.5, 6.2), (0, 1.35, 0), (196, 190, 172), "Fabric")
    soft(m, "box", "Blanket", (3.5, 0.3, 4.2), T(0, 1.6, 0.9) * RY(4), c, "Fabric")
    soft(m, "box", "Pillow", (2.2, 0.5, 1.2), T(0, 1.75, -2.3) * RY(8), WHITE, "Fabric")
    soft(m, "box", "Head", (3.6, 2.6, 0.3), (0, 1.6, -3.4), shade(WOOD, -0.2), "Wood")


def stand(g, at, w=8, kind="Food", empty=0.45):
    """shelves of a shop, seen from both sides"""
    m = g.model("Stand", at)
    m.box("Middle", (w, 5, 0.3), (0, 2.5, 0), (170, 168, 158), "Metal")
    cs = ((196, 60, 44), (62, 116, 72), (222, 176, 60), (70, 110, 170), (230, 226, 214), (190, 110, 50))
    for s in (-1, 1):
        for y in (0.5, 2.2, 3.9):
            soft(m, "box", "Shelf", (w, 0.16, 1.4), (0, y, s * 0.8), STEEL, "Metal")
            x = -w / 2 + 0.5
            while x < w / 2 - 0.3:
                if rnd.random() > empty:
                    c = cs[rnd.randrange(6)]
                    if rnd.random() < 0.6:
                        soft(m, "cyl", "Tin", 0.9, 0.66, (x, y + 0.53, s * 0.9), c, "Metal")
                    else:
                        soft(m, "box", "Pack", (0.64, 1.0, 0.5), (x, y + 0.58, s * 0.9), c, SP)
                x += 0.95
        spot(m, -w * 0.26 * s, 2.3, s * 1.2, kind)
        spot(m, w * 0.26 * s, 0.6, s * 1.2, kind)
    m.box("Solid", (w, 4, 2.6), (0, 2, 0), (0, 0, 0), SP, t=1)


def crate(g, x, z, s, turn=0, y=0, c=PLANK):
    m = g.model("Crate", T(x, y + s / 2, z) * RY(turn))
    m.box("Body", (s - 0.2, s - 0.2, s - 0.2), (0, 0, 0), shade(c, -0.2), "WoodPlanks")
    for a in (-1, 1):
        for b in (-1, 1):
            soft(m, "box", "Edge", (0.36, s, 0.36), (a * (s / 2 - 0.16), 0, b * (s / 2 - 0.16)), c, "Wood")
        soft(m, "box", "Edge", (s, 0.36, 0.3), (0, a * (s / 2 - 0.18), s / 2 - 0.14), c, "Wood")
        soft(m, "box", "Edge", (s, 0.36, 0.3), (0, a * (s / 2 - 0.18), -s / 2 + 0.14), c, "Wood")


def barrel(g, x, z, c=RUST, fire=False):
    m = g.model("Barrel", T(x, 0, z))
    m.cyl("Body", 3.8, 2.5, (0, 1.9, 0), c, "Metal")
    for y in (0.2, 1.4, 2.5, 3.7):
        soft(m, "cyl", "Ring", 0.18, 2.66, (0, y, 0), shade(c, -0.25), "Metal")


def car(g, at, c, burnt=False, spots=1):
    m = g.model("Car", at)
    if burnt:
        c = (70, 58, 50)
    mat = "CorrodedMetal" if burnt else "Metal"
    m.box("Body", (5.4, 1.7, 12), (0, 1.75, 0), c, mat)
    m.box("Cabin", (4.9, 1.7, 5.6), (0, 3.3, 0.5), DARK if burnt else (54, 74, 84), "Glass" if not burnt else mat)
    soft(m, "box", "Roof_", (4.8, 0.3, 5.0), (0, 4.25, 0.5), c, mat, shadow=True)
    for s in (-1, 1):
        for z in (-2.2, 0.5, 3.2):
            soft(m, "box", "Pillar", (0.24, 1.7, 0.3), (s * 2.42, 3.35, z), c, mat)
        soft(m, "box", "Low", (0.16, 0.5, 11.4), (s * 2.72, 1.2, 0), DARK, SP)
        for z in (-3.8, 3.8):
            m.cyl("Tyre", 0.9, 2.3, (s * 2.5, 1.12, z), (26, 26, 28), SP, axis="x", solid=False)
            soft(m, "cyl", "Rim", 0.96, 1.1, (s * 2.5, 1.12, z), STEEL, "Metal", axis="x")
        soft(m, "box", "Lamp", (1.0, 0.6, 0.12), (s * 1.9, 2.0, -6.03), (240, 236, 200), SP)
        soft(m, "box", "Lamp", (1.0, 0.5, 0.12), (s * 1.9, 2.0, 6.03), RED, SP)
    soft(m, "box", "Bumper", (5.5, 0.6, 0.5), (0, 1.2, -6.1), IRON, "Metal")
    soft(m, "box", "Bumper", (5.5, 0.6, 0.5), (0, 1.2, 6.1), IRON, "Metal")
    soft(m, "box", "Grill", (2.2, 0.6, 0.1), (0, 1.95, -6.04), DARK, SP)
    if not burnt:
        for k in range(3):
            soft(m, "box", "Rust", (rnd.uniform(0.7, 1.7), 0.05, rnd.uniform(0.7, 1.7)), T(rnd.uniform(-1.8, 1.8), 2.62, rnd.uniform(-5, -3)) * RY(rnd.uniform(0, 90)), RUST, "CorrodedMetal")
    if spots:
        spot(m, 0, 2.6, -4.4)


def tree(g, x, z, h, kind="oak"):
    m = g.model("Tree", T(x, 0, z) * RY(rnd.uniform(0, 360)))
    bark = (86, 64, 46)
    if kind == "pine":
        m.cyl("Trunk", h * 0.4, h * 0.05 + 0.5, (0, h * 0.2, 0), bark, "Wood")
        n = 6
        for i in range(n):
            w = h * 0.46 * (1 - i / n) ** 1.1 + 0.7
            soft(m, "box", "Leaf", (w, h * 0.14, w), T(0, h * (0.24 + i * 0.14), 0) * RY(i * 38) * RZ(rnd.uniform(-4, 4)), shade((62, 92, 58), i * 0.07), "Grass", shadow=i % 2 == 0)
    elif kind == "dead":
        m.cyl("Trunk", h * 0.6, h * 0.07 + 0.3, (0, h * 0.3, 0), (74, 64, 56), "Wood")
        for i in range(6):
            a, y = i * 2.1, h * (0.34 + 0.07 * i)
            r = h * rnd.uniform(0.2, 0.32)
            e = (math.cos(a) * r, y + r * 0.7, math.sin(a) * r)
            soft(m, "rod", "Branch", (0, y, 0), e, h * 0.03, (74, 64, 56), "Wood")
            soft(m, "rod", "Branch", e, (e[0] * 1.3, e[1] + r * 0.5, e[2] * 0.8), h * 0.016, (74, 64, 56), "Wood")
    else:
        m.cyl("Trunk", h * 0.5, h * 0.07 + 0.5, (0, h * 0.25, 0), bark, "Wood")
        for i, (dx, y, dz, s) in enumerate(((0, 0.68, 0, 0.5), (0.2, 0.55, 0.1, 0.36), (-0.2, 0.58, -0.1, 0.38), (0.04, 0.54, -0.22, 0.34), (0, 0.86, 0.04, 0.3))):
            soft(m, "box", "Leaf", (h * s, h * s * 0.7, h * s), T(dx * h, y * h, dz * h) * RY(i * 31) * RZ(rnd.uniform(-9, 9)), shade((78, 106, 56), rnd.uniform(-0.1, 0.12)), "Grass", shadow=i < 3)


def bush(g, x, z, s=2.4):
    for i in range(3):
        a = i * 2.1
        soft(g, "box", "Leaf", (s, s * 0.8, s), T(x + math.cos(a) * s * 0.4, s * 0.3, z + math.sin(a) * s * 0.4) * RY(rnd.uniform(0, 90)) * RX(rnd.uniform(-14, 14)), shade((74, 100, 54), rnd.uniform(-0.12, 0.12)), "Grass")


def rock(g, x, z, s, c=(122, 122, 116)):
    g.box("Rock", (s * 1.3, s, s), T(x, s * 0.3, z) * RY(rnd.uniform(0, 90)) * RX(rnd.uniform(-16, 16)) * RZ(rnd.uniform(-16, 16)), c, "Slate")


def rubble(g, x, z, r, n=6, c=CONCRETE):
    for _ in range(n):
        a, k, s = rnd.uniform(0, 6.28), rnd.uniform(0, r), rnd.uniform(0.6, 1.9)
        soft(g, "box", "Rubble", (s * 1.4, s * 0.6, s), T(x + math.cos(a) * k, s * 0.2, z + math.sin(a) * k) * RY(rnd.uniform(0, 90)) * RZ(rnd.uniform(-20, 20)), shade(c, rnd.uniform(-0.2, 0.1)), "Concrete")


def fence(g, a, b, h=4, c=PLANK, gap=0):
    n = max(1, round(math.dist(a, b) / 1.3))
    turn = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
    at = T((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2) * RY(turn)
    m = g.model("Fence", at)
    w = math.dist(a, b)
    for y in (h * 0.3, h * 0.75):
        m.box("Rail", (w, 0.3, 0.2), (0, y, 0), shade(c, -0.2), "Wood", solid=False, shadow=False)
    for i in range(n):
        if rnd.random() > 0.12:
            soft(m, "box", "Plank", (1.0, h * rnd.uniform(0.86, 1.05), 0.2), T(-w / 2 + (i + 0.5) * w / n, h / 2, 0.16) * RZ(rnd.uniform(-3, 3)), shade(c, rnd.uniform(-0.12, 0.1)), "WoodPlanks", shadow=i % 2 == 0)
    m.box("Solid", (w, h + 1, 0.5), (0, h / 2, 0), (0, 0, 0), SP, t=1)


def board(g, at, w, h, text, back, color=WHITE, glow=0.5):
    p = soft(g, "box", "Board", (w, h, 0.3), at, back, SP)
    p.sign("Back", [label(text, 0.04, 0.08, 0.92, 0.84, color)], glow=glow)
    return p


# ================================================================ the lots
def house(g, color=PLASTER, roof=(120, 62, 48)):
    b = g.model("House", T(0, 0, -3))
    room(b, 26, 20, 9, front=((-5, 4.6, 0, 7), (6, 5, 3, 7)), back=((0, 5, 3, 7),), left=((0, 5, 3, 7),), right=((3, 4.6, 0, 7),), color=color)
    gable(b, 26, 20, 9, 6, roof, wallc=color)
    wall(b, T(1, 0, -1.2) * RY(90), 11.6, 9, ((2.6, 4.6, 0, 7),), shade(color, 0.06), thick=0.6)
    table(b, T(7.5, 0, 0.5), spots=2, kind="Food")
    cabinet(b, T(10.6, 0, -7.4) * RY(0), kind="Food")
    bed(b, T(-9.6, 0, -4.4))
    cabinet(b, T(-4.4, 0, -7.6))
    soft(b, "box", "Rug", (7, 0.06, 5), (-6, 0.25, 2), (140, 60, 54), "Fabric")
    m = b.model("Sofa", T(-9, 0, 6.6) * RY(180))
    m.box("Seat", (5.4, 1.5, 2.6), (0, 0.8, 0), (86, 104, 84), "Fabric")
    m.box("Back", (5.5, 2.6, 0.7), (0, 2, -1.1), (76, 94, 74), "Fabric", solid=False)
    spot(m, 1, 1.6, 0.2)
    b.box("Chimney", (2, 6, 2), (7, 13.6, -3), BRICK, "Brick")
    soft(g, "box", "Path", (4, 0.12, 13), (-5, 0.06, 13.4), (150, 146, 134), "Cobblestone")
    fence(g, (-19, 19), (-8, 19))
    fence(g, (-2, 19), (19, 19))
    tree(g, 14, 13.6, 13)
    bush(g, -14, 12)
    bush(g, 5, 9.4, 2)
    g.box("Mail", (1, 1.4, 1.4), (-1, 3.4, 17.4), (60, 90, 140), "Metal", solid=False)
    soft(g, "box", "Post", (0.3, 3, 0.3), (-1, 1.5, 17.4), WOOD, "Wood")
    spot(g, 12, 0.1, 8.5)


def brickhouse(g):
    house(g, BRICK, (74, 78, 84))


def cottage(g):
    b = g.model("Cottage", T(3, 0, -5))
    c = (126, 88, 56)
    room(b, 20, 16, 8, front=((0, 4.6, 0, 6.6), (6.2, 3.4, 3, 6)), back=((-4, 4, 3, 6),), left=((0, 4, 3, 6),), color=c, mat="WoodPlanks")
    for y in range(1, 8, 2):
        for z in (8.05, -8.05):
            if z > 0 and y < 7:
                continue
            soft(b, "box", "Log", (21, 0.5, 0.3), (0, y, z), shade(c, -0.2), "Wood")
    gable(b, 20, 16, 8, 6, (92, 82, 66), wallc=c)
    b.box("Porch", (9, 0.5, 4), (0, 0.2, 10), PLANK, "WoodPlanks")
    for x in (-4, 4):
        b.box("Post", (0.5, 7, 0.5), (x, 3.8, 11.6), WOOD, "Wood")
    b.box("Roof", (10, 0.4, 5.4), T(0, 7.4, 10.4) * RX(10), (92, 82, 66), "Slate", solid=False)
    m = b.model("Stove", T(-7, 0, -5))
    m.box("Body", (4, 5, 3.4), (0, 2.5, 0), WHITE, "Brick")
    soft(m, "box", "Fire", (1.6, 1.2, 0.1), (0, 1.6, 1.75), (255, 130, 50), "Neon")
    m.box("Pipe", (1.4, 11, 1.4), (0, 10, 0), BRICK, "Brick", solid=False)
    table(b, T(5, 0, -3), spots=2, kind="Food")
    bed(b, T(7.6, 0, 3.2), (150, 70, 60))
    cabinet(b, T(1, 0, -6.4), w=2.4, h=4)
    # a garden and a well
    for i in range(3):
        g.box("Bed", (9, 0.6, 2), (-12, 0.2, 14 - i * 3.6), (84, 62, 44), "Ground", solid=False, shadow=False)
        for k in range(4):
            soft(g, "box", "Leaf", (0.9, 0.9, 0.9), T(-15 + k * 2, 0.7, 14 - i * 3.6) * RY(k * 40), (84, 130, 60), "Grass")
        spot(g, -10.8, 0.5, 14 - i * 3.6, "Food")
    w = g.model("Well", T(-13, 0, -11))
    w.cyl("Ring", 2.6, 4.6, (0, 1.3, 0), (130, 130, 124), "Cobblestone")
    soft(w, "cyl", "Water", 0.1, 3.4, (0, 2.62, 0), (50, 90, 110), "Glass")
    for x in (-2, 2):
        soft(w, "box", "Post", (0.4, 7, 0.4), (x, 3.6, 0), WOOD, "Wood")
    for s in (-1, 1):
        soft(w, "box", "Roof", (5.6, 0.3, 2.8), T(0, 7.4, s * 1.1) * RX(s * 38), (92, 82, 66), "Slate", shadow=True)
    spot(w, 3, 0.1, 1.4, "Drink")
    fence(g, (-19, 19), (0, 19), 3.4)
    fence(g, (-19, 19), (-19, -18), 3.4)
    tree(g, 15, 14, 15, "pine")


def shop(g):
    b = g.model("Shop", T(0, 0, -2))
    c = (190, 176, 150)
    room(b, 34, 24, 10, front=((-4, 6, 0, 8), (-12, 7, 1.6, 8), (8, 12, 1.6, 8)), back=((12, 4.6, 0, 7),), color=c, floor=(170, 168, 158), fmat="Concrete", trim=IRON)
    flat(b, 34, 24, 10)
    board(b, T(0, 11.8, 12.2), 20, 3.2, "ПРОДУКТЫ", (176, 44, 38))
    for i in range(12):
        soft(b, "box", "Awning", (2.83, 0.2, 4), T(-15.6 + i * 2.83, 8.8, 13.6) * RX(14), RED if i % 2 else WHITE, "Fabric", shadow=True)
    for x in (-8, 2.4, 12):
        stand(b, T(x, 0, -2.4) * RY(90), 11)
    m = b.model("Counter", T(-13, 0, 5) * RY(90))
    m.box("Body", (8, 3.2, 2), (0, 1.6, 0), (120, 96, 70), "Wood")
    m.box("Top", (8.4, 0.3, 2.5), (0, 3.3, 0), IRON, "Metal", solid=False)
    soft(m, "box", "Till", (1.4, 1, 1.2), (-2, 3.9, 0), DARK, "Metal")
    spot(m, 1.6, 3.45, 0)
    for i, c2 in enumerate(((186, 40, 40), (40, 96, 170))):
        f = b.model("Fridge", T(-13.4 + i * 4, 0, -9.6))
        f.box("Body", (3.6, 7, 2), (0, 3.5, 0), c2, "Metal")
        soft(f, "box", "Glass", (2.8, 5.4, 0.1), (0, 3.8, 1.04), (190, 225, 240), "Neon")
        spot(f, 0, 0.1, 2, "Drink")
    rubble(g, 12, 15.6, 3, 4)
    cart = g.model("Cart", T(-8, 0, 15.6) * RY(30) * RZ(88) * T(0, 0, 0))
    soft(cart, "box", "Basket", (2, 2, 3), (1.4, 0, 0), STEEL, "Metal", t=0.35)
    barrel(g, 17, 14, (70, 86, 60))


def pharmacy(g):
    b = g.model("Pharmacy", T(0, 0, -3))
    room(b, 24, 20, 9.4, front=((0, 5, 0, 7.4), (-7.6, 5, 2.4, 7), (7.6, 5, 2.4, 7)), left=((-3, 4.6, 0, 7),), color=(206, 214, 206), floor=(196, 202, 196), fmat="Concrete", trim=(60, 130, 90))
    flat(b, 24, 20, 9.4)
    board(b, T(0, 10.4, 10.2), 14, 2.6, "АПТЕКА", (36, 124, 78))
    k = b.model("Cross", T(9.6, 9.4, 10.6))
    for size in ((3.4, 1.1, 0.4), (1.1, 3.4, 0.44)):
        soft(k, "box", "Cross", size, (0, 0, 0), (70, 240, 130), "Neon")
    m = b.model("Counter", T(0, 0, -4))
    m.box("Body", (14, 3.2, 1.8), (0, 1.6, 0), (230, 232, 226), SP)
    soft(m, "box", "Stripe", (14.1, 0.5, 1.9), (0, 2.4, 0), (36, 124, 78), SP)
    spot(m, -4, 3.25, 0, "Med")
    spot(m, 3, 3.25, 0, "Med")
    for x in (-7.4, 0, 7.4):
        cabinet(b, T(x, 0, -8.2), 5, 6, (220, 224, 216), "Med")
    stand(b, T(-7, 0, 3.4), 6, "Med", 0.6)
    m = b.model("Bench", T(8, 0, 4) * RY(-90))
    m.box("Seat", (6, 0.4, 1.8), (0, 1.6, 0), (60, 130, 90), SP)
    m.box("Leg", (5, 1.4, 0.4), (0, 0.7, 0), IRON, "Metal", solid=False)
    spot(m, 1, 1.8, 0)
    car(g, T(-12.6, 0, 13.4) * RY(76), WHITE)
    tree(g, 16.4, 14, 12)


def gas(g):
    c = g.model("Canopy", T(-3, 0, 6))
    c.box("Roof", (28, 1.4, 18), (0, 13, 0), (196, 60, 44), "Metal")
    soft(c, "box", "Band", (28.3, 0.5, 18.3), (0, 12.7, 0), WHITE, "Metal")
    for x in (-10, 10):
        c.box("Post", (1.2, 12.4, 1.2), (x, 6.2, 0), STEEL, "Metal")
        c.box("Kerb", (3.4, 0.6, 9), (x, 0.3, 0), CONCRETE)
        for z in (-2.6, 2.6):
            p = c.model("Pump", T(x, 0.6, z))
            p.box("Body", (1.8, 4.6, 1.4), (0, 2.3, 0), (214, 70, 50) if z < 0 else YELLOW, "Metal")
            soft(p, "box", "Screen", (1.2, 0.9, 1.44), (0, 3.6, 0), (160, 230, 190), "Neon")
            soft(p, "rod", "Hose", (1.0, 3.6, 0), (1.5, 1.4, 0.3), 0.2, DARK, SP)
        spot(c, x, 0.65, 0, "Tool")
    board(c, T(0, 13.1, 9.3), 10, 1.8, "АЗС 365", DARK, YELLOW, 0.9)
    b = g.model("Kiosk", T(3, 0, -11))
    room(b, 24, 15, 9, front=((-6, 5, 0, 7), (5, 9, 2.4, 7)), color=(190, 194, 190), floor=(150, 150, 144), fmat="Concrete", trim=RED)
    flat(b, 24, 15, 9)
    stand(b, T(5, 0, -1.6), 10)
    m = b.model("Counter", T(-8, 0, -4.4))
    m.box("Body", (6, 3.2, 1.8), (0, 1.6, 0), (90, 96, 100), "Metal")
    spot(m, 0, 3.25, 0, "Tool")
    spot(b, 9.4, 0.25, 4.4, "Drink")
    for z in (-16, -13, -10):
        barrel(g, -15.6, z, (190, 46, 38))
    spot(g, -12.6, 0.1, -13, "Tool")
    car(g, T(-3, 0, 8.6) * RY(6), (60, 110, 150))
    s = g.model("Price", T(16.6, 0, 16))
    s.box("Post", (0.8, 12, 0.8), (0, 6, 0), IRON, "Metal")
    p = soft(s, "box", "Board", (5, 6, 0.6), (0, 11, 0), (30, 34, 40), "Metal", shadow=True)
    for face in ("Back", "Front"):
        p.sign(face, [label("АИ-92  --.--", 0.06, 0.1, 0.88, 0.3, YELLOW), label("АИ-95  --.--", 0.06, 0.4, 0.88, 0.3, YELLOW), label("НЕТ", 0.06, 0.7, 0.88, 0.24, (255, 90, 70))], glow=0.7)


def garage(g):
    for i in range(3):
        b = g.model("Box", T(-13 + i * 13, 0, -9))
        c = ((150, 86, 66), (120, 128, 120), (156, 140, 110))[i]
        wall(b, T(0, 0, -8), 12.6, 9, (), c, "Brick")
        wall(b, T(-6, 0, 0) * RY(90), 16, 9, (), c, "Brick", thick=0.7)
        wall(b, T(6, 0, 0) * RY(90), 16, 9, (), c, "Brick", thick=0.7)
        b.box("Floor", (12, 0.2, 16), (0, 0.06, 0), (120, 118, 112), "Concrete", shadow=False)
        b.box("Roof", (13, 0.6, 17.4), T(0, 9.4, 0) * RX(3), (84, 76, 70), "CorrodedMetal")
        b.box("Beam", (12.6, 1.2, 0.8), (0, 8.44, 8), IRON, "Metal")
        if i == 1:
            b.box("Gate", (11, 7.6, 0.4), (0, 3.9, 8.1), (90, 110, 96), "CorrodedMetal")
            soft(b, "box", "Mark", (3, 3, 0.1), T(0, 4, 8.34), YELLOW, "Metal").sign("Back", [label("%d" % (i + 1), color=DARK)], glow=0.1)
        else:
            soft(b, "box", "Gate", (5.4, 7.6, 0.3), T(-8, 3.9, 10.2) * RY(-50), (90, 110, 96), "CorrodedMetal", shadow=True)
        if i == 0:
            car(b, T(0.6, 0, -1) * RY(3), (170, 150, 60))
        if i == 2:
            table(b, T(0, 0, -6), 8, 2.4, spots=3, kind="Tool")
            cabinet(b, T(-4.4, 0, 1) * RY(90), 4, 5, IRON, "Tool")
            for z in (-1, 2.4):
                soft(b, "cyl", "Tyre", 0.9, 2.6, (4.4, 0.5, z), (28, 28, 30), SP)
                soft(b, "cyl", "Tyre", 0.9, 2.6, (4.4, 1.4, z), (28, 28, 30), SP)
            spot(b, 4.4, 1.9, 2.4, "Tool")
    car(g, T(6, 0, 11) * RY(70), (140, 60, 50), burnt=True)
    barrel(g, -16, 8)
    barrel(g, -13.4, 9.4, (60, 92, 110))
    crate(g, 16.4, 6, 3, 12)
    spot(g, -8, 0.1, 8, "Tool")
    spot(g, 16.4, 3.1, 6)


def ruin(g):
    """what is left of a block of flats"""
    b = g.model("Ruin", T(0, 0, -4))
    c = (150, 142, 126)
    room(b, 34, 22, 10, front=((-11, 5, 0, 7.4), (-3, 5, 3, 7.4), (5, 5, 3, 7.4), (12.4, 5, 0, 7.4)), back=((-10, 5, 3, 7), (0, 5, 0, 7), (10, 5, 3, 7)), left=((0, 5, 3, 7),), right=((0, 6, 0, 8),), color=c, floor=(120, 114, 104), fmat="Concrete")
    wall(b, T(0, 0, 0) * RY(90), 20, 10, ((5, 5, 0, 7.4),), shade(c, -0.1), thick=0.7)
    b.box("Slab", (34.8, 1, 14), (0, 10.5, -4), (120, 118, 112))
    b.box("Slab", (15.2, 1, 9), T(-10.1, 10.5, 7.4), (120, 118, 112))
    b.box("Slab", (12, 1, 8), T(10, 6.4, 7) * RX(38), (120, 118, 112), solid=False)
    wall(b, T(-6, 11, -10.5) * RY(180), 22, 9, ((-5, 5, 3, 7), (4, 5, 3, 7)), c)
    wall(b, T(-16.5, 11, -4) * RY(-90), 13, 9, ((0, 5, 3, 7),), c)
    wall(b, T(-13, 11, 11 - 0.5), 8, 6, (), c)
    b.box("Slab", (12.4, 0.9, 8), (-11, 20.4, -6.6), (120, 118, 112))
    wall(b, T(-11, 21, -10.5) * RY(180), 11, 6, ((0, 4, 2, 6),), c)
    for i in range(14):
        soft(b, "rod", "Rebar", (rnd.uniform(-2, 16), 10.6, rnd.uniform(2.4, 3.4)), (rnd.uniform(-2, 16), rnd.uniform(9, 13), rnd.uniform(4, 6)), 0.16, RUST, "CorrodedMetal")
    table(b, T(-11, 0, -3), spots=2, kind="Food")
    bed(b, T(-5, 0, -6))
    cabinet(b, T(13.6, 0, -8.6), kind="")
    cabinet(b, T(4, 0, -8.6), 3, 5, (120, 120, 126), "Food")
    rubble(b, 9, 6, 5, 10, c)
    rubble(g, -6, 14, 7, 8, c)
    spot(b, 8, 0.2, -2)
    spot(g, 2, 0.1, 13)
    car(g, T(14, 0, 14) * RY(100), (70, 90, 130))


def hangar(g):
    b = g.model("Hangar", T(0, 0, -3))
    c = (112, 122, 122)
    room(b, 36, 28, 12, front=((-6, 12, 0, 10),), back=((9, 5, 0, 7.4),), left=((0, 8, 7, 10),), right=((0, 8, 7, 10),), color=c, mat="CorrodedMetal", floor=(126, 124, 118), fmat="Concrete", trim=YELLOW)
    for i, x in enumerate((-15, -9, -3, 3, 9, 15)):
        a = (x / 18) * 24
        b.box("Roof", (6.6, 0.5, 29), T(x, 15.4 - x * x * 0.013, 0) * RZ(-a), (96, 104, 104), "CorrodedMetal")
    for z in (-13.5, 13.5):
        b.box("Gable", (30, 2.4, 0.8), (0, 13, z), c, "CorrodedMetal")
        b.box("Gable", (17, 1.4, 0.8), (0, 14.6, z), c, "CorrodedMetal", solid=False)
    board(b, T(9, 8.4, 14.2), 12, 3, "СКЛАД № 7", (50, 60, 62), YELLOW, 0.3)
    for x, z, s, a, y in ((-13, -8, 4, 6, 0), (-13, -8, 3, 24, 4), (-8.4, -9.4, 3.4, -10, 0), (12, -9, 4, 0, 0), (12.4, -4.4, 3.6, 14, 0), (12, -9, 3, 30, 4), (13, 5, 4, -8, 0)):
        crate(b, x, z, s, a, y)
    for x, y, z, k in ((-8.4, 3.45, -9.4, ""), (12.4, 3.7, -4.4, "Tool"), (13, 4.05, 5, "Ammo"), (-13, 0.2, -3.6, "Tool"), (0, 0.25, -11, "Food"), (4, 0.25, 6, "")):
        spot(b, x, y, z, k)
    f = b.model("Loader", T(3, 0, -5) * RY(30))
    f.box("Body", (3, 2.4, 5), (0, 1.8, 0), YELLOW, "Metal")
    f.box("Cage", (2.8, 3.4, 2.4), (0, 4.4, 0.4), IRON, "Metal", t=0.45, solid=False)
    for x in (-0.8, 0.8):
        soft(f, "box", "Fork", (0.4, 0.2, 3.6), (x, 0.4, -4), IRON, "Metal")
        soft(f, "box", "Mast", (0.3, 6, 0.4), (x, 3.2, -2.7), IRON, "Metal")
    for s in (-1, 1):
        for z in (-1.6, 1.6):
            soft(f, "cyl", "Tyre", 0.6, 1.7, (s * 1.6, 0.85, z), (28, 28, 30), SP, axis="x")
    for y, z in ((0, 0),):
        soft(b, "box", "Lamp", (6, 0.2, 0.8), (0, 13.4, 0), (255, 240, 200), "Neon")
    barrel(g, 15, 15.6, (60, 92, 110))
    barrel(g, 12.2, 16.4, YELLOW)


def containers(g):
    cs = ((170, 62, 48), (52, 96, 140), (196, 140, 44), (70, 116, 84))
    def box(x, z, turn, c, y=0, open_=False):
        m = g.model("Container", T(x, y, z) * RY(turn))
        m.box("Floor", (7.9, 0.4, 17.9), (0, 0.2, 0), IRON, "Metal")
        m.box("Roof_", (8.1, 0.4, 18.1), (0, 8.24, 0), c, "Metal")
        for s in (-1, 1):
            m.box("Side", (0.4, 8, 18), (s * 3.8, 4.2, 0), c, "CorrodedMetal")
            for k in range(8):
                soft(m, "box", "Rib", (0.2, 7.4, 0.8), (s * 4.06, 4.2, -7.8 + k * 2.23), shade(c, -0.14), "Metal")
        m.box("Back", (7.3, 7.9, 0.4), (0, 4.2, -8.72), c, "CorrodedMetal")
        if open_:
            for s in (-1, 1):
                soft(m, "box", "Door", (3.8, 7.8, 0.3), T(s * 5.2, 4.2, 10.2) * RY(s * 50), shade(c, -0.1), "CorrodedMetal", shadow=True)
            crate(m, -1.6, -6, 3, 8, 0.4)
            spot(m, 1.8, 0.45, -6.4, "Food")
            spot(m, 1, 0.45, -1.6)
            spot(m, -1.6, 3.5, -6, "Ammo")
        else:
            m.box("Door", (7.3, 7.9, 0.4), (0, 4.2, 8.77), shade(c, -0.1), "CorrodedMetal")
            for x2 in (-1, 1):
                soft(m, "box", "Bar", (0.2, 7.6, 0.2), (x2, 4.2, 9.1), STEEL, "Metal")
    box(-14, -8, 0, cs[0], open_=True)
    box(-3, -9, 0, cs[1])
    box(-3, -8.4, 4, cs[3], 8.4)
    box(13, -13.6, 90, cs[2])
    box(10, 11, -96, cs[3], open_=True)
    box(-13, 14.6, 90, cs[1])
    crate(g, 5.6, -2, 3.4, 20)
    barrel(g, 17, 0, (60, 92, 110))
    barrel(g, 16, 3, RUST)
    spot(g, 5.6, 3.5, -2, "Tool")
    spot(g, 0, 0.1, 5)


def army(g):
    def tent(x, z, turn):
        m = g.model("Tent", T(x, 0, z) * RY(turn))
        c = (92, 104, 72)
        for s in (-1, 1):
            m.box("Cloth", (0.3, 9.6, 14), T(s * 3.6, 4.2, 0) * RZ(s * 40), c, "Fabric")
        soft(m, "box", "Crest", (0.6, 0.5, 14.6), (0, 7.8, 0), shade(c, -0.3), "Wood")
        m.wedge("Back", (0.2, 7.6, 6.6), T(-3.3, 3.8, -6.8) * RY(90), shade(c, -0.1), "Fabric")
        m.wedge("Back", (0.2, 7.6, 6.6), T(3.3, 3.8, -6.8) * RY(-90), shade(c, -0.1), "Fabric")
        soft(m, "box", "Floor", (12, 0.1, 13.6), (0, 0.07, 0), (80, 76, 60), "Fabric")
        for s, k in ((-1, "Med"), (1, "Ammo")):
            b = m.model("Cot", T(s * 3.6, 0, -2.4))
            b.box("Bed", (2.2, 0.3, 6), (0, 1.2, 0), (120, 124, 92), "Fabric")
            b.box("Leg", (2, 1, 0.3), (0, 0.6, 2.4), IRON, "Metal", solid=False)
            b.box("Leg", (2, 1, 0.3), (0, 0.6, -2.4), IRON, "Metal", solid=False)
            spot(b, 0, 1.4, 0, k)
    tent(-11, -9, 0)
    tent(8, -10, 0)
    for x, z, a in ((-6, 9, 0), (6, 9, 0), (17, 3, 90)):
        m = g.model("Bags", T(x, 0, z) * RY(a))
        for r in range(3):
            for i in range(4 - r % 2):
                soft(m, "box", "Bag", (2.3, 1, 1.6), T((i - 1.5 + (r % 2) * 0.5) * 2.34, 0.5 + r * 0.92, 0) * RY(rnd.uniform(-5, 5)), shade((150, 134, 96), rnd.uniform(-0.1, 0.1)), "Fabric", shadow=True)
        m.box("Solid", (9.2, 2.8, 1.6), (0, 1.4, 0), (0, 0, 0), SP, t=1)
    t = g.model("Tower", T(-14, 0, 13))
    for x in (-2.6, 2.6):
        for z in (-2.6, 2.6):
            t.box("Post", (0.6, 15, 0.6), (x, 7.5, z), WOOD, "Wood")
    t.box("Deck", (7, 0.5, 7), (0, 11, 0), PLANK, "WoodPlanks", solid=False)
    t.box("Roof", (8, 0.5, 8), T(0, 15.4, 0) * RX(6), (92, 82, 66), "Slate", solid=False)
    for a in range(4):
        soft(t, "box", "Wall", (7, 2.4, 0.3), RY(a * 90) * T(0, 12.4, 3.4), PLANK, "WoodPlanks")
        soft(t, "rod", "Brace", (RY(a * 90) * T(-2.6, 1, 2.7)).p, (RY(a * 90) * T(2.6, 10, 2.7)).p, 0.3, WOOD, "Wood")
    for x, z, w in ((0, -2, "Ammo"), (3.6, 13.6, "Ammo"), (14, 9.4, "")):
        m = g.model("Case", T(x, 0, z) * RY(rnd.uniform(-20, 20)))
        m.box("Body", (4, 1.8, 2.2), (0, 0.9, 0), (84, 98, 62), "Metal")
        soft(m, "box", "Lid", (4.1, 0.3, 2.3), (0, 1.7, 0), (66, 78, 48), "Metal")
        spot(m, 0, 1.9, 0, w)
    flag = g.model("Flag", T(15, 0, 15))
    flag.cyl("Pole", 14, 0.4, (0, 7, 0), STEEL)
    soft(flag, "box", "Cloth", (5, 3, 0.14), (2.6, 12, 0), (84, 98, 62), "Fabric").sign("Back", [label("365", color=WHITE)], glow=0.1)


def wreck(g):
    b = g.model("Bus", T(-6, 0, -6) * RY(24))
    c = (206, 170, 60)
    b.box("Floor", (8, 0.6, 26), (0, 2, 0), IRON, "Metal")
    b.box("Low", (8.2, 2.6, 26), (0, 1.9, 0), c, "Metal")
    b.box("Roof_", (8, 0.6, 26), (0, 9.4, 0), WHITE, "Metal")
    for s in (-1, 1):
        b.box("Side", (0.3, 6, 26), (s * 3.95, 6.3, 0), (90, 120, 134), "Glass", t=0.35)
        for k in range(7):
            soft(b, "box", "Post", (0.44, 6, 0.6), (s * 3.95, 6.3, -12.6 + k * 4.2), c, "Metal")
        for z in (-8, 8):
            soft(b, "cyl", "Tyre", 1.1, 3.2, (s * 3.8, 1.5, z), (26, 26, 28), SP, axis="x")
    b.box("Front", (8, 7, 0.4), (0, 5.8, -13), c, "Metal")
    soft(b, "box", "Glass", (7, 3.6, 0.2), (0, 6.6, -13.2), (90, 120, 134), "Glass")
    board(b, T(0, 9.2, -13.3) * RY(180), 5, 1, "365  В НИКУДА", DARK, YELLOW, 0.9)
    car(g, T(11, 0, 4) * RY(-38), (150, 60, 54))
    car(g, T(9, 0, -13) * RY(64), (90, 100, 110), burnt=True, spots=0)
    car(g, T(-11, 0, 14) * RY(96), (60, 90, 80))
    for x, z in ((2, 8), (4.4, 10.6), (15.6, -4), (-2, 17)):
        m = g.model("Cone", T(x, 0, z))
        soft(m, "box", "Foot", (1.6, 0.2, 1.6), (0, 0.1, 0), (230, 110, 40), SP)
        for k, d in enumerate((1.1, 0.8, 0.5)):
            soft(m, "cyl", "Cone", 0.7, d, (0, 0.55 + k * 0.7, 0), (230, 110, 40) if k != 1 else WHITE, SP)
    for x, z, k in ((3, 0, ""), (15, -11, "Tool"), (-14, 5, "Food"), (1, 14, ""), (-1, -17, "Drink")):
        m = g.model("Bag", T(x, 0, z) * RY(rnd.uniform(0, 90)))
        m.box("Case", (2.2, 1.4, 1.2), (0, 0.7, 0), (110, 60, 50) if k else (56, 74, 104), "Fabric", solid=False)
        spot(m, 0, 1.45, 0, k)
    rubble(g, 6, 16, 3, 5, (90, 90, 92))


def forest(g):
    for x, z, h in ((-15, -14, 24), (-4, -16, 20), (9, -14, 26), (16, -4, 21), (-16, 1, 22), (-9, 13, 25), (5, 15, 20), (15, 12, 24), (0, -4, 18)):
        tree(g, x + rnd.uniform(-1.5, 1.5), z + rnd.uniform(-1.5, 1.5), h, "pine" if rnd.random() < 0.7 else "oak")
    for x, z in ((-8, -6), (7, 4), (-3, 6), (12, -9), (-13, 8)):
        bush(g, x, z, rnd.uniform(1.8, 3))
    rock(g, 6, -8, 3)
    rock(g, -11, -2, 2.2)
    m = g.model("Log", T(3, 0, 9) * RY(24))
    m.cyl("Log", 10, 1.8, (0, 0.9, 0), (96, 72, 50), "Wood", axis="x")
    soft(m, "cyl", "Cut", 0.1, 1.5, (5.02, 0.9, 0), (190, 150, 104), "Wood", axis="x")
    spot(m, 1, 1.85, 0)
    for x, z in ((-6, 2), (9.6, 0.6), (-1, 12.6)):
        for k in range(3):
            soft(g, "cyl", "Stem", 0.7, 0.24, (x + k * 0.6, 0.35, z + (k % 2) * 0.5), WHITE, SP)
            soft(g, "ball", "Cap", 0.8, (x + k * 0.6, 0.8, z + (k % 2) * 0.5), (190, 60, 44))
        spot(g, x + 1.2, 0.1, z - 1, "Food")
    spot(g, 13, 0.1, 4)


def camp(g):
    for x, z, a, c in ((-9, -8, 24, (196, 96, 44)), (9, -9, -30, (60, 110, 130))):
        m = g.model("Tent", T(x, 0, z) * RY(a))
        for s in (-1, 1):
            m.box("Cloth", (0.2, 7, 9), T(s * 2.5, 2.9, 0) * RZ(s * 42), c, "Fabric")
        soft(m, "box", "Floor", (8, 0.1, 8.6), (0, 0.07, 0), shade(c, -0.4), "Fabric")
        soft(m, "box", "Bag", (2, 0.5, 5.6), (1.4, 0.4, 0), (70, 84, 60), "Fabric")
        spot(m, -1.4, 0.15, -1.6, "Food")
        spot(m, 1.4, 0.7, 1)
    f = g.model("Fire", T(0, 0, 4))
    for k in range(8):
        a = k * math.pi / 4
        soft(f, "box", "Stone", (1.1, 0.8, 0.9), T(math.cos(a) * 2, 0.3, math.sin(a) * 2) * RY(-k * 45), (110, 110, 106), "Slate")
    for k in range(3):
        soft(f, "box", "Wood", (0.5, 0.5, 3), T(0, 0.5, 0) * RY(k * 60) * RX(12), (60, 44, 34), "Wood")
    e = soft(f, "box", "Ember", (1.3, 0.5, 1.3), (0, 0.5, 0), (255, 110, 40), "Neon")
    e.light("PointLight", (255, 140, 60), 1.4, 20)
    for x, z, a in ((-5, 6, 70), (5, 6.4, -60)):
        m = g.model("Log", T(x, 0, z) * RY(a))
        m.cyl("Log", 6, 1.4, (0, 0.7, 0), (96, 72, 50), "Wood", axis="x")
    table(g, T(0, 0, -5), 5, 2.4, spots=2, kind="Drink")
    for x, z, h in ((-16, 8, 22), (16, 5, 24), (0, -16, 21), (-17, -16, 20), (15, 16, 18)):
        tree(g, x, z, h, "pine")
    bush(g, -12, 15)
    spot(g, 11, 0.1, 9)


def swamp(g):
    for x, z, d in ((-8, -6, 15), (8, 5, 13), (-10, 12, 9), (12, -12, 10)):
        soft(g, "cyl", "Water", 0.14, d, (x, 0.08, z), (58, 82, 66), "Glass", refl=0.1)
        for _ in range(7):
            a = rnd.uniform(0, 6.28)
            soft(g, "box", "Reed", (0.16, rnd.uniform(3, 5), 0.16), T(x + math.cos(a) * d * 0.5, 2, z + math.sin(a) * d * 0.5) * RZ(rnd.uniform(-8, 8)), (112, 118, 62), "Grass")
    for x, z, h in ((-16, -14, 20), (2, -14, 17), (16, 14, 19), (-2, 9, 15), (16, -3, 16), (-17, 3, 18)):
        tree(g, x, z, h, "dead")
    h = g.model("Hut", T(9, 0, -4) * RY(-20))
    for i in range(6):
        soft(h, "box", "Bridge", (3, 0.2, 1.5), T(0, 0.3, 7 + i * 1.7) * RY(rnd.uniform(-5, 5)), PLANK, "WoodPlanks")
    room(h, 11, 10, 7, front=((0, 4.4, 0, 6),), left=((0, 3, 2.6, 5),), color=(96, 78, 58), mat="WoodPlanks")
    h.box("Roof", (13, 0.5, 12), T(0, 7.6, 0) * RX(7), (86, 82, 64), "Grass")
    table(h, T(2, 0, -2.6), 4, 2, spots=2, kind="Med")
    spot(h, -3, 0.25, -2.6, "Food")
    spot(g, -8, 0.2, -6, "Drink")
    spot(g, -4, 0.1, 15)
    rock(g, -4, -2, 2.4, (96, 104, 88))


def graves(g):
    stone = (128, 130, 126)
    k = 0
    for x in (-15, -9, -3, 9, 15):
        for z in (-2, 5, 12):
            if rnd.random() < 0.12:
                continue
            m = g.model("Grave", T(x, 0, z) * RY(rnd.uniform(-6, 6)))
            k += 1
            if k % 3 == 0:
                m.box("Cross", (0.6, 4.4, 0.5), T(0, 2.2, -1.6) * RZ(rnd.uniform(-7, 7)), WOOD, "Wood")
                soft(m, "box", "Cross", (2.4, 0.5, 0.45), T(0, 3.1, -1.6), WOOD, "Wood")
            else:
                m.box("Stone", (2.6, 3.4, 0.7), T(0, 1.7, -1.6) * RX(rnd.uniform(-6, 6)), stone, "Slate")
                m.cyl("Top", 0.7, 2.6, (0, 3.4, -1.6), stone, "Slate", axis="z", solid=False)
            soft(m, "box", "Mound", (2.6, 0.6, 4.6), (0, 0.2, 1), (84, 70, 52), "Ground")
            if k % 4 == 1:
                spot(m, 0, 0.55, 1)
    c = g.model("Crypt", T(4, 0, -13))
    room(c, 15, 11, 9, front=((0, 4.6, 0, 6.6),), color=(120, 122, 118), mat="Slate", floor=(100, 100, 98), fmat="Slate")
    gable(c, 15, 11, 9, 4, (80, 84, 88), 0.8, (120, 122, 118))
    for x in (-4.6, 4.6):
        c.cyl("Column", 9, 1.4, (x, 4.5, 6.6), (150, 150, 144), "Marble")
    m = c.model("Tomb", T(0, 0, -2))
    m.box("Body", (3.4, 2.4, 4.4), (0, 1.2, 0), (140, 142, 138), "Marble")
    soft(m, "box", "Lid", (3.8, 0.5, 4.8), T(0.5, 2.6, 0) * RY(8), (150, 152, 148), "Marble", shadow=True)
    spot(m, 0, 2.9, 0, "Ammo")
    spot(c, 5, 0.25, -3, "Med")
    tree(g, -15, -14, 17, "dead")
    tree(g, -6, -15, 14, "dead")
    fence(g, (-19, 19), (-5, 19), 4, IRON)
    fence(g, (5, 19), (19, 19), 4, IRON)


def playground(g):
    soft(g, "box", "Sand", (18, 0.14, 14), (-7, 0.07, -8), (206, 182, 124), "Sand")
    m = g.model("Slide", T(-10, 0, -9))
    for x in (-2, 2):
        for z in (-2, 2):
            m.box("Post", (0.4, 9, 0.4), (x, 4.5, z), (60, 110, 180), "Metal")
    m.box("Deck", (4.6, 0.4, 4.6), (0, 5.4, 0), YELLOW, "Metal", solid=False)
    soft(m, "box", "Roof_", (5.4, 0.4, 5.4), T(0, 9.2, 0) * RX(8), RED, "Metal", shadow=True)
    m.box("Slide", (2, 0.3, 9.6), T(0, 2.9, 6) * RX(32), (214, 70, 50), "Metal", solid=False)
    for k in range(5):
        soft(m, "box", "Step", (2, 0.2, 0.3), (0, 1 + k, -2.5), STEEL, "Metal")
    s = g.model("Swing", T(9, 0, -9) * RY(20))
    for x in (-4, 4):
        for z in (-2, 2):
            s.rod("Post", (x, 0, z), (x, 8, 0), 0.4, (60, 130, 90))
    s.rod("Bar", (-4.4, 8, 0), (4.4, 8, 0), 0.4, (60, 130, 90), solid=False)
    for x, a in ((-1.8, 12), (1.8, -6)):
        for d in (-0.8, 0.8):
            soft(s, "rod", "Chain", (x + d, 8, 0), (x + d, 2, math.sin(math.radians(a)) * 6), 0.12, STEEL)
        soft(s, "box", "Seat", (2, 0.2, 1), (x, 1.9, math.sin(math.radians(a)) * 6), RED, "Wood")
    r = g.model("Round", T(8, 0, 8))
    r.cyl("Disk", 0.4, 8, (0, 0.8, 0), (214, 120, 50), "Metal")
    for a in range(0, 360, 60):
        soft(r, "box", "Rail", (0.2, 2, 0.2), RY(a) * T(0, 2, 3.4), YELLOW, "Metal")
    r.cyl("Mast", 2.4, 0.6, (0, 1.4, 0), IRON)
    for x, z, a in ((-9, 8, 0), (-9, 14, 180)):
        b = g.model("Bench", T(x, 0, z) * RY(a))
        b.box("Seat", (6, 0.4, 1.8), (0, 1.6, 0), PLANK, "WoodPlanks")
        soft(b, "box", "Back", (6, 1.6, 0.3), (0, 2.8, -0.9), PLANK, "WoodPlanks")
        soft(b, "box", "Leg", (5, 1.5, 0.4), (0, 0.8, 0), IRON, "Metal")
        spot(b, 1, 1.85, 0.2, "Food")
    k = g.model("Kiosk", T(14.6, 0, 1) * RY(-90))
    k.box("Body", (7, 7, 5), (0, 3.5, 0), (230, 190, 200), "Metal")
    soft(k, "box", "Window", (5, 2.6, 0.2), (0, 4.4, 2.5), (60, 40, 46), SP)
    k.box("Counter", (6, 0.3, 1.4), (0, 3, 3), WHITE, "Metal", solid=False)
    board(k, T(0, 6.4, 2.7), 6.4, 1.2, "МОРОЖЕНОЕ", (200, 60, 90))
    spot(k, -1.6, 3.2, 3.1, "Food")
    spot(k, 1.6, 3.2, 3.1, "Drink")
    spot(g, -10, 0.2, -2)
    tree(g, 0, 16, 15)
    tree(g, -17, 1, 16)
    tree(g, 1, -17, 14)


def crash(g):
    h = g.model("Wreck", T(0, 0, -2) * RY(35) * RZ(9))
    c = (92, 104, 78)
    h.box("Body", (7, 6.4, 13), (0, 3, 0), c, "CorrodedMetal")
    soft(h, "box", "Hole", (0.2, 4.6, 5), (3.55, 3, 1), DARK, SP)
    h.wedge("Nose", (6.6, 4.4, 4), T(0, 2.4, -8.4), (120, 160, 170), "Glass")
    h.box("Tail", (2, 2, 13), T(0.6, 4.6, 12.4) * RX(-9), c, "CorrodedMetal", solid=False)
    h.box("Fin", (0.4, 5, 2.6), T(0.6, 7.6, 18) * RX(-10), shade(c, -0.3), "CorrodedMetal", solid=False)
    for a in (14, 104, 194):
        h.box("Blade", (13, 0.2, 1.2), T(0, 6.6, 0) * RY(a) * RZ(-9 if a != 104 else 6) * T(6, 0, 0), DARK, "Metal", solid=False)
    fire = soft(h, "box", "Ember", (2, 1.4, 2), (1, 6.8, 3), (255, 110, 40), "Neon")
    fire.light("PointLight", (255, 120, 50), 1.6, 26)
    soft(g, "cyl", "Burn", 0.12, 30, (0, 0.06, 0), (50, 44, 40), "Ground")
    for x, z, k in ((9, 6, "Ammo"), (-10, 3, "Med"), (7, -10, "Ammo"), (-7, 12, ""), (12, -2, "Food")):
        m = g.model("Case", T(x, 0, z) * RY(rnd.uniform(0, 90)))
        m.box("Body", (3.4, 1.6, 2), (0, 0.8, 0), (84, 98, 62) if k != "Med" else WHITE, "Metal")
        soft(m, "box", "Lid", (3.5, 0.3, 2.1), (0, 1.5, 0), (66, 78, 48) if k != "Med" else RED, "Metal")
        spot(m, 0, 1.7, 0, k)
    rubble(g, -4, -14, 5, 7, (90, 96, 80))
    for x, z in ((-16, -14), (16, 15), (16, -16)):
        tree(g, x, z, 17, "dead")


def barn(g):
    b = g.model("Barn", T(-2, 0, -4))
    c = (156, 54, 42)
    room(b, 28, 24, 11, front=((0, 9, 0, 9),), back=((0, 5, 0, 7),), left=((0, 4, 4, 7),), right=((0, 4, 4, 7),), color=c, mat="WoodPlanks", floor=(150, 128, 78), fmat="Grass", trim=WHITE)
    gable(b, 28, 24, 11, 8, (80, 74, 68), wallc=c)
    for s in (-1, 1):
        d = b.model("Door", T(s * 8, 4.5, 12.3))
        d.box("Leaf", (6, 8.8, 0.3), (0, 0, 0), shade(c, -0.1), "WoodPlanks", solid=False)
        for a in (34, -34):
            soft(d, "box", "Cross", (0.5, 10, 0.2), T(0, 0, 0.24) * RZ(a), WHITE, "Wood")
    for x, z, a in ((-10, -8, 0), (-6, -8.6, 10), (-10, -8, 0), (10, 2, 90)):
        b.box("Hay", (4, 2.4, 2.4), T(x, 1.4, z) * RY(a), (214, 182, 90), "Grass")
    b.box("Hay", (4, 2.4, 2.4), T(-8.4, 3.8, -8.2) * RY(6), (214, 182, 90), "Grass", solid=False)
    spot(b, -10, 2.7, -8, "Food")
    spot(b, 10, 2.7, 2)
    table(b, T(9.4, 0, -8), 6, 2.4, spots=2, kind="Tool")
    spot(b, -9, 0.25, 6)
    s = g.model("Silo", T(16, 0, -12))
    s.cyl("Body", 20, 7, (0, 10, 0), (150, 154, 156), "Metal")
    s.ball("Top", 7, (0, 20, 0), (130, 134, 136), "Metal", solid=False)
    t = g.model("Tractor", T(12, 0, 13) * RY(60))
    t.box("Body", (3, 2.6, 7), (0, 3, -1), (60, 120, 70), "Metal")
    t.box("Cab", (3.6, 4, 3), (0, 5.4, 2), (60, 120, 70), "Metal", t=0.0)
    soft(t, "box", "Glass", (3.7, 2, 2.6), (0, 6, 2), (120, 160, 170), "Glass")
    for x in (-2.2, 2.2):
        t.cyl("Tyre", 1.2, 4.6, (x, 2.3, 2), (28, 28, 30), SP, axis="x")
        soft(t, "cyl", "Rim", 1.3, 2.2, (x, 2.3, 2), YELLOW, "Metal", axis="x")
        soft(t, "cyl", "Tyre", 0.9, 2.6, (x * 0.9, 1.3, -3), (28, 28, 30), SP, axis="x")
    spot(t, 0, 4.4, -3, "Tool")
    fence(g, (-19, 19), (4, 19), 3.4, WHITE)


def power(g):
    for x, z in ((-9, -8), (3, -8)):
        m = g.model("Transformer", T(x, 0, z))
        m.box("Base", (8, 0.6, 7), (0, 0.3, 0), CONCRETE)
        m.box("Body", (5, 5.4, 4), (0, 3.3, 0), (96, 110, 104), "Metal")
        for k in range(5):
            for s in (-1, 1):
                soft(m, "box", "Fin", (0.3, 4.4, 1), (-2 + k, 3.2, s * 2.4), (84, 98, 92), "Metal")
        for k in range(3):
            soft(m, "cyl", "Isolator", 2.4, 0.7, (-1.5 + k * 1.5, 7, 0), (150, 80, 50), SP)
            soft(m, "ball", "Knob", 0.7, (-1.5 + k * 1.5, 8.3, 0), STEEL, "Metal")
        soft(m, "box", "Plate", (1.6, 1.6, 0.1), T(1.2, 4, 2.96) * RZ(0), YELLOW, "Metal").sign("Back", [label("⚡", color=DARK)], glow=0.2)
        spot(m, 0, 0.65, 3, "Tool")
    p = g.model("Pylon", T(12, 0, -4))
    for x in (-3, 3):
        for z in (-3, 3):
            p.rod("Leg", (x, 0, z), (x * 0.24, 30, z * 0.24), 0.5, STEEL)
    for y, w in ((20, 9), (25, 7)):
        soft(p, "box", "Arm", (w * 2, 0.5, 0.5), (0, y, 0), STEEL, "Metal", shadow=True)
    for k in range(5):
        y = 3 + k * 4.4
        w = 3 - y / 30 * 2.3
        for a in range(4):
            soft(p, "rod", "Brace", (RY(a * 90) * T(-w, y, w)).p, (RY(a * 90) * T(w - 0.3, y + 4, w - 0.3)).p, 0.24, STEEL)
    b = g.model("Room", T(-8, 0, 10))
    room(b, 16, 11, 8, front=((3, 4.6, 0, 6.6), (-4, 3, 3, 6)), color=(170, 160, 130), mat="Brick", floor=(120, 118, 112), fmat="Concrete")
    flat(b, 16, 11, 8)
    m = b.model("Panel", T(-3, 0, -3.8))
    m.box("Body", (8, 5.6, 1.6), (0, 2.8, 0), (110, 122, 126), "Metal")
    for i in range(6):
        soft(m, "ball", "Light", 0.4, (-3 + i * 1.2, 4.6, 0.8), ((90, 240, 120), (250, 80, 60), YELLOW)[i % 3], "Neon")
        soft(m, "box", "Dial", (0.8, 0.8, 0.1), (-3 + i * 1.2, 3.4, 0.84), WHITE, SP)
    table(b, T(5, 0, -2.6) * RY(90), 4, 2.2, spots=2, kind="Tool")
    fence(g, (-19, -18), (19, -18), 5, IRON)
    fence(g, (19, -18), (19, 8), 5, IRON)
    barrel(g, 14, 12, (60, 92, 110))
    spot(g, 10, 0.1, 13, "Tool")


def square(g):
    f = g.model("Fountain", T(0, 0, 0))
    soft(g, "cyl", "Plaza", 0.16, 36, (0, 0.08, 0), (150, 146, 136), "Cobblestone")
    f.cyl("Wall", 1.8, 14, (0, 0.9, 0), (156, 154, 146), "Marble")
    soft(f, "cyl", "Water", 0.1, 12.6, (0, 1.82, 0), (70, 110, 110), "Glass")
    f.cyl("Column", 7, 1.8, (0, 3.5, 0), (156, 154, 146), "Marble", solid=False)
    f.cyl("Bowl", 0.8, 6, (0, 5, 0), (156, 154, 146), "Marble", solid=False)
    s = f.model("Statue", T(0, 7, 0))
    for size, at in (((1.6, 2.4, 1), (0, 3.2, 0)), ((1.1, 1.2, 1.1), (0, 5.1, 0)), ((0.7, 2, 0.8), (-0.45, 1, 0)), ((0.7, 2, 0.8), (0.45, 1, 0)), ((0.6, 2.4, 0.6), (-1.1, 5, 0))):
        soft(s, "box", "Statue", size, at, (110, 130, 116), "Marble", shadow=True)
    for a in (45, 135, 225, 315):
        b = g.model("Bench", RY(a) * T(0, 0, 11.6))
        b.box("Seat", (6, 0.4, 1.8), (0, 1.6, 0), PLANK, "WoodPlanks")
        soft(b, "box", "Leg", (5, 1.5, 0.4), (0, 0.8, 0), IRON, "Metal")
        spot(b, 1.4, 1.85, 0, ("Food", "Drink", "", "Med")[a // 90])
    for x, z in ((-16, -16), (16, -16), (16, 16), (-16, 16)):
        tree(g, x, z, 14)
    for x, z in ((-10, 0), (10, 0)):
        m = g.model("Lamp", T(x, 0, z))
        m.cyl("Pole", 11, 0.5, (0, 5.5, 0), IRON)
        soft(m, "ball", "Bulb", 1.6, (0, 11.4, 0), (255, 236, 190), "Glass")
    k = g.model("Kiosk", T(0, 0, -16))
    k.box("Body", (8, 7.4, 5), (0, 3.7, 0), (60, 96, 130), "Metal")
    soft(k, "box", "Window", (6, 3, 0.2), (0, 4.4, 2.5), (40, 50, 56), "Glass")
    k.box("Counter", (7, 0.3, 1.4), (0, 2.8, 3), WHITE, "Metal", solid=False)
    board(k, T(0, 6.8, 2.7), 7.4, 1.2, "ГАЗЕТЫ", (40, 60, 90))
    spot(k, -2, 3, 3.1)
    spot(k, 2, 3, 3.1, "Drink")


def chapel(g):
    b = g.model("Chapel", T(0, 0, -3))
    c = (214, 208, 190)
    room(b, 18, 26, 12, front=((0, 5, 0, 8),), left=((-6, 3, 4, 9), (5, 3, 4, 9)), right=((-6, 3, 4, 9), (5, 3, 4, 9)), color=c, floor=(120, 90, 62), trim=(120, 90, 62))
    for s in (-1, 1):
        b.box("Roof", (11.6, 0.5, 28), T(s * 5, 15, 0) * RZ(-s * 36), (70, 92, 88), "Slate")
    for z in (-12.5, 12.5):
        for q, x in ((90, -4.4), (-90, 4.4)):
            b.wedge("Gable", (0.9, 6.4, 8.8), T(x, 15.2, z) * RY(q), c, "Concrete")
    t = b.model("Tower", T(0, 0, 9))
    t.box("Body", (7, 9, 7), (0, 20, 0), c)
    t.wedge("Top", (7.6, 6, 3.8), T(0, 27.5, -1.9), (70, 92, 88), "Slate")
    t.wedge("Top", (7.6, 6, 3.8), T(0, 27.5, 1.9) * RY(180), (70, 92, 88), "Slate")
    soft(t, "box", "Bell", (3, 4, 7.1), (0, 20.4, 0), DARK, SP)
    soft(t, "ball", "Bell", 2.4, (0, 20.4, 3.2), YELLOW, "Metal")
    for z in (-7, -2.5, 2):
        for s in (-1, 1):
            m = b.model("Pew", T(s * 4.6, 0, z))
            m.box("Seat", (5.4, 0.4, 1.6), (0, 1.6, 0), WOOD, "Wood")
            soft(m, "box", "Back", (5.4, 2, 0.3), (0, 2.6, 0.8), WOOD, "Wood")
            soft(m, "box", "Leg", (5, 1.4, 0.3), (0, 0.8, 0), WOOD, "Wood")
            if (z > 0) == (s > 0):
                spot(m, 0, 1.85, 0, "Food" if s > 0 else "")
    table(b, T(0, 0, -10), 6, 2.4, spots=3, kind="Med")
    for x in (-2.4, 2.4):
        soft(b, "cyl", "Candle", 1, 0.3, (x * 1.1, 3.4, -10.6), WHITE, SP)
        soft(b, "ball", "Flame", 0.4, (x * 1.1, 4.1, -10.6), (255, 190, 80), "Neon")
    tree(g, 15, 12, 16)
    tree(g, -15, -10, 18, "dead")
    fence(g, (-19, 19), (-4, 19), 3.4, WHITE)
    fence(g, (4, 19), (19, 19), 3.4, WHITE)
    spot(g, 12, 0.1, 0)


LOTS = dict(house=house, brickhouse=brickhouse, cottage=cottage, shop=shop, pharmacy=pharmacy, gas=gas, garage=garage, ruin=ruin, hangar=hangar,
            containers=containers, army=army, wreck=wreck, forest=forest, camp=camp, swamp=swamp, graves=graves, playground=playground, crash=crash,
            barn=barn, power=power, square=square, chapel=chapel)


# ================================================================ the ground and what stands round it
def base():
    """the ground, two roads; the far pictures: a forest or a dead city"""
    g = Node("Folder", "Ground")
    g.box("Ground", (420, 4, 440), (0, -2, 205), (96, 100, 74), "Grass")
    r = g.folder("Road")
    r.box("Road", (18, 0.24, 326), (0, 0.0, 163), (64, 65, 68), "Asphalt")
    r.box("Road", (300, 0.2, 16), (0, 0.0, 138), (64, 65, 68), "Asphalt")
    for z in range(8, 322, 11):
        if not 126 < z < 150:
            soft(r, "box", "Line", (0.6, 0.08, 5.4), (0, 0.12, z), (196, 190, 160), SP)
    for x in range(-140, 141, 11):
        if abs(x) > 12:
            soft(r, "box", "Line", (5.4, 0.08, 0.6), (x, 0.1, 138), (196, 190, 160), SP)
    for s in (-1, 1):
        for z0, z1 in ((2, 129), (147, 326)):
            r.box("Kerb", (0.8, 0.5, z1 - z0), (s * 9.3, 0.1, (z0 + z1) / 2), (140, 140, 134), "Concrete", solid=False)
    w = g.folder("Walls")
    for size, at in (((2, 90, 340), (-146, 45, 160)), ((2, 90, 340), (146, 45, 160)), ((294, 90, 2), (0, 45, 328))):
        w.box("Wall", size, at, (0, 0, 0), SP, t=1)
    return g


def around(kind):
    g = Node("Folder", "Edge" + kind)
    spots = []
    for z in range(-6, 345, 17):
        for s in (-1, 1):
            spots.append((s * rnd.uniform(156, 172), z))
    for x in range(-160, 161, 17):
        spots.append((x, rnd.uniform(338, 352)))
    for x, z in spots:
        if kind == "Forest":
            tree(g, x, z, rnd.uniform(24, 38), "pine")
        elif kind == "Dead":
            if rnd.random() < 0.75:
                tree(g, x, z, rnd.uniform(18, 30), "dead")
            else:
                rock(g, x, z, rnd.uniform(9, 16), (110, 100, 88))
        else:
            h, w = rnd.uniform(26, 74), rnd.uniform(13, 17)
            c = shade((112, 110, 106), rnd.uniform(-0.2, 0.1))
            m = g.model("Tower", T(x, 0, z) * RY(90 if abs(x) > 150 else 0))
            soft(m, "box", "Block", (w, h, 13), (0, h / 2, 0), c, "Concrete")
            soft(m, "box", "Broken", (w * 0.5, h * 0.18, 9), T(w * 0.2, h * 1.05, 0) * RZ(rnd.uniform(-9, 9)), shade(c, -0.1), "Concrete")
            y = 6
            while y < h - 4:
                for face in (-1, 1):
                    soft(m, "box", "Windows", (w * 0.82, 1.9, 0.2), (0, y, face * 6.55), (36, 42, 48), SP)
                y += 6.4
    return g


CELL = 2


def solid_cells(node, x0, z0, nx, nz):
    """rows of 0 and 1: where a zombie cannot walk. Row = z, from z0 up; column = x"""
    grid = [[0] * nx for _ in range(nz)]
    from scene import PARTS, walk
    for n, _, _ in walk(node):
        if n.cls not in PARTS or not n.props["solid"]:
            continue
        cf, size = n.props["cf"], n.props["size"]
        hy = sum(abs(cf.R[1][k]) * size[k] / 2 for k in range(3))
        if cf.p[1] - hy > 4.2 or cf.p[1] + hy < 1.3:
            continue
        hx = sum(abs(cf.R[0][k]) * size[k] / 2 for k in range(3))
        hz = sum(abs(cf.R[2][k]) * size[k] / 2 for k in range(3))
        for i in range(max(0, int((cf.p[0] - hx - x0) // CELL)), min(nx, int((cf.p[0] + hx - x0) // CELL) + 1)):
            for j in range(max(0, int((cf.p[2] - hz - z0) // CELL)), min(nz, int((cf.p[2] + hz - z0) // CELL) + 1)):
                if grid[j][i]:
                    continue
                for a in (0.25, 0.75, 1.25, 1.75):
                    for b in (0.25, 0.75, 1.25, 1.75):
                        for y in (1.4, 2.6, 4.0):
                            v = (x0 + i * CELL + a - cf.p[0], y - cf.p[1], z0 + j * CELL + b - cf.p[2])
                            if all(abs(sum(cf.R[r][k] * v[r] for r in range(3))) <= size[k] / 2 for k in range(3)):
                                grid[j][i] = 1
    return ["".join(map(str, r)) for r in grid]


def build():
    lots = Node("Folder", "Lots")
    for name, f in LOTS.items():
        rnd.seed(name)
        f(lots.add(Node("Model", name)))
    rnd.seed("edge")
    return lots, [base(), around("Forest"), around("City"), around("Dead")]


if __name__ == "__main__":
    from scene import PARTS, walk
    lots, grounds = build()
    for n in lots.children:
        c = [x for x, _, _ in walk(n) if x.cls in PARTS]
        lo = [min(x.props["cf"].p[k] for x in c) for k in (0, 2)]
        hi = [max(x.props["cf"].p[k] for x in c) for k in (0, 2)]
        print("%-12s parts %3d spots %2d" % (n.name, len(c), sum(x.name.startswith("Spot") for x in c)), [round(v) for v in lo + hi])
    print([(g.name, sum(x.cls in PARTS for x, _, _ in walk(g))) for g in grounds])
