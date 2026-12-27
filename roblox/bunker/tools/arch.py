"""Architecture of the city: facades with real depth, balconies, entrances, roofs, ruins.

Every building looks along +Z of its own frame, its foot is on y = 0. A storey is about 11 studs, a door 7.6 studs, a player 5 studs.
"""
import math
import random

from scene import CF, RX, RY, RZ, T, label
from street import bed, cabinet, crate, shade, soft, spot, stand, table, wall

SP = "SmoothPlastic"
IRON, STEEL, DARK, RUST = (62, 66, 70), (138, 142, 146), (30, 32, 35), (122, 74, 46)
CONCRETE, TAR, WHITE, WOOD, PLANK = (146, 145, 138), (66, 66, 68), (222, 219, 208), (104, 74, 48), (140, 102, 66)
YELLOW, RED, GREEN, BLUE = (222, 172, 52), (176, 52, 44), (66, 116, 76), (58, 92, 134)
MOSS = (84, 96, 58)
PANES = ((44, 56, 66), (52, 66, 76), (38, 48, 58), (60, 74, 82), (48, 58, 60))
CLOTH = ((176, 164, 140), (150, 96, 84), (112, 128, 118), (190, 186, 174), (128, 118, 150))
HOLE = (17, 18, 20)
rnd = random.Random(1)


def seed(s):
    rnd.seed(s)
    import street
    street.rnd.seed(s)


def pick(xs):
    return xs[rnd.randrange(len(xs))]


def vary(c, a=0.06):
    return shade(c, rnd.uniform(-a, a))


# ================================================================ windows
def window(f, x, y, w, h, z=0.0, frame=(206, 204, 196), ruin=0.25, cross=2):
    """x, y: the middle; z: the wall. A pane, a frame, now and then broken glass, a curtain or boards"""
    r = rnd.random()
    if r < ruin * 0.62:                                              # broken: a black hole, some glass is left in the corners
        soft(f, "box", "Pane", (w, h, 0.12), (x, y, z + 0.06), HOLE, SP)
        if w > 2 and rnd.random() < 0.75:
            s = pick((-1, 1))
            f.wedge("Shard", (0.1, h * rnd.uniform(0.3, 0.6), w * rnd.uniform(0.25, 0.45)), T(x + s * w * 0.3, y - h * 0.27, z + 0.19) * RY(90 * s), (124, 146, 156), "Glass", solid=False, shadow=False)
    elif r < ruin:
        soft(f, "box", "Pane", (w, h, 0.12), (x, y, z + 0.06), HOLE, SP)
        for k in range(2 if h < 5 else 3):
            soft(f, "box", "Board", (w * 1.12, 0.9, 0.14), T(x, y - h * 0.3 + k * h * 0.3, z + 0.3) * RZ(rnd.uniform(-9, 9)), vary(PLANK, 0.16), "WoodPlanks")
        return
    else:
        soft(f, "box", "Pane", (w, h, 0.12), (x, y, z + 0.06), pick(PANES), "Glass", refl=0.08)
        if rnd.random() < 0.34:
            k = rnd.uniform(0.3, 0.9)
            soft(f, "box", "Curtain", (w * 0.42, h * k, 0.06), (x + pick((-1, 1)) * w * 0.26, y + h * (1 - k) / 2, z + 0.15), pick(CLOTH), "Fabric")
    if cross:
        soft(f, "box", "Mullion", (0.22, h, 0.2), (x + (0 if cross == 2 else w * 0.18), y, z + 0.2), frame, SP)
        if cross == 2 and h > 3.6:
            soft(f, "box", "Mullion", (w, 0.2, 0.18), (x, y + h * 0.22, z + 0.19), frame, SP)


def cased(f, x, y, w, h, trim, z=0.0, ruin=0.25, hood=False, cross=2):
    """a window in a plastered or brick wall: a raised casing and a sill"""
    soft(f, "box", "Casing", (w + 0.9, h + 0.8, 0.26), (x, y, z + 0.13), trim, "Concrete")
    window(f, x, y, w, h, z + 0.24, ruin=ruin, cross=cross)
    soft(f, "box", "Sill", (w + 1.3, 0.3, 0.8), (x, y - h / 2 - 0.45, z + 0.4), trim, "Concrete")
    if hood:
        soft(f, "box", "Hood", (w + 1.6, 0.4, 0.9), (x, y + h / 2 + 0.7, z + 0.45), trim, "Concrete")


def conditioner(f, x, y, z=0.7):
    soft(f, "box", "Cooler", (2.2, 1.6, 1.1), (x, y, z + 0.5), (206, 206, 198), SP)
    soft(f, "cyl", "Fan", 0.1, 1.2, (x - 0.3, y, z + 1.08), (60, 62, 64), SP, axis="z")


def dish(f, x, y, z=0.7):
    soft(f, "cyl", "Dish", 0.16, 1.9, T(x, y, z + 0.8) * RY(24) * RX(-14), (214, 214, 208), SP, axis="z")


def ivy(f, x, y0, w, h, z=0.6, n=7):
    """leaves that climb up a wall"""
    for i in range(n):
        k = i / max(1, n - 1)
        s = w * (1 - 0.62 * k)
        soft(f, "box", ("Leaf", "Leaf2", "Leaf3")[i % 3], (s * rnd.uniform(0.7, 1), h / n * 1.7, 0.5), T(x + rnd.uniform(-0.18, 0.18) * w, y0 + h * (k * 0.86 + 0.07), z + rnd.uniform(0, 0.24)) * RZ(rnd.uniform(-16, 16)), shade((78, 98, 52), rnd.uniform(-0.16, 0.1)), "LeafyGrass")


