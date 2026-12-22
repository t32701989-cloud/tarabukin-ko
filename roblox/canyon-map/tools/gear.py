"""Ropes and baits: Tools made of ordinary Parts, in the same space as bricks.py.

The fist is in (0, 0, 0). Ropes lie along -Z (forward), baits stand on the hand. Their flat side looks to
+X / -X, this is what the pictures of the shop show.
Parts called Glow are Neon.
"""
import math

from spawn_models import FIX
from bricks import Bricks, turn


def lt(c, k=0.3): return tuple(int(round(v + (255 - v) * k)) for v in c)
def dk(c, k=0.3): return tuple(int(round(v * (1 - k))) for v in c)


WOOD, WOOD_D, WOOD_L = (168, 104, 60), (112, 68, 44), (206, 144, 90)
STEEL, STEEL_D, STEEL_L = (150, 160, 184), (92, 100, 126), (206, 214, 230)
GOLD, GOLD_D, INK = (255, 206, 72), (212, 146, 40), (38, 34, 52)
LEATHER, RED = (120, 70, 46), (226, 62, 58)


def curve(w, points, sizes, color, name="Part", x=0.0, second=None, thick=None):
    """a bent bar: boxes from point to point in the (y, z) plane"""
    for i in range(len(points) - 1):
        (y0, z0), (y1, z1) = points[i], points[i + 1]
        L = math.hypot(y1 - y0, z1 - z0)
        s = sizes[i] if isinstance(sizes, (list, tuple)) else sizes
        c = second if second and i % 2 else color
        t = 1.06 if i % 2 else 1.0                                     # faces of neighbours must not lie in one plane
        w.box(((thick or s) * t, s * t, L + s * 0.45), (x, (y0 + y1) / 2, (z0 + z1) / 2), c, turn("x", -math.degrees(math.atan2(y1 - y0, z1 - z0))), name)


def ring(w, y, z, r, t, color, n=10, thick=0.12, x=0.0, name="Ring", second=None):
    for i in range(n):
        a = 2 * math.pi * i / n
        L = 2 * r * math.tan(math.pi / n) + t * 0.3
        w.box((thick, t, L), (x, y + math.sin(a) * r, z + math.cos(a) * r), second if second and i % 2 else color, turn("x", -math.degrees(a) + 90), name)


def separate(w):
    """two faces of different colours in one plane would flicker: such parts are made a hair bigger (see flicker_fix.py)"""
    for i, d in FIX.get(w.name, {}).items():
        if int(i) < len(w.parts):
            w.parts[int(i)]["size"] = tuple(v + d for v in w.parts[int(i)]["size"])
    return w


# ---------------------------------------------------------------- ropes: a thick coil tied in two places, a handle and an own hook
def hook_iron(w, y, z, c, c2):
    ring(w, y + 0.08, z, 0.13, 0.08, c2, 6)
    curve(w, ((y - 0.02, z), (y - 0.44, z), (y - 0.70, z + 0.16), (y - 0.66, z + 0.44), (y - 0.40, z + 0.50)), (0.17, 0.17, 0.16, 0.13), c, "Hook")


def hook_anchor(w, y, z, c, c2):
    ring(w, y + 0.08, z, 0.14, 0.08, c, 6)
    w.box((0.18, 0.80, 0.18), (0, y - 0.42, z), c, name="Hook")
    w.box((0.15, 0.14, 0.62), (0, y - 0.20, z), c2, name="Hook")
    for s in (-1, 1):
        curve(w, ((y - 0.82, z), (y - 0.74, z + s * 0.30), (y - 0.46, z + s * 0.44)), (0.18, 0.15), c, "Hook")
        w.box((0.16, 0.22, 0.22), (0, y - 0.42, z + s * 0.45), c, turn("x", 45), "Hook")


def hook_thorn(w, y, z, c, c2):
    curve(w, ((y + 0.04, z), (y - 0.42, z), (y - 0.66, z + 0.20), (y - 0.52, z + 0.46)), (0.19, 0.17, 0.12), c, "Hook")
    for dy, s in ((-0.16, -1), (-0.36, 1)):
        w.box((0.10, 0.12, 0.26), (0, y + dy, z + s * 0.15), c2, turn("x", s * 28), "Thorn")
    for s in (-1, 1):
        w.box((0.16, 0.30, 0.30), (0, y + 0.06, z + s * 0.24), (150, 226, 96), turn("x", 45), "Leaf")


