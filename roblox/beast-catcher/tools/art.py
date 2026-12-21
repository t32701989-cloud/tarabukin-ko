"""3D models for «Меткий зверолов»: 24 blocky animals, 12 knives and the training dummy.

The data goes into BeastCatcher.server.lua between «-- ART_BEGIN» and «-- ART_END».
You can also save it as JSON for the 3D preview.

    python3 tools/art.py              # update only the server script
    python3 tools/art.py art.json     # also write the JSON

Each part is {shape, sx,sy,sz, x,y,z, rx,ry,rz (degrees, CFrame.Angles order), r,g,b, material, transparency, name}
Shapes: B block, S ball, C cylinder (axis X), W WedgePart (high back +Z, low front -Z), E ellipsoid.

Animal: stands on y=0 and faces -Z. Parts named «Eye» keep their colour under a mutation; «Core» carries the glow light.
Knife: the first part (named «Handle») is the tool handle at the origin, the blade points to -Z.
"""
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SERVER = os.path.join(HERE, "..", "BeastCatcher.server.lua")


def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def rot_xyz(rx, ry, rz):
    rx, ry, rz = (math.radians(v) for v in (rx, ry, rz))
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    X = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    Y = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    Z = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]
    return mat_mul(mat_mul(X, Y), Z)


def to_xyz(R):
    sy = max(-1.0, min(1.0, R[0][2]))
    b = math.asin(sy)
    if abs(sy) < 0.99999:
        a = math.atan2(-R[1][2], R[2][2])
        c = math.atan2(-R[0][1], R[0][0])
    else:
        a = math.atan2(R[2][1], R[1][1])
        c = 0.0
    return [math.degrees(a), math.degrees(b), math.degrees(c)]


def apply(R, v):
    return [sum(R[i][k] * v[k] for k in range(3)) for i in range(3)]


class Art:
    def __init__(self):
        self.parts = []
        self.stack = [([0.0, 0.0, 0.0], rot_xyz(0, 0, 0))]

    def push(self, pos=(0, 0, 0), rot=(0, 0, 0)):
        p, R = self.stack[-1]
        q = apply(R, pos)
        self.stack.append(([p[0] + q[0], p[1] + q[1], p[2] + q[2]], mat_mul(R, rot_xyz(*rot))))

    def pop(self):
        self.stack.pop()

    def add(self, shape, size, pos=(0, 0, 0), rot=(0, 0, 0), color=(255, 255, 255), mat="SmoothPlastic", tr=0, name=None):
        p, R = self.stack[-1]
        q = apply(R, pos)
        world = [p[0] + q[0], p[1] + q[1], p[2] + q[2]]
        e = to_xyz(mat_mul(R, rot_xyz(*rot)))
        rec = [shape] + [round(v, 3) for v in size] + [round(v, 3) for v in world] + [round(v, 2) + 0.0 for v in e] \
            + [int(max(0, min(255, round(c)))) for c in color] + [mat, tr]
        if name:
            rec.append(name)
        self.parts.append(rec)
        return rec


def lerp(c1, c2, k):
    return tuple(c1[i] + (c2[i] - c1[i]) * k for i in range(3))


WHITE, BLACK = (255, 255, 255), (0, 0, 0)
INK = (35, 25, 40)
BLUSH = (255, 120, 150)
RAINBOW = [(255, 70, 70), (255, 160, 40), (255, 230, 60), (80, 230, 100), (60, 170, 255), (150, 90, 255)]
LEAF, LEAF_D, LEAF_L = (80, 190, 60), (55, 150, 45), (130, 220, 90)




# ---------- blocky helpers ----------
def bx(a, size, pos, color, mat="SmoothPlastic", name=None, rot=(0, 0, 0), tr=0):
    return a.add("B", size, pos, rot, color, mat, tr, name)


def eyes(a, y, z, sp, s=0.36, iris=INK, blush=True):
    """Square cartoon eyes on a -Z face (z is the face plane)."""
    for sd in (-1, 1):
        x = sd * sp
        bx(a, (s * 0.8, s, 0.1), (x, y, z - 0.03), iris, name="Eye")
        bx(a, (s * 0.32, s * 0.32, 0.06), (x - s * 0.16, y + s * 0.2, z - 0.09), WHITE, "Neon", "Eye")
        if blush:
            bx(a, (s * 0.7, s * 0.3, 0.06), (sd * (sp + s * 0.55), y - s * 0.75, z - 0.02), BLUSH, name="Eye", tr=0.2)


def legs4(a, xw, zf, zb, w, h, color, hoof=None, d=None):
    d = d or w
    for sx in (-1, 1):
        for z in (zf, zb):
            bx(a, (w, h, d), (sx * xw, h / 2, z), color)
            if hoof:
                bx(a, (w + 0.04, min(0.35, h * 0.3), d + 0.04), (sx * xw, min(0.35, h * 0.3) / 2, z), hoof)


def stripes(a, n, x0, x1, y, h, z0, z1, color, w=0.2, sides=True, top=True, ytop=None, wbody=None):
    """Thin stripes across a box (sides + top)."""
    for i in range(n):
        z = z0 + (z1 - z0) * (i + 0.5) / n
        if sides:
            for sd in (-1, 1):
                bx(a, (0.06, h, w), (sd * (wbody / 2 + 0.02), y, z), color)
        if top and ytop is not None:
            bx(a, (wbody * 0.7, 0.06, w), (0, ytop + 0.02, z), color)


def ear_tri(a, pos, color, inner=None, h=0.7, w=0.5, tilt=0):
    a.push(pos, (0, 0, tilt))
    a.add("W", (0.22, h, w / 2), (0, h / 2, -w / 4), (0, 180, 0), color)
    a.add("W", (0.22, h, w / 2), (0, h / 2, w / 4), (0, 0, 0), color)
    if inner:
        a.add("W", (0.24, h * 0.6, w / 4), (0, h * 0.32, -w / 8 - 0.02), (0, 180, 0), inner)
    a.pop()


def tail_seg(a, start, n, size, step, color, colors=None, bend=0):
    """A chain of boxes going back (+Z) and optionally curving."""
    x, y, z = start
    ang = 0
    for i in range(n):
        c = colors[i % len(colors)] if colors else color
        s = (size[0] * (1 - i * 0.12), size[1] * (1 - i * 0.12), size[2])
        bx(a, s, (x, y, z), c, rot=(ang, 0, 0))
        ang += bend
        z += step * math.cos(math.radians(ang))
        y += step * math.sin(math.radians(ang))


