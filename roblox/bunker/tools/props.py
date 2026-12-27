"""Things of the street: cars, trees, lamps, signs, stops, fences, litter. A thing stands at 0 and looks along +Z (a car along -Z)."""
import math

import arch
from arch import (BLUE, CONCRETE, DARK, GREEN, HOLE, IRON, PANES, PLANK, RED, RUST, SP, STEEL, TAR, WHITE, WOOD, YELLOW, bench, heap, pick, rnd, shade, soft, spot, vary)
from scene import CF, RX, RY, RZ, T, label

RUBBER = (28, 28, 30)
LEAF = ((86, 108, 54), (74, 96, 48), (98, 116, 62))


# ================================================================ cars
def wheels(m, xs, zs, d=2.4, flat=0.2):
    for x in xs:
        for z in zs:
            low = rnd.random() < flat
            m.cyl("Tyre", 0.9, d, (x, d / 2 - (0.3 if low else 0), z), RUBBER, SP, axis="x", solid=False)
            soft(m, "cyl", "Rim", 0.96, d * 0.5, (x, d / 2 - (0.3 if low else 0), z), (120, 122, 126), "Metal", axis="x")


def car(g, at, c=None, kind="sedan", state=None, spots=1):
    """kind: sedan, hatch, van, pickup, police, taxi; state: old, burnt, stripped"""
    m = g.model("Car", at)
    c = c or pick(((134, 46, 42), (58, 82, 112), (150, 146, 136), (62, 92, 74), (176, 160, 116), (84, 88, 94), (186, 184, 176), (112, 74, 52), (44, 50, 58)))
    state = state or pick(("old", "old", "old", "burnt", "stripped"))
    if kind == "police":
        c, state = (214, 216, 214), "old"
    if kind == "taxi":
        c = (206, 166, 48)
    mat = "Metal"
    if state == "burnt":
        c, mat = pick(((84, 66, 54), (66, 58, 54), (102, 74, 54))), "CorrodedMetal"
    glass = HOLE if state == "burnt" else (50, 66, 74)
    gm = SP if state == "burnt" else "Glass"
    long, wide = {"van": (15, 6.4), "pickup": (15, 6)}.get(kind, (13.4, 5.8))
    w2, l2 = wide / 2, long / 2
    dark = shade(c, -0.2)
    m.box("Body", (wide, 1.5, long), (0, 1.95, 0), c, mat)
    soft(m, "box", "Sill", (wide - 0.3, 0.6, long - 0.8), (0, 1.0, 0), (40, 42, 44), SP)
    if kind == "van":
        m.box("Cabin", (wide - 0.2, 3.7, long - 3.6), (0, 4.5, 1.6), c, mat)
        m.wedge("Screen", (wide - 0.5, 2.6, 2.0), T(0, 3.95, -l2 + 2.6), glass, gm, solid=False)
        soft(m, "box", "Hood", (wide - 0.3, 0.4, 2), (0, 2.8, -l2 + 1.1), c, mat)
        for s in (-1, 1):
            soft(m, "box", "Pane", (0.1, 1.7, 2.6), (s * (w2 - 0.08), 5.0, -l2 + 5.1), glass, gm)
            soft(m, "box", "Seam", (0.1, 3.2, 0.12), (s * (w2 - 0.07), 4.3, 0.2), DARK, SP)
            soft(m, "box", "Stripe", (0.08, 0.5, long - 3.8), (s * (w2 + 0.01), 2.2, 1.6), dark, mat)
        soft(m, "box", "Pane", (wide - 1.6, 1.6, 0.1), (0, 5, l2 - 0.17), glass, gm)
    else:
        soft(m, "box", "Hood", (wide - 0.4, 0.3, 3.7), T(0, 2.82, -l2 + 2.0) * RX(-3), c if state != "stripped" else (70, 66, 62), mat)
        back = {"hatch": l2 - 0.7, "pickup": 0.9}.get(kind, l2 - 3.4)                  # where the cabin ends
        front = -l2 + 4.0
        m.wedge("Screen", (wide - 0.7, 1.85, 2.0), T(0, 3.6, front + 1.0), glass, gm, solid=False)
        mid = (front + 2 + back - 1.2) / 2
        m.box("Cabin", (wide - 0.7, 1.85, back - 1.2 - front - 2), (0, 3.6, mid), glass, gm)
        m.wedge("Rear", (wide - 0.7, 1.85, 1.6 if kind != "pickup" else 0.8), T(0, 3.6, back - 0.4) * RY(180), glass, gm, solid=False)
        m.box("Roof_", (wide - 0.6, 0.24, back - front - 2.4), (0, 4.62, mid + 0.1), c, mat, solid=False)
        for s in (-1, 1):
            soft(m, "box", "Post", (0.16, 1.85, 0.3), (s * (w2 - 0.36), 3.6, mid), c, mat)
            soft(m, "box", "Post", (0.16, 0.2, 2.6), T(s * (w2 - 0.36), 3.64, front + 1.0) * RX(-43), c, mat)
            soft(m, "box", "Seam", (0.06, 1.3, 0.1), (s * (w2 + 0.01), 2.0, mid), DARK, SP)
            soft(m, "box", "Mirror", (0.6, 0.4, 0.3), (s * (w2 + 0.2), 3.0, front + 1.4), dark, SP)
        if kind == "pickup":
            for s in (-1, 1):
                m.box("Bed", (0.3, 1.2, l2 - 1.4), (s * (w2 - 0.2), 3.2, l2 / 2 + 0.7), c, mat, solid=False)
            m.box("Bed", (wide - 0.4, 1.2, 0.3), (0, 3.2, l2 - 0.2), c, mat, solid=False)
            if rnd.random() < 0.6:
                soft(m, "box", "Box", (2.6, 1.8, 2.4), T(-0.6, 3.6, 4) * RY(14), PLANK, "WoodPlanks", shadow=True)
        elif kind != "hatch":
            soft(m, "box", "Trunk", (wide - 0.4, 0.3, 2.5), T(0, 2.82, l2 - 1.6) * RX(2 if rnd.random() < 0.8 else -38), c, mat)
    soft(m, "box", "Bumper", (wide + 0.2, 0.7, 0.5), T(0, 1.35, -l2 - 0.1) * RZ(rnd.choice((0, 0, 5))), (54, 56, 58), SP)
    soft(m, "box", "Bumper", (wide + 0.2, 0.7, 0.5), (0, 1.35, l2 + 0.1), (54, 56, 58), SP)
    soft(m, "box", "Grill", (2.4, 0.6, 0.12), (0, 2.1, -l2 - 0.03), DARK, SP)
    for s in (-1, 1):
        soft(m, "box", "Lamp", (1.1, 0.6, 0.14), (s * (w2 - 0.8), 2.15, -l2 - 0.03), (228, 226, 204) if state == "old" else HOLE, SP)
        soft(m, "box", "Lamp", (1.0, 0.6, 0.14), (s * (w2 - 0.7), 2.15, l2 + 0.03), (150, 40, 36), SP)
    wheels(m, (-w2 + 0.3, w2 - 0.3), (-l2 + 2.6, l2 - 2.8), flat=0.35 if state != "burnt" else 0.9)
    if state != "burnt":
        for k in range(2):
            soft(m, "box", "Rust", (0.06, rnd.uniform(0.5, 0.9), rnd.uniform(0.8, 2.2)), (pick((-1, 1)) * (w2 + 0.02), rnd.uniform(1.6, 2.2), rnd.uniform(-0.4, 0.4) * long), RUST, "CorrodedMetal")
        if rnd.random() < 0.4:
            for k in range(3):
                soft(m, "box", ("Leaf", "Leaf2", "Leaf3")[k], (rnd.uniform(1, 2.4), 0.14, rnd.uniform(1, 2.4)), T(rnd.uniform(-1, 1), 4.8 if kind not in ("van", "pickup") else 2.95 if kind == "van" else 4.82, rnd.uniform(-1.4, 1.4) if kind != "van" else -l2 + 1.2) * RY(rnd.uniform(0, 90)), LEAF[k], "LeafyGrass")
    if kind == "police":
        for s in (-1, 1):
            soft(m, "box", "Band", (0.06, 0.7, long - 1.4), (s * (w2 + 0.03), 2.1, 0), (40, 72, 130), SP)
            soft(m, "box", "Beacon", (1.4, 0.5, 0.7), (s * 0.9, 5.0, 0.4), (180, 40, 40) if s < 0 else (40, 70, 180), "Glass")
    if kind == "taxi":
        soft(m, "box", "Beacon", (1.8, 0.6, 0.7), (0, 5.05, 0.4), WHITE, SP).sign("Front", [label("ТАКСИ", color=DARK)], glow=0.2)
    if spots:
        spot(m, w2 + 1.6, 0.35, 1, pick(("", "Tool", "Drink", "")))


