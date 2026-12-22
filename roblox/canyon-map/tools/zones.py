"""Places where pets are caught, and the barriers between the worlds: CanyonMap/CatchZones. The worlds themselves are not changed.

CatchZones/World01..15
  Glade1..3     round glades in the middle of the three fields: coloured ground with a big paw, a shining edge, plants of this
                world around, an arch with a sign. Nothing here collides, except the posts of the arch and of the board.
                The centres and the radius are also in game/Config.lua (Config.Glades): the server keeps the pets there.
  Album         board with the eight pets of the world; the pictures are drawn by game/PlayClient on the part Grid
  Step          (worlds 2..15) the step up into the world: an earth face, a white line on its edge and an invisible ramp, so that
                nobody has to jump
  Barrier       (worlds 2..15) stands at the entrance of the world: Pylons stay, Field disappears for a player who has done
                the quest of the previous world. The text on the part Quest is written by game/PlayClient.
"""
import math
import random

from deco import THEMES
from farm import INK, disc, floating, sparkles, write
from kit import M, PI, dk, lt
from rbx import RX, RY, RZ, T, Node, part
from spawn_models import GOLD, GOLD_D, cyl
from terrain import FLOOR_STEP, PATH_HALF, WORLD_COUNT, floor_y, z0_of
from themes import WORLDS

CENTERS = (54, 124, 196)                  # from the start of a world
RADIUS = 23.0
BARRIER_Z = -1.6                          # from the start of the locked world

# ground, its light middle, spots, shining edge, wood of the arch, what lies on the ground
LOOK = (
    ((126, 212, 86), (166, 232, 112), (255, 240, 150), (255, 232, 110), (178, 118, 70), "petals"),
    ((150, 214, 110), (196, 236, 150), (255, 150, 186), (255, 120, 170), (170, 96, 88), "petals"),
    ((104, 170, 98), (142, 200, 120), (214, 190, 255), (196, 150, 255), (128, 92, 78), "rings"),
    ((120, 214, 226), (176, 238, 240), (255, 246, 206), (90, 220, 255), (196, 150, 98), "water"),
    ((226, 168, 74), (244, 200, 112), (232, 110, 52), (255, 170, 60), (140, 86, 54), "petals"),
    ((176, 220, 250), (220, 242, 255), (255, 255, 255), (130, 214, 255), (120, 140, 176), "ice"),
    ((92, 206, 190), (146, 232, 214), (255, 226, 150), (255, 206, 96), (196, 126, 78), "water"),
    ((74, 160, 78), (110, 194, 96), (190, 236, 120), (150, 255, 130), (110, 82, 60), "rings"),
    ((255, 178, 214), (255, 214, 234), (255, 255, 255), (255, 120, 190), (176, 108, 78), "swirl"),
    ((84, 62, 64), (112, 78, 72), (255, 130, 48), (255, 112, 40), (74, 60, 66), "lava"),
    ((126, 104, 206), (164, 144, 236), (150, 240, 255), (150, 240, 255), (92, 78, 140), "shards"),
    ((78, 186, 200), (130, 220, 222), (255, 170, 190), (120, 255, 240), (74, 126, 156), "water"),
    ((214, 230, 255), (244, 250, 255), (180, 214, 255), (160, 206, 255), (166, 178, 210), "rings"),
    ((140, 146, 170), (172, 178, 200), (110, 116, 140), (120, 240, 255), (92, 100, 128), "craters"),
    ((214, 74, 66), (240, 116, 84), (255, 214, 90), (255, 214, 90), (140, 36, 50), "tiles"),
)


