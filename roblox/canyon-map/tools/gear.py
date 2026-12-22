"""Guns, ropes and baits: Tools made of ordinary Parts, in the same space as weapons.py.

The fist is in (0, 0, 0). Guns and ropes lie along -Z (forward), baits stand on the hand. Their flat side looks to
+X / -X, this is what the pictures of the shop show.
Parts called Glow are Neon.
"""
import math

from spawn_models import FIX
from weapons import Weapon, turn


def lt(c, k=0.3): return tuple(int(round(v + (255 - v) * k)) for v in c)
def dk(c, k=0.3): return tuple(int(round(v * (1 - k))) for v in c)


WOOD, WOOD_D, WOOD_L = (168, 104, 60), (112, 68, 44), (206, 144, 90)
STEEL, STEEL_D, STEEL_L = (150, 160, 184), (92, 100, 126), (206, 214, 230)
GOLD, GOLD_D, INK = (255, 206, 72), (212, 146, 40), (38, 34, 52)
LEATHER, RED = (120, 70, 46), (226, 62, 58)


def gun(name, tip, accent):
    return Weapon(name, tip, accent)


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


def grip(w, main, wrap, bend=-16, y=-0.12, h=0.95, d=0.44, plate=None):
    """handle under the fist with bands, a butt plate and rivets"""
    r = turn("x", bend)
    k = math.tan(math.radians(bend))
    w.bevel(0.36, d, h, 0.08, (0, y, 0.06), main, "y", "Grip") if bend == 0 else w.box((0.36, h, d), (0, y, 0.06), main, r, "Grip")
    for i in range(3):
        o = -0.28 + i * 0.24
        w.box((0.41, 0.11, d + 0.05), (0, y + o, 0.06 + k * o), wrap, r, "Wrap")
    o = -h / 2 - 0.02
    w.box((0.44, 0.13, d + 0.1), (0, y + o, 0.06 + k * o), plate or GOLD, r, "Butt")


def trigger(w, y, z, color=INK, guard=STEEL_D):
    w.box((0.09, 0.26, 0.10), (0, y - 0.10, z), color, turn("x", 22), "Trigger")
    curve(w, ((y, z + 0.26), (y - 0.30, z + 0.20), (y - 0.36, z - 0.10), (y - 0.20, z - 0.32), (y + 0.02, z - 0.36)), 0.08, guard, "Guard", thick=0.13)


def slingshot():
    w = gun("Рогатка", "Стреляет камешками. Попал — питомец устал. С неё всё начинается.", (255, 120, 92))
    BARK, L = (150, 90, 50), (196, 132, 78)
    # handle: carved wood in a leather wrap
    w.bevel(0.36, 0.40, 1.25, 0.09, (0, -0.12, 0), BARK, "y", "Grip")
    for i in range(4):
        w.box((0.42, 0.13, 0.47), (0, -0.42 + i * 0.21, 0), LEATHER if i % 2 else dk(LEATHER, 0.25), turn("x", 14 if i % 2 else -14), "Wrap")
    w.bevel(0.44, 0.50, 0.16, 0.1, (0, -0.80, 0), GOLD, "y", "Cap")
    w.box((0.46, 0.16, 0.16), (0, -0.80, 0), RED, turn("x", 45), "Gem")
    w.box((0.46, 0.12, 0.52), (0, 0.44, 0), GOLD, name="Collar")
    w.box((0.40, 0.42, 0.56), (0, 0.66, 0), BARK, name="Fork")
    w.gem(0.19, 0.68, 0, (110, 226, 255), GOLD, 0.42)
    # two bent horns
    for s in (-1, 1):
        curve(w, ((0.72, s * 0.14), (1.02, s * 0.46), (1.40, s * 0.66), (1.84, s * 0.66)), (0.38, 0.35, 0.32), BARK, "Fork", thick=0.32)
        curve(w, ((0.80, s * 0.12), (1.06, s * 0.38), (1.40, s * 0.56), (1.76, s * 0.56)), (0.14, 0.13, 0.12), L, "Fork", thick=0.38)
        w.box((0.38, 0.13, 0.40), (0, 1.66, s * 0.66), GOLD, name="Band")
        w.bevel(0.40, 0.42, 0.24, 0.09, (0, 1.98, s * 0.66), RED, "y", "Tip")
        w.box((0.44, 0.09, 0.09), (0, 1.66, s * 0.66), INK, turn("x", 45), "Rivet")
        # stretched rubber: two bands on every side, a bit lower in the middle
        for x in (-0.16, 0.16):
            curve(w, ((1.80, s * 0.62), (1.58, s * 0.36), (1.42, s * 0.16)), (0.11, 0.10), (255, 176, 96), "Band", x, thick=0.07)
    # pouch with a shining stone
    w.box((0.46, 0.46, 0.46), (0, 1.38, 0), dk(LEATHER, 0.3), turn("x", 45), "Pouch")
    w.bevel(0.52, 0.36, 0.36, 0.09, (0, 1.42, 0), (150, 226, 255), name="Glow")
    # feathers on a string
    for i, (c, a) in enumerate((((112, 206, 92), 16), ((255, 206, 72), -8))):
        w.box((0.07, 0.52, 0.17), (0.24, 0.16 - i * 0.05, 0.22 - i * 0.24), c, turn("x", a), "Feather")
        w.box((0.09, 0.14, 0.09), (0.24, 0.42, 0.18 - i * 0.14), GOLD_D, name="Bead")
    return w


