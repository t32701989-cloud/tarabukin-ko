"""Decorations of worlds 11-15 (imaginative to spectacular)."""
import math
from kit import PI, lerp, dk, lt
from rbx import RX, RY, RZ


# ============================================================ 11. CRYSTAL CAVERNS
class Crystal:
    PURPLE = (170, 110, 255)
    CYAN = (100, 230, 255)
    ROCK = (90, 80, 120)

    @staticmethod
    def shard(m, x, z, w, h, c, lean=0.0, y=0, yaw=0.0, glow=True):
        r = RY(yaw) * RZ(lean)
        off = r.point((0, h / 2, 0))
        m.b((w, h, w), (x + off[0], y + off[1], z + off[2]), c, rot=r * RY(PI / 4), glass=True)
        if glow:
            m.b((w * 0.4, h * 0.8, w * 0.4), (x + off[0], y + off[1], z + off[2]), lt(c, 0.3), rot=r * RY(PI / 4), neon=True)

    @staticmethod
    def gate(m):
        for sd in (-1, 1):
            m.b((9, 3, 9), (sd * 36, 1.5, 0), Crystal.ROCK)
            Crystal.shard(m, sd * 36, 0, 5, 30, Crystal.PURPLE, y=3)
            Crystal.shard(m, sd * 39, 2, 3, 14, Crystal.CYAN, lean=sd * -0.3, y=2)
        m.arch(36, 30, 3, 3, Crystal.ROCK, n=13, glow=Crystal.CYAN)
        Crystal.shard(m, 0, 0, 5, 12, Crystal.CYAN, y=64)
        Crystal.shard(m, -5, 0, 3, 8, Crystal.PURPLE, y=63, lean=0.4)
        Crystal.shard(m, 5, 0, 3, 8, Crystal.PURPLE, y=63, lean=-0.4)

    @staticmethod
    def landmark(m):
        # crystal tower: rock base, giant central crystal, ring of satellites, floating gem
        R = Crystal.ROCK
        m.stack([(34, 5, 34), (26, 4, 26)], 0, R, shade_step=0.06)
        Crystal.shard(m, 0, 0, 12, 46, Crystal.PURPLE, y=9)
        for i in range(6):
            a = i * PI / 3
            x, z = math.cos(a) * 11, math.sin(a) * 11
            Crystal.shard(m, x, z, 5, 14 + (i % 3) * 5, Crystal.CYAN if i % 2 else (255, 130, 220), lean=0.25, yaw=-a + PI / 2, y=6)
        m.b((6, 6, 6), (0, 64, 0), (255, 240, 140), neon=True, rot=RX(PI / 4) * RZ(PI / 4))
        for i in range(4):
            r = RY(i * PI / 2)
            off = r.point((0, 0, -6))
            m.b((10, 0.6, 0.6), (off[0], 64, off[2]), Crystal.CYAN, rot=r, neon=True)

    @staticmethod
    def building(m):
        # geode dome: rock shell cracked open, glowing crystals inside
        R = Crystal.ROCK
        m.b((26, 4, 22), (0, 2, 0), R)
        m.b((24, 8, 4), (0, 8, 9), R)
        for sd in (-1, 1):
            m.b((4, 8, 18), (sd * 11, 8, 0), lt(R, 0.05))
            m.b((4, 5, 14), (sd * 9, 14.5, 2), lt(R, 0.08))
        m.b((16, 4, 12), (0, 15, 4), lt(R, 0.1))
        for (x, z, h, c) in ((-5, 2, 9, Crystal.PURPLE), (0, 4, 12, Crystal.CYAN), (5, 1, 8, (255, 130, 220)), (-1, -3, 6, Crystal.PURPLE), (4, -4, 5, Crystal.CYAN)):
            Crystal.shard(m, x, z, 2.6, h, c, y=4, lean=x * 0.03)

    @staticmethod
    def tree(m):
        # crystal tree: stone trunk, branches tipped with gems
        m.b((2.6, 12, 2.6), (0, 6, 0), (120, 110, 150))
        for i in range(5):
            a = i * 2 * PI / 5
            r = RY(a) * RX(-0.7)
            off = r.point((0, 0, -3.5))
            m.b((1.4, 1.4, 7), (off[0], 11 + off[1], off[2]), (120, 110, 150), rot=r)
            tip = r.point((0, 0, -7.4))
            c = (Crystal.PURPLE, Crystal.CYAN, (255, 130, 220))[i % 3]
            m.b((2.4, 2.4, 2.4), (tip[0], 11 + tip[1], tip[2]), c, rot=RX(PI / 4) * RY(PI / 4), neon=True)
        Crystal.shard(m, 0, 0, 3, 8, Crystal.CYAN, y=12)

    @staticmethod
    def ledge(m):
        # glowing mushroom cluster
        for (x, z, h, w, c) in ((-2, 0, 4, 5, Crystal.CYAN), (2.5, 1, 6, 6, (255, 130, 220)), (0, -2, 2.4, 3, Crystal.PURPLE)):
            m.b((w * 0.3, h, w * 0.3), (x, h / 2, z), (230, 230, 250))
            m.b((w, w * 0.3, w), (x, h + w * 0.15, z), c, neon=True)
            m.b((w * 0.6, w * 0.2, w * 0.6), (x, h + w * 0.4, z), lt(c, 0.2))

    @staticmethod
    def edge(m):
        # shard cluster
        m.b((4, 1, 4), (0, 0.5, 0), Crystal.ROCK)
        Crystal.shard(m, 0, 0, 2, 7, Crystal.PURPLE, y=1)
        Crystal.shard(m, 1.4, 0.6, 1.4, 4, Crystal.CYAN, lean=-0.4, y=1)
        Crystal.shard(m, -1.2, -0.4, 1.4, 3.6, (255, 130, 220), lean=0.4, y=1)

    @staticmethod
    def small(m):
        # amethyst geode half
        m.b((5, 2.4, 4), (0, 1.2, 0), Crystal.ROCK)
        m.b((3.6, 0.6, 2.6), (0, 2.5, 0), Crystal.PURPLE, neon=True)
        for x in (-1, 0.6):
            m.b((0.8, 2, 0.8), (x, 3, 0), lt(Crystal.PURPLE, 0.3), glass=True)


