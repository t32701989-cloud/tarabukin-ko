"""Decorations of the farm: every function builds one model around the origin, front to -Z (see kit.M)."""
import math

from kit import PI, dk, lt
from rbx import RX, RY, RZ

WOOD, WOOD_D, WOOD_L = (198, 134, 78), (140, 88, 52), (226, 170, 108)
WHITE, CREAM = (250, 248, 240), (255, 236, 190)
STONE, STONE_D = (176, 182, 194), (140, 146, 162)
LEAF, LEAF_D, LEAF_L = (76, 184, 66), (54, 150, 58), (122, 214, 84)
RED, YELLOW, ORANGE, PINK, VIOLET, BLUE = (232, 70, 66), (255, 208, 64), (255, 146, 48), (255, 138, 186), (160, 112, 240), (84, 168, 250)
HAY, HAY_D = (246, 206, 98), (220, 170, 66)
GLOW = (255, 226, 140)


# ---------------------------------------------------------------- plants
def oak(m, leaf=LEAF):
    m.pillar(0, 0, 3, 9, WOOD_D)
    m.b((5, 1.4, 5), (0, 0.7, 0), dk(WOOD_D, 0.1))
    m.b((13, 6, 13), (0, 11, 0), leaf)
    m.b((10, 5, 10), (1, 16, -1), lt(leaf, 0.1))
    m.b((6, 3, 6), (-0.6, 19.6, 0.6), lt(leaf, 0.2))
    m.b((5, 4, 6), (-7, 10.6, 1), dk(leaf, 0.08))
    m.b((6, 4, 5), (3, 11.4, 6.6), dk(leaf, 0.05))


def apple(m):
    oak(m, (88, 192, 62))
    for x, y, z in ((-3.4, 10, -6.7), (3, 12.4, -6.7), (6.7, 10, -2), (0.6, 15.4, -6.2), (-9.6, 10.4, 0.6), (4, 11, 9.3)):
        m.b((1.5, 1.5, 1.5), (x, y, z), RED, plain=True)


def blossom(m):
    oak(m, (255, 158, 200))
    for x, y, z in ((-3, 11, -6.6), (4, 9.6, -6.6), (6.6, 12, 2), (-1, 17, -6.1)):
        m.b((1.6, 1.6, 0.5), (x, y, z), WHITE, plain=True)


def poplar(m):
    m.pillar(0, 0, 2.4, 5, WOOD_D)
    y = 4
    for i, (w, h) in enumerate(((8, 5), (9.4, 5), (7.6, 5), (5.4, 4), (3, 3))):
        m.b((w, h, w), (0, y + h / 2, 0), lt(LEAF_D, 0.05 * i))
        y += h


def pine(m):
    m.pillar(0, 0, 2.6, 5, WOOD_D)
    for i, w in enumerate((12, 9.4, 6.8, 4)):
        m.b((w, 2.4, w), (0, 5 + i * 4, 0), lt((42, 146, 84), 0.07 * i))
        m.b((w - 2.6, 1.8, w - 2.6), (0, 7 + i * 4, 0), lt((42, 146, 84), 0.07 * i + 0.05))


def bush(m):
    m.b((6, 3.6, 5), (0, 1.8, 0), LEAF_D)
    m.b((4, 2.2, 3.6), (0.7, 4.2, 0.2), LEAF)
    m.b((3, 2.6, 3), (-3.4, 1.3, 1.2), lt(LEAF_D, 0.08))


def berry_bush(m):
    m.b((5, 4, 5), (0, 2, 0), LEAF)
    m.b((3.4, 1.8, 3.4), (-0.4, 4.6, 0), LEAF_L)
    for x, y, z in ((-1.4, 2.6, -2.6), (1.2, 1.5, -2.6), (2.6, 2.8, 0.6), (0.6, 4.4, -1.8)):
        m.b((0.9, 0.9, 0.9), (x, y, z), RED, plain=True)


