"""3D models for «Ночной вор»: 15 creatures, 5 seed packets, 4 traps and the frying pan.

The data goes into NightThief.server.lua between «-- ART_BEGIN» and «-- ART_END».
You can also save it as JSON for the 3D preview.

    python3 tools/art.py              # update only the server script
    python3 tools/art.py art.json     # also write the JSON

Each part is {shape, sx,sy,sz, x,y,z, rx,ry,rz (degrees, CFrame.Angles order), r,g,b, material, transparency, name}

Shapes:
  B — block
  S — ball
  C — cylinder (axis X)
  W — WedgePart (high back +Z, low front -Z)
  E — ellipsoid (Part + SpecialMesh Sphere)

Creature: stands on y=0, faces -Z (as CFrame.lookAt does). Parts named «Eye»
(eyes, highlights, mouth) keep their colour under a mutation.
Seed packet / trap: stands on y=0, front faces -Z.
Frying pan: the first part is the tool handle (0.4×0.4×2) at the origin. The pan
is at the -Z end.
"""
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SERVER = os.path.join(HERE, "..", "NightThief.server.lua")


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


def vcyl(a, d, h, pos, color, mat="SmoothPlastic", tr=0, name=None):
    """Vertical cylinder."""
    a.add("C", (h, d, d), pos, (0, 0, 90), color, mat, tr, name)


def face(a, y, z, sp=0.34, s=0.34, blush=True, brows=False, mouth="smile", eye=INK, tilt=0.0):
    """Cute face on a -Z surface: eyes with highlights, blush and a smile."""
    for sd in (-1, 1):
        x = sd * sp
        a.add("E", (s * 0.78, s, 0.14), (x, y, z), (tilt, 0, 0), eye, "SmoothPlastic", 0, "Eye")
        a.add("S", (s * 0.34,) * 3, (x - s * 0.12, y + s * 0.2, z - 0.07), (0, 0, 0), WHITE, "Neon", 0, "Eye")
        a.add("S", (s * 0.16,) * 3, (x + s * 0.14, y - s * 0.18, z - 0.07), (0, 0, 0), WHITE, "Neon", 0, "Eye")
        if blush:
            a.add("E", (s * 0.85, s * 0.42, 0.1), (sd * (sp + s * 0.75), y - s * 0.72, z + 0.06), (tilt, 0, 0), BLUSH, "SmoothPlastic", 0.25, "Eye")
        if brows:
            a.add("B", (s * 0.85, s * 0.18, 0.1), (x, y + s * 0.85, z - 0.02), (0, 0, sd * 18), eye, "SmoothPlastic", 0, "Eye")
    my = y - s * 0.75
    if mouth == "smile":
        for sd in (-1, 1):
            a.add("B", (s * 0.42, s * 0.13, 0.08), (sd * s * 0.17, my, z - 0.01), (0, 0, sd * 28), eye, "SmoothPlastic", 0, "Eye")
    elif mouth == "open":
        a.add("E", (s * 0.6, s * 0.42, 0.1), (0, my, z - 0.01), (0, 0, 0), (120, 30, 45), "SmoothPlastic", 0, "Eye")
        a.add("E", (s * 0.34, s * 0.16, 0.1), (0, my - s * 0.1, z - 0.04), (0, 0, 0), (255, 120, 140), "SmoothPlastic", 0, "Eye")
    elif mouth == "cat":
        for sd in (-1, 1):
            a.add("B", (s * 0.34, s * 0.12, 0.08), (sd * s * 0.15, my, z - 0.01), (0, 0, sd * 32), eye, "SmoothPlastic", 0, "Eye")
        a.add("S", (s * 0.22,) * 3, (0, my + s * 0.2, z - 0.03), (0, 0, 0), (255, 130, 160), "SmoothPlastic", 0, "Eye")


def leaf(a, pos, rot, size=(0.6, 0.9, 0.14), color=LEAF):
    a.push(pos, rot)
    a.add("B", (0.1, size[1] * 0.55, 0.1), (0, size[1] * 0.27, 0), (0, 0, 0), lerp(color, BLACK, 0.25))
    a.add("E", size, (0, size[1] * 0.7, 0), (0, 0, 0), color)
    a.add("B", (0.05, size[1] * 0.7, size[2] + 0.02), (0, size[1] * 0.7, 0), (0, 0, 0), lerp(color, WHITE, 0.3))
    a.pop()


def spike(a, pos, rot, L=0.5, w=0.16, color=WHITE, mat="SmoothPlastic", tr=0):
    """Small four-sided spike that points along +Y of its own frame."""
    a.push(pos, rot)
    for k in range(4):
        a.add("W", (w, L, w / 2), (0, L / 2, 0), (0, k * 90, 0), color, mat, tr)
    a.pop()


def bunny_ears(a, y, color, inner, mat="SmoothPlastic", spread=0.38, h=1.25, tilt=12):
    for sd in (-1, 1):
        a.push((sd * spread, y, 0.05), (0, 0, -sd * tilt))
        a.add("E", (0.42, h, 0.3), (0, h / 2 - 0.05, 0), (0, 0, 0), color, mat)
        a.add("E", (0.24, h * 0.74, 0.12), (0, h / 2, -0.11), (0, 0, 0), inner, mat)
        a.pop()


def feet(a, color, x=0.45, z=-0.35, s=0.55):
    for sd in (-1, 1):
        a.add("E", (s * 0.8, s * 0.42, s), (sd * x, s * 0.2, z), (0, 0, 0), color)