def hook_carabiner(w, y, z, c, c2):
    curve(w, ((y + 0.06, z), (y - 0.10, z - 0.24), (y - 0.66, z - 0.24), (y - 0.86, z), (y - 0.66, z + 0.24), (y - 0.44, z + 0.24)), 0.15, c, "Hook")
    curve(w, ((y + 0.06, z), (y - 0.10, z + 0.24), (y - 0.40, z + 0.24)), 0.13, c2, "Hook")
    w.box((0.20, 0.26, 0.20), (0, y - 0.38, z - 0.24), RED, name="Lock")


def hook_claw(w, y, z, c, c2):
    w.box((0.26, 0.24, 0.26), (0, y - 0.06, z), c2, turn("x", 45), "Hook")
    for s in (-1, 1):
        curve(w, ((y - 0.10, z), (y - 0.34, z + s * 0.34), (y - 0.68, z + s * 0.32), (y - 0.86, z + s * 0.12)), (0.17, 0.15, 0.11), c, "Claw")
    curve(w, ((y - 0.12, z), (y - 0.78, z)), 0.13, c, "Claw")


def hook_star(w, y, z, c, c2):
    ring(w, y + 0.04, z, 0.12, 0.08, c, 6)
    for i in range(5):
        a = math.radians(90 + i * 72)
        w.box((0.17, 0.26, 0.40), (0, y - 0.46 + math.sin(a) * 0.24, z + math.cos(a) * 0.24), c2, turn("x", -math.degrees(a)), "Star")
    w.box((0.23, 0.26, 0.26), (0, y - 0.46, z), (255, 252, 220), turn("x", 45), "Glow")


def hook_dragon(w, y, z, c, c2):
    w.box((0.36, 0.40, 0.50), (0, y - 0.18, z), RED, name="Head")
    w.box((0.32, 0.40, 0.32), (0, y - 0.52, z - 0.10), RED, name="Head")
    w.box((0.28, 0.36, 0.13), (0, y - 0.50, z + 0.20), (150, 32, 46), turn("x", -16), "Jaw")
    w.box((0.24, 0.24, 0.10), (0, y - 0.54, z + 0.10), (255, 206, 90), name="Glow")
    for s in (-1, 1):
        w.box((0.06, 0.13, 0.13), (s * 0.18, y - 0.24, z + 0.04), (255, 246, 160), name="Glow")
        w.box((0.10, 0.34, 0.11), (s * 0.13, y + 0.10, z - 0.26), GOLD, turn("x", 34), "Horn")
        w.box((0.08, 0.10, 0.12), (s * 0.12, y - 0.68, z + 0.10), (255, 252, 240), name="Tooth")


