"""Decorations of worlds 6-10."""
import math
from kit import PI, lerp, dk, lt
from rbx import RX, RY, RZ

WOOD_D = (112, 76, 44)


# ============================================================ 6. SNOW VALLEY
class Snow:
    ICE = (170, 220, 246)
    SNOW = (248, 252, 255)
    PINE = (46, 120, 86)

    @staticmethod
    def pine(m, x, z, h, s=1.0, y=0):
        m.pillar(x, z, 2 * s, 3 * s, (100, 70, 50), y=y)
        tiers = 4
        for i in range(tiers):
            w = (12 - i * 2.6) * s
            ty = y + (3 + i * h / tiers * 0.8) * s
            m.b((w, 3.4 * s, w), (x, ty + 1.7 * s, z), lerp(Snow.PINE, (70, 150, 110), i / tiers))
            m.b((w * 0.82, 0.8 * s, w * 0.82), (x, ty + 3.8 * s, z), Snow.SNOW)
        m.b((1.6 * s, 2 * s, 1.6 * s), (x, y + (3 + h * 0.8) * s + 2 * s, z), Snow.SNOW)

    @staticmethod
    def gate(m):
        # ice arch of translucent blocks with snow caps and icicles
        for sd in (-1, 1):
            m.stack([(7, 8, 7), (6, 8, 6), (5, 8, 5)], 0, Snow.ICE, x=sd * 36, shade_step=0.06)
            m.b((6, 1.4, 6), (sd * 36, 24.7, 0), Snow.SNOW)
        m.arch(36, 24, 4, 5, Snow.ICE, n=13)
        for i in range(-3, 4):
            x = i * 8
            h = 3 + abs(i) % 2 * 2
            y_in = 24 + math.sqrt(34 ** 2 - x ** 2)     # underside of the arch
            m.b((1.2, h, 1.2), (x, y_in - h / 2 + 0.6, 0), lt(Snow.ICE, 0.3))
        m.b((26, 6, 1.2), (0, 64, 0), Snow.SNOW)
        m.b((24, 4, 1.4), (0, 64, 0), (90, 160, 220))

    @staticmethod
    def landmark(m):
        # ice castle: keep, four towers with blue cones, crenellations
        I = Snow.ICE
        m.b((30, 18, 26), (0, 9, 0), lt(I, 0.1))
        for x in range(-13, 14, 4):
            m.b((2, 2, 2), (x, 19, -12), lt(I, 0.3))
            m.b((2, 2, 2), (x, 19, 12), lt(I, 0.3))
        m.b((14, 14, 14), (0, 25, 0), I)
        m.hip(16, 10, 32, (70, 130, 210))
        for x in (-16, 16):
            for z in (-13, 13):
                m.pillar(x, z, 7, 26, lt(I, 0.05))
                m.b((8, 1.4, 8), (x, 26.7, z), Snow.SNOW)
                m.hip(8, 8, 27.4, (90, 150, 230), x=x, z=z)
        m.b((8, 10, 1), (0, 5, -13.2), (60, 100, 160))
        m.arch(4, 10, 1.4, 1.4, Snow.SNOW, n=5, z=-13.4)
        for x in (-8, 8):
            m.b((3, 5, 1), (x, 11, -13.2), (255, 240, 170))

    @staticmethod
    def building(m):
        # igloo: stepped dome of snow blocks with an entrance tunnel
        S = Snow.SNOW
        m.stack([(18, 4, 18), (16, 4, 16), (13, 3, 13), (9, 3, 9), (5, 2, 5)], 0, S, shade_step=-0.02)
        m.b((6, 6, 6), (0, 3, -10), S)
        m.b((4, 4.6, 1), (0, 2.3, -13.1), (60, 90, 130))
        for y in (4, 8, 11):
            m.b((18.4 - y, 0.3, 0.4), (0, y, -9.3 + y * 0.35), dk(S, 0.08), plain=True)

    @staticmethod
    def tree(m):
        Snow.pine(m, 0, 0, 14)

    @staticmethod
    def ledge(m):
        # snowman with a scarf, hat and carrot nose
        S = Snow.SNOW
        m.b((7, 6, 7), (0, 3, 0), S)
        m.b((5.4, 5, 5.4), (0, 8.5, 0), S)
        m.b((4, 4, 4), (0, 13, 0), S)
        m.b((5.8, 1.2, 5.8), (0, 11, 0), (220, 60, 60))
        m.b((1.4, 4, 1), (2, 8.6, -2.9), (220, 60, 60))
        m.b((0.8, 0.8, 2.4), (0, 13, -3), (250, 140, 40), plain=True)
        for x in (-0.9, 0.9):
            m.b((0.6, 0.6, 0.4), (x, 14, -2.1), (30, 30, 40), plain=True)
        m.b((4.6, 0.6, 4.6), (0, 15.3, 0), (40, 40, 50), plain=True)
        m.b((3, 2.6, 3), (0, 16.9, 0), (40, 40, 50))
        for sd in (-1, 1):
            m.b((4, 0.5, 0.5), (sd * 4.4, 9.4, 0), WOOD_D, rot=RZ(sd * 0.5), plain=True)

    @staticmethod
    def edge(m):
        # ice spike cluster
        I = Snow.ICE
        m.b((2.4, 8, 2.4), (0, 4, 0), I, rot=RZ(0.08))
        m.b((1.8, 5, 1.8), (1.8, 2.5, 1), lt(I, 0.2), rot=RZ(-0.3))
        m.b((1.6, 4, 1.6), (-1.6, 2, -0.6), lt(I, 0.1), rot=RX(0.3))
        m.b((5, 1, 4), (0, 0.5, 0), Snow.SNOW)

    @staticmethod
    def small(m):
        # snowdrift with a tiny pine
        m.b((8, 2, 5), (0, 1, 0), Snow.SNOW)
        m.b((5, 1.4, 3), (1, 2.6, 0), Snow.SNOW)
        Snow.pine(m, -2.5, 0, 6, s=0.4, y=1.6)


