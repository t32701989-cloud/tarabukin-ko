"""Decorations of worlds 1-5. Every world: gate, landmark, building, tree, ledge, edge, small."""
from kit import PI, lerp, dk, lt
from rbx import RX, RY, RZ

WOOD = (150, 104, 62)
WOOD_D = (112, 76, 44)
WHITE = (246, 246, 240)
STONE = (168, 170, 176)


# ============================================================ 1. SUNNY MEADOW
class Meadow:
    LEAF = (64, 158, 58)

    @staticmethod
    def gate(m):
        # wooden archway with flower boxes on the beam
        for sd in (-1, 1):
            m.pillar(sd * 36, 0, 4, 28, WOOD_D)
            m.pillar(sd * 36, 0, 6, 2, WOOD, y=0)
            m.b((8, 3, 6), (sd * 36, 29.5, 0), WOOD)
        m.b((80, 4, 4), (0, 31, 0), WOOD)
        m.b((68, 2, 2), (0, 27, 0), WOOD_D)
        for i in range(-3, 4):
            m.b((6, 2, 3), (i * 10, 34, 0), (186, 112, 70))
            for j, c in enumerate(((255, 96, 120), (255, 214, 70), (255, 255, 255))):
                m.b((1.4, 1.4, 1.4), (i * 10 - 2 + j * 2, 35.8, 0), c, plain=True)
        m.b((26, 6, 1), (0, 39, 0), (255, 220, 120))
        m.b((24, 4, 1.2), (0, 39, 0), (126, 200, 80))

    @staticmethod
    def landmark(m):
        # windmill: tapered tower, cap roof, four sails
        y = m.stack([(22, 10, 22), (18, 10, 18), (15, 10, 15), (12, 8, 12)], 0, (236, 226, 204), shade_step=0.03)
        for i in range(4):
            m.b((23 - i * 3.6, 1, 23 - i * 3.6), (0, 10 * (i + 1) if i < 3 else 38, 0), (170, 70, 60))
        m.roof(14, 14, 7, y, (190, 70, 60))
        m.b((4, 6, 1), (0, 3, -11.2), WOOD_D)
        for wy in (14, 24):
            m.b((3, 3, 1), (0, wy, -9.4 + (wy - 14) * 0.18), (120, 190, 240), glass=True)
        hub_y = y - 2
        m.b((3, 3, 4), (0, hub_y, -8), WOOD_D)
        for i in range(4):
            a = PI / 4 + i * PI / 2
            r = RZ(a)
            off = r.point((0, 11, 0))
            m.b((5, 20, 0.8), (off[0], hub_y + off[1], -10.4), (250, 244, 228), rot=r)
            m.b((1.2, 22, 1.2), (off[0], hub_y + off[1], -10), WOOD_D, rot=r)

    @staticmethod
    def building(m):
        # cottage: white walls, timber frame, gable roof, chimney, flower boxes
        m.b((20, 12, 16), (0, 6, 0), WHITE)
        for x in (-10, 10):
            m.b((1.2, 12, 1.2), (x, 6, -8), WOOD_D)
        m.b((20.4, 1.2, 1.2), (0, 12, -8), WOOD_D)
        m.roof(23, 19, 8, 12, (200, 84, 64))
        m.pillar(6, 4, 3, 8, (170, 160, 150), y=14)
        m.b((4, 7, 1), (0, 3.5, -8.3), WOOD)
        for x in (-6, 6):
            m.b((4, 4, 1), (x, 7, -8.3), (140, 200, 240), glass=True)
            m.b((5, 1.4, 2), (x, 4.6, -8.8), (186, 112, 70))
            m.b((1.2, 1.2, 1.2), (x - 1, 5.8, -8.8), (255, 110, 140), plain=True)
            m.b((1.2, 1.2, 1.2), (x + 1, 5.8, -8.8), (255, 220, 80), plain=True)

    @staticmethod
    def tree(m):
        # oak: thick trunk, three offset crown tiers
        m.pillar(0, 0, 3, 10, WOOD_D)
        m.b((5, 1.6, 5), (0, 0.8, 0), WOOD_D)
        L = Meadow.LEAF
        m.b((14, 6, 14), (0, 12, 0), L)
        m.b((11, 5, 11), (1.5, 17, -1), lt(L, 0.08))
        m.b((7, 4, 7), (-1, 21, 1), lt(L, 0.16))
        m.b((5, 4, 5), (-6, 11, 3), dk(L, 0.06))

    @staticmethod
    def ledge(m):
        # picket fence piece with a beehive on a post
        for x in range(-6, 7, 2):
            m.b((1.2, 4, 0.8), (x, 2, 0), WHITE, plain=True)
            m.b((1.2, 1, 0.8), (x, 4.4, 0), WHITE, rot=RZ(PI / 4), plain=True)
        m.b((14, 0.8, 0.6), (0, 3, -0.3), WHITE, plain=True)
        m.pillar(9, 0, 1.4, 4, WOOD_D)
        m.stack([(4, 1.6, 4), (3.2, 1.6, 3.2), (2.2, 1.4, 2.2)], 4, (240, 196, 90))
        m.b((1, 1, 0.4), (9, 5.4, -2.1), (60, 40, 30), plain=True)

    @staticmethod
    def edge(m):
        # raised flower bed
        m.b((8, 1.6, 4), (0, 0.8, 0), WOOD)
        m.b((7, 0.6, 3), (0, 1.8, 0), (110, 80, 54))
        for i, c in enumerate(((255, 96, 120), (255, 214, 70), (180, 110, 255), (255, 255, 255))):
            m.b((0.4, 1.6, 0.4), (-2.6 + i * 1.8, 2.8, 0), (70, 150, 50), plain=True)
            m.b((1.4, 1.4, 1.4), (-2.6 + i * 1.8, 3.9, 0), c, plain=True)

    @staticmethod
    def small(m):
        # round meadow bush made of boxes
        L = Meadow.LEAF
        m.b((6, 4, 6), (0, 2, 0), dk(L, 0.04))
        m.b((4, 2, 4), (0.6, 4.6, -0.4), lt(L, 0.1))
        m.b((1, 1, 1), (2.6, 3.4, -3), (255, 90, 110), plain=True)