def paw(node, y, cx, cz, k, color):
    """paw print on the ground"""
    disc(node, "Paw", cx, y, cz - 1.2 * k, 3.0 * k, 0.1, color, neon=False)
    disc(node, "Paw", cx - 1.7 * k, y, cz - 2.4 * k, 1.7 * k, 0.08, color, neon=False)
    disc(node, "Paw", cx + 1.7 * k, y, cz - 2.4 * k, 1.7 * k, 0.09, color, neon=False)
    for dx, dz, r in ((-4.3, 1.4, 1.3), (-1.6, 3.6, 1.5), (1.6, 3.6, 1.5), (4.3, 1.4, 1.3)):
        disc(node, "Paw", cx + dx * k, y, cz + dz * k, r * k, 0.1, color, neon=False)


def ground(node, F, z, look, rng):
    """layers of flat discs, the edge is wavy; every layer is a bit higher, so nothing flickers"""
    base, middle, spot, edge, _, kind = look
    for i in range(18):
        a = 2 * PI * i / 18
        disc(node, "Ground", math.sin(a) * 19.4, F, z + math.cos(a) * 19.4, 3.5 + 0.5 * (i % 2), 0.10 + 0.012 * (i % 2), dk(base, 0.10), neon=False)
    disc(node, "Ground", 0, F, z, 21.0, 0.16, base, neon=False)
    for i in range(12):
        a = 2 * PI * (i + 0.5) / 12
        disc(node, "Ground", math.sin(a) * 11.2, F, z + math.cos(a) * 11.2, 3.1, 0.205 + 0.012 * (i % 2), middle, neon=False)
    disc(node, "Ground", 0, F, z, 11.6, 0.26, middle, neon=False)
    paw(node, F + 0.26, 0, z, 1.25, lt(middle, 0.6))
    def around(n, r0, r1, start=0.0):
        for i in range(n):
            a = start + 2 * PI * i / n + rng.uniform(-0.12, 0.12)
            r = rng.uniform(r0, r1)
            yield i, math.sin(a) * r, z + math.cos(a) * r, a
    if kind == "petals":
        for i, x, zz, a in around(16, 13.2, 19.5):
            c = spot if i % 2 else lt(spot, 0.5)
            for k in range(4):
                part(node, "Petal", (0.9, 0.16, 0.9), T(x + math.sin(k * PI / 2 + a) * 0.6, F + 0.24, zz + math.cos(k * PI / 2 + a) * 0.6) * RY(a), c, collide=False)
            part(node, "Petal", (0.6, 0.26, 0.6), T(x, F + 0.27, zz) * RY(a), (255, 214, 80), collide=False)
    elif kind == "water":
        for i, x, zz, a in around(9, 14.5, 18.4):
            disc(node, "Foam", x, F, zz, rng.uniform(1.0, 1.9), 0.215 + 0.008 * (i % 3), lt(middle, 0.45), neon=False)
        for i, x, zz, a in around(8, 13.6, 18.8, 0.4):
            part(node, "Shell", (0.9, 0.4, 0.7), T(x, F + 0.36, zz) * RY(a), spot if i % 2 else lt(spot, 0.4), collide=False)
    elif kind == "ice":
        for i, x, zz, a in around(14, 13.4, 18.6):
            part(node, "Crack", (0.22, 0.1, rng.uniform(2.4, 5)), T(x, F + 0.18, zz) * RY(a + rng.uniform(-0.6, 0.6)), (255, 255, 255), collide=False)
        for i, x, zz, a in around(6, 17.0, 19.6, 0.3):
            disc(node, "Snow", x, F, zz, rng.uniform(1.4, 2.4), 0.24 + 0.01 * (i % 3), spot, neon=False)
    elif kind == "lava":
        for i, x, zz, a in around(14, 13.0, 17.6):
            for k, (w, h) in enumerate(((0.95, 0.06), (0.4, 0.09))):
                part(node, "Lava", (w, h, rng.uniform(3.6, 4.4)), T(x, F + 0.19 + 0.012 * (i % 3) + k * 0.03, zz) * RY(a + (0.7 if i % 2 else -0.5)), spot if k == 0 else (255, 214, 90), collide=False, neon=True)
        for i, x, zz, a in around(5, 15.0, 18.4, 0.5):
            disc(node, "Lava", x, F, zz, 1.7, 0.27, spot)
            disc(node, "Lava", x, F, zz, 1.0, 0.33, (255, 214, 90))
    elif kind == "shards":
        for i, x, zz, a in around(14, 13.4, 19.0):
            part(node, "Shard", (0.6, 0.5, 1.5), T(x, F + 0.3, zz) * RY(a) * RZ(PI / 4), spot if i % 2 else (255, 160, 236), collide=False, neon=True)
    elif kind == "craters":
        for i, x, zz, a in around(8, 14.6, 18.0):
            r = rng.uniform(1.3, 2.2)
            disc(node, "Crater", x, F, zz, r, 0.23, lt(base, 0.3), neon=False)
            disc(node, "Crater", x, F, zz, r * 0.68, 0.29, spot, neon=False)
    elif kind == "tiles":
        for i in range(16):
            a = 2 * PI * i / 16
            part(node, "Tile", (2.0, 0.12, 4.4), T(math.sin(a) * 16.2, F + 0.18, z + math.cos(a) * 16.2) * RY(a), spot if i % 2 else (255, 240, 180), collide=False)
            part(node, "Tile", (0.9, 0.14, 0.9), T(math.sin(a + PI / 16) * 18.6, F + 0.19, z + math.cos(a + PI / 16) * 18.6) * RY(a + PI / 4), (255, 214, 90), collide=False, neon=True)
    elif kind == "swirl":
        for i in range(20):
            a = 2 * PI * i / 20
            part(node, "Stripe", (1.7, 0.12, 6.2), T(math.sin(a) * 16.3, F + 0.17 + 0.012 * (i % 2), z + math.cos(a) * 16.3) * RY(a + 0.5), spot if i % 2 else (255, 130, 180), collide=False)
    else:
        for i, x, zz, a in around(11, 14.0, 18.6):
            r = rng.uniform(0.9, 1.8)
            disc(node, "Spot", x, F, zz, r, 0.21 + 0.01 * (i % 2), spot, neon=False)
            disc(node, "Spot", x, F, zz, r * 0.55, 0.26, lt(spot, 0.45), neon=False)