def balcony(f, x, y, w, kind, c, deep=3.4, z=0.6):
    """y: the floor of the storey"""
    m = f.model("Balcony", T(x, y, z))
    m.box("Slab", (w, 0.45, deep), (0, -0.1, deep / 2), (150, 148, 140), "Concrete", solid=False)
    if kind == "rail":
        for yy in (0.9, 1.9, 3.0):
            soft(m, "box", "Rail", (w, 0.16, 0.16), (0, yy, deep - 0.12), IRON, "Metal")
        for s in (-1, 1):
            soft(m, "box", "Rail", (0.16, 0.16, deep), (s * (w / 2 - 0.1), 3.0, deep / 2), IRON, "Metal")
            soft(m, "box", "Rail", (0.2, 3.1, 0.2), (s * (w / 2 - 0.1), 1.6, deep - 0.12), IRON, "Metal")
        if rnd.random() < 0.3:
            for k in range(3):
                soft(m, "box", "Laundry", (w * 0.2, rnd.uniform(1.6, 2.6), 0.08), (-w * 0.28 + k * w * 0.28, 1.9, deep - 0.34), pick(CLOTH), "Fabric")
    else:
        m.box("Front", (w, 3.0, 0.24), (0, 1.5, deep - 0.12), c, "Concrete" if kind == "solid" else "CorrodedMetal", solid=False)
        for s in (-1, 1):
            soft(m, "box", "Side", (0.24, 3.0, deep - 0.3), (s * (w / 2 - 0.13), 1.5, deep / 2 - 0.1), shade(c, -0.08), "Concrete")
        if kind == "glazed":
            broken = rnd.random() < 0.3
            soft(m, "box", "Glazing", (w - 0.3, 4.4, deep - 0.4), (0, 5.2, deep / 2 - 0.05), HOLE if broken else pick(PANES), SP if broken else "Glass")
            for k in (-0.5, 0, 0.5):
                soft(m, "box", "Mullion", (0.24, 4.4, 0.24), (k * (w - 0.3), 5.2, deep - 0.2), (212, 210, 200), SP)
            m.box("Top", (w + 0.2, 0.3, deep + 0.2), (0, 7.5, deep / 2), shade(c, -0.25), "Metal", solid=False)
        elif rnd.random() < 0.35:
            soft(m, "box", "Junk", (1.6, 2.6, 1.2), (w * 0.24, 1.6, deep * 0.4), pick(CLOTH), "WoodPlanks")
    if rnd.random() < 0.16:
        for k in range(4):
            soft(m, "box", ("Leaf", "Leaf2")[k % 2], (w * rnd.uniform(0.3, 0.5), rnd.uniform(2, 4.6), 0.4), T(rnd.uniform(-0.3, 0.3) * w, 1 - k * 0.7, deep + 0.1) * RZ(rnd.uniform(-9, 9)), shade((78, 98, 52), rnd.uniform(-0.1, 0.12)), "LeafyGrass")


# ================================================================ one face of a building
def face(f, w, y0, floors, fh, cols, c, kind="panel", trim=None, sill=3.3, wh=5.0, ww=0.62, balc=(), bkind="solid", bcolor=None, ruin=0.25, band=None, plain=False):
    """windows in rows; kind: panel (deep bays between ribs), brick (raised casings)"""
    trim = trim or shade(c, 0.12)
    cw = w / cols
    ow = cw * ww
    top = y0 + floors * fh
    if kind == "panel":
        lo = y0
        for j in range(floors + 1):
            hi = min(top, y0 + j * fh + sill)
            f.box("Band", (w, hi - lo, 0.7), (0, (hi + lo) / 2, 0.35), vary(band or c, 0.05), "Concrete", solid=False, shadow=False)
            lo = y0 + j * fh + sill + wh
        for i in range(cols + 1):
            a = max(-w / 2, -w / 2 + i * cw - (cw - ow) / 2)
            b = min(w / 2, -w / 2 + i * cw + (cw - ow) / 2)
            soft(f, "box", "Rib", (b - a, floors * fh - 0.1, 0.62), ((a + b) / 2, y0 + floors * fh / 2, 0.31), vary(c, 0.04), "Concrete")
    for j in range(floors):
        for i in range(cols):
            x, y = -w / 2 + (i + 0.5) * cw, y0 + j * fh + sill + wh / 2
            on = i in balc and (j > 0 or y0 > 0)
            if kind == "panel":
                window(f, x, y, ow, wh, ruin=ruin, cross=1 if plain else 2)
            else:
                cased(f, x, y, ow, wh, trim, ruin=ruin, cross=1 if plain else 2)
            if on:
                balcony(f, x, y0 + j * fh, cw * 0.94, bkind if bkind != "mix" else pick(("solid", "glazed", "rail", "glazed")), vary(bcolor or c, 0.1), z=0.6)
            elif not plain:
                r = rnd.random()
                if r < 0.07:
                    conditioner(f, x + ow * 0.1, y - wh / 2 - 1.3, 0.7 if kind == "panel" else 0.1)
                elif r < 0.1:
                    dish(f, x + ow * 0.4, y + 1, 0.7 if kind == "panel" else 0.1)


def gable_end(f, w, y0, floors, fh, c, windows=True, ruin=0.3):
    """the blind end of a house: big plates with seams, one row of windows"""
    for j in range(floors):
        for s in (-1, 1):
            soft(f, "box", "Plate", (w / 2 - 0.16, fh - 0.2, 0.4), (s * w / 4, y0 + (j + 0.5) * fh, 0.2), vary(c, 0.07), "Concrete")
        if windows and (j or y0):
            window(f, 0, y0 + j * fh + 5.8, 3.4, 4.6, 0.38, ruin=ruin, cross=1)