# ---------- 24 animals ----------
PINK, PINK_D = (255, 170, 185), (230, 120, 145)
HOOF = (70, 55, 50)
ORANGE = (255, 150, 30)


def animal(i):
    a = Art()
    if i == 1:  # Поросёнок
        legs4(a, 0.75, -0.9, 0.9, 0.6, 0.65, PINK_D)
        bx(a, (2.3, 1.7, 2.9), (0, 1.5, 0.1), PINK)
        bx(a, (1.9, 1.7, 1.5), (0, 1.95, -1.75), PINK)
        bx(a, (0.95, 0.65, 0.35), (0, 1.62, -2.62), PINK_D)
        for sd in (-1, 1):
            bx(a, (0.18, 0.28, 0.06), (sd * 0.2, 1.62, -2.82), (150, 60, 80), name="Eye")
            bx(a, (0.5, 0.5, 0.2), (sd * 0.62, 2.95, -1.6), PINK_D, rot=(-25, 0, sd * 15))
        eyes(a, 2.25, -2.5, 0.55, 0.34)
        tail_seg(a, (0, 1.9, 1.65), 3, (0.22, 0.22, 0.3), 0.22, PINK_D, bend=70)
    elif i == 2:  # Курочка
        for sd in (-1, 1):
            bx(a, (0.18, 0.7, 0.18), (sd * 0.35, 0.35, 0), ORANGE)
            bx(a, (0.5, 0.12, 0.6), (sd * 0.35, 0.06, -0.15), ORANGE)
            bx(a, (0.2, 0.9, 1.2), (sd * 0.85, 1.45, 0.1), (240, 240, 235), rot=(-10, 0, 0))
        bx(a, (1.5, 1.4, 1.8), (0, 1.35, 0.1), WHITE)
        bx(a, (1.1, 1.2, 1.0), (0, 2.45, -0.55), WHITE)
        bx(a, (0.45, 0.32, 0.45), (0, 2.35, -1.25), ORANGE)
        bx(a, (0.22, 0.4, 0.2), (0, 2.0, -1.12), (230, 40, 40))
        for k in range(3):
            bx(a, (0.18, 0.3 + k % 2 * 0.15, 0.25), (0, 3.15 + k % 2 * 0.07, -0.8 + k * 0.25), (230, 40, 40))
        for k in range(3):
            bx(a, (0.9 - k * 0.2, 0.25, 0.4), (0, 1.9 + k * 0.25, 1.1 + k * 0.08), (245, 245, 240), rot=(-30, 0, 0))
        eyes(a, 2.6, -1.05, 0.3, 0.26, blush=False)
    elif i == 3:  # Барашек
        legs4(a, 0.7, -0.85, 0.85, 0.42, 0.8, (60, 55, 60))
        wool = (250, 248, 240)
        bx(a, (2.4, 1.8, 2.8), (0, 1.75, 0.15), wool)
        for x, y, z in ((-0.9, 2.55, -0.7), (0.9, 2.55, -0.7), (0, 2.75, 0.1), (-0.95, 2.5, 0.9), (0.95, 2.5, 0.9),
                        (-1.2, 1.6, 0.2), (1.2, 1.6, 0.2), (0, 1.75, 1.55)):
            bx(a, (0.9, 0.7, 0.9), (x, y, z), lerp(wool, (230, 225, 215), 0.5))
        bx(a, (1.1, 1.2, 1.1), (0, 2.1, -1.7), (75, 70, 75))
        bx(a, (1.25, 0.55, 1.0), (0, 2.85, -1.6), wool)
        for sd in (-1, 1):
            bx(a, (0.55, 0.25, 0.3), (sd * 0.78, 2.3, -1.55), (75, 70, 75), rot=(0, 0, sd * -20))
        eyes(a, 2.2, -2.25, 0.27, 0.26, iris=WHITE, blush=False)
        for sd in (-1, 1):
            bx(a, (0.12, 0.16, 0.05), (sd * 0.27, 2.2, -2.32), INK, name="Eye")
    elif i == 4:  # Бурёнка
        legs4(a, 0.85, -1.15, 1.15, 0.65, 1.1, WHITE, HOOF)
        bx(a, (2.5, 1.9, 3.5), (0, 2.0, 0.1), WHITE)
        for x, y, z, w, h, d in ((1.26, 2.2, -0.4, 0.06, 0.9, 1.1), (-1.26, 1.8, 0.6, 0.06, 1.0, 1.3), (0.3, 2.96, 0.4, 1.1, 0.06, 1.0),
                                 (1.26, 1.6, 1.2, 0.06, 0.6, 0.6), (-0.5, 2.96, -0.8, 0.7, 0.06, 0.7)):
            bx(a, (w, h, d), (x, y, z), (40, 35, 40))
        bx(a, (1.7, 1.6, 1.4), (0, 2.5, -2.2), WHITE)
        bx(a, (1.72, 0.7, 0.35), (0, 2.0, -2.95), (255, 175, 185))
        for sd in (-1, 1):
            bx(a, (0.16, 0.2, 0.05), (sd * 0.35, 2.05, -3.14), (160, 70, 90), name="Eye")
            bx(a, (0.25, 0.5, 0.25), (sd * 0.6, 3.45, -2.2), (245, 230, 190), rot=(0, 0, sd * -20))
            bx(a, (0.6, 0.3, 0.2), (sd * 1.1, 2.95, -2.1), WHITE, rot=(0, 0, sd * -15))
        bx(a, (0.8, 0.35, 0.7), (0, 0.95, 0.5), (255, 175, 185))
        eyes(a, 2.75, -2.92, 0.45, 0.32)
        bx(a, (0.15, 1.3, 0.15), (0, 2.2, 1.95), WHITE, rot=(15, 0, 0))
        bx(a, (0.3, 0.35, 0.3), (0, 1.5, 2.1), (40, 35, 40))
    elif i == 5:  # Козлик
        c = (205, 175, 130)
        legs4(a, 0.65, -0.95, 0.95, 0.42, 1.2, c, HOOF)
        bx(a, (1.9, 1.5, 2.8), (0, 1.95, 0.1), c)
        bx(a, (1.0, 1.2, 0.9), (0, 2.75, -1.4), c, rot=(25, 0, 0))
        bx(a, (1.05, 1.1, 1.3), (0, 3.2, -1.95), c)
        bx(a, (0.75, 0.55, 0.4), (0, 2.85, -2.7), lerp(c, WHITE, 0.4))
        bx(a, (0.35, 0.6, 0.25), (0, 2.35, -2.5), (250, 250, 245))
        for sd in (-1, 1):
            a.push((sd * 0.3, 3.75, -1.85), (35, 0, sd * -10))
            bx(a, (0.22, 0.7, 0.22), (0, 0.3, 0), (110, 95, 85))
            bx(a, (0.2, 0.2, 0.5), (0, 0.6, 0.2), (110, 95, 85))
            a.pop()
            bx(a, (0.55, 0.2, 0.3), (sd * 0.75, 3.35, -1.8), c, rot=(0, 0, sd * -25))
        eyes(a, 3.3, -2.62, 0.3, 0.27)
        bx(a, (0.3, 0.5, 0.25), (0, 2.75, 1.6), lerp(c, WHITE, 0.4), rot=(-30, 0, 0))
    elif i in (6, 13):  # Пони / Зебра
        zebra = i == 13
        c = WHITE if zebra else (250, 225, 240)
        mane = (35, 30, 35) if zebra else (150, 110, 255)
        legs4(a, 0.62, -1.15, 1.15, 0.5, 1.7, c, (40, 35, 40) if zebra else (120, 100, 140))
        bx(a, (1.8, 1.7, 3.4), (0, 2.45, 0.1), c)
        bx(a, (1.0, 1.9, 1.1), (0, 3.4, -1.5), c, rot=(25, 0, 0))
        bx(a, (1.0, 1.1, 1.8), (0, 4.25, -2.2), c)
        bx(a, (0.95, 0.75, 0.5), (0, 4.0, -3.0), lerp(c, (40, 35, 40), 0.75) if zebra else (255, 200, 220))
        for k in range(5):
            bx(a, (0.3, 0.5, 0.5), (0, 4.3 - k * 0.35, -1.6 + k * 0.33), mane, rot=(25, 0, 0))
        bx(a, (0.5, 0.35, 0.8), (0, 4.95, -2.4), mane)
        for sd in (-1, 1):
            ear_tri(a, (sd * 0.35, 4.75, -1.75), c, h=0.5, w=0.35)
        tail_seg(a, (0, 3.0, 1.85), 4, (0.45, 0.5, 0.45), 0.4, mane, bend=-25)
        if zebra:
            for k in range(6):
                z = -1.3 + k * 0.5
                for sd in (-1, 1):
                    bx(a, (0.06, 1.5, 0.18), (sd * 0.92, 2.45, z), (35, 30, 35), rot=(12, 0, 0))
                bx(a, (1.3, 0.06, 0.18), (0, 3.31, z), (35, 30, 35))
            for sd in (-1, 1):
                for y in (1.2, 0.7):
                    for z in (-1.15, 1.15):
                        bx(a, (0.53, 0.14, 0.53), (sd * 0.62, y, z), (35, 30, 35))
        else:
            bx(a, (0.18, 0.7, 0.18), (0, 5.05, -2.9), (255, 220, 90), "Neon", rot=(-20, 0, 0))
        eyes(a, 4.45, -3.11, 0.3, 0.28)
    elif i == 7:  # Лисёнок
        o, w = (250, 130, 40), (255, 245, 235)
        legs4(a, 0.5, -0.8, 0.8, 0.38, 0.8, (50, 35, 35))
        bx(a, (1.4, 1.2, 2.4), (0, 1.35, 0.1), o)
        bx(a, (1.0, 0.9, 0.5), (0, 1.3, -1.0), w)
        bx(a, (1.5, 1.2, 1.2), (0, 2.1, -1.45), o)
        bx(a, (0.8, 0.55, 0.7), (0, 1.8, -2.3), w)
        bx(a, (0.28, 0.24, 0.16), (0, 1.98, -2.7), INK, name="Eye")
        for sd in (-1, 1):
            ear_tri(a, (sd * 0.45, 2.65, -1.4), o, w, h=0.75, w=0.55)
        a.push((0, 1.7, 1.25), (35, 0, 0))
        bx(a, (0.8, 0.8, 1.4), (0, 0, 0.6), o)
        bx(a, (0.85, 0.85, 0.5), (0, 0, 1.45), w)
        a.pop()
        eyes(a, 2.25, -2.06, 0.38, 0.27)
    elif i == 8:  # Енот
        g, d, w = (150, 150, 160), (45, 45, 55), (240, 240, 240)
        legs4(a, 0.5, -0.75, 0.75, 0.4, 0.7, d)
        bx(a, (1.5, 1.3, 2.3), (0, 1.35, 0.1), g)
        bx(a, (1.6, 1.3, 1.25), (0, 2.1, -1.45), g)
        bx(a, (1.62, 0.45, 0.1), (0, 2.2, -2.08), d)
        bx(a, (0.75, 0.45, 0.6), (0, 1.75, -2.25), w)
        bx(a, (0.26, 0.22, 0.12), (0, 1.92, -2.58), INK, name="Eye")
        for sd in (-1, 1):
            ear_tri(a, (sd * 0.5, 2.7, -1.4), g, w, h=0.55, w=0.5)
        tail_seg(a, (0, 1.75, 1.45), 6, (0.75, 0.75, 0.32), 0.33, g, colors=[g, d], bend=12)
        eyes(a, 2.2, -2.13, 0.38, 0.27, iris=INK, blush=False)
        for sd in (-1, 1):
            bx(a, (0.1, 0.1, 0.05), (sd * 0.38, 2.2, -2.2), WHITE, "Neon", "Eye")
    elif i == 9:  # Олень
        c, s = (185, 120, 70), (250, 240, 225)
        legs4(a, 0.55, -1.0, 1.0, 0.38, 1.9, c, HOOF)
        bx(a, (1.6, 1.4, 3.0), (0, 2.55, 0.1), c)
        for x, z in ((0.81, -0.7), (0.81, 0.4), (-0.81, -0.2), (-0.81, 0.9), (0.4, -0.3), (-0.3, 0.8)):
            if abs(x) > 0.5:
                bx(a, (0.06, 0.22, 0.22), (x, 2.75, z), s)
            else:
                bx(a, (0.22, 0.06, 0.22), (x, 3.26, z), s)
        bx(a, (0.8, 1.6, 0.8), (0, 3.55, -1.35), c, rot=(20, 0, 0))
        bx(a, (1.0, 1.0, 1.4), (0, 4.35, -1.9), c)
        bx(a, (0.7, 0.55, 0.4), (0, 4.15, -2.6), lerp(c, WHITE, 0.4))
        bx(a, (0.24, 0.2, 0.08), (0, 4.32, -2.82), INK, name="Eye")
        for sd in (-1, 1):
            bx(a, (0.6, 0.22, 0.35), (sd * 0.75, 4.75, -1.7), c, rot=(0, 0, sd * -25))
            a.push((sd * 0.3, 4.85, -1.85), (0, 0, sd * -20))
            bx(a, (0.16, 1.3, 0.16), (0, 0.65, 0), (240, 220, 170))
            bx(a, (0.16, 0.6, 0.16), (sd * 0.3, 1.0, -0.1), (240, 220, 170), rot=(0, 0, sd * -45))
            bx(a, (0.16, 0.5, 0.16), (sd * -0.15, 1.35, 0.15), (240, 220, 170), rot=(30, 0, sd * 30))
            a.pop()
        bx(a, (0.4, 0.4, 0.3), (0, 3.0, 1.7), s)
        eyes(a, 4.55, -2.61, 0.3, 0.26)
    elif i == 10:  # Хаски
        g, w = (115, 125, 145), (245, 245, 250)
        legs4(a, 0.55, -0.85, 0.85, 0.42, 1.0, w)
        bx(a, (1.5, 1.3, 2.6), (0, 1.65, 0.1), g)
        bx(a, (1.3, 0.5, 2.4), (0, 1.0, 0.1), w)
        bx(a, (1.6, 1.4, 1.3), (0, 2.45, -1.55), g)
        bx(a, (1.0, 1.0, 0.1), (0, 2.3, -2.22), w)
        bx(a, (0.85, 0.55, 0.65), (0, 2.0, -2.45), w)
        bx(a, (0.3, 0.25, 0.14), (0, 2.2, -2.8), INK, name="Eye")
        for sd in (-1, 1):
            ear_tri(a, (sd * 0.5, 3.1, -1.5), g, w, h=0.7, w=0.55)
        tail_seg(a, (0, 2.3, 1.45), 4, (0.5, 0.5, 0.4), 0.38, g, colors=[g, g, w, w], bend=40)
        eyes(a, 2.55, -2.28, 0.38, 0.28, iris=(70, 160, 255))
    elif i == 11:  # Пингвин
        k, w = (40, 45, 60), (250, 250, 250)
        for sd in (-1, 1):
            bx(a, (0.55, 0.18, 0.7), (sd * 0.4, 0.09, -0.15), ORANGE)
            bx(a, (0.2, 1.3, 0.6), (sd * 0.95, 1.6, 0.1), k, rot=(0, 0, sd * 12))
        bx(a, (1.6, 2.2, 1.4), (0, 1.3, 0), k)
        bx(a, (1.2, 1.7, 0.1), (0, 1.15, -0.72), w)
        bx(a, (1.4, 1.1, 1.3), (0, 2.85, -0.05), k)
        bx(a, (1.0, 0.65, 0.1), (0, 2.75, -0.71), w)
        bx(a, (0.45, 0.25, 0.45), (0, 2.65, -0.92), ORANGE)
        eyes(a, 2.95, -0.78, 0.26, 0.24)
    elif i == 12:  # Белый медведь
        w = (245, 245, 240)
        legs4(a, 0.95, -1.2, 1.2, 0.85, 1.1, w)
        bx(a, (2.7, 2.2, 3.6), (0, 2.1, 0.1), w)
        bx(a, (2.0, 1.8, 1.6), (0, 2.75, -2.25), w)
        bx(a, (1.0, 0.75, 0.6), (0, 2.35, -3.25), lerp(w, (220, 215, 205), 0.8))
        bx(a, (0.4, 0.3, 0.14), (0, 2.6, -3.58), INK, name="Eye")
        for sd in (-1, 1):
            bx(a, (0.5, 0.5, 0.3), (sd * 0.75, 3.8, -2.1), w)
            bx(a, (0.3, 0.3, 0.06), (sd * 0.75, 3.8, -2.28), (60, 60, 70))
        eyes(a, 3.1, -3.06, 0.5, 0.3)
    elif i == 14:  # Лев
        c, m = (240, 185, 80), (190, 95, 40)
        legs4(a, 0.7, -1.0, 1.0, 0.55, 1.1, c)
        bx(a, (1.9, 1.6, 3.0), (0, 1.9, 0.1), c)
        bx(a, (2.5, 2.4, 1.3), (0, 2.8, -1.55), m)
        for x, y in ((-1.2, 3.9), (1.2, 3.9), (-1.35, 1.8), (1.35, 1.8), (0, 4.1)):
            bx(a, (0.7, 0.7, 1.0), (x, y, -1.55), lerp(m, (160, 70, 30), 0.5))
        bx(a, (1.6, 1.5, 1.0), (0, 2.75, -2.4), c)
        bx(a, (0.9, 0.55, 0.4), (0, 2.3, -2.95), lerp(c, WHITE, 0.5))
        bx(a, (0.34, 0.24, 0.1), (0, 2.6, -3.1), (120, 60, 50), name="Eye")
        eyes(a, 3.0, -2.92, 0.38, 0.3, blush=False)
        tail_seg(a, (0, 2.3, 1.75), 4, (0.22, 0.22, 0.45), 0.42, c, bend=-20)
        bx(a, (0.5, 0.5, 0.5), (0, 1.45, 3.25), m)
    elif i == 15:  # Жираф
        c, s = (250, 205, 80), (170, 100, 45)
        legs4(a, 0.55, -0.95, 0.95, 0.45, 3.2, c, s)
        bx(a, (1.6, 1.5, 2.8), (0, 3.95, 0.1), c)
        for x, y, z in ((0.81, 4.0, -0.6), (0.81, 3.7, 0.6), (-0.81, 4.1, -0.1), (-0.81, 3.7, 0.9), (0.81, 4.3, 0.1), (-0.81, 4.3, -0.9)):
            bx(a, (0.06, 0.42, 0.42), (x, y, z), s)
        for k in (0.2, -0.5):
            bx(a, (0.5, 0.06, 0.5), (0.3 if k > 0 else -0.3, 4.71, k), s)
        a.push((0, 4.4, -1.1), (22, 0, 0))
        bx(a, (0.7, 5.2, 0.7), (0, 2.6, 0), c)
        for k in range(4):
            bx(a, (0.74, 0.35, 0.35), (0, 0.8 + k * 1.2, 0.12 if k % 2 else -0.12), s)
        bx(a, (0.2, 4.6, 0.4), (0, 2.6, 0.45), s)
        a.pop()
        bx(a, (0.9, 0.9, 1.6), (0, 9.4, -3.3), c)
        bx(a, (0.7, 0.55, 0.4), (0, 9.2, -4.2), lerp(c, (230, 180, 120), 0.6))
        for sd in (-1, 1):
            bx(a, (0.14, 0.5, 0.14), (sd * 0.25, 10.1, -3.0), s)
            bx(a, (0.24, 0.24, 0.24), (sd * 0.25, 10.4, -3.0), s)
            bx(a, (0.45, 0.18, 0.25), (sd * 0.6, 9.7, -2.9), c, rot=(0, 0, sd * -20))
        eyes(a, 9.6, -4.11, 0.28, 0.24)
        bx(a, (0.18, 1.2, 0.18), (0, 3.6, 1.6), c, rot=(15, 0, 0))
    elif i == 16:  # Панда
        w, k = (250, 250, 250), (40, 40, 45)
        legs4(a, 0.85, -1.0, 1.0, 0.8, 1.0, k)
        bx(a, (2.4, 2.0, 3.0), (0, 1.9, 0.1), w)
        bx(a, (2.46, 1.2, 0.9), (0, 2.2, -0.8), k)
        bx(a, (2.0, 1.8, 1.6), (0, 2.75, -2.0), w)
        for sd in (-1, 1):
            bx(a, (0.6, 0.6, 0.35), (sd * 0.85, 3.8, -1.8), k)
            bx(a, (0.6, 0.7, 0.08), (sd * 0.45, 2.85, -2.81), k, name="Eye", rot=(0, 0, sd * -20))
        bx(a, (0.9, 0.6, 0.4), (0, 2.25, -2.95), w)
        bx(a, (0.34, 0.24, 0.1), (0, 2.45, -3.17), k, name="Eye")
        eyes(a, 2.85, -2.85, 0.45, 0.24, iris=WHITE)
        for sd in (-1, 1):
            bx(a, (0.12, 0.14, 0.05), (sd * 0.45, 2.85, -2.92), k, name="Eye")
        bx(a, (0.2, 1.6, 0.2), (1.25, 2.2, -2.5), (110, 190, 80), rot=(10, 0, -15))
        for y in (2.6, 3.0):
            bx(a, (0.5, 0.12, 0.25), (1.45, y, -2.6), (120, 210, 90), rot=(0, 0, 30))
    elif i == 17:  # Тигр
        c, k, w = (255, 140, 30), (40, 30, 30), (255, 250, 240)
        legs4(a, 0.7, -1.05, 1.05, 0.55, 1.1, c)
        bx(a, (1.8, 1.5, 3.1), (0, 1.85, 0.1), c)
        stripes(a, 6, 0, 0, 1.95, 1.1, -1.2, 1.4, k, wbody=1.8, ytop=2.6)
        bx(a, (1.7, 1.5, 1.3), (0, 2.5, -1.9), c)
        for sd in (-1, 1):
            bx(a, (0.1, 0.18, 0.7), (sd * 0.86, 2.6, -1.9), k)
            ear_tri(a, (sd * 0.55, 3.25, -1.85), c, w, h=0.45, w=0.45)
        bx(a, (0.9, 0.55, 0.45), (0, 2.1, -2.7), w)
        bx(a, (0.3, 0.22, 0.1), (0, 2.35, -2.95), (230, 110, 120), name="Eye")
        for k2 in range(3):
            bx(a, (0.12, 0.35, 0.06), (-0.3 + k2 * 0.3, 3.05, -2.58), k)
        eyes(a, 2.7, -2.56, 0.42, 0.28, iris=(60, 180, 70), blush=False)
        tail_seg(a, (0, 2.3, 1.75), 5, (0.24, 0.24, 0.45), 0.42, c, colors=[c, k], bend=-15)
    elif i == 18:  # Слон
        g = (165, 170, 185)
        legs4(a, 1.05, -1.3, 1.3, 1.0, 1.8, g, (220, 220, 220))
        bx(a, (3.1, 2.6, 4.0), (0, 3.1, 0.1), g)
        bx(a, (2.3, 2.2, 1.8), (0, 3.6, -2.5), g)
        for sd in (-1, 1):
            bx(a, (0.25, 2.2, 1.8), (sd * 1.6, 3.6, -2.2), lerp(g, (240, 170, 190), 0.35), rot=(0, sd * 25, 0))
            bx(a, (0.22, 0.22, 1.0), (sd * 0.6, 2.75, -3.6), (250, 245, 230), rot=(-25, 0, 0))
        a.push((0, 3.2, -3.45), (0, 0, 0))
        for k in range(5):
            bx(a, (0.75 - k * 0.07, 0.6, 0.75 - k * 0.07), (0, -k * 0.5, -k * 0.12), g)
        a.pop()
        eyes(a, 4.0, -3.41, 0.65, 0.3)
        bx(a, (0.15, 1.2, 0.15), (0, 3.4, 2.2), g, rot=(20, 0, 0))
    elif i in (19, 20, 21):  # динозавры
        if i == 19:
            c, b, sc = (110, 200, 90), (230, 240, 150), 1.0
        elif i == 20:
            c, b, sc = (90, 150, 220), (235, 225, 180), 1.25
        else:
            c, b, sc = (220, 70, 60), (255, 200, 120), 1.7
        a.push((0, 0, 0))
        if i == 20:  # трицератопс на четырёх ногах
            legs4(a, 0.95, -1.2, 1.3, 0.85, 1.3, c)
            bx(a, (2.6, 2.1, 3.8), (0, 2.3, 0.2), c)
            bx(a, (2.0, 0.6, 3.0), (0, 1.3, 0.2), b)
            bx(a, (3.0, 2.6, 0.35), (0, 3.6, -1.75), lerp(c, (255, 140, 80), 0.5), rot=(-15, 0, 0))
            for k in range(5):
                bx(a, (0.35, 0.35, 0.36), (-1.2 + k * 0.6, 4.95, -1.45), (255, 220, 120))
            bx(a, (1.8, 1.6, 1.8), (0, 2.65, -2.6), c)
            bx(a, (1.0, 0.7, 0.6), (0, 2.25, -3.7), c)
            bx(a, (0.4, 0.4, 0.4), (0, 2.75, -4.05), (255, 245, 220), rot=(-30, 0, 0))
            for sd in (-1, 1):
                bx(a, (0.28, 0.28, 1.4), (sd * 0.55, 3.55, -3.5), (255, 245, 220), rot=(-35, 0, 0))
            eyes(a, 3.0, -3.51, 0.6, 0.3)
            tail_seg(a, (0, 2.3, 2.3), 4, (1.4, 1.2, 0.8), 0.75, c, bend=-8)
        else:  # раптор и ти-рекс на двух ногах
            s = sc
            for sd in (-1, 1):
                bx(a, (0.7 * s, 1.1 * s, 0.9 * s), (sd * 0.6 * s, 1.75 * s, 0.25 * s), c)
                bx(a, (0.5 * s, 1.2 * s, 0.5 * s), (sd * 0.6 * s, 0.6 * s, 0.35 * s), c)
                bx(a, (0.6 * s, 0.25 * s, 0.9 * s), (sd * 0.6 * s, 0.12 * s, 0.1 * s), lerp(c, BLACK, 0.2))
                bx(a, (0.22 * s, 0.55 * s, 0.22 * s), (sd * 0.5 * s, 2.25 * s, -1.0 * s), c, rot=(-40, 0, 0))
            bx(a, (1.5 * s, 1.5 * s, 2.4 * s), (0, 2.55 * s, 0.1 * s), c, rot=(-12, 0, 0))
            bx(a, (1.1 * s, 1.0 * s, 1.8 * s), (0, 2.3 * s, -0.1 * s), b, rot=(-12, 0, 0))
            bx(a, (1.0 * s, 1.3 * s, 0.9 * s), (0, 3.25 * s, -1.05 * s), c, rot=(-20, 0, 0))
            hz = -1.7 * s
            bx(a, (1.35 * s, 1.05 * s, 1.9 * s), (0, 3.85 * s, hz), c)
            bx(a, (1.15 * s, 0.4 * s, 1.6 * s), (0, 3.15 * s, hz - 0.1 * s), lerp(c, BLACK, 0.12))
            bx(a, (1.0 * s, 0.25 * s, 1.4 * s), (0, 3.38 * s, hz - 0.2 * s), (200, 60, 70))
            for k in range(5):
                for yy, rot in ((3.45, 0), (3.3, 180)):
                    bx(a, (0.14 * s, 0.22 * s, 0.14 * s), (-0.45 * s + k * 0.22 * s, yy * s, hz - 0.85 * s + (0 if rot == 0 else 0.05 * s)), WHITE)
            for k in range(3):
                bx(a, (0.16 * s, 0.22 * s, 0.14 * s), (0.55 * s, (3.4 - 0.15) * s, hz - 0.2 * s - k * 0.3 * s), WHITE)
                bx(a, (0.16 * s, 0.22 * s, 0.14 * s), (-0.55 * s, (3.4 - 0.15) * s, hz - 0.2 * s - k * 0.3 * s), WHITE)
            eyes(a, 4.15 * s, hz - 0.96 * s, 0.4 * s, 0.28 * s)
            for k in range(4):
                bx(a, (0.18 * s, 0.3 * s, 0.4 * s), (0, (3.3 - k * 0.05) * s + 0.8 * s - k * 0.05 * s, (-0.6 + k * 0.6) * s), b)
            tail_seg(a, (0, 2.65 * s, 1.5 * s), 5, (1.1 * s, 1.0 * s, 0.8 * s), 0.7 * s, c, bend=-5)
        a.pop()
    elif i in (22, 23, 24):  # драконы
        if i == 22:
            c, b, wing, mat, glow = (60, 40, 45), (255, 120, 30), (200, 60, 40), "SmoothPlastic", (255, 110, 20)
        elif i == 23:
            c, b, wing, mat, glow = (110, 200, 255), (220, 245, 255), (150, 220, 255), "Glass", (120, 230, 255)
        else:
            c, b, wing, mat, glow = (120, 70, 220), (255, 230, 120), (255, 120, 220), "SmoothPlastic", (255, 240, 150)
        rb = RAINBOW if i == 24 else None
        legs4(a, 0.9, -1.0, 1.1, 0.7, 1.4, c)
        for sd in (-1, 1):
            for z in (-1.0, 1.1):
                for k in range(3):
                    bx(a, (0.16, 0.2, 0.3), (sd * 0.9 - 0.2 + k * 0.2, 0.1, z - 0.42), (240, 240, 230))
        bx(a, (2.3, 2.0, 3.4), (0, 2.4, 0.1), c, mat)
        if rb:
            for k in range(6):
                bx(a, (2.34, 2.04, 0.5), (0, 2.4, -1.4 + k * 0.6), rb[k], mat)
        bx(a, (1.6, 1.0, 2.8), (0, 1.6, 0.0), b, "Neon" if i == 22 else "SmoothPlastic")
        a.push((0, 3.3, -1.5), (30, 0, 0))
        bx(a, (1.1, 2.0, 1.1), (0, 0.9, 0), c, mat)
        a.pop()
        bx(a, (1.6, 1.4, 1.8), (0, 4.65, -2.35), c, mat)
        bx(a, (1.2, 0.8, 1.2), (0, 4.3, -3.6), c, mat)
        bx(a, (1.1, 0.25, 1.0), (0, 3.95, -3.6), b)
        for sd in (-1, 1):
            bx(a, (0.16, 0.16, 0.06), (sd * 0.3, 4.5, -4.22), INK, name="Eye")
            a.push((sd * 0.5, 5.35, -2.0), (-50, 0, sd * -12))
            bx(a, (0.3, 1.2, 0.3), (0, 0.5, 0), b)
            bx(a, (0.22, 0.4, 0.22), (0, 1.25, 0), b)
            a.pop()
            # крыло
            a.push((sd * 1.1, 3.4, -0.3), (0, 0, sd * -25))
            bx(a, (2.6, 0.25, 0.25), (sd * 1.3, 0.5, 0), c, mat)
            for k in range(3):
                bx(a, (0.18, 0.18, 2.2 - k * 0.4), (sd * (0.7 + k * 0.8), 0.45, 1.1 - k * 0.2), c, mat)
                bx(a, (0.8, 0.08, 2.0 - k * 0.45), (sd * (0.7 + k * 0.8), 0.4, 1.15 - k * 0.22), rb[k * 2] if rb else wing,
                   "Neon" if rb else ("Glass" if i == 23 else "SmoothPlastic"), tr=0.15 if i == 23 else 0)
            a.pop()
        for k in range(5):
            bx(a, (0.22, 0.5, 0.5), (0, 3.55 + 0.05 * k, -1.2 + k * 0.6), b, rot=(45, 0, 0))
        tail_seg(a, (0, 2.6, 1.95), 6, (1.2, 1.1, 0.7), 0.62, c, colors=rb, bend=-6)
        bx(a, (0.9, 0.7, 0.3), (0, 2.1, 5.4), b, rot=(0, 0, 45))
        eyes(a, 5.0, -3.26, 0.42, 0.32, iris=glow if i != 24 else (80, 40, 160))
        bx(a, (0.6, 0.6, 0.6), (0, 2.4, -1.65), glow, "Neon", "Core")
        if i == 23:
            for x, y, z, r in ((0.8, 3.5, 0.6, 20), (-0.7, 3.55, -0.2, -15), (0.2, 3.6, 1.2, 5)):
                bx(a, (0.35, 0.9, 0.35), (x, y, z), (200, 245, 255), "Neon", rot=(0, 30, r))
        if i == 24:
            for x, y, z in ((1.0, 3.2, -0.6), (-1.0, 2.8, 0.7), (0.4, 3.45, 1.0)):
                bx(a, (0.3, 0.3, 0.3), (x, y, z), WHITE, "Neon", rot=(45, 45, 0))
    return a.parts