# ============================================================ 7. DESERT OASIS
class Desert:
    SAND = (232, 196, 128)
    STONE = (214, 170, 110)

    @staticmethod
    def gate(m):
        # sandstone obelisks with gold tips joined by a carved lintel
        S = Desert.STONE
        for sd in (-1, 1):
            m.b((8, 3, 8), (sd * 36, 1.5, 0), dk(S, 0.08))
            m.b((5, 26, 5), (sd * 36, 16, 0), S)
            m.hip(5, 4, 29, (240, 196, 70), x=sd * 36)
            for y in (8, 14, 20):
                m.b((5.4, 1, 1.4), (sd * 36, y, -2.4), (90, 150, 190))
        m.b((80, 4, 5), (0, 24, 0), S)
        m.b((80, 1.2, 5.6), (0, 21.6, 0), dk(S, 0.12))
        m.b((10, 6, 1.4), (0, 24, -2.8), (240, 196, 70))
        m.b((4, 4, 1.6), (0, 24, -3), (60, 140, 200))

    @staticmethod
    def landmark(m):
        # stepped pyramid with gold cap and entrance
        S = Desert.SAND
        y = m.stack([(46, 6, 46), (38, 6, 38), (30, 6, 30), (22, 6, 22), (14, 6, 14)], 0, S, shade_step=0.025)
        m.hip(8, 6, y, (250, 206, 70))
        m.b((8, 10, 1), (0, 5, -23.2), (80, 60, 40))
        m.b((10, 1.4, 1.6), (0, 10.4, -23.4), dk(S, 0.15))
        for x in (-12, 12):
            m.b((4, 7, 4), (x, 3.5, -27), dk(S, 0.1))
            m.b((3, 2, 6), (x, 8, -27.5), dk(S, 0.1))

    @staticmethod
    def building(m):
        # adobe house: flat roof, protruding beams, awning
        A = (218, 160, 110)
        m.b((20, 12, 16), (0, 6, 0), A)
        m.b((12, 6, 10), (3, 15, 2), lt(A, 0.06))
        m.b((21, 1, 17), (0, 12.5, 0), dk(A, 0.08))
        for x in range(-8, 9, 4):
            m.b((0.8, 0.8, 3), (x, 10.6, -9), WOOD_D, plain=True)
        m.b((4, 7, 1), (-5, 3.5, -8.2), (120, 80, 50))
        m.b((8, 0.6, 4), (-5, 7.8, -10), (220, 70, 60), rot=RX(-0.2))
        m.b((3, 3, 1), (5, 7, -8.2), (60, 50, 40))
        m.b((3, 3, 1), (3, 15, -3.2), (60, 50, 40))

    @staticmethod
    def tree(m):
        # saguaro cactus with two arms, or a date palm (alternating size via k)
        C = (86, 160, 80)
        m.b((3.6, 16, 3.6), (0, 8, 0), C)
        m.b((2.6, 1.4, 2.6), (0, 16.7, 0), lt(C, 0.1))
        m.b((4, 2.6, 2.6), (-3.4, 6, 0), C)
        m.b((2.6, 6, 2.6), (-4.6, 10, 0), C)
        m.b((4, 2.6, 2.6), (3.4, 9, 0), C)
        m.b((2.6, 5, 2.6), (4.6, 12.5, 0), C)
        m.b((1.4, 1.4, 1.4), (0, 17.8, 0), (255, 120, 160), plain=True)

    @staticmethod
    def ledge(m):
        # clay pots
        P = (200, 110, 70)
        m.b((4, 4, 4), (-3, 2, 0), P)
        m.b((2.6, 1.6, 2.6), (-3, 4.8, 0), dk(P, 0.1))
        m.b((5, 6, 5), (2, 3, 0.6), lt(P, 0.05))
        m.b((3.4, 1.8, 3.4), (2, 6.9, 0.6), dk(P, 0.1))
        m.b((5.2, 0.8, 5.2), (2, 3, 0.6), (240, 220, 180))
        m.b((3, 2.6, 3), (5.6, 1.3, -1), P)

    @staticmethod
    def edge(m):
        # rock arch
        R = (196, 130, 90)
        m.b((3, 6, 3), (-3, 3, 0), R)
        m.b((3, 6, 3), (3, 3, 0), dk(R, 0.06))
        m.b((9, 2.4, 3.4), (0, 7, 0), lt(R, 0.05))

    @staticmethod
    def small(m):
        # skull and bones on sand
        B = (240, 232, 214)
        m.b((6, 0.8, 4), (0, 0.4, 0), Desert.SAND)
        m.b((2.4, 2, 2.4), (-1, 1.8, 0), B)
        m.b((0.6, 0.6, 0.3), (-1.6, 2, -1.3), (40, 30, 30), plain=True)
        m.b((0.6, 0.6, 0.3), (-0.4, 2, -1.3), (40, 30, 30), plain=True)
        m.b((4, 0.6, 0.6), (1.6, 1.1, 1), B, rot=RY(0.6), plain=True)