def bus(g, at, c=(196, 150, 56), burnt=False, stripe=WHITE):
    m = g.model("Bus", at)
    mat = "CorrodedMetal" if burnt else "Metal"
    if burnt:
        c = (92, 72, 56)
    m.box("Body", (9, 3.4, 34), (0, 3.1, 0), c, mat)
    m.box("Glass", (8.7, 3.0, 33.4), (0, 6.3, 0), HOLE if burnt else (46, 60, 68), SP if burnt else "Glass")
    m.box("Top", (9, 1.3, 34), (0, 8.4, 0), c, mat)
    soft(m, "box", "Hatch", (3, 0.5, 5), (0, 9.3, -6), shade(c, -0.2), mat)
    soft(m, "box", "Hatch", (3, 0.5, 5), (0, 9.3, 8), shade(c, -0.2), mat)
    for s in (-1, 1):
        soft(m, "box", "Stripe", (0.1, 0.8, 34), (s * 4.53, 4.0, 0), stripe if not burnt else RUST, mat)
        for i in range(8):
            soft(m, "box", "Post", (0.2, 3.0, 0.5), (s * 4.42, 6.3, -16.6 + i * 4.74), c, mat)
        for i in range(3):
            if rnd.random() < 0.5:
                soft(m, "box", "Gap", (0.1, 2.7, 3.9), (s * 4.38, 6.3, -14.2 + rnd.randrange(7) * 4.74), HOLE, SP)
    for z in (-12, 1):
        soft(m, "box", "Door", (0.16, 6, 3.6), T(4.56, 4.5, z) * RZ(0 if z > 0 else -6), (60, 74, 82), "Glass")
    soft(m, "box", "Screen", (8, 3.6, 0.2), (0, 6, -17.0), HOLE if burnt else (54, 70, 78), "Glass" if not burnt else SP)
    p = soft(m, "box", "Route", (5, 1, 0.2), (0, 8.4, -17.1), DARK, SP)
    p.sign("Front", [label("7  ВОКЗАЛ", color=(255, 190, 70))], glow=0.1)
    for s in (-1, 1):
        soft(m, "box", "Lamp", (1.3, 0.8, 0.2), (s * 3.3, 2.5, -17.1), (224, 222, 200), SP)
    wheels(m, (-4, 4), (-10.5, 9.5), 3.4, 0.5)
    spot(m, 6.4, 0.35, -12, "Food")
    spot(m, 6.2, 0.35, 6)