# ============================================================ 2. BERRY GROVE
class Berry:
    RED = (230, 52, 70)
    LEAF = (96, 196, 80)

    @staticmethod
    def strawberry(m, x, y, s, z=0):
        m.b((8 * s, 9 * s, 8 * s), (x, y + 4.5 * s, z), Berry.RED)
        m.b((6 * s, 3 * s, 6 * s), (x, y + 1 * s, z), dk(Berry.RED, 0.1))
        for i in range(6):
            a = i * PI / 3
            m.b((1, 1, 1), (x + 4.05 * s * (1 if i % 2 else -1) * 0.0 + 2.5 * s * (i % 3 - 1), y + (3 + i % 3 * 2) * s, z - 4.05 * s), (255, 232, 120), plain=True)
        m.spokes(5, 4 * s, 2.4 * s, 0.8 * s, y + 9.2 * s, Berry.LEAF, x=x, z=z)
        m.b((1 * s, 2.4 * s, 1 * s), (x, y + 10.4 * s, z), (80, 150, 60))

    @staticmethod
    def gate(m):
        for sd in (-1, 1):
            m.pillar(sd * 36, 0, 3, 20, (90, 160, 70))
            Berry.strawberry(m, sd * 36, 20, 1.1)
        m.b((70, 3, 3), (0, 28, 0), (90, 160, 70))
        for i in range(-6, 7):
            m.b((3, 2, 2), (i * 5, 26 if i % 2 else 25, -1.6), Berry.LEAF, rot=RZ(0.3 * (1 if i % 2 else -1)))
        for i in (-4, 0, 4):
            m.b((2.6, 2.6, 2.6), (i * 6, 24, -1.6), (90, 70, 200))
        m.b((22, 5, 1), (0, 34, 0), (255, 240, 244))
        m.b((20, 3, 1.2), (0, 34, 0), Berry.RED)

    @staticmethod
    def landmark(m):
        # strawberry house: giant berry with door, windows and a leaf roof
        R = Berry.RED
        m.b((30, 6, 30), (0, 3, 0), dk(R, 0.12))
        m.b((34, 18, 34), (0, 15, 0), R)
        m.b((28, 8, 28), (0, 28, 0), lt(R, 0.05))
        m.b((18, 6, 18), (0, 35, 0), lt(R, 0.1))
        for fx, fz in ((-12, -17.1), (0, -17.1), (12, -17.1), (-17.1, -6), (17.1, 6)):
            for yy in (10, 18):
                m.b((1.2, 1.2, 0.4) if abs(fz) > 17 else (0.4, 1.2, 1.2), (fx, yy, fz), (255, 236, 130), plain=True)
        m.spokes(8, 12, 5, 1.4, 38.5, Berry.LEAF, tilt=-0.25)
        m.b((3, 6, 3), (0, 41, 0), (80, 150, 60))
        m.b((6, 9, 1), (0, 4.5, -17.4), (130, 74, 50))
        for x in (-9, 9):
            m.b((5, 5, 1), (x, 14, -17.4), (255, 250, 230))
            m.b((4, 4, 1.2), (x, 14, -17.4), (130, 200, 245), glass=True)

    @staticmethod
    def building(m):
        # jam shop: a giant jar of jam with a lid and label
        m.b((16, 18, 16), (0, 9, 0), (210, 236, 250), glass=True)
        m.b((14.6, 13, 14.6), (0, 6.5, 0), (196, 40, 80))
        m.b((17, 3, 17), (0, 19.5, 0), (240, 240, 240))
        m.b((18, 1.2, 18), (0, 21.6, 0), (230, 60, 90))
        m.b((10, 5, 1), (0, 10, -8.6), (255, 246, 220))
        Berry.strawberry(m, 0, 22, 0.5)
        m.b((4, 6, 1), (0, 3, -8.7), (130, 74, 50))

    @staticmethod
    def tree(m):
        m.pillar(0, 0, 2.4, 9, (120, 80, 56))
        L = Berry.LEAF
        m.b((12, 8, 12), (0, 13, 0), L)
        m.b((8, 4, 8), (0, 19, 0), lt(L, 0.1))
        for (x, y, z) in ((-6.1, 12, -2), (6.1, 14, 1), (2, 11, -6.1), (-2, 15, 6.1), (3, 17.5, -4.1), (-4, 18, 2)):
            m.b((1.6, 1.6, 1.6), (x, y, z), Berry.RED, plain=True)

    @staticmethod
    def ledge(m):
        # blueberry bush
        m.b((9, 5, 7), (0, 2.5, 0), (70, 150, 70))
        m.b((6, 3, 5), (0, 6, 0), (86, 170, 80))
        for (x, y, z) in ((-3, 4, -3.6), (0, 5, -3.6), (3, 3.5, -3.6), (-1.5, 7.6, -1), (2, 7, 1)):
            m.b((1.6, 1.6, 1.6), (x, y, z), (80, 90, 210), plain=True)

    @staticmethod
    def edge(m):
        # basket full of strawberries
        m.b((6, 3, 4), (0, 1.5, 0), (200, 150, 90))
        m.b((6.4, 0.6, 4.4), (0, 3.2, 0), (170, 120, 70))
        m.b((0.6, 4, 0.6), (-2.8, 4.5, 0), (170, 120, 70), rot=RZ(-0.25), plain=True)
        m.b((0.6, 4, 0.6), (2.8, 4.5, 0), (170, 120, 70), rot=RZ(0.25), plain=True)
        for i in range(4):
            m.b((1.6, 1.8, 1.6), (-2.2 + i * 1.5, 3.8, 0.3 * (i % 2)), Berry.RED, plain=True)

    @staticmethod
    def small(m):
        # raspberry cane: thin stems with pink berries
        for i, x in enumerate((-1.5, 0.5, 2)):
            m.b((0.5, 5 + i, 0.5), (x, (5 + i) / 2, i * 0.6 - 0.6), (110, 150, 70), plain=True)
            m.b((1.6, 1.2, 1.2), (x + 0.8, 3 + i, i * 0.6 - 0.6), (96, 186, 76), plain=True)
            m.b((1.2, 1.4, 1.2), (x - 0.6, 4 + i, i * 0.6 - 0.6), (236, 90, 130), plain=True)