def flower_bush(m, color=PINK):
    m.b((6.4, 2.8, 4), (0, 1.4, 0), LEAF_D)
    for x, z in ((-2.2, -0.8), (0, 0.8), (2.1, -0.4)):
        m.b((1.8, 1.4, 1.8), (x, 3.2, z), color, plain=True)
        m.b((0.8, 0.4, 0.8), (x, 4.0, z), YELLOW, plain=True)


def flowers(colors):
    def f(m):
        for i, (x, z, h) in enumerate(((-1.7, 0.4, 1.5), (0.2, -1.0, 2.1), (1.7, 0.7, 1.7))):
            m.b((0.35, h, 0.35), (x, h / 2, z), LEAF_D, plain=True)
            m.b((1.5, 0.7, 1.5), (x, h + 0.2, z), colors[i % len(colors)], plain=True)
            m.b((0.6, 0.35, 0.6), (x, h + 0.7, z), YELLOW if colors[i % len(colors)] != YELLOW else WHITE, plain=True)
    return f


def tuft(m):
    m.b((0.7, 1.6, 0.5), (-0.6, 0.7, 0), LEAF_D, rot=RZ(0.25), plain=True)
    m.b((0.7, 2.0, 0.5), (0.2, 0.9, 0.2), LEAF, rot=RZ(-0.05), plain=True)
    m.b((0.6, 1.4, 0.5), (0.9, 0.6, -0.1), LEAF_D, rot=RZ(-0.35), plain=True)


def sunflower(m):
    for x, h in ((-1.6, 5.4), (1.4, 6.6)):
        m.b((0.5, h, 0.5), (x, h / 2, 0), LEAF_D, plain=True)
        m.b((1.6, 0.4, 0.9), (x + 0.8, h * 0.45, 0), LEAF, rot=RZ(0.4), plain=True)
        m.b((2.6, 2.6, 0.5), (x, h, -0.4), YELLOW, plain=True)
        m.b((2.6, 2.6, 0.4), (x, h, -0.4), ORANGE, rot=RZ(PI / 4), plain=True)
        m.b((1.4, 1.4, 0.7), (x, h, -0.55), (112, 66, 40), plain=True)


def rocks(m):
    m.b((4.4, 2.6, 3.6), (0, 1.2, 0), STONE, rot=RY(0.3))
    m.b((2.6, 1.6, 2.4), (2.6, 0.8, -1), STONE_D, rot=RY(-0.4))
    m.b((2.6, 0.5, 2.2), (-0.2, 2.6, 0.2), LEAF, rot=RY(0.3), plain=True)


def rock_tall(m):
    m.b((3.4, 4.6, 3), (0, 2.2, 0), STONE_D, rot=RY(0.5) * RZ(0.08))
    m.b((2.6, 2.4, 2.8), (-2.2, 1.1, 0.8), STONE, rot=RY(-0.2))
    m.b((1.4, 1.2, 1.4), (2.2, 0.5, -1.2), lt(STONE, 0.15), plain=True)


def stump(m):
    m.b((4, 2.4, 4), (0, 1.2, 0), WOOD_D)
    m.b((3.2, 0.3, 3.2), (0, 2.45, 0), WOOD_L, plain=True)
    m.b((1.6, 0.31, 1.6), (0, 2.5, 0), WOOD, plain=True)
    m.b((0.7, 1.2, 0.7), (2.6, 0.6, -1.4), CREAM, plain=True)
    m.b((1.8, 0.8, 1.8), (2.6, 1.5, -1.4), RED, plain=True)


# ---------------------------------------------------------------- farm things
def bale(m, x, y, z, yaw=0.0):
    r = RY(yaw)
    m.b((6, 3.6, 3.6), (x, y + 1.8, z), HAY, rot=r)
    for d in (-1.7, 1.7):
        o = r.point((d, 0, 0))
        m.b((0.5, 3.72, 3.72), (x + o[0], y + 1.8, z + o[2]), HAY_D, rot=r, plain=True)