def crossbow():
    w = gun("Арбалет", "Тугая тетива и меткий болт.", (118, 176, 96))
    G = (92, 176, 104)
    grip(w, WOOD_D, LEATHER, -14)
    trigger(w, 0.34, -0.28)
    # stock and rail
    w.bevel(0.44, 0.46, 2.5, 0.1, (0, 0.55, -0.65), WOOD, name="Rail")
    w.box((0.50, 0.12, 2.3), (0, 0.80, -0.72), STEEL_D, name="Rail")
    w.box((0.18, 0.08, 2.3), (0, 0.88, -0.72), STEEL_L, name="Rail")
    for z in (-1.55, -0.55, 0.35):
        w.box((0.50, 0.50, 0.12), (0, 0.55, z), GOLD, name="Band")
    w.poly(((0.76, 0.45), (0.34, 0.45), (0.02, 1.66), (0.80, 1.66)), 0.36, WOOD, name="Stock")
    w.poly(((0.62, 0.62), (0.46, 0.62), (0.26, 1.48), (0.62, 1.48)), 0.42, WOOD_L, name="Stock")
    w.box((0.42, 0.86, 0.16), (0, 0.42, 1.72), G, name="Stock")
    # bow: three bent pieces to every side, wheels on the ends, two strings
    w.bevel(0.72, 0.52, 0.42, 0.12, (0, 0.66, -1.92), STEEL_D, name="Bow")
    w.box((0.30, 0.30, 0.50), (0, 0.66, -1.98), GOLD, turn("z", 45), "Bow")
    for s in (-1, 1):
        for x, z, L, a, h in ((0.58, -1.86, 0.62, -8, 0.36), (1.06, -1.68, 0.56, -32, 0.31), (1.43, -1.36, 0.50, -52, 0.26)):
            w.box((L, h, 0.20), (s * x, 0.66, z), G if x > 0.6 else STEEL, turn("y", s * a), "Bow")
            q = math.radians(a)
            w.box((L * 0.8, h + 0.05, 0.10), (s * (x + math.sin(q) * 0.08), 0.66, z - math.cos(q) * 0.08), lt(G, 0.4) if x > 0.6 else STEEL_L, turn("y", s * a), "Bow")
        w.box((0.26, 0.42, 0.26), (s * 1.60, 0.66, -1.12), GOLD, turn("y", 45), "Wheel")
        w.box((1.68, 0.07, 0.07), (s * 0.80, 0.90, -0.66), (250, 246, 230), turn("y", -s * 33), "String")
    # bolt with a green head
    w.box((0.13, 0.13, 2.0), (0, 0.98, -1.2), WOOD_L, name="Bolt")
    w.poly(((0.78, -2.15), (1.18, -2.15), (0.98, -2.80)), 0.14, (160, 255, 120), name="Glow")
    w.box((0.32, 0.12, 0.28), (0, 0.98, -2.10), GOLD, name="Bolt")
    for a in (45, -45):
        w.box((0.05, 0.36, 0.42), (0, 0.98, -0.30), RED, turn("z", a), "Feather")
    # sight and spare bolts under the rail
    w.box((0.18, 0.24, 0.16), (0, 0.98, 0.24), STEEL_D, name="Sight")
    w.bevel(0.30, 0.32, 0.80, 0.08, (0, 1.22, 0.24), INK, name="Sight")
    w.box((0.22, 0.22, 0.06), (0, 1.22, 0.65), (120, 240, 255), name="Glow")
    w.box((0.36, 0.38, 0.10), (0, 1.22, -0.16), GOLD, name="Sight")
    for i in range(3):
        w.box((0.54, 0.09, 0.62), (0, 0.42 + i * 0.13, -1.05), (232, 190, 130) if i % 2 else WOOD_D, name="Quiver")
    return w