# ============================================================ 3. MUSHROOM WOODS
class Mushroom:
    CAP = (220, 60, 60)
    STEM = (244, 236, 214)

    @staticmethod
    def shroom(m, x, z, h, w, cap=None, y=0, spots=True):
        cap = cap or Mushroom.CAP
        m.pillar(x, z, w * 0.32, h, Mushroom.STEM, y=y)
        m.b((w, w * 0.22, w), (x, y + h + w * 0.11, z), cap)
        m.b((w * 0.7, w * 0.18, w * 0.7), (x, y + h + w * 0.31, z), lt(cap, 0.05))
        m.b((w * 0.38, w * 0.12, w * 0.38), (x, y + h + w * 0.46, z), lt(cap, 0.1))
        if spots:
            for (dx, dz) in ((-0.3, -0.5), (0.25, -0.5), (0.5, 0.1), (-0.5, 0.2)):
                m.b((w * 0.14, w * 0.14, 0.4), (x + dx * w, y + h + w * 0.14, z + dz * w - 0.1 * (dz < 0)), (255, 255, 255), plain=True)

    @staticmethod
    def gate(m):
        for sd in (-1, 1):
            Mushroom.shroom(m, sd * 36, 0, 22, 14)
        m.b((62, 4, 4), (0, 31, 0), (122, 84, 56), rot=RZ(0.02))
        for x in (-20, -6, 8, 22):
            m.b((3, 1.4, 4.4), (x, 33.6, 0), (90, 170, 80))
        for x in (-12, 12):
            m.b((0.6, 6, 0.6), (x, 26, 0), (110, 150, 70), plain=True)
            m.b((2, 2, 2), (x, 22.6, 0), (255, 220, 120))

    @staticmethod
    def landmark(m):
        # mushroom house: stem tower with windows, huge spotted cap, a little side shroom
        S = Mushroom.STEM
        m.b((18, 26, 18), (0, 13, 0), S)
        m.b((20, 3, 20), (0, 1.5, 0), dk(S, 0.08))
        Mushroom.shroom(m, 0, 0, 26, 40, cap=(210, 50, 70), spots=False)
        for (dx, dz) in ((-12, -18), (8, -18), (16, -4), (-16, 6), (2, 12)):
            m.b((5, 5, 1.4), (dx, 36, dz - 0.5), (255, 255, 255))
        m.b((6, 9, 1), (0, 4.5, -9.4), (130, 84, 56))
        for y in (12, 20):
            m.b((4, 4, 1), (-4, y, -9.3), (255, 214, 120))
            m.b((4, 4, 1), (5, y + 2, -9.3), (255, 214, 120))
        Mushroom.shroom(m, 16, -6, 8, 9, cap=(255, 170, 60))

    @staticmethod
    def building(m):
        # tree-stump cottage with a door, moss and a chimney mushroom
        m.b((18, 12, 18), (0, 6, 0), (140, 96, 60))
        m.b((19, 1.6, 19), (0, 12.8, 0), (196, 156, 110))
        m.b((14, 0.6, 14), (0, 13.9, 0), (226, 192, 140))
        for i in range(4):
            r = RY(i * PI / 2)
            off = r.point((0, 0, -10))
            m.b((4, 3, 3), (off[0], 1.5, off[2]), (120, 82, 50), rot=r)
        m.b((5, 8, 1), (0, 4, -9.2), (96, 66, 42))
        m.b((4, 4, 1), (5.5, 7, -9.2), (255, 214, 120))
        m.b((8, 1.4, 6), (-4, 13.5, 4), (90, 170, 80))
        Mushroom.shroom(m, 4, 3, 4, 6, cap=(150, 90, 210), y=14)

    @staticmethod
    def tree(m):
        # tall purple-cap mushroom tree
        Mushroom.shroom(m, 0, 0, 14, 16, cap=(150, 90, 210))
        Mushroom.shroom(m, 5, 3, 5, 6, cap=(255, 170, 60))

    @staticmethod
    def ledge(m):
        # mossy fallen log with tiny mushrooms
        m.b((14, 3.6, 3.6), (0, 1.8, 0), (120, 82, 50))
        m.b((0.6, 3, 3), (-7.2, 1.8, 0), (210, 170, 120))
        m.b((0.6, 3, 3), (7.2, 1.8, 0), (210, 170, 120))
        m.b((8, 0.8, 3), (-1, 4, 0), (90, 170, 80))
        for x in (-4, 2, 5):
            Mushroom.shroom(m, x, -1, 1.2, 2.2, spots=False, y=3.6)

    @staticmethod
    def edge(m):
        # pair of toadstools
        Mushroom.shroom(m, -1.5, 0, 3, 4.4)
        Mushroom.shroom(m, 2, 1, 2, 3, cap=(255, 170, 60), spots=False)

    @staticmethod
    def small(m):
        # fern: crossed fronds
        for i in range(5):
            a = i * 2 * PI / 5
            r = RY(a) * RX(-0.6)
            off = r.point((0, 0, -2))
            m.b((1.4, 0.4, 4.6), (off[0], 1.6 + off[1], off[2]), (70, 160, 70), rot=r, plain=True)