def torn(f, w, y0, floors, fh, c):
    """a face where the next section has fallen down: rooms with wallpaper, torn slabs, steel bars"""
    papers = ((150, 122, 96), (122, 140, 128), (168, 154, 116), (140, 108, 104), (118, 128, 148), (176, 170, 156))
    for j in range(floors):
        y = y0 + j * fh
        x = -w / 2
        for k in range(3):
            ww = w / 3
            soft(f, "box", "Room", (ww - 0.5, fh - 1.1, 0.2), (x + ww / 2, y + fh / 2, 0.1), pick(papers), "Concrete")
            if rnd.random() < 0.4:
                soft(f, "box", "Doorway", (3, 7, 0.12), (x + ww / 2 + rnd.uniform(-1, 1), y + 4, 0.26), HOLE, SP)
            x += ww
        for k in range(4):
            d = rnd.uniform(1, 6.4)
            soft(f, "box", "Torn", (w / 4 - rnd.uniform(0.1, 0.8), 0.8, d), T(-w / 2 + (k + 0.5) * w / 4, y + fh - 0.3 - d * 0.06, d / 2) * RX(rnd.uniform(2, 13)), vary(CONCRETE, 0.1), "Concrete", shadow=True)
            if rnd.random() < 0.6:
                e = -w / 2 + (k + 0.5) * w / 4 + rnd.uniform(-1.5, 1.5)
                soft(f, "rod", "Rebar", (e, y + fh - 0.4, d - 0.4), (e + rnd.uniform(-1, 1), y + fh - rnd.uniform(0, 2.6), d + rnd.uniform(1.4, 3)), 0.16, RUST, "CorrodedMetal")


def heap(g, x, z, r, h, c=CONCRETE, n=16, solid=True):
    """a hill of broken concrete"""
    m = g.model("Heap", T(x, 0, z))
    for i in range(n):
        k = i / n
        a, d = i * 2.4, r * math.sqrt(k)
        s = rnd.uniform(0.7, 1.25) * r * 0.42
        m.box("Block", (s * 1.5, s * 0.55, s), T(math.cos(a) * d, h * (1 - k) * 0.72, math.sin(a) * d) * RY(rnd.uniform(0, 180)) * RZ(rnd.uniform(-28, 28)) * RX(rnd.uniform(-22, 22)), vary(c, 0.18), "Concrete" if i % 3 else "Brick", solid=solid and s > 2)
    for i in range(5):
        a = rnd.uniform(0, 6.28)
        soft(m, "rod", "Rebar", (math.cos(a) * r * 0.4, h * 0.4, math.sin(a) * r * 0.4), (math.cos(a) * r * 0.6, h * rnd.uniform(0.8, 1.3), math.sin(a) * r * 0.6), 0.18, RUST, "CorrodedMetal")
    if solid:
        m.box("Solid", (r * 1.2, 5, r * 1.2), (0, 2, 0), (0, 0, 0), SP, t=1)
    return m


# ================================================================ roofs
def flat_roof(g, w, d, y, c, junk=3, rail=True):
    g.box("Deck", (w - 0.6, 0.5, d - 0.6), (0, y + 0.1, 0), TAR, "Asphalt")
    if rail:
        for s in (-1, 1):
            g.box("Parapet", (w + 0.5, 2.0, 0.7), (0, y + 0.9, s * (d / 2 - 0.1)), shade(c, -0.1), "Concrete")
            g.box("Parapet", (0.7, 2.0, d - 0.9), (s * (w / 2 - 0.1), y + 0.9, 0), shade(c, -0.1), "Concrete")
            soft(g, "box", "Coping", (w + 0.9, 0.22, 1.1), (0, y + 2.0, s * (d / 2 - 0.1)), (120, 122, 122), "Metal")
    for k in range(junk):
        x, z = -w * 0.36 + (k + 0.5) * w * 0.72 / junk + rnd.uniform(-2, 2), rnd.uniform(-0.26, 0.26) * d
        r = rnd.random()
        if r < 0.3:
            soft(g, "box", "Shaft", (3, 3.4, 2.4), (x, y + 2, z), vary((150, 120, 104)), "Brick", shadow=True)
            soft(g, "box", "Shaft", (3.6, 0.3, 3), (x, y + 3.8, z), IRON, "Metal")
        elif r < 0.55:
            soft(g, "cyl", "Vent", 3, 1.4, (x, y + 1.8, z), STEEL, "Metal")
            soft(g, "cyl", "Vent", 0.4, 2.2, (x, y + 3.5, z), IRON, "Metal")
        elif r < 0.8:
            soft(g, "rod", "Aerial", (x, y, z), (x + 0.4, y + 9, z), 0.2, STEEL)
            for q in range(4):
                soft(g, "box", "Aerial", (3.4 - q * 0.6, 0.12, 0.12), (x + 0.3, y + 8.6 - q * 0.8, z), STEEL, "Metal")
        else:
            soft(g, "box", "Cooler", (4.4, 2.6, 3), (x, y + 1.6, z), (178, 180, 176), "Metal", shadow=True)
            soft(g, "cyl", "Fan", 0.2, 2, (x, y + 2.96, z), DARK, SP)


def lift_room(g, x, z, y, c):
    m = g.model("LiftRoom", T(x, y, z))
    m.box("Body", (10, 7, 9), (0, 3.5, 0), shade(c, -0.06), "Concrete")
    m.box("Top", (11, 0.6, 10), (0, 7.2, 0), TAR, "Asphalt")
    soft(m, "box", "Door", (3, 6, 0.2), (2, 3.1, 4.6), (92, 84, 70), "CorrodedMetal")
    soft(m, "rod", "Mast", (-3, 7, 0), (-3, 19, 0), 0.3, STEEL)
    soft(m, "ball", "Lamp", 0.7, (-3, 19.2, 0), (150, 40, 34), SP)


def water_tank(g, x, z, y):
    m = g.model("Tank", T(x, y, z))
    for a in (45, 135, 225, 315):
        q = RY(a).point((3, 0, 0))
        soft(m, "rod", "Leg", q, (q[0], 4, q[2]), 0.4, RUST, "CorrodedMetal")
    m.cyl("Body", 7, 7.4, (0, 7.4, 0), (134, 92, 66), "WoodPlanks", solid=False)
    soft(m, "cyl", "Ring", 0.3, 7.6, (0, 5.4, 0), IRON, "Metal")
    soft(m, "cyl", "Ring", 0.3, 7.6, (0, 9.2, 0), IRON, "Metal")
    soft(m, "cyl", "Top", 0.5, 8, (0, 11.1, 0), IRON, "Metal")