ANIMAL_FX = {22: "glow", 23: "glow", 24: "glow"}


# ---------- 12 knives: first part is the handle at the origin, blade toward -Z ----------
def knife(i):
    a = Art()
    steel, steel_d = (215, 220, 230), (150, 155, 170)

    def handle(color, mat="SmoothPlastic", L=1.6, w=0.34, h=0.4):
        bx(a, (w, h, L), (0, 0, 0), color, mat, "Handle")
        bx(a, (w + 0.06, h + 0.06, 0.18), (0, 0, L / 2 - 0.05), lerp(color, BLACK, 0.3), mat)

    def blade(L, h, color, mat="Metal", z0=-0.8, tip=0.7, edge=None, tr=0):
        bx(a, (0.1, h, L), (0, 0, z0 - L / 2), color, mat, tr=tr)
        a.add("W", (0.1, h, tip), (0, 0, z0 - L - tip / 2), (0, 0, 0), color, mat, tr)
        if edge:
            bx(a, (0.11, h * 0.22, L), (0, -h * 0.39, z0 - L / 2), edge, "Neon" if mat != "Metal" else mat)

    def guard(color, w=0.7, mat="Metal"):
        bx(a, (0.3, w, 0.18), (0, 0, -0.85), color, mat)

    def curved(color, mat, n=6, seg=0.42, h=0.55, ring=True, glow=None, colors=None):
        ang = 0.0
        y, z = 0.0, -0.85
        for k in range(n):
            c = colors[k % len(colors)] if colors else color
            hh = h * (1 - k / (n + 2))
            dy, dz = seg * math.sin(math.radians(ang)), -seg * math.cos(math.radians(ang))
            cy, cz = y + dy / 2, z + dz / 2
            bx(a, (0.1, hh, seg + 0.08), (0, cy, cz), c, mat, rot=(ang, 0, 0))
            if glow:
                bx(a, (0.11, 0.06, seg), (0, cy + hh * 0.18, cz), glow, "Neon", rot=(ang, 0, 0))
            y, z = y + dy, z + dz
            ang -= 14
        if ring:
            a.add("C", (0.14, 0.75, 0.75), (0, -0.1, 1.05), (0, 0, 0), lerp(color, BLACK, 0.15), mat)
            a.add("C", (0.16, 0.42, 0.42), (0, -0.1, 1.05), (0, 0, 0), (20, 20, 25), "SmoothPlastic")

    if i == 1:  # Кухонный нож
        handle((40, 40, 45))
        blade(1.6, 0.45, steel)
    elif i == 2:  # Охотничий нож
        handle((130, 80, 40), "Wood")
        guard((180, 150, 80))
        blade(1.9, 0.55, steel, edge=(240, 240, 250))
        bx(a, (0.11, 0.08, 1.4), (0, 0.12, -1.5), steel_d, "Metal")
    elif i == 3:  # Тесак
        handle((60, 50, 45), "Wood", 1.4)
        bx(a, (0.1, 1.0, 2.0), (0, -0.2, -1.75), steel, "Metal")
        a.add("C", (0.12, 0.22, 0.22), (0, 0.1, -2.4), (0, 0, 0), (40, 40, 45))
    elif i == 4:  # Коготь (изогнутый)
        handle((50, 50, 60), L=1.2)
        curved((190, 195, 205), "Metal", ring=True)
    elif i == 5:  # Бабочка
        for sd in (-1, 1):
            bx(a, (0.16, 0.36, 1.7), (sd * 0.1, 0, 0), (220, 60, 60) if sd > 0 else (60, 60, 70), "Metal", "Handle" if sd < 0 else None)
            for k in range(4):
                bx(a, (0.18, 0.1, 0.12), (sd * 0.1, 0.05, -0.6 + k * 0.35), (20, 20, 25))
        a.add("C", (0.4, 0.16, 0.16), (0, 0, 0.8), (0, 0, 0), (200, 200, 210), "Metal")
        blade(1.7, 0.4, steel, tip=0.6)
    elif i == 6:  # Штык
        handle((70, 90, 60))
        guard((60, 60, 65), 0.8)
        blade(2.1, 0.6, (180, 185, 195))
        for k in range(6):
            a.add("W", (0.1, 0.16, 0.2), (0, 0.36, -1.0 - k * 0.24), (0, 0, 0), (150, 155, 165), "Metal")
    elif i == 7:  # Томагавк
        bx(a, (0.3, 0.3, 2.4), (0, 0, -0.4), (140, 90, 50), "Wood", "Handle")
        for k in range(3):
            bx(a, (0.34, 0.34, 0.12), (0, 0, 0.3 - k * 0.25), (200, 60, 50), "Fabric")
        bx(a, (0.22, 1.2, 0.7), (0, -0.3, -1.4), steel_d, "Metal")
        a.add("W", (0.14, 0.9, 0.6), (0, -0.45, -2.0), (0, 0, 0), steel, "Metal")
        bx(a, (0.24, 0.4, 0.5), (0, 0.45, -1.4), steel_d, "Metal")
    elif i == 8:  # Кристальный клинок
        handle((70, 80, 140), "Metal")
        guard((150, 220, 255), 0.9, "Neon")
        blade(1.9, 0.6, (140, 220, 255), "Glass", tr=0.15)
        for k in range(4):
            bx(a, (0.16, 0.3, 0.3), (0, 0.32 - (k % 2) * 0.64, -1.2 - k * 0.4), (190, 240, 255), "Neon", rot=(45, 0, 0))
    elif i == 9:  # Лавовый нож
        handle((30, 25, 25), "Slate")
        guard((255, 120, 30), 0.8, "Neon")
        blade(2.0, 0.65, (40, 30, 30), "Slate", edge=(255, 120, 20))
        for k in range(4):
            bx(a, (0.12, 0.06, 0.4), (0, 0.1 - (k % 2) * 0.15, -1.2 - k * 0.42), (255, 160, 40), "Neon", rot=(25 if k % 2 else -25, 0, 0))
    elif i == 10:  # Ледяной клинок
        handle((220, 240, 255), "Ice")
        guard((180, 230, 255), 1.0, "Ice")
        blade(2.1, 0.55, (200, 240, 255), "Ice", edge=(240, 255, 255))
        for k in range(3):
            for r in (0, 60, 120):
                bx(a, (0.12, 0.35, 0.06), (0, 0.05, -1.3 - k * 0.55), WHITE, "Neon", rot=(r, 0, 0))
    elif i == 11:  # Космический коготь
        handle((30, 20, 50), "Metal", 1.2)
        curved((60, 30, 120), "SmoothPlastic", n=7, glow=(255, 120, 255))
        for k in range(5):
            bx(a, (0.12, 0.08, 0.08), (0, -0.1 - k * 0.06, -1.1 - k * 0.38), WHITE, "Neon", rot=(45, 0, 0))
    else:  # Радужный клинок
        handle((250, 250, 255), "Metal")
        guard((255, 220, 80), 1.0, "Neon")
        L = 2.3
        for k in range(6):
            bx(a, (0.1, 0.62, L / 6 + 0.02), (0, 0, -0.85 - (k + 0.5) * L / 6), RAINBOW[k], "Neon")
        a.add("W", (0.1, 0.62, 0.7), (0, 0, -0.85 - L - 0.35), (0, 0, 0), RAINBOW[5], "Neon")
    return a.parts