def rope(name, tip, main, second, thick=0.26, hook=hook_iron, metal=(STEEL, GOLD), tie=LEATHER, chain=False, core=None, deco=(), rings=2, glow=False):
    w = Bricks(name, tip, main)
    n, cy = 14, 1.02
    for k in range(rings):                                            # loops lying next to each other, each a little turned
        x, R = (k - (rings - 1) / 2) * thick * 0.98, 1.0 - (k % 2) * thick * 0.45
        for i in range(n):
            a = 2 * math.pi * (i + k * 0.5) / n
            L = 2 * R * math.tan(math.pi / n)
            y, z, r = cy + math.sin(a) * R, math.cos(a) * R, -math.degrees(a) + 90
            if chain:                                                 # links: flat and standing in turn
                flat = (i + k) % 2 == 0
                w.box((thick * (0.55 if flat else 1.15), thick * (1.15 if flat else 0.55), L * 1.25), (x, y, z), main if flat else second, turn("x", r), "Link")
                if flat:
                    w.box((thick * 0.62, thick * 0.42, L * 0.55), (x, y, z), dk(main, 0.45), turn("x", r), "Link")
            else:                                                     # twisted strands: dark cuts go across the rope
                w.box((thick, thick, L + thick * 0.32), (x, y, z), main, turn("x", r), "Rope")
                w.box((thick * 1.10, thick * 1.10, L * 0.36), (x, y, z), second, turn("x", r + 24), "Glow" if glow and i % 2 else "Strand")
    t = thick * rings
    for a in (90, 210, 330):                                          # ties that hold the loops together
        b = math.radians(a)
        w.box((t + 0.12, thick + 0.20, 0.24), (0, cy + math.sin(b) * 0.96, math.cos(b) * 0.96), tie, turn("x", -a + 90), "Tie")
        w.box((t + 0.17, thick + 0.25, 0.08), (0, cy + math.sin(b) * 0.96, math.cos(b) * 0.96), metal[1], turn("x", -a + 90), "Tie")
    # handle for the fist
    w.bevel(t * 0.5 + 0.30, 0.44, 0.62, 0.09, (0, 0.0, 0), tie, "y", "Grip")
    for y in (-0.18, 0.02, 0.22):
        w.box((t * 0.5 + 0.36, 0.08, 0.50), (0, y, 0), dk(tie, 0.35), turn("x", 10), "Grip")
    w.box((t * 0.5 + 0.38, 0.11, 0.52), (0, -0.34, 0), metal[1], name="Grip")
    # free end: goes down in a soft bend
    pts = ((1.02, -1.02), (0.62, -1.12), (0.22, -1.08), (-0.18, -1.14), (-0.55, -1.12))
    curve(w, pts, thick * 0.92, main, "Rope", second=second)
    w.box((thick * 1.25, 0.20, thick * 1.25), (0, -0.58, -1.12), metal[1], name="Cuff")
    hook(w, -0.78, -1.12, metal[0], metal[1])
    if core:                                                          # a stone held in the middle by four thin arms
        for a in (45, 135):
            w.box((0.10, 0.10, 1.75), (0, cy, 0), metal[1], turn("x", a), "Arm")
        ring(w, cy, 0, 0.46, 0.13, metal[1], 8, 0.22)
        w.box((0.30, 0.52, 0.52), (0, cy, 0), core, turn("x", 45), "Glow")
        w.box((0.36, 0.20, 0.20), (0, cy + 0.06, -0.06), lt(core, 0.7), turn("x", 45), "Glow")
    for kind, c, k in deco:
        a = 2 * math.pi * k / 12
        up, back = math.sin(a), math.cos(a)

        def at(r): return (0, cy + up * r, back * r)
        r = turn("x", -math.degrees(a))
        if kind == "leaf":
            w.box((0.50, 0.30, 0.52), at(1.24), c, turn("x", -math.degrees(a) + 45), "Leaf")
            w.box((0.54, 0.09, 0.44), at(1.24), dk(c, 0.25), r, "Leaf")
        elif kind == "flower":
            for i in range(5):
                b = math.radians(i * 72)
                w.box((0.44, 0.20, 0.20), (0, at(1.12)[1] + math.sin(b) * 0.17, at(1.12)[2] + math.cos(b) * 0.17), c, turn("x", 45 - i * 72), "Flower")
            w.box((0.50, 0.16, 0.16), at(1.12), GOLD, name="Flower")
        elif kind == "shard":
            w.box((0.22, 0.24, 0.62), at(1.30), c, r, "Glow")
            w.box((0.16, 0.17, 0.30), at(1.66), lt(c, 0.5), r, "Glow")
        elif kind == "flame":
            w.box((0.34, 0.34, 0.34), at(1.22), (255, 110, 40), turn("x", -math.degrees(a) + 45), "Glow")
            w.box((0.26, 0.24, 0.24), at(1.44), (255, 214, 84), turn("x", -math.degrees(a) + 45), "Glow")
        elif kind == "star":
            w.box((0.42, 0.28, 0.28), at(1.04), c, turn("x", 45), "Glow")
            w.box((0.46, 0.14, 0.42), at(1.04), c, name="Glow")
            w.box((0.46, 0.42, 0.14), at(1.04), c, name="Glow")
        elif kind == "spike":
            w.poly(((at(1.08)[1] - back * 0.20, at(1.08)[2] + up * 0.20), (at(1.08)[1] + back * 0.20, at(1.08)[2] - up * 0.20), at(1.56)[1:]), 0.22, c, name="Spike")
        elif kind == "float":                                         # cork of a fishing net
            w.bevel(0.56, 0.36, 0.36, 0.08, at(1.02), c, name="Float")
            w.box((0.60, 0.12, 0.40), at(1.02), (255, 255, 255), name="Float")
    return w