def arch(model, F, z, look, title, sub):
    """two posts with lanterns and a board; 14 studs to walk under"""
    edge, wood = look[3], look[4]
    m = M(model, "Arch", T(0, F, z))
    for s in (-1, 1):
        x = s * 13.5
        m.b((3.4, 1.0, 3.4), (x, 0.5, 0), dk(wood, 0.35))
        m.b((1.9, 15.0, 1.9), (x, 8.0, 0), wood)
        for y in (3.0, 8.0, 13.0):
            m.b((2.3, 0.6, 2.3), (x, y, 0), dk(wood, 0.3), plain=True)
        for i in range(5):                                                       # ribbon going around the post
            m.b((2.05, 0.42, 2.05), (x, 4.0 + i * 0.75, 0), edge if i % 2 else (255, 255, 255), rot=RZ(0.16), plain=True)
        m.b((2.7, 0.7, 2.7), (x, 15.8, 0), dk(wood, 0.35), plain=True)
        m.b((1.6, 1.7, 1.6), (x, 16.9, 0), lt(edge, 0.3), neon=True)
        m.b((2.3, 0.5, 2.3), (x, 18.0, 0), dk(wood, 0.35), plain=True)
        p = part(model, "PostCollider", (2.2, 16, 2.2), T(x, F + 8, z), (255, 255, 255), transparency=1.0)
        p.props["collide"] = True
    m.b((28.6, 1.1, 1.3), (0, 14.4, 0), dk(wood, 0.2), plain=True)
    m.b((19.6, 5.4, 1.0), (0, 17.3, 0), dk(wood, 0.35), plain=True)
    m.b((18.8, 4.6, 1.3), (0, 17.3, 0), INK, plain=True)
    write(m.b((18.2, 2.6, 1.6), (0, 18.1, 0), INK, name="Title", plain=True), title, lt(edge, 0.35))
    write(m.b((18.2, 1.5, 1.6), (0, 15.95, 0), INK, name="Sub", plain=True), sub)
    for i in range(7):                                                           # flags
        x = -10.8 + i * 3.6
        if abs(x) > 1:
            y = 13.6 - 0.5 * (i % 2)
            m.b((1.5, 1.0, 0.3), (x, y, 0), (edge, (255, 255, 255), look[2])[i % 3], plain=True)
            m.b((1.06, 1.06, 0.28), (x, y - 0.5, 0), (edge, (255, 255, 255), look[2])[i % 3], rot=RZ(PI / 4), plain=True)
    for s in (-1, 1):                                                            # paw on both ends of the board
        for dx, dy, d in ((0, -0.4, 1.3), (-0.75, 0.55, 0.62), (0, 0.85, 0.62), (0.75, 0.55, 0.62)):
            cyl(m, 0.5, d, (s * 11.4 + dx, 17.4 + dy, -0.4), edge, rot=RX(PI / 2))