def truck(g, at, c=(70, 96, 128), body="box", burnt=False, spots=1):
    """body: box, tent (army), dump, tanker"""
    m = g.model("Truck", at)
    m.box("Frame", (5, 1, 26), (0, 2.6, 0), (44, 46, 48), "Metal")
    m.box("Cabin", (7.6, 5.6, 5.6), (0, 5.2, -9.8), c, "Metal")
    m.wedge("Screen", (7.4, 2.6, 1.0), T(0, 6.6, -13.1), (50, 66, 74), "Glass", solid=False)
    m.box("Nose", (7.6, 2.8, 1.2), (0, 3.9, -13.1), c, "Metal", solid=False)
    for s in (-1, 1):
        soft(m, "box", "Pane", (0.1, 2.2, 3), (s * 3.83, 6.4, -10), (50, 66, 74), "Glass")
        soft(m, "box", "Lamp", (1.2, 0.8, 0.2), (s * 2.8, 3.6, -13.75), (224, 222, 200), SP)
    soft(m, "box", "Grill", (4, 1.6, 0.2), (0, 4.4, -13.72), DARK, SP)
    m.box("Bumper", (7.8, 1, 0.8), (0, 2.2, -13.6), IRON, "Metal", solid=False)
    if body == "box":
        m.box("Body", (8, 8.4, 19), (0, 7.4, 3.4), vary((178, 176, 166)), "Metal")
        for s in (-1, 1):
            for k in range(5):
                soft(m, "box", "Rib", (0.16, 8, 0.3), (s * 4.06, 7.4, -5 + k * 4.2), (150, 150, 142), "Metal")
        soft(m, "box", "Door", (3.6, 7.6, 0.2), T(-5.6, 7.3, 14.2) * RY(64), (150, 150, 142), "Metal", shadow=True)
    elif body == "tent":
        m.box("Bed", (8, 2, 18), (0, 4, 3.8), c, "WoodPlanks")
        m.box("Tent", (7.8, 4.4, 17.6), (0, 7.2, 3.8), shade(c, 0.08), "Fabric")
        for s in (-1, 1):
            soft(m, "box", "Tent", (4.3, 0.3, 17.8), T(s * 1.95, 9.9, 3.8) * RZ(-s * 20), shade(c, 0.12), "Fabric", shadow=True)
    elif body == "dump":
        m.box("Bed", (8, 0.6, 16), (0, 3.6, 4.6), c, "CorrodedMetal")
        for s in (-1, 1):
            m.box("Bed", (0.5, 4, 16), T(s * 4, 5.4, 4.6) * RZ(-s * 7), c, "CorrodedMetal")
        soft(m, "box", "Load", (7, 2.6, 13), T(0, 4.9, 5) * RX(4), (122, 108, 88), "Ground", shadow=True)
    else:
        m.cyl("Tank", 18, 7.2, (0, 6.8, 4), (186, 186, 180), "Metal", axis="z")
        for z in (-2, 4, 10):
            soft(m, "cyl", "Ring", 0.4, 7.4, (0, 6.8, z), RUST, "CorrodedMetal", axis="z")
        soft(m, "cyl", "Lid", 0.8, 2, (0, 10.6, 4), IRON, "Metal")
    wheels(m, (-3.4, 3.4), (-9.8, 5, 9.4), 3.6, 0.3)
    if spots:
        spot(m, 5.8, 0.35, 8, "Tool")


def wagon(g, at, c=(120, 74, 56), kind="box"):
    m = g.model("Wagon", at)
    m.box("Frame", (9, 1.2, 40), (0, 3.6, 0), (48, 48, 50), "Metal")
    if kind == "box":
        m.box("Body", (9.4, 10, 39), (0, 9.2, 0), c, "WoodPlanks")
        m.box("Top", (9.9, 0.8, 39.6), (0, 14.5, 0), shade(c, -0.3), "Metal")
        for s in (-1, 1):
            soft(m, "box", "Door", (0.3, 9, 8), (s * 4.85, 9, 0), shade(c, -0.14), "CorrodedMetal")
            for k in range(8):
                soft(m, "box", "Rib", (0.3, 10, 0.5), (s * 4.8, 9.2, -18.6 + k * 5.3), shade(c, -0.24), "Metal")
    else:
        m.cyl("Tank", 38, 9.4, (0, 9, 0), c, "Metal", axis="z")
        for k in range(5):
            soft(m, "cyl", "Ring", 0.4, 9.6, (0, 9, -16 + k * 8), shade(c, -0.3), "CorrodedMetal", axis="z")
        soft(m, "cyl", "Lid", 1.4, 3, (0, 14, 0), IRON, "Metal")
        soft(m, "box", "Band", (9.5, 1.4, 16), (0, 9, 0), YELLOW, "Metal")
    for z in (-15, -10, 10, 15):
        for s in (-1, 1):
            soft(m, "cyl", "Wheel", 0.6, 3.4, (s * 3, 1.9, z), (58, 50, 46), "CorrodedMetal", axis="x")