# ============================================================ 8. LOST JUNGLE
class Jungle:
    STONE = (130, 140, 120)
    MOSS = (80, 150, 60)
    LEAF = (50, 150, 70)

    @staticmethod
    def gate(m):
        # temple gate: stone posts with carved faces, vines and a stone head on top
        S = Jungle.STONE
        for sd in (-1, 1):
            m.b((7, 28, 7), (sd * 36, 14, 0), S)
            m.b((8, 2, 8), (sd * 36, 29, 0), dk(S, 0.1))
            m.b((5, 4, 1), (sd * 36, 20, -3.8), dk(S, 0.2))
            m.b((1.4, 1.4, 0.6), (sd * 36 - 1.3, 21, -4.4), (240, 200, 60), neon=False, plain=True)
            m.b((1.4, 1.4, 0.6), (sd * 36 + 1.3, 21, -4.4), (240, 200, 60), plain=True)
            for i in range(3):
                m.b((0.8, 10 - i * 2, 0.8), (sd * 36 - 2 + i * 2, 24 - (10 - i * 2) / 2, -3.8), Jungle.MOSS, plain=True)
        m.b((84, 5, 7), (0, 32.5, 0), S)
        m.b((84, 1.4, 7.6), (0, 35.7, 0), Jungle.MOSS)
        m.b((12, 10, 8), (0, 41, 0), lt(S, 0.05))
        m.b((8, 2, 1), (0, 39, -4.2), dk(S, 0.3))
        for x in (-2.4, 2.4):
            m.b((2, 2, 1), (x, 43, -4.2), (90, 220, 120), neon=True)

    @staticmethod
    def landmark(m):
        # stepped ziggurat with a staircase and a shrine on top
        S = Jungle.STONE
        y = m.stack([(44, 7, 44), (36, 7, 36), (28, 7, 28), (20, 7, 20)], 0, S, shade_step=0.04)
        for i in range(14):
            m.b((10, 2, 2), (0, 1 + i * 2, -22 + i * 1.0), dk(S, 0.1))
        m.b((14, 8, 14), (0, y + 4, 0), lt(S, 0.1))
        m.roof(16, 16, 5, y + 8, (60, 120, 60))
        m.b((5, 6, 1), (0, y + 3, -7.2), (40, 40, 40))
        for (x, z) in ((-20, -20), (20, -20), (-20, 20), (20, 20), (-14, -14), (14, 14)):
            m.b((6, 1, 6), (x * 0.9, 7.4 + (abs(x) < 16) * 7, z * 0.9), Jungle.MOSS)

    @staticmethod
    def building(m):
        # treehouse on a big trunk with a ladder
        m.b((5, 18, 5), (0, 9, 0), (110, 76, 50))
        m.b((16, 1.4, 16), (0, 14, 0), (150, 104, 62))
        m.b((12, 8, 12), (0, 19, 0), (170, 120, 70))
        m.roof(15, 15, 6, 23, (70, 150, 60))
        m.b((4, 5, 1), (0, 17, -6.2), (90, 60, 40))
        m.b((14, 6, 14), (0, 30, 2), Jungle.LEAF)
        for i in range(6):
            m.b((3, 0.5, 0.5), (0, 2 + i * 2, -8), (120, 80, 50), plain=True)
        for x in (-1.5, 1.5):
            m.b((0.5, 13, 0.5), (x, 6.5, -8), (120, 80, 50), plain=True)

    @staticmethod
    def tree(m):
        # kapok: buttress roots, tall trunk, broad flat crown with vines
        T_ = (120, 90, 60)
        m.b((3.4, 20, 3.4), (0, 10, 0), T_)
        for i in range(4):
            r = RY(i * PI / 2 + PI / 4)
            off = r.point((0, 0, -2.6))
            m.b((1.4, 4, 3), (off[0], 2, off[2]), T_, rot=r, wedge=True)
        L = Jungle.LEAF
        m.b((20, 4, 18), (0, 21, 0), L)
        m.b((14, 3, 12), (2, 24.5, -1), lt(L, 0.1))
        for x in (-8, -3, 5, 9):
            m.b((0.6, 8, 0.6), (x, 15, -6), (70, 140, 60), plain=True)

    @staticmethod
    def ledge(m):
        # carved totem
        cols = ((180, 70, 60), (230, 180, 60), (70, 140, 180))
        for i, c in enumerate(cols):
            m.b((4, 4, 4), (0, 2 + i * 4, 0), c)
            m.b((2.6, 0.8, 0.4), (0, 2.6 + i * 4, -2.1), (30, 30, 30), plain=True)
        m.b((9, 1.4, 2), (0, 11, 0), (230, 180, 60))
        m.b((2, 2, 2), (0, 13, 0), (180, 70, 60))

    @staticmethod
    def edge(m):
        # big-leaf plant
        m.spokes(6, 3.8, 2.2, 0.4, 2, (60, 170, 70), tilt=0.45)
        m.spokes(3, 2.8, 1.8, 0.4, 3.2, (90, 200, 90), tilt=0.7, start=0.5)
        m.b((1, 2, 1), (0, 1, 0), (70, 120, 50), plain=True)

    @staticmethod
    def small(m):
        # mossy stone
        m.b((5, 3, 4), (0, 1.5, 0), Jungle.STONE)
        m.b((5.2, 0.8, 4.2), (0, 3.2, 0), Jungle.MOSS)
        m.b((2.4, 2, 2.4), (3, 1, 1), dk(Jungle.STONE, 0.1))