def shotgun():
    w = gun("Дробовик", "Бьёт широко: задевает сразу трёх питомцев.", (240, 150, 60))
    BODY, D, L = (78, 84, 108), (50, 54, 74), (124, 132, 160)
    O = (255, 138, 44)
    grip(w, WOOD, WOOD_D, -20, plate=BODY)
    trigger(w, 0.34, -0.34)
    # receiver: cut edges, golden plate, ejector window
    w.bevel(0.54, 0.72, 1.35, 0.12, (0, 0.64, -0.22), BODY, name="Body")
    w.box((0.60, 0.24, 0.78), (0, 0.70, -0.24), GOLD, name="Plate")
    w.box((0.64, 0.13, 0.13), (0, 0.70, -0.48), RED, turn("x", 45), "Plate")
    w.box((0.64, 0.10, 0.36), (0, 0.70, -0.12), GOLD_D, name="Plate")
    w.box((0.58, 0.16, 0.42), (0, 0.42, 0.16), D, name="Body")
    w.box((0.60, 0.80, 0.12), (0, 0.64, 0.42), O, name="Band")
    # stock: two woods, a cheek rest, a soft red end
    w.poly(((0.94, 0.46), (0.34, 0.46), (-0.12, 1.95), (0.74, 1.95)), 0.42, WOOD, name="Stock")
    w.poly(((0.74, 0.62), (0.50, 0.62), (0.16, 1.72), (0.56, 1.72)), 0.48, WOOD_L, name="Stock")
    w.box((0.30, 0.16, 0.90), (0, 0.92, 1.30), WOOD_D, turn("x", 8), "Stock")
    w.box((0.48, 0.98, 0.16), (0, 0.30, 2.02), RED, name="Stock")
    w.box((0.50, 1.02, 0.07), (0, 0.30, 1.91), INK, name="Stock")
    # two thick barrels one over the other, a rib with teeth, a wide muzzle
    w.bevel(0.42, 0.42, 2.55, 0.11, (0, 0.84, -2.05), L, name="Barrel")
    w.bevel(0.36, 0.36, 2.35, 0.09, (0, 0.44, -1.95), D, name="Barrel")
    w.box((0.16, 0.09, 2.40), (0, 1.09, -2.05), D, name="Rib")
    for i in range(6):
        w.box((0.20, 0.09, 0.10), (0, 1.14, -1.15 - i * 0.36), BODY, name="Rib")
    w.bevel(0.58, 0.58, 0.36, 0.14, (0, 0.84, -3.28), O, name="Muzzle")
    w.box((0.34, 0.34, 0.06), (0, 0.84, -3.47), INK, name="Muzzle")
    for z in (-3.02, -2.62):
        w.box((0.48, 0.90, 0.11), (0, 0.66, z), BODY, name="Band")
    w.box((0.14, 0.24, 0.14), (0, 1.24, -3.24), (255, 96, 80), name="Glow")
    # pump
    w.bevel(0.54, 0.50, 1.05, 0.11, (0, 0.40, -1.72), WOOD, name="Pump")
    for i in range(4):
        w.box((0.60, 0.40, 0.11), (0, 0.40, -1.36 - i * 0.24), WOOD_D, name="Pump")
    # shells on the side, brass below
    for i in range(4):
        z = 0.82 + i * 0.22
        w.box((0.56, 0.30, 0.15), (0, 0.55 - i * 0.05, z), RED, name="Shell")
        w.box((0.58, 0.11, 0.17), (0, 0.36 - i * 0.05, z), GOLD, name="Shell")
    return w


def blaster():
    w = gun("Плазменный бластер", "Луч бьёт далеко и ни за что не цепляется.", (92, 226, 255))
    A, B, C, P = (240, 244, 254), (66, 76, 124), (92, 236, 255), (255, 92, 168)
    grip(w, B, INK, -16, plate=C)
    trigger(w, 0.34, -0.30, P, B)
    # white shell with a seam, a window with plasma inside
    w.bevel(0.66, 0.84, 1.55, 0.18, (0, 0.72, -0.05), A, name="Body")
    w.bevel(0.56, 0.66, 0.60, 0.14, (0, 0.72, -1.02), B, name="Body")
    w.box((0.70, 0.36, 0.92), (0, 0.74, -0.10), INK, name="Window")
    for i in range(3):
        w.box((0.73, 0.24, 0.20), (0, 0.74, 0.18 - i * 0.28), C if i % 2 == 0 else (200, 250, 255), turn("x", 18), "Glow")
    w.box((0.69, 0.08, 1.45), (0, 0.42, -0.05), P, name="Line")
    # back: battery and a short stock
    w.bevel(0.52, 0.60, 0.40, 0.12, (0, 0.72, 0.92), B, name="Back")
    w.box((0.42, 0.34, 0.16), (0, 0.72, 1.18), C, name="Glow")
    curve(w, ((0.92, 0.96), (0.98, 1.42), (0.62, 1.72), (0.06, 1.66)), (0.17, 0.17, 0.19), A, "Stock", thick=0.24)
    curve(w, ((0.46, 0.98), (0.20, 1.34), (0.06, 1.66)), 0.14, B, "Stock", thick=0.20)
    # barrel: a shining core between three rails and coils that grow smaller
    w.box((0.26, 0.26, 1.75), (0, 0.72, -2.05), (190, 250, 255), name="Glow")
    for y in (0.42, 1.02):
        w.box((0.20, 0.12, 1.55), (0, y, -1.95), A, turn("x", 4 if y < 0.7 else -4), "Rail")
    for i in range(4):
        s = 0.78 - i * 0.09
        w.bevel(s, s, 0.15, s * 0.28, (0, 0.72, -1.42 - i * 0.36), B if i % 2 else C, name="Ring")
    w.bevel(0.56, 0.56, 0.24, 0.16, (0, 0.72, -2.92), A, name="Muzzle")
    w.box((0.32, 0.32, 0.10), (0, 0.72, -3.06), C, turn("z", 45), "Glow")
    # scope, wings, a cell under the barrel
    w.box((0.18, 0.20, 0.50), (0, 1.22, -0.10), B, name="Sight")
    w.bevel(0.34, 0.34, 0.92, 0.09, (0, 1.44, -0.14), A, name="Sight")
    w.box((0.38, 0.38, 0.14), (0, 1.44, -0.46), P, name="Sight")
    w.box((0.24, 0.24, 0.06), (0, 1.44, -0.62), C, name="Glow")
    w.poly(((1.10, 0.35), (1.10, 0.95), (1.62, 1.18)), 0.14, P, name="Fin")
    w.poly(((0.34, -0.72), (0.34, -1.20), (-0.18, -1.26)), 0.14, P, name="Fin")
    w.bevel(0.32, 0.34, 0.62, 0.08, (0, 0.22, -1.06), INK, name="Cell")
    w.box((0.36, 0.16, 0.44), (0, 0.22, -1.06), C, name="Glow")
    return w