# ================================================================ green
def tree(g, x, z, h=20, kind="lime", y=0):
    m = g.model("Tree", T(x, y, z) * RY(rnd.uniform(0, 360)))
    if kind == "pine":
        m.cyl("Trunk", h * 0.62, h * 0.03 + 0.6, (0, h * 0.31, 0), (92, 66, 48), "Wood")
        for i in range(6):
            w = h * 0.4 * (1 - i / 6.4) + 0.6
            soft(m, "box", ("Leaf_", "Leaf_")[i % 2], (w, h * 0.09, w), T(rnd.uniform(-0.3, 0.3), h * (0.3 + i * 0.125), 0) * RY(i * 31) * RZ(rnd.uniform(-5, 5)) * RX(rnd.uniform(-5, 5)), shade((56, 82, 52), i * 0.05 + rnd.uniform(-0.05, 0.05)), "LeafyGrass", shadow=i % 2 == 0)
        soft(m, "box", "Leaf_", (h * 0.07, h * 0.12, h * 0.07), (0, h * 1.02, 0), (70, 98, 62), "LeafyGrass")
        return
    white = kind == "birch"
    bark = (206, 204, 194) if white else (88, 70, 54) if kind != "dead" else (92, 84, 74)
    lean = rnd.uniform(-0.04, 0.04) * h
    top = (lean, h * 0.52, lean * 0.6)
    m.rod("Trunk", (0, -0.3, 0), top, h * 0.045 + 0.35, bark, "Wood" if not white else SP)
    if white:
        for k in range(4):
            soft(m, "box", "Mark", (h * 0.05 + 0.42, 0.22, 0.7), T(lean * (0.2 + k * 0.2), h * (0.09 + k * 0.1), 0.1) * RY(k * 70), (44, 42, 40), SP)
    tips = []
    for i in range(4 if kind != "dead" else 5):
        a, r = i * 1.65 + rnd.uniform(-0.3, 0.3), h * rnd.uniform(0.16, 0.25) * (0.7 if white else 1)
        p = (top[0] * 0.8, h * (0.36 + 0.05 * i), top[2] * 0.8)
        e = (p[0] + math.cos(a) * r, p[1] + r * rnd.uniform(0.7, 1.1), p[2] + math.sin(a) * r)
        soft(m, "rod", "Branch", p, e, h * 0.02 + 0.16, bark, "Wood", shadow=True)
        tips.append(e)
        if kind == "dead":
            soft(m, "rod", "Branch", e, (e[0] * 1.25, e[1] + r * 0.6, e[2] * 1.1), h * 0.012 + 0.1, bark, "Wood")
    if kind == "dead":
        soft(m, "rod", "Branch", top, (top[0] + 1, h * 0.86, top[2] - 0.8), h * 0.022, bark, "Wood")
        return
    s = h * (0.25 if white else 0.31)
    crown = tips + [(top[0], h * 0.7, top[2]), (top[0] + s * 0.3, h * 0.84, top[2] - s * 0.2), (top[0] - s * 0.3, h * 0.62, top[2] + s * 0.3)]
    for i in range(3):                                                  # small tufts that break the outline
        a = i * 2.1 + rnd.uniform(0, 1.2)
        crown.append((top[0] + math.cos(a) * s * 0.95, h * rnd.uniform(0.56, 0.8), top[2] + math.sin(a) * s * 0.95))
    for i, (a, b, c) in enumerate(crown):
        q = s * rnd.uniform(0.86, 1.16) * (0.82 if i == 5 else 0.62 if i > 6 else 1)
        soft(m, "box", ("Leaf", "Leaf2", "Leaf3")[i % 3], (q, q * 0.8, q), T(a, b + s * 0.16, c) * RY(rnd.uniform(0, 90)) * RX(rnd.uniform(-24, 24)) * RZ(rnd.uniform(-24, 24)), vary(LEAF[i % 3], 0.08), "LeafyGrass", shadow=i % 2 == 0)


def bush(g, x, z, s=2.6, y=0):
    for i in range(3):
        a = i * 2.1 + x
        soft(g, "box", ("Leaf", "Leaf2", "Leaf3")[i], (s, s * 0.8, s), T(x + math.cos(a) * s * 0.42, y + s * 0.3, z + math.sin(a) * s * 0.42) * RY(rnd.uniform(0, 90)) * RX(rnd.uniform(-20, 20)) * RZ(rnd.uniform(-20, 20)), vary(LEAF[i], 0.1), "LeafyGrass")


def hedge(g, a, b, h=2.6):
    n = max(1, round(math.dist(a, b) / 5))
    turn = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
    for i in range(n):
        k = (i + 0.5) / n
        if rnd.random() < 0.88:
            q = h * rnd.uniform(0.8, 1.25)
            g.box(("Leaf", "Leaf2", "Leaf3")[i % 3], (math.dist(a, b) / n + 0.4, q, 2 * rnd.uniform(0.9, 1.2)), T(a[0] + (b[0] - a[0]) * k, q / 2, a[1] + (b[1] - a[1]) * k) * RY(turn + rnd.uniform(-4, 4)) * RZ(rnd.uniform(-3, 3)), vary(LEAF[i % 3]), "LeafyGrass", solid=False)


def tuft(g, x, z, s=1.0, y=0.1):
    """high grass that comes through"""
    a = rnd.uniform(0, 360)
    for k in range(3):
        h = 2.1 * s * rnd.uniform(0.7, 1.15)
        soft(g, "wedge", ("Leaf", "Leaf3", "Leaf2")[k], (0.12, h, 0.75 * s), T(x, y + h * 0.42, z) * RY(a + k * 122) * T(0, 0, 0.36 * s) * RX(rnd.uniform(8, 26)), vary(LEAF[k], 0.12), "Grass")


# ================================================================ the street
def lamp(g, x, z, turn=0, broken=None, double=False):
    """a tall street lamp, the arm looks along +Z of its frame"""
    m = g.model("Lamp", T(x, 0, z) * RY(turn))
    broken = rnd.random() < 0.14 if broken is None else broken
    m.cyl("Foot", 1.6, 1.3, (0, 0.9, 0), IRON)
    if broken:
        soft(m, "rod", "Pole", (0, 1.6, 0), (0.3, 7, 0.4), 0.6, IRON, shadow=True)
        soft(m, "rod", "Pole", (0.3, 7, 0.4), (6.4, 1.4, 9), 0.5, IRON, shadow=True)
        soft(m, "box", "Head", (1, 0.4, 2.6), T(6.8, 1.0, 9.8) * RY(30) * RX(26), IRON, "Metal")
        return
    soft(m, "cyl", "Pole", 22, 0.6, (0, 12.4, 0), IRON, shadow=True)
    for s in ((1, -1) if double else (1,)):
        soft(m, "rod", "Arm", (0, 23, 0), (0, 24.6, s * 6), 0.34, IRON)
        soft(m, "box", "Head", (1.1, 0.5, 3), T(0, 24.6, s * 7) * RX(-s * 8), (84, 88, 92), "Metal")
        soft(m, "box", "Bulb", (0.8, 0.12, 2.2), T(0, 24.32, s * 7) * RX(-s * 8), (198, 196, 178), SP)