# ================================================================ entrances
def porch(f, x, c, number, z=0.7, open_=False):
    """the entrance of a block of flats: steps, a roof on posts, a steel door, a bench"""
    m = f.model("Porch", T(x, 0, z))
    m.box("Step", (9, 0.6, 5), (0, 0.3, 2.5), (128, 126, 120), "Concrete")
    m.box("Roof_", (9.6, 0.5, 5.6), (0, 9.3, 2.7), (118, 118, 114), "Concrete", solid=False)
    soft(m, "box", "Edge", (9.8, 0.9, 0.2), (0, 9.3, 5.6), shade(c, -0.3), "Metal")
    for s in (-1, 1):
        m.box("Post", (0.6, 8.6, 0.6), (s * 4.2, 4.8, 4.8), (134, 132, 126), "Concrete")
        soft(m, "box", "Cheek", (0.5, 8.6, 2.2), (s * 3.4, 4.8, 1.1), shade(c, -0.16), "Concrete")
    if open_:
        soft(m, "box", "Door", (4, 7.4, 0.24), T(3.4, 4.3, 1.8) * RY(68), (84, 72, 60), "CorrodedMetal", shadow=True)
    else:
        soft(m, "box", "Door", (4.4, 7.6, 0.3), (0, 4.4, 0.14), pick(((92, 60, 48), (72, 84, 78), (86, 78, 66))), "CorrodedMetal")
        soft(m, "box", "Handle", (0.16, 1.2, 0.3), (1.5, 4.2, 0.4), STEEL, "Metal")
        soft(m, "box", "Phone", (0.7, 1.0, 0.16), (2.9, 4.6, 0.1), STEEL, "Metal")
    p = soft(m, "box", "Plate", (4.6, 1.1, 0.14), (0, 8.5, 0.14), (44, 74, 116), SP)
    p.sign("Back", [label("ПОДЪЕЗД %d" % number, 0.05, 0.1, 0.9, 0.8, WHITE)], glow=0.1)
    if rnd.random() < 0.7:
        b = f.model("Bench", T(x + 8.4, 0, z + 5) * RY(rnd.uniform(-10, 10)))
        bench(b)


def bench(m, c=(120, 86, 56)):
    for k in (-0.6, 0, 0.6):
        soft(m, "box", "Seat", (6, 0.24, 0.5), (0, 1.7, k), c, "WoodPlanks")
    for y in (2.6, 3.3):
        soft(m, "box", "Back", (6, 0.5, 0.2), T(0, y, -0.95) * RX(-10), c, "WoodPlanks")
    for s in (-1, 1):
        soft(m, "box", "Leg", (0.3, 3.5, 0.3), T(s * 2.4, 1.7, -0.9) * RX(-10), IRON, "Metal")
        soft(m, "box", "Leg", (0.3, 1.7, 0.3), (s * 2.4, 0.85, 0.6), IRON, "Metal")
    m.box("Solid", (6, 1.8, 2), (0, 0.9, 0), (0, 0, 0), SP, t=1)


def flat_rooms(g, w, d, c, no, mat="Concrete"):
    """the ground floor of one section: a hall with dead stairs, a small flat on each side. Walls stand on the edge of w x d"""
    h = 11
    g.box("Floor", (w - 0.4, 0.4, d - 0.4), (0, 0.24, 0), (126, 112, 92), "WoodPlanks", shadow=False)
    q = w / 2
    a = q - 5
    wins = [(-q + a / 2, 4.6, 3.3, 8.3), (q - a / 2, 4.6, 3.3, 8.3)]
    wall(g, T(0, 0, d / 2 - 0.4), w, h, wins + [(0, 4.4, 0, 8)], c, mat, thick=0.8)
    wall(g, T(0, 0, -d / 2 + 0.4) * RY(180), w, h, wins, c, mat, thick=0.8)
    for s in (-1, 1):
        g.box("Wall", (0.8, h, d - 1.6), (s * (q - 0.4), h / 2, 0), c, mat)
        paper = pick(((168, 154, 122), (132, 146, 134), (158, 128, 112), (150, 152, 164)))
        wall(g, T(s * 5, 0, 0) * RY(90 * s), d - 1.6, h, [(-s * 5, 5, 0, 7.8)], paper, thick=0.5, trim=(150, 128, 100))
        m = g.model("Flat", T(s * (5.3 + (a - 0.6) / 2), 0, 0))
        half = (a - 1) / 2
        m.box("Wall", (a - 5, h, 0.5), (s * 2.2, h / 2, 1.0), shade(paper, 0.05), "Concrete")
        bed(m, T(s * (half - 2), 0.4, -d / 2 + 5.4), pick(((92, 110, 140), (140, 74, 66), (96, 122, 84))))
        cabinet(m, T(-s * (half - 1.8), 0.4, -d / 2 + 2.4), 3, 6, kind="")
        soft(m, "box", "Rug", (a * 0.5, 0.1, 6), T(0, 0.5, -5) * RY(4), pick(((132, 56, 50), (76, 92, 120))), "Fabric")
        table(m, T(-s * (half - 2.4), 0.4, d / 2 - 3), 3.6, 2.4, spots=1, kind="Food")
        k = m.model("Kitchen", T(s * (half - 1.2), 0.4, d / 2 - 5) * RY(-90 * s))
        k.box("Counter", (6, 3, 2), (0, 1.5, 0), (196, 190, 176), "Wood")
        soft(k, "box", "Top", (6.2, 0.24, 2.2), (0, 3.1, 0), (92, 84, 76), "Slate")
        soft(k, "box", "Cupboard", (6, 2.4, 1.4), (0, 7.2, -0.3), (186, 178, 160), "Wood")
        spot(k, -1.6, 3.3, 0, pick(("Food", "Drink")))
        spot(m, 0, 0.45, -1.6, pick(("", "Med", "Tool")))
    st = g.model("Stairs", T(0, 0.4, -d / 2 + 1))
    for i in range(7):
        st.box("Step", (4.2, 0.8 + i * 1.1, 1.5), (-2.2, (0.8 + i * 1.1) / 2, 11 - i * 1.5), (128, 126, 120), "Concrete", shadow=False)
    soft(st, "rod", "Rail", (0, 3.4, 11.6), (0, 11, 1.6), 0.2, IRON)
    for i in range(4):
        soft(st, "box", "Block", (3, 1.2, 2.4), T(1.4 - i * 0.7, 0.6 + i * 1.1, 2.4 + i) * RY(i * 40) * RZ(16), vary(CONCRETE, 0.1), "Concrete")
    soft(g, "box", "Letters", (4, 2.6, 0.6), (-2.4, 5.6, d / 2 - 1.2), (92, 110, 122), "Metal")