def dragon_cannon():
    w = gun("Драконья пушка", "Рычит огнём и задевает всех вокруг цели.", (255, 96, 60))
    R, D, Y, L = (224, 54, 50), (138, 28, 44), (255, 208, 80), (255, 118, 84)
    grip(w, D, INK, -16, d=0.48)
    trigger(w, 0.30, -0.36, Y, GOLD_D)
    # body: scales in rows, a light belly, golden rings
    w.bevel(1.00, 1.02, 1.95, 0.24, (0, 0.90, 0.10), R, name="Body")
    w.box((0.62, 0.20, 1.85), (0, 0.42, 0.10), (255, 224, 150), name="Belly")
    for i in range(4):
        for j in range(2):
            w.box((1.05, 0.22, 0.22), (0, 0.80 + j * 0.28, 0.72 - i * 0.40 - j * 0.20), L if (i + j) % 2 else D, turn("x", 45), "Scale")
    for z in (0.98, -0.88):
        w.bevel(1.12, 1.14, 0.17, 0.28, (0, 0.90, z), Y, name="Ring")
    w.gem(0.26, 0.92, 0.98, (120, 240, 255), GOLD_D, 1.14)
    # tail as a stock
    curve(w, ((0.92, 1.06), (0.90, 1.46), (1.12, 1.80), (1.52, 1.98)), (0.62, 0.46, 0.32), R, "Tail", second=D)
    w.poly(((1.44, 1.78), (1.62, 2.24), (2.12, 1.98)), 0.20, Y, name="Tail")
    # crest
    for z, h in ((0.70, 0.36), (0.26, 0.48), (-0.18, 0.56), (-0.62, 0.48)):
        w.poly(((1.38, z - 0.20), (1.38, z + 0.22), (1.38 + h, z + 0.32)), 0.18, Y, name="Spike")
    # head
    w.bevel(1.10, 0.60, 0.95, 0.18, (0, 1.32, -1.40), R, name="Head")
    w.bevel(0.92, 0.44, 0.78, 0.14, (0, 1.22, -2.10), R, name="Head")
    w.box((0.96, 0.12, 0.70), (0, 1.02, -2.08), L, name="Head")
    w.box((0.98, 0.26, 1.35), (0, 0.44, -1.72), D, turn("x", 13), "Jaw")
    w.box((0.80, 0.12, 1.15), (0, 0.60, -1.72), (255, 150, 130), turn("x", 13), "Jaw")
    for s in (-1, 1):
        w.box((0.16, 0.20, 0.22), (s * 0.26, 1.48, -2.42), D, name="Nose")
        w.box((0.12, 0.32, 0.38), (s * 0.55, 1.42, -1.62), (255, 246, 160), name="Glow")
        w.box((0.15, 0.32, 0.13), (s * 0.56, 1.42, -1.66), INK, name="Eye")
        w.box((0.24, 0.13, 0.62), (s * 0.50, 1.66, -1.62), D, turn("x", -14), "Brow")
        curve(w, ((1.56, -1.16), (1.88, -0.72), (2.00, -0.24)), (0.28, 0.20), Y, "Horn", s * 0.40)
        for z in (-2.36, -2.06, -1.74):
            w.box((0.13, 0.26, 0.15), (s * 0.40, 0.92, z), (255, 252, 240), name="Tooth")
        w.box((0.13, 0.24, 0.15), (s * 0.40, 0.76, -2.20), (255, 252, 240), name="Tooth")
        # folded wings on the sides
        w.poly(((1.20, -0.55), (0.62, 0.10), (1.72, 0.92)), 0.10, D, s * 0.58, "Wing")
        w.poly(((1.16, -0.40), (0.76, 0.12), (1.52, 0.72)), 0.16, (255, 150, 60), s * 0.58, "Wing")
    # fire in the mouth
    w.box((0.66, 0.34, 0.80), (0, 0.80, -1.62), (255, 122, 44), name="Glow")
    w.box((0.46, 0.26, 0.60), (0, 0.80, -2.02), (255, 196, 70), name="Glow")
    w.box((0.26, 0.26, 0.42), (0, 0.80, -2.42), (255, 246, 180), turn("x", 45), "Glow")
    return w