# ---------- creatures ----------
def creature(i):
    a = Art()
    if i == 1:  # Морковёнок: carrot body, leafy hair
        OR, OR_D = (255, 140, 35), (225, 100, 20)
        a.add("E", (1.5, 2.1, 1.5), (0, 1.35, 0), (0, 0, 0), OR, "SmoothPlastic", 0, "Core")
        a.add("E", (0.9, 1.3, 0.9), (0, 0.55, 0), (0, 0, 0), OR)
        a.add("S", (0.3, 0.3, 0.3), (0, 0.06, 0), (0, 0, 0), OR_D)
        for y, d in ((0.75, 1.02), (1.05, 1.36)):
            vcyl(a, d, 0.07, (0, y, 0), OR_D)
        a.add("E", (1.1, 0.3, 1.1), (0, 2.35, 0), (0, 0, 0), OR_D)
        for k, (rx, rz) in enumerate(((0, 0), (-25, 0), (25, 0), (0, 28), (0, -28), (-18, 20), (18, -20))):
            leaf(a, (0, 2.35, 0), (rx, 0, rz), (0.5, 1.05 if k == 0 else 0.85, 0.14), LEAF if k % 2 == 0 else LEAF_L)
        face(a, 1.55, -0.72, 0.3, 0.33)
        for sd in (-1, 1):
            a.add("E", (0.28, 0.55, 0.28), (sd * 0.78, 1.1, -0.1), (0, 0, sd * 35), OR)
    elif i == 2:  # Редисочка: magenta ball, white root, leaves
        RD, RD_D = (230, 40, 110), (180, 25, 85)
        a.add("S", (2.0, 2.0, 2.0), (0, 1.2, 0), (0, 0, 0), RD, "SmoothPlastic", 0, "Core")
        a.add("E", (1.3, 0.6, 1.3), (0, 0.35, 0), (0, 0, 0), (255, 235, 240))
        a.add("E", (0.3, 0.6, 0.3), (0, 0.0, 0), (0, 0, 0), (255, 245, 245))
        a.add("E", (0.7, 0.4, 0.7), (0, 2.18, 0), (0, 0, 0), RD_D)
        for k, rz in enumerate((-35, 0, 35)):
            leaf(a, (0, 2.2, 0), (0, k * 40, rz), (0.75, 1.15, 0.14), LEAF if k != 1 else LEAF_L)
        a.add("E", (0.45, 0.5, 0.12), (-0.45, 1.65, -0.82), (25, -20, 0), (255, 160, 200), "SmoothPlastic", 0.3)
        face(a, 1.2, -0.97, 0.36, 0.36)
        for sd in (-1, 1):
            a.add("E", (0.35, 0.3, 0.4), (sd * 0.45, 0.25, -0.5), (0, 0, 0), RD_D)
    elif i == 3:  # Ромашка-зайка: white bunny with a daisy on its head
        WH, PINK = (250, 250, 252), (255, 175, 200)
        a.add("E", (1.8, 1.55, 1.6), (0, 0.85, 0.1), (0, 0, 0), WH)
        a.add("E", (1.75, 1.55, 1.55), (0, 1.95, -0.1), (0, 0, 0), WH, "SmoothPlastic", 0, "Core")
        a.add("E", (0.95, 0.75, 0.3), (0, 0.85, -0.68), (0, 0, 0), (255, 240, 245))
        bunny_ears(a, 2.55, WH, PINK)
        a.add("S", (0.6, 0.6, 0.6), (0, 0.75, 0.9), (0, 0, 0), WH)
        feet(a, WH, 0.45, -0.45, 0.6)
        # daisy on the side of the head
        a.push((0.55, 2.6, -0.4), (-20, 0, -25))
        for k in range(10):
            a.push((0, 0, 0), (0, 0, k * 36))
            a.add("E", (0.2, 0.55, 0.08), (0, 0.33, 0), (0, 0, 0), WHITE)
            a.pop()
        a.add("C", (0.14, 0.34, 0.34), (0, 0, -0.03), (0, 90, 0), (255, 210, 40))
        a.pop()
        face(a, 1.95, -0.86, 0.34, 0.34, mouth="cat")
    elif i == 4:  # Грибочек: beige stem, brown spotted cap
        STEM, CAP, SPOT = (245, 225, 190), (170, 105, 60), (245, 215, 170)
        a.add("E", (1.4, 1.6, 1.4), (0, 0.8, 0), (0, 0, 0), STEM, "SmoothPlastic", 0, "Core")
        a.add("E", (3.0, 1.5, 3.0), (0, 1.9, 0), (0, 0, 0), CAP)
        a.add("C", (0.25, 2.6, 2.6), (0, 1.65, 0), (0, 0, 90), lerp(CAP, BLACK, 0.2))
        for k in range(7):
            ang = math.radians(k * 51 + 10)
            r = 0.95 if k < 6 else 0
            y = 2.35 if k < 6 else 2.62
            a.add("E", (0.55, 0.22, 0.55), (math.cos(ang) * r, y, math.sin(ang) * r), (math.sin(ang) * 30 if k < 6 else 0, 0, -math.cos(ang) * 30 if k < 6 else 0), SPOT)
        face(a, 0.95, -0.67, 0.27, 0.3)
        feet(a, lerp(STEM, BLACK, 0.08), 0.38, -0.3, 0.5)
    elif i == 5:  # Мухоморчик: red cap with white dots, brows
        STEM, CAP = (255, 245, 230), (230, 40, 40)
        a.add("E", (1.4, 1.7, 1.4), (0, 0.85, 0), (0, 0, 0), STEM, "SmoothPlastic", 0, "Core")
        a.add("C", (0.18, 1.7, 1.7), (0, 1.25, 0), (0, 0, 90), (255, 255, 255), "SmoothPlastic", 0.1)
        a.add("E", (3.1, 1.7, 3.1), (0, 2.05, 0), (0, 0, 0), CAP)
        a.add("C", (0.25, 2.7, 2.7), (0, 1.75, 0), (0, 0, 90), lerp(CAP, BLACK, 0.25))
        for k in range(9):
            ang = math.radians(k * 40)
            r = 1.05 if k % 2 == 0 else 0.62
            tilt = 35 if k % 2 == 0 else 20
            y = 2.45 if k % 2 == 0 else 2.75
            a.add("S", (0.42 if k % 2 == 0 else 0.34,) * 3, (math.cos(ang) * r, y, math.sin(ang) * r), (0, 0, 0), WHITE)
        a.add("S", (0.4, 0.4, 0.4), (0, 2.9, 0), (0, 0, 0), WHITE)
        face(a, 1.0, -0.67, 0.27, 0.3, brows=True, mouth="open")
        feet(a, STEM, 0.38, -0.3, 0.5)
    elif i == 6:  # Светогриб: glowing blue cap
        STEM, CAP, GL = (200, 235, 255), (60, 160, 255), (160, 240, 255)
        a.add("E", (1.3, 1.9, 1.3), (0, 0.95, 0), (0, 0, 0), STEM)
        a.add("E", (2.9, 1.9, 2.9), (0, 2.25, 0), (0, 0, 0), CAP, "Neon", 0.15, "Core")
        a.add("E", (2.4, 1.3, 2.4), (0, 2.2, 0), (0, 0, 0), lerp(CAP, BLACK, 0.3), "SmoothPlastic")
        a.add("C", (0.2, 2.5, 2.5), (0, 1.85, 0), (0, 0, 90), (40, 110, 200), "SmoothPlastic")
        for k in range(6):
            ang = math.radians(k * 60 + 15)
            a.add("S", (0.36,) * 3, (math.cos(ang) * 0.95, 2.65, math.sin(ang) * 0.95), (0, 0, 0), GL, "Neon")
        a.add("S", (0.45,) * 3, (0, 3.18, 0), (0, 0, 0), GL, "Neon")
        for k in range(3):  # tiny baby mushrooms
            ang = math.radians(150 + k * 30)
            x, z = math.cos(ang) * 1.25, math.sin(ang) * 1.0
            vcyl(a, 0.22, 0.45, (x, 0.22, z), STEM)
            a.add("E", (0.55, 0.32, 0.55), (x, 0.5, z), (0, 0, 0), CAP, "Neon", 0.1)
        face(a, 1.05, -0.62, 0.25, 0.3)
    elif i == 7:  # Кактус-котик: cactus with cat ears, in a pot
        POT, POT_D, CAC, CAC_D = (215, 110, 70), (170, 80, 50), (90, 190, 90), (60, 150, 70)
        a.add("C", (1.0, 1.75, 1.75), (0, 0.5, 0), (0, 0, 90), POT)
        a.add("C", (0.3, 2.0, 2.0), (0, 1.05, 0), (0, 0, 90), POT_D)
        a.add("C", (0.1, 1.85, 1.85), (0, 1.2, 0), (0, 0, 90), (95, 65, 45))
        a.add("E", (1.65, 2.1, 1.6), (0, 2.05, 0), (0, 0, 0), CAC, "SmoothPlastic", 0, "Core")
        for k in range(5):
            vcyl(a, 0.08, 1.4, (math.cos(math.radians(k * 72 + 90)) * 0.72, 2.0, math.sin(math.radians(k * 72 + 90)) * 0.72), CAC_D)
        for sd in (-1, 1):
            a.push((sd * 0.48, 2.85, -0.05), (0, 0, -sd * 15))
            a.add("W", (0.15, 0.6, 0.55), (0, 0.25, 0), (0, 90 * sd, 0), CAC)
            a.add("W", (0.15, 0.6, 0.55), (0, 0.25, 0), (0, -90 * sd, 0), CAC)
            a.add("W", (0.08, 0.4, 0.32), (0, 0.18, -0.08), (0, 90 * sd, 0), (255, 170, 190))
            a.pop()
        a.push((-0.35, 3.05, -0.15), (-15, 0, 20))
        for k in range(6):
            a.push((0, 0, 0), (0, 0, k * 60))
            a.add("E", (0.2, 0.42, 0.1), (0, 0.22, 0), (0, 0, 0), (255, 120, 180))
            a.pop()
        a.add("S", (0.2,) * 3, (0, 0, -0.04), (0, 0, 0), (255, 230, 80))
        a.pop()
        for (x, y) in ((0.7, 1.6), (-0.72, 2.3), (0.6, 2.6), (-0.6, 1.5)):
            a.add("B", (0.05, 0.05, 0.22), (x, y, -0.45), (0, -x * 40, 0), (255, 250, 220))
        face(a, 2.15, -0.78, 0.3, 0.32, mouth="cat")
        for sd in (-1, 1):
            for dy in (-0.05, 0.08):
                a.add("B", (0.5, 0.03, 0.03), (sd * 0.62, 1.88 + dy, -0.7), (0, 0, sd * dy * 120), INK, "SmoothPlastic", 0, "Eye")
    elif i == 8:  # Ёжик-колючка: hedgehog with cactus spikes
        BODY, FACE, SP = (150, 105, 70), (245, 215, 175), (90, 190, 90)
        a.add("E", (2.2, 1.7, 2.5), (0, 0.95, 0.15), (0, 0, 0), BODY, "SmoothPlastic", 0, "Core")
        a.add("E", (1.5, 1.25, 1.2), (0, 0.85, -0.75), (0, 0, 0), FACE)
        a.add("E", (0.55, 0.45, 0.6), (0, 0.72, -1.35), (0, 0, 0), FACE)
        a.add("S", (0.28,) * 3, (0, 0.82, -1.62), (0, 0, 0), INK, "SmoothPlastic", 0, "Eye")
        k = 0
        for row, (ph, n) in enumerate(((70, 1), (45, 6), (20, 8), (-5, 8))):
            for j in range(n):
                th = j * 360 / n + row * 20
                if row > 0 and math.cos(math.radians(th)) < -0.2:
                    continue  # leave the face free
                r = math.radians(th)
                p = math.radians(ph)
                pos = (math.sin(r) * math.cos(p) * 1.0, 0.95 + math.sin(p) * 0.78, 0.15 + math.cos(r) * math.cos(p) * 1.15)
                spike(a, pos, (math.cos(r) * (90 - ph), 0, -math.sin(r) * (90 - ph)), 0.55, 0.2, SP if k % 2 == 0 else lerp(SP, BLACK, 0.2))
                k += 1
        a.push((0.45, 1.85, 0.3), (0, 0, -15))
        for j in range(5):
            a.push((0, 0, 0), (0, j * 72, 0))
            a.add("E", (0.16, 0.12, 0.36), (0, 0, 0.2), (0, 0, 0), (255, 200, 60))
            a.pop()
        a.add("S", (0.18,) * 3, (0, 0.03, 0), (0, 0, 0), (255, 120, 50))
        a.pop()
        face(a, 1.0, -1.32, 0.33, 0.3)
        feet(a, lerp(BODY, BLACK, 0.2), 0.6, -0.4, 0.5)
    elif i == 9:  # Цветущий кактус: saguaro with flowers
        CAC, CAC_D, CAC_L = (85, 185, 95), (55, 145, 70), (140, 220, 130)
        vcyl(a, 1.5, 2.9, (0, 1.45, 0), CAC, "SmoothPlastic", 0, "Core")
        a.add("S", (1.5,) * 3, (0, 2.9, 0), (0, 0, 0), CAC)
        for k in range(6):
            ang = math.radians(k * 60 + 30)
            vcyl(a, 0.12, 2.8, (math.cos(ang) * 0.7, 1.5, math.sin(ang) * 0.7), CAC_D)
        for sd, h in ((-1, 1.4), (1, 1.9)):
            a.add("C", (0.8, 0.7, 0.7), (sd * 1.05, h, 0), (0, 0, 0), CAC)
            vcyl(a, 0.7, 1.0, (sd * 1.45, h + 0.5, 0), CAC)
            a.add("S", (0.7,) * 3, (sd * 1.45, h + 1.0, 0), (0, 0, 0), CAC)
            a.add("S", (0.7,) * 3, (sd * 1.45, h, 0), (0, 0, 0), CAC)
            for k in range(5):
                a.push((sd * 1.45, h + 1.33, 0), (0, k * 72, 20))
                a.add("E", (0.2, 0.15, 0.4), (0, 0, 0.18), (0, 0, 0), (255, 110, 170) if sd < 0 else (255, 200, 60))
                a.pop()
            a.add("S", (0.2,) * 3, (sd * 1.45, h + 1.36, 0), (0, 0, 0), (255, 240, 120))
        for k in range(8):  # flower crown
            ang = math.radians(k * 45)
            a.push((math.cos(ang) * 0.55, 3.45, math.sin(ang) * 0.55), (math.sin(ang) * 30, 0, -math.cos(ang) * 30))
            a.add("E", (0.42, 0.22, 0.42), (0, 0, 0), (0, 0, 0), RAINBOW[k % 6] if k % 2 else (255, 120, 190))
            a.add("S", (0.16,) * 3, (0, 0.1, 0), (0, 0, 0), (255, 250, 200))
            a.pop()
        a.add("S", (0.4,) * 3, (0, 3.68, 0), (0, 0, 0), (255, 90, 160))
        for (x, y) in ((0.5, 0.8), (-0.55, 1.2), (0.6, 2.4), (-0.3, 2.7)):
            a.add("B", (0.04, 0.04, 0.2), (x, y, -0.72), (0, 0, 0), (255, 250, 220))
        face(a, 2.25, -0.76, 0.3, 0.33)
    elif i == 10:  # Тыквик: ribbed pumpkin
        PK, PK_D, PK_L = (255, 140, 30), (220, 100, 20), (255, 175, 70)
        for k in range(8):
            ang = math.radians(k * 45)
            a.add("E", (1.3, 2.0, 1.3), (math.sin(ang) * 0.75, 1.0, math.cos(ang) * 0.75), (0, k * 45, 0), PK if k % 2 == 0 else PK_L)
        a.add("E", (2.2, 2.0, 2.2), (0, 1.0, 0), (0, 0, 0), PK_D, "SmoothPlastic", 0, "Core")
        a.add("C", (0.65, 0.4, 0.4), (0.05, 2.15, 0), (0, 0, 80), (110, 75, 40), "Wood")
        a.add("C", (0.3, 0.42, 0.42), (0.16, 2.48, 0), (0, 0, 40), (110, 75, 40), "Wood")
        leaf(a, (0.15, 2.05, 0.1), (20, 0, -60), (0.8, 0.9, 0.12), LEAF)
        a.push((-0.3, 2.1, 0.2), (0, 0, 0))
        for k in range(5):
            a.add("C", (0.1, 0.35, 0.35), (-0.15 - k * 0.12, 0.08 + k * 0.03, 0), (0, k * 70, 90), LEAF_D)
        a.pop()
        face(a, 1.15, -1.5, 0.42, 0.4)
    elif i == 11:  # Арбузный мишка: striped green bear with a red belly
        GR, GR_D, RED = (95, 190, 80), (40, 120, 45), (255, 80, 95)
        a.add("E", (2.0, 1.9, 1.8), (0, 1.0, 0.05), (0, 0, 0), GR)
        a.add("E", (1.3, 1.3, 0.4), (0, 0.95, -0.72), (0, 0, 0), (250, 250, 230))
        a.add("E", (1.15, 1.15, 0.4), (0, 0.95, -0.8), (0, 0, 0), RED)
        for (x, y) in ((-0.25, 1.2), (0.2, 1.25), (0, 0.85), (-0.3, 0.75), (0.32, 0.8)):
            a.add("E", (0.1, 0.17, 0.06), (x, y, -0.99), (0, 0, 0), INK)
        a.add("E", (1.85, 1.65, 1.7), (0, 2.3, -0.05), (0, 0, 0), GR, "SmoothPlastic", 0, "Core")
        for k in range(6):
            if k not in (2, 3, 4):
                a.push((0, 2.3, -0.05), (0, k * 60, 0))
                a.add("E", (0.22, 1.66, 1.0), (0, 0, 0.62), (0, 0, 0), GR_D)
                a.pop()
            a.push((0, 1.0, 0.05), (0, k * 60 + 30, 0))
            if k not in (2, 3):
                a.add("E", (0.22, 1.8, 1.0), (0, 0, 0.66), (0, 0, 0), GR_D)
            a.pop()
        for sd in (-1, 1):
            a.add("S", (0.65,) * 3, (sd * 0.68, 3.05, 0), (0, 0, 0), GR)
            a.add("S", (0.38,) * 3, (sd * 0.68, 3.05, -0.17), (0, 0, 0), RED)
            a.add("E", (0.55, 0.9, 0.55), (sd * 1.0, 1.2, -0.2), (0, 0, sd * 30), GR)
        a.add("E", (0.85, 0.6, 0.5), (0, 2.05, -0.8), (0, 0, 0), (200, 240, 170))
        a.add("E", (0.3, 0.22, 0.15), (0, 2.2, -1.03), (0, 0, 0), INK, "SmoothPlastic", 0, "Eye")
        face(a, 2.55, -0.83, 0.38, 0.3, blush=True, mouth=None)
        for sd in (-1, 1):
            a.add("B", (0.2, 0.06, 0.06), (sd * 0.08, 1.95, -1.04), (0, 0, sd * 25), INK, "SmoothPlastic", 0, "Eye")
        feet(a, GR_D, 0.55, -0.45, 0.65)
    elif i == 12:  # Подсолнух-цыплёнок: chick inside a petal ring
        Y, Y_D, OR = (255, 225, 60), (240, 185, 30), (255, 140, 30)
        for k in range(14):
            a.push((0, 1.8, 0.35), (0, 0, k * 360 / 14))
            a.add("E", (0.6, 1.0, 0.16), (0, 1.25, 0), (0, 0, 0), (255, 200, 40) if k % 2 else (255, 170, 30))
            a.pop()
        a.add("C", (0.2, 2.3, 2.3), (0, 1.8, 0.45), (0, 90, 0), (130, 80, 35))
        a.add("S", (2.1,) * 3, (0, 1.6, 0), (0, 0, 0), Y, "SmoothPlastic", 0, "Core")
        a.add("E", (1.4, 1.0, 0.6), (0, 1.0, -0.7), (0, 0, 0), (255, 245, 170))
        a.push((0, 1.45, -1.04), (0, 0, 0))
        a.add("W", (0.5, 0.18, 0.32), (0, 0.09, -0.1), (0, 180, 0), OR)
        a.add("W", (0.5, 0.18, 0.32), (0, -0.09, -0.1), (180, 0, 0), lerp(OR, BLACK, 0.15))
        a.pop()
        for sd in (-1, 1):
            a.add("E", (0.3, 0.75, 0.6), (sd * 1.05, 1.45, 0), (0, 0, sd * 25), Y_D)
            a.push((sd * 0.35, 0.15, -0.2), (0, sd * 15, 0))
            for k in (-1, 0, 1):
                a.add("E", (0.12, 0.1, 0.45), (k * 0.14, 0, -0.18), (0, k * 30, 0), OR)
            a.pop()
            vcyl(a, 0.12, 0.6, (sd * 0.35, 0.4, -0.1), OR)
        for k in range(3):
            a.add("E", (0.2, 0.5, 0.12), (0.05 * (k - 1), 2.72, -0.1), (0, 0, (k - 1) * 30), Y_D)
        face(a, 1.82, -1.0, 0.36, 0.34, mouth=None)
    elif i == 13:  # Лунный кролик: glowing lilac bunny with a crescent
        BODY, INNER, MOON = (220, 215, 255), (190, 160, 255), (255, 240, 150)
        a.add("E", (1.8, 1.6, 1.7), (0, 0.85, 0.1), (0, 0, 0), BODY)
        a.add("E", (1.8, 1.6, 1.6), (0, 2.0, -0.1), (0, 0, 0), BODY, "SmoothPlastic", 0, "Core")
        a.add("E", (1.0, 0.8, 0.3), (0, 0.85, -0.7), (0, 0, 0), WHITE)
        bunny_ears(a, 2.6, BODY, INNER, h=1.45, tilt=18)
        a.add("S", (0.7,) * 3, (0, 0.8, 0.95), (0, 0, 0), INNER, "Neon")
        feet(a, BODY, 0.45, -0.45, 0.6)
        for k in range(9):  # crescent on the forehead
            ang = math.radians(-70 + k * 17.5)
            sz = 0.22 * (1 - abs(k - 4) / 6)
            a.add("S", (sz + 0.06,) * 3, (math.sin(ang) * 0.28 - 0.06, 2.62 + math.cos(ang) * 0.28, -0.88), (0, 0, 0), MOON, "Neon")
        for k in range(5):  # star sparkles around
            ang = math.radians(k * 72 + 20)
            a.add("B", (0.14, 0.14, 0.14), (math.cos(ang) * 1.35, 1.2 + k * 0.35, math.sin(ang) * 1.1), (45, 0, 45), MOON, "Neon")
        face(a, 1.98, -0.9, 0.36, 0.36, mouth="cat")
    elif i == 14:  # Хрустальный дракончик: glass dragon with crystals and wings
        GL, GL_D, CR = (120, 220, 255), (60, 150, 230), (200, 245, 255)
        a.add("E", (1.8, 1.8, 2.2), (0, 1.15, 0.3), (0, 0, 0), GL, "Glass", 0.25)
        a.add("E", (1.2, 1.2, 1.4), (0, 1.15, 0.3), (0, 0, 0), CR, "Neon", 0.2, "Core")
        a.add("E", (1.2, 1.3, 0.5), (0, 1.0, -0.65), (0, 0, 0), (215, 245, 255), "SmoothPlastic", 0)
        a.add("E", (1.7, 1.5, 1.6), (0, 2.45, -0.45), (0, 0, 0), GL, "Glass", 0.2)
        a.add("E", (1.0, 0.7, 0.8), (0, 2.2, -1.15), (0, 0, 0), GL, "Glass", 0.15)
        for sd in (-1, 1):
            a.add("S", (0.12,) * 3, (sd * 0.2, 2.35, -1.53), (0, 0, 0), GL_D, "SmoothPlastic", 0, "Eye")
            spike(a, (sd * 0.45, 3.05, -0.2), (-25, 0, -sd * 25), 0.75, 0.24, CR, "Neon", 0.1)
            a.push((sd * 0.75, 1.75, 0.6), (10, sd * 20, -sd * 40))
            a.add("W", (0.08, 1.6, 1.6), (0, 0.8, 0), (0, 0, 0), GL, "Glass", 0.3)
            a.add("B", (0.12, 1.7, 0.12), (0, 0.85, 0.75), (0, 0, 0), GL_D, "Glass", 0.1)
            a.pop()
            a.add("E", (0.5, 0.7, 0.6), (sd * 0.6, 0.3, -0.1), (0, 0, 0), GL_D, "Glass", 0.15)
        for k in range(4):  # crystal spine
            spike(a, (0, 2.0 - k * 0.38, 0.95 + k * 0.22), (-30 - k * 15, 0, 0), 0.6 - k * 0.08, 0.26, CR, "Neon", 0.1)
        a.push((0, 0.5, 1.3), (75, 0, 0))
        for k in range(4):
            a.add("E", (0.55 - k * 0.1, 0.6, 0.55 - k * 0.1), (0, k * 0.45, 0), (0, 0, 0), GL, "Glass", 0.2)
        spike(a, (0, 1.75, 0), (0, 0, 0), 0.6, 0.3, CR, "Neon", 0.1)
        a.pop()
        face(a, 2.5, -1.22, 0.36, 0.34, blush=True, mouth="smile", eye=(30, 60, 110))
    elif i == 15:  # Звёздный единорог: white pony, rainbow mane, gold horn
        WH, HOOF, GOLD = (252, 250, 255), (200, 170, 255), (255, 210, 60)
        a.add("E", (1.6, 1.5, 2.5), (0, 1.75, 0.3), (0, 0, 0), WH, "SmoothPlastic", 0, "Core")
        for sx in (-0.48, 0.48):
            for sz in (-0.5, 1.1):
                vcyl(a, 0.45, 1.2, (sx, 0.75, sz), WH)
                vcyl(a, 0.5, 0.3, (sx, 0.15, sz), HOOF)
        a.push((0, 2.3, -0.75), (-30, 0, 0))
        a.add("E", (0.9, 1.4, 0.9), (0, 0.4, 0), (0, 0, 0), WH)
        a.pop()
        a.add("E", (1.3, 1.25, 1.5), (0, 3.15, -1.2), (0, 0, 0), WH)
        a.add("E", (0.9, 0.75, 0.8), (0, 2.85, -1.85), (0, 0, 0), (255, 230, 240))
        for sd in (-1, 1):
            a.add("E", (0.1, 0.16, 0.06), (sd * 0.16, 2.92, -2.22), (0, 0, 0), (200, 120, 150), "SmoothPlastic", 0, "Eye")
            a.add("W", (0.15, 0.5, 0.3), (sd * 0.4, 3.85, -1.05), (0, 0, 0), WH)
        a.push((0, 3.75, -1.55), (-25, 0, 0))
        for k in range(5):
            vcyl(a, 0.36 - k * 0.07, 0.2, (0, k * 0.17, 0), GOLD if k % 2 == 0 else (255, 245, 180), "Neon" if k == 4 else "Foil")
        a.add("S", (0.1,) * 3, (0, 0.88, 0), (0, 0, 0), (255, 250, 220), "Neon")
        a.pop()
        for k in range(6):  # rainbow mane down the neck
            a.add("S", (0.48,) * 3, (0.05, 3.7 - k * 0.32, -0.85 + k * 0.22), (0, 0, 0), RAINBOW[k], "SmoothPlastic")
            a.add("S", (0.38,) * 3, (0.32, 3.5 - k * 0.32, -0.7 + k * 0.22), (0, 0, 0), RAINBOW[(k + 1) % 6], "SmoothPlastic")
        a.push((0, 1.95, 1.5), (40, 0, 0))
        for k in range(6):
            a.add("E", (0.4, 0.4, 0.6), (math.sin(k) * 0.08, -k * 0.28, k * 0.14), (0, 0, 0), RAINBOW[k], "SmoothPlastic")
        a.pop()
        a.push((0.82, 1.9, 0.6), (0, 90, 0))
        for k in range(5):  # star on the hip
            a.push((0, 0, 0), (0, 0, k * 72))
            a.add("W", (0.04, 0.24, 0.18), (0, 0.2, 0), (90, 0, 0), GOLD, "Neon")
            a.pop()
        a.pop()
        face(a, 3.25, -1.73, 0.33, 0.32, mouth=None, tilt=10)
        for sd in (-1, 1):
            a.add("B", (0.28, 0.06, 0.06), (sd * 0.1, 2.62, -2.05), (0, 0, sd * 25), INK, "SmoothPlastic", 0, "Eye")
    return a.parts