# ============================================================ 12. CORAL REEF
class Coral:
    PINK = (255, 120, 150)
    ORANGE = (255, 150, 80)
    TEAL = (60, 200, 200)
    SAND = (240, 220, 170)

    @staticmethod
    def branch(m, x, z, h, c, y=0, s=1.0):
        m.b((1.6 * s, h * s, 1.6 * s), (x, y + h * s / 2, z), c)
        for (a, hh, l) in ((0.3, 0.45, 0.55), (2.4, 0.6, 0.45), (4.4, 0.35, 0.5)):
            r = RY(a) * RZ(0.8)
            off = r.point((0, l * h * s / 2, 0))
            m.b((1.2 * s, l * h * s, 1.2 * s), (x + off[0], y + hh * h * s + off[1], z + off[2]), lt(c, 0.08), rot=r)
            tip = r.point((0, l * h * s, 0))
            m.b((1.2 * s, h * 0.3 * s, 1.2 * s), (x + tip[0], y + hh * h * s + tip[1] + h * 0.15 * s, z + tip[2]), lt(c, 0.15))

    @staticmethod
    def gate(m):
        # coral arch crowned with a giant scallop shell and pearl
        for sd in (-1, 1):
            m.b((8, 4, 8), (sd * 36, 2, 0), (220, 200, 160))
            Coral.branch(m, sd * 36, 0, 24, Coral.PINK, y=4)
            Coral.branch(m, sd * 39, 3, 10, Coral.ORANGE, y=2)
        m.arch(34, 26, 4, 4, Coral.TEAL, n=13)
        for i in range(7):
            a = PI / 8 + i * PI * 0.75 / 6
            r = RZ(a - PI / 2)
            off = r.point((0, 5, 0))
            m.b((3, 10, 1.4), (off[0], 60 + off[1], 0), lerp((255, 220, 200), (255, 170, 160), i % 2), rot=r)
        m.b((4, 4, 4), (0, 61, -1), (255, 255, 255), glass=False)

    @staticmethod
    def landmark(m):
        # sunken pirate shipwreck tilted in the sand
        H = (120, 80, 56)
        root = RZ(0.12) * RX(0.06)
        def p(size, pos, c, **kw):
            q = root.point(pos)
            m.b(size, (q[0], q[1], q[2]), c, rot=root, **kw)
        p((14, 8, 40), (0, 6, 0), H)
        p((10, 4, 36), (0, 1, 0), dk(H, 0.15))
        p((14, 6, 10), (0, 13, 14), lt(H, 0.08))
        p((12, 1, 30), (0, 10.4, -4), (170, 130, 90))
        p((1.6, 28, 1.6), (0, 24, -2), dk(H, 0.2))
        p((14, 9, 0.6), (0, 26, -2.6), (230, 220, 200))
        p((10, 5, 0.6), (0, 35, -2.6), (230, 220, 200))
        p((8, 4, 0.4), (2, 39, -2.4), (30, 30, 30))
        p((3, 3, 1), (0, 20, -1), (250, 250, 250))
        for z in (-12, -4, 4):
            p((0.4, 2, 2), (7.2, 7, z), (40, 30, 30))
        Coral.branch(m, -9, -12, 9, Coral.PINK)
        Coral.branch(m, 10, 8, 7, Coral.ORANGE)

    @staticmethod
    def building(m):
        # giant clam house with a pearl
        S = (180, 150, 220)
        m.b((22, 4, 18), (0, 2, 0), S)
        for i in range(5):
            m.b((4, 1, 18), (-8 + i * 4, 4.4, 0), lt(S, 0.1 * (i % 2)))
        m.b((22, 4, 16), (0, 13, 4), S, rot=RX(0.6))
        for i in range(5):
            m.b((4, 1, 16), (-8 + i * 4, 14.6, 2), lt(S, 0.1 * (i % 2)), rot=RX(0.6))
        m.b((16, 2, 12), (0, 5, -1), (255, 190, 200))
        m.b((6, 6, 6), (0, 9, -1), (250, 250, 255))
        m.b((4, 4, 4), (0, 9, -2.2), (255, 255, 255), neon=True)

    @staticmethod
    def tree(m):
        Coral.branch(m, 0, 0, 16, (255, 110, 170) if True else Coral.PINK)
        Coral.branch(m, 4, 2, 8, Coral.TEAL)

    @staticmethod
    def ledge(m):
        # swaying seaweed stand
        for i, x in enumerate((-3, -1, 1.2, 3.4)):
            h = 7 + (i % 2) * 3
            for j in range(3):
                m.b((1.2, h / 3, 0.6), (x + (j % 2) * 0.5, h / 6 + j * h / 3, 0), lerp((40, 150, 80), (90, 200, 110), j / 3), rot=RZ(0.15 * (1 if j % 2 else -1)), plain=True)

    @staticmethod
    def edge(m):
        # starfish and urchin
        m.spokes(5, 2.4, 1.2, 0.6, 0.4, Coral.ORANGE)
        m.b((2.6, 2.6, 2.6), (3, 1.3, 1), (60, 40, 90))
        for r in (RX(PI / 4), RZ(PI / 4)):
            m.b((0.4, 4.6, 0.4), (3, 1.3, 1), (90, 60, 130), rot=r, plain=True)

    @staticmethod
    def small(m):
        # bubble column
        for i in range(5):
            s = 0.8 + i * 0.25
            m.b((s, s, s), (math.sin(i * 1.7) * 0.8, 1 + i * 2.4, 0), (210, 240, 255), glass=True)
        m.b((3, 1, 3), (0, 0.5, 0), Coral.SAND)