def bow():
    w = gun("Лук", "Лёгкий и точный. Стрела летит дальше камешка.", (126, 206, 96))
    W1, W2, G, G2 = (150, 88, 50), (206, 144, 86), (96, 190, 88), (58, 134, 70)
    w.bevel(0.36, 0.40, 0.80, 0.09, (0, 0, 0), LEATHER, "y", "Grip")
    for y in (-0.26, 0.0, 0.26):
        w.box((0.41, 0.11, 0.45), (0, y, 0), dk(LEATHER, 0.35), turn("x", 14), "Wrap")
    w.gem(0.17, 0.0, -0.05, (120, 240, 255), GOLD, 0.40)
    for s in (-1, 1):
        # a bent limb that gets thinner, a light line on it, a horn on the end
        curve(w, ((s * 0.42, 0.02), (s * 0.86, -0.16), (s * 1.34, -0.14), (s * 1.80, 0.10), (s * 2.14, 0.48), (s * 2.42, 0.52)), (0.40, 0.36, 0.31, 0.26, 0.22), W1, "Limb", thick=0.30)
        curve(w, ((s * 0.60, 0.00), (s * 0.92, -0.08), (s * 1.34, -0.05), (s * 1.74, 0.16)), (0.15, 0.13, 0.11), W2, "Limb", thick=0.37)
        w.box((0.42, 0.15, 0.50), (0, s * 0.47, 0.0), GOLD, name="Band")
        w.box((0.38, 0.13, 0.42), (0, s * 1.10, -0.16), G, name="Band")
        w.box((0.36, 0.12, 0.38), (0, s * 1.56, -0.03), G2, turn("x", s * -28), "Band")
        w.bevel(0.30, 0.30, 0.26, 0.07, (0, s * 2.48, 0.54), GOLD, "y", "Tip")
        # stretched string
        curve(w, ((s * 2.30, 0.54), (s * 0.12, 1.30)), 0.07, (250, 246, 230), "String")
        # leaves near the grip
        w.box((0.20, 0.34, 0.34), (0.18, s * 0.66, -0.24), G, turn("x", 45), "Leaf")
        w.box((0.24, 0.08, 0.36), (0.18, s * 0.66, -0.24), G2, turn("x", 45), "Leaf")
    # arrow with a shining head and red feathers
    w.box((0.12, 0.12, 2.9), (0, 0.10, -0.14), W2, name="Arrow")
    w.poly(((-0.14, -1.55), (0.34, -1.55), (0.10, -2.18)), 0.15, (170, 255, 130), name="Glow")
    w.box((0.20, 0.30, 0.14), (0, 0.10, -1.52), GOLD, name="Arrow")
    for a in (45, -45):
        w.box((0.05, 0.40, 0.46), (0, 0.10, 0.98), RED, turn("z", a), "Feather")
        w.box((0.06, 0.34, 0.12), (0, 0.10, 0.70), (255, 255, 255), turn("z", a), "Feather")
    return w