KNIFE_FX = {8: "glow", 9: "glow", 11: "glow", 12: "glow"}


def dummy():
    a = Art()
    straw, cloth = (235, 200, 110), (200, 70, 60)
    bx(a, (0.5, 5.5, 0.5), (0, 2.75, 0.3), (120, 80, 45), "Wood")
    bx(a, (2.2, 0.4, 2.2), (0, 0.2, 0.3), (110, 75, 45), "WoodPlanks")
    bx(a, (2.0, 2.4, 1.2), (0, 4.1, 0), cloth, "Fabric")
    bx(a, (4.2, 0.45, 0.45), (0, 4.8, 0.3), (120, 80, 45), "Wood")
    for sd in (-1, 1):
        bx(a, (0.6, 0.6, 0.6), (sd * 2.2, 4.8, 0.3), straw, "Fabric")
    bx(a, (1.5, 1.5, 1.4), (0, 6.0, 0), straw, "Fabric")
    for k in range(3):
        a.add("C", (0.08, 1.6 - k * 0.5, 1.6 - k * 0.5), (0, 4.1, -0.62 - k * 0.02), (0, 90, 0), WHITE if k % 2 else (230, 40, 40), "SmoothPlastic", 0, "Target" if k == 2 else None)
    for sd in (-1, 1):
        bx(a, (0.28, 0.28, 0.06), (sd * 0.3, 6.15, -0.72), INK, name="Eye", rot=(0, 0, 45))
        bx(a, (0.28, 0.28, 0.06), (sd * 0.3, 6.15, -0.72), INK, name="Eye", rot=(0, 0, -45))
    bx(a, (0.5, 0.1, 0.06), (0, 5.7, -0.72), INK, name="Eye")
    for k in range(5):
        bx(a, (0.1, 0.5, 0.1), (-0.5 + k * 0.25, 2.75, 0.0), straw, "Fabric", rot=(0, 0, -20 + k * 10))
    return a.parts