# ============================================================ 13. SKY ISLES
class Sky:
    CLOUD = (250, 252, 255)
    GOLD = (250, 210, 90)
    BLUE = (120, 180, 255)

    @staticmethod
    def cloud(m, x, y, z, s=1.0):
        C = Sky.CLOUD
        m.b((10 * s, 4 * s, 7 * s), (x, y, z), C)
        m.b((6 * s, 3 * s, 5 * s), (x - 3 * s, y + 3 * s, z), C)
        m.b((5 * s, 4 * s, 5 * s), (x + 2.6 * s, y + 3.4 * s, z), lt(C, 0.5))

    @staticmethod
    def wing(m, x, y, sd):
        for i in range(4):
            m.b((10 - i * 1.6, 2.6, 1.2), (x + sd * (5 + i * 1.4), y + 6 - i * 3, 0), (250, 250, 255), rot=RZ(sd * (0.35 + i * 0.1)))

    @staticmethod
    def gate(m):
        # white columns with golden wings and a cloud lintel
        for sd in (-1, 1):
            m.b((6, 2, 6), (sd * 36, 1, 0), Sky.GOLD)
            m.b((4, 28, 4), (sd * 36, 16, 0), (240, 240, 250))
            m.b((6, 2, 6), (sd * 36, 31, 0), Sky.GOLD)
            Sky.wing(m, sd * 38, 26, sd)
        for x in range(-30, 31, 12):
            Sky.cloud(m, x, 34, 0, 0.9)
        m.b((12, 12, 1), (0, 44, 0), Sky.GOLD, rot=RZ(PI / 4))
        m.b((7, 7, 1.4), (0, 44, 0), Sky.BLUE, rot=RZ(PI / 4), neon=True)

    @staticmethod
    def landmark(m):
        # floating sky temple: island hovering over a pillar of clouds, columns, golden dome
        y0 = 14
        for i in range(3):
            Sky.cloud(m, (i - 1) * 6, 2 + i * 4, (i % 2) * 3, 1.2)
        R = (150, 120, 90)
        m.stack([(36, 4, 32)], y0, (110, 200, 90))
        m.b((30, 4, 26), (0, y0 - 2, 0), R)
        m.b((20, 4, 16), (0, y0 - 6, 0), dk(R, 0.1))
        m.b((10, 4, 8), (0, y0 - 10, 0), dk(R, 0.2))
        y = y0 + 4
        m.b((26, 2, 22), (0, y + 1, 0), (240, 240, 250))
        for x in (-10, -3.4, 3.4, 10):
            for z in (-8, 8):
                m.b((2.4, 14, 2.4), (x, y + 9, z), (245, 245, 255))
        m.b((26, 2, 22), (0, y + 17, 0), (240, 240, 250))
        m.stack([(18, 3, 16), (14, 3, 12), (10, 3, 8), (5, 3, 4)], y + 18, Sky.GOLD, shade_step=0.06)
        m.b((3, 3, 3), (0, y + 32, 0), Sky.BLUE, neon=True, rot=RX(PI / 4) * RZ(PI / 4))

    @staticmethod
    def building(m):
        # hot-air balloon tethered to a platform
        m.b((10, 2, 10), (0, 1, 0), (150, 110, 80))
        m.b((6, 4, 6), (0, 6, 0), (170, 120, 70))
        for x in (-2.6, 2.6):
            for z in (-2.6, 2.6):
                m.b((0.4, 8, 0.4), (x, 12, z), (90, 70, 50), plain=True)
        cols = ((255, 90, 90), (255, 220, 90), (90, 180, 255), (120, 220, 120))
        y = 16
        for i, w in enumerate((10, 14, 16, 16, 14, 10, 5)):
            for j in range(4):
                r = RY(j * PI / 2)
                off = r.point((0, 0, -w / 4))
                m.b((w, 3, w / 2), (off[0], y + 1.5, off[2]), cols[(i + j) % 4], rot=r)
            y += 3
        m.b((0.4, 16, 0.4), (5, 8, 0), (200, 200, 200), plain=True, rot=RZ(-0.3))

    @staticmethod
    def tree(m):
        # cloud tree: golden trunk, cloud crown
        m.b((2, 10, 2), (0, 5, 0), (230, 190, 120))
        Sky.cloud(m, 0, 12, 0, 1.1)
        Sky.cloud(m, 2, 16, 1, 0.6)

    @staticmethod
    def ledge(m):
        # floating mini island with a tree
        Sky.cloud(m, 0, 1.5, 0, 0.5)
        m.b((7, 1.6, 6), (0, 6, 0), (110, 200, 90))
        m.b((5, 2, 4), (0, 4.2, 0), (150, 120, 90))
        m.b((2, 1.6, 2), (0, 2.6, 0), (130, 100, 80))
        m.b((0.8, 3, 0.8), (1, 8.3, 0), (120, 80, 50), plain=True)
        m.b((3, 2.4, 3), (1, 10.8, 0), (120, 210, 120))

    @staticmethod
    def edge(m):
        Sky.cloud(m, 0, 2, 0, 0.45)
        m.b((0.6, 0.6, 0.6), (0, 0.3, 0), (250, 250, 255), plain=True)

    @staticmethod
    def small(m):
        # rainbow arc
        cols = ((255, 80, 80), (255, 170, 60), (255, 230, 80), (100, 210, 100), (90, 160, 255))
        for i, c in enumerate(cols):
            m.arch(5 - i * 0.7, 0.5, 0.7, 0.7, c, n=6)