def snowblaster():
    w = gun("Снежкомёт", "Снежки летят очередью: быстро и холодно.", (126, 214, 255))
    A, B, D, S = (96, 176, 250), (238, 246, 255), (48, 86, 176), (255, 255, 255)
    grip(w, D, INK, -14, plate=(255, 150, 60))
    trigger(w, 0.32, -0.32, (255, 150, 60), D)
    # body: blue shell with white sides and an orange line
    w.bevel(0.80, 0.90, 1.70, 0.20, (0, 0.78, -0.10), A, name="Body")
    w.box((0.86, 0.34, 1.20), (0, 0.70, -0.10), B, name="Body")
    w.box((0.89, 0.09, 1.46), (0, 0.48, -0.10), (255, 150, 60), name="Line")
    for a in (0, 60, 120):                                             # snowflake on both sides
        w.box((0.92, 0.50, 0.08), (0, 0.72, 0.18), A, turn("x", a), "Flake")
    w.bevel(0.62, 0.70, 0.34, 0.14, (0, 0.76, 0.88), D, name="Back")
    curve(w, ((0.92, 0.98), (0.90, 1.44), (0.42, 1.72), (-0.02, 1.62)), (0.24, 0.24, 0.22), A, "Stock", thick=0.31)
    w.box((0.42, 0.82, 0.18), (0, 0.38, 1.80), D, name="Stock")
    # barrel: three rings that grow to a wide muzzle, snow inside
    w.bevel(0.60, 0.60, 1.30, 0.16, (0, 0.80, -1.50), B, name="Barrel")
    for i, z in enumerate((-1.12, -1.52, -1.92)):
        s = 0.72 + i * 0.05
        w.bevel(s, s, 0.16, 0.2, (0, 0.80, z), A if i % 2 else D, name="Ring")
    w.bevel(1.04, 1.04, 0.42, 0.28, (0, 0.80, -2.32), A, name="Muzzle")
    w.bevel(0.86, 0.86, 0.10, 0.24, (0, 0.80, -2.55), D, name="Muzzle")
    w.box((0.46, 0.46, 0.26), (0, 0.80, -2.58), S, turn("z", 45), "Glow")
    for dz, dy in ((-2.18, 1.30), (-2.44, 1.27), (-2.32, 1.38)):       # snow lies on the muzzle
        w.box((0.44, 0.18, 0.30), (0, dy, dz), S, turn("x", 10 if dy < 1.3 else -8), "Snow")
    # hopper with snowballs
    w.bevel(0.58, 0.34, 0.62, 0.12, (0, 1.32, -0.20), D, name="Neck")
    w.poly(((1.42, -0.52), (1.42, 0.14), (2.02, 0.46), (2.02, -0.84)), 0.78, (176, 226, 255), name="Hopper")
    w.box((0.92, 0.14, 1.44), (0, 2.04, -0.19), (255, 150, 60), name="Hopper")
    for x, y, z, s in ((0.14, 2.28, -0.58, 0.46), (-0.12, 2.30, -0.12, 0.52), (0.12, 2.26, 0.30, 0.44), (0.0, 2.58, -0.32, 0.42), (0.04, 2.56, 0.08, 0.38)):
        w.bevel(s, s, s, s * 0.26, (x, y, z), S if s > 0.43 else (226, 242, 255), name="Snowball")
    # pump under the barrel
    w.bevel(0.46, 0.42, 0.80, 0.11, (0, 0.32, -1.42), (255, 150, 60), name="Pump")
    for i in range(3):
        w.box((0.52, 0.34, 0.09), (0, 0.32, -1.18 - i * 0.24), dk((255, 150, 60), 0.25), name="Pump")
    return w


def flamethrower():
    w = gun("Огнемёт", "Струя огня задевает троих сразу. Держись поближе.", (255, 138, 44))
    M1, M2, R, Y = (74, 78, 98), (118, 126, 150), (226, 62, 52), (255, 206, 72)
    grip(w, M1, INK, -16, plate=R)
    trigger(w, 0.30, -0.34, Y, M1)
    # body with rivets and danger stripes
    w.bevel(0.62, 0.72, 1.60, 0.14, (0, 0.70, -0.16), M2, name="Body")
    w.box((0.68, 0.26, 1.10), (0, 0.72, -0.10), INK, name="Plate")
    for i in range(4):
        w.box((0.71, 0.27, 0.13), (0, 0.72, 0.32 - i * 0.28), Y, turn("x", 28), "Stripe")
    for z in (-0.86, 0.56):
        w.bevel(0.72, 0.82, 0.14, 0.18, (0, 0.70, z), M1, name="Ring")
    # two fuel tanks on the back, tied together
    for y, c in ((1.02, R), (0.34, dk(R, 0.12))):
        w.bevel(0.62, 0.62, 1.24, 0.18, (0, y, 1.32), c, name="Tank")
        w.bevel(0.44, 0.44, 0.18, 0.12, (0, y, 2.02), M2, name="Tank")
        w.box((0.65, 0.12, 1.00), (0, y + 0.10, 1.32), lt(c, 0.4), name="Shine")
    for z in (0.96, 1.66):
        w.box((0.68, 1.34, 0.12), (0, 0.68, z), M1, name="Band")
    w.box((0.70, 0.36, 0.36), (0, 1.02, 1.32), Y, turn("x", 45), "Sign")
    w.box((0.73, 0.16, 0.16), (0, 1.02, 1.32), R, turn("x", 45), "Sign")
    # gauge on the top, a hose from the tank to the barrel
    w.box((0.22, 0.26, 0.22), (0, 1.16, -0.30), M1, name="Gauge")
    w.bevel(0.44, 0.50, 0.46, 0.13, (0, 1.42, -0.30), Y, name="Gauge")
    w.box((0.48, 0.32, 0.30), (0, 1.42, -0.30), (250, 250, 255), name="Gauge")
    w.box((0.51, 0.24, 0.07), (0, 1.45, -0.30), R, turn("x", -40), "Gauge")
    curve(w, ((0.10, 0.78), (-0.12, 0.44), (0.02, -0.72), (0.20, -1.20), (0.46, -1.52)), 0.17, INK, "Hose", second=M1)
    # barrel with holes and a glowing nozzle
    w.bevel(0.42, 0.42, 1.60, 0.11, (0, 0.72, -1.70), M1, name="Barrel")
    for i in range(4):
        w.box((0.47, 0.17, 0.17), (0, 0.72, -1.20 - i * 0.30), (255, 140, 50), turn("x", 45), "Glow")
    w.bevel(0.70, 0.70, 0.42, 0.18, (0, 0.72, -2.58), M2, name="Nozzle")
    w.bevel(0.78, 0.78, 0.10, 0.2, (0, 0.72, -2.78), Y, name="Nozzle")
    # pilot light and the flame itself
    w.box((0.14, 0.14, 0.80), (0, 1.14, -2.50), M2, name="Pilot")
    w.box((0.18, 0.22, 0.22), (0, 1.16, -2.96), (120, 220, 255), turn("x", 45), "Glow")
    for z, s, c in ((-2.98, 0.52, (255, 96, 36)), (-3.30, 0.42, (255, 150, 44)), (-3.58, 0.30, (255, 214, 84)), (-3.80, 0.18, (255, 246, 190))):
        w.box((s, s, s), (0, 0.72 + (-2.98 - z) * 0.12, z), c, turn("x", 45), "Glow")
    return w


