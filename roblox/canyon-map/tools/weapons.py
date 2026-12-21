"""The three weapons as Roblox Tools built from ordinary Parts (nothing to upload).

Every weapon stands along +Y in the space of its Handle: (0, 0, 0) is the middle of the fist, the blade or the
striking side looks forward (-Z), the flat sides look to +X / -X. 1 unit = 1 stud.
"""
import math

COS45 = math.sqrt(0.5)


def sub(a, b): return tuple(p - q for p, q in zip(a, b))
def add(a, b): return tuple(p + q for p, q in zip(a, b))
def mul(a, k): return tuple(p * k for p in a)
def dot(a, b): return sum(p * q for p, q in zip(a, b))
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def unit(a): return mul(a, 1 / math.sqrt(dot(a, a)))


def columns(x, y, z):
    return tuple((x[i], y[i], z[i]) for i in range(3))


def turn(axis, degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return {"x": ((1, 0, 0), (0, c, -s), (0, s, c)), "y": ((c, 0, s), (0, 1, 0), (-s, 0, c)), "z": ((c, -s, 0), (s, c, 0), (0, 0, 1))}[axis]


I3 = ((1, 0, 0), (0, 1, 0), (0, 0, 1))


class Weapon:
    def __init__(self, name, tip, accent):
        self.name, self.tip, self.accent = name, tip, accent
        self.tilt = TILT
        self.parts = []

    def put(self, shape, size, pos, rot, color, name="Part"):
        size = tuple(max(0.05, s) for s in size)
        self.parts.append({"shape": shape, "size": size, "pos": tuple(pos), "rot": rot, "color": color, "name": name})

    def box(self, size, pos, color, rot=I3, name="Part"):
        self.put("Block", size, pos, rot, color, name)

    def rod(self, length, diameter, pos, color, axis="x", name="Part"):
        """cylinder; Roblox cylinders lie along X"""
        self.put("Cylinder", (length, diameter, diameter), pos, {"x": I3, "y": turn("z", 90), "z": turn("y", 90)}[axis], color, name)

    def tri(self, a, b, c, thick, color, name="Part"):
        """flat triangle of the given thickness: one or two wedges"""
        ab, ac, bc = sub(b, a), sub(c, a), sub(c, b)
        la, lb, lc = dot(ab, ab), dot(ac, ac), dot(bc, bc)
        if la > lb and la > lc:
            a, c = c, a
        elif lb > lc and lb > la:
            a, b = b, a
        ab, ac, bc = sub(b, a), sub(c, a), sub(c, b)
        if abs(dot(unit(ab), unit(ac))) < 1e-6:          # right angle: one wedge is enough
            up, back = unit(ab), mul(unit(ac), -1)
            size = (thick, math.sqrt(dot(ab, ab)), math.sqrt(dot(ac, ac)))
            self.parts.append({"shape": "Wedge", "size": size, "pos": mul(add(b, c), 0.5), "rot": columns(cross(up, back), up, back),
                               "color": color, "name": name})
            return
        right = unit(cross(ac, ab))
        up = unit(cross(bc, right))
        back = unit(bc)
        height = abs(dot(ab, up))
        for p, d, r, bk in ((b, abs(dot(ab, back)), right, back), (c, abs(dot(ac, back)), mul(right, -1), mul(back, -1))):
            if d > 0.012:
                mid = mul(add(a, p), 0.5)
                size = (thick, height, d)
                self.parts.append({"shape": "Wedge", "size": size, "pos": mid, "rot": columns(r, up, bk), "color": color, "name": name})

    def poly(self, points, thick, color, x=0.0, name="Part"):
        """convex outline of (y, z) points, extruded along X"""
        p = [(x, y, z) for y, z in points]
        for i in range(1, len(p) - 1):
            self.tri(p[0], p[i], p[i + 1], thick, color, name)

    def strip(self, y0, w0, y1, w1, thick, color, name="Part"):
        """symmetric piece of a blade: half-width w0 at y0, w1 at y1"""
        low, h = min(w0, w1), y1 - y0
        if low > 0.02:
            self.box((thick, h, low * 2), (0, (y0 + y1) / 2, 0), color, name=name)
        wide, narrow = (y1, y0) if w1 > w0 else (y0, y1)
        high = max(w0, w1)
        if high - low > 0.012:
            for s in (-1, 1):
                self.tri((0, wide, s * low), (0, wide, s * high), (0, narrow, s * low), thick, color, name)

    def bevel(self, w, h, length, cut, pos, color, axis="z", name="Part"):
        """box with four cut edges along the axis (z or y)"""
        def place(v):
            return add(pos, v if axis == "z" else (v[0], v[2], v[1]))

        def size(v):
            return v if axis == "z" else (v[0], v[2], v[1])
        self.box(size((w, h - 2 * cut, length)), pos, color, name=name)
        self.box(size((w - 2 * cut, h, length)), pos, color, name=name)
        for sx in (-1, 1):
            for sy in (-1, 1):
                x0, y0 = sx * (w / 2 - cut), sy * (h / 2 - cut)
                self.tri(place((x0, y0, 0)), place((x0 + sx * cut, y0, 0)), place((x0, y0 + sy * cut, 0)), length, color, name)

    def gem(self, side, y, z, color, rim=None, thick=0.08, x=0.0):
        """diamond on both flat sides"""
        r = turn("x", 45)
        if rim:
            self.box((x * 2 + thick, side * 1.45, side * 1.45), (0, y, z), rim, r, "Rim")
        self.box((x * 2 + thick + 0.06, side, side), (0, y, z), color, r, "Gem")


def wooden_sword():
    w = Weapon("Деревянный меч", "Верный клинок из светлого дерева. С него начинается путь любого героя.", (112, 201, 92))
    EDGE, BODY, CORE = (250, 224, 170), (226, 178, 112), (186, 128, 72)
    OAK, OAK2 = (124, 74, 44), (92, 53, 34)
    GOLD, GOLD2 = (255, 200, 72), (214, 146, 40)
    LEAF, LEAF2 = (112, 201, 92), (66, 148, 72)
    # blade: a light sharpened edge, a warm body, a dark carved groove
    for y0, w0, y1, w1 in ((0.50, 0.31, 0.92, 0.45), (0.92, 0.45, 1.75, 0.37), (1.75, 0.37, 2.52, 0.49), (2.52, 0.49, 3.50, 0.0)):
        w.strip(y0, w0, y1, w1, 0.15, EDGE, "Edge")
    for y0, w0, y1, w1 in ((0.50, 0.20, 0.92, 0.32), (0.92, 0.32, 1.75, 0.25), (1.75, 0.25, 2.50, 0.35), (2.50, 0.35, 3.20, 0.0)):
        w.strip(y0, w0, y1, w1, 0.25, BODY, "Body")
    w.box((0.31, 1.75, 0.17), (0, 1.40, 0), CORE, name="Groove")
    w.strip(2.275, 0.085, 2.45, 0.0, 0.31, CORE, "Groove")
    w.gem(0.17, 2.26, 0, GOLD, CORE, 0.35)
    for y in (1.02, 1.42, 1.82):
        w.box((0.35, 0.055, 0.17), (0, y, 0), OAK2, name="Carving")
    # guard: raised curved ends with golden caps, a green gem in the middle
    w.box((0.42, 0.26, 0.92), (0, 0.42, 0), OAK, name="Guard")
    for s in (-1, 1):
        w.box((0.38, 0.25, 0.40), (0, 0.50, s * 0.58), OAK, turn("x", -s * 28), "Guard")
        w.box((0.44, 0.31, 0.16), (0, 0.61, s * 0.79), GOLD, turn("x", -s * 28), "Cap")
        w.box((0.48, 0.09, 0.13), (0, 0.61, s * 0.79), GOLD2, turn("x", -s * 28), "Cap")
    w.gem(0.21, 0.43, 0, LEAF, GOLD, 0.46)
    # grip: dark wood under a green cloth wrap
    w.bevel(0.27, 0.31, 0.92, 0.06, (0, -0.10, 0), OAK2, "y", "Grip")
    for i, y in enumerate((-0.40, -0.17, 0.06)):
        w.box((0.33, 0.12, 0.38), (0, y, 0), LEAF if i % 2 == 0 else LEAF2, turn("x", 16), "Wrap")
    w.box((0.36, 0.09, 0.42), (0, 0.255, 0), GOLD, name="Collar")
    # pommel
    w.box((0.34, 0.09, 0.40), (0, -0.57, 0), GOLD2, name="Pommel")
    w.box((0.36, 0.30, 0.30), (0, -0.74, 0), GOLD, turn("x", 45), "Pommel")
    w.box((0.42, 0.15, 0.15), (0, -0.74, 0), LEAF, turn("x", 45), "Gem")
    # a leaf tied to the guard
    w.poly(((0.28, -0.24), (0.10, -0.42), (-0.20, -0.44), (-0.02, -0.24)), 0.10, LEAF, 0.17, "Leaf")
    return w


def knife():
    w = Weapon("Нож", "Лёгкий и быстрый. Широкий изогнутый клинок режет с одного взмаха.", (255, 108, 92))
    EDGE, BODY, SPINE, LINE = (236, 243, 252), (164, 180, 206), (92, 106, 138), (122, 138, 170)
    RED, RED2, DARK = (226, 72, 66), (164, 42, 52), (58, 44, 58)
    GOLD, GOLD2 = (255, 200, 72), (210, 142, 42)
    # blade: wide belly, upswept tip, clipped back
    w.poly(((0.52, 0.20), (0.52, -0.36), (0.86, -0.50), (1.42, -0.56), (1.92, -0.46), (2.34, -0.10), (2.46, 0.20), (1.80, 0.18)), 0.10, EDGE, name="Edge")
    w.poly(((0.52, 0.22), (0.52, -0.22), (0.90, -0.33), (1.42, -0.37), (1.86, -0.26), (2.20, 0.02), (1.72, 0.21)), 0.19, BODY, name="Body")
    w.poly(((0.52, 0.27), (0.52, 0.04), (1.42, 0.04), (1.74, 0.21)), 0.25, SPINE, name="Spine")
    w.box((0.23, 0.72, 0.07), (0, 1.02, -0.10), LINE, name="Groove")
    w.gem(0.13, 1.66, -0.08, GOLD, SPINE, 0.21)
    # guard with a hook for the finger
    w.box((0.40, 0.17, 0.80), (0, 0.45, -0.06), GOLD, name="Guard")
    w.box((0.34, 0.20, 0.17), (0, 0.38, -0.50), GOLD2, turn("x", 32), "Guard")
    w.box((0.45, 0.07, 0.62), (0, 0.45, -0.04), GOLD2, name="Guard")
    # handle: red scales on a dark core, slightly bent, with finger grooves
    w.box((0.22, 0.98, 0.34), (0, -0.10, 0.02), DARK, name="Core")
    w.bevel(0.34, 0.34, 0.42, 0.07, (0, 0.14, 0.0), RED, "y", "Grip")
    w.bevel(0.34, 0.32, 0.36, 0.07, (0, -0.30, 0.03), RED, "y", "Grip")
    w.box((0.37, 0.10, 0.40), (0, -0.095, 0.01), RED2, name="Band")
    for y in (0.24, 0.04, -0.21, -0.39):
        w.box((0.24, 0.10, 0.10), (0, y, -0.18), RED2, turn("x", 45), "Finger")
    for y in (0.14, -0.30):
        w.rod(0.40, 0.13, (0, y, 0.02), GOLD, name="Rivet")
    # pommel ring
    w.box((0.38, 0.13, 0.42), (0, -0.54, 0.03), GOLD, name="Pommel")
    w.rod(0.20, 0.36, (0, -0.76, 0.04), SPINE, name="Ring")
    w.rod(0.24, 0.17, (0, -0.76, 0.04), DARK, name="Ring")
    return w


def hammer():
    w = Weapon("Молот", "Тяжёлый и надёжный. От такого удара дрожит земля.", (92, 190, 255))
    STEEL, FACE, FACE2, DARK = (92, 110, 152), (150, 170, 208), (196, 212, 238), (62, 74, 108)
    GOLD, GOLD2 = (255, 200, 72), (212, 144, 42)
    WOOD, WOOD2, WOOD3 = (176, 112, 62), (132, 80, 46), (208, 146, 88)
    HIDE, HIDE2 = (104, 58, 44), (78, 42, 36)
    BLUE = (92, 214, 255)
    Y = 1.98
    # head: core, golden rings, two heavy cut faces of different length
    w.bevel(0.86, 0.90, 1.00, 0.13, (0, Y, 0), STEEL, name="Head")
    for s in (-1, 1):
        w.bevel(1.00, 1.06, 0.13, 0.17, (0, Y, s * 0.50), GOLD, name="Ring")
    w.bevel(1.16, 1.24, 0.46, 0.22, (0, Y, -0.79), FACE, name="Face")
    w.bevel(0.92, 0.98, 0.10, 0.18, (0, Y, -1.05), FACE2, name="Face")
    w.bevel(1.08, 1.14, 0.30, 0.20, (0, Y, 0.71), FACE, name="Face")
    w.bevel(0.78, 0.84, 0.16, 0.16, (0, Y, 0.92), DARK, name="Face")
    # emblem on both sides and rivets
    w.gem(0.34, Y, 0, BLUE, GOLD, 0.06, 0.44)
    for y in (-0.36, 0.36):
        for z in (-0.33, 0.33):
            w.box((0.94, 0.10, 0.10), (0, Y + y * 0.86, z), DARK, name="Rivet")
    # the handle goes through the head and is wedged on top
    w.box((0.42, 0.16, 0.46), (0, Y + 0.50, 0), GOLD2, name="Plate")
    w.box((0.27, 0.14, 0.31), (0, Y + 0.63, 0), WOOD3, name="Peg")
    w.bevel(0.30, 0.34, 2.36, 0.07, (0, 0.36, 0), WOOD, "y", "Shaft")
    w.box((0.32, 0.62, 0.07), (0, 0.98, -0.05), WOOD3, name="Grain")
    w.box((0.32, 0.36, 0.06), (0, 0.78, 0.08), WOOD2, name="Grain")
    w.bevel(0.46, 0.52, 0.18, 0.09, (0, 1.44, 0), GOLD, "y", "Collar")
    w.box((0.40, 0.08, 0.44), (0, 1.30, 0), GOLD2, name="Collar")
    # leather grip
    w.box((0.36, 0.86, 0.40), (0, 0.0, 0), HIDE2, name="Grip")
    for y in (-0.33, -0.11, 0.11, 0.33):
        w.box((0.40, 0.13, 0.45), (0, y, 0), HIDE, turn("x", -16), "Wrap")
    w.box((0.40, 0.08, 0.44), (0, 0.49, 0), GOLD2, name="Band")
    # end cap
    w.bevel(0.44, 0.48, 0.24, 0.09, (0, -0.86, 0), GOLD, "y", "Cap")
    w.box((0.36, 0.10, 0.40), (0, -0.70, 0), DARK, name="Cap")
    w.box((0.26, 0.12, 0.28), (0, -1.02, 0), DARK, name="Cap")
    return w


def shop_knife(name, tip, accent, blade, grip, metal, gem):
    """knives of the shop: the same handle, every blade has its own outline. blade(w) builds it from y = 0.5 up"""
    w = Weapon(name, tip, accent)
    blade(w)
    (c1, c2), (m1, m2) = grip, metal
    w.box((0.40, 0.17, 0.92), (0, 0.45, 0), m1, name="Guard")
    for s in (-1, 1):
        w.box((0.34, 0.18, 0.20), (0, 0.50, s * 0.50), m2, turn("x", -s * 30), "Guard")
    w.gem(0.17, 0.45, 0, gem, m2, 0.42)
    w.bevel(0.32, 0.36, 0.86, 0.07, (0, -0.08, 0), c1, "y", "Grip")
    for y in (-0.36, -0.12, 0.12):
        w.box((0.37, 0.10, 0.41), (0, y, 0), c2, turn("x", 14), "Wrap")
    w.box((0.38, 0.12, 0.44), (0, -0.55, 0), m1, name="Pommel")
    w.box((0.34, 0.26, 0.26), (0, -0.70, 0), gem, turn("x", 45), "Pommel")
    return w


def stone_knife():
    def blade(w):
        w.poly(((0.5, 0.24), (0.5, -0.30), (1.05, -0.46), (1.50, -0.34), (1.86, -0.40), (2.30, 0.02), (1.80, 0.24)), 0.16, (188, 194, 206), name="Edge")
        w.poly(((0.5, 0.27), (0.5, -0.12), (1.05, -0.26), (1.50, -0.16), (1.95, 0.04), (1.66, 0.25)), 0.28, (128, 134, 150), name="Body")
        w.box((0.31, 0.26, 0.14), (0, 0.95, 0.04), (98, 104, 120), turn("x", 25), "Chip")
        w.box((0.31, 0.20, 0.12), (0, 1.45, 0.08), (98, 104, 120), turn("x", -20), "Chip")
    return shop_knife("Каменный нож", "Грубо обтёсан, зато надёжен.", (170, 178, 196), blade, ((150, 98, 58), (214, 172, 112)), ((120, 126, 142), (92, 98, 114)), (112, 206, 92))


def golden_knife():
    def blade(w):
        w.poly(((0.5, 0.20), (0.5, -0.34), (1.0, -0.52), (1.55, -0.50), (2.05, -0.62), (2.62, 0.10), (1.9, 0.16)), 0.10, (255, 240, 170), name="Edge")
        w.poly(((0.5, 0.24), (0.5, -0.20), (1.0, -0.34), (1.55, -0.32), (2.02, -0.36), (2.30, 0.02), (1.76, 0.20)), 0.20, (255, 200, 58), name="Body")
        w.poly(((0.5, 0.28), (0.5, 0.06), (1.45, 0.06), (1.78, 0.22)), 0.26, (212, 140, 34), name="Spine")
        w.gem(0.16, 1.05, -0.14, (232, 64, 74), (212, 140, 34), 0.22)
    return shop_knife("Золотой нож", "Сияет так, что слепит глаза.", (255, 206, 72), blade, ((132, 40, 60), (196, 62, 76)), ((255, 206, 72), (214, 146, 40)), (232, 64, 74))


def ice_dagger():
    def blade(w):
        for y0, w0, y1, w1 in ((0.5, 0.18, 0.95, 0.42), (0.95, 0.42, 1.35, 0.26), (1.35, 0.26, 1.80, 0.36), (1.80, 0.36, 2.90, 0.0)):
            w.strip(y0, w0, y1, w1, 0.12, (206, 244, 255), "Edge")
        for y0, w0, y1, w1 in ((0.5, 0.12, 0.95, 0.27), (0.95, 0.27, 1.35, 0.15), (1.35, 0.15, 1.80, 0.22), (1.80, 0.22, 2.50, 0.0)):
            w.strip(y0, w0, y1, w1, 0.23, (96, 200, 255), "Body")
        w.box((0.29, 1.3, 0.09), (0, 1.25, 0), (240, 252, 255), name="Shine")
    return shop_knife("Ледяной кинжал", "Холодный клинок, который никогда не тает.", (104, 204, 255), blade, ((52, 76, 150), (92, 130, 214)), ((214, 236, 255), (140, 176, 226)), (140, 232, 255))


def fire_blade():
    def blade(w):
        w.poly(((0.5, 0.26), (0.5, -0.30), (0.95, -0.56), (1.25, -0.30), (1.25, 0.20)), 0.11, (255, 214, 72), name="Edge")
        w.poly(((1.25, 0.24), (1.25, -0.30), (1.72, -0.60), (2.02, -0.26), (2.02, 0.14)), 0.11, (255, 214, 72), name="Edge")
        w.poly(((2.02, 0.18), (2.02, -0.26), (2.86, -0.16)), 0.11, (255, 214, 72), name="Edge")
        w.poly(((0.5, 0.24), (0.5, -0.16), (0.95, -0.34), (1.25, -0.16), (1.72, -0.36), (2.02, -0.12), (2.50, -0.10), (1.9, 0.16)), 0.21, (255, 116, 40), name="Body")
        w.poly(((0.5, 0.28), (0.5, 0.04), (1.6, 0.02), (1.95, 0.12)), 0.27, (190, 44, 34), name="Spine")
    return shop_knife("Огненный клинок", "Горит в руке, но не обжигает хозяина.", (255, 124, 52), blade, ((58, 40, 46), (112, 60, 52)), ((90, 70, 78), (62, 48, 58)), (255, 178, 52))


def star_knife():
    def blade(w):
        w.poly(((0.5, 0.20), (0.5, -0.24), (1.1, -0.50), (1.9, -0.52), (2.55, -0.20), (3.0, 0.40), (2.2, 0.16)), 0.10, (236, 214, 255), name="Edge")
        w.poly(((0.5, 0.24), (0.5, -0.12), (1.1, -0.32), (1.85, -0.33), (2.38, -0.06), (2.05, 0.18)), 0.20, (150, 84, 240), name="Body")
        w.poly(((0.5, 0.28), (0.5, 0.06), (1.5, 0.02), (1.9, 0.20)), 0.26, (84, 44, 160), name="Spine")
        for y, z, q in ((0.86, -0.08, 0.13), (1.34, -0.15, 0.17), (1.82, -0.10, 0.12)):
            w.gem(q, y, z, (255, 232, 120), None, 0.22)
    return shop_knife("Звёздный нож", "Выкован из упавшей звезды. Самый редкий в магазине.", (176, 112, 255), blade, ((44, 36, 88), (92, 70, 170)), ((255, 214, 92), (214, 150, 48)), (255, 120, 220))


WEAPONS = (wooden_sword, knife, hammer)
SHOP = (stone_knife, golden_knife, ice_dagger, fire_blade, star_knife)
TILT = 18            # degrees: the weapon leans forward in the hand


def build():
    return [f() for f in WEAPONS]


def shop():
    """ten weapons in the order of their price: five knives from here, five guns from gear.py"""
    import gear
    knives, guns = [f() for f in SHOP], gear.guns()
    return [w for pair in ((knives[0], guns[0]), (knives[1], guns[1]), (knives[2], guns[2]), (knives[3], guns[3]), (knives[4], guns[4])) for w in pair]


if __name__ == "__main__":
    import json
    import sys
    data = [{"name": w.name, "accent": w.accent, "parts": w.parts} for w in build()]
    for w in build():
        print(w.name, len(w.parts), "parts")
    if len(sys.argv) > 1:
        with open(sys.argv[1], "w") as f:
            json.dump(data, f)