def park_lamp(g, x, z):
    m = g.model("Lamp", T(x, 0, z))
    m.cyl("Pole", 10, 0.4, T(0, 5, 0) * RZ(rnd.uniform(-3, 3)), (38, 44, 42))
    soft(m, "cyl", "Foot", 1.2, 1.1, (0, 0.6, 0), (38, 44, 42))
    if rnd.random() < 0.8:
        soft(m, "ball", "Globe", 1.8, (0, 10.7, 0), (214, 210, 192), "Glass")
    soft(m, "cyl", "Hat", 0.3, 1.5, (0, 11.7, 0), (38, 44, 42))


def traffic_light(g, x, z, turn=0, arm=0):
    m = g.model("Lights", T(x, 0, z) * RY(turn))
    m.cyl("Pole", 14 if not arm else 18, 0.6, (0, 7 if not arm else 9, 0), (74, 78, 78))
    heads = [(0, 10.6, 0.8)]
    if arm:
        soft(m, "rod", "Arm", (0, 17.4, 0), (-arm, 18, 0), 0.4, (74, 78, 78), shadow=True)
        heads.append((-arm + 1, 16.6, 0.4))
    for a, b, c in heads:
        soft(m, "box", "Box", (1.5, 4, 1), (a, b, c), (34, 38, 38), SP, shadow=True)
        for k, col in enumerate(((96, 30, 28), (104, 84, 30), (30, 82, 50))):
            soft(m, "cyl", "Eye", 0.3, 1.0, (a, b + 1.25 - k * 1.25, c + 0.55), col, "Glass", axis="z")


SIGNS = dict(stop=("СТОП", RED, WHITE), main=("◆", WHITE, YELLOW), park=("P", BLUE, WHITE), no=("—", RED, WHITE), walk=("ПЕШЕХОДЫ", BLUE, WHITE), slow=("40", WHITE, DARK), danger=("!", YELLOW, DARK),
             bio=("☣", YELLOW, DARK), kids=("ДЕТИ", YELLOW, DARK), dead=("ТУПИК", BLUE, WHITE))


def road_sign(g, x, z, kind="slow", turn=0):
    m = g.model("RoadSign", T(x, 0, z) * RY(turn) * RZ(rnd.choice((0, 0, 0, 4, -7))))
    m.cyl("Pole", 9.4, 0.3, (0, 4.7, 0), STEEL, solid=False)
    text, back, ink = SIGNS[kind]
    if kind in ("slow", "no", "stop"):
        soft(m, "cyl", "Rim", 0.14, 3.0, (0, 8.6, 0.18), RED, SP, axis="z", shadow=True)
        soft(m, "cyl", "Plate", 0.16, 2.5, (0, 8.6, 0.22), back, SP, axis="z")
        p = soft(m, "box", "Text", (1.9, 1.3, 0.04), (0, 8.6, 0.32), back, SP)
    else:
        p = soft(m, "box", "Plate", (2.6, 2.6, 0.16), T(0, 8.4, 0.2) * RZ(45 if kind in ("main", "danger", "bio") else 0), back, SP, shadow=True)
        p = soft(m, "box", "Text", (1.7, 1.7, 0.06), (0, 8.4, 0.31), back, SP)
    p.sign("Back", [label(text, 0.02, 0.05, 0.96, 0.9, ink)], glow=0.15)


def pointer(g, x, z, turn, lines, w=22, back=(38, 78, 128)):
    """a big board with the names of the districts over the pavement"""
    m = g.model("Pointer", T(x, 0, z) * RY(turn))
    for s in (-1, 1):
        m.cyl("Pole", 14, 0.7, (s * w * 0.36, 7, 0), STEEL)
    p = m.box("Board", (w, 2.5 * len(lines) + 0.6, 0.4), (0, 14.4 + 1.2 * len(lines), 0.3), back, SP, solid=False)
    p.sign("Back", [label(t, 0.04, (i + 0.06) / len(lines), 0.92, 0.88 / len(lines), WHITE) for i, t in enumerate(lines)], glow=0.2)


def bus_stop(g, x, z, turn=0, name="ЦЕНТР"):
    m = g.model("BusStop", T(x, 0, z) * RY(turn))
    m.box("Base", (18, 0.2, 7), (0, 0.42, 0), (138, 136, 130), "Concrete", solid=False)
    for s in (-1, 1):
        for q in (-2.4, 2.2):
            m.box("Post", (0.4, 9, 0.4), (s * 8.2, 4.9, q), (70, 92, 104), "Metal")
    m.box("Roof_", (18.6, 0.5, 7.4), T(0, 9.6, 0) * RX(5), (70, 92, 104), "Metal", solid=False)
    for i in range(4):
        r = rnd.random()
        if r < 0.7:
            m.box("Pane", (3.7, 6, 0.14), (-6 + i * 4, 4.6, -2.4), (140, 164, 170), "Glass", t=0.5)
        soft(m, "box", "Rail", (4, 0.24, 0.24), (-6 + i * 4, 1.5, -2.4), (70, 92, 104), "Metal")
    m.box("Pane", (0.14, 6, 4), (-8.2, 4.6, 0), (140, 164, 170), "Glass", t=0.5)
    m.box("Bench", (11, 0.4, 1.8), (0.6, 2, -1.2), PLANK, "WoodPlanks", solid=False)
    soft(m, "box", "Leg", (9, 1.6, 0.3), (0.6, 1, -1.2), IRON, "Metal")
    p = soft(m, "box", "Plate", (10, 1.5, 0.3), (0, 10.6, 3.2), (44, 76, 120), SP)
    p.sign("Back", [label("ОСТАНОВКА «" + name + "»", 0.03, 0.1, 0.94, 0.8, WHITE)], glow=0.2)
    p = soft(m, "box", "Poster", (0.24, 5.4, 3.6), (8.2, 4.7, 0), (186, 172, 140), SP)
    p.sign("Right", [label("ЭВАКУАЦИЯ", 0.06, 0.08, 0.88, 0.2, RED), label("СБОР У ПАРКА", 0.06, 0.34, 0.88, 0.16, DARK), label("6:00", 0.2, 0.56, 0.6, 0.3, DARK)], glow=0.1)
    spot(m, 3, 2.25, -1.2, pick(("Food", "Drink")))