def hay_stack(m):
    bale(m, -3.2, 0, 0)
    bale(m, 3.2, 0, 0.2)
    bale(m, 0, 0, 4, 0.05)
    bale(m, 0.2, 3.6, 1.2, 0.08)
    # pitchfork
    m.b((0.4, 8, 0.4), (6.9, 3.8, -1.2), WOOD_D, rot=RZ(0.2), plain=True)
    m.b((1.8, 0.35, 0.35), (6.1, 7.7, -1.2), STONE_D, rot=RZ(0.2), plain=True)
    for d in (-0.7, 0, 0.7):
        m.b((0.25, 1.6, 0.25), (5.95 + d, 8.5 + d * 0.2, -1.2), STONE, rot=RZ(0.2), plain=True)


def hay_one(m):
    bale(m, 0, 0, 0)
    m.b((3.4, 0.4, 2.6), (3.6, 0.2, -2), HAY_D, rot=RY(0.5), plain=True)


def crate(m, x, z, color, yaw=0.0, y=0.0):
    r = RY(yaw)
    m.b((3.4, 2.4, 3.4), (x, y + 1.2, z), WOOD, rot=r)
    for d in (0.5, 1.9):
        m.b((3.6, 0.5, 3.6), (x, y + d, z), WOOD_D, rot=r, plain=True)
    for i, (dx, dz) in enumerate(((-0.8, -0.8), (0.8, -0.7), (-0.7, 0.8), (0.8, 0.8))):
        o = r.point((dx, 0, dz))
        m.b((1.4, 1.2, 1.4), (x + o[0], y + 2.7, z + o[2]), lt(color, 0.1 * (i % 2)), plain=True)


def crates(m):
    crate(m, -2.2, 0, RED, 0.1)
    crate(m, 2.2, 0.5, ORANGE, -0.15)
    crate(m, 0, 4.2, LEAF_L, 0.05)


def barrel(m, x=0, z=0, fill=BLUE):
    m.b((3, 3.8, 3), (x, 1.9, z), WOOD)
    m.b((3, 3.74, 3), (x, 1.87, z), lt(WOOD, 0.06), rot=RY(PI / 4))
    for y in (0.9, 2.9):
        m.b((3.2, 0.4, 3.2), (x, y, z), STONE_D, plain=True)
        m.b((3.2, 0.4, 3.2), (x, y, z), STONE_D, rot=RY(PI / 4), plain=True)
    m.b((2.3, 0.2, 2.3), (x, 3.85, z), fill, plain=True)


def barrels(m):
    barrel(m, -2, 0)
    barrel(m, 2, 0.6, (120, 80, 50))
    for x, z, c in ((1.3, 0.2, PINK), (2.6, 0.3, YELLOW), (2, 1.3, WHITE)):
        m.b((0.3, 1.2, 0.3), (x, 4.4, z), LEAF_D, plain=True)
        m.b((1.2, 0.7, 1.2), (x, 5 + 0.1 * x, z), c, plain=True)


def wheel(m, x, y, z, r, color=WOOD_D):
    """blocky wheel in the plane x = const"""
    for i in range(4):
        m.b((0.6, r * 2, r * 0.828), (x, y, z), color, rot=RX(i * PI / 4), plain=True)
    m.b((0.8, r * 1.2, r * 0.5), (x, y, z), WOOD_L, plain=True)
    m.b((0.8, r * 0.5, r * 1.2), (x, y, z), WOOD_L, plain=True)
    m.b((1.0, 0.9, 0.9), (x, y, z), YELLOW, plain=True)