def ropes():
    return [separate(w) for w in (
        rope("Бечёвка", "Тонкая, но для первых питомцев хватит.", (236, 210, 152), (196, 158, 98), 0.19, metal=(STEEL, (196, 158, 98)), tie=(150, 98, 58)),
        rope("Верёвка", "Крепкая пеньковая верёвка.", (222, 164, 94), (160, 104, 52), 0.25, metal=(STEEL_D, STEEL), tie=(120, 70, 46)),
        rope("Морской канат", "Держит лодку, удержит и мишку.", (250, 250, 255), (64, 124, 214), 0.28, hook_anchor, (GOLD, GOLD_D), (44, 72, 140), deco=[("float", RED, 2), ("float", RED, 5)]),
        rope("Живая лиана", "Сама подтягивает добычу.", (92, 176, 72), (52, 122, 60), 0.26, hook_thorn, ((130, 84, 50), (214, 170, 110)), (110, 72, 44),
             deco=[("leaf", (150, 226, 96), 1), ("flower", (255, 130, 190), 2.6), ("leaf", (120, 210, 90), 4.6), ("leaf", (150, 226, 96), 9), ("flower", (255, 224, 110), 7)]),
        rope("Стальной трос", "Свит из ста проволок.", (176, 186, 206), (96, 104, 128), 0.27, hook_carabiner, (STEEL_L, STEEL_D), (52, 56, 76), rings=3),
        rope("Ледяная цепь", "Звенья не тают даже в вулкане.", (196, 240, 255), (92, 176, 246), 0.32, hook_claw, ((226, 248, 255), (92, 176, 246)), (48, 92, 176), chain=True,
             deco=[("shard", (170, 236, 255), k) for k in (0.6, 3, 5.4)]),
        rope("Лавовый трос", "Горячий. Не трогай голыми руками!", (74, 42, 46), (255, 128, 40), 0.30, hook_claw, ((58, 44, 52), (255, 150, 50)), (52, 36, 42), core=(255, 170, 50), glow=True,
             deco=[("flame", None, k) for k in (1.4, 3, 4.6)]),
        rope("Кристальная нить", "Поёт, когда натянута.", (188, 124, 255), (130, 236, 255), 0.25, hook_carabiner, ((236, 220, 255), (255, 150, 230)), (92, 60, 160), core=(130, 240, 255), glow=True,
             deco=[("shard", c, k) for k, c in ((0.8, (130, 240, 255)), (2.2, (255, 150, 230)), (3.8, (130, 240, 255)), (5.2, (255, 150, 230)))]),
        rope("Звёздный трос", "Соткан из хвоста кометы.", (74, 58, 160), (255, 228, 120), 0.29, hook_star, (GOLD, (255, 228, 120)), (44, 36, 96), core=(255, 236, 140), glow=True,
             deco=[("star", (255, 246, 180), k) for k in (0.6, 2.2, 3.8, 5.4)]),
        rope("Драконий ус", "Удержит даже золотого дракона.", (255, 208, 76), (222, 54, 50), 0.32, hook_dragon, (GOLD, GOLD), (138, 28, 44), chain=True, core=(255, 96, 60),
             deco=[("spike", (255, 150, 60) if i % 2 else (222, 54, 50), 0.4 + i * 1.04) for i in range(6)]),
    )]


# ---------------------------------------------------------------- baits
def bait(name, tip, accent):
    return Bricks(name, tip, accent)


def sparkle(w, y, z, s=0.26, c=(255, 252, 210)):
    w.box((0.14, s, s * 0.32), (0, y, z), c, name="Glow")
    w.box((0.14, s * 0.32, s), (0, y, z), c, name="Glow")