def build():
    animals = [{"parts": animal(i), "fx": ANIMAL_FX.get(i)} for i in range(1, 25)]
    knives = [{"parts": knife(i), "fx": KNIFE_FX.get(i)} for i in range(1, 13)]
    return {"animals": animals, "knives": knives, "dummy": [{"parts": dummy()}]}


def num(v):
    if isinstance(v, float):
        s = ("%.3f" % v).rstrip("0").rstrip(".")
        if s in ("-0", ""):
            s = "0"
        return s
    return str(v)


def lua_list(items):
    out = []
    for it in items:
        cells = []
        for v in it["parts"]:
            cells.append("\t\t{" + ",".join('"%s"' % x if isinstance(x, str) else num(x) for x in v) + "},")
        extra = ' fx = "%s",' % it["fx"] if it.get("fx") else ""
        out.append("\t{" + extra + "\n" + "\n".join(cells) + "\n\t},")
    return "\n".join(out)


def to_lua(art):
    return ("-- ART_BEGIN (generated by tools/art.py; do not edit by hand)\n"
            "-- {shape, size xyz, pos xyz, angles xyz (degrees), colour rgb, material, transparency, name}\n"
            "local ART = {}\n"
            "ART.animals = {\n" + lua_list(art["animals"]) + "\n}\n"
            "ART.knives = {\n" + lua_list(art["knives"]) + "\n}\n"
            "ART.dummy = {\n" + lua_list(art["dummy"]) + "\n}\n"
            "-- ART_END")


if __name__ == "__main__":
    art = build()
    n = sum(len(x["parts"]) for k in art for x in art[k])
    if os.path.exists(SERVER):
        src = open(SERVER, encoding="utf-8").read()
        pat = re.compile(r"-- ART_BEGIN.*?-- ART_END", re.S)
        if not pat.search(src):
            sys.exit("no ART markers in BeastCatcher.server.lua")
        src = pat.sub(lambda m: to_lua(art), src)
        open(SERVER, "w", encoding="utf-8").write(src)
    print("art written:", n, "parts")
    if len(sys.argv) > 1:
        json.dump(art, open(sys.argv[1], "w"), ensure_ascii=False)