def cart(m):
    m.b((7, 0.8, 10), (0, 3.2, 0), WOOD)
    for x in (-3.3, 3.3):
        m.b((0.6, 2.2, 10), (x, 4.6, 0), WOOD_L, plain=True)
        wheel(m, x * 1.28, 2.1, 1, 2.1)
    for z in (-4.8, 4.8):
        m.b((7, 2, 0.6), (0, 4.5, z), WOOD_D, plain=True)
    for x in (-1.6, 1.6):
        m.b((0.6, 0.6, 7), (x, 2.4, -7.6), WOOD_D, rot=RX(-0.24), plain=True)
    for x, y, z, s in ((-1.4, 4.7, -2.6, 2.6), (1.5, 4.7, -1.4, 2.4), (-1, 4.7, 1.2, 2.8), (1.6, 4.7, 2.6, 2.5), (0.2, 6.6, 0, 2.4)):
        m.b((s, s * 0.8, s), (x, y, z), ORANGE)
        m.b((s * 0.5, s * 0.86, s * 1.06), (x, y, z), lt(ORANGE, 0.15), plain=True)
        m.b((0.5, 0.7, 0.5), (x, y + s * 0.62, z), LEAF_D, plain=True)


def well(m):
    for i in range(4):
        m.b((8, 3.4, 3.3), (0, 1.7, 0), STONE if i % 2 else lt(STONE, 0.1), rot=RY(i * PI / 4))
    m.b((5.4, 0.2, 5.4), (0, 3.5, 0), BLUE, plain=True)
    for i in range(4):
        r = RY(i * PI / 2)
        o = r.point((0, 0, -3.4))
        m.b((6.6, 0.9, 1.3), (o[0], 3.8, o[2]), STONE_D, rot=r, plain=True)
    for x in (-3.6, 3.6):
        m.b((0.8, 7, 0.8), (x, 6.8, 0), WOOD_D, plain=True)
    m.b((8.2, 0.8, 0.9), (0, 9.2, 0), WOOD, plain=True)
    m.roof(10, 8, 3.4, 10.2, RED)
    m.b((0.2, 2.6, 0.2), (0, 8, 0), CREAM, plain=True)
    m.b((1.6, 1.6, 1.6), (0, 6.2, 0), WOOD_L, plain=True)


def trough(m, water=True):
    m.b((9, 0.6, 3), (0, 0.9, 0), WOOD_D)
    for z in (-1.4, 1.4):
        m.b((9.4, 1.8, 0.5), (0, 1.7, z), WOOD, plain=True)
    for x in (-4.5, 4.5):
        m.b((0.6, 2.6, 3.4), (x, 1.3, 0), WOOD_D, plain=True)
    m.b((8.4, 0.3, 2.4), (0, 1.9, 0), BLUE if water else HAY, plain=True)


def lantern(m, y=0.0):
    """glowing box with a roof, hangs or stands at height y"""
    m.b((1.8, 0.4, 1.8), (0, y + 0.2, 0), (66, 58, 72), plain=True)
    m.b((1.3, 1.7, 1.3), (0, y + 1.2, 0), GLOW, neon=True)
    for x in (-0.75, 0.75):
        for z in (-0.75, 0.75):
            m.b((0.25, 1.8, 0.25), (x, y + 1.2, z), (66, 58, 72), plain=True)
    m.b((2.2, 0.5, 2.2), (0, y + 2.3, 0), (66, 58, 72), plain=True)
    m.b((1.2, 0.5, 1.2), (0, y + 2.75, 0), (66, 58, 72), plain=True)


def lamp(m, color=LEAF):
    m.b((2.6, 1, 2.6), (0, 0.5, 0), STONE_D)
    m.b((1.2, 9, 1.2), (0, 5, 0), WOOD_D)
    m.b((1.5, 0.6, 1.5), (0, 7.4, 0), color, plain=True)
    m.b((3.2, 1.2, 3.2), (0, 1.5, 0), color, plain=True)
    for x, z, c in ((-1.1, -1.1, PINK), (1.1, -1, YELLOW), (0.9, 1.1, WHITE), (-1, 1, ORANGE)):
        m.b((0.9, 0.8, 0.9), (x, 2.4, z), c, plain=True)
    lantern(m, 9.5)