def bin_(g, x, z, turn=0):
    m = g.model("Bin", T(x, 0, z) * RY(turn))
    m.cyl("Body", 2.6, 1.8, T(0, 1.6, 0) * RZ(rnd.choice((0, 0, 8))), (58, 78, 66), "Metal", solid=False)
    soft(m, "cyl", "Rim", 0.24, 2.0, (0, 2.9, 0), IRON, "Metal")
    soft(m, "ball", "Bag", 1.4, (0.1, 3.0, 0), (34, 36, 38), "Fabric")


def dumpster(g, x, z, turn=0, c=(62, 96, 76)):
    m = g.model("Dumpster", T(x, 0, z) * RY(turn))
    m.box("Body", (6.4, 3.8, 4), (0, 2.4, 0), c, "Metal")
    soft(m, "box", "Rim", (6.8, 0.4, 4.4), (0, 4.3, 0), shade(c, -0.2), "Metal")
    if rnd.random() < 0.5:
        soft(m, "box", "Lid", (6.6, 0.24, 4.2), T(0, 6.1, -2.2) * RX(72), shade(c, 0.1), "Metal", shadow=True)
        for k in range(3):
            soft(m, "ball", "Bag", rnd.uniform(1.8, 2.4), (-2 + k * 2, 4.6, rnd.uniform(-0.6, 0.6)), pick(((30, 32, 34), (52, 60, 80), (150, 150, 142))), "Fabric")
    else:
        soft(m, "box", "Lid", (6.7, 0.3, 4.3), T(0, 4.8, 0) * RX(4), shade(c, 0.1), "Metal")
    for s in (-1, 1):
        for q in (-1, 1):
            soft(m, "cyl", "Wheel", 0.4, 0.8, (s * 2.6, 0.4, q * 1.5), RUBBER, SP, axis="x")
    soft(m, "ball", "Bag", 2.2, (4.4, 1.2, 0.8), (34, 36, 40), "Fabric")
    spot(m, -4.6, 0.3, 1, pick(("", "Food", "Tool")))


def trash_yard(g, x, z, turn=0):
    """the bins of a yard behind three low walls"""
    m = g.model("TrashYard", T(x, 0, z) * RY(turn))
    m.box("Base", (24, 0.24, 9), (0, 0.14, 0), (120, 118, 112), "Concrete", solid=False, shadow=False)
    m.box("Wall", (24, 5, 0.6), (0, 2.7, -4.3), (142, 128, 112), "Brick")
    for s in (-1, 1):
        m.box("Wall", (0.6, 5, 8), (s * 11.7, 2.7, -0.2), (142, 128, 112), "Brick")
    for i in range(3):
        dumpster(m, -7.4 + i * 7.2, -0.6, rnd.uniform(-8, 8), pick(((62, 96, 76), (58, 84, 116), (62, 96, 76))))


def block(g, x, z, turn=0, n=1):
    """concrete barrier of a road block"""
    for k in range(n):
        m = g.model("Barrier", T(x, 0, z) * RY(turn) * T((k - (n - 1) / 2) * 7.4, 0, 0) * RY(rnd.uniform(-6, 6)))
        m.box("Low", (7, 1.2, 2.6), (0, 0.6, 0), (156, 154, 146), "Concrete")
        m.box("High", (7, 2.6, 1.2), (0, 2.4, 0), (156, 154, 146), "Concrete")
        for q in range(3):
            soft(m, "box", "Stripe", (1, 2.2, 0.06), T(-2.2 + q * 2.2, 2.4, 0.64) * RZ(24), RED if k % 2 else YELLOW, SP)


def hedgehog(g, x, z, s=5):
    m = g.model("Hedgehog", T(x, s * 0.36, z) * RY(rnd.uniform(0, 90)))
    for e in ((1, 1, 1), (-1, 1, 1), (0, 1, -1.4)):
        k = s / 2 / math.sqrt(sum(v * v for v in e)) * 1.1
        m.rod("Beam", tuple(v * k for v in e), tuple(-v * k for v in e), 0.7, (112, 74, 54), "CorrodedMetal", square=True)


def sandbags(g, x, z, w=12, turn=0, rows=3):
    m = g.model("Sandbags", T(x, 0, z) * RY(turn))
    for j in range(rows):
        n = round(w / 2.6)
        for i in range(n):
            soft(m, "box", "Bag", (2.5, 1.0, 1.7), T(-w / 2 + (i + 0.5 + (0.3 if j % 2 else 0)) * w / n - 0.3, 0.5 + j * 0.92, 0) * RY(rnd.uniform(-7, 7)) * RZ(rnd.uniform(-4, 4)), vary((158, 140, 104), 0.08), "Fabric", shadow=j == rows - 1)
    m.box("Solid", (w, rows, 1.8), (0, rows / 2, 0), (0, 0, 0), SP, t=1)


def cone(g, x, z):
    m = g.model("Cone", T(x, 0.12, z) * (CF() if rnd.random() < 0.6 else T(0, 0.6, 0) * RX(84) * RZ(20)))
    soft(m, "box", "Foot", (1.6, 0.2, 1.6), (0, 0.1, 0), (196, 84, 40), SP)
    for k in range(3):
        soft(m, "cyl", "Cone", 0.8, 1.1 - k * 0.3, (0, 0.6 + k * 0.8, 0), WHITE if k == 1 else (206, 86, 40), SP)