# ================================================================ blocks of flats
def flats(g, sections, sw=30, d=26, fh=11, cols=4, kind="panel", c=(178, 174, 162), band=None, accent=None, trim=None, balc=(1,), bkind="mix", bback=(), back=True, open_=(0,), shops=None, yard=1, sill=3.3, wh=5.0, ww=0.62, ruin=0.25, tank=False, first=1):
    """sections: number of storeys of each section, from -X to +X; a lower one has fallen down. yard: 1 = entrances in front, -1 = behind.
    shops: names of shops in the ground floor of each section (they are in front, the entrances behind)"""
    n = len(sections)
    full = max(sections)
    accent = accent or shade(c, -0.22)
    for k, fl in enumerate(sections):
        x = (k - (n - 1) / 2) * sw
        m = g.model("Section", T(x, 0, 0))
        hollow = bool(shops) or k in open_
        base = 1 if hollow else 0
        h = fl * fh
        m.box("Core", (sw - (0 if n > 1 else 0.02), h - base * fh, d), (0, (h + base * fh) / 2, 0), shade(c, -0.12), "Concrete" if kind == "panel" else "Brick")
        for side in (1, -1):
            f = m.model("Face", T(0, 0, side * d / 2) * RY(0 if side > 0 else 180))
            if side < 0 and not back:
                face(f, sw, base * fh, fl - base, fh, max(2, cols - 1), c, kind, trim, sill, wh, ww, (), ruin=ruin, plain=True, band=band)
                continue
            face(f, sw, base * fh, fl - base, fh, cols, c, kind, trim, sill, wh, ww, balc if side > 0 else bback, bkind, accent, ruin, band)
            if not hollow and side * yard > 0:
                porch(f, 0, c, first + k)
            soft(f, "box", "Plinth", (sw, 1.6, 0.9), (0, 0.8, 0.46), (92, 90, 84), "Concrete") if not (hollow and not shops) and not (shops and side > 0) else None
            if rnd.random() < 0.55:
                soft(f, "rod", "Pipe", (sw / 2 - 0.8, 0.6, 1.0), (sw / 2 - 0.8, h, 1.0), 0.5, (118, 112, 100), "CorrodedMetal")
        if k in open_ and not shops:
            flat_rooms(m, sw, d, c if kind == "panel" else shade(c, -0.12), first + k, "Concrete" if kind == "panel" else "Brick")
            porch(m.model("Way", T(0, 0, d / 2)), 0, c, first + k, z=0.1, open_=True)
        if shops:
            shop(m, T(0, 0, d / 2 + 0.5), sw, d - 0.6, fh, *shops[k], c=c, roof=False)
        for side in (-1, 1):
            nxt = sections[k + side] if 0 <= k + side < n else 0
            if nxt >= fl:
                continue
            f = m.model("End", T(side * sw / 2, 0, 0) * RY(90 * side))
            if nxt and nxt < full or (nxt == 0 and 0 <= k + side < n):
                torn(f, d, nxt * fh, fl - nxt, fh, c)
            else:
                gable_end(f, d, base * fh, fl - base, fh, c if kind == "panel" else shade(c, -0.05), ruin=ruin)
                if rnd.random() < 0.6:
                    ivy(f, rnd.uniform(-6, 6), 0, 9, rnd.uniform(14, 30), 0.5)
        if fl == full:
            flat_roof(m, sw, d, h, c, junk=2)
            lift_room(m, rnd.uniform(-4, 4), -3, h + 0.3, c)
        else:                                                         # the torn top
            m.box("Deck", (sw - 1, 0.6, d - 1), (0, h + 0.1, 0), vary(CONCRETE, 0.06), "Concrete")
            for i in range(9):
                m.box("Block", (rnd.uniform(3, 8), rnd.uniform(1, 3), rnd.uniform(3, 7)), T(rnd.uniform(-0.4, 0.4) * sw, h + rnd.uniform(0.6, 2.2), rnd.uniform(-0.4, 0.4) * d) * RY(rnd.uniform(0, 90)) * RZ(rnd.uniform(-24, 24)), vary(CONCRETE, 0.16), "Concrete", solid=False)
            for s in (-1, 1):
                for q in range(4):
                    e = rnd.uniform(1.5, 8)
                    m.box("Stump", (sw / 4 - 0.3, e, 0.8), (-sw / 2 + (q + 0.5) * sw / 4, h + e / 2, s * (d / 2 - 0.4)), vary(c, 0.08), "Concrete", solid=False)
            for q in range(6):
                x1, z1 = rnd.uniform(-0.45, 0.45) * sw, pick((-1, 1)) * d * 0.46
                soft(m, "rod", "Rebar", (x1, h, z1), (x1 + rnd.uniform(-1, 1), h + rnd.uniform(4, 9), z1 + rnd.uniform(-1, 1)), 0.18, RUST, "CorrodedMetal")
    if tank:
        water_tank(g, (n - 1) * sw / 2 - 5, -5, full * fh + 0.3)


