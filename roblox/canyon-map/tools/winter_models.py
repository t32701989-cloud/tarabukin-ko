"""Winter things for the spawn: every function builds one model around the origin, front to -Z (see kit.M)."""
import math

import farm_models as F
from kit import PI, dk, lt
from rbx import RX, RY, RZ

SNOW, SNOW_D = (250, 252, 255), (222, 234, 250)
ICE, ICE_L = (150, 216, 250), (206, 240, 255)
FIR, FIR_L = (34, 124, 78), (54, 156, 96)
RED, GREEN, GOLD, BLUE, PINK, VIOLET = (228, 52, 58), (56, 184, 92), (255, 206, 72), (72, 160, 255), (255, 120, 176), (168, 108, 246)
BULBS = ((255, 84, 84), (255, 220, 96), (96, 220, 255), (124, 255, 140), (255, 140, 220))
COAL = (44, 42, 54)


def fir(m):
    """snowy fir: four tiers, a layer of snow on each"""
    m.pillar(0, 0, 2.6, 5, F.WOOD_D)
    for i, w in enumerate((12, 9.4, 6.8, 4)):
        y = 4.4 + i * 4
        m.b((w, 2.8, w), (0, y + 1.4, 0), lt(FIR, 0.06 * i))
        m.b((w - 1.0, 0.8, w - 1.0), (0, y + 3.1, 0), SNOW, plain=True)
        for s in (-1, 1):                                    # snow hangs over the edge
            m.b((w * 0.36, 1.2, 0.5), (s * w * 0.2, y + 2.4, -w / 2 - 0.1), SNOW, plain=True)
            m.b((0.5, 1.2, w * 0.36), (s * (w / 2 + 0.1), y + 2.4, -s * w * 0.2), SNOW, plain=True)
    m.b((2, 1.6, 2), (0, 20.6, 0), SNOW, plain=True)


def gift(m, x, z, w, h, color, ribbon, yaw=0.0, y=0.0):
    r = RY(yaw)
    m.b((w, h, w), (x, y + h / 2, z), color, rot=r, plain=True)
    m.b((w + 0.3, h * 0.24, w + 0.3), (x, y + h * 0.88 + 0.02, z), dk(color, 0.1), rot=r, plain=True)
    m.b((w * 0.22, h + 0.2, w + 0.44), (x, y + h / 2, z), ribbon, rot=r, plain=True)
    m.b((w + 0.44, h + 0.16, w * 0.22), (x, y + h / 2, z), ribbon, rot=r, plain=True)
    for s in (-1, 1):
        o = r.point((s * w * 0.2, 0, 0))
        m.b((w * 0.36, w * 0.2, w * 0.26), (x + o[0], y + h + w * 0.12, z + o[2]), lt(ribbon, 0.15), rot=r * RZ(s * 0.5), plain=True)


def gifts(m):
    gift(m, -2.4, 0, 3.6, 3, RED, GOLD, 0.15)
    gift(m, 2, -0.6, 3, 2.4, BLUE, SNOW, -0.25)
    gift(m, 0.4, 2.6, 3.2, 4, GREEN, RED, 0.4)
    gift(m, -2.2, 0, 2.2, 1.8, VIOLET, GOLD, 0.6, 3.0)