def billboard(g, x, z, turn, big, small, back=(150, 52, 44), ink=WHITE, torn_=True):
    m = g.model("Billboard", T(x, 0, z) * RY(turn))
    for s in (-1, 1):
        m.box("Leg", (0.9, 16, 0.9), (s * 7, 8, 0), IRON, "Metal")
        soft(m, "rod", "Brace", (s * 7, 14, 0), (s * 7, 0, -5), 0.4, IRON)
    m.box("Frame", (26, 13, 0.8), (0, 20, 0), (70, 72, 74), "Metal", solid=False)
    p = soft(m, "box", "Paper", (25, 12, 0.2), (0, 20, 0.5), back, SP)
    p.sign("Back", [label(big, 0.05, 0.12, 0.9, 0.46, ink), label(small, 0.05, 0.62, 0.9, 0.24, ink)], glow=0.2)
    if torn_:
        soft(m, "box", "Tear", (7, 5, 0.1), T(8.6, 15.4, 0.72) * RZ(16), (186, 178, 158), SP)
        soft(m, "box", "Tear", (3.6, 6.4, 0.24), T(11.4, 14, 1.2) * RZ(-22) * RX(-18), shade(back, -0.2), "Fabric")
    for k in (-8, 0, 8):
        soft(m, "rod", "Arm", (k, 26.4, 0.4), (k, 27.4, 3.4), 0.2, IRON)
        soft(m, "box", "Spot_", (1.4, 0.6, 0.8), (k, 27.2, 3.6), DARK, SP)


def fence(g, a, b, kind="mesh", h=7, gaps=0.06):
    """kind: mesh, bars, concrete, wood, picket"""
    long = math.dist(a, b)
    step = dict(mesh=9, bars=8, concrete=11, wood=9, picket=8)[kind]
    n = max(1, round(long / step))
    w = long / n
    turn = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
    m = g.model("Fence", T(a[0], 0, a[1]) * RY(turn))
    for i in range(n):
        x = (i + 0.5) * w
        fallen = rnd.random() < gaps
        p = m.model("Panel", T(x, 0, 0) * (T(0, 0.5, h * 0.4) * RX(82 + rnd.uniform(-5, 4)) if fallen else CF()))
        if kind == "mesh":
            soft(p, "box", "Post", (0.4, h, 0.4), (-w / 2, h / 2, 0), IRON, "Metal", shadow=True)
            p.box("Mesh", (w - 0.3, h - 0.8, 0.12), (0, h / 2, 0), (128, 134, 136), "DiamondPlate", t=0.55, solid=not fallen)
            for y in (0.4, h - 0.2):
                soft(p, "box", "Rail", (w, 0.2, 0.2), (0, y, 0), IRON, "Metal")
        elif kind == "bars":
            p.box("Low", (w, 1.2, 0.9), (0, 0.6, 0), (134, 130, 122), "Concrete", solid=not fallen)
            soft(p, "box", "Post", (1.1, h, 1.1), (-w / 2, h / 2, 0), (142, 138, 128), "Concrete", shadow=True)
            for k in range(6):
                soft(p, "box", "Bar", (0.2, h - 1.8, 0.2), (-w / 2 + (k + 1) * w / 7, h / 2 + 0.4, 0), (44, 50, 48), "Metal")
            for y in (1.7, h - 0.9):
                soft(p, "box", "Rail", (w, 0.24, 0.24), (0, y, 0), (44, 50, 48), "Metal")
            if not fallen:
                p.box("Solid", (w, h, 0.4), (0, h / 2, 0), (0, 0, 0), SP, t=1)
        elif kind == "concrete":
            p.box("Plate", (w - 0.2, h, 0.5), (0, h / 2, 0), vary((146, 144, 136), 0.08), "Concrete", solid=not fallen)
            for k in (-1, 1):
                soft(p, "box", "Relief", (w * 0.36, h * 0.66, 0.66), (k * w * 0.23, h * 0.52, 0), vary((136, 134, 126), 0.05), "Concrete")
            soft(p, "box", "Post", (0.9, h + 0.4, 0.9), (-w / 2, h / 2, 0), (128, 126, 120), "Concrete")
        elif kind == "wood":
            for k in range(5):
                if rnd.random() < 0.93:
                    soft(p, "box", "Plank", (w / 5 - 0.12, h * rnd.uniform(0.9, 1.04), 0.24), T(-w / 2 + (k + 0.5) * w / 5, h / 2, 0) * RZ(rnd.uniform(-2, 2)), vary((116, 90, 64), 0.12), "WoodPlanks", shadow=True)
            soft(p, "box", "Rail", (w, 0.3, 0.2), (0, h * 0.72, -0.24), (92, 70, 50), "Wood")
            if not fallen:
                p.box("Solid", (w, h, 0.4), (0, h / 2, 0), (0, 0, 0), SP, t=1)
        else:
            for k in range(6):
                if rnd.random() < 0.9:
                    soft(p, "box", "Plank", (0.7, h, 0.2), T(-w / 2 + (k + 0.5) * w / 6, h / 2, 0) * RZ(rnd.uniform(-3, 3)), vary((214, 210, 196), 0.07), "Wood")
            for y in (h * 0.3, h * 0.76):
                soft(p, "box", "Rail", (w, 0.3, 0.2), (0, y, -0.16), (196, 192, 178), "Wood")
            if not fallen:
                p.box("Solid", (w, h, 0.4), (0, h / 2, 0), (0, 0, 0), SP, t=1)


def wire(g, a, b, sag=1.6, d=0.12):
    mid = tuple((a[i] + b[i]) / 2 - (sag if i == 1 else 0) for i in range(3))
    soft(g, "rod", "Wire", a, mid, d, DARK, SP)
    soft(g, "rod", "Wire", mid, b, d, DARK, SP)