def bread(w):
    CR, CR2, IN = (214, 142, 72), (186, 112, 54), (255, 236, 194)
    w.bevel(0.96, 0.92, 1.30, 0.24, (0, 0.52, 0.18), CR)
    w.bevel(1.04, 0.44, 1.36, 0.18, (0, 0.86, 0.18), (236, 170, 92))
    for i in (-1, 0, 1):
        w.box((1.08, 0.10, 0.20), (0, 1.05, 0.18 + i * 0.42), IN, turn("y", 24))
    w.box((0.80, 0.72, 0.08), (0, 0.60, -0.50), IN)
    for x, y, s in ((-0.2, 0.7, 0.13), (0.16, 0.46, 0.11), (0.2, 0.78, 0.09)):
        w.box((s, s, 0.11), (x, y, -0.51), (236, 204, 150))
    w.bevel(0.96, 0.92, 0.20, 0.24, (0, 0.40, -0.98), CR2)            # a slice that is cut off
    w.box((0.78, 0.72, 0.25), (0, 0.42, -0.98), IN)
    w.box((0.60, 0.14, 1.2), (0, 0.06, 0.16), CR2)


def carrot(w):
    O1, O2 = (255, 142, 44), (238, 112, 30)
    for i, (s, z) in enumerate(((0.92, 0.55), (0.82, 0.12), (0.66, -0.30), (0.48, -0.70), (0.30, -1.08), (0.15, -1.40))):
        w.bevel(s, s, 0.50, s * 0.24, (0, 0.55, z), O1 if i % 2 == 0 else (250, 126, 36))
        if i < 4:
            w.box((s * 1.04, 0.09, 0.09), (0, 0.55 + (0.12 if i % 2 else -0.14) * s, z - 0.10), O2)
    w.bevel(0.60, 0.60, 0.16, 0.16, (0, 0.55, 0.84), (120, 170, 60))
    for i, a in enumerate((-46, -18, 12, 42)):
        L = 1.1 if i in (1, 2) else 0.85
        r = math.radians(a)
        w.box((0.20, 0.22, L), (0, 0.55 + math.sin(r) * 0.55, 0.90 + math.cos(r) * 0.42), (86, 184, 70) if i % 2 else (120, 214, 88), turn("x", -a))
        w.box((0.30, 0.34, 0.36), (0, 0.55 + math.sin(r) * 1.0, 0.92 + math.cos(r) * 0.86), (140, 226, 100), turn("x", -a + 45))
    w.box((0.95, 0.22, 0.14), (0, 0.82, 0.42), lt(O1, 0.5))


def cheese(w):
    Y1, Y2, H = (255, 212, 78), (244, 176, 48), (222, 148, 34)
    w.poly(((0.12, -1.12), (0.12, 0.86), (1.22, 0.86)), 0.96, Y1)
    w.box((1.02, 0.15, 2.05), (0, 0.08, -0.14), Y2)
    w.box((1.02, 1.20, 0.14), (0, 0.64, 0.92), Y2)
    w.box((0.98, 0.10, 2.0), (0, 0.76, -0.22), lt(Y1, 0.4), turn("x", -29.5))
    for y, z, s in ((0.46, 0.42, 0.40), (0.90, 0.60, 0.24), (0.38, -0.18, 0.28), (0.24, -0.62, 0.16), (0.66, 0.06, 0.18)):
        w.box((1.00, s, s * 0.62), (0, y, z), H)
        w.box((1.00, s * 0.62, s), (0, y, z), H)
        w.box((1.03, s * 0.42, s * 0.42), (0, y - s * 0.08, z), dk(H, 0.22))
    for z, c in ((0.98, RED),):                                       # wax mark
        w.box((0.50, 0.50, 0.08), (0, 0.66, z + 0.02), c, turn("z", 45))


def berry(w, y, z, d, c, dots=True):
    w.bevel(d, d, d, d * 0.26, (0, y, z), c)
    if dots:
        w.box((d + 0.06, d * 0.22, d * 0.22), (0, y + d * 0.20, z - d * 0.20), lt(c, 0.7))
        w.box((d + 0.04, d * 0.14, d * 0.14), (0, y - d * 0.18, z + d * 0.16), dk(c, 0.3))