CREATURE_FX = {6: "glow", 13: "glow", 14: "glow", 15: "glow"}


# ---------- seed packets ----------
SEED_COLORS = [(110, 200, 80), (170, 110, 70), (80, 180, 110), (255, 150, 40), (110, 90, 220)]


def emblem(a, i):
    """Little picture on the front of the packet (front plane z = -0.2)."""
    z = -0.26
    if i == 1:  # carrot
        a.push((0, 1.65, z), (0, 0, 20))
        a.add("E", (0.36, 0.95, 0.12), (0, 0, 0), (0, 0, 0), (255, 140, 35))
        for k in (-1, 0, 1):
            a.add("E", (0.14, 0.42, 0.1), (k * 0.1, 0.6, 0), (0, 0, k * 25), LEAF)
        a.pop()
    elif i == 2:  # mushroom
        a.add("E", (0.3, 0.45, 0.12), (0, 1.45, z), (0, 0, 0), (250, 235, 210))
        a.add("E", (0.95, 0.5, 0.14), (0, 1.78, z - 0.02), (0, 0, 0), (220, 50, 50))
        for x in (-0.22, 0.18):
            a.add("S", (0.12,) * 3, (x, 1.85, z - 0.08), (0, 0, 0), WHITE)
    elif i == 3:  # cactus
        a.add("E", (0.36, 0.95, 0.12), (0, 1.62, z), (0, 0, 0), (80, 180, 80))
        a.add("E", (0.2, 0.45, 0.1), (0.28, 1.72, z), (0, 0, -20), (80, 180, 80))
        a.add("S", (0.18,) * 3, (0, 2.1, z - 0.05), (0, 0, 0), (255, 110, 170))
    elif i == 4:  # pumpkin
        for x in (-0.22, 0, 0.22):
            a.add("E", (0.42, 0.62, 0.12), (x, 1.6, z - (0.02 if x == 0 else 0)), (0, 0, 0), (255, 150, 30) if x else (255, 175, 60))
        a.add("B", (0.08, 0.2, 0.08), (0, 1.98, z), (0, 0, 0), (110, 75, 40))
    elif i == 5:  # crescent moon and stars
        for k in range(9):
            ang = math.radians(-80 + k * 20)
            s = 0.2 * (1 - abs(k - 4) / 6) + 0.05
            a.add("S", (s,) * 3, (math.sin(ang) * 0.35 - 0.05, 1.65 + math.cos(ang) * 0.35, z), (0, 0, 0), (255, 240, 150), "Neon")
        for (x, y) in ((0.3, 1.95), (0.35, 1.4)):
            a.add("B", (0.1, 0.1, 0.06), (x, y, z), (0, 0, 45), (255, 255, 220), "Neon")