def laser_rifle():
    w = gun("Лазерная винтовка", "Бьёт через всю поляну. Цель даже не услышит.", (190, 96, 255))
    A, B, V, G = (46, 42, 72), (92, 84, 138), (198, 104, 255), (150, 255, 90)
    grip(w, A, INK, -16, plate=G)
    trigger(w, 0.30, -0.34, G, B)
    # receiver: dark shell, violet sides, a green core seen through three windows
    w.bevel(0.56, 0.70, 1.90, 0.15, (0, 0.68, -0.30), A, name="Body")
    w.box((0.61, 0.22, 1.70), (0, 0.80, -0.30), V, name="Body")
    w.box((0.64, 0.24, 1.00), (0, 0.56, -0.26), INK, name="Window")
    for i in range(3):
        w.box((0.67, 0.15, 0.22), (0, 0.56, 0.06 - i * 0.32), G, turn("x", 20), "Glow")
    # skeleton stock
    curve(w, ((0.86, 0.62), (0.88, 1.30), (0.80, 1.96)), (0.24, 0.24), A, "Stock", thick=0.30)
    curve(w, ((0.44, 0.62), (0.10, 1.20), (-0.06, 1.94)), (0.20, 0.20), B, "Stock", thick=0.26)
    w.box((0.36, 1.18, 0.20), (0, 0.38, 2.02), V, name="Stock")
    w.box((0.40, 1.02, 0.09), (0, 0.38, 2.14), INK, name="Stock")
    w.box((0.34, 0.14, 0.80), (0, 1.02, 1.32), V, name="Cheek")
    # long barrel: two rails with a beam between them, violet clamps
    for y in (0.92, 0.48):
        w.box((0.26, 0.16, 2.70), (0, y, -2.50), A, name="Rail")
        w.box((0.30, 0.06, 2.50), (0, y + (0.05 if y > 0.7 else -0.05), -2.50), B, name="Rail")
    w.box((0.14, 0.16, 2.80), (0, 0.70, -2.52), (220, 255, 190), name="Glow")
    for i in range(4):
        w.bevel(0.44, 0.74, 0.16, 0.12, (0, 0.70, -1.42 - i * 0.64), V if i % 2 == 0 else B, name="Clamp")
    w.poly(((1.04, -3.30), (0.86, -3.30), (0.80, -4.10)), 0.24, V, name="Prong")
    w.poly(((0.36, -3.30), (0.54, -3.30), (0.60, -4.10)), 0.24, V, name="Prong")
    w.box((0.24, 0.24, 0.24), (0, 0.70, -3.98), G, turn("x", 45), "Glow")
    # big scope
    for z in (-0.60, 0.16):
        w.box((0.20, 0.24, 0.18), (0, 1.12, z), B, name="Sight")
    w.bevel(0.36, 0.38, 1.40, 0.10, (0, 1.38, -0.26), A, name="Sight")
    w.bevel(0.48, 0.50, 0.32, 0.14, (0, 1.38, -1.02), V, name="Sight")
    w.bevel(0.44, 0.46, 0.20, 0.12, (0, 1.38, 0.50), V, name="Sight")
    w.box((0.30, 0.30, 0.06), (0, 1.38, -1.20), G, name="Glow")
    # cell and two legs folded under the barrel
    w.bevel(0.40, 0.62, 0.42, 0.10, (0, 0.10, -0.92), B, name="Cell")
    w.box((0.44, 0.36, 0.20), (0, 0.10, -0.92), G, name="Glow")
    for s in (-1, 1):
        w.box((0.10, 0.12, 1.30), (s * 0.16, 0.24, -2.36), B, turn("x", 6), "Leg")
        w.box((0.13, 0.17, 0.18), (s * 0.16, 0.18, -1.74), V, name="Leg")
    return w