def christmas_tree(m):
    """the big tree: six tiers, garlands, balls, a glowing star, presents around"""
    m.b((9, 1.6, 9), (0, 0.8, 0), SNOW)
    m.b((7, 3, 7), (0, 2, 0), RED)
    m.b((7.4, 0.8, 7.4), (0, 3.4, 0), GOLD, plain=True)
    m.b((3.6, 5, 3.6), (0, 4.4, 0), F.WOOD_D)
    y = 5.6
    k = 0
    for i, w in enumerate((21, 18, 15, 11.8, 8.6, 5.4)):
        c = lt(FIR, 0.045 * i)
        m.b((w, 3, w), (0, y + 1.5, 0), c)
        m.b((w - 1.6, 2.4, w - 1.6), (0, y + 4.1, 0), lt(c, 0.07))
        m.b((w - 1.0, 0.6, w - 1.0), (0, y + 3.2, 0), SNOW, plain=True)
        n = max(2, int(w // 4))
        for side in range(4):
            r = RY(side * PI / 2)
            for j in range(n):
                t = (j + 0.5) / n * 2 - 1
                sag = 0.9 * (1 - t * t)
                o = r.point((t * (w / 2 - 0.6), 0, -w / 2 - 0.3))
                m.b((0.9, 0.9, 0.9), (o[0], y + 2.3 - sag, o[2]), BULBS[k % 5], neon=True)
                k += 1
                if j < n - 1 and (i + j + side) % 2 == 0:      # a ball hangs between two lights
                    o = r.point((((j + 1.0) / n * 2 - 1) * (w / 2 - 0.6), 0, -w / 2 - 0.47))
                    ball = (RED, GOLD, BLUE, PINK)[(i + side) % 4]
                    m.b((1.6, 1.6, 1.6), (o[0], y - 0.5, o[2]), ball, rot=r, plain=True)
                    m.b((0.6, 0.5, 0.6), (o[0], y + 0.5, o[2]), GOLD, rot=r, plain=True)
        y += 4.9
    for a in range(5):                                         # star
        r = RZ(a * 2 * PI / 5)
        o = r.point((0, 1.7, 0))
        m.b((1.5, 3.2, 1.0), (o[0], y + 3.2 + o[1], 0), (255, 226, 96), rot=r, neon=True)
        o = r.point((0, 2.9, 0))
        m.b((0.8, 2.2, 0.8), (o[0], y + 3.2 + o[1], 0), (255, 240, 160), rot=r, neon=True)
    m.b((2.2, 2.2, 1.3), (0, y + 3.2, 0), (255, 246, 190), rot=RZ(PI / 4), neon=True)
    m.b((0.8, 2, 0.8), (0, y + 0.6, 0), GOLD, plain=True)
    for i, (x, z, w, h, c, q) in enumerate(((-7.6, -7, 3.6, 3, RED, GOLD), (-3, -8.4, 3, 2.2, BLUE, SNOW), (2.4, -8, 3.8, 3.4, GOLD, RED), (7.4, -6.6, 3.2, 4, VIOLET, SNOW),
                                            (9, -1.6, 2.8, 2.4, GREEN, RED), (-9, -1.4, 3, 3.4, PINK, SNOW))):
        gift(m, x, z, w, h, c, q, 0.3 * (i % 3 - 1))


def snowman(m):
    m.b((7, 5, 6.6), (0, 2.4, 0), SNOW)
    m.b((5.4, 4.4, 5.2), (0, 6.8, 0), SNOW)
    m.b((4.4, 4, 4.2), (0, 10.8, 0), lt(SNOW, 0.3))
    for x in (-0.95, 0.95):
        m.b((0.7, 0.8, 0.3), (x, 11.5, -2.15), COAL, plain=True)
    m.b((0.7, 0.7, 2.2), (0, 10.6, -2.9), (255, 140, 48), plain=True)
    for i in range(5):
        m.b((0.42, 0.42, 0.3), (-1.2 + i * 0.6, 9.6 - 0.28 * (2 - abs(i - 2)), -2.14), COAL, plain=True)
    for y in (5.6, 7.2):
        m.b((0.7, 0.7, 0.3), (0, y, -2.7), COAL, plain=True)
    m.b((5.2, 1, 5), (0, 8.8, 0), RED, plain=True)             # scarf
    m.b((1.4, 3.4, 0.7), (1.5, 7.2, -2.8), RED, plain=True)
    m.b((1.5, 0.6, 0.8), (1.5, 6, -2.82), SNOW, plain=True)
    m.b((6, 0.6, 5.8), (0, 13, 0), COAL, plain=True)           # hat
    m.b((3.8, 3, 3.6), (0, 14.8, 0), COAL, plain=True)
    m.b((4, 0.8, 3.8), (0, 13.8, 0), RED, plain=True)
    for s in (-1, 1):                                          # arms
        m.b((4.4, 0.5, 0.5), (s * 4.4, 8, 0), F.WOOD_D, rot=RZ(s * 0.45), plain=True)
        m.b((1.4, 0.4, 0.4), (s * 6.2, 9.4, 0), F.WOOD_D, rot=RZ(s * 1.2), plain=True)


def candy_cane(m):
    m.b((3, 0.8, 3), (0, 0.4, 0), SNOW, plain=True)
    for i in range(6):
        m.b((1.3, 1.5, 1.3), (0, 1.4 + i * 1.5, 0), RED if i % 2 else SNOW, plain=True)
    for i in range(5):                                         # the hook
        a = PI * (i + 0.5) / 5
        m.b((1.3, 1.45, 1.3 + 0.08 * (i % 2)), (1.9 - math.cos(a) * 1.9, 9.8 + math.sin(a) * 1.9, 0), RED if i % 2 else SNOW, rot=RZ(-a), plain=True)
    m.b((1.8, 1.2, 1.7), (0, 6.9, -0.3), GREEN, plain=True)
    for s in (-1, 1):
        m.b((1.5, 1.3, 0.8), (s * 1.2, 7, -0.6), GREEN, rot=RZ(s * 0.4), plain=True)


def sleigh(m):
    for s in (-1, 1):                                          # runners
        m.b((0.6, 0.6, 13), (s * 2.8, 0.5, 0), GOLD, plain=True)
        m.b((0.6, 3, 0.6), (s * 2.8, 1.7, -6.3), GOLD, rot=RX(0.25), plain=True)
        for z in (-3, 3):
            m.b((0.5, 1.6, 0.5), (s * 2.8, 1.3, z), GOLD, plain=True)
        m.b((0.7, 3, 9.6), (s * 3.2, 3.8, 0.2), RED, plain=True)
        m.b((0.9, 0.6, 10), (s * 3.2, 5.5, 0.2), GOLD, plain=True)
    m.b((6, 0.8, 10), (0, 2.5, 0.2), dk(RED, 0.2))
    m.b((6.6, 3.4, 0.8), (0, 4, -4.6), RED, plain=True)
    m.b((6.6, 5.4, 0.8), (0, 5, 5), RED, plain=True)
    m.b((7, 0.7, 1.1), (0, 7.8, 5), GOLD, plain=True)
    gift(m, -1.3, 2.8, 2.8, 3, GREEN, GOLD, 0.1, 2.9)
    gift(m, 1.6, 2.4, 2.5, 4, BLUE, SNOW, -0.2, 2.9)
    gift(m, -1.4, -0.6, 2.6, 2.4, VIOLET, GOLD, 0.3, 2.9)
    gift(m, 1.3, -1.2, 2.8, 2.8, GOLD, RED, -0.1, 2.9)


def lamp(m):
    """street lamp with a wreath and snow"""
    m.b((3, 1.2, 3), (0, 0.6, 0), SNOW)
    m.b((1.2, 10.4, 1.2), (0, 5.8, 0), COAL)
    for i in range(3):
        m.b((1.4, 0.6, 1.4), (0, 3 + i * 1.6, 0), RED if i % 2 else SNOW, rot=RY(0.4 * i), plain=True)
    F.lantern(m, 11)
    m.b((2.4, 0.7, 2.4), (0, 14.3, 0), SNOW, plain=True)
    for i in range(8):
        a = i * PI / 4
        m.b((1.1, 1.1, 0.8 + 0.1 * (i % 2)), (math.cos(a) * 1.4, 8.9 + math.sin(a) * 1.4, -0.9), GREEN if i % 2 else dk(GREEN, 0.15), rot=RZ(a), plain=True)
    m.b((1.3, 0.8, 0.7), (0, 7.4, -1.2), RED, plain=True)


def drift(m):
    m.b((9, 1.6, 6), (0, 0.8, 0), SNOW)
    m.b((6, 1.3, 4.4), (-0.8, 2.2, 0.4), SNOW, plain=True)
    m.b((4, 1, 4), (4.4, 0.5, -1.2), SNOW_D, plain=True)
    m.b((3, 0.8, 2.6), (-1.2, 3.2, 0.6), lt(SNOW, 0.4), plain=True)


def mound(m):
    m.b((3.4, 0.8, 2.6), (0, 0.4, 0), SNOW, plain=True)
    m.b((1.8, 0.6, 1.6), (0.3, 1, 0.1), lt(SNOW, 0.4), plain=True)


def snow_rocks(m):
    F.rock_tall(m)
    m.b((3.0, 0.7, 2.6), (0.15, 4.7, 0), SNOW, rot=RY(0.5) * RZ(0.08), plain=True)
    m.b((2.3, 0.6, 2.5), (-2.2, 2.5, 0.8), SNOW, rot=RY(-0.2), plain=True)


def snow_bush(m):
    m.b((6, 3.4, 5), (0, 1.7, 0), FIR)
    m.b((5.2, 0.9, 4.2), (0, 3.7, 0), SNOW, plain=True)
    m.b((3.4, 1.4, 3), (0.5, 4.6, 0.2), FIR_L)
    m.b((3, 0.6, 2.6), (0.5, 5.5, 0.2), SNOW, plain=True)
    for x, y, z in ((-1.8, 2, -2.6), (0.6, 1.2, -2.6), (2, 2.4, -2.6), (3.1, 1.6, 0.4)):
        m.b((0.8, 0.8, 0.8), (x, y, z), RED, plain=True)


def ice_crystals(m):
    for x, z, w, h, a, b in ((0, 0, 2.6, 10, 0.05, 0.0), (-2.4, 0.6, 1.9, 6.6, 0.32, 0.1), (2.4, -0.2, 2.0, 7.4, -0.28, -0.1), (0.8, -2.2, 1.5, 4.4, -0.1, -0.35)):
        m.b((w, h, w), (x, h / 2 - 0.4, z), (130, 214, 255), rot=RZ(a) * RX(b), neon=True)
        m.b((w * 0.5, h + 0.9, w * 0.5), (x, h / 2 - 0.4, z), ICE_L, rot=RZ(a) * RX(b), neon=True)
    m.b((7.4, 1.4, 5.8), (0, 0.6, 0), SNOW, rot=RY(0.3))


def rink(m):
    """frozen pond, 46 x 26, a low snow border with two passages"""
    m.b((46, 0.3, 26), (0, 0.1, 0), ICE, name="Ice", plain=True)
    for x, z, w, a in ((-12, -4, 14, 0.5), (-8, 3, 9, 0.5), (9, -5, 12, 0.5), (13, 4, 16, 0.5), (2, 6, 7, 0.5)):
        m.b((w, 0.1, 0.8), (x, 0.24, z), ICE_L, rot=RY(a), name="Shine", plain=True)
    for s in (-1, 1):
        for i in range(8):
            if i in (3, 4):
                continue
            m.b((5.6, 1.5 + 0.4 * (i % 2), 2.4), (-20.4 + i * 5.83, 0.7, s * 13.4), SNOW, plain=True)
        for i in range(4):
            m.b((2.4, 1.6 + 0.4 * (i % 2), 6.4), (s * 23.6, 0.7, -9.6 + i * 6.4), SNOW, plain=True)


def light_string(m, length, sag=2.0):
    """coloured lamps on a wire along local X"""
    n = max(4, int(length // 4))
    pts = [(-length / 2 + length * i / n, -sag * (1 - (2 * i / n - 1) ** 2)) for i in range(n + 1)]
    for i in range(n):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        m.b((math.hypot(x1 - x0, y1 - y0), 0.2, 0.2), ((x0 + x1) / 2, (y0 + y1) / 2, 0), COAL, rot=RZ(math.atan2(y1 - y0, x1 - x0)), plain=True)
        m.b((0.9, 1.1, 0.9), ((x0 + x1) / 2, (y0 + y1) / 2 - 0.6, 0), BULBS[i % 5], neon=True)