def seed(i):
    a = Art()
    c = SEED_COLORS[i - 1]
    paper = lerp(c, WHITE, 0.15)
    a.add("B", (1.6, 2.2, 0.4), (0, 1.15, 0), (0, 0, 0), paper, "SmoothPlastic", 0, "Core")
    a.add("B", (1.62, 0.25, 0.42), (0, 0.15, 0), (0, 0, 0), lerp(c, BLACK, 0.25))
    # crimped top
    for k in range(6):
        a.add("B", (0.27, 0.38, 0.3), (-0.67 + k * 0.27, 2.42, 0), (0, 0, (k % 2) * 8 - 4), lerp(c, WHITE, 0.35 if k % 2 else 0.2))
    # white label panel and picture
    a.add("B", (1.2, 1.15, 0.05), (0, 1.62, -0.21), (0, 0, 0), (255, 252, 240))
    a.add("C", (0.05, 0.95, 0.95), (0, 1.65, -0.23), (0, 90, 0), lerp(c, WHITE, 0.55))
    emblem(a, i)
    a.add("B", (1.2, 0.3, 0.05), (0, 0.72, -0.21), (0, 0, 0), lerp(c, BLACK, 0.35))
    for k in range(3):  # spilled seeds
        a.add("E", (0.2, 0.1, 0.13), (0.55 + k * 0.18, 0.05, -0.5 - (k % 2) * 0.15), (0, k * 40, 0), (240, 220, 160) if i != 5 else (255, 240, 150), "SmoothPlastic" if i != 5 else "Neon")
    return a.parts