def glade(node, w, index, look, theme, rng):
    F, z = floor_y(w), z0_of(w) + CENTERS[index]
    g = node.model("Glade%d" % (index + 1))
    ground(g, F, z, look, rng)
    edge = look[3]
    n = 40
    for i in range(n):                                                           # shining edge
        a = 2 * PI * i / n
        part(g, "Edge", (2 * RADIUS * math.tan(PI / n) + 0.1, 0.34, 0.7), T(math.sin(a) * RADIUS, F + 0.17, z + math.cos(a) * RADIUS) * RY(a), edge, collide=False, neon=True)
        if i % 5 == 0:
            m = M(g, "Lamp", T(math.sin(a) * (RADIUS + 1.6), F, z + math.cos(a) * (RADIUS + 1.6)) * RY(a), 1.0)
            if abs(math.sin(a)) > 0.3:
                m.b((1.3, 0.6, 1.3), (0, 0.3, 0), dk(look[4], 0.3), plain=True)
                m.b((0.6, 2.4, 0.6), (0, 1.6, 0), look[4], plain=True)
                m.b((1.1, 1.1, 1.1), (0, 3.2, 0), lt(edge, 0.25), rot=RY(PI / 4), neon=True)
                m.b((1.3, 0.3, 1.3), (0, 3.95, 0), dk(look[4], 0.3), plain=True)
            else:
                g.children.remove(m.node)
    # plants and stones of this world around the glade, the way through the middle stays open
    for i, a in enumerate((0.62, 1.12, 2.02, 2.52)):
        for s in (-1, 1):
            r = RADIUS + 2.6
            fn = theme.small if (i + (s > 0)) % 2 else theme.edge
            m = M(g, "Plant", T(math.sin(a) * r * s, F, z + math.cos(a) * r) * RY(s * a + PI), 0.62 if fn is theme.edge else 0.8)
            fn(m)
    arch(g, F, z - RADIUS - 2.2, look, ("БЛИЖНЯЯ ПОЛЯНА", "СРЕДНЯЯ ПОЛЯНА", "ДАЛЬНЯЯ ПОЛЯНА")[index],
         ("Обычные питомцы", "Редкие ходят чаще", "Самые редкие питомцы")[index])
    zone = part(g, "Zone", (RADIUS * 2, 1, RADIUS * 2), T(0, F + 0.6, z), (255, 255, 255), transparency=1.0, collide=False)
    spark = disc(g, "Sparkles", 0, F, z, RADIUS - 2, 0.05, edge, 0.999, neon=False)
    sparkles(spark, edge, 9, 3.4)
    return zone