def power_pole(g, x, z, turn=0, h=24):
    m = g.model("PowerPole", T(x, 0, z) * RY(turn))
    m.cyl("Pole", h, 0.9, T(0, h / 2, 0) * RZ(rnd.uniform(-2, 2)), (104, 84, 64), "Wood")
    soft(m, "box", "Arm", (7, 0.5, 0.5), (0, h - 1.6, 0), (104, 84, 64), "Wood", shadow=True)
    for k in (-3, 0, 3):
        soft(m, "cyl", "Cup", 0.8, 0.5, (k, h - 1, 0), (190, 196, 192), SP)


def playground(g, x, z, turn=0):
    m = g.model("Playground", T(x, 0, z) * RY(turn))
    m.box("Sand", (40, 0.2, 28), (0, 0.1, 0), (176, 156, 116), "Sand", solid=False, shadow=False)
    s = m.model("Slide", T(-11, 0, -4))
    for a in (-2, 2):
        for b in (-2, 2):
            s.box("Post", (0.5, 11, 0.5), (a, 5.5, b), BLUE, "Metal")
    s.box("Deck", (4.6, 0.4, 4.6), (0, 5.6, 0), PLANK, "WoodPlanks", solid=False)
    for q in (-1, 1):
        soft(s, "box", "Roof_", (3.4, 0.3, 5.4), T(q * 1.3, 11.6, 0) * RZ(-q * 34), RED, "Metal", shadow=True)
    soft(s, "box", "Slide", (3, 0.3, 10), T(0, 3.1, 6.4) * RX(32), YELLOW, "Metal", shadow=True)
    for q in (-1, 1):
        soft(s, "box", "Edge", (0.3, 1, 10), T(q * 1.6, 3.5, 6.4) * RX(32), RED, "Metal")
        soft(s, "rod", "Ladder", (q * 1.4, 0, -4), (q * 1.4, 6, -2.4), 0.24, STEEL)
    for k in range(4):
        soft(s, "box", "Rung", (2.8, 0.2, 0.2), (0, 1.2 + k * 1.2, -3.7 + k * 0.32), STEEL, "Metal")
    w = m.model("Swing", T(8, 0, -6))
    for q in (-6, 6):
        for b in (-2.6, 2.6):
            w.rod("Leg", (q, 0, b), (q, 10, 0), 0.4, (176, 62, 52))
    soft(w, "rod", "Bar", (-6.2, 10, 0), (6.2, 10, 0), 0.4, (176, 62, 52), shadow=True)
    for q, hang in ((-3, True), (3, False)):
        for b in (-0.9, 0.9):
            if hang or b < 0:
                soft(w, "rod", "Chain", (q + b, 10, 0), (q + b, 2.2, 0.6), 0.1, STEEL)
        soft(w, "box", "Seat", (2.2, 0.24, 1), T(q, 2.1 if hang else 1.3, 0.6) * RZ(0 if hang else -52), PLANK, "Wood")
    c = m.model("Carousel", T(7, 0, 8))
    c.cyl("Disk", 0.4, 9, T(0, 0.9, 0) * RZ(3), (66, 110, 96), "Metal", solid=False)
    for a in range(6):
        p = RY(a * 60).point((3.8, 0, 0))
        soft(c, "rod", "Bar", (p[0], 1, p[2]), (p[0], 4, p[2]), 0.24, YELLOW)
        soft(c, "rod", "Bar", (p[0], 4, p[2]), (0, 4, 0), 0.24, YELLOW)
    b = m.model("Box", T(-10, 0, 9.6))
    for q in (-1, 1):
        soft(b, "box", "Edge", (9, 0.9, 0.5), (0, 0.5, q * 4.2), RED, "WoodPlanks")
        soft(b, "box", "Edge", (0.5, 0.9, 9), (q * 4.2, 0.5, 0), YELLOW, "WoodPlanks")
    soft(m, "ball", "Ball", 1.6, (0, 1, 3), (190, 70, 60), SP)
    spot(m, -10, 0.3, 9, "")
    spot(m, 1, 0.3, -9, "Drink")


def kiosk(g, x, z, turn, name, back, kind="Food"):
    m = g.model("Kiosk", T(x, 0, z) * RY(turn))
    m.box("Body", (10, 8, 6.4), (0, 4.2, 0), back, "Metal")
    m.box("Top", (11.4, 0.6, 8), (0, 8.5, 0.4), shade(back, -0.3), "Metal", solid=False)
    soft(m, "box", "Window", (7, 3.4, 0.2), (0, 4.9, 3.2), HOLE, SP)
    for k in (-1, 1):
        soft(m, "box", "Shutter", (3.4, 3.4, 0.16), T(k * 5.2, 4.9, 4.4) * RY(-k * 50), shade(back, 0.2), "Metal")
    m.box("Counter", (8, 0.3, 1.6), (0, 3.2, 3.9), WHITE, "Metal", solid=False)
    p = soft(m, "box", "Board", (9.4, 1.6, 0.3), (0, 9.5, 3.4), WHITE, SP)
    p.sign("Back", [label(name, 0.03, 0.08, 0.94, 0.84, shade(back, -0.3))], glow=0.2)
    spot(m, -2, 3.36, 3.9, kind)
    spot(m, 2, 3.36, 3.9, "Drink")


def litter(g, x0, x1, z0, z1, n, y=0.16):
    for _ in range(n):
        s = rnd.uniform(0.5, 1.5)
        soft(g, "box", "Litter", (s, 0.05, s * rnd.uniform(0.6, 1)), T(rnd.uniform(x0, x1), y + rnd.uniform(0, 0.03), rnd.uniform(z0, z1)) * RY(rnd.uniform(0, 90)), pick(((196, 190, 172), (158, 116, 80), (120, 132, 140), (178, 172, 150))), SP)