# ============================================================ 9. CANDY LAND
class Candy:
    PINK = (255, 150, 200)
    MINT = (140, 230, 200)

    @staticmethod
    def lolly(m, x, z, h, r, c1, c2, y=0):
        m.b((0.8, h, 0.8), (x, y + h / 2, z), (250, 250, 250), plain=True)
        m.b((r * 2, r * 2, 1.4), (x, y + h + r, z), c1)
        m.b((r * 1.3, r * 1.3, 1.6), (x, y + h + r, z), c2, rot=RZ(PI / 4))
        m.b((r * 0.6, r * 0.6, 1.8), (x, y + h + r, z), c1)

    @staticmethod
    def gate(m):
        for sd in (-1, 1):
            Candy.lolly(m, sd * 36, 0, 22, 6, (255, 90, 150), (255, 240, 120))
            m.b((7, 2.4, 7), (sd * 36, 1.2, 0), Candy.MINT)
        m.b((62, 3, 3), (0, 30, 0), (250, 250, 250))
        for i in range(-7, 8):
            m.b((3, 3.2, 3.2), (i * 4, 30, 0), (255, 90, 150) if i % 2 else (250, 250, 250))
        for x in (-20, -10, 0, 10, 20):
            m.b((3, 3, 3), (x, 33, 0), [(255, 120, 120), (120, 200, 255), (255, 220, 100), (180, 120, 255), (120, 230, 150)][(x // 10 + 2) % 5])
        m.b((24, 6, 1.2), (0, 38, 0), (120, 70, 50))
        m.b((22, 4, 1.4), (0, 38, 0), Candy.PINK)

    @staticmethod
    def landmark(m):
        # gingerbread house: frosting trim, candy door, gumdrops on the roof
        G = (190, 120, 70)
        W = (255, 252, 248)
        m.b((30, 18, 24), (0, 9, 0), G)
        m.roof(34, 30, 14, 18, (120, 70, 50))
        m.b((34, 1.4, 1.4), (0, 18.4, -12.6), W)
        m.b((34, 1.4, 1.4), (0, 18.4, 12.6), W)
        for x in (-15, 15):
            m.b((1.4, 18, 1.4), (x, 9, -12.2), W)
        m.b((7, 11, 1), (0, 5.5, -12.3), (255, 100, 130))
        m.b((1.4, 11, 1.2), (0, 5.5, -12.5), W)
        for x in (-9, 9):
            m.b((6, 6, 1), (x, 11, -12.3), (255, 240, 120))
            m.b((7, 1, 1.4), (x, 8, -12.4), W)
        for i, x in enumerate((-12, -6, 0, 6, 12)):
            m.b((3, 2.6, 3), (x, 30 - abs(x) * 0.6, -6 + abs(x) * 0.15), [(255, 90, 120), (120, 200, 255), (255, 220, 100), (140, 230, 160), (200, 130, 255)][i])
        m.b((4, 10, 4), (10, 30, 6), (255, 90, 150))
        m.b((5, 1.6, 5), (10, 35.8, 6), W)

    @staticmethod
    def building(m):
        # cupcake tower: wrapper, three frosting tiers and a cherry
        m.b((16, 10, 16), (0, 5, 0), (255, 170, 200))
        for i in range(8):
            r = RY(i * PI / 4)
            off = r.point((0, 0, -8.1))
            m.b((2, 10, 0.4), (off[0], 5, off[2]), (255, 210, 225), rot=r, plain=True)
        y = m.stack([(18, 4, 18), (14, 4, 14), (10, 4, 10), (6, 3, 6)], 10, (250, 245, 255), shade_step=-0.0)
        for i, (x, z) in enumerate(((-6, -9.1), (2, -9.1), (6, -7.1), (-4, -7.1))):
            m.b((1.4, 0.6, 0.6), (x, 13 + i % 2 * 3, z + (i // 2) * 2), [(255, 90, 120), (120, 200, 255)][i % 2], plain=True)
        m.b((3.4, 3.4, 3.4), (0, y + 1.7, 0), (230, 30, 60))
        m.b((4, 6, 1), (0, 3, -8.2), (140, 80, 60))

    @staticmethod
    def tree(m):
        # lollipop tree: cotton-candy crown on a candy stick
        m.b((1.6, 12, 1.6), (0, 6, 0), (250, 250, 250))
        for y in (2, 5, 8, 11):
            m.b((1.8, 0.8, 1.8), (0, y, 0), (255, 90, 150), rot=RY(PI / 4), plain=True)
        m.b((12, 8, 12), (0, 15, 0), Candy.PINK)
        m.b((8, 4, 8), (1, 20, -1), lt(Candy.PINK, 0.25))
        m.b((5, 3, 5), (-4, 12, 3), (200, 160, 255))

    @staticmethod
    def ledge(m):
        # gumdrop trio
        for (x, z, c) in ((-3.5, 0, (255, 90, 120)), (0, 1, (120, 220, 140)), (3.5, -0.5, (255, 210, 90))):
            m.b((3.6, 2.6, 3.6), (x, 1.3, z), c)
            m.b((2.4, 1.4, 2.4), (x, 3.3, z), lt(c, 0.12))
            m.b((1.2, 0.8, 1.2), (x, 4.4, z), lt(c, 0.25), plain=True)

    @staticmethod
    def edge(m):
        # wrapped candy
        c = (120, 180, 255)
        m.b((4, 3, 3), (0, 1.5, 0), c)
        for sd in (-1, 1):
            m.b((2, 3.4, 1), (sd * 3, 1.7, 0), lt(c, 0.25), rot=RZ(sd * 0.3))
        m.b((4.2, 0.6, 3.2), (0, 1.5, 0), (255, 255, 255), plain=True)

    @staticmethod
    def small(m):
        # ice cream cone
        m.b((2.4, 4, 2.4), (0, 2, 0), (220, 170, 100), rot=RY(PI / 4))
        m.b((3.6, 2.4, 3.6), (0, 5, 0), (255, 220, 230))
        m.b((2.6, 1.8, 2.6), (0, 7, 0), (150, 100, 70))
        m.b((1, 1, 1), (0, 8.3, 0), (230, 30, 60), plain=True)


# ============================================================ 10. VOLCANO LANDS
class Volcano:
    ROCK = (60, 52, 56)
    LAVA = (255, 110, 30)

    @staticmethod
    def gate(m):
        # obsidian gate with neon lava cracks and horn spikes
        R = Volcano.ROCK
        for sd in (-1, 1):
            m.b((8, 30, 8), (sd * 36, 15, 0), R)
            m.b((1, 26, 0.6), (sd * 36 + 1, 15, -4.2), Volcano.LAVA, neon=True)
            m.b((0.8, 10, 0.6), (sd * 36 - 1.6, 10, -4.2), Volcano.LAVA, neon=True, rot=RZ(0.4))
            m.b((3, 10, 3), (sd * 38, 34, 0), dk(R, 0.2), rot=RZ(sd * -0.35))
        m.b((84, 6, 8), (0, 30, 0), R)
        m.b((84, 1, 0.6), (0, 29, -4.2), Volcano.LAVA, neon=True)
        m.b((10, 10, 3), (0, 38, 0), dk(R, 0.1), rot=RZ(PI / 4))
        m.b((4, 4, 3.4), (0, 38, 0), Volcano.LAVA, neon=True, rot=RZ(PI / 4))

    @staticmethod
    def landmark(m):
        # erupting volcano: stacked cone, glowing crater, lava streams
        R = Volcano.ROCK
        y = m.stack([(50, 8, 50), (42, 8, 42), (34, 8, 34), (26, 8, 26), (20, 6, 20)], 0, (90, 70, 66), shade_step=-0.06)
        m.b((12, 1, 12), (0, y + 0.2, 0), Volcano.LAVA, neon=True)
        for i in range(4):
            r = RY(i * PI / 2 + 0.3)
            for j in range(4):
                off = r.point((0, 0, -(9 + j * 4)))
                m.b((3, 0.8, 4.6), (off[0], y - 1 - j * 8 + 0.2, off[2]), Volcano.LAVA, neon=True, rot=r)
        for (x, z, h) in ((-6, 3, 6), (5, -4, 9), (2, 6, 5)):
            m.b((3, h, 3), (x, y + h / 2, z), (110, 100, 100), rot=RZ(0.2))

    @staticmethod
    def building(m):
        # dwarf forge: stone hall, big chimney, glowing furnace and anvil
        S = (110, 100, 104)
        m.b((22, 12, 16), (0, 6, 0), S)
        m.roof(24, 18, 6, 12, (70, 60, 64))
        m.b((6, 22, 6), (8, 11, 5), dk(S, 0.1))
        m.b((7, 1.4, 7), (8, 22.7, 5), Volcano.LAVA, neon=True)
        m.b((10, 7, 1), (-3, 3.5, -8.2), (40, 30, 30))
        m.b((8, 5, 1.2), (-3, 3, -8.3), Volcano.LAVA, neon=True)
        m.b((4, 2.6, 2.4), (6, 1.3, -11), (60, 60, 66))
        m.b((5, 1.2, 2.4), (6, 3.2, -11), (80, 80, 90))

    @staticmethod
    def tree(m):
        # charred tree with ember tips
        C = (40, 34, 34)
        m.b((2.6, 14, 2.6), (0, 7, 0), C)
        for (a, h, l) in ((0.0, 9, 7), (2.1, 12, 6), (4.2, 7, 5)):
            r = RY(a) * RZ(0.9)
            off = r.point((0, l / 2, 0))
            m.b((1.4, l, 1.4), (off[0], h + off[1], off[2]), C, rot=r)
            tip = r.point((0, l, 0))
            m.b((1, 1, 1), (tip[0], h + tip[1], tip[2]), Volcano.LAVA, neon=True, plain=True)
        m.b((1.4, 1.4, 1.4), (0, 14.4, 0), Volcano.LAVA, neon=True)

    @staticmethod
    def ledge(m):
        # lava pool with a rock rim
        R = Volcano.ROCK
        m.b((10, 1.4, 8), (0, 0.7, 0), R)
        m.b((7, 0.4, 5), (0, 1.5, 0), Volcano.LAVA, neon=True)
        m.b((3, 2.4, 2.4), (4.5, 1.2, 3), dk(R, 0.1))
        m.b((2.4, 3, 2), (-4.5, 1.5, -2.4), lt(R, 0.1))

    @staticmethod
    def edge(m):
        # obsidian spike
        m.b((2.6, 9, 2.6), (0, 4.5, 0), (30, 24, 40), rot=RZ(0.1))
        m.b((1.8, 6, 1.8), (1.6, 3, 0.6), (50, 40, 60), rot=RZ(-0.35))
        m.b((0.4, 6, 0.4), (0.2, 4.6, -1.4), (180, 120, 255), neon=True, rot=RZ(0.1))

    @staticmethod
    def small(m):
        # magma rock with glowing cracks
        m.b((4, 3, 4), (0, 1.5, 0), Volcano.ROCK)
        m.b((4.2, 0.4, 0.6), (0, 2, -1.8), Volcano.LAVA, neon=True, rot=RZ(0.3))
        m.b((0.6, 0.4, 4.2), (1.8, 1.4, 0), Volcano.LAVA, neon=True)


THEMES_B = [Snow, Desert, Jungle, Candy, Volcano]