def berries(w):
    for y, z, d, c in ((0.42, -0.50, 0.80, (232, 54, 92)), (0.40, 0.46, 0.76, (98, 88, 224)), (1.04, 0.02, 0.80, (250, 84, 120)), (0.34, -0.02, 0.56, (150, 70, 210))):
        berry(w, y, z, d, c)
    curve(w, ((1.36, 0.02), (1.70, 0.06), (1.92, 0.28)), 0.12, (110, 150, 62))
    for y, z, a, c in ((1.92, 0.52, 20, (98, 196, 78)), (1.70, -0.36, -24, (128, 216, 92))):
        w.box((0.20, 0.26, 0.78), (0, y, z), c, turn("x", a))
        w.box((0.20, 0.42, 0.42), (0, y, z), c, turn("x", 45 + a))
        w.box((0.24, 0.06, 0.72), (0, y, z), dk(c, 0.3), turn("x", a))
    for s in (-1, 1):
        w.box((0.16, 0.24, 0.60), (0, 0.06, s * 0.72), (98, 196, 78), turn("x", s * 22))


def fish(w):
    A, B, L = (84, 170, 238), (46, 120, 204), (228, 246, 255)
    w.bevel(0.66, 1.05, 1.10, 0.26, (0, 0.68, -0.05), A)
    w.bevel(0.56, 0.76, 0.45, 0.20, (0, 0.66, -0.75), A)
    w.bevel(0.44, 0.56, 0.45, 0.16, (0, 0.70, 0.66), A)
    w.box((0.60, 0.26, 1.20), (0, 0.28, -0.12), L)
    for z, h in ((0.10, 0.74), (0.42, 0.58)):
        w.box((0.70, h, 0.15), (0, 0.78, z), B)
    for s in (-1, 1):
        w.poly(((0.70, 0.78), (0.70 + s * 0.62, 1.42), (0.70 + s * 0.10, 1.26)), 0.24, B if s > 0 else dk(B, 0.12))
    w.poly(((1.14, -0.45), (1.14, 0.42), (1.60, 0.42)), 0.20, B)
    w.poly(((0.20, -0.20), (0.20, 0.30), (-0.14, 0.38)), 0.20, B)
    w.box((0.80, 0.24, 0.40), (0, 0.52, -0.06), B, turn("x", 24))
    w.box((0.68, 0.32, 0.32), (0, 0.84, -0.52), (255, 255, 255))
    w.box((0.72, 0.20, 0.20), (0, 0.84, -0.56), INK)
    w.box((0.75, 0.08, 0.08), (0, 0.90, -0.60), (255, 255, 255))
    w.box((0.60, 0.07, 0.24), (0, 0.50, -0.90), dk(B, 0.4))
    for y, z, s in ((1.52, -0.90, 0.18), (1.80, -0.72, 0.13)):        # bubbles
        w.box((s, s, s), (0, y, z), (190, 236, 255), turn("x", 45), "Glow")


def bone(w):
    A, B = (255, 250, 236), (238, 226, 198)
    w.bevel(0.46, 0.46, 1.6, 0.12, (0, 0.66, 0), A)
    for z in (-0.88, 0.88):
        for y in (0.40, 0.92):
            w.bevel(0.58, 0.58, 0.60, 0.15, (0, y, z), A)
            w.box((0.62, 0.14, 0.14), (0, y + 0.12, z - 0.12), (255, 255, 255))
        w.box((0.52, 0.12, 0.30), (0, 0.66, z), B)
    w.box((0.50, 0.08, 0.60), (0, 0.76, 0.05), (255, 255, 255))
    w.box((0.54, 0.54, 0.24), (0, 0.66, 0), RED)                       # a ribbon with a bow
    w.box((0.58, 0.58, 0.07), (0, 0.66, 0), (255, 206, 72))
    for s in (-1, 1):
        w.box((0.24, 0.32, 0.46), (0, 1.10, s * 0.28), RED, turn("x", s * 26))
        w.box((0.28, 0.14, 0.22), (0, 1.10, s * 0.28), dk(RED, 0.35), turn("x", s * 26))
        w.box((0.16, 0.36, 0.18), (0.2, 0.40, s * 0.20), RED, turn("x", s * 24))
    w.box((0.30, 0.22, 0.22), (0, 1.04, 0), (255, 206, 72), turn("x", 45))
    sparkle(w, 1.35, -0.92)
    sparkle(w, 0.05, 0.62, 0.2)