# ============================================================ 14. MOON BASE
class Moon:
    METAL = (200, 206, 216)
    DARK = (70, 74, 90)
    NEON = (80, 240, 255)
    ROCK = (150, 150, 165)

    @staticmethod
    def gate(m):
        # sci-fi portal: thick metal ring with neon inner ring and side pylons
        for sd in (-1, 1):
            m.b((8, 4, 10), (sd * 36, 2, 0), Moon.DARK)
            m.b((5, 24, 6), (sd * 37, 16, 0), Moon.METAL)
            m.b((0.6, 20, 6.4), (sd * 34.4, 16, 0), Moon.NEON, neon=True)
            m.b((3, 3, 3), (sd * 37, 30, 0), (255, 80, 80), neon=True)
        m.arch(34, 26, 4, 6, Moon.METAL, n=15, glow=Moon.NEON)
        m.b((18, 4, 2), (0, 62, 0), Moon.DARK)
        m.b((16, 1, 2.4), (0, 62, 0), Moon.NEON, neon=True)

    @staticmethod
    def landmark(m):
        # rocket on its launch pad with a service tower
        m.b((30, 3, 30), (0, 1.5, 0), Moon.DARK)
        m.b((26, 0.4, 0.8), (0, 3.2, -10), (255, 220, 60), neon=True)
        y = 3
        W = (240, 240, 245)
        R = (230, 60, 60)
        y = m.stack([(10, 8, 10), (10, 14, 10), (9, 10, 9), (7, 5, 7), (5, 4, 5), (3, 3, 3)], y, W)
        m.b((10.4, 2, 10.4), (0, 14, 0), R)
        m.b((9.4, 2, 9.4), (0, 30, 0), R)
        m.b((1.4, 4, 1.4), (0, y + 2, 0), R)
        m.b((4, 4, 1), (0, 24, -4.6), (100, 190, 255), glass=True)
        for i in range(4):
            r = RY(i * PI / 2)
            off = r.point((0, 0, -6.5))
            m.b((1, 8, 4), (off[0], 7, off[2]), R, rot=r * RY(PI / 2), wedge=False)
        m.b((7, 2, 7), (0, 3.4, 0), (255, 150, 40), neon=True)
        m.b((4, 40, 4), (12, 23, 6), Moon.METAL)
        for yy in (12, 22, 32):
            m.b((10, 1, 2), (7, yy, 6), Moon.DARK)
        m.b((2, 2, 2), (12, 44, 6), (255, 60, 60), neon=True)

    @staticmethod
    def building(m):
        # satellite dish station
        m.b((16, 8, 14), (0, 4, 0), Moon.METAL)
        m.b((16.4, 1, 14.4), (0, 6, 0), Moon.NEON, neon=True)
        m.b((3, 8, 3), (0, 12, 0), Moon.DARK)
        tilt = RX(-0.6)
        for i in range(8):
            r = tilt * RZ(i * PI / 4) * RX(-0.45)
            off = r.point((0, 5, 0))
            m.b((4.6, 9, 0.6), (off[0], 18 + off[1], off[2]), (235, 235, 240), rot=r)
        m.b((0.6, 7, 0.6), (0, 20, -3), Moon.DARK, rot=tilt, plain=True)
        m.b((1.4, 1.4, 1.4), (0, 22.8, -5), (255, 80, 80), neon=True)
        m.b((4, 5, 1), (-4, 2.5, -7.2), Moon.DARK)

    @staticmethod
    def tree(m):
        # alien plant: spiral stalk, glowing bulbs
        c = (150, 90, 230)
        y = 0
        for i in range(6):
            m.b((2.2, 3, 2.2), (math.sin(i) * 1.2, y + 1.5, math.cos(i) * 0.8), lerp(c, (90, 230, 200), i / 6), rot=RY(i * 0.5))
            y += 3
        for (x, z) in ((-3, 0), (3, 1), (0, -3), (1, 3)):
            m.b((0.6, 3, 0.6), (x * 0.6, y - 1 + abs(x) * 0.2, z * 0.6), (120, 220, 200), plain=True)
            m.b((2, 2, 2), (x, y + 1.4, z), (120, 255, 200), neon=True)
        m.b((3, 3, 3), (0, y + 2, 0), (255, 120, 220), neon=True, rot=RX(PI / 4) * RZ(PI / 4))

    @staticmethod
    def ledge(m):
        # moon rover
        m.b((8, 2.6, 5), (0, 2.6, 0), Moon.METAL)
        m.b((4, 2, 4), (-1, 4.9, 0), (255, 180, 60))
        m.b((3, 1.4, 0.4), (-1, 5, -2.1), (100, 190, 255), glass=True)
        for x in (-3, 3):
            for z in (-2.8, 2.8):
                m.b((2.4, 2.4, 1), (x, 1.2, z), Moon.DARK)
        m.b((0.4, 4, 0.4), (3, 6, 1), Moon.DARK, plain=True)
        m.b((2.6, 0.4, 2.6), (3, 8, 1), Moon.METAL, plain=True)

    @staticmethod
    def edge(m):
        # antenna beacon
        m.b((3, 1, 3), (0, 0.5, 0), Moon.DARK)
        m.b((0.6, 9, 0.6), (0, 5.5, 0), Moon.METAL, plain=True)
        m.b((1.6, 1.6, 1.6), (0, 10.6, 0), (255, 70, 70), neon=True)
        m.b((3, 0.4, 0.4), (0, 7, 0), Moon.METAL, plain=True)

    @staticmethod
    def small(m):
        # crater rock
        m.b((6, 1, 6), (0, 0.5, 0), Moon.ROCK)
        m.b((4, 0.4, 4), (0, 1.1, 0), dk(Moon.ROCK, 0.25))
        m.b((2, 2, 2), (3, 1, 2), lt(Moon.ROCK, 0.1), rot=RY(0.5))