# ---------- traps ----------
def trap(i):
    a = Art()
    if i == 1:  # banana peel
        Y, Y_D, IN = (255, 225, 60), (230, 185, 30), (255, 248, 200)
        a.add("E", (0.55, 0.55, 0.55), (0, 0.3, 0), (0, 0, 0), Y, "SmoothPlastic", 0, "Core")
        a.add("B", (0.15, 0.35, 0.15), (0, 0.65, 0), (0, 0, 10), (120, 85, 40))
        for k in range(4):
            a.push((0, 0.2, 0), (0, k * 90 + 20, 0))
            a.add("E", (0.55, 0.16, 1.4), (0, 0.02, 0.75), (8, 0, 0), Y)
            a.add("E", (0.42, 0.1, 1.2), (0, 0.08, 0.72), (8, 0, 0), IN)
            a.add("S", (0.15,) * 3, (0, 0.0, 1.42), (0, 0, 0), (110, 80, 40))
            a.pop()
    elif i == 2:  # bear trap
        M, M_D, M_L = (150, 155, 165), (95, 98, 110), (210, 215, 225)
        a.add("C", (0.18, 2.4, 2.4), (0, 0.09, 0), (0, 0, 90), M_D, "Metal")
        a.add("C", (0.24, 0.6, 0.6), (0, 0.2, 0), (0, 0, 90), (220, 180, 60), "Metal", 0, "Core")
        for sd in (-1, 1):
            a.push((0, 0.25, 0), (sd * 35, 0, 0))
            for k in range(9):
                ang = math.radians(k * 22.5 - 90)
                x, z = math.sin(ang) * 1.05, math.cos(ang) * 1.05 * sd
                a.add("B", (0.32, 0.12, 0.14), (x, 0, z), (0, math.degrees(ang) + 90, 0), M, "Metal")
                spike(a, (x * 0.92, 0.04, z * 0.92), (0, 0, 0), 0.3, 0.14, M_L, "Metal")
            a.pop()
        a.add("B", (2.6, 0.14, 0.2), (0, 0.15, 0), (0, 0, 0), M_D, "Metal")
        for sd in (-1, 1):
            a.add("C", (0.3, 0.38, 0.38), (sd * 1.3, 0.18, 0), (0, 0, 0), M, "Metal")
        a.add("B", (0.08, 0.08, 1.4), (0, 0.06, 1.6), (0, 20, 0), (90, 90, 95), "Metal")
    elif i == 3:  # alarm siren on a pole
        POLE, RED = (70, 72, 85), (255, 40, 40)
        vcyl(a, 1.2, 0.3, (0, 0.15, 0), POLE, "Metal")
        vcyl(a, 0.25, 3.6, (0, 1.9, 0), POLE, "Metal")
        vcyl(a, 0.9, 0.3, (0, 3.75, 0), (230, 230, 235), "Metal")
        a.add("E", (0.85, 1.0, 0.85), (0, 4.15, 0), (0, 0, 0), RED, "Neon", 0.15, "Core")
        a.add("S", (0.3,) * 3, (0, 4.72, 0), (0, 0, 0), (255, 230, 230), "Neon")
        a.push((0.25, 3.2, 0), (0, 0, -15))
        a.add("C", (0.7, 0.4, 0.4), (0.35, 0, 0), (0, 0, 0), (220, 220, 225), "Metal")
        a.add("C", (0.2, 0.8, 0.8), (0.75, 0, 0), (0, 0, 0), (200, 200, 205), "Metal")
        a.pop()
        a.add("B", (0.8, 0.5, 0.12), (0, 1.6, -0.18), (0, 0, 0), (255, 210, 40))
        for k in range(3):
            a.add("B", (0.14, 0.4, 0.04), (-0.25 + k * 0.25, 1.6, -0.25), (0, 0, 30), INK)
    elif i == 4:  # guard dog (front -Z)
        FUR, FUR_D, BELLY, COLLAR = (190, 130, 80), (140, 90, 55), (245, 225, 195), (230, 40, 50)
        a.add("E", (1.5, 1.45, 2.4), (0, 1.5, 0.3), (0, 0, 0), FUR, "SmoothPlastic", 0, "Core")
        a.add("E", (1.1, 0.9, 1.8), (0, 1.25, 0.2), (0, 0, 0), BELLY)
        for sx in (-0.45, 0.45):
            for sz in (-0.45, 1.1):
                vcyl(a, 0.42, 1.0, (sx, 0.55, sz), FUR, "SmoothPlastic", 0, "Leg")
                a.add("E", (0.5, 0.25, 0.62), (sx, 0.1, sz - 0.08), (0, 0, 0), BELLY)
        a.add("E", (1.4, 1.3, 1.3), (0, 2.55, -0.85), (0, 0, 0), FUR, "SmoothPlastic", 0, "Head")
        a.add("E", (0.8, 0.6, 0.8), (0, 2.3, -1.45), (0, 0, 0), BELLY)
        a.add("E", (0.36, 0.28, 0.2), (0, 2.5, -1.85), (0, 0, 0), INK, "SmoothPlastic", 0, "Eye")
        a.add("E", (0.3, 0.12, 0.3), (0, 2.08, -1.6), (0, 0, 0), (255, 120, 140), "SmoothPlastic", 0, "Eye")
        for sd in (-1, 1):
            a.add("E", (0.42, 1.0, 0.25), (sd * 0.72, 2.55, -0.75), (0, 0, sd * 20), FUR_D)
            a.add("E", (0.16, 0.22, 0.08), (sd * 0.28, 2.78, -1.48), (0, 0, 0), INK, "SmoothPlastic", 0, "Eye")
            a.add("S", (0.07,) * 3, (sd * 0.28 - 0.04, 2.83, -1.53), (0, 0, 0), WHITE, "Neon", 0, "Eye")
            a.add("B", (0.32, 0.07, 0.07), (sd * 0.28, 3.0, -1.47), (0, 0, sd * 18), INK, "SmoothPlastic", 0, "Eye")
        a.add("C", (0.25, 1.15, 1.15), (0, 2.05, -0.65), (0, 0, 90), COLLAR, "SmoothPlastic", 0, "Collar")
        a.add("S", (0.3,) * 3, (0, 1.8, -1.2), (0, 0, 0), (255, 210, 50), "Foil")
        for k in range(3):
            a.add("B", (0.12, 0.12, 0.12), (math.cos(k * 2.1) * 0.58, 2.1, -0.65 + math.sin(k * 2.1) * 0.58), (0, 0, 0), (200, 200, 210), "Metal")
        a.push((0, 1.95, 1.45), (50, 0, 0))
        a.add("E", (0.3, 0.9, 0.3), (0, 0.4, 0), (0, 0, 0), FUR_D, "SmoothPlastic", 0, "Tail")
        a.pop()
        a.add("E", (0.9, 0.8, 0.1), (0.3, 1.8, 0.4), (0, 90, 0), FUR_D)
    return a.parts