def confetti_cannon():
    w = gun("Хлопушка-конфетти", "Подарок за целый день в игре. Веселит любого питомца так, что он забывает сопротивляться.", (255, 120, 200))
    P, Y, C, V, G = (255, 104, 186), (255, 214, 72), (92, 220, 255), (168, 96, 255), (130, 236, 96)
    grip(w, V, Y, -14, plate=Y)
    trigger(w, 0.30, -0.34, P, Y)
    # tube that grows wider to the front, striped like a candy
    sizes = (0.70, 0.76, 0.84, 0.92, 1.02, 1.14, 1.28)
    for i, s in enumerate(sizes):
        w.bevel(s, s, 0.40, s * 0.26, (0, 0.84, 0.62 - i * 0.38), P if i % 2 == 0 else (255, 250, 250), name="Tube")
    w.bevel(1.46, 1.46, 0.22, 0.38, (0, 0.84, -2.00), Y, name="Muzzle")
    w.bevel(1.22, 1.22, 0.10, 0.32, (0, 0.84, -2.13), V, name="Muzzle")
    w.bevel(0.60, 0.60, 0.24, 0.16, (0, 0.84, 0.92), Y, name="Back")
    # the string that you pull, with a ring
    curve(w, ((0.84, 1.04), (0.80, 1.34), (0.62, 1.56)), 0.09, (255, 250, 240), "String")
    ring(w, 0.42, 1.66, 0.20, 0.09, Y, 8, 0.12)
    # star on both sides, a bow on the top
    for i in range(5):
        a = math.radians(90 + i * 72)
        w.box((0.98, 0.20, 0.32), (0, 0.84 + math.sin(a) * 0.17, -0.12 + math.cos(a) * 0.17), Y, turn("x", -math.degrees(a)), "Star")
    w.box((1.03, 0.20, 0.20), (0, 0.84, -0.12), (255, 250, 220), turn("x", 45), "Glow")
    for s in (-1, 1):
        w.box((0.30, 0.42, 0.62), (0, 1.46, 0.20 + s * 0.38), C, turn("x", s * 24), "Bow")
        w.box((0.34, 0.18, 0.30), (0, 1.46, 0.20 + s * 0.38), dk(C, 0.3), turn("x", s * 24), "Bow")
        w.box((0.12, 0.44, 0.20), (s * 0.46, 1.12, 0.20 + s * 0.12), C, turn("x", s * 22), "Bow")
    w.box((0.38, 0.32, 0.32), (0, 1.42, 0.20), Y, turn("x", 45), "Bow")
    # confetti that flies out
    colors = (P, Y, C, G, V, (255, 250, 250))
    for i, (x, y, z, s) in enumerate(((0.10, 0.90, -2.40, 0.26), (-0.20, 1.34, -2.46, 0.22), (0.22, 0.42, -2.44, 0.22), (0.0, 1.16, -2.86, 0.24), (-0.12, 0.62, -2.84, 0.22),
                                      (0.18, 1.56, -2.86, 0.20), (0.05, 0.22, -2.80, 0.18), (-0.16, 0.92, -3.20, 0.22), (0.14, 1.34, -3.26, 0.18), (0.0, 0.50, -3.24, 0.18))):
        w.box((s * 0.9, s * 0.5, s), (x, y, z), colors[i % 6], turn("x", 20 + i * 47), "Glow" if i % 2 else "Paper")
    for s, c in ((1, G), (-1, C)):                                     # two paper streamers
        curve(w, ((0.84 + s * 0.40, -2.18), (0.84 + s * 0.74, -2.46), (0.84 + s * 0.66, -2.76), (0.84 + s * 1.00, -3.04)), 0.09, c, "Streamer", x=s * 0.2, thick=0.2)
    return w


def separate(w):
    """two faces of different colours in one plane would flicker: such parts are made a hair bigger (see flicker_fix.py)"""
    for i, d in FIX.get(w.name, {}).items():
        if int(i) < len(w.parts):
            w.parts[int(i)]["size"] = tuple(v + d for v in w.parts[int(i)]["size"])
    return w


GUNS = (slingshot, bow, crossbow, snowblaster, shotgun, flamethrower, blaster, laser_rifle, dragon_cannon)        # the first one is free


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
    w = Weapon(name, tip, main)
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
    return Weapon(name, tip, accent)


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


def guns():
    return [separate(f()) for f in GUNS]


def gifts():
    return [separate(confetti_cannon())]


if __name__ == "__main__":
    for w in guns() + gifts() + ropes() + baits():
        print(w.name, len(w.parts))
