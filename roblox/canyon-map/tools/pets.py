"""60 pets, four for every world: big head, big eyes, short legs, blocky with cut corners.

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

    def push(self, pos=(0, 0, 0), r=(0, 0, 0)):
        p, R = self.stack[-1]
        q = app(R, pos)
        self.stack.append(([p[i] + q[i] for i in range(3)], mul(R, rot(*r))))

    def pop(self): self.stack.pop()

    def add(self, shape, size, pos, color, r=(0, 0, 0), neon=False, glass=False):
        p, R = self.stack[-1]
        q = app(R, pos)
        self.rows.append([shape] + [round(max(0.05, v), 2) for v in size] + [round(p[i] + q[i], 3) for i in range(3)]
                         + [round(v, 1) + 0.0 for v in angles(mul(R, rot(*r)))] + [int(max(0, min(255, round(v)))) for v in color] + ["N" if neon else "G" if glass else "P"])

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
    if body == "quad":
        for sx in (-1, 1):
            for z in (-0.75, 0.95):
                a.b((0.8, 0.95, 0.85), (sx * 0.72, 0.475, z), c)
                a.b((0.86, 0.3, 0.92), (sx * 0.72, 0.15, z), g("feet", dark))
        a.soft((2.3, 1.7, 2.7), (0, 1.45, 0.2), c, **K)
        a.b((1.5, 0.3, 1.9), (0, 0.72, 0.1), c2)
        hy, hz = 2.75, -1.15
    elif body == "bird":
        for sx in (-1, 1):
            a.b((0.24, 0.6, 0.24), (sx * 0.5, 0.4, 0.05), g("feet", (255, 160, 50)))
            a.b((0.7, 0.2, 0.9), (sx * 0.5, 0.1, -0.1), g("feet", (255, 160, 50)))
        a.soft((2.2, 1.9, 2.1), (0, 1.55, 0.15), c, **K)
        a.b((1.5, 1.3, 0.3), (0, 1.45, -0.86), c2)
        hy, hz = 3.0, -0.25
    elif body == "biped":
        for sx in (-1, 1):
            a.b((0.85, 0.9, 0.95), (sx * 0.6, 0.45, 0), dark)
            a.b((0.6, 1.3, 0.7), (sx * 1.4, 1.6, -0.1), c, (0, 0, sx * 14))
            a.b((0.66, 0.4, 0.76), (sx * 1.55, 0.98, -0.1), dark, (0, 0, sx * 14))
        a.soft((2.2, 1.8, 1.7), (0, 1.65, 0), c, **K)
        a.b((1.4, 1.2, 0.3), (0, 1.55, -0.72), c2)
        hy, hz = 3.35, -0.1
    elif body == "blob":
        a.soft((3.1, 1.1, 2.9), (0, 0.55, 0), dark, 0.4, **K)
        hw, hh, hd = g("head", (2.8, 2.5, 2.6))
        hy, hz = 1.55, 0
    elif body == "fish":
        a.soft((1.9, 2.0, 2.4), (0, 2.0, 0.9), c, **K)
        a.b((1.3, 0.3, 2.0), (0, 0.98, 0.8), c2)
        hw, hh, hd = g("head", (2.5, 2.5, 2.2))
        hy, hz = 2.15, -0.65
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
    bz = {"quad": 1.5, "bird": 1.1, "biped": 0.8, "blob": 1.35, "fish": 2.05}[body]
    by = {"quad": 1.6, "bird": 1.5, "biped": 1.3, "blob": 0.9, "fish": 2.0}[body]
    t, tc = g("tail"), g("tailc", c)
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
    elif t == "mane":
        for i in range(3):
            a.b((0.6, 0.7, 0.6), (0, by + 0.35 - i * 0.45, bz + 0.25 + i * 0.12), tc if i % 2 == 0 else lt(tc, 0.35), (-20, 0, 0))
    wing, wc = g("wings"), g("wc", c2)
    wx, wy, wz = {"quad": (1.1, 1.9, 0.2), "bird": (1.1, 1.75, 0.2), "biped": (0.9, 2.2, 0.6), "blob": (1.3, 1.8, 0.4), "fish": (0.95, 2.0, 0.7)}[body]
    for sx in (-1, 1):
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
        elif wing == "fins":
            a.w((0.24, 0.9, 1.4), (sx * (wx + 0.35), wy - 0.55, wz), wc, (0, 0, sx * 58))
        elif wing == "claws":
            a.b((0.4, 0.4, 1.0), (sx * 1.7, 0.95, -1.0), c, (0, sx * 24, 0))
            a.soft((1.1, 0.95, 0.95), (sx * 1.95, 1.25, -1.9), wc, 0.24)
            a.b((0.3, 0.4, 0.7), (sx * 1.7, 1.4, -2.5), lt(wc, 0.2))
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
    elif p == "legs8":
        for i in range(6):
            r = i * 60 + 30
            a.push((0, 0.35, 0), (0, r, 0))
            a.b((0.7, 0.7, 1.2), (0, 0, -1.6), c)
            a.b((0.55, 0.5, 0.6), (0, 0.18, -2.3), lt(c, 0.25))
            a.pop()
    elif p == "armor":
        for sx in (-1, 1):
            a.soft((0.9, 0.7, 1.2), (sx * 1.3, 2.35, -0.05), pc, 0.18)
        a.b((1.7, 0.34, 1.9), (0, 0.92, 0), pc)
        a.b((0.56, 0.56, 0.16), (0, 1.75, -0.92), g("gem", (232, 64, 84)), (0, 0, 45), neon=True)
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
    if g("hump"):
        a.soft((1.4, 1.0, 1.3), (0, 2.5, 0.5), c, 0.3)
        a.b((1.7, 0.3, 1.0), (0, 2.25, 0.5), g("hump"))
    k = spec.get("k", (1.0, 1.08, 1.18, 1.36)[spec["r"]])
    return [[r[0]] + [round(v * k, 2) for v in r[1:4]] + [round(v * k, 2) for v in r[4:7]] + r[7:] for r in a.rows]


O, Y = (255, 150, 60), (255, 214, 84)
ICE = (150, 222, 255)
# four pets of every world, from the usual one to the legendary one
PETS = [
    # 1 sunny meadow
    dict(n="Щенок", c=(214, 150, 92), ears="floppy", earc=(150, 92, 56), tail="long", muzzle="long", mc=(250, 226, 192), collar=(232, 64, 72)),
    dict(n="Котёнок", c=(255, 176, 84), ears="cat", tail="long", pattern="stripes", pc=(226, 126, 44), nose=(240, 110, 130)),
    dict(n="Крольчонок", c=(250, 246, 250), ears="bunny", tail="short", nose=(255, 130, 160), top=("flower",), tc=(255, 150, 200), dark=(224, 214, 230)),
    dict(n="Солнечный лисёнок", c=(255, 170, 40), c2=(255, 246, 214), ears="fox", tail="fluffy", tip=(255, 246, 190), mask=(255, 246, 214), top=("halo",), iris=(255, 190, 60), dark=(150, 74, 30)),
    # 2 berry grove
    dict(n="Мышонок", c=(178, 170, 196), ears="mouse", tail="long", tailc=(255, 170, 186), nose=(255, 120, 150)),
    dict(n="Ёжик", c=(226, 186, 140), face=(246, 214, 170), ears="bear", earc=(200, 150, 104), pattern="spikes", pc=(118, 78, 62), muzzle="long", mc=(255, 232, 200)),
    dict(n="Малиновый мишка", c=(226, 66, 108), c2=(255, 182, 204), ears="bear", tail="short", top=("leaf",), pattern="spots", pc=(250, 128, 160)),
    dict(n="Ягодный олень", c=(150, 84, 190), c2=(240, 214, 255), ears="cow", muzzle="long", tail="short", tailc=(240, 214, 255), top=("antlers",), tc=(255, 126, 176), glow=True, pattern="stars", pc=(255, 190, 220)),
    # 3 mushroom woods
    dict(n="Грибочек", c=(250, 232, 206), body="blob", muzzle="smile", top=("cap",), tc=(230, 62, 62), dark=(226, 200, 166)),
    dict(n="Улитка", c=(190, 214, 120), pattern="snail", pc=(214, 120, 84), top=("antenna",), tc=(255, 224, 110), muzzle="smile", feet=(160, 186, 96)),
    dict(n="Совёнок", c=(150, 108, 78), c2=(240, 214, 170), body="bird", ears="tuft", wings="small", wc=(116, 80, 58), muzzle="beak", eyepatch=(255, 240, 210), eye=0.86, iris=(255, 190, 40), tail="feathers", blush=False),
    dict(n="Дух леса", c=(92, 190, 122), c2=(214, 255, 206), ears="fox", tail="fluffy", tailc=(66, 156, 100), tip=(200, 255, 170), top=("antlers", "leaf"), tc=(196, 255, 140), glow=True, iris=(180, 255, 120)),
    # 4 palm beach
    dict(n="Крабик", c=(255, 98, 72), body="blob", head=(3.0, 1.8, 2.4), wings="claws", wc=(255, 98, 72), muzzle="smile", top=("antenna",), tc=(255, 240, 220), ey=0.2),
    dict(n="Черепашка", c=(142, 206, 104), pattern="shell", pc=(66, 140, 88), muzzle="smile", tail="short", dark=(106, 170, 80)),
    dict(n="Попугай", c=(44, 172, 240), c2=(255, 220, 80), body="bird", muzzle="beak", beak=(255, 120, 60), wings="feather", wc=(56, 206, 110), tail="feathers", tailc=(236, 72, 72), tip=(255, 210, 70), top=("tufthair",), tc=(255, 210, 70)),
    dict(n="Акулёнок", c=(92, 132, 178), c2=(240, 246, 252), body="fish", muzzle="teeth", tail="fish", wings="fins", wc=(74, 110, 154), pattern="back", pc=(74, 110, 154), iris=(120, 220, 255), hover=1),
    # 5 autumn farm
    dict(n="Цыплёнок", c=(255, 222, 92), c2=(255, 240, 170), body="bird", muzzle="beak", wings="small", wc=(250, 198, 62), top=("tufthair",), tc=(255, 170, 60)),
    dict(n="Поросёнок", c=(255, 176, 190), ears="cat", earc=(240, 140, 160), muzzle="snout", mc=(246, 136, 160), tail="short", tailc=(240, 140, 160), dark=(214, 110, 136)),
    dict(n="Тыквенный кот", c=(72, 58, 84), c2=(110, 90, 126), ears="cat", tail="long", tip=O, top=("bun",), tc=(255, 140, 44), iris=(255, 160, 40), collar=(255, 140, 44), nose=(255, 150, 60)),
    dict(n="Золотой бычок", c=(255, 206, 74), c2=(255, 240, 180), ears="cow", muzzle="snout", mc=(255, 236, 190), top=("horns", "crown"), tc=(255, 250, 236), tail="long", tip=(214, 130, 40), dark=(200, 124, 36)),
    # 6 snow valley
    dict(n="Пингвинёнок", c=(58, 72, 104), c2=(252, 252, 255), body="bird", muzzle="beak", wings="small", wc=(46, 58, 88), mask=(252, 252, 255), eyepatch=(252, 252, 255), collar=(232, 64, 72)),
    dict(n="Хаски", c=(120, 138, 170), c2=(250, 252, 255), ears="fox", tail="fluffy", mask=(250, 252, 255), muzzle="long", mc=(250, 252, 255), iris=(90, 190, 255), eyepatch=(250, 252, 255)),
    dict(n="Белый медвежонок", c=(244, 250, 255), c2=(222, 236, 250), ears="bear", muzzle="long", tail="short", collar=(72, 150, 255), dark=(206, 222, 240), top=("wool",), tc=(230, 242, 255)),
    dict(n="Ледяной дракончик", c=ICE, c2=(236, 250, 255), muzzle="fangs", top=("backhorns",), tc=(240, 252, 255), wings="bat", wc=(196, 240, 255), tail="thick", tip=(236, 252, 255), pattern="back", pc=(236, 252, 255), glow=True, iris=(60, 150, 255), dark=(96, 176, 232)),
    # 7 desert oasis
    dict(n="Ящерка", c=(232, 176, 92), c2=(255, 232, 178), muzzle="smile", tail="thick", pattern="back", pc=(196, 104, 60), iris=(255, 140, 40)),
    dict(n="Верблюжонок", c=(222, 168, 108), ears="cow", muzzle="long", mc=(244, 208, 160), hump=(214, 66, 72), tail="short", top=("tufthair",), tc=(164, 108, 66)),
    dict(n="Скорпион", c=(120, 62, 120), c2=(190, 120, 190), muzzle="fangs", wings="claws", wc=(150, 80, 150), tail="sting", tailc=(120, 62, 120), iris=(255, 90, 120), dark=(84, 40, 90)),
    dict(n="Сфинкс", c=(240, 196, 112), c2=(255, 236, 190), top=("headdress",), muzzle="nose", wings="feather", wc=(255, 214, 96), tail="long", tip=(54, 120, 220), iris=(60, 190, 220), dark=(196, 144, 70)),
    # 8 lost jungle
    dict(n="Обезьянка", c=(142, 92, 60), c2=(244, 206, 160), ears="mouse", earc=(142, 92, 60), ein=(244, 206, 160), mask=(244, 206, 160), muzzle="smile", tail="long", eyepatch=(244, 206, 160)),
    dict(n="Лягушонок", c=(108, 204, 82), c2=(226, 250, 180), body="blob", muzzle="smile", ears="bear", ein=(226, 250, 180), ey=-0.05, eye=0.8, dark=(78, 168, 62)),
    dict(n="Тигрёнок", c=(255, 148, 50), c2=(255, 246, 230), ears="bear", tail="long", tip=INK, pattern="stripes", pc=(52, 38, 44), mask=(255, 246, 230), nose=(240, 110, 130), iris=(90, 200, 90)),
    dict(n="Нефритовая пантера", c=(38, 62, 66), c2=(70, 104, 104), ears="cat", ein=(90, 255, 190), tail="long", tip=(90, 255, 190), pattern="cracks", pc=(90, 255, 190), iris=(90, 255, 190), muzzle="fangs", dark=(26, 44, 48), glow=True),
    # 9 candy land
    dict(n="Мармеладка", c=(255, 92, 128), body="blob", glass=True, ears="bear", earc=(255, 92, 128), ein=(255, 170, 190), muzzle="smile", dark=(236, 70, 110)),
    dict(n="Кексик", c=(214, 146, 92), body="blob", head=(2.7, 1.9, 2.5), muzzle="smile", top=("cream",), tc=(255, 170, 210), dark=(116, 190, 240)),
    dict(n="Зефирный мишка", c=(255, 226, 240), c2=(196, 236, 255), ears="bear", ein=(255, 160, 200), tail="short", tailc=(196, 236, 255), pattern="spots", pc=(196, 236, 255), dark=(250, 186, 216), collar=(120, 206, 255)),
    dict(n="Карамельный единорог", c=(255, 244, 252), c2=(255, 206, 232), ears="cat", muzzle="snout", mc=(255, 206, 232), top=("horn",), tc=(255, 120, 180), glow=True, forelock=(126, 206, 255), tail="mane", tailc=(255, 130, 190), iris=(200, 110, 255), dark=(255, 160, 206)),
    # 10 volcano lands
    dict(n="Лавовый слизень", c=(255, 118, 40), body="blob", neon=True, muzzle="smile", dark=(96, 48, 44), top=("flame",), blush=False),
    dict(n="Угольный пёс", c=(70, 60, 68), c2=(104, 88, 94), ears="tuft", muzzle="long", tail="long", tip=(255, 130, 50), pattern="cracks", pc=(255, 130, 50), iris=(255, 170, 60), dark=(48, 40, 46), blush=False),
    dict(n="Саламандра", c=(232, 66, 48), c2=(255, 214, 110), muzzle="fangs", tail="thick", tip=(255, 190, 60), pattern="back", pc=(255, 190, 60), glow=True, ears="fin", earc=(255, 150, 50), iris=(255, 220, 80)),
    dict(n="Феникс", c=(255, 120, 40), c2=(255, 226, 120), body="bird", muzzle="beak", beak=(255, 214, 80), wings="feather", wc=(255, 170, 50), tail="feathers", tailc=(255, 90, 50), tip=(255, 226, 110), glow=True, top=("flame",), iris=(255, 214, 80), feet=(255, 200, 80)),
    # 11 crystal caverns
    dict(n="Летучий мышонок", c=(116, 88, 168), c2=(196, 172, 236), body="bird", feet=(84, 62, 126), ears="fox", ein=(255, 160, 210), wings="bat", wc=(160, 126, 220), muzzle="fangs", hover=1, dark=(84, 62, 126)),
    dict(n="Крот-шахтёр", c=(112, 92, 100), c2=(160, 136, 142), muzzle="long", mc=(255, 176, 190), nose=(255, 120, 150), top=("helmet",), tc=(255, 196, 60), lamp=(255, 246, 170), tail="short", eye=0.5),
    dict(n="Самоцветный голем", c=(140, 132, 176), c2=(110, 226, 255), body="biped", muzzle="none", visor=(110, 240, 255), top=("crystals",), tc=(190, 120, 255), pattern="armor", pc=(110, 100, 150), gem=(110, 240, 255), blush=False),
    dict(n="Алмазный волк", c=(168, 220, 255), c2=(240, 252, 255), ears="fox", ein=(240, 252, 255), tail="fluffy", tip=(240, 252, 255), pattern="crystals", pc=(126, 226, 255), muzzle="long", mc=(240, 252, 255), iris=(110, 120, 255), dark=(110, 160, 226), glow=True),
    # 12 coral reef
    dict(n="Рыбка-клоун", c=(255, 136, 48), c2=WHITE, body="fish", muzzle="smile", tail="fish", wings="fins", wc=(255, 180, 80), eyepatch=WHITE, hover=1),
    dict(n="Осьминожек", c=(196, 104, 220), body="blob", pattern="legs8", muzzle="smile", head=(2.9, 2.9, 2.7), dark=(166, 80, 190), top=("flower",), tc=(255, 160, 210)),
    dict(n="Рыба-фонарик", c=(52, 74, 128), c2=(98, 130, 196), body="fish", muzzle="teeth", tail="fish", wings="fins", wc=(98, 130, 196), lamp=(150, 255, 230), iris=(150, 255, 230), hover=1, blush=False),
    dict(n="Нарвал", c=(108, 178, 232), c2=(240, 250, 255), body="fish", muzzle="smile", tail="fish", wings="fins", wc=(80, 146, 206), top=("horn",), tc=(255, 214, 110), glow=True, iris=(80, 110, 230), hover=1, head=(2.9, 2.7, 2.5)),
    # 13 sky isles
    dict(n="Облачный барашек", c=(120, 128, 160), face=(120, 128, 160), ears="cow", earc=(120, 128, 160), pattern="wool", pc=(250, 252, 255), top=("wool",), tc=(250, 252, 255), muzzle="nose", mc=(160, 168, 196)),
    dict(n="Пегас", c=(236, 244, 255), c2=(206, 224, 252), ears="cat", muzzle="snout", mc=(206, 224, 252), forelock=(110, 170, 255), tail="mane", tailc=(110, 170, 255), wings="feather", wc=(250, 252, 255), dark=(150, 180, 230), iris=(80, 140, 255)),
    dict(n="Грифон", c=(230, 172, 90), face=(252, 248, 240), c2=(252, 238, 206), ears="tuft", earc=(252, 248, 240), muzzle="beak", wings="feather", wc=(196, 130, 66), tail="long", tip=(120, 76, 46), iris=(255, 180, 40), blush=False),
    dict(n="Небесный дракон", c=(96, 166, 255), c2=(255, 250, 214), muzzle="fangs", top=("backhorns", "halo"), tc=(255, 236, 150), wings="feather", wc=(236, 246, 255), tail="thick", tip=(255, 236, 150), pattern="back", pc=(255, 236, 150), glow=True, iris=(255, 220, 100), dark=(62, 120, 220)),
    # 14 moon base
    dict(n="Робопёс", c=(206, 214, 230), c2=(130, 142, 170), ears="floppy", earc=(90, 102, 132), muzzle="none", visor=(110, 240, 255), tail="short", tailc=(90, 102, 132), top=("antenna",), tc=(255, 90, 90), dark=(90, 102, 132), blush=False),
    dict(n="Инопланетянин", c=(126, 226, 126), c2=(204, 255, 190), body="biped", oneeye=True, muzzle="smile", top=("antenna",), tc=(255, 240, 110), iris=(90, 60, 190), dark=(110, 90, 190)),
    dict(n="Лунный кролик", c=(196, 200, 232), c2=(240, 242, 255), ears="bunny", ein=(150, 160, 255), tail="short", pattern="stars", pc=(255, 244, 170), iris=(150, 140, 255), dark=(140, 146, 196)),
    dict(n="Галактический кот", c=(66, 42, 126), c2=(140, 90, 220), ears="cat", ein=(255, 130, 230), tail="long", tip=(255, 130, 230), pattern="stars", pc=(255, 240, 170), iris=(255, 130, 230), top=("halo",), nose=(255, 150, 220), dark=(46, 28, 92)),
    # 15 golden dragon realm
    dict(n="Золотой карп", c=(255, 178, 50), c2=(255, 244, 210), body="fish", muzzle="smile", tail="fish", tailc=(255, 244, 210), wings="fins", wc=(255, 244, 210), pattern="back", pc=(240, 84, 60), hover=1),
    dict(n="Храмовый лев", c=(236, 84, 72), c2=(255, 224, 130), ears="bear", mane=(255, 206, 74), muzzle="fangs", tail="fluffy", tailc=(255, 206, 74), tip=(255, 240, 180), iris=(255, 200, 60), dark=(170, 46, 50)),
    dict(n="Кот-самурай", c=(250, 246, 240), c2=(214, 60, 70), body="biped", ears="cat", muzzle="nose", nose=(255, 130, 150), top=("helmet",), tc=(190, 44, 60), pattern="armor", pc=(190, 44, 60), gem=GOLD, tail="long", dark=(70, 60, 84)),
    dict(n="Золотой дракон", c=(255, 200, 56), c2=(255, 246, 200), muzzle="fangs", top=("backhorns", "crown"), tc=(255, 252, 236), wings="bat", wc=(240, 72, 72), tail="thick", tip=(255, 92, 72), pattern="back", pc=(240, 72, 72), mane=(240, 84, 60), iris=(230, 50, 60), dark=(206, 134, 30)),
]
for i, p in enumerate(PETS):
    p["r"], p["world"] = i % 4, i // 4 + 1


def build():
    return [dict(name=p["n"], world=p["world"], rarity=p["r"] + 1, hover=bool(p.get("hover")), parts=make(p)) for p in PETS]


def num(v):
    return ("%.3f" % v).rstrip("0").rstrip(".") if isinstance(v, float) else str(v)


def to_lua(pets):
    out = ["-- PetData: 60 pets, four for every world. Generated by tools/pets.py.",
           "-- parts: { shape, size xyz, position xyz, angles xyz in degrees, color rgb, material }; the pet looks to -Z and stands on y = 0",
           "return {"]
    for p in pets:
        out.append('\t{ name = "%s", world = %d, rarity = %d,%s parts = {' % (p["name"], p["world"], p["rarity"], " hover = true," if p["hover"] else ""))
        out += ["\t\t{" + ",".join('"%s"' % v if isinstance(v, str) else num(v) for v in r) + "}," for r in p["parts"]]
        out.append("\t} },")
    return "\n".join(out + ["}", ""])


if __name__ == "__main__":
    pets = build()
    assert len(pets) == 60 and len({p["name"] for p in pets}) == 60
    path = os.path.join(HERE, "..", "game", "PetData.lua")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(to_lua(pets))
    n = [len(p["parts"]) for p in pets]
    print("pets %d, parts %d (%d..%d for one), file %d KB" % (len(pets), sum(n), min(n), max(n), os.path.getsize(path) // 1024))