# ============================================================ 15. GOLDEN DRAGON REALM
class Dragon:
    GOLD = (255, 200, 60)
    GOLD_D = (210, 150, 40)
    RED = (200, 30, 50)
    JADE = (60, 200, 140)
    GEM = ((255, 60, 90), (60, 160, 255), (80, 230, 130), (200, 90, 255))

    @staticmethod
    def gem(m, x, y, z, s, c):
        m.b((s, s, s), (x, y, z), c, rot=RX(PI / 4) * RZ(PI / 4), neon=True)

    @staticmethod
    def gate(m):
        # grand golden portal: red lacquered pillars, curved double roof, dragon pearl
        G, R = Dragon.GOLD, Dragon.RED
        for sd in (-1, 1):
            m.b((10, 4, 10), (sd * 36, 2, 0), G)
            m.b((6, 34, 6), (sd * 36, 21, 0), R)
            for y in (10, 20, 30):
                m.b((6.6, 1.4, 6.6), (sd * 36, y, 0), G)
            m.b((4, 6, 4), (sd * 36, 41, 0), G)
            Dragon.gem(m, sd * 36, 46, 0, 3, Dragon.GEM[1])
        m.b((88, 4, 8), (0, 39, 0), R)
        m.b((96, 2, 12), (0, 42, 0), G)
        for sd in (-1, 1):
            m.b((14, 3, 12), (sd * 46, 44, 0), G, rot=RZ(sd * 0.35))
        m.b((70, 2, 10), (0, 48, 0), G)
        m.b((60, 4, 6), (0, 51, 0), R)
        m.b((24, 10, 1.4), (0, 31, -2), G)
        m.b((20, 6, 1.6), (0, 31, -2), R)
        Dragon.gem(m, 0, 58, 0, 6, (255, 240, 150))
        m.arch(6, 52, 1.2, 1.2, Dragon.GOLD_D, n=7)

    @staticmethod
    def landmark(m):
        # coiled golden dragon statue on a jade pedestal
        G = Dragon.GOLD
        m.stack([(40, 4, 40), (34, 4, 34)], 0, Dragon.JADE, shade_step=0.08)
        y = 8
        cx, cz = 0, 0
        for i in range(22):
            a = i * 0.55
            r = 13 - i * 0.35
            x, z = math.cos(a) * r, math.sin(a) * r
            yy = y + 3 + i * 1.6
            w = 7 - i * 0.15
            m.b((w, w, w), (x, yy, z), G if i % 2 else Dragon.GOLD_D, rot=RY(-a))
            if i % 3 == 0:
                m.b((1.6, 3, 1.6), (x, yy + w / 2 + 1.2, z), Dragon.RED, rot=RY(-a) * RX(-0.3))
        # head
        hx, hz = math.cos(22 * 0.55) * 5.5, math.sin(22 * 0.55) * 5.5
        hy = y + 3 + 22 * 1.6
        m.b((8, 6, 10), (hx, hy, hz - 3), G)
        m.b((6, 3, 6), (hx, hy - 1.5, hz - 9), Dragon.GOLD_D)
        for sd in (-1, 1):
            m.b((1.6, 1.6, 0.6), (hx + sd * 2.6, hy + 1.4, hz - 8.4), (255, 40, 40), neon=True)
            m.b((1.4, 7, 1.4), (hx + sd * 3, hy + 5, hz), Dragon.JADE, rot=RX(0.5) * RZ(sd * -0.3))
            m.b((0.6, 0.6, 9), (hx + sd * 3.6, hy - 2, hz - 12), Dragon.RED, rot=RY(sd * 0.4), plain=True)
        Dragon.gem(m, hx, hy - 1, hz - 15, 3.4, (255, 240, 150))

    @staticmethod
    def building(m):
        # golden castle: walls, four towers with red roofs, central keep with gem
        G, R = Dragon.GOLD, Dragon.RED
        m.b((32, 14, 26), (0, 7, 0), G)
        for x in range(-14, 15, 4):
            m.b((2, 2, 2), (x, 15, -12), Dragon.GOLD_D)
        for x in (-16, 16):
            for z in (-13, 13):
                m.pillar(x, z, 7, 22, lt(G, 0.1))
                m.hip(9, 9, 22, R, x=x, z=z)
                Dragon.gem(m, x, 32.5, z, 1.8, Dragon.GEM[int(x > 0) * 2 + int(z > 0)])
        m.b((14, 14, 12), (0, 21, 2), lt(G, 0.05))
        m.hip(16, 12, 28, R, z=2)
        Dragon.gem(m, 0, 42, 2, 4, (60, 160, 255))
        m.b((8, 10, 1), (0, 5, -13.2), (120, 40, 40))
        m.arch(4, 10, 1.4, 1.4, Dragon.GOLD_D, n=5, z=-13.4)

    @staticmethod
    def tree(m):
        # golden tree with gem fruit
        G = Dragon.GOLD
        m.b((2.6, 11, 2.6), (0, 5.5, 0), Dragon.GOLD_D)
        m.b((13, 5, 13), (0, 13, 0), G)
        m.b((9, 4, 9), (0, 17.5, 0), lt(G, 0.15))
        m.b((5, 3, 5), (0, 21, 0), lt(G, 0.3))
        for i, (x, y, z) in enumerate(((-6.6, 12, -2), (6.6, 14, 2), (2, 11.5, -6.6), (-2, 16.5, -4.6), (4, 17, 4))):
            Dragon.gem(m, x, y, z, 1.6, Dragon.GEM[i % 4])

    @staticmethod
    def ledge(m):
        # treasure chest on a coin pile
        G = Dragon.GOLD
        m.b((10, 1.6, 8), (0, 0.8, 0), G)
        m.b((7, 1.4, 5), (0.5, 2.3, 0.5), lt(G, 0.1))
        m.b((6, 3.4, 4), (0, 4.7, 0), (140, 80, 40))
        m.b((6.2, 0.6, 4.2), (0, 4.7, 0), G)
        m.b((6, 2, 4), (0, 7.4, 1), (160, 96, 50), rot=RX(-0.5))
        m.b((5, 1, 3), (0, 6.6, 0), (255, 240, 150), neon=True)
        Dragon.gem(m, -4, 2.4, -2.6, 1.4, Dragon.GEM[0])
        Dragon.gem(m, 4, 2.2, -2.8, 1.2, Dragon.GEM[1])

    @staticmethod
    def edge(m):
        # golden brazier torch
        m.b((2.4, 1, 2.4), (0, 0.5, 0), Dragon.GOLD_D)
        m.b((1, 7, 1), (0, 4.5, 0), Dragon.GOLD)
        m.b((3.4, 1.4, 3.4), (0, 8.7, 0), Dragon.GOLD)
        m.b((2, 2.4, 2), (0, 10.6, 0), (255, 150, 40), neon=True, rot=RY(PI / 4))
        m.b((1, 1.4, 1), (0, 12.4, 0), (255, 230, 120), neon=True)

    @staticmethod
    def small(m):
        # gem cluster
        m.b((4, 1, 4), (0, 0.5, 0), Dragon.JADE)
        for i, (x, z, s) in enumerate(((0, 0, 2.4), (1.6, 0.8, 1.4), (-1.4, -0.6, 1.6))):
            Dragon.gem(m, x, 1 + s * 0.7, z, s, Dragon.GEM[i])

    @staticmethod
    def finale(m):
        # crown monument in front of the end wall
        G = Dragon.GOLD
        m.stack([(60, 4, 20), (50, 4, 16)], 0, Dragon.JADE, shade_step=0.08)
        m.b((44, 10, 12), (0, 13, 0), G)
        for i in range(5):
            x = -18 + i * 9
            h = 14 if i % 2 == 0 else 10
            m.b((6, h, 8), (x, 18 + h / 2, 0), G if i % 2 else lt(G, 0.1))
            Dragon.gem(m, x, 18 + h + 2.4, 0, 3.6, Dragon.GEM[i % 4])
        m.b((44, 2, 12.4), (0, 9, 0), Dragon.RED)
        for x in (-12, 0, 12):
            Dragon.gem(m, x, 13, -6.4, 2.6, Dragon.GEM[(x // 12 + 1) % 4])
        m.b((50, 1, 1), (0, 4.5, -8.5), (255, 240, 150), neon=True)


THEMES_C = [Crystal, Coral, Sky, Moon, Dragon]
