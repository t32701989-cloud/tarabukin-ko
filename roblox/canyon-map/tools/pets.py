"""120 pets, eight for every world: big head, big eyes, short legs, blocky with cut corners.

A pet looks to -Z, stands on y = 0 and is about 4 studs high. Every part is a row
[shape, size, position, angles in degrees (CFrame.Angles order), colour, material, transparency]
python3 pets.py   -> ../game/PetData.lua
"""
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
WHITE, BLACK, INK = (255, 255, 255), (0, 0, 0), (34, 26, 44)
BLUSH = (255, 128, 158)
GOLD, GOLD_D = (255, 208, 70), (226, 152, 40)
RARITY = ("common", "rare", "epic", "legendary")


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def rot(rx, ry, rz):
    (cx, sx), (cy, sy), (cz, sz) = ((math.cos(math.radians(v)), math.sin(math.radians(v))) for v in (rx, ry, rz))
    return mul(mul([[1, 0, 0], [0, cx, -sx], [0, sx, cx]], [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]), [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])


def angles(R):
    b = math.asin(max(-1, min(1, R[0][2])))
    if abs(R[0][2]) < 0.99999:
        return [math.degrees(v) for v in (math.atan2(-R[1][2], R[2][2]), b, math.atan2(-R[0][1], R[0][0]))]
    return [math.degrees(math.atan2(R[2][1], R[1][1])), math.degrees(b), 0.0]


def app(R, v):
    return [sum(R[i][k] * v[k] for k in range(3)) for i in range(3)]


def mix(a, b, k):
    return tuple(a[i] + (b[i] - a[i]) * k for i in range(3))


def dk(c, k=0.18): return mix(c, BLACK, k)
def lt(c, k=0.3): return mix(c, WHITE, k)


class Pet:
    def __init__(self):
        self.rows = []
        self.stack = [([0, 0, 0], rot(0, 0, 0))]
        self.joints, self.now = [], 0           # [kind, x, y, z of the turning point, side or number]; now: joint of the next parts, 0 = body

    def joint(self, kind, pos, side=0):
        """the next parts turn around this point; the animation (game/PetMoves.lua) goes by the kind"""
        p, R = self.stack[-1]
        q = app(R, pos)
        self.joints.append([kind] + [p[i] + q[i] for i in range(3)] + [side])
        self.now = len(self.joints)

    def push(self, pos=(0, 0, 0), r=(0, 0, 0)):
        p, R = self.stack[-1]
        q = app(R, pos)
        self.stack.append(([p[i] + q[i] for i in range(3)], mul(R, rot(*r))))

    def pop(self): self.stack.pop()

    def add(self, shape, size, pos, color, r=(0, 0, 0), neon=False, glass=False):
        p, R = self.stack[-1]
        q = app(R, pos)
        self.rows.append([shape] + [round(max(0.05, v), 2) for v in size] + [round(p[i] + q[i], 3) for i in range(3)]
                         + [round(v, 1) + 0.0 for v in angles(mul(R, rot(*r)))] + [int(max(0, min(255, round(v)))) for v in color] + ["N" if neon else "G" if glass else "P", self.now])

    def b(self, size, pos, color, r=(0, 0, 0), **k): self.add("B", size, pos, color, r, **k)
    def w(self, size, pos, color, r=(0, 0, 0), **k): self.add("W", size, pos, color, r, **k)
    def ball(self, d, pos, color, **k): self.add("S", (d, d, d), pos, color, **k)
    def rod(self, length, d, pos, color, r=(0, 0, 0), **k): self.add("C", (length, d, d), pos, color, r, **k)      # along X

    def soft(self, size, pos, color, cut=0.28, **k):
        """box with cut corners: three crossed boxes of one colour"""
        w, h, d = size
        c = min(cut, w * 0.3, h * 0.3, d * 0.3)
        self.b((w, h - 2 * c, d - 2 * c), pos, color, **k)
        self.b((w - 2 * c, h, d - 2 * c), pos, color, **k)
        self.b((w - 2 * c, h - 2 * c, d), pos, color, **k)

    def tri(self, pos, w, h, t, color, r=(0, 0, 0), **k):
        """triangle standing on its base, flat to the front"""
        self.push(pos, r)
        self.w((t, h, w / 2), (-w / 4, h / 2, 0), color, (0, 90, 0), **k)
        self.w((t, h, w / 2), (w / 4, h / 2, 0), color, (0, -90, 0), **k)
        self.pop()


PI4 = math.pi / 4