# ============================================================ 4. PALM BEACH
class Beach:
    SAND = (240, 214, 150)

    @staticmethod
    def palm_leaves(m, x, y, z, n, length, color):
        for i in range(n):
            a = i * 2 * PI / n
            r = RY(a) * RX(-0.35)
            off = r.point((0, 0, -length / 2))
            m.b((2.6, 0.8, length), (x + off[0], y + off[1], z + off[2]), color, rot=r)
            r2 = RY(a) * RX(0.5)
            off2 = r.point((0, 0, -length))
            m.b((2, 0.8, 3), (x + off2[0], y + off2[1] - 1, z + off2[2]), dk(color, 0.1), rot=r2)

    @staticmethod
    def gate(m):
        # driftwood arch with rope and a lifebuoy
        DW = (196, 172, 140)
        for sd in (-1, 1):
            m.b((4, 26, 4), (sd * 36, 13, 0), DW, rot=RZ(sd * -0.05))
            m.b((7, 2, 7), (sd * 36, 1, 0), dk(DW, 0.1))
        m.b((80, 3.4, 3.4), (0, 27, 0), DW, rot=RZ(0.02))
        m.b((60, 0.6, 0.6), (0, 24, -1.8), (230, 220, 190), plain=True)
        m.ring_box(9, 9, 2.2, 2, 18.5, (250, 250, 250))
        m.b((2.2, 2.2, 2.2), (0, 23, -0.2), (240, 70, 60))
        m.b((2.2, 2.2, 2.2), (0, 19.6, -0.2), (240, 70, 60))
        m.b((24, 5, 1), (0, 33, 0), (90, 190, 230))
        m.b((22, 3, 1.2), (0, 33, 0), (255, 250, 230))

    @staticmethod
    def landmark(m):
        # lighthouse: striped tower, gallery, glass lamp room, red cap
        y = 0
        m.b((22, 4, 22), (0, 2, 0), (150, 150, 158))
        y = 4
        for i in range(6):
            w = 14 - i * 0.9
            m.b((w, 7, w), (0, y + 3.5, 0), (230, 60, 60) if i % 2 == 0 else (250, 250, 250))
            y += 7
        m.b((15, 1.4, 15), (0, y + 0.7, 0), (60, 60, 70))
        m.b((9, 7, 9), (0, y + 4.9, 0), (255, 240, 170), glass=True)
        m.b((4, 4, 4), (0, y + 4.4, 0), (255, 230, 120), plain=True)
        m.hip(11, 6, y + 8.4, (230, 60, 60))
        m.b((4, 6, 1), (0, 7, -7.1), WOOD_D)

    @staticmethod
    def building(m):
        # beach hut on stilts with a thatched roof and a ladder
        for x in (-7, 7):
            for z in (-6, 6):
                m.pillar(x, z, 1.4, 6, WOOD_D)
        m.b((18, 1, 15), (0, 6.5, 0), WOOD)
        m.b((14, 9, 11), (0, 11.5, 0), (120, 200, 220))
        m.roof(18, 16, 7, 16, (220, 190, 110))
        m.b((4, 6, 1), (0, 10, -5.6), WOOD_D)
        for i in range(4):
            m.b((4, 0.6, 0.6), (0, 1 + i * 1.5, -9 + i * 0.3), WOOD_D, plain=True)

    @staticmethod
    def tree(m):
        # palm: leaning segmented trunk, fronds, coconuts
        y = 0
        x = 0
        for i in range(7):
            m.b((2.6 - i * 0.12, 3, 2.6 - i * 0.12), (x, y + 1.5, 0), (186, 140, 90) if i % 2 else (166, 122, 76), rot=RZ(-0.08))
            y += 3
            x += 0.35 * (i + 1) * 0.4
        Beach.palm_leaves(m, x, y + 0.6, 0, 7, 9, (70, 180, 70))
        for i in range(3):
            m.b((1.6, 1.6, 1.6), (x + (i - 1) * 1.6, y - 0.6, -1 + i * 0.6), (120, 80, 50))

    @staticmethod
    def ledge(m):
        # striped umbrella and a deck chair
        m.b((0.6, 9, 0.6), (0, 4.5, 0), (240, 240, 240), plain=True)
        for i in range(8):
            r = RY(i * PI / 4) * RX(-0.3)
            off = r.point((0, 0, -3.4))
            m.b((3, 0.4, 6), (off[0], 9 + off[1], off[2]), (240, 80, 80) if i % 2 else (250, 250, 250), rot=r, plain=True)
        m.b((3, 0.6, 6), (4, 1.6, -1), (90, 170, 230), rot=RX(-0.2))
        m.b((3, 3, 0.6), (4, 2.6, 2), (90, 170, 230), rot=RX(-0.4))

    @staticmethod
    def edge(m):
        # surfboard stuck in the sand
        m.b((2.6, 8, 0.5), (0, 4, 0), (90, 200, 240), rot=RZ(0.15))
        m.b((0.6, 7, 0.6), (0.6, 4, -0.3), (255, 255, 255), rot=RZ(0.15), plain=True)
        m.b((3, 0.8, 2), (0, 0.4, 0), Beach.SAND)

    @staticmethod
    def small(m):
        # starfish on a sand pile
        m.b((5, 1, 5), (0, 0.5, 0), Beach.SAND)
        m.spokes(5, 2.4, 1.2, 0.6, 1.3, (255, 130, 90))
        m.b((1.4, 0.8, 1.4), (0, 1.3, 0), (255, 150, 110), plain=True)