# ---------- frying pan ----------
def pan():
    a = Art()
    a.add("B", (0.4, 0.4, 2.0), (0, 0, 0), (0, 0, 0), (60, 40, 35), "Wood", 0, "Handle")
    for z in (0.6, 0.0, -0.6):
        a.add("C", (0.18, 0.46, 0.46), (0, 0, z), (0, 90, 0), (40, 28, 25), "Wood")
    a.add("C", (0.3, 0.5, 0.5), (0, 0, 1.0), (0, 90, 0), (190, 190, 200), "Metal")
    a.add("B", (0.3, 0.3, 1.0), (0, 0, -1.4), (0, 0, 0), (55, 55, 65), "Metal")
    a.add("C", (0.32, 3.0, 3.0), (0, 0, -3.3), (0, 0, 0), (45, 45, 55), "Metal", 0, "Core")
    a.add("C", (0.36, 2.6, 2.6), (0, 0, -3.3), (0, 0, 0), (75, 75, 88), "Metal")
    a.add("C", (0.4, 2.2, 2.2), (0, 0, -3.3), (0, 0, 0), (30, 30, 38), "Metal")
    a.add("E", (0.06, 0.4, 1.2), (0.2, 0.5, -2.9), (0, 0, 0), (230, 230, 240), "Neon", 0.4)
    # a fried egg in the pan, for fun
    a.add("E", (0.08, 1.2, 1.3), (-0.22, 0, -3.35), (0, 0, 0), (255, 252, 245))
    a.add("E", (0.2, 0.5, 0.5), (-0.28, 0.1, -3.4), (0, 0, 0), (255, 190, 30))
    return a.parts