def make(spec):
    """builds a pet; see PETS below for the words"""
    a = Pet()
    g = spec.get
    c, c2 = spec["c"], g("c2", lt(spec["c"], 0.55))
    body, neon = g("body", "quad"), g("neon", False)
    dark = g("dark", dk(c, 0.2))
    glass = g("glass", False)
    K = dict(neon=neon) if neon else dict(glass=glass) if glass else {}
    # ---------------------------------------------------------------- body and legs; hy, hz: middle of the head
    hw, hh, hd = g("head", (2.9, 2.5, 2.4))
    neck = None                                                 # where the head turns; None: the head is the body
    if body == "quad":
        for sx in (-1, 1):
            for z in (-0.75, 0.95):
                a.joint("leg", (sx * 0.72, 0.95, z), sx if z < 0 else -sx)
                a.b((0.8, 0.95, 0.85), (sx * 0.72, 0.475, z), c)
                a.b((0.86, 0.3, 0.92), (sx * 0.72, 0.15, z), g("feet", dark))
        a.now = 0
        a.soft((2.3, 1.7, 2.7), (0, 1.45, 0.2), c, **K)
        a.b((1.5, 0.3, 1.9), (0, 0.72, 0.1), c2)
        neck = (0, 1.9, -0.55)
        hy, hz = 2.75, -1.15
    elif body == "bird":
        for sx in (-1, 1):
            a.joint("leg", (sx * 0.5, 0.7, 0.05), sx)
            a.b((0.24, 0.6, 0.24), (sx * 0.5, 0.4, 0.05), g("feet", (255, 160, 50)))
            a.b((0.7, 0.2, 0.9), (sx * 0.5, 0.1, -0.1), g("feet", (255, 160, 50)))
        a.now, neck = 0, (0, 2.1, 0)
        a.soft((2.2, 1.9, 2.1), (0, 1.55, 0.15), c, **K)
        a.b((1.5, 1.3, 0.3), (0, 1.45, -0.86), c2)
        hy, hz = 3.0, -0.25
    elif body == "biped":
        for sx in (-1, 1):
            a.joint("leg", (sx * 0.6, 0.9, 0), sx)
            a.b((0.85, 0.9, 0.95), (sx * 0.6, 0.45, 0), dark)
            a.joint("arm", (sx * 1.25, 2.2, -0.1), sx)
            a.b((0.6, 1.3, 0.7), (sx * 1.4, 1.6, -0.1), c, (0, 0, sx * 14))
            a.b((0.66, 0.4, 0.76), (sx * 1.55, 0.98, -0.1), dark, (0, 0, sx * 14))
        a.now, neck = 0, (0, 2.3, 0)
        a.soft((2.2, 1.8, 1.7), (0, 1.65, 0), c, **K)
        a.b((1.4, 1.2, 0.3), (0, 1.55, -0.72), c2)
        hy, hz = 3.35, -0.1
    elif body == "blob":
        a.soft((3.1, 1.1, 2.9), (0, 0.55, 0), dark, 0.4, **K)
        hw, hh, hd = g("head", (2.8, 2.5, 2.6))
        neck = (0, 0.6, 0)
        hy, hz = 1.55, 0
    elif body == "fish":
        a.soft((1.9, 2.0, 2.4), (0, 2.0, 0.9), c, **K)
        a.b((1.3, 0.3, 2.0), (0, 0.98, 0.8), c2)
        hw, hh, hd = g("head", (2.5, 2.5, 2.2))
        hy, hz = 2.15, -0.65
    elif body == "bug":                                         # flying insect: striped belly with a sharp end
        a.soft((1.9, 1.9, 1.0), (0, 1.75, 0.55), c, 0.3, **K)
        a.soft((2.2, 2.2, 0.75), (0, 1.7, 1.25), g("belt", c2), 0.36)
        a.soft((1.9, 1.9, 0.75), (0, 1.62, 1.95), g("back", c), 0.34, neon=g("glow", False))
        a.soft((1.3, 1.3, 0.6), (0, 1.55, 2.55), g("belt", c2), 0.28)
        if g("sting"):
            a.b((0.34, 0.34, 0.7), (0, 1.5, 3.05), g("sting"), (0, 0, 45))
        for sx in (-1, 1):
            for i, z in enumerate((0.4, 1.15)):
                a.joint("leg", (sx * 0.5, 1.0, z), sx if i else -sx)
                a.b((0.24, 0.75, 0.24), (sx * 0.6, 0.62, z), dark, (0, 0, sx * 16))
        a.now, neck = 0, (0, 1.8, 0.2)
        hw, hh, hd = g("head", (2.6, 2.4, 2.2))
        hy, hz = 2.05, -0.75
    elif body == "snake":                                       # three rings lying on each other and a raised neck
        for i, (r, y) in enumerate(((3.6, 0.42), (2.8, 1.08), (1.9, 1.7))):
            a.soft((r, 0.78, r), (0, y, 0.55), c if i % 2 == 0 else dark, 0.3)
            a.b((r * 0.5, 0.5, 0.1), (0, y, 0.55 - r / 2 - 0.02), c2)
        a.joint("tail", (1.4, 0.5, 1.5))
        a.b((0.9, 0.55, 0.9), (1.75, 0.5, 1.9), dark, (0, 30, 24))
        a.b((0.5, 0.5, 0.8), (2.2, 0.95, 2.25), g("tip", GOLD), (30, 40, 0))
        neck = (0, 1.8, 0.3)
        a.joint("head", neck)
        a.soft((1.25, 2.0, 1.1), (0, 2.6, 0.2), c, 0.2)
        a.b((0.8, 1.7, 0.1), (0, 2.5, -0.38), c2)
        hw, hh, hd = g("head", (2.5, 1.9, 2.2))
        hy, hz = 3.9, -0.15
        if g("hood"):
            a.soft((3.6, 2.5, 0.5), (0, 3.0, 0.55), g("hood"), 0.5)
            for sx in (-1, 1):
                a.b((0.42, 1.3, 0.1), (sx * 1.35, 3.0, 0.27), g("hoodc", GOLD))
    elif body == "worm":                                        # caterpillar: round pieces one after another
        for i, z in enumerate((0.55, 1.75, 2.85, 3.8)):
            d = 2.0 - i * 0.22
            a.joint("wave", (0, 0, z), i + 1)
            a.soft((d, d, 1.15), (0, d / 2 + 0.2 + 0.22 * (i == 1), z), c if i % 2 else c2, 0.34)
            for sx in (-1, 1):
                a.b((0.42, 0.4, 0.5), (sx * d * 0.36, 0.2, z), dark)
            a.b((0.34, 0.34, 0.34), (0, d + 0.36 + 0.22 * (i == 1), z), g("dot", GOLD), (0, 45, 0))
        neck = (0, 1.0, 0.1)
        hw, hh, hd = g("head", (2.6, 2.4, 2.1))
        hy, hz = 1.75, -0.85
    elif body == "star":                                        # standing star, the face is in its middle
        for i in range(5):
            a.push((0, 2.05, 0), (0, 0, i * 72))
            a.soft((1.6, 1.3, 1.25), (0, 1.15, 0), c, 0.2)
            a.soft((0.95, 0.8, 1.0), (0, 1.95, 0), lt(c, 0.25), 0.2)
            a.pop()
        hw, hh, hd = 2.3, 2.1, 1.7
        hy, hz = 2.05, -0.05
    elif body == "jelly":                                       # jellyfish: a dome with hanging ribbons
        hw, hh, hd = g("head", (3.1, 1.9, 3.0))
        hy, hz = 2.9, 0
        a.soft((2.3, 0.7, 2.2), (0, hy + hh / 2 + 0.2, 0), lt(c, 0.2), 0.28)
        a.soft((3.5, 0.5, 3.4), (0, hy - hh / 2 + 0.05, 0), c2, 0.24)
        for i in sorted(range(8), key=lambda i: i % 2):         # the ribbons sway in two groups
            if i < 2:
                a.joint("sway", (0, 1.9, 0), i * 2 - 1)
            px, pz = math.sin(i * PI4) * 1.15, math.cos(i * PI4) * 1.1
            a.b((0.36, 1.1, 0.36), (px, 1.25, pz), c if i % 2 else c2)
            a.b((0.28, 0.7, 0.28), (px * 1.12, 0.5 + 0.2 * (i % 2), pz * 1.12), lt(c, 0.3))
    elif body == "horse":                                       # seahorse: a belly and a curled tail
        a.soft((1.6, 2.0, 1.7), (0, 2.0, 0.45), c, 0.3)
        for i in range(3):
            a.b((1.1, 0.24, 0.1), (0, 1.4 + i * 0.5, -0.44), c2)
        for y, z, d in ((0.85, 0.6, 1.1), (0.45, 0.1, 0.85), (0.5, -0.5, 0.65), (0.9, -0.55, 0.45)):
            a.soft((d, d * 0.8, d), (0, y, z), c if d > 0.9 or d < 0.5 else dark, 0.16)
        neck = (0, 2.8, 0.2)
        hw, hh, hd = g("head", (2.2, 2.0, 1.9))
        hy, hz = 3.6, -0.1
    elif body == "cloud":                                       # a heap of round lumps
        for px, py, pz, d in ((-1.55, 1.2, 0.3, 1.7), (1.55, 1.2, 0.3, 1.7), (0, 1.1, 1.3, 2.0), (-0.8, 2.75, 0.4, 1.6), (0.85, 2.95, 0.35, 1.9), (0, 0.6, 0.1, 2.2)):
            a.soft((d, d * 0.85, d), (px, py, pz), c if py < 2 else c2, 0.34)
        hw, hh, hd = 2.6, 2.2, 2.2
        hy, hz = 1.8, -0.3
    elif body == "cactus":
        hw, hh, hd = 2.3, 3.4, 2.2
        hy, hz = 1.95, 0
        a.soft((2.7, 0.5, 2.6), (0, 0.25, 0), dark, 0.2)
        for sx, y in ((-1, 1.6), (1, 2.1)):
            a.joint("arm", (sx * 1.05, y, 0), sx)
            a.soft((0.95, 0.75, 0.85), (sx * 1.45, y, 0), c, 0.18)
            a.soft((0.75, 1.5, 0.8), (sx * 1.85, y + 0.65, 0), c, 0.18)
            a.b((0.4, 0.24, 0.4), (sx * 1.85, y + 1.5, 0), g("bloom", (255, 120, 170)))
        a.now = 0
        for sx in (-0.75, 0.75):
            for z in (-0.6, 0.6):
                a.b((0.16, 2.6, 0.12), (sx, 2.0, z + (0.55 if z > 0 else -0.52)), c2)
    elif body == "coal":                                        # rough lump on short legs
        for sx in (-1, 1):
            a.joint("leg", (sx * 0.7, 0.6, -0.1), sx)
            a.b((0.7, 0.6, 0.9), (sx * 0.7, 0.3, -0.1), dark)
        a.now = 0
        for px, py, pz, d in ((-1.2, 1.3, 0.5, 1.3), (1.25, 1.6, 0.5, 1.2), (0.2, 1.4, 1.1, 1.7), (-0.5, 2.7, 0.4, 1.3)):
            a.b((d, d, d), (px, py, pz), lt(c, 0.12), (20, 30, 15))
        for px, py, pz, r in ((1.2, 1.2, -0.95, 30), (-1.3, 1.0, -0.9, -24), (0.5, 2.75, -0.9, 60)):
            a.b((0.2, 0.7, 0.3), (px, py, pz), g("pc", (255, 130, 50)), (0, 0, r), neon=True)
        hw, hh, hd = 2.7, 2.3, 2.2
        hy, hz = 1.65, -0.1
    elif body == "beetle":                                      # low insect with a domed back
        for sx in (-1, 1):
            for i, z in enumerate((-0.4, 0.5, 1.4)):
                a.joint("leg", (sx * 1.1, 0.75, z), sx if i % 2 else -sx)
                a.b((1.0, 0.3, 0.32), (sx * 1.55, 0.55, z), dark, (0, 0, sx * -24))
                a.b((0.3, 0.55, 0.32), (sx * 2.0, 0.27, z), dark)
        a.now, neck = 0, (0, 1.4, -0.6)
        a.soft((2.7, 0.7, 3.0), (0, 0.85, 0.55), dark, 0.2)
        for sx in (-1, 1):
            a.soft((1.42, 1.4, 2.9), (sx * 0.74, 1.65, 0.7), c, 0.42)
        a.b((0.14, 1.36, 2.7), (0, 1.74, 0.72), dark)
        hw, hh, hd = g("head", (2.2, 1.8, 1.6))
        hy, hz = 1.55, -1.25
    a.now = 0
    if neck:
        a.joint("head", neck)
    skull = a.now
    a.soft((hw, hh, hd), (0, hy, hz), g("face", c), 0.34, **K)
    front, top = hz - hd / 2, hy + hh / 2
    # ---------------------------------------------------------------- face
    e = g("eye", 0.72)
    ex, ey = g("ex", 0.72), hy + g("ey", 0.08)
    if g("mask"):                                               # lighter muzzle half of the face
        a.b((hw * 0.72, hh * 0.44, 0.16), (0, hy - hh * 0.2, front - 0.02), g("mask"))
    if g("eyepatch"):
        for sx in ((-1, 1) if g("eyepatch2", True) else (1,)):
            a.b((e * 1.6, e * 1.7, 0.12), (sx * ex, ey, front - 0.02), g("eyepatch"))
    iris = g("iris", INK)
    if g("visor"):
        a.b((hw * 0.84, 1.0, 0.24), (0, ey, front - 0.04), (30, 34, 52))
        for sx in (-1, 1):
            a.b((0.5, 0.5, 0.1), (sx * 0.55, ey, front - 0.17), g("visor"), neon=True)
    elif g("oneeye"):
        a.b((1.25, 1.25, 0.14), (0, ey, front - 0.05), WHITE)
        a.b((0.75, 0.85, 0.1), (0, ey, front - 0.13), iris)
        a.b((0.28, 0.28, 0.06), (-0.16, ey + 0.22, front - 0.19), WHITE, neon=True)
    else:
        for sx in (-1, 1):
            a.b((e * 0.82, e * 1.15, 0.14), (sx * ex, ey, front - 0.08), INK)
            if iris != INK:
                a.b((e * 0.62, e * 0.6, 0.06), (sx * ex, ey - e * 0.2, front - 0.16), iris)
            a.b((e * 0.36, e * 0.36, 0.06), (sx * ex - e * 0.14, ey + e * 0.28, front - 0.18), WHITE, neon=True)
    if g("blush", True):
        for sx in (-1, 1):
            a.b((0.5, 0.24, 0.06), (sx * (ex + 0.34), ey - e * 0.86, front - 0.05), g("blushc", BLUSH))
    my = hy - hh * 0.2
    m = g("muzzle", "nose")
    mc = g("mc", c2)
    if m == "nose":
        a.b((0.95, 0.6, 0.26), (0, my - 0.1, front - 0.1), mc)
        a.b((0.36, 0.24, 0.12), (0, my + 0.1, front - 0.27), g("nose", INK))
    elif m == "long":
        a.b((1.15, 0.75, 0.75), (0, my - 0.12, front - 0.35), mc)
        a.b((0.42, 0.28, 0.12), (0, my + 0.12, front - 0.77), g("nose", INK))
    elif m == "snout":
        a.b((1.15, 0.75, 0.4), (0, my, front - 0.18), mc)
        for sx in (-1, 1):
            a.b((0.2, 0.32, 0.06), (sx * 0.25, my, front - 0.4), dk(mc, 0.45))
    elif m == "beak":
        a.b((0.75, 0.32, 0.6), (0, my + 0.08, front - 0.26), g("beak", (255, 170, 50)))
        a.b((0.6, 0.2, 0.42), (0, my - 0.18, front - 0.18), dk(g("beak", (255, 170, 50)), 0.18))
    elif m == "smile":
        a.b((0.55, 0.14, 0.08), (0, my - 0.1, front - 0.05), INK)
        for sx in (-1, 1):
            a.b((0.14, 0.22, 0.08), (sx * 0.32, my, front - 0.05), INK)
    elif m == "fangs":
        a.b((0.9, 0.16, 0.08), (0, my, front - 0.05), INK)
        for sx in (-1, 1):
            a.b((0.18, 0.34, 0.1), (sx * 0.3, my - 0.16, front - 0.07), WHITE)
    elif m == "teeth":
        a.b((1.5, 0.3, 0.1), (0, my - 0.06, front - 0.04), INK)
        for i in range(4):
            a.b((0.22, 0.22, 0.08), (-0.51 + i * 0.34, my, front - 0.1), WHITE)
    # ---------------------------------------------------------------- ears and things on the head
    ec, ein = g("earc", c), g("ein", lt(BLUSH, 0.25))
    x = hw / 2
    for sx in (-1, 1):
        ear = g("ears")
        if ear == "cat":
            a.tri((sx * (x - 0.55), top - 0.12, hz + 0.1), 1.15, 1.1, 0.5, ec, (0, 0, -sx * 8))
            a.tri((sx * (x - 0.55), top - 0.1, hz - 0.18), 0.65, 0.65, 0.1, ein, (0, 0, -sx * 8))
        elif ear == "fox":
            a.tri((sx * (x - 0.6), top - 0.15, hz + 0.1), 1.4, 1.7, 0.55, ec, (0, 0, -sx * 14))
            a.tri((sx * (x - 0.6), top - 0.1, hz - 0.2), 0.8, 1.05, 0.1, ein, (0, 0, -sx * 14))
        elif ear == "bunny":
            a.push((sx * 0.65, top - 0.1, hz + 0.1), (0, 0, -sx * 9))
            a.soft((0.75, 2.3, 0.5), (0, 1.1, 0), ec, 0.16)
            a.b((0.38, 1.6, 0.1), (0, 1.05, -0.24), ein)
            a.pop()
        elif ear == "bear":
            a.soft((0.95, 0.95, 0.55), (sx * (x - 0.38), top + 0.12, hz + 0.1), ec, 0.2)
            a.b((0.45, 0.45, 0.1), (sx * (x - 0.38), top + 0.12, hz - 0.2), ein)
        elif ear == "mouse":
            a.soft((1.6, 1.6, 0.4), (sx * (x + 0.15), top + 0.25, hz + 0.2), ec, 0.36)
            a.b((0.95, 0.95, 0.1), (sx * (x + 0.15), top + 0.25, hz - 0.02), ein)
        elif ear == "floppy":
            a.b((0.45, 1.7, 1.0), (sx * (x + 0.12), hy + 0.3, hz + 0.1), ec, (0, 0, sx * 9))
        elif ear == "cow":
            a.b((0.95, 0.5, 0.35), (sx * (x + 0.36), top - 0.5, hz + 0.2), ec, (0, 0, -sx * 14))
            a.b((0.55, 0.25, 0.1), (sx * (x + 0.36), top - 0.5, hz + 0.0), ein, (0, 0, -sx * 14))
        elif ear == "tuft":
            a.tri((sx * (x - 0.3), top - 0.2, hz), 0.7, 0.95, 0.4, ec, (0, 0, -sx * 26))
        elif ear == "fin":
            a.w((0.2, 1.3, 1.0), (sx * (x + 0.05), hy + 0.35, hz + 0.6), ec, (0, sx * 28, 0))
    for h in g("top", ()):
        hc = g("tc", GOLD)
        if h == "horn":
            for i in range(4):
                a.b((0.62 - i * 0.14, 0.48, 0.62 - i * 0.14), (0, top + 0.2 + i * 0.42, hz - 0.45 - i * 0.12), hc if i % 2 == 0 else lt(hc, 0.4), (-16, 0, 0), neon=g("glow", False))
        elif h == "horns":
            for sx in (-1, 1):
                a.b((0.42, 0.8, 0.42), (sx * 0.85, top + 0.3, hz + 0.1), hc, (0, 0, -sx * 22))
                a.b((0.3, 0.6, 0.3), (sx * 1.08, top + 0.85, hz + 0.1), lt(hc, 0.3), (0, 0, sx * 12))
        elif h == "backhorns":
            for sx in (-1, 1):
                a.push((sx * 0.85, top - 0.1, hz + 0.3), (48, 0, -sx * 10))
                a.b((0.5, 1.0, 0.5), (0, 0.45, 0), hc)
                a.b((0.32, 0.75, 0.32), (0, 1.2, 0.08), lt(hc, 0.3))
                a.pop()
        elif h == "antlers":
            for sx in (-1, 1):
                a.push((sx * 0.75, top - 0.1, hz + 0.15), (0, 0, -sx * 20))
                a.b((0.28, 1.6, 0.28), (0, 0.8, 0), hc, neon=g("glow", False))
                a.b((0.24, 0.8, 0.24), (sx * 0.34, 0.9, 0), hc, (0, 0, -sx * 48), neon=g("glow", False))
                a.b((0.24, 0.6, 0.24), (-sx * 0.22, 1.35, 0), hc, (0, 0, sx * 40), neon=g("glow", False))
                a.pop()
        elif h == "crest":
            for i in range(3):
                a.b((0.32, 0.6 + 0.25 * (i == 1), 0.45), (0, top + 0.25, hz - 0.5 + i * 0.45), hc)
        elif h == "crown":
            a.b((1.5, 0.36, 1.5), (0, top + 0.16, hz), GOLD_D)
            for sx in (-1, 1):
                for sz in (-1, 1):
                    a.b((0.34, 0.6, 0.34), (sx * 0.56, top + 0.6, hz + sz * 0.56), GOLD)
            a.b((0.4, 0.4, 0.14), (0, top + 0.3, hz - 0.78), g("gem", (232, 64, 84)), (0, 0, 45), neon=True)
        elif h == "halo":
            for i in range(8):
                r = i * 45
                a.push((0, top + 0.85, hz), (0, r, 0))
                a.b((0.8, 0.2, 0.24), (0, 0, -0.9), (255, 238, 150), neon=True)
                a.pop()
        elif h == "cap":                                        # mushroom hat
            a.soft((3.7, 0.9, 3.6), (0, top + 0.1, hz), hc, 0.3)
            a.soft((2.7, 0.9, 2.6), (0, top + 0.8, hz), lt(hc, 0.06), 0.3)
            for px, py, pz, s in ((0.75, 1.27, -0.4, 0.7), (-0.7, 1.27, 0.5, 0.55), (-1.1, 0.45, -1.15, 0.6), (1.35, 0.55, 0.6, 0.6)):
                a.b((s, 0.12, s), (px, top + py if py > 1 else top + 0.56, hz + pz), WHITE)
            a.b((0.7, 0.55, 0.1), (0.6, top + 0.1, hz - 1.8), WHITE)
        elif h == "leaf":
            a.b((0.2, 0.7, 0.2), (0, top + 0.3, hz), (96, 150, 60), (0, 0, 10))
            for sx in (-1, 1):
                a.b((1.0, 0.16, 0.55), (sx * 0.5, top + 0.7, hz), (98, 200, 84), (0, 0, sx * 22))
        elif h == "flower":
            for i in range(5):
                a.push((0.8, top + 0.12, hz - 0.4), (0, i * 72, 0))
                a.b((0.42, 0.18, 0.5), (0, 0, -0.42), hc)
                a.pop()
            a.b((0.44, 0.3, 0.44), (0.8, top + 0.15, hz - 0.4), (255, 224, 90))
        elif h == "flame":
            for w, y, col in ((1.2, 0.35, (255, 104, 40)), (0.85, 0.85, (255, 160, 50)), (0.45, 1.35, (255, 226, 110))):
                a.b((w, 0.8, w), (0, top + y, hz + 0.1), col, (0, 45, 0), neon=True)
        elif h == "crystals":
            for px, pz, H, rz in ((0, 0, 1.7, 0), (-0.75, 0.2, 1.1, 24), (0.75, 0.1, 1.25, -22), (0.1, 0.8, 1.0, 0)):
                a.b((0.5, H, 0.5), (px, top + H * 0.35, hz + pz), hc if H > 1.2 else lt(hc, 0.35), (0, 45, rz), neon=True)
        elif h == "antenna":
            for sx in (-1, 1):
                a.b((0.14, 1.0, 0.14), (sx * 0.65, top + 0.45, hz), dark, (0, 0, -sx * 16))
                a.b((0.42, 0.42, 0.42), (sx * 0.8, top + 1.0, hz), hc, neon=True)
        elif h == "cream":                                      # cupcake
            for i, w in enumerate((2.7, 1.9, 1.1)):
                a.soft((w, 0.75, w), (0, top + 0.2 + i * 0.6, hz), hc if i % 2 == 0 else lt(hc, 0.35), 0.24)
            a.b((0.6, 0.6, 0.6), (0, top + 1.95, hz), (232, 48, 62))
        elif h == "wool":
            for px, pz in ((-0.8, -0.5), (0.8, -0.5), (0, 0.1), (-0.75, 0.6), (0.75, 0.6)):
                a.soft((1.15, 0.9, 1.15), (px, top + 0.18, hz + pz), hc, 0.24)
        elif h == "tufthair":
            for i in range(3):
                a.b((0.34, 0.8, 0.34), (-0.3 + i * 0.3, top + 0.25, hz - 0.3), hc, (-20, 0, 24 - i * 24))
        elif h == "glaze":                                      # doughnut: glaze, a hole and sprinkles
            a.soft((hw - 0.1, 0.5, hd - 0.1), (0, top + 0.1, hz), hc, 0.2)
            for px, pz, w_ in ((-1.1, front - hz - 0.02, 0.7), (0.2, front - hz - 0.02, 0.5), (1.15, front - hz - 0.02, 0.6)):
                a.b((w_, 0.55, 0.16), (px, top - 0.25, hz + pz), hc)
            a.b((1.0, 0.1, 1.0), (0, top + 0.36, hz), dk(c, 0.35), (0, 45, 0))
            for i, (px, pz) in enumerate(((-1.0, -0.8), (0.9, -0.9), (1.1, 0.5), (-1.1, 0.6), (0, -1.05), (0.1, 1.05))):
                a.b((0.46, 0.14, 0.18), (px, top + 0.38, hz + pz), ((255, 236, 110), (110, 220, 255), (255, 255, 255))[i % 3], (0, i * 50, 0))
        elif h == "comb":
            for i in range(3):
                a.b((0.34, 0.55 + 0.25 * (i == 1), 0.5), (0, top + 0.2 + 0.1 * (i == 1), hz - 0.55 + i * 0.5), hc)
        elif h == "hat":                                        # tall hat
            a.b((2.5, 0.24, 2.4), (0, top + 0.1, hz), hc)
            a.b((1.6, 1.1, 1.5), (0, top + 0.75, hz), hc)
            a.b((1.66, 0.3, 1.56), (0, top + 0.4, hz), g("gem", (232, 64, 84)))
        elif h == "straw":                                      # flat cone hat
            for i, w_ in enumerate((3.6, 2.6, 1.6, 0.7)):
                a.soft((w_, 0.36, w_), (0, top + 0.1 + i * 0.32, hz), hc if i % 2 == 0 else lt(hc, 0.2), 0.12)
        elif h == "bolt":                                       # lightning
            for px, py, r_ in ((0.25, 0.75, -28), (-0.12, 0.25, 40), (0.05, 1.35, -28)):
                a.b((0.36, 0.85, 0.3), (px, top + py, hz), hc, (0, 0, r_), neon=True)
        elif h == "glass":                                      # space helmet
            a.soft((hw + 0.8, hh + 0.7, hd - 0.1), (0, hy + 0.05, hz + 0.45), (240, 244, 252), 0.4)
            for sx in (-1, 1):
                a.b((0.3, hh + 0.5, 0.5), (sx * (hw / 2 + 0.2), hy + 0.05, front + 0.35), (214, 222, 238))
                a.b((0.3, 0.7, 0.7), (sx * (hw / 2 + 0.45), hy, hz + 0.3), hc, neon=True)
            a.b((hw + 0.7, 0.34, 0.5), (0, top + 0.18, front + 0.35), (214, 222, 238))
            a.b((hw + 0.7, 0.34, 0.6), (0, hy - hh / 2 - 0.05, front + 0.35), (232, 110, 60))
        elif h == "dish":                                       # aerial
            a.b((0.2, 0.7, 0.2), (0.6, top + 0.3, hz + 0.2), dark)
            a.b((1.2, 1.2, 0.2), (0.6, top + 0.95, hz + 0.1), hc, (24, 0, 45))
            a.b((0.3, 0.3, 0.4), (0.6, top + 1.0, hz - 0.15), (255, 90, 90), neon=True)
        elif h == "acorn":
            a.b((0.95, 0.4, 0.95), (0, top + 0.75, hz), (128, 84, 54))
            a.soft((0.75, 0.75, 0.75), (0, top + 0.3, hz), (222, 162, 96), 0.14)
        elif h == "bow":
            for sx in (-1, 1):
                a.b((0.75, 0.62, 0.3), (0.7 + sx * 0.42, top + 0.2, hz - 0.5), hc, (0, 0, sx * 18))
            a.b((0.3, 0.3, 0.4), (0.7, top + 0.2, hz - 0.5), lt(hc, 0.4))
        elif h == "bun":                                        # pumpkin lid
            a.b((1.7, 0.4, 1.7), (0, top + 0.1, hz), hc)
            a.b((0.42, 0.8, 0.42), (0, top + 0.6, hz), (96, 140, 60), (0, 0, 12))
        elif h == "helmet":
            a.b((hw + 0.3, 0.5, hd + 0.3), (0, top - 0.15, hz), hc)
            a.soft((hw - 0.3, 0.6, hd - 0.3), (0, top + 0.35, hz), hc, 0.2)
            a.b((0.5, 0.5, 0.16), (0, top - 0.12, hz - hd / 2 - 0.2), GOLD, (0, 0, 45))
        elif h == "headdress":                                  # sphinx
            for sx in (-1, 1):
                a.b((0.5, 2.5, 1.7), (sx * (hw / 2 + 0.2), hy - 0.15, hz + 0.25), (54, 120, 220))
                a.b((0.56, 0.4, 1.76), (sx * (hw / 2 + 0.2), hy + 0.45, hz + 0.25), GOLD)
                a.b((0.56, 0.4, 1.76), (sx * (hw / 2 + 0.2), hy - 0.55, hz + 0.25), GOLD)
            a.b((hw + 0.9, 0.5, 1.9), (0, top + 0.1, hz + 0.2), (54, 120, 220))
            a.b((0.4, 0.8, 0.3), (0, top + 0.5, hz - 0.8), GOLD, neon=True)
    # ---------------------------------------------------------------- back: tail, wings, patterns
    bz = {"quad": 1.5, "bird": 1.1, "biped": 0.8, "blob": 1.35, "fish": 2.05}.get(body, 1.0)
    by = {"quad": 1.6, "bird": 1.5, "biped": 1.3, "blob": 0.9, "fish": 2.0}.get(body, 1.6)
    t, tc = g("tail"), g("tailc", c)
    a.now = 0
    if t:
        a.joint("tail", (0, by, bz))
    if t == "short":
        a.soft((0.8, 0.8, 0.7), (0, by + 0.2, bz + 0.25), tc, 0.2)
    elif t == "long":
        for i in range(4):
            a.b((0.42, 0.42, 0.6), (0, by + 0.1 + i * 0.36, bz + 0.25 + i * 0.28 - (i == 3) * 0.2), tc if i < 3 else g("tip", tc), (-38 - i * 12, 0, 0))
    elif t == "fluffy":
        a.push((0, by + 0.1, bz), (-34, 0, 0))
        a.soft((0.9, 0.9, 1.0), (0, 0, 0.4), tc, 0.2)
        a.soft((1.3, 1.3, 1.3), (0, 0, 1.3), tc, 0.3)
        a.soft((0.9, 0.9, 0.7), (0, 0, 2.05), g("tip", WHITE), 0.2)
        a.pop()
    elif t == "thick":
        for i in range(4):
            a.b((1.3 - i * 0.28, 1.05 - i * 0.22, 0.8), (0, by - 0.35 - i * 0.12, bz + 0.2 + i * 0.62), tc, (6, 0, 0))
        if g("tip"):
            a.b((0.8, 0.8, 0.5), (0, by - 0.82, bz + 2.55), g("tip"), (0, 0, 45), neon=g("glow", False))
    elif t == "fish":
        for sy in (-1, 1):
            a.b((0.26, 1.5, 0.75), (0, by + sy * 0.6, bz + 0.6), tc, (-sy * 38, 0, 0))
    elif t == "feathers":
        for i in range(-1, 2):
            a.b((0.6, 0.24, 1.7), (i * 0.5, by + 0.25 - abs(i) * 0.08, bz + 0.65), tc if i else g("tip", lt(tc)), (24, i * 16, 0), neon=g("glow", False))
    elif t == "sting":
        for i, (y, z) in enumerate(((0.1, 0.4), (0.7, 0.8), (1.4, 0.8), (2.0, 0.4))):
            a.b((0.7 - i * 0.06, 0.75, 0.7 - i * 0.06), (0, by + y, bz + z), tc if i % 2 == 0 else lt(tc, 0.2), (-20 + i * 25, 0, 0))
        a.b((0.3, 0.8, 0.3), (0, by + 2.3, bz - 0.15), g("tip", (255, 90, 90)), (60, 0, 0), neon=True)
    elif t == "curl":                                           # rolled up tail of a chameleon
        for y, z, d in ((0.0, 0.3, 0.6), (0.3, 0.8, 0.55), (0.9, 1.05, 0.5), (1.4, 0.75, 0.45), (1.3, 0.3, 0.4), (0.9, 0.35, 0.35)):
            a.b((0.45, d, d), (0, by + y, bz + z), tc)
    elif t == "fan":                                            # turkey or peacock
        for i in range(-3, 4):
            a.push((0, by + 0.1, bz + 0.1), (18, 0, -i * 24))
            a.b((0.72, 2.6, 0.22), (0, 1.6, 0), tc if i % 2 else lt(tc, 0.3))
            a.b((0.76, 0.6, 0.26), (0, 2.75, 0), g("tip", GOLD))
            a.pop()
    elif t == "nine":                                           # many tails of a kitsune
        for i in range(-2, 3):
            a.push((0, by + 0.1, bz), (-46 + abs(i) * 9, i * 27, 0))
            a.soft((0.7, 0.7, 1.2), (0, 0, 0.6), tc, 0.16)
            a.soft((0.95, 0.95, 1.1), (0, 0, 1.55), tc, 0.22)
            a.soft((0.65, 0.65, 0.6), (0, 0, 2.3), g("tip", WHITE), 0.16)
            a.pop()
    elif t == "mane":
        for i in range(3):
            a.b((0.6, 0.7, 0.6), (0, by + 0.35 - i * 0.45, bz + 0.25 + i * 0.12), tc if i % 2 == 0 else lt(tc, 0.35), (-20, 0, 0))
    wing, wc = g("wings"), g("wc", c2)
    wx, wy, wz = {"quad": (1.1, 1.9, 0.2), "bird": (1.1, 1.75, 0.2), "biped": (0.9, 2.2, 0.6), "blob": (1.3, 1.8, 0.4), "fish": (0.95, 2.0, 0.7),
                  "bug": (0.8, 2.5, 0.5), "horse": (0.7, 2.2, 0.8), "cloud": (1.9, 1.9, 0.5), "beetle": (0.9, 2.2, 0.8)}.get(body, (1.0, 2.0, 0.4))
    for sx in (-1, 1):
        if wing == "claws":
            a.joint("arm", (sx * 1.5, 0.95, -0.6), sx)
        elif wing:
            a.joint("wing", (sx * wx, wy, wz), sx)
        if wing == "small":
            a.b((0.3, 1.2, 1.4), (sx * (wx + 0.12), wy - 0.2, wz + 0.1), wc, (0, 0, sx * 16))
        elif wing == "feather":
            a.push((sx * wx, wy + 0.1, wz), (0, sx * -18, sx * 28))
            a.b((2.2, 0.32, 1.1), (sx * 1.0, 0, 0), wc, neon=g("glow", False))
            a.b((1.7, 0.26, 0.8), (sx * 0.95, -0.05, 0.85), lt(wc, 0.35), neon=g("glow", False))
            a.b((1.1, 0.2, 0.6), (sx * 0.8, -0.1, 1.5), wc, neon=g("glow", False))
            a.pop()
        elif wing == "bat":
            a.push((sx * wx, wy + 0.2, wz), (0, sx * -14, sx * 30))
            a.b((2.6, 0.24, 0.3), (sx * 1.25, 0, -0.3), dark)
            for i in range(3):
                a.b((0.8, 0.12, 1.7 - i * 0.45), (sx * (0.45 + i * 0.82), -0.02, 0.6 - i * 0.2), wc, neon=g("glow", False))
            a.pop()
        elif wing == "fairy":
            for s, y, r in ((1.0, 0.7, 34), (0.7, -0.3, -14)):
                a.b((1.9 * s, 0.12, 1.2 * s), (sx * (wx + 0.8 * s), wy + y, wz + 0.4), wc, (0, 0, sx * r), glass=True)
        elif wing == "butterfly":
            a.push((sx * 0.75, 2.4, 0.7), (0, 0, sx * 32))
            a.soft((2.4, 0.2, 2.0), (sx * 1.25, 0.1, -0.5), wc, 0.4)
            a.soft((1.8, 0.2, 1.6), (sx * 0.95, 0.05, 1.05), lt(wc, 0.35), 0.36)
            a.b((0.75, 0.24, 0.75), (sx * 1.6, 0.12, -0.6), g("wd", GOLD), (0, 45, 0))
            a.b((0.5, 0.24, 0.5), (sx * 1.1, 0.08, 1.1), g("wd", GOLD), (0, 45, 0))
            a.pop()
        elif wing == "manta":
            a.push((sx * 0.9, 1.9, 0.6), (0, 0, sx * 12))
            a.b((1.5, 0.5, 2.4), (sx * 0.7, 0, 0), wc)
            a.b((1.2, 0.36, 1.7), (sx * 1.9, 0.02, -0.1), lt(wc, 0.18))
            a.b((0.9, 0.24, 0.9), (sx * 2.8, 0.04, -0.2), wc)
            a.pop()
        elif wing == "paper":
            a.push((sx * 0.9, 1.9, 0.2), (0, 0, sx * 34))
            a.w((0.16, 2.6, 1.9), (sx * 1.3, 0, 0), wc, (0, 0, sx * -90))
            a.b((2.2, 0.18, 0.2), (sx * 1.2, 0.08, 0.75), g("wd", GOLD))
            a.pop()
        elif wing == "fins":
            a.w((0.24, 0.9, 1.4), (sx * (wx + 0.35), wy - 0.55, wz), wc, (0, 0, sx * 58))
        elif wing == "claws":
            a.b((0.4, 0.4, 1.0), (sx * 1.7, 0.95, -1.0), c, (0, sx * 24, 0))
            a.soft((1.1, 0.95, 0.95), (sx * 1.95, 1.25, -1.9), wc, 0.24)
            a.b((0.3, 0.4, 0.7), (sx * 1.7, 1.4, -2.5), lt(wc, 0.2))
    a.now, bare = 0, len(a.rows)
    p, pc = g("pattern"), g("pc", dark)
    if p == "stripes":
        for z in (-0.25, 0.45, 1.1):
            for sx in (-1, 1):
                a.b((0.1, 0.95, 0.28), (sx * 1.13, 1.6, z), pc)
            a.b((1.3, 0.1, 0.28), (0, 2.28, z), pc)
        for i in (-1, 0, 1):
            a.b((0.26, 0.1, 1.0 - abs(i) * 0.3), (i * 0.52, top - 0.0, hz - 0.35), pc)
    elif p == "spots":
        for px, py, pz, s in ((1.12, 1.7, 0.7, 0.6), (-1.12, 1.4, 0.2, 0.7), (1.12, 1.2, -0.2, 0.4), (-1.12, 1.8, 1.0, 0.4)):
            a.b((0.1, s, s), (px, py, pz), pc)
        a.b((0.75, 0.1, 0.75), (0.4, 2.27, 0.6), pc)
        a.b((0.7, 0.1, 0.7), (-0.55, top, hz + 0.3), pc)
    elif p == "spikes":
        for i in range(3):
            for px in (-0.6, 0, 0.6):
                a.b((0.34, 0.9, 0.34), (px, 2.3 - abs(px) * 0.25, 0.15 + i * 0.62), pc, (38, 0, -px * 30))
            a.b((0.4, 0.8, 0.4), (-0.7 + i * 0.7, top + 0.1, hz + 0.75), pc, (40, 0, 0))
    elif p == "back":
        for i in range(4):
            a.b((0.28, 0.75 - i * 0.08, 0.6), (0, 2.45 - i * 0.05, -0.25 + i * 0.6), pc, (45, 0, 0), neon=g("glow", False))
        a.b((0.28, 0.7, 0.6), (0, top + 0.1, hz + 0.4), pc, (45, 0, 0), neon=g("glow", False))
    elif p == "shell":
        a.soft((2.9, 1.5, 2.9), (0, 2.0, 0.55), pc, 0.45)
        a.soft((2.0, 0.6, 2.0), (0, 2.85, 0.55), lt(pc, 0.18), 0.24)
        for sx in (-1, 1):
            a.b((0.1, 0.65, 0.9), (sx * 1.44, 2.0, 0.55), lt(pc, 0.3))
    elif p == "snail":
        for i, (r, col) in enumerate(((2.5, pc), (1.7, lt(pc, 0.3)), (0.9, pc))):
            a.b((1.3 + i * 0.12, r, r * 0.6), (0, 2.2, 1.0), col)
            a.b((1.28 + i * 0.12, r * 0.6, r), (0, 2.2, 1.0), col)
    elif p == "stars":
        for px, py, pz in ((1.14, 1.8, 0.4), (-1.14, 1.4, 0.9), (1.14, 1.2, 1.1), (-1.14, 1.9, -0.1), (0.5, 2.28, 0.5), (-0.4, 2.28, 1.1)):
            top_ = py > 2.2
            a.b((0.34, 0.08, 0.34) if top_ else (0.08, 0.34, 0.34), (px, py, pz), pc, (0, 45, 0) if top_ else (45, 0, 0), neon=True)
        a.b((0.34, 0.08, 0.34), (0.8, top + 0.01, hz + 0.3), pc, (0, 45, 0), neon=True)
    elif p == "wool":
        for px, py, pz in ((-0.8, 2.1, -0.3), (0.8, 2.1, -0.3), (0, 2.35, 0.4), (-0.85, 2.1, 1.1), (0.85, 2.1, 1.1), (-1.15, 1.5, 0.4), (1.15, 1.5, 0.4), (0, 1.8, 1.5)):
            a.soft((1.2, 1.0, 1.2), (px, py, pz), pc, 0.26)
    elif p == "crystals":
        for px, pz, H, rz in ((0, 0.2, 1.3, 0), (-0.6, 0.8, 1.0, 22), (0.6, 0.9, 1.1, -22), (0, 1.3, 0.8, 0)):
            a.b((0.42, H, 0.42), (px, 2.3 + H * 0.2, pz), pc, (0, 45, rz), neon=True)
    elif p == "cracks":
        for px, py, pz, r in ((1.14, 1.5, 0.2, 30), (1.14, 1.3, 0.9, -30), (-1.14, 1.5, 0.5, 30), (-1.14, 1.2, -0.2, -30)):
            a.b((0.1, 0.9, 0.2), (px, py, pz), pc, (r, 0, 0), neon=True)
        a.b((0.2, 0.1, 1.4), (0.3, 2.28, 0.5), pc, (0, 24, 0), neon=True)
        a.b((0.2, 0.1, 1.2), (-0.4, top + 0.01, hz), pc, (0, -30, 0), neon=True)
    elif p == "dots":                                           # beetle spots
        for sx in (-1, 1):
            for x_, y_, z_ in ((1.47, 1.7, 0.1), (1.47, 1.5, 1.2)):
                a.b((0.08, 0.55, 0.55), (sx * x_, y_, z_), pc, (45, 0, 0))
            for x_, z_ in ((0.75, 0.2), (0.8, 1.35)):
                a.b((0.55, 0.08, 0.55), (sx * x_, 2.36, z_), pc, (0, 45, 0))
    elif p == "spider":
        for sx in (-1, 1):
            for i, z in enumerate((-0.75, 0.05, 0.85, 1.6)):
                a.joint("leg", (sx * 1.2, 1.2, z), sx if i % 2 else -sx)
                a.push((sx * 1.2, 1.0, z), (0, sx * (24 - i * 18), 0))
                a.b((1.5, 0.34, 0.34), (sx * 0.7, 0.42, 0), pc, (0, 0, sx * 32))
                a.b((0.32, 1.5, 0.32), (sx * 1.5, 0.05, 0), lt(pc, 0.3), (0, 0, sx * 10))
                a.pop()
    elif p == "puff":                                           # spines of a round fish
        for px, py, pz in ((1.35, 2.9, -0.3), (-1.35, 2.9, -0.3), (1.4, 1.4, -0.2), (-1.4, 1.4, -0.2), (1.2, 2.2, 1.0), (-1.2, 2.2, 1.0), (0, 3.55, -0.4), (0, 3.2, 0.9), (0.8, 0.95, 0.7), (-0.8, 0.95, 0.7)):
            a.b((0.32, 0.62, 0.32), (px, py, pz), pc, (0, 0, -px * 50))
    elif p == "icing":
        a.b((0.2, 0.2, 0.2), (0, 0.6, -0.9), pc)
        for px, py in ((-0.35, 1.3), (0.35, 1.3), (0, 1.75)):
            a.b((0.32, 0.32, 0.12), (px, py, -0.9), pc, (0, 0, 45))
    elif p == "chest":
        a.soft((1.5, 1.3, 0.3), (0, 1.75, -0.86), pc, 0.12)
    elif p == "legs8":
        for i in range(6):
            r = i * 60 + 30
            a.joint("leg", (0, 0.5, 0), 1 if i % 2 else -1)
            a.push((0, 0.35, 0), (0, r, 0))
            a.b((0.7, 0.7, 1.2), (0, 0, -1.6), c)
            a.b((0.55, 0.5, 0.6), (0, 0.18, -2.3), lt(c, 0.25))
            a.pop()
    elif p == "armor":
        for sx in (-1, 1):
            a.soft((0.9, 0.7, 1.2), (sx * 1.3, 2.35, -0.05), pc, 0.18)
        a.b((1.7, 0.34, 1.9), (0, 0.92, 0), pc)
        a.b((0.56, 0.56, 0.16), (0, 1.75, -0.92), g("gem", (232, 64, 84)), (0, 0, 45), neon=True)
    for row in a.rows[bare:]:                                   # patterns on the head move with it
        if skull and not row[-1] and row[5] >= top - 0.05 and body != "horse":
            row[-1] = skull
    a.now = skull
    if g("mane"):
        a.soft((hw + 1.0, hh + 0.9, 1.0), (0, hy, hz + 0.85), g("mane"), 0.5)
    if g("forelock"):
        a.b((0.9, 0.5, 1.1), (0, top + 0.1, hz - 0.4), g("forelock"))
        for i in range(3):
            a.b((0.5, 0.8, 0.6), (0, top - 0.25 - i * 0.55, hz + 1.2 + i * 0.12), g("forelock") if i % 2 == 0 else lt(g("forelock"), 0.35))
    if g("trunk"):
        for i in range(3):
            a.b((0.62 - i * 0.08, 0.5, 0.62 - i * 0.08), (0, my - 0.05 - i * 0.42, front - 0.3 - i * 0.12), c)
    if g("collar"):
        a.b((1.9, 0.36, 1.3), (0, hy - hh / 2 - 0.02, hz + 0.5), g("collar"))
        a.b((0.42, 0.42, 0.42), (0, hy - hh / 2 - 0.22, hz - 0.2), GOLD)
    if g("lamp"):                                               # light on a thread in front of the face
        a.b((0.14, 0.9, 0.14), (0, top + 0.35, front + 0.3), dark, (-24, 0, 0))
        a.b((0.5, 0.5, 0.5), (0, top + 0.75, front - 0.05), g("lamp"), neon=True)
    a.now = 0
    if g("hump"):
        a.soft((1.4, 1.0, 1.3), (0, 2.5, 0.5), c, 0.3)
        a.b((1.7, 0.3, 1.0), (0, 2.25, 0.5), g("hump"))
    k = spec.get("k", (1.0, 1.08, 1.18, 1.36)[spec["r"]])
    used = sorted({r[-1] for r in a.rows if r[-1]})             # joints without parts are left out
    number = {old: i + 1 for i, old in enumerate(used)}
    joints = [[a.joints[j - 1][0]] + [round(v * k, 2) for v in a.joints[j - 1][1:4]] + a.joints[j - 1][4:] for j in used]
    rows = [[r[0]] + [round(v * k, 2) for v in r[1:4]] + [round(v * k, 2) for v in r[4:7]] + r[7:-1] + ([number[r[-1]]] if r[-1] else []) for r in a.rows]
    return rows, joints