def album(node, w, look, name):
    """board with the pets of this world"""
    s = 1 if w % 2 else -1
    F, z = floor_y(w), z0_of(w) + 20
    x = s * 21.5
    a = node.model("Album")
    m = M(a, "Frame", T(x, F, z) * RY(s * 0.22))
    wood, edge = look[4], look[3]
    for sx in (-1, 1):
        m.b((2.6, 0.9, 2.6), (sx * 7.6, 0.45, 0.4), dk(wood, 0.35))
        m.b((1.4, 15.2, 1.4), (sx * 7.6, 7.6, 0.5), wood)
        m.b((2.0, 0.6, 2.0), (sx * 7.6, 15.4, 0.5), dk(wood, 0.3), plain=True)
        m.b((1.2, 1.2, 1.2), (sx * 7.6, 16.3, 0.5), lt(edge, 0.3), rot=RY(PI / 4), neon=True)
    m.b((17.6, 10.6, 0.9), (0, 7.4, 0), dk(wood, 0.2), plain=True)
    m.b((16.8, 9.8, 1.2), (0, 7.4, 0), edge, plain=True)
    m.b((16.2, 9.2, 1.5), (0, 7.4, 0), (30, 34, 54), name="Grid", plain=True)
    m.b((15.0, 3.0, 1.2), (0, 13.6, 0), dk(wood, 0.35), plain=True)
    write(m.b((14.4, 2.3, 1.6), (0, 13.6, 0), INK, name="Title", plain=True), "МИР %d · %s" % (w, name.upper()), lt(edge, 0.35))
    p = part(a, "Collider", (16.6, 14, 2), T(x, F + 7, z) * RY(s * 0.22), (255, 255, 255), transparency=1.0)
    p.props["collide"] = True