# ============================================================ 5. AUTUMN FARM
class Autumn:
    RED = (190, 50, 44)
    ORANGE = (240, 140, 40)

    @staticmethod
    def pumpkin(m, x, z, s=1.0, y=0):
        m.b((4 * s, 3 * s, 4 * s), (x, y + 1.5 * s, z), Autumn.ORANGE)
        m.b((3 * s, 3.4 * s, 3 * s), (x, y + 1.7 * s, z), lt(Autumn.ORANGE, 0.08))
        m.b((0.6 * s, 1.2 * s, 0.6 * s), (x, y + 3.6 * s, z), (90, 120, 50), plain=True)

    @staticmethod
    def gate(m):
        # farm gate: two posts with a crossbeam, hay bales and pumpkins on top
        for sd in (-1, 1):
            m.pillar(sd * 36, 0, 4, 26, (160, 60, 50))
            m.b((5, 2, 5), (sd * 36, 27, 0), WHITE)
            m.b((6, 4, 6), (sd * 36, 2, -3.5), (226, 196, 100))
        m.b((76, 3, 3), (0, 25, 0), (160, 60, 50))
        m.b((76, 1.2, 3.4), (0, 23, 0), WHITE)
        for x in (-24, -8, 8, 24):
            m.b((7, 4, 4), (x, 28.5, 0), (226, 196, 100))
        for x in (-16, 0, 16):
            Autumn.pumpkin(m, x, 0, 1.0, y=26.5)
        m.b((24, 5, 1), (0, 35, 0), (250, 236, 200))
        m.b((22, 3, 1.2), (0, 35, 0), Autumn.ORANGE)

    @staticmethod
    def landmark(m):
        # big red barn with white trim, hayloft and a silo
        R = Autumn.RED
        m.b((30, 18, 26), (0, 9, 0), R)
        m.roof(32, 30, 12, 18, (80, 70, 70))
        m.b((10, 12, 1), (0, 6, -13.2), dk(R, 0.2))
        m.b((10, 1, 1.2), (0, 6, -13.6), WHITE, rot=RZ(0.88))
        m.b((10, 1, 1.2), (0, 6, -13.6), WHITE, rot=RZ(-0.88))
        m.b((11, 1, 1.4), (0, 12.4, -13.4), WHITE)
        m.b((5, 5, 1), (0, 21, -10), (226, 196, 100))
        for x in (-15, 15):
            m.b((1, 18, 1.4), (x, 9, -13.2), WHITE)
        sx = 22
        m.b((10, 32, 10), (sx, 16, 6), (200, 206, 214))
        for y in (6, 14, 22, 30):
            m.b((10.6, 1, 10.6), (sx, y, 6), (150, 156, 166))
        m.hip(11, 6, 32, (120, 126, 136), x=sx, z=6)

    @staticmethod
    def building(m):
        # water tower on four legs
        for x in (-5, 5):
            for z in (-5, 5):
                m.pillar(x, z, 1.4, 16, WOOD_D)
        m.b((12, 1, 1), (0, 8, -5), WOOD_D, rot=RZ(0.6))
        m.b((12, 1, 1), (0, 8, 5), WOOD_D, rot=RZ(-0.6))
        m.b((14, 10, 14), (0, 21, 0), (170, 120, 80))
        for y in (17.5, 21, 24.5):
            m.b((14.6, 0.8, 14.6), (0, y, 0), (90, 90, 100))
        m.hip(15, 5, 26, Autumn.RED)

    @staticmethod
    def tree(m):
        # autumn maple: orange and red tiers
        m.pillar(0, 0, 2.6, 9, (110, 70, 46))
        m.b((13, 5, 13), (0, 11, 0), (232, 120, 40))
        m.b((10, 5, 10), (-1, 15.5, 1), (240, 160, 50))
        m.b((6, 4, 6), (1, 19.5, -1), (220, 80, 40))
        m.b((4, 3, 4), (5.5, 9.5, -3), (200, 70, 40))

    @staticmethod
    def ledge(m):
        # hay bale stack with a pitchfork
        H = (226, 196, 100)
        m.b((8, 4, 5), (-2, 2, 0), H)
        m.b((8, 4, 5), (5, 2, 1), dk(H, 0.05))
        m.b((8, 4, 5), (1.5, 6, 0.5), lt(H, 0.05))
        m.b((0.4, 8, 0.4), (-7, 4, -1), WOOD_D, rot=RZ(0.25), plain=True)
        m.b((2, 0.4, 0.4), (-8, 8, -1), (150, 150, 160), plain=True)

    @staticmethod
    def edge(m):
        Autumn.pumpkin(m, -1.5, 0, 1.1)
        Autumn.pumpkin(m, 2.4, 1, 0.7)

    @staticmethod
    def small(m):
        # scarecrow
        m.b((0.8, 9, 0.8), (0, 4.5, 0), WOOD_D, plain=True)
        m.b((8, 0.8, 0.8), (0, 7, 0), WOOD_D, plain=True)
        m.b((4, 4, 2), (0, 6, 0), (90, 120, 200))
        m.b((2.6, 2.6, 2.6), (0, 9.4, 0), (226, 196, 100))
        m.b((4, 0.6, 4), (0, 10.9, 0), (120, 80, 50))
        m.b((2.4, 1.6, 2.4), (0, 11.9, 0), (120, 80, 50))


THEMES_A = [Meadow, Berry, Mushroom, Beach, Autumn]