# ================================================================ shops
def shop(g, at, w, d, h, name, kind, back=(150, 44, 40), ink=WHITE, c=(180, 174, 160), roof=True, door=None, awning=None, rows=None):
    """a shop one can go into. The front is on z = 0 and looks along +Z, the room lies behind it"""
    m = g.model("Shop", at)
    dx = door if door is not None else (w / 2 - 5 if w > 20 else 0)
    holes = [(dx, 5, 0, 8)]
    lo, hi = -w / 2 + 1.2, dx - 3.4
    if hi - lo > 4:
        n = max(1, round((hi - lo) / 9))
        for i in range(n):
            holes.append((lo + (i + 0.5) * (hi - lo) / n, (hi - lo) / n - 1, 1.6, 8.2))
    lo, hi = dx + 3.4, w / 2 - 1.2
    if hi - lo > 3.5:
        holes.append(((lo + hi) / 2, hi - lo - 0.6, 1.6, 8.2))
    m.box("Floor", (w - 0.4, 0.4, d - 0.4), (0, 0.2, -d / 2), (150, 146, 136), "Marble", shadow=False)
    front = m.model("Front", T(0, 0, -0.4))
    x = -w / 2
    for hx, hw, a, b in sorted(holes):
        p = hx - hw / 2
        if p > x + 0.02:
            front.box("Wall", (p - x, h, 0.8), ((p + x) / 2, h / 2, 0), c)
        if a:
            front.box("Wall", (hw, a, 0.8), (hx, a / 2, 0), shade(c, -0.24))
            r = rnd.random()
            if r < 0.45:
                soft(front, "box", "Pane", (hw - 0.3, b - a - 0.2, 0.12), (hx, (a + b) / 2, 0), (120, 146, 156), "Glass", t=0.55)
            elif r < 0.75:                                                 # the glass is broken, the corners are left
                front.wedge("Shard", (0.12, (b - a) * 0.7, hw * 0.4), T(hx - hw * 0.28, a + (b - a) * 0.35, 0) * RY(-90), (140, 164, 172), "Glass", t=0.35, solid=False, shadow=False)
                front.wedge("Shard", (0.12, (b - a) * 0.4, hw * 0.3), T(hx + hw * 0.33, a + (b - a) * 0.2, 0) * RY(90), (140, 164, 172), "Glass", t=0.35, solid=False, shadow=False)
            else:
                for k in range(3):
                    soft(front, "box", "Board", (hw + 0.6, 1.3, 0.18), T(hx, a + 1.2 + k * 2.1, 0.5) * RZ(rnd.uniform(-6, 6)), vary(PLANK, 0.14), "WoodPlanks")
            for q in range(1, max(2, round(hw / 4))):
                soft(front, "box", "Mullion", (0.24, b - a, 0.3), (hx - hw / 2 + q * hw / max(2, round(hw / 4)), (a + b) / 2, 0), IRON, "Metal")
        front.box("Wall", (hw, h - b, 0.8), (hx, (h + b) / 2, 0), c)
        x = hx + hw / 2
    if x < w / 2 - 0.02:
        front.box("Wall", (w / 2 - x, h, 0.8), ((w / 2 + x) / 2, h / 2, 0), c)
    soft(m, "box", "Door", (4.6, 7.6, 0.2), T(dx + 3.8, 4.2, 1.5) * RY(62), (110, 134, 142), "Glass", t=0.4)
    for s in (-1, 1):
        m.box("Wall", (0.8, h, d - 0.8), (s * (w / 2 - 0.4), h / 2, -d / 2 - 0.4), shade(c, -0.04))
    m.box("Wall", (w - 1.6, h, 0.8), (0, h / 2, -d + 0.4), shade(c, -0.08))
    m.box("Ceiling", (w - 1.7, 0.3, d - 1.7), (0, h - 0.3, -d / 2), (188, 186, 176), "Concrete", shadow=False)
    p = soft(m, "box", "SignBoard", (min(w - 1.4, max(10, len(name) * 1.9)), 2.2, 0.5), (0 if w < 40 else -w * 0.1, 9.6, 0.32), back, "Metal")
    p.sign("Back", [label(name, 0.03, 0.08, 0.94, 0.84, ink)], glow=0.25)
    if awning:
        for k in range(max(2, round(w / 5))):
            n = max(2, round(w / 5))
            soft(m, "box", "Awning", (w / n - 0.05, 0.2, 4), T(-w / 2 + (k + 0.5) * w / n, 8.0, 1.9) * RX(17), awning if k % 2 else WHITE, "Fabric", shadow=True)
    if roof:
        m.box("Roof", (w + 0.8, 0.7, d + 0.8), (0, h + 0.35, -d / 2), (92, 92, 90), "Concrete")
        soft(m, "box", "Parapet", (w + 1, 1.6, 0.5), (0, h + 1.4, 0.4), shade(c, -0.14), "Concrete", shadow=True)
        soft(m, "box", "Cooler", (4, 2.4, 3), (w * 0.24, h + 1.9, -d * 0.6), (176, 178, 174), "Metal", shadow=True)
    # inside
    wide = w - 4
    if kind in ("Food", "Drink", "Med", "Tool", "Ammo"):
        depth = d - 9
        n = rows or max(1, int(depth // 7.5))
        for i in range(n):
            z = -7.5 - i * depth / n
            span = max(6, w - 15 if w > 20 else w - 8)
            pieces = max(1, round(span / 11))
            for q in range(pieces):
                if rnd.random() < 0.88:
                    st = T(-w / 2 + 3 + (q + 0.5) * span / pieces, 0.4, z) * RY(rnd.uniform(-3, 3) if rnd.random() < 0.8 else rnd.uniform(12, 24))
                    stand(m, st, span / pieces - 1.2, kind, empty=0.72)
    m.box("Counter", (5, 3.4, 2.2), (w / 2 - 4.4, 1.9, -d * 0.45), (150, 116, 82), "WoodPlanks")
    soft(m, "box", "Counter", (5.4, 0.3, 2.6), (w / 2 - 4.4, 3.7, -d * 0.45), (212, 208, 196), "Marble")
    soft(m, "box", "Till", (1.5, 1.1, 1.3), (w / 2 - 5.4, 4.4, -d * 0.45), (72, 74, 78), SP)
    spot(m, w / 2 - 3.4, 3.85, -d * 0.45, "" if kind != "Med" else "Med")
    if kind == "Cafe":
        for i in range(max(2, int(wide // 9))):
            table(m, T(-w / 2 + 5 + i * 8, 0.4, -7 - i % 2 * 6), 3.4, 3.4, (150, 60, 50), 1, pick(("Food", "Drink")))
            for s in (-1, 1):
                soft(m, "cyl", "Stool", 1.9, 1.5, (-w / 2 + 5 + i * 8 + s * 2.6, 1.3, -7 - i % 2 * 6), (60, 62, 66), "Metal")
    if kind == "Wear":
        for i in range(max(2, int(wide // 8))):
            r = m.model("Rack", T(-w / 2 + 5 + i * 7, 0.4, -8 - i % 2 * 5))
            soft(r, "box", "Bar", (5, 0.16, 0.16), (0, 5, 0), STEEL, "Metal")
            for s in (-1, 1):
                r.box("Leg", (0.2, 5, 1.6), (s * 2.4, 2.5, 0), STEEL, "Metal", solid=False)
            for k in range(5):
                soft(r, "box", "Coat", (0.5, 2.8, 1.6), T(-1.8 + k * 0.9, 3.5, 0) * RY(rnd.uniform(-9, 9)), pick(((92, 70, 60), (70, 84, 110), (120, 118, 96), (150, 60, 56), (60, 62, 66))), "Fabric")
            spot(r, 0, 0.1, 1.6, "")
    for k in range(5):                                                  # litter
        soft(m, "box", "Litter", (rnd.uniform(0.6, 1.5), 0.06, rnd.uniform(0.6, 1.4)), T(rnd.uniform(-0.4, 0.4) * w, 0.44, -rnd.uniform(0.1, 0.9) * d) * RY(rnd.uniform(0, 90)), pick(((190, 186, 170), (150, 110, 80), (120, 130, 140))), SP)
    return m


# ================================================================ the centre
def glass_tower(g, w, d, floors, fh=11, glass=(52, 76, 92), frame=(188, 192, 194), broken=0, name="", lobby=True, holes=0.13):
    """an office tower: glass between floors and thin ribs; the upper `broken` storeys are only a skeleton"""
    whole = floors - broken
    y0 = 15
    g.box("Core", (w - 1, (whole * fh), d - 1), (0, y0 + whole * fh / 2, 0), glass, "Glass", refl=0.12)
    for j in range(whole + 1):
        soft(g, "box", "Floor", (w, 1.1, d), (0, y0 + j * fh, 0), frame, "Metal", shadow=True)
    H = whole * fh
    for s in (-1, 1):
        n = round(w / 5.5)
        for i in range(n + 1):
            soft(g, "box", "Rib", (0.3, H, 0.4), (-w / 2 + i * w / n, y0 + H / 2, s * (d / 2 + 0.05)), shade(frame, -0.12), "Metal")
        q = round(d / 5.5)
        for i in range(1, q):
            soft(g, "box", "Rib", (0.4, H, 0.3), (s * (w / 2 + 0.05), y0 + H / 2, -d / 2 + i * d / q), shade(frame, -0.12), "Metal")
        for j in range(whole):
            for (cnt, a) in ((n, 0), (q, 1)):
                span = w if a == 0 else d
                for i in range(cnt):
                    r = rnd.random()
                    if r < holes + 0.12:
                        u, y = -span / 2 + (i + 0.5) * span / cnt, y0 + (j + 0.5) * fh
                        size = span / cnt - 0.4
                        col = HOLE if r < holes else shade(glass, 0.35)
                        if a == 0:
                            soft(g, "box", "Gap", (size, fh - 1.2, 0.16), (u, y, s * (d / 2 - 0.44)), col, SP if r < holes else "Glass")
                        else:
                            soft(g, "box", "Gap", (0.16, fh - 1.2, size), (s * (w / 2 - 0.44), y, u), col, SP if r < holes else "Glass")
    # the skeleton
    y = y0 + H
    for j in range(broken):
        part = 1 - 0.24 * j
        for sx in (-1, -0.33, 0.33, 1):
            for sz in (-1, 1):
                if sx * 0.5 + 0.5 <= part + 0.05:
                    g.box("Column", (1.6, fh, 1.6), T(sx * (w / 2 - 1.4), y + fh / 2, sz * (d / 2 - 1.4)) * RZ(rnd.uniform(-2, 2) * j), vary(CONCRETE), "Concrete", solid=False)
        ww = w * part
        g.box("Slab", (ww, 0.9, d - 0.6), T(-(w - ww) / 2, y + fh, 0) * RZ(-1.5 * j - rnd.uniform(0, 2)), vary(CONCRETE), "Concrete", solid=False)
        for k in range(5):
            z = -d / 2 + (k + 0.5) * d / 5
            x = -w / 2 + ww
            soft(g, "rod", "Rebar", (x - 0.4, y + fh, z), (x + rnd.uniform(2, 5), y + fh - rnd.uniform(-1, 4), z), 0.22, RUST, "CorrodedMetal")
        y += fh
    if not broken:
        flat_roof(g, w, d, y0 + H, frame, 3)
        lift_room(g, 0, 0, y0 + H + 0.4, (150, 152, 152))
    # the entrance hall
    g.box("Floor", (w + 5, 0.44, d + 5), (0, 0.22, 0), (126, 124, 120), "Marble", shadow=False)
    for sx in (-1, -0.36, 0.36, 1):
        for sz in (-1, 1):
            g.box("Column", (2.2, y0, 2.2), (sx * (w / 2 - 1.2), y0 / 2, sz * (d / 2 - 1.2)), (170, 170, 166), "Marble")
    g.box("Shaft", (w * 0.36, y0, d * 0.34), (0, y0 / 2, -d * 0.18), (118, 104, 92), "Marble")
    for s in (-1, 1):
        soft(g, "box", "LiftDoor", (4, 8, 0.2), (s * 3.4, 4.6, -d * 0.18 + d * 0.17 + 0.1), STEEL, "Metal")
    g.box("Ceiling", (w - 1, 0.5, d - 1), (0, y0 - 0.8, 0), (150, 150, 146), "Concrete", shadow=False)
    for sx in (-1, 0, 1):
        for sz in (-1, 1):
            if sz > 0 and sx == 0:
                continue
            x, ww = sx * w * 0.334, w * 0.29
            if rnd.random() < 0.6:
                g.box("Pane", (ww, y0 - 1.4, 0.24), (x, y0 / 2, sz * (d / 2 - 1.2)), (110, 140, 152), "Glass", t=0.5)
            else:
                g.box("Low", (ww, 2.4, 0.4), (x, 1.4, sz * (d / 2 - 1.2)), (120, 124, 126), "Metal")
        if sx:
            g.box("Pane", (0.24, y0 - 1.4, d - 5), (sx * (w / 2 - 1.2), y0 / 2, 0), (110, 140, 152), "Glass", t=0.5)
    g.box("Desk", (10, 3.6, 2.4), (0, 2.2, d * 0.17), (92, 70, 54), "Wood")
    spot(g, -2, 4.1, d * 0.17, "")
    spot(g, 3, 4.1, d * 0.17, "Med")
    spot(g, w * 0.3, 0.45, -d * 0.36, "Tool")
    spot(g, -w * 0.32, 0.45, d * 0.1, "Drink")
    if name:
        p = soft(g, "box", "Board", (w * 0.7, 4, 0.6), (0, y0 + 0.4, d / 2 + 0.5), (28, 34, 40), "Metal")
        p.sign("Back", [label(name, 0.04, 0.1, 0.92, 0.8, (226, 232, 236))], glow=0.3)


def cornice(g, w, d, y, c, deep=1.4):
    g.box("Cornice", (w + deep, 0.8, d + deep), (0, y, 0), c, "Concrete", solid=False)
    g.box("Cornice", (w + deep * 2, 0.7, d + deep * 2), (0, y + 0.75, 0), shade(c, 0.06), "Concrete", solid=False)
    n = round(w / 3)
    for s in (-1, 1):
        for i in range(n):
            soft(g, "box", "Dentil", (1, 0.8, 0.9), (-w / 2 + (i + 0.5) * w / n, y - 0.75, s * (d / 2 + 0.4)), c, "Concrete")


def classic(g, w, d, floors, c=(196, 176, 138), trim=(222, 214, 194), cols=8, fh=12, shops=None, arch=False, roof=(92, 104, 96), ruin=0.22):
    """an old house of the main street: a rough ground floor, pilasters, a cornice, a sloping metal roof"""
    base = 13
    H = base + floors * fh
    if shops:
        sw = w / len(shops)
        for i, s in enumerate(shops):
            shop(g, T(-w / 2 + (i + 0.5) * sw, 0, d / 2), sw, d, base - 0.4, *s, c=shade(c, -0.18), roof=False)
        g.box("Core", (w, H - base + 0.4, d), (0, (H + base - 0.4) / 2, 0), c, "Concrete")
    else:
        g.box("Core", (w, H, d), (0, H / 2, 0), c, "Concrete")
        for side in (1, -1):
            f = g.model("Face", T(0, 0, side * d / 2) * RY(0 if side > 0 else 180))
            for j in range(4):
                soft(f, "box", "Stone", (w + 0.7, base / 4 - 0.3, 0.5), (0, (j + 0.5) * base / 4, 0.2), vary(shade(c, -0.16)), "Slate")
            for i in range(cols):
                if side < 0 or abs(i - (cols - 1) / 2) > 0.6:
                    window(f, -w / 2 + (i + 0.5) * w / cols, 6.4, w / cols * 0.5, 6, 0.46, ruin=ruin)
    soft(g, "box", "Belt", (w + 1.2, 0.8, d + 1.2), (0, base, 0), trim, "Concrete", shadow=True)
    for side in (1, -1):
        f = g.model("Face", T(0, 0, side * d / 2) * RY(0 if side > 0 else 180))
        cw = w / cols
        for i in range(cols + 1):
            soft(f, "box", "Pilaster", (1.3, floors * fh - 1.2, 0.6), (max(-w / 2 + 0.65, min(w / 2 - 0.65, -w / 2 + i * cw)), base + floors * fh / 2, 0.3), trim, "Concrete")
        for j in range(floors):
            for i in range(cols):
                x, y = -w / 2 + (i + 0.5) * cw, base + j * fh + 6
                cased(f, x, y, cw * 0.46, 6.4, trim, ruin=ruin, hood=j == 0 and side > 0)
                if side > 0 and j == 1 and i % 3 == 1:
                    balcony(f, x, base + j * fh + 0.8, cw * 0.9, "rail", trim, 2.8, 0.2)
    for s in (-1, 1):
        f = g.model("Side", T(s * w / 2, 0, 0) * RY(90 * s))
        n = max(2, round(d / 9))
        for j in range(floors):
            for i in range(n):
                cased(f, -d / 2 + (i + 0.5) * d / n, base + j * fh + 6, 3.6, 6.2, trim, ruin=ruin, cross=1)
    cornice(g, w, d, H, trim)
    # a low roof of metal sheets with dormers
    rise = 7
    for s in (-1, 1):
        a = math.degrees(math.atan2(rise, d / 2 + 1))
        g.box("Roof", (w + 2, 0.5, math.hypot(rise, d / 2 + 1)), T(0, H + 1.2 + rise / 2, s * (d / 4 + 0.5)) * RX(s * a), roof, "Metal", solid=False)
        for q in (0, 180):
            g.wedge("Gable", (0.8, rise - 0.3, d / 2), T(s * (w / 2 - 0.4), H + 1.1 + rise / 2, (d / 4) * (1 if q else -1)) * RY(q), c, "Concrete", solid=False)
    for i in range(3):
        x = (i - 1) * w * 0.3
        k = g.model("Dormer", T(x, H + 1.2, d / 2 - 3))
        soft(k, "box", "Body", (4, 4.6, 4), (0, 2.2, -1), trim, "Concrete", shadow=True)
        window(k, 0, 2.4, 2.4, 3, 1.02, ruin=0.5, cross=1)
        for s in (-1, 1):
            soft(k, "box", "Roof", (3, 0.3, 5), T(s * 1.2, 5.1, -1) * RZ(-s * 32), roof, "Metal", shadow=True)
    for x in (-w * 0.38, w * 0.12, w * 0.4):
        soft(g, "box", "Chimney", (2.6, 6, 2), (x, H + 6.6, -d * 0.2), (142, 88, 70), "Brick", shadow=True)