def honey(w):
    P, H, H2 = (214, 122, 62), (255, 184, 44), (255, 214, 96)
    w.bevel(1.00, 0.96, 1.00, 0.24, (0, 0.62, 0), P, "y")
    w.bevel(1.10, 1.06, 0.52, 0.28, (0, 0.56, 0), lt(P, 0.12), "y")
    w.box((0.74, 0.12, 0.74), (0, 0.10, 0), dk(P, 0.3))
    w.bevel(1.06, 1.06, 0.20, 0.26, (0, 1.16, 0), dk(P, 0.2), "y")
    w.bevel(0.92, 0.92, 0.12, 0.22, (0, 1.27, 0), H, "y", "Glow")
    for z, h in ((-0.40, 0.42), (-0.10, 0.70), (0.16, 0.36), (0.42, 0.56)):   # honey runs down
        w.box((1.14, h, 0.19), (0, 1.18 - h / 2, z), H)
        w.box((1.16, 0.17, 0.17), (0, 1.18 - h, z), H2, turn("x", 45))
    w.box((1.13, 0.36, 0.72), (0, 0.42, 0.0), (255, 244, 212))                # label with a bee
    w.box((1.16, 0.20, 0.32), (0, 0.42, 0.02), H)
    for z in (-0.05, 0.09):
        w.box((1.18, 0.21, 0.06), (0, 0.42, z), INK)
    w.box((1.17, 0.12, 0.16), (0, 0.56, 0.05), (200, 236, 255))
    w.box((0.13, 1.05, 0.13), (0, 1.66, 0.16), WOOD_L, turn("x", 18))         # dipper
    for i in range(3):
        w.box((0.36 - i * 0.03, 0.10, 0.36 - i * 0.03), (0, 1.94 + i * 0.16, 0.26 + i * 0.05), WOOD if i % 2 else WOOD_L, turn("x", 18))


def cupcake(w):
    B1, B2, P1, P2 = (112, 194, 244), (236, 248, 255), (255, 146, 200), (255, 208, 230)
    w.bevel(0.84, 0.84, 0.62, 0.16, (0, 0.30, 0), B1, "y")
    w.bevel(0.98, 0.98, 0.20, 0.2, (0, 0.56, 0), B1, "y")
    for z in (-0.30, -0.02, 0.26):
        w.box((0.90, 0.56, 0.12), (0, 0.32, z), B2)
        w.box((1.02, 0.18, 0.12), (0, 0.56, z), B2)
    for i, s in enumerate((1.30, 1.06, 0.78, 0.46)):
        w.bevel(s, s, 0.34, s * 0.22, (0, 0.80 + i * 0.28, 0.02 * i), P1 if i % 2 == 0 else P2, "y")
        w.box((s + 0.03, 0.08, s * 0.5), (0, 0.90 + i * 0.28, -s * 0.05), lt(P1, 0.65), turn("x", 10))
    for i, (y, z, c) in enumerate(((0.80, -0.36, (255, 236, 110)), (0.82, 0.24, (120, 226, 255)), (1.08, -0.14, (150, 240, 130)), (1.10, 0.34, (255, 236, 110)), (1.36, 0.14, (120, 226, 255)), (1.36, -0.22, (255, 255, 255)))):
        w.box((1.36 - (y - 0.8) * 0.86, 0.08, 0.20), (0, y, z), c, turn("x", 40 - i * 34))
    w.bevel(0.40, 0.40, 0.38, 0.1, (0, 1.96, 0.05), (232, 40, 60), "y")
    w.box((0.43, 0.10, 0.10), (0, 2.04, -0.03), (255, 190, 200))
    curve(w, ((2.12, 0.05), (2.36, 0.12), (2.46, 0.30)), 0.07, (96, 160, 66))
    sparkle(w, 1.62, -0.66)
    sparkle(w, 1.95, 0.62, 0.2)