def bench(m):
    m.b((8, 0.6, 2.4), (0, 1.9, 0), WOOD, plain=True)
    m.b((8, 1.8, 0.5), (0, 3.6, 1.1), WOOD_L, rot=RX(0.12), plain=True)
    for x in (-3.2, 3.2):
        m.b((0.7, 1.7, 2.2), (x, 0.85, 0), WOOD_D, plain=True)
        m.b((0.6, 3, 0.5), (x, 3, 1.3), WOOD_D, plain=True)


def flower_bed(m, length=10, colors=(PINK, YELLOW, WHITE, VIOLET)):
    m.b((length, 1.3, 3.4), (0, 0.65, 0), WOOD)
    m.b((length - 0.8, 0.4, 2.6), (0, 1.3, 0), (112, 72, 46), plain=True)
    n = int(length // 2)
    for i in range(n):
        x = -length / 2 + 1 + i * (length - 2) / (n - 1)
        h = 1.2 + 0.5 * (i % 2)
        z = 0.5 if i % 2 else -0.5
        m.b((0.35, h, 0.35), (x, 1.4 + h / 2, z), LEAF_D, plain=True)
        m.b((1.4, 0.9, 1.4), (x, 1.6 + h, z), colors[i % len(colors)], plain=True)


def garden(m):
    """vegetable beds: cabbage, carrots, pumpkins"""
    for j, z in enumerate((-9, 0, 9)):
        m.b((20, 1, 5), (0, 0.5, z), WOOD_D)
        m.b((19, 0.5, 4), (0, 0.95, z), (120, 76, 48))
        for i in range(5):
            x = -7.6 + i * 3.8
            if j == 0:
                m.b((2.4, 1.6, 2.4), (x, 1.9, z), LEAF_L, plain=True)
                m.b((1.8, 1.8, 1.8), (x, 2.2, z), LEAF, rot=RY(PI / 4), plain=True)
            elif j == 1:
                m.b((1.1, 1.0, 1.1), (x, 1.5, z), ORANGE, plain=True)
                m.b((0.5, 1.8, 0.5), (x - 0.4, 2.7, z), LEAF, rot=RZ(0.3), plain=True)
                m.b((0.5, 1.8, 0.5), (x + 0.4, 2.7, z), LEAF_D, rot=RZ(-0.3), plain=True)
            else:
                m.b((2.5, 2, 2.5), (x, 2.1, z), ORANGE, plain=True)
                m.b((1.3, 2.2, 2.7), (x, 2.1, z), lt(ORANGE, 0.16), plain=True)
                m.b((0.5, 0.7, 0.5), (x, 3.4, z), LEAF_D, plain=True)


def water_tower(m):
    for x in (-4, 4):
        for z in (-4, 4):
            m.b((1.2, 17, 1.2), (x, 8.5, z), WOOD_D)
    for y in (5, 11):
        for s in (-4, 4):
            m.b((9, 0.8, 0.6), (0, y, s), WOOD, plain=True)
            m.b((0.6, 0.8, 9), (s, y, 0), WOOD, plain=True)
    m.b((12, 1, 12), (0, 17.4, 0), WOOD)
    for i in range(4):
        m.b((11, 9, 4.55), (0, 22.4, 0), BLUE if i % 2 else lt(BLUE, 0.08), rot=RY(i * PI / 4))
        for y in (19.4, 25.4):
            m.b((11.3, 0.7, 4.7), (0, y, 0), WHITE, rot=RY(i * PI / 4), plain=True)
    m.hip(13, 5, 26.9, RED)
    m.b((1, 1.6, 1), (0, 32, 0), YELLOW, plain=True)


def barn(m):
    """red barn 28 wide, 20 deep, front to -Z"""
    m.b((29, 1.4, 21), (0, 0.7, 0), STONE_D)
    m.b((28, 13, 20), (0, 7.9, 0), RED)
    # two-step roof: steep sides, flat top
    for s in (-1, 1):
        rot = RY(-s * PI / 2)
        m.b((20, 6, 5), (s * 11.5, 17.4, 0), RED, rot=rot, wedge=True, plain=True)
        m.b((20, 4, 9), (s * 4.5, 22.4, 0), RED, rot=rot, wedge=True, plain=True)
    m.b((18, 6, 20), (0, 17.4, 0), RED)
    ang1, ang2 = 0.8761, 0.4182                     # slopes of the two roof parts
    for s in (-1, 1):
        m.b((8.6, 1, 23), (s * 11.9, 17.7, 0), (96, 72, 92), rot=RZ(-s * ang1))
        m.b((10.6, 1, 23.2), (s * 4.6, 22.8, 0), (112, 86, 108), rot=RZ(-s * ang2))
    m.b((1.6, 1, 23.4), (0, 25, 0), (96, 72, 92), plain=True)
    # white trims and the big door
    for x in (-13.8, 13.8):
        m.b((1, 13, 1), (x, 7.9, -10), WHITE, plain=True)
    m.b((28.6, 1, 0.8), (0, 14.4, -10.1), WHITE, plain=True)
    m.b((13, 11, 0.6), (0, 6.9, -10.2), WHITE, plain=True)
    for s in (-1, 1):
        m.b((5.7, 9.8, 0.7), (s * 3.05, 6.6, -10.3), dk(RED, 0.16), plain=True)
        for k in (-1, 1):
            m.b((0.8, 10.6, 0.5), (s * 3.05, 6.6, -10.6), WHITE, rot=RZ(k * 0.52), plain=True)
        m.b((3.4, 3.4, 0.6), (s * 9.8, 8.6, -10.2), WHITE, plain=True)
        m.b((2.4, 2.4, 0.7), (s * 9.8, 8.6, -10.3), (120, 206, 250), plain=True)
    m.b((6, 5, 0.6), (0, 18, -10.2), WHITE, plain=True)
    m.b((4.6, 3.8, 0.7), (0, 18, -10.3), (74, 48, 44), plain=True)
    m.b((4, 1.8, 1.4), (0, 17.1, -10.7), HAY)
    # weather vane
    m.b((0.4, 4, 0.4), (0, 27, 0), STONE_D, plain=True)
    m.b((3.6, 0.5, 0.5), (0, 28, 0), YELLOW, plain=True)


def silo(m):
    for i in range(4):
        m.b((11, 24, 4.55), (0, 12, 0), WHITE if i % 2 else (232, 234, 240), rot=RY(i * PI / 4))
        for y in (4, 12, 20):
            m.b((11.4, 1, 4.75), (0, y, 0), RED, rot=RY(i * PI / 4), plain=True)
        m.b((9, 3, 3.73), (0, 25.4, 0), RED, rot=RY(i * PI / 4), plain=True)
        m.b((5.4, 2, 2.24), (0, 27.8, 0), lt(RED, 0.1), rot=RY(i * PI / 4), plain=True)
    m.b((1, 1.6, 1), (0, 29.4, 0), YELLOW, plain=True)


def flag_line(m, length, colors=(RED, YELLOW, BLUE, LEAF_L, PINK, ORANGE), sag=2.2):
    """string of flags along local X at y = 0, hanging in the middle"""
    n = max(4, int(length // 5))
    pts = [(-length / 2 + length * i / n, -sag * (1 - (2 * i / n - 1) ** 2)) for i in range(n + 1)]
    for i in range(n):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        L, a = math.hypot(x1 - x0, y1 - y0), math.atan2(y1 - y0, x1 - x0)
        m.b((L, 0.2, 0.2), ((x0 + x1) / 2, (y0 + y1) / 2, 0), WHITE, rot=RZ(a), plain=True)
        c = colors[i % len(colors)]
        m.b((2.4, 1.3, 0.25), ((x0 + x1) / 2, (y0 + y1) / 2 - 0.8, 0), c, rot=RZ(a), plain=True)
        m.b((1.2, 1.2, 0.25), ((x0 + x1) / 2, (y0 + y1) / 2 - 1.8, 0), c, rot=RZ(a), plain=True)