def build():
    creatures = [{"parts": creature(i), "fx": CREATURE_FX.get(i)} for i in range(1, 16)]
    seeds = [{"parts": seed(i)} for i in range(1, 6)]
    traps = [{"parts": trap(i), "fx": "glow" if i == 3 else None} for i in range(1, 5)]
    return {"creatures": creatures, "seeds": seeds, "traps": traps, "pan": [{"parts": pan()}]}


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
            "ART.creatures = {\n" + lua_list(art["creatures"]) + "\n}\n"
            "ART.seeds = {\n" + lua_list(art["seeds"]) + "\n}\n"
            "ART.traps = {\n" + lua_list(art["traps"]) + "\n}\n"
            "ART.pan = {\n" + lua_list(art["pan"]) + "\n}\n"
            "-- ART_END")


if __name__ == "__main__":
    art = build()
    n = sum(len(x["parts"]) for k in art for x in art[k])
    if os.path.exists(SERVER):
        src = open(SERVER, encoding="utf-8").read()
        pat = re.compile(r"-- ART_BEGIN.*?-- ART_END", re.S)
        if not pat.search(src):
            sys.exit("no ART markers in NightThief.server.lua")
        src = pat.sub(lambda m: to_lua(art), src)
        open(SERVER, "w", encoding="utf-8").write(src)
    print("art written:", n, "parts")
    if len(sys.argv) > 1:
        json.dump(art, open(sys.argv[1], "w"), ensure_ascii=False)