def star_fruit(w):
    A, B, L = (255, 206, 58), (255, 232, 110), (255, 250, 200)
    for i in range(5):
        a = 90 + i * 72
        r = math.radians(a)

        def at(d, side=0.0): return (0.92 + math.sin(r) * d + math.cos(r) * side, math.cos(r) * d - math.sin(r) * side)
        w.poly((at(0.26, 0.42), at(0.26, -0.42), at(1.16)), 0.50, A)
        w.poly((at(0.24, 0.26), at(0.24, -0.26), at(0.92)), 0.60, B)
        w.box((0.66, 0.08, 0.44), (0, *at(0.52)), L, turn("x", -a), "Glow")
    w.box((0.58, 0.66, 0.66), (0, 0.92, 0), A, turn("x", 45))
    w.box((0.68, 0.46, 0.46), (0, 0.92, 0), B, turn("x", 45))
    for z in (-0.13, 0.13):                                            # a sleepy smile
        w.box((0.72, 0.15, 0.08), (0, 0.98, z), INK)
    w.box((0.72, 0.05, 0.15), (0, 0.80, 0), INK)
    w.box((0.18, 0.30, 0.13), (0, 2.12, 0.02), (110, 160, 66), turn("x", 12))
    w.box((0.20, 0.20, 0.46), (0, 2.22, 0.26), (140, 226, 100), turn("x", 20))
    for y, z in ((1.75, -0.85), (0.30, -1.05), (1.62, 1.02)):
        sparkle(w, y, z, 0.24)


def golden_apple(w):
    A, L, D = (255, 200, 48), (255, 246, 190), (222, 146, 32)
    w.bevel(1.10, 0.90, 1.10, 0.26, (0, 0.70, 0), A)
    w.bevel(0.94, 1.14, 0.94, 0.22, (0, 0.70, 0), A)
    for s in (-1, 1):
        w.bevel(0.84, 0.36, 0.42, 0.1, (0, 1.20, s * 0.26), A)
    w.box((1.13, 0.20, 0.72), (0, 0.32, 0.04), D)
    w.box((1.13, 0.42, 0.18), (0, 0.92, -0.30), L)
    w.box((1.13, 0.14, 0.16), (0, 0.60, -0.34), L)
    curve(w, ((1.22, 0.0), (1.52, 0.02), (1.72, -0.10)), 0.13, (140, 86, 48))
    w.box((0.20, 0.30, 0.76), (0, 1.60, 0.42), (120, 226, 96), turn("x", 24))
    w.box((0.20, 0.44, 0.44), (0, 1.60, 0.42), (120, 226, 96), turn("x", 45 + 24))
    w.box((0.24, 0.06, 0.70), (0, 1.60, 0.42), (70, 160, 66), turn("x", 24))
    ring(w, 0.72, 0, 0.98, 0.09, (255, 236, 140), 16, 0.10, name="Glow")
    for a in (30, 150, 270):
        r = math.radians(a)
        sparkle(w, 0.72 + math.sin(r) * 0.98, math.cos(r) * 0.98, 0.34)


BAITS = (
    ("Хлебная корочка", "Простая еда для простых питомцев.", (226, 158, 84), bread),
    ("Морковка", "Хрустит на всю поляну.", (255, 140, 44), carrot),
    ("Сыр", "Пахнет издалека.", (255, 208, 70), cheese),
    ("Лесные ягоды", "Сладкие и сочные.", (232, 54, 92), berries),
    ("Рыбка", "Коты сбегаются первыми.", (92, 176, 236), fish),
    ("Сахарная косточка", "За ней побежит вся стая.", (252, 236, 206), bone),
    ("Горшочек мёда", "Редкие питомцы любят сладкое.", (255, 176, 40), honey),
    ("Волшебный кекс", "Испечён в мире сладостей.", (255, 150, 200), cupcake),
    ("Звёздный фрукт", "Светится и манит эпических питомцев.", (255, 226, 92), star_fruit),
    ("Золотое яблоко", "Перед ним не устоит даже легенда.", (255, 200, 52), golden_apple),
)


def baits():
    out = []
    for name, tip, accent, fn in BAITS:
        w = bait(name, tip, accent)
        fn(w)
        out.append(separate(w))
    return out


if __name__ == "__main__":
    for w in ropes() + baits():
        print(w.name, len(w.parts))