O, Y = (255, 150, 60), (255, 214, 84)
ICE = (150, 222, 255)
# eight pets of every world in the order: 3 usual, 2 rare, 2 epic, 1 legendary
PETS = [
    # 1 sunny meadow
    dict(n="Щенок", c=(214, 150, 92), ears="floppy", earc=(150, 92, 56), tail="long", muzzle="long", mc=(250, 226, 192), collar=(232, 64, 72)),
    dict(n="Пчёлка", c=(255, 206, 60), c2=(66, 48, 50), body="bug", muzzle="smile", wings="fairy", wc=(214, 240, 255), top=("antenna",), tc=(255, 236, 130), sting=(66, 48, 50), dark=(66, 48, 50), hover=1),
    dict(n="Божья коровка", c=(232, 54, 56), body="beetle", face=(56, 46, 58), muzzle="smile", top=("antenna",), tc=(255, 224, 120), pattern="dots", pc=(46, 38, 48), dark=(56, 46, 58), eyepatch=(250, 246, 240), mask=(250, 246, 240)),
    dict(n="Котёнок", c=(255, 176, 84), ears="cat", tail="long", pattern="stripes", pc=(226, 126, 44), nose=(240, 110, 130)),
    dict(n="Бабочка", c=(120, 92, 170), c2=(160, 130, 214), body="bug", face=(255, 214, 178), muzzle="smile", wings="butterfly", wc=(76, 176, 255), wd=(255, 232, 110), top=("antenna", "bow"), tc=(255, 130, 190), dark=(92, 70, 140), hover=1),
    dict(n="Крольчонок", c=(250, 246, 250), ears="bunny", tail="short", nose=(255, 130, 160), top=("flower",), tc=(255, 150, 200), dark=(224, 214, 230)),
    dict(n="Луговой пони", c=(196, 132, 84), c2=(255, 236, 206), ears="cat", muzzle="snout", mc=(255, 236, 206), forelock=(255, 244, 214), tail="mane", tailc=(255, 236, 190), top=("flower",), tc=(255, 214, 70), dark=(255, 236, 206), pattern="spots", pc=(255, 236, 206)),
    dict(n="Солнечный лисёнок", c=(255, 170, 40), c2=(255, 246, 214), ears="fox", tail="fluffy", tip=(255, 246, 190), mask=(255, 246, 214), top=("halo",), iris=(255, 190, 60), dark=(150, 74, 30)),
    # 2 berry grove
    dict(n="Мышонок", c=(178, 170, 196), ears="mouse", tail="long", tailc=(255, 170, 186), nose=(255, 120, 150)),
    dict(n="Клубничка", c=(238, 58, 74), body="blob", muzzle="smile", top=("leaf", "bun"), tc=(98, 190, 80), dark=(204, 40, 62), head=(2.8, 2.7, 2.6), pattern="icing", pc=(255, 224, 130)),
    dict(n="Белочка", c=(214, 112, 56), c2=(255, 232, 206), ears="tuft", mask=(255, 232, 206), tail="fluffy", tip=(255, 206, 150), muzzle="nose", top=("acorn",), dark=(160, 78, 40)),
    dict(n="Ёжик", c=(226, 186, 140), face=(246, 214, 170), ears="bear", earc=(200, 150, 104), pattern="spikes", pc=(118, 78, 62), muzzle="long", mc=(255, 232, 200)),
    dict(n="Черничный енот", c=(92, 104, 176), c2=(214, 222, 255), ears="bear", eyepatch=(48, 50, 98), iris=(150, 190, 255), mask=(214, 222, 255), tail="fluffy", tip=(48, 50, 98), dark=(56, 60, 112), top=("leaf",)),
    dict(n="Малиновый мишка", c=(226, 66, 108), c2=(255, 182, 204), ears="bear", tail="short", top=("leaf",), pattern="spots", pc=(250, 128, 160)),
    dict(n="Вишнёвая панда", c=(190, 48, 66), c2=(255, 240, 236), ears="bear", earc=(255, 240, 236), ein=(190, 48, 66), eyepatch=(255, 240, 236), muzzle="long", mc=(255, 240, 236), tail="fluffy", tip=(110, 30, 46), dark=(84, 28, 42), top=("flower",), tc=(255, 170, 200)),
    dict(n="Ягодный олень", c=(150, 84, 190), c2=(240, 214, 255), ears="cow", muzzle="long", tail="short", tailc=(240, 214, 255), top=("antlers",), tc=(255, 126, 176), glow=True, pattern="stars", pc=(255, 190, 220)),
    # 3 mushroom woods
    dict(n="Грибочек", c=(250, 232, 206), body="blob", muzzle="smile", top=("cap",), tc=(230, 62, 62), dark=(226, 200, 166)),
    dict(n="Гусеничка", c=(120, 206, 84), c2=(196, 236, 110), body="worm", face=(150, 220, 90), muzzle="smile", top=("antenna",), tc=(255, 150, 70), dot=(255, 150, 70), dark=(84, 150, 60)),
    dict(n="Светлячок", c=(92, 78, 116), c2=(64, 54, 86), body="bug", back=(224, 255, 110), glow=True, belt=(170, 230, 80), muzzle="smile", wings="fairy", wc=(220, 255, 190), top=("antenna",), tc=(224, 255, 110), dark=(64, 54, 86), hover=1, iris=(180, 240, 90)),
    dict(n="Улитка", c=(190, 214, 120), pattern="snail", pc=(214, 120, 84), top=("antenna",), tc=(255, 224, 110), muzzle="smile", feet=(160, 186, 96)),
    dict(n="Барсучок", c=(108, 108, 122), c2=(245, 245, 250), ears="bear", earc=(60, 58, 70), eyepatch=(52, 50, 62), mask=(245, 245, 250), muzzle="long", mc=(245, 245, 250), tail="short", dark=(52, 50, 62), top=("leaf",)),
    dict(n="Совёнок", c=(150, 108, 78), c2=(240, 214, 170), body="bird", ears="tuft", wings="small", wc=(116, 80, 58), muzzle="beak", eyepatch=(255, 240, 210), eye=0.86, iris=(255, 190, 40), tail="feathers", blush=False),
    dict(n="Мшистый тролль", c=(118, 168, 84), c2=(178, 214, 118), body="biped", muzzle="fangs", ears="floppy", earc=(118, 168, 84), top=("cap",), tc=(150, 96, 190), dark=(92, 72, 56), iris=(255, 206, 70), blush=False),
    dict(n="Дух леса", c=(92, 190, 122), c2=(214, 255, 206), ears="fox", tail="fluffy", tailc=(66, 156, 100), tip=(200, 255, 170), top=("antlers", "leaf"), tc=(196, 255, 140), glow=True, iris=(180, 255, 120)),
    # 4 palm beach
    dict(n="Крабик", c=(255, 98, 72), body="blob", head=(3.0, 1.8, 2.4), wings="claws", wc=(255, 98, 72), muzzle="smile", top=("antenna",), tc=(255, 240, 220), ey=0.2),
    dict(n="Чайка", c=(248, 250, 255), c2=(255, 255, 255), body="bird", muzzle="beak", beak=(255, 176, 50), wings="feather", wc=(150, 166, 190), tail="feathers", tailc=(150, 166, 190), tip=(250, 250, 255), top=("hat",), tc=(56, 104, 190)),
    dict(n="Морская звёздочка", c=(255, 140, 96), body="star", muzzle="smile", ex=0.55, eye=0.62),
    dict(n="Черепашка", c=(142, 206, 104), pattern="shell", pc=(66, 140, 88), muzzle="smile", tail="short", dark=(106, 170, 80)),
    dict(n="Тюленёнок", c=(140, 158, 186), c2=(222, 232, 246), body="blob", muzzle="nose", mc=(236, 242, 252), wings="fins", wc=(116, 134, 164), dark=(116, 134, 164), tail="fish", head=(2.7, 2.4, 2.4), collar=(255, 206, 72)),
    dict(n="Попугай", c=(44, 172, 240), c2=(255, 220, 80), body="bird", muzzle="beak", beak=(255, 120, 60), wings="feather", wc=(56, 206, 110), tail="feathers", tailc=(236, 72, 72), tip=(255, 210, 70), top=("tufthair",), tc=(255, 210, 70)),
    dict(n="Фламинго", c=(255, 128, 168), c2=(255, 196, 214), body="bird", muzzle="beak", beak=(56, 46, 60), wings="feather", wc=(255, 160, 190), tail="feathers", tailc=(255, 104, 150), tip=(255, 214, 226), top=("bow",), tc=(80, 200, 255), feet=(255, 110, 150)),
    dict(n="Акулёнок", c=(92, 132, 178), c2=(240, 246, 252), body="fish", muzzle="teeth", tail="fish", wings="fins", wc=(74, 110, 154), pattern="back", pc=(74, 110, 154), iris=(120, 220, 255), hover=1),
    # 5 autumn farm
    dict(n="Цыплёнок", c=(255, 222, 92), c2=(255, 240, 170), body="bird", muzzle="beak", wings="small", wc=(250, 198, 62), top=("tufthair",), tc=(255, 170, 60)),
    dict(n="Утёнок", c=(252, 252, 246), c2=(255, 255, 255), body="bird", muzzle="beak", beak=(255, 150, 40), wings="small", wc=(232, 236, 240), top=("straw",), tc=(240, 200, 110), tail="short", feet=(255, 150, 40)),
    dict(n="Ягнёнок", c=(244, 214, 190), face=(244, 214, 190), ears="cow", earc=(244, 214, 190), pattern="wool", pc=(255, 252, 244), top=("wool",), tc=(255, 252, 244), collar=(232, 90, 60), dark=(150, 110, 88)),
    dict(n="Поросёнок", c=(255, 176, 190), ears="cat", earc=(240, 140, 160), muzzle="snout", mc=(246, 136, 160), tail="short", tailc=(240, 140, 160), dark=(214, 110, 136)),
    dict(n="Козлёнок", c=(240, 236, 226), c2=(196, 146, 100), ears="cow", ein=(250, 180, 180), muzzle="long", mc=(255, 250, 240), top=("backhorns",), tc=(150, 120, 96), tail="short", pattern="spots", pc=(196, 146, 100), dark=(110, 82, 64), collar=(96, 170, 80)),
    dict(n="Тыквенный кот", c=(72, 58, 84), c2=(110, 90, 126), ears="cat", tail="long", tip=O, top=("bun",), tc=(255, 140, 44), iris=(255, 160, 40), collar=(255, 140, 44), nose=(255, 150, 60)),
    dict(n="Индюк-важнюк", c=(134, 78, 50), c2=(196, 132, 84), body="bird", muzzle="beak", beak=(255, 190, 70), wings="small", wc=(104, 60, 42), tail="fan", tailc=(196, 84, 44), tip=(255, 206, 90), top=("hat",), tc=(60, 50, 60), feet=(240, 160, 60)),
    dict(n="Золотой бычок", c=(255, 206, 74), c2=(255, 240, 180), ears="cow", muzzle="snout", mc=(255, 236, 190), top=("horns", "crown"), tc=(255, 250, 236), tail="long", tip=(214, 130, 40), dark=(200, 124, 36)),
    # 6 snow valley
    dict(n="Пингвинёнок", c=(58, 72, 104), c2=(252, 252, 255), body="bird", muzzle="beak", wings="small", wc=(46, 58, 88), mask=(252, 252, 255), eyepatch=(252, 252, 255), collar=(232, 64, 72)),
    dict(n="Снежный зайчик", c=(250, 252, 255), ears="bunny", ein=(170, 210, 255), tail="short", collar=(226, 66, 76), nose=(120, 160, 230), dark=(206, 222, 244), iris=(90, 160, 240)),
    dict(n="Снеговичок", c=(252, 253, 255), c2=(230, 240, 252), body="biped", muzzle="smile", top=("hat",), tc=(56, 60, 84), collar=(226, 66, 76), dark=(214, 226, 242), pattern="icing", pc=(56, 60, 84)),
    dict(n="Хаски", c=(120, 138, 170), c2=(250, 252, 255), ears="fox", tail="fluffy", mask=(250, 252, 255), muzzle="long", mc=(250, 252, 255), iris=(90, 190, 255), eyepatch=(250, 252, 255)),
    dict(n="Северный оленёнок", c=(168, 124, 92), c2=(244, 234, 222), ears="cow", muzzle="long", mc=(244, 234, 222), nose=(236, 52, 60), top=("antlers",), tc=(110, 78, 58), collar=(40, 150, 90), tail="short", tailc=(250, 250, 252), dark=(96, 68, 54), pattern="chest", pc=(250, 250, 252)),
    dict(n="Белый медвежонок", c=(244, 250, 255), c2=(222, 236, 250), ears="bear", muzzle="long", tail="short", collar=(72, 150, 255), dark=(206, 222, 240), top=("wool",), tc=(230, 242, 255)),
    dict(n="Йети", c=(236, 244, 252), c2=(150, 196, 236), face=(126, 178, 226), body="biped", muzzle="fangs", top=("wool", "horns"), tc=(236, 244, 252), dark=(126, 178, 226), iris=(255, 220, 90), blush=False, ears="floppy", earc=(236, 244, 252)),
    dict(n="Ледяной дракончик", c=ICE, c2=(236, 250, 255), muzzle="fangs", top=("backhorns",), tc=(240, 252, 255), wings="bat", wc=(196, 240, 255), tail="thick", tip=(236, 252, 255), pattern="back", pc=(236, 252, 255), glow=True, iris=(60, 150, 255), dark=(96, 176, 232)),
    # 7 desert oasis
    dict(n="Ящерка", c=(232, 176, 92), c2=(255, 232, 178), muzzle="smile", tail="thick", pattern="back", pc=(196, 104, 60), iris=(255, 140, 40)),
    dict(n="Тушканчик", c=(236, 200, 140), c2=(255, 242, 214), ears="bunny", ein=(255, 176, 160), tail="long", tip=(110, 76, 56), mask=(255, 242, 214), dark=(202, 160, 104), nose=(240, 120, 120)),
    dict(n="Кактусик", c=(92, 176, 96), c2=(168, 224, 130), body="cactus", muzzle="smile", top=("flower",), tc=(255, 110, 160), dark=(214, 160, 96), ey=-0.1),
    dict(n="Верблюжонок", c=(222, 168, 108), ears="cow", muzzle="long", mc=(244, 208, 160), hump=(214, 66, 72), tail="short", top=("tufthair",), tc=(164, 108, 66)),
    dict(n="Фенёк", c=(248, 206, 140), c2=(255, 244, 222), ears="fox", earc=(248, 206, 140), mask=(255, 244, 222), tail="fluffy", tip=(110, 76, 60), collar=(60, 190, 200), dark=(206, 152, 92), top=("tufthair",), tc=(255, 236, 190)),
    dict(n="Скорпион", c=(120, 62, 120), c2=(190, 120, 190), muzzle="fangs", wings="claws", wc=(150, 80, 150), tail="sting", tailc=(120, 62, 120), iris=(255, 90, 120), dark=(84, 40, 90)),
    dict(n="Песчаная кобра", c=(232, 170, 70), c2=(255, 236, 180), body="snake", hood=(214, 120, 56), hoodc=(60, 196, 210), dark=(196, 124, 52), muzzle="fangs", iris=(60, 220, 200), tip=(60, 196, 210), top=("crown",), gem=(60, 220, 200), blush=False),
    dict(n="Сфинкс", c=(240, 196, 112), c2=(255, 236, 190), top=("headdress",), muzzle="nose", wings="feather", wc=(255, 214, 96), tail="long", tip=(54, 120, 220), iris=(60, 190, 220), dark=(196, 144, 70)),
    # 8 lost jungle
    dict(n="Обезьянка", c=(142, 92, 60), c2=(244, 206, 160), ears="mouse", earc=(142, 92, 60), ein=(244, 206, 160), mask=(244, 206, 160), muzzle="smile", tail="long", eyepatch=(244, 206, 160)),
    dict(n="Тукан", c=(44, 44, 58), c2=(255, 244, 220), body="bird", muzzle="long", mc=(255, 150, 40), nose=(236, 70, 50), mask=(255, 236, 150), wings="feather", wc=(56, 58, 78), tail="feathers", tailc=(56, 58, 78), tip=(236, 70, 60), feet=(90, 150, 220), eyepatch=(120, 220, 120)),
    dict(n="Ленивец", c=(156, 132, 108), c2=(236, 220, 190), body="biped", mask=(236, 220, 190), eyepatch=(100, 76, 60), muzzle="nose", dark=(108, 86, 68), top=("leaf",), eye=0.56),
    dict(n="Лягушонок", c=(108, 204, 82), c2=(226, 250, 180), body="blob", muzzle="smile", ears="bear", ein=(226, 250, 180), ey=-0.05, eye=0.8, dark=(78, 168, 62)),
    dict(n="Хамелеон", c=(80, 200, 150), c2=(250, 230, 110), muzzle="smile", tail="curl", tailc=(250, 180, 70), pattern="stripes", pc=(250, 230, 110), ears="fin", earc=(250, 180, 70), eye=0.92, ex=0.95, iris=(255, 140, 60), dark=(50, 150, 116)),
    dict(n="Тигрёнок", c=(255, 148, 50), c2=(255, 246, 230), ears="bear", tail="long", tip=INK, pattern="stripes", pc=(52, 38, 44), mask=(255, 246, 230), nose=(240, 110, 130), iris=(90, 200, 90)),
    dict(n="Горилла", c=(72, 74, 92), c2=(126, 128, 148), body="biped", mask=(150, 128, 122), eyepatch=(150, 128, 122), muzzle="nose", mc=(166, 142, 134), dark=(48, 48, 62), pattern="chest", pc=(126, 128, 148), ears="bear", ein=(150, 128, 122), top=("crest",), tc=(48, 48, 62), head=(3.0, 2.5, 2.4)),
    dict(n="Нефритовая пантера", c=(38, 62, 66), c2=(70, 104, 104), ears="cat", ein=(90, 255, 190), tail="long", tip=(90, 255, 190), pattern="cracks", pc=(90, 255, 190), iris=(90, 255, 190), muzzle="fangs", dark=(26, 44, 48), glow=True),
    # 9 candy land
    dict(n="Мармеладка", c=(255, 92, 128), body="blob", glass=True, ears="bear", earc=(255, 92, 128), ein=(255, 170, 190), muzzle="smile", dark=(236, 70, 110)),
    dict(n="Пончик", c=(236, 180, 112), body="blob", head=(3.4, 1.9, 3.2), muzzle="smile", top=("glaze",), tc=(255, 130, 190), dark=(214, 150, 88)),
    dict(n="Леденцовый цыплёнок", c=(140, 226, 255), c2=(255, 255, 255), body="bird", muzzle="beak", beak=(255, 200, 80), wings="small", wc=(255, 140, 190), top=("horn",), tc=(255, 90, 130), tail="feathers", tailc=(255, 140, 190), tip=(255, 246, 160), feet=(255, 140, 190)),
    dict(n="Кексик", c=(214, 146, 92), body="blob", head=(2.7, 1.9, 2.5), muzzle="smile", top=("cream",), tc=(255, 170, 210), dark=(116, 190, 240)),
    dict(n="Шоколадный кролик", c=(124, 74, 52), c2=(176, 112, 78), ears="bunny", ein=(255, 214, 230), tail="short", tailc=(255, 246, 236), nose=(255, 150, 180), dark=(92, 52, 38), top=("bow",), tc=(255, 206, 80), collar=(255, 206, 80)),
    dict(n="Зефирный мишка", c=(255, 226, 240), c2=(196, 236, 255), ears="bear", ein=(255, 160, 200), tail="short", tailc=(196, 236, 255), pattern="spots", pc=(196, 236, 255), dark=(250, 186, 216), collar=(120, 206, 255)),
    dict(n="Пряничный рыцарь", c=(200, 128, 70), c2=(255, 252, 244), body="biped", muzzle="smile", top=("helmet",), tc=(255, 110, 150), pattern="armor", pc=(255, 250, 244), gem=(110, 220, 255), dark=(255, 250, 244)),
    dict(n="Карамельный единорог", c=(255, 244, 252), c2=(255, 206, 232), ears="cat", muzzle="snout", mc=(255, 206, 232), top=("horn",), tc=(255, 120, 180), glow=True, forelock=(126, 206, 255), tail="mane", tailc=(255, 130, 190), iris=(200, 110, 255), dark=(255, 160, 206)),
    # 10 volcano lands
    dict(n="Лавовый слизень", c=(255, 118, 40), body="blob", neon=True, muzzle="smile", dark=(96, 48, 44), top=("flame",), blush=False),
    dict(n="Уголёк", c=(66, 58, 66), body="coal", muzzle="smile", iris=(255, 150, 50), top=("flame",), pc=(255, 130, 50), dark=(48, 40, 46), blush=False),
    dict(n="Магмовый жук", c=(214, 62, 40), body="beetle", face=(58, 46, 52), muzzle="fangs", top=("horn",), tc=(255, 170, 60), glow=True, pattern="dots", pc=(255, 206, 80), dark=(58, 46, 52), iris=(255, 190, 70), blush=False),
    dict(n="Угольный пёс", c=(70, 60, 68), c2=(104, 88, 94), ears="tuft", muzzle="long", tail="long", tip=(255, 130, 50), pattern="cracks", pc=(255, 130, 50), iris=(255, 170, 60), dark=(48, 40, 46), blush=False),
    dict(n="Лавовая черепаха", c=(120, 82, 78), c2=(255, 190, 90), pattern="shell", pc=(74, 56, 60), muzzle="smile", tail="short", top=("flame",), dark=(84, 56, 56), iris=(255, 170, 60), collar=(255, 130, 50)),
    dict(n="Саламандра", c=(232, 66, 48), c2=(255, 214, 110), muzzle="fangs", tail="thick", tip=(255, 190, 60), pattern="back", pc=(255, 190, 60), glow=True, ears="fin", earc=(255, 150, 50), iris=(255, 220, 80)),
    dict(n="Феникс", c=(255, 120, 40), c2=(255, 226, 120), body="bird", muzzle="beak", beak=(255, 214, 80), wings="feather", wc=(255, 170, 50), tail="feathers", tailc=(255, 90, 50), tip=(255, 226, 110), glow=True, top=("flame",), iris=(255, 214, 80), feet=(255, 200, 80)),
    dict(n="Лавовый дракон", c=(74, 52, 60), c2=(255, 170, 60), muzzle="fangs", top=("backhorns", "flame"), tc=(255, 206, 90), wings="bat", wc=(255, 106, 40), tail="thick", tip=(255, 206, 80), pattern="cracks", pc=(255, 124, 44), glow=True, iris=(255, 200, 60), mane=(214, 64, 40), dark=(48, 34, 42), blush=False),
    # 11 crystal caverns
    dict(n="Летучий мышонок", c=(116, 88, 168), c2=(196, 172, 236), body="bird", feet=(84, 62, 126), ears="fox", ein=(255, 160, 210), wings="bat", wc=(160, 126, 220), muzzle="fangs", hover=1, dark=(84, 62, 126)),
    dict(n="Кристальный паучок", c=(110, 92, 190), c2=(170, 236, 255), body="blob", head=(2.6, 2.0, 2.3), pattern="spider", pc=(96, 80, 170), top=("crystals",), tc=(150, 236, 255), muzzle="smile", dark=(84, 68, 150), iris=(150, 236, 255)),
    dict(n="Рудный жучок", c=(96, 140, 190), body="beetle", face=(86, 82, 110), muzzle="smile", top=("antenna",), tc=(120, 255, 220), pattern="dots", pc=(120, 255, 220), dark=(66, 62, 90), iris=(120, 255, 220)),
    dict(n="Крот-шахтёр", c=(112, 92, 100), c2=(160, 136, 142), muzzle="long", mc=(255, 176, 190), nose=(255, 120, 150), top=("helmet",), tc=(255, 196, 60), lamp=(255, 246, 170), tail="short", eye=0.5),
    dict(n="Аметистовый ёж", c=(196, 170, 226), face=(228, 208, 246), ears="bear", earc=(160, 126, 206), pattern="crystals", pc=(176, 96, 255), top=("crystals",), tc=(200, 130, 255), muzzle="long", mc=(244, 232, 255), nose=(110, 70, 170), dark=(150, 118, 196), iris=(150, 90, 230)),
    dict(n="Самоцветный голем", c=(140, 132, 176), c2=(110, 226, 255), body="biped", muzzle="none", visor=(110, 240, 255), top=("crystals",), tc=(190, 120, 255), pattern="armor", pc=(110, 100, 150), gem=(110, 240, 255), blush=False),
    dict(n="Хрустальный олень", c=(150, 206, 236), c2=(232, 250, 255), ears="cow", ein=(232, 250, 255), muzzle="long", mc=(232, 250, 255), top=("antlers",), tc=(150, 246, 255), glow=True, tail="short", pattern="stars", pc=(200, 250, 255), dark=(92, 140, 196), iris=(90, 130, 240)),
    dict(n="Алмазный волк", c=(168, 220, 255), c2=(240, 252, 255), ears="fox", ein=(240, 252, 255), tail="fluffy", tip=(240, 252, 255), pattern="crystals", pc=(126, 226, 255), muzzle="long", mc=(240, 252, 255), iris=(110, 120, 255), dark=(110, 160, 226), glow=True),
    # 12 coral reef
    dict(n="Рыбка-клоун", c=(255, 136, 48), c2=WHITE, body="fish", muzzle="smile", tail="fish", wings="fins", wc=(255, 180, 80), eyepatch=WHITE, hover=1),
    dict(n="Медузка", c=(255, 156, 214), c2=(214, 120, 236), body="jelly", muzzle="smile", hover=1, iris=(160, 80, 220), ey=0.05),
    dict(n="Морской конёк", c=(255, 196, 70), c2=(255, 240, 180), body="horse", muzzle="long", mc=(255, 226, 140), wings="fairy", wc=(255, 236, 170), top=("crest",), tc=(255, 130, 70), dark=(236, 150, 50), hover=1),
    dict(n="Осьминожек", c=(196, 104, 220), body="blob", pattern="legs8", muzzle="smile", head=(2.9, 2.9, 2.7), dark=(166, 80, 190), top=("flower",), tc=(255, 160, 210)),
    dict(n="Рыба-ёж", c=(240, 206, 110), c2=(255, 250, 230), body="fish", muzzle="smile", tail="fish", wings="fins", wc=(255, 224, 150), pattern="puff", pc=(190, 130, 60), hover=1, head=(2.9, 2.8, 2.4), mask=(255, 250, 230), eye=0.84),
    dict(n="Рыба-фонарик", c=(52, 74, 128), c2=(98, 130, 196), body="fish", muzzle="teeth", tail="fish", wings="fins", wc=(98, 130, 196), lamp=(150, 255, 230), iris=(150, 255, 230), hover=1, blush=False),
    dict(n="Коралловый скат", c=(72, 110, 190), c2=(214, 236, 255), body="fish", muzzle="smile", wings="manta", wc=(72, 110, 190), tail="long", tip=(255, 120, 150), pattern="stars", pc=(150, 236, 255), hover=1, head=(2.5, 1.9, 2.2), top=("backhorns",), tc=(96, 140, 220), iris=(120, 230, 255)),
    dict(n="Нарвал", c=(108, 178, 232), c2=(240, 250, 255), body="fish", muzzle="smile", tail="fish", wings="fins", wc=(80, 146, 206), top=("horn",), tc=(255, 214, 110), glow=True, iris=(80, 110, 230), hover=1, head=(2.9, 2.7, 2.5)),
    # 13 sky isles
    dict(n="Облачный барашек", c=(120, 128, 160), face=(120, 128, 160), ears="cow", earc=(120, 128, 160), pattern="wool", pc=(250, 252, 255), top=("wool",), tc=(250, 252, 255), muzzle="nose", mc=(160, 168, 196)),
    dict(n="Тучка", c=(236, 242, 255), c2=(252, 253, 255), body="cloud", muzzle="smile", hover=1, iris=(90, 150, 240)),
    dict(n="Ласточка", c=(60, 92, 176), c2=(255, 246, 236), body="bird", muzzle="beak", beak=(255, 190, 80), mask=(255, 246, 236), wings="feather", wc=(84, 126, 214), tail="feathers", tailc=(60, 92, 176), tip=(84, 126, 214), collar=(236, 100, 70), hover=1),
    dict(n="Пегас", c=(236, 244, 255), c2=(206, 224, 252), ears="cat", muzzle="snout", mc=(206, 224, 252), forelock=(110, 170, 255), tail="mane", tailc=(110, 170, 255), wings="feather", wc=(250, 252, 255), dark=(150, 180, 230), iris=(80, 140, 255)),
    dict(n="Грозовой хомяк", c=(120, 128, 176), c2=(255, 236, 130), ears="bear", ein=(255, 236, 130), mask=(228, 232, 250), muzzle="nose", mc=(244, 246, 255), top=("bolt",), tc=(255, 226, 80), tail="short", tailc=(255, 226, 80), pattern="stripes", pc=(255, 226, 80), iris=(255, 210, 60), dark=(84, 90, 134)),
    dict(n="Грифон", c=(230, 172, 90), face=(252, 248, 240), c2=(252, 238, 206), ears="tuft", earc=(252, 248, 240), muzzle="beak", wings="feather", wc=(196, 130, 66), tail="long", tip=(120, 76, 46), iris=(255, 180, 40), blush=False),
    dict(n="Ангельский кот", c=(255, 250, 244), c2=(255, 232, 206), ears="cat", tail="long", tip=(255, 226, 130), top=("halo",), wings="feather", wc=(255, 255, 255), iris=(110, 190, 255), nose=(255, 160, 180), collar=(255, 206, 72), dark=(236, 220, 206)),
    dict(n="Небесный дракон", c=(96, 166, 255), c2=(255, 250, 214), muzzle="fangs", top=("backhorns", "halo"), tc=(255, 236, 150), wings="feather", wc=(236, 246, 255), tail="thick", tip=(255, 236, 150), pattern="back", pc=(255, 236, 150), glow=True, iris=(255, 220, 100), dark=(62, 120, 220)),
    # 14 moon base
    dict(n="Робопёс", c=(206, 214, 230), c2=(130, 142, 170), ears="floppy", earc=(90, 102, 132), muzzle="none", visor=(110, 240, 255), tail="short", tailc=(90, 102, 132), top=("antenna",), tc=(255, 90, 90), dark=(90, 102, 132), blush=False),
    dict(n="Космохомяк", c=(240, 176, 110), c2=(240, 244, 252), face=(240, 176, 110), mask=(255, 240, 220), muzzle="nose", ears="bear", top=("glass",), tc=(90, 210, 255), body="biped", dark=(232, 110, 60), pattern="armor", pc=(236, 242, 250), gem=(80, 200, 255)),
    dict(n="Луноходик", c=(226, 230, 240), c2=(150, 160, 190), body="blob", head=(2.6, 1.9, 2.3), muzzle="none", visor=(140, 255, 170), top=("dish",), tc=(236, 240, 250), dark=(84, 92, 120), pattern="legs8", blush=False),
    dict(n="Инопланетянин", c=(126, 226, 126), c2=(204, 255, 190), body="biped", oneeye=True, muzzle="smile", top=("antenna",), tc=(255, 240, 110), iris=(90, 60, 190), dark=(110, 90, 190)),
    dict(n="Робопаук", c=(150, 160, 190), c2=(80, 90, 120), body="blob", head=(2.6, 2.0, 2.3), pattern="spider", pc=(92, 102, 136), muzzle="none", visor=(255, 90, 120), top=("antenna",), tc=(255, 90, 120), dark=(80, 90, 120), blush=False),
    dict(n="Лунный кролик", c=(196, 200, 232), c2=(240, 242, 255), ears="bunny", ein=(150, 160, 255), tail="short", pattern="stars", pc=(255, 244, 170), iris=(150, 140, 255), dark=(140, 146, 196)),
    dict(n="Робот-страж", c=(96, 110, 156), c2=(120, 240, 255), body="biped", muzzle="none", visor=(120, 240, 255), top=("helmet",), tc=(226, 232, 246), pattern="armor", pc=(226, 232, 246), gem=(120, 240, 255), wings="small", wc=(226, 232, 246), dark=(60, 70, 106), blush=False),
    dict(n="Галактический кот", c=(66, 42, 126), c2=(140, 90, 220), ears="cat", ein=(255, 130, 230), tail="long", tip=(255, 130, 230), pattern="stars", pc=(255, 240, 170), iris=(255, 130, 230), top=("halo",), nose=(255, 150, 220), dark=(46, 28, 92)),
    # 15 golden dragon realm
    dict(n="Золотой карп", c=(255, 178, 50), c2=(255, 244, 210), body="fish", muzzle="smile", tail="fish", tailc=(255, 244, 210), wings="fins", wc=(255, 244, 210), pattern="back", pc=(240, 84, 60), hover=1),
    dict(n="Бумажный журавлик", c=(255, 250, 244), c2=(255, 220, 220), body="bird", muzzle="beak", beak=(255, 196, 70), wings="paper", wc=(236, 84, 84), wd=(255, 214, 110), tail="feathers", tailc=(236, 84, 84), tip=(255, 250, 244), top=("crest",), tc=(236, 60, 60), feet=(90, 70, 80), hover=1),
    dict(n="Панда-монах", c=(250, 250, 252), c2=(255, 150, 60), body="biped", ears="bear", earc=(48, 44, 56), ein=(80, 74, 90), eyepatch=(48, 44, 56), iris=(255, 206, 90), muzzle="nose", mc=(250, 250, 252), dark=(48, 44, 56), top=("straw",), tc=(232, 196, 110), pattern="chest", pc=(255, 150, 60)),
    dict(n="Храмовый лев", c=(236, 84, 72), c2=(255, 224, 130), ears="bear", mane=(255, 206, 74), muzzle="fangs", tail="fluffy", tailc=(255, 206, 74), tip=(255, 240, 180), iris=(255, 200, 60), dark=(170, 46, 50)),
    dict(n="Лиса-кицунэ", c=(255, 250, 246), c2=(255, 214, 190), ears="fox", ein=(236, 70, 80), tail="nine", tailc=(255, 246, 238), tip=(236, 70, 80), mask=(255, 255, 255), pattern="chest", pc=(236, 70, 80), collar=(236, 70, 80), iris=(255, 180, 50), dark=(236, 70, 80)),
    dict(n="Кот-самурай", c=(250, 246, 240), c2=(214, 60, 70), body="biped", ears="cat", muzzle="nose", nose=(255, 130, 150), top=("helmet",), tc=(190, 44, 60), pattern="armor", pc=(190, 44, 60), gem=GOLD, tail="long", dark=(70, 60, 84)),
    dict(n="Нефритовый цилинь", c=(70, 190, 150), c2=(214, 255, 226), ears="cow", muzzle="snout", mc=(214, 255, 226), top=("antlers",), tc=(255, 214, 90), glow=True, forelock=(255, 206, 72), tail="mane", tailc=(255, 206, 72), pattern="back", pc=(255, 214, 90), iris=(255, 190, 60), dark=(40, 136, 110), mane=(255, 206, 72)),
    dict(n="Золотой дракон", c=(255, 200, 56), c2=(255, 246, 200), muzzle="fangs", top=("backhorns", "crown"), tc=(255, 252, 236), wings="bat", wc=(240, 72, 72), tail="thick", tip=(255, 92, 72), pattern="back", pc=(240, 72, 72), mane=(240, 84, 60), iris=(230, 50, 60), dark=(206, 134, 30)),
]
ORDER = (0, 0, 0, 1, 1, 2, 2, 3)           # rarity of the eight pets
for i, p in enumerate(PETS):
    p["r"], p["world"] = ORDER[i % 8], i // 8 + 1