def barrier(node, w, look, name):
    """closed way into the world w; looks at the player who comes from the world w - 1"""
    F, z = floor_y(w - 1), z0_of(w) + BARRIER_Z
    edge = look[3]
    top = node.model("Barrier")
    m = M(top, "Pylons", T(0, F, z))
    for s in (-1, 1):
        x = s * 39.6
        for i, (wd, h, y) in enumerate(((4.4, 2.0, 1.0), (3.2, 9.0, 6.5), (3.8, 1.2, 11.6), (3.0, 9.0, 16.7), (4.2, 1.6, 22.0))):
            m.b((wd, h, 2.6 if wd > 3.5 else 2.2), (x, y, 0), dk(look[4], (0.35, 0.1, 0.35, 0.1, 0.35)[i]))
        for y in (4.0, 6.5, 9.0, 14.4, 16.9, 19.4):
            m.b((1.2, 1.2, 0.5), (x, y, -1.1), edge, rot=RZ(PI / 4), neon=True)
        m.b((2.0, 2.0, 2.0), (x, 24.2, 0), lt(edge, 0.3), rot=RY(PI / 4), neon=True)
    field = top.model("Field")
    wall = part(field, "Wall", (84, 90, 1.6), T(0, F + 43, z), (255, 255, 255), transparency=1.0)
    wall.props["collide"] = True
    m = M(field, "Light", T(0, F, z))
    for i in range(8):                                                           # curtain of light
        p = m.b((9.7, 21.0, 0.3), (-33.95 + i * 9.7, 10.7, 0.04 * (i % 2)), edge if i % 2 else lt(edge, 0.35), neon=True, name="Curtain")
        p.props["transparency"] = 0.62 if i % 2 else 0.72
    for y in (0.3, 21.4):
        m.b((76, 0.6, 0.9), (0, y, 0), lt(edge, 0.4), neon=True)
    m = M(field, "Chains", T(0, F, z))
    for s in (-1, 1):                                                            # two chains crossing in the middle
        for i in range(19):
            k = -9 + i
            if abs(k) < 2:
                continue
            m.b((3.6, 1.3 if i % 2 else 0.6, 0.6 if i % 2 else 1.3), (k * 3.95, 10.9 + s * k * 1.02, -0.9 - 0.3 * (s > 0)), (170, 178, 200) if i % 2 else (112, 120, 146), rot=RZ(s * 0.253), plain=True)
    m = M(field, "Lock", T(0, F, z))
    m.b((10.4, 7.2, 2.2), (0, 9.2, -2.0), GOLD_D, plain=True)                     # padlock
    m.b((9.4, 8.0, 2.0), (0, 9.2, -2.0), GOLD_D, plain=True)
    m.b((8.8, 6.6, 2.6), (0, 9.2, -2.0), GOLD, plain=True)
    m.b((8.8, 1.0, 2.7), (0, 11.6, -2.0), (255, 238, 160), plain=True)
    for sx in (-1, 1):
        m.b((1.5, 4.4, 1.5), (sx * 2.9, 14.6, -2.0), (190, 198, 218), plain=True)
        m.b((1.5, 2.6, 1.5), (sx * 2.2, 17.0, -2.0), (190, 198, 218), rot=RZ(sx * 0.8), plain=True)
    m.b((3.4, 1.5, 1.5), (0, 17.75, -2.0), (190, 198, 218), plain=True)
    cyl(m, 0.5, 2.4, (0, 9.9, -3.3), INK, rot=RX(PI / 2))
    m.b((1.1, 2.6, 0.5), (0, 8.4, -3.3), INK, plain=True)
    m = M(field, "Board", T(0, F, z))
    m.b((41, 7.6, 1.2), (0, 26.4, -1.0), dk(look[4], 0.35), plain=True)
    m.b((40, 6.6, 1.5), (0, 26.4, -1.0), edge, plain=True)
    m.b((39.2, 5.8, 1.8), (0, 26.4, -1.0), INK, plain=True)
    write(m.b((38, 3.2, 2.1), (0, 27.6, -1.0), INK, name="Title", plain=True), "МИР %d · %s" % (w, name.upper()), lt(edge, 0.35))
    write(m.b((38, 1.9, 2.1), (0, 24.7, -1.0), INK, name="Quest", plain=True), "Закрыто: сначала выполни задание мира %d" % (w - 1))
    for sx in (-1, 1):
        m.b((1.0, 3.4, 0.8), (sx * 16, 22.8, -1.0), dk(look[4], 0.2), plain=True)


def step(node, w):
    """the step up between two worlds"""
    lo, hi, z = floor_y(w - 1), floor_y(w), z0_of(w)
    s = node.model("Step")
    dirt = WORLDS[w - 1][4][0]
    part(s, "Face", (PATH_HALF * 2, FLOOR_STEP - 0.45, 0.3), T(0, (lo + hi - 0.45) / 2, z - 0.15), dirt, collide=False)
    part(s, "Line", (PATH_HALF * 2, 0.22, 0.8), T(0, hi + 0.11, z + 0.4), (255, 255, 255), collide=False, neon=True)
    ramp = part(s, "Ramp", (PATH_HALF * 2, FLOOR_STEP, 4), T(0, (lo + hi) / 2, z - 2), (255, 255, 255), transparency=1.0, wedge=True)
    ramp.props["collide"] = True


def build_zones():
    root = Node("Folder", "CatchZones")
    for w in range(1, WORLD_COUNT + 1):
        node = root.folder("World%02d" % w)
        look, theme, name = LOOK[w - 1], THEMES[w - 1], WORLDS[w - 1][2]
        rng = random.Random(500 + w)
        for i in range(3):
            glade(node, w, i, look, theme, rng)
        album(node, w, look, name)
        if w > 1:
            step(node, w)
            barrier(node, w, look, name)
    return root


if __name__ == "__main__":
    from rbx import iter_parts
    root = build_zones()
    for f in root.children:
        print(f.name, [(m.name, len(iter_parts(m))) for m in f.children])
    print(len(iter_parts(root)))