def build():
    return [dict(name=p["n"], world=p["world"], rarity=p["r"] + 1, hover=bool(p.get("hover")), parts=m[0], joints=m[1]) for p in PETS for m in (make(p),)]


FILES = 3


def num(v):
    return ("%.3f" % v).rstrip("0").rstrip(".") if isinstance(v, float) else str(v)


def to_lua(pets):
    """PetData: names; PetParts1..3: the models. Studio does not open sources longer than 200 000 letters, so they are apart"""
    out = ["-- PetData: 120 pets, eight for every world. Generated by tools/pets.py; the parts of the models are in PetParts1..%d." % FILES,
           "-- parts: { shape, size xyz, position xyz, angles xyz in degrees, color rgb, material, number of the joint }; the pet looks to -Z and stands on y = 0",
           "-- joints: { kind, turning point xyz, side or number }; parts without a joint belong to the body",
           "local parts = {}", "for i = 1, %d do" % FILES, '\tfor index, list in pairs(require(script.Parent:WaitForChild("PetParts" .. i))) do',
           "\t\tparts[index] = list", "\tend", "end", "return {"]
    out += ['\t{ name = "%s", world = %d, rarity = %d,%s parts = parts[%d] },' % (p["name"], p["world"], p["rarity"], " hover = true," if p["hover"] else "", i + 1)
            for i, p in enumerate(pets)]
    files = {"PetData": "\n".join(out + ["}", ""])}
    per = -(-len(pets) // FILES)
    for f in range(FILES):
        rows = ["-- PetParts%d: models of the pets %d..%d, see PetData. Generated by tools/pets.py." % (f + 1, f * per + 1, (f + 1) * per), "return {"]
        for i in range(f * per, min(len(pets), (f + 1) * per)):
            rows.append("\t[%d] = {  -- %s" % (i + 1, pets[i]["name"]))
            rows.append("joints = {" + ",".join('{"%s",%s}' % (q[0], ",".join(num(v) for v in q[1:])) for q in pets[i]["joints"]) + "},")
            rows += ["{" + ",".join('"%s"' % v if isinstance(v, str) else num(v) for v in r) + "}," for r in pets[i]["parts"]]
            rows.append("\t},")
        files["PetParts%d" % (f + 1)] = "\n".join(rows + ["}", ""])
    return files


if __name__ == "__main__":
    pets = build()
    assert len(pets) == 120 and len({p["name"] for p in pets}) == 120
    folder = os.path.join(HERE, "..", "game")
    os.makedirs(folder, exist_ok=True)
    for name, text in to_lua(pets).items():
        assert len(text) < 190000, name
        with open(os.path.join(folder, name + ".lua"), "w", encoding="utf-8") as f:
            f.write(text)
    n = [len(p["parts"]) for p in pets]
    print("pets %d, parts %d (%d..%d for one)" % (len(pets), sum(n), min(n), max(n)))
