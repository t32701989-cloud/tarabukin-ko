"""Item models for «Яйцелом»: 12 weapons, 10 ropes and 8 baits.

Every model is a list of parts in its own local frame. The script writes this
data into EggGame.server.lua, between the lines «-- ITEM_ART_BEGIN» and
«-- ITEM_ART_END». You can also write it to a JSON file, which the 3D preview
uses to draw the same models.

    python3 tools/item_art.py              # update only the server script
    python3 tools/item_art.py art.json     # also write the JSON

Part format: {shape, sx,sy,sz, x,y,z, rx,ry,rz (degrees, CFrame.Angles order), r,g,b, material, transparency, name}
Shapes:
    B — block
    S — ball
    C — cylinder (axis X)
    W — WedgePart (high back +Z, low front -Z)
    E — ellipsoid (Part plus a SpecialMesh Sphere)

Weapon: the handle is the first part, at the origin, size 0.36×0.36×1.7.
The blade points to -Z and lies flat in the XZ plane.
Rope: the first part is an invisible handle at the top of the coil. The coil
turns around the X axis.
Bait: the first part is an invisible handle. The food stands on y=0, with its
front facing +Z.
"""
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SERVER = os.path.join(HERE, "..", "EggGame.server.lua")


# ---------- matrices ----------
def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def rot_xyz(rx, ry, rz):
    """CFrame.Angles(rx, ry, rz) = Rx * Ry * Rz (degrees)."""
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
RAINBOW = [(255, 70, 70), (255, 160, 40), (255, 230, 60), (80, 230, 100), (60, 170, 255), (150, 90, 255)]


def tri(a, z0, w, L, th, color, mat, x0=0.0, y0=0.0, tr=0, name=None):
    """Triangle tip in the XZ plane: base at z0, width w; the point is L further along -Z."""
    a.add("W", (th, w / 2, L), (x0 + w / 4, y0, z0 - L / 2), (0, 0, -90), color, mat, tr, name)
    a.add("W", (th, w / 2, L), (x0 - w / 4, y0, z0 - L / 2), (0, 0, 90), color, mat, tr)


def handle(a, color, mat):
    a.add("B", (0.36, 0.36, 1.7), (0, 0, 0), (0, 0, 0), color, mat, 0, "Handle")


def wraps(a, color, mat="Fabric", zs=(0.5, 0.05, -0.4), d=0.44, h=0.18):
    for z in zs:
        a.add("B", (d, d, h), (0, 0, z), (0, 0, 0), color, mat)


def cross_wraps(a, color, mat="Fabric"):
    for k, z in enumerate((0.55, 0.2, -0.15, -0.5)):
        a.add("B", (0.42, 0.42, 0.12), (0, 0, z), (0, 0, 0), color, mat)
        a.add("B", (0.2, 0.43, 0.2), (0, 0, z + 0.17), (0, 45, 0), lerp(color, WHITE, 0.35), mat)


# ---------- weapons ----------
def weapon(i):
    a = Art()
    if i == 1:  # wooden sword: plank blade with a rounded tip, cloth grip, nails
        WOOD, WOOD_D, WOOD_L = (150, 100, 58), (110, 70, 40), (205, 160, 100)
        handle(a, WOOD_D, "Wood")
        wraps(a, (235, 225, 200), "Fabric", (0.55, 0.2, -0.15, -0.5), 0.42, 0.16)
        a.add("B", (0.55, 0.55, 0.42), (0, 0, 1.02), (0, 0, 0), WOOD, "Wood")
        a.add("B", (1.9, 0.44, 0.46), (0, 0, -1.0), (0, 0, 0), WOOD, "WoodPlanks")
        for x in (-0.68, 0.68):
            for y in (-0.23, 0.23):
                a.add("S", (0.15, 0.15, 0.15), (x, y, -1.0), (0, 0, 0), (70, 70, 75), "Metal")
        a.add("B", (0.82, 0.26, 3.9), (0, 0, -3.15), (0, 0, 0), WOOD_L, "Wood", 0, "Blade")
        a.add("C", (0.26, 0.82, 0.82), (0, 0, -5.1), (0, 0, 90), WOOD_L, "Wood")
        a.add("B", (0.06, 0.28, 3.7), (0, 0, -3.15), (0, 0, 0), lerp(WOOD_L, BLACK, 0.3), "Wood")
        a.add("B", (0.12, 0.28, 0.5), (0.2, 0, -2.2), (0, 30, 0), lerp(WOOD_L, BLACK, 0.25), "Wood")
        a.add("S", (0.13, 0.13, 0.13), (-0.22, 0.12, -1.7), (0, 0, 0), (70, 70, 75), "Metal")
        a.add("S", (0.13, 0.13, 0.13), (-0.22, -0.12, -1.7), (0, 0, 0), (70, 70, 75), "Metal")
    elif i == 2:  # stone sword: thick blade with jagged rocky edges
        ST, ST_D, ST_L = (140, 142, 152), (100, 102, 112), (178, 180, 190)
        handle(a, (95, 62, 38), "Wood")
        wraps(a, (90, 60, 40), "Leather")
        a.add("S", (0.66, 0.66, 0.66), (0, 0, 1.08), (0, 0, 0), ST_D, "Slate")
        a.add("B", (2.1, 0.6, 0.62), (0, 0, -1.0), (0, 0, 0), ST_D, "Slate")
        for x in (-1.12, 1.12):
            a.add("B", (0.62, 0.62, 0.62), (x, 0, -1.0), (20, 35, 15), ST, "Slate")
        a.add("B", (0.95, 0.34, 3.8), (0, 0, -3.1), (0, 0, 0), ST, "Slate", 0, "Blade")
        for k, z in enumerate((-1.7, -2.55, -3.4, -4.25)):
            for sd in (-1, 1):
                a.add("B", (0.44, 0.34, 0.44), (sd * 0.47, 0, z + sd * 0.2), (0, 45, 0), ST_L if (k % 2 == 0) == (sd > 0) else ST_D, "Slate")
        tri(a, -5.0, 0.95, 1.0, 0.34, ST_L, "Slate")
        a.add("B", (0.05, 0.36, 0.7), (0.12, 0, -2.4), (0, 28, 0), (60, 60, 68), "Slate")
        a.add("B", (0.05, 0.36, 0.5), (-0.1, 0, -3.7), (0, -35, 0), (60, 60, 68), "Slate")
    elif i == 3:  # copper sword: the classic straight sword
        CU, CU_D, CU_L = (215, 125, 70), (165, 85, 45), (245, 175, 120)
        handle(a, (85, 52, 32), "Wood")
        wraps(a, (120, 70, 40), "Leather")
        a.add("S", (0.6, 0.6, 0.6), (0, 0, 1.05), (0, 0, 0), CU_D, "Metal")
        a.add("B", (2.2, 0.38, 0.44), (0, 0, -1.0), (0, 0, 0), CU_D, "Metal")
        for x in (-1.15, 1.15):
            a.add("S", (0.52, 0.52, 0.52), (x, 0, -1.0), (0, 0, 0), CU, "Metal")
        a.add("B", (0.74, 0.2, 4.1), (0, 0, -3.25), (0, 0, 0), CU, "Metal", 0, "Blade")
        for x in (-0.37, 0.37):
            a.add("B", (0.12, 0.22, 4.0), (x, 0, -3.2), (0, 0, 0), CU_L, "Metal")
        a.add("B", (0.14, 0.24, 3.0), (0, 0, -2.85), (0, 0, 0), CU_D, "Metal")
        tri(a, -5.3, 0.98, 1.0, 0.2, CU_L, "Metal")
        for x in (-0.45, 0.45):
            a.add("S", (0.16, 0.16, 0.16), (x, 0.2, -1.0), (0, 0, 0), (255, 220, 150), "Metal")
    elif i == 4:  # iron broadsword: wide blade, swept-forward guard, diamond pommel
        FE, FE_D, FE_L = (205, 210, 222), (130, 135, 150), (240, 245, 255)
        handle(a, (55, 45, 45), "Leather")
        cross_wraps(a, (70, 55, 50), "Leather")
        a.add("B", (0.5, 0.5, 0.5), (0, 0, 1.08), (0, 45, 0), FE_D, "Metal")
        a.add("B", (0.62, 0.5, 0.62), (0, 0, -1.0), (0, 0, 0), FE_D, "Metal")
        for sd in (-1, 1):
            a.add("B", (1.3, 0.38, 0.4), (sd * 0.85, 0, -1.12), (0, sd * 15, 0), FE_D, "Metal")
            a.add("B", (0.42, 0.42, 0.42), (sd * 1.5, 0, -1.3), (0, 45, 0), FE, "Metal")
        a.add("B", (1.0, 0.22, 4.3), (0, 0, -3.35), (0, 0, 0), FE, "Metal", 0, "Blade")
        for x in (-0.48, 0.48):
            a.add("B", (0.18, 0.24, 4.2), (x, 0, -3.3), (0, 0, 0), FE_L, "Metal")
        a.add("B", (0.16, 0.25, 3.4), (0, 0, -2.95), (0, 0, 0), FE_D, "Metal")
        a.add("B", (0.84, 0.27, 0.36), (0, 0, -1.42), (0, 0, 0), FE_D, "Metal")
        tri(a, -5.5, 1.14, 1.2, 0.22, FE_L, "Metal")
    elif i == 5:  # golden royal sword: gold wings, rubies, velvet grip
        AU, AU_D, AU_L, RUBY = (255, 200, 40), (215, 150, 20), (255, 236, 150), (255, 40, 70)
        handle(a, (170, 30, 45), "Fabric")
        wraps(a, AU, "Foil", (0.55, 0.05, -0.45), 0.42, 0.14)
        a.add("C", (0.2, 0.6, 0.6), (0, 0, 0.98), (0, 90, 0), AU_D, "Foil")
        a.add("S", (0.5, 0.5, 0.5), (0, 0, 1.2), (0, 0, 0), RUBY, "Neon")
        a.add("B", (0.72, 0.56, 0.72), (0, 0, -1.0), (0, 45, 0), AU, "Foil")
        for sd in (-1, 1):
            a.add("B", (0.95, 0.38, 0.42), (sd * 0.75, 0, -1.05), (0, sd * 18, 0), AU, "Foil")
            a.add("B", (0.7, 0.32, 0.36), (sd * 1.3, 0, -1.42), (0, sd * 52, 0), AU_D, "Foil")
            a.add("S", (0.42, 0.42, 0.42), (sd * 1.5, 0, -1.78), (0, 0, 0), AU_L, "Foil")
        for y in (-0.29, 0.29):
            a.add("S", (0.4, 0.4, 0.4), (0, y, -1.0), (0, 0, 0), RUBY, "Neon")
        a.add("B", (0.88, 0.22, 4.4), (0, 0, -3.4), (0, 0, 0), AU, "Foil", 0, "Blade")
        for x in (-0.45, 0.45):
            a.add("B", (0.16, 0.24, 4.3), (x, 0, -3.35), (0, 0, 0), AU_L, "Foil")
        a.add("B", (0.12, 0.25, 3.3), (0, 0, -3.05), (0, 0, 0), AU_D, "Foil")
        tri(a, -5.6, 1.06, 1.1, 0.22, AU_L, "Foil")
        for y in (-0.12, 0.12):
            a.add("S", (0.24, 0.24, 0.24), (0, y, -1.65), (0, 0, 0), (70, 170, 255), "Neon")
    elif i in (6, 7):  # emerald and diamond: crystal blades with shards
        if i == 6:
            GEM, CORE, GUARD = (60, 220, 120), (170, 255, 190), (255, 200, 60)
        else:
            GEM, CORE, GUARD = (120, 230, 255), (235, 255, 255), (225, 235, 250)
        gmat = "Foil" if i == 6 else "Metal"
        handle(a, (55, 50, 70), "Metal")
        wraps(a, lerp(GEM, (20, 15, 30), 0.6), "Fabric")
        a.add("B", (0.5, 0.5, 0.5), (0, 0, 1.1), (45, 45, 0), GEM, "Glass", 0.15)
        a.add("B", (1.9, 0.36, 0.4), (0, 0, -1.0), (0, 0, 0), GUARD, gmat)
        a.add("B", (0.55, 0.55, 0.55), (0, 0, -1.0), (0, 45, 0), GUARD, gmat)
        for sd in (-1, 1):
            a.push((sd * 1.05, 0, -1.0), (0, -sd * 70, 0))
            a.add("B", (0.34, 0.34, 0.8), (0, 0, -0.3), (0, 0, 45), GEM, "Glass", 0.15)
            tri(a, -0.7, 0.48, 0.4, 0.34, CORE, "Neon")
            a.pop()
        if i == 6:
            a.add("B", (0.64, 0.64, 4.0), (0, 0, -3.2), (0, 0, 45), GEM, "Glass", 0.15, "Blade")
            a.add("B", (0.2, 0.2, 3.9), (0, 0, -3.2), (0, 0, 45), CORE, "Neon")
            tri(a, -5.2, 0.9, 1.1, 0.3, GEM, "Glass", tr=0.15)
            a.push((0, 0, 0), (0, 0, 90))
            tri(a, -5.2, 0.9, 1.1, 0.3, GEM, "Glass", tr=0.15)
            a.pop()
            shards = ((1, -2.2, 0.9), (-1, -3.0, 1.0), (1, -3.8, 0.8), (-1, -1.7, 0.6))
        else:
            a.add("B", (0.84, 0.26, 4.3), (0, 0, -3.35), (0, 0, 0), GEM, "Glass", 0.15, "Blade")
            for sd in (-1, 1):
                a.add("B", (0.42, 0.2, 4.2), (sd * 0.2, 0.06, -3.3), (0, 0, sd * 16), lerp(GEM, WHITE, 0.45), "Glass", 0.1)
                a.add("B", (0.08, 0.12, 4.2), (sd * 0.45, 0, -3.3), (0, 0, 0), CORE, "Neon")
            tri(a, -5.5, 0.98, 1.4, 0.26, GEM, "Glass", tr=0.15)
            a.add("B", (0.08, 0.3, 3.6), (0, 0, -3.1), (0, 0, 0), CORE, "Neon")
            shards = ((1, -2.0, 1.0), (-1, -2.0, 1.0), (1, -3.6, 0.8), (-1, -3.6, 0.8))
        for sd, z, ln in shards:
            a.push((sd * 0.4, 0, z), (0, -sd * 48, 0))
            a.add("B", (0.26, 0.26, ln), (0, 0, -ln / 2), (0, 0, 45), lerp(GEM, WHITE, 0.25), "Glass", 0.1)
            tri(a, -ln, 0.36, 0.32, 0.22, CORE, "Neon")
            a.pop()
    elif i == 8:  # amethyst katana: curved blade, round guard
        AM, AM_L, AU = (175, 90, 255), (225, 180, 255), (255, 200, 70)
        handle(a, (240, 235, 245), "Fabric")
        for z in (0.6, 0.3, 0.0, -0.3, -0.6):
            a.add("B", (0.4, 0.4, 0.13), (0, 0, z), (0, 0, 45), (70, 30, 110), "Fabric")
        a.add("C", (0.24, 0.48, 0.48), (0, 0, 0.95), (0, 90, 0), AU, "Foil")
        a.add("C", (0.22, 1.35, 1.35), (0, 0, -1.0), (0, 90, 0), (60, 40, 90), "Metal")
        a.add("C", (0.24, 1.0, 1.0), (0, 0, -1.0), (0, 90, 0), AU, "Foil")
        a.add("B", (0.66, 0.28, 0.3), (0, 0, -1.28), (0, 0, 0), AU, "Foil")
        x, z, ang = 0.0, -1.2, 0.0
        seg = 0.6
        for k in range(7):
            ang += 4.5
            r = math.radians(ang)
            cx, cz = x + math.sin(r) * seg / 2, z - math.cos(r) * seg / 2
            a.push((cx, 0, cz), (0, -ang, 0))
            a.add("B", (0.6, 0.18, seg + 0.04), (0, 0, 0), (0, 0, 0), AM, "Glass", 0.1, "Blade" if k == 3 else None)
            a.add("B", (0.12, 0.2, seg + 0.04), (-0.32, 0, 0), (0, 0, 0), AM_L, "Neon")
            a.add("B", (0.08, 0.2, seg + 0.04), (0.27, 0, 0), (0, 0, 0), lerp(AM, BLACK, 0.3), "Glass")
            a.pop()
            x, z = x + math.sin(r) * seg, z - math.cos(r) * seg
        a.push((x, 0, z), (0, -ang - 8, 0))
        a.add("W", (0.18, 0.72, 0.9), (0.02, 0, -0.45), (0, 0, -90), AM_L, "Neon")
        a.pop()
    elif i == 9:  # ruby flamberge: wavy blade, horned guard
        RB, RB_L, AU = (240, 40, 70), (255, 150, 170), (255, 195, 60)
        handle(a, (40, 30, 40), "Metal")
        wraps(a, (150, 20, 40), "Fabric")
        a.add("S", (0.52, 0.52, 0.52), (0, 0, 1.12), (0, 0, 0), RB, "Neon")
        for k in range(4):
            a.add("B", (0.12, 0.12, 0.42), (math.cos(k * math.pi / 2) * 0.24, math.sin(k * math.pi / 2) * 0.24, 1.0), (0, 0, 0), AU, "Foil")
        a.add("B", (0.66, 0.52, 0.66), (0, 0, -1.0), (0, 45, 0), (60, 40, 50), "Metal")
        for sd in (-1, 1):
            a.add("B", (0.8, 0.38, 0.4), (sd * 0.62, 0, -1.0), (0, sd * 8, 0), (60, 40, 50), "Metal")
            a.add("B", (0.6, 0.34, 0.36), (sd * 1.12, 0, -1.25), (0, sd * 45, 0), (60, 40, 50), "Metal")
            a.push((sd * 1.3, 0, -1.45), (0, -sd * 0, 0))
            tri(a, 0, 0.36, 0.6, 0.3, AU, "Foil")
            a.pop()
        a.add("S", (0.36, 0.36, 0.36), (0, 0.22, -1.0), (0, 0, 0), RB, "Neon")
        for k in range(8):
            sd = 1 if k % 2 == 0 else -1
            a.add("B", (0.82, 0.22, 0.6), (sd * 0.08, 0, -1.5 - k * 0.52), (0, sd * 9, 0), RB, "Glass", 0.1, "Blade" if k == 3 else None)
        a.add("B", (0.12, 0.25, 4.0), (0, 0, -3.3), (0, 0, 0), RB_L, "Neon")
        tri(a, -5.42, 0.8, 1.0, 0.22, RB, "Glass", tr=0.1)
    elif i == 10:  # lava blade: black basalt with glowing cracks
        BS, BS_D, LAVA, LAVA_L = (62, 48, 44), (38, 30, 28), (255, 110, 20), (255, 210, 90)
        handle(a, BS_D, "Basalt")
        wraps(a, (90, 40, 25), "Leather")
        a.add("S", (0.6, 0.6, 0.6), (0, 0, 1.1), (0, 0, 0), LAVA, "Neon")
        a.add("B", (2.2, 0.56, 0.6), (0, 0, -1.0), (0, 0, 0), BS, "Basalt")
        for sd in (-1, 1):
            a.add("B", (0.62, 0.62, 0.62), (sd * 1.2, 0.05, -1.05), (25, 40, 10), BS_D, "Basalt")
            a.add("S", (0.28, 0.28, 0.28), (sd * 0.6, 0.27, -1.0), (0, 0, 0), LAVA, "Neon")
        a.add("B", (1.06, 0.3, 4.3), (0, 0, -3.35), (0, 0, 0), BS, "Basalt", 0, "Blade")
        for x in (-0.5, 0.5):
            a.add("B", (0.07, 0.32, 4.1), (x, 0, -3.3), (0, 0, 0), LAVA, "Neon")
        for k, z in enumerate((-1.9, -2.8, -3.7, -4.6)):
            for sd in (-1, 1):
                a.add("B", (0.42, 0.3, 0.42), (sd * 0.56, 0, z + sd * 0.22), (0, 45, 0), BS_D if k % 2 == 0 else BS, "Basalt")
        zig = [(0, -1.5), (0.18, -2.1), (-0.15, -2.8), (0.16, -3.5), (-0.12, -4.2), (0.05, -4.9)]
        for (x1, z1), (x2, z2) in zip(zig, zig[1:]):
            ln = math.hypot(x2 - x1, z2 - z1)
            ang = math.degrees(math.atan2(x2 - x1, -(z2 - z1)))
            a.add("B", (0.1, 0.32, ln + 0.08), ((x1 + x2) / 2, 0, (z1 + z2) / 2), (0, -ang, 0), LAVA_L if z1 < -3 else LAVA, "Neon")
        a.add("B", (0.08, 0.32, 0.5), (0.3, 0, -2.4), (0, -40, 0), LAVA, "Neon")
        a.add("B", (0.08, 0.32, 0.45), (-0.3, 0, -3.9), (0, 40, 0), LAVA, "Neon")
        tri(a, -5.5, 1.06, 1.1, 0.3, BS, "Basalt")
        tri(a, -5.5, 0.4, 0.6, 0.32, LAVA, "Neon")
    elif i == 11:  # cosmic blade: night-sky blade, crescent guard, star pommel
        SKY, EDGE, STAR = (28, 20, 70), (170, 110, 255), (255, 250, 210)
        handle(a, (35, 30, 70), "Metal")
        wraps(a, EDGE, "Neon", (0.5, 0.05, -0.4), 0.4, 0.1)
        for k in range(3):
            a.add("B", (0.72, 0.26, 0.2), (0, 0, 1.15), (0, k * 60, 0), (255, 230, 120), "Neon")
        R = 0.95
        for k in range(7):
            al = -78 + k * 26
            r = math.radians(al)
            a.add("B", (0.48, 0.36, 0.3), (R * math.sin(r), 0, -1.0 - R * (1 - math.cos(r))), (0, al, 0), EDGE if k in (0, 6) else (95, 60, 180), "Foil")
        a.add("S", (0.5, 0.5, 0.5), (0, 0, -1.0), (0, 0, 0), STAR, "Neon")
        a.add("B", (0.9, 0.24, 4.3), (0, 0, -3.35), (0, 0, 0), SKY, "SmoothPlastic", 0, "Blade")
        for x in (-0.46, 0.46):
            a.add("B", (0.12, 0.26, 4.2), (x, 0, -3.3), (0, 0, 0), EDGE, "Neon")
        tri(a, -5.5, 1.04, 1.3, 0.22, EDGE, "Neon")
        tri(a, -5.48, 0.72, 0.9, 0.26, SKY, "SmoothPlastic")
        stars = [(0.18, -1.7, 0.16), (-0.2, -2.3, 0.12), (0.05, -2.9, 0.2), (0.22, -3.5, 0.11), (-0.15, -3.9, 0.15), (0.1, -4.6, 0.13), (-0.25, -4.9, 0.1), (0.0, -1.35, 0.1)]
        for x, z, d in stars:
            for y in (-0.12, 0.12):
                a.add("S", (d, d, d), (x, y, z), (0, 0, 0), STAR, "Neon")
        for x, z, c in ((-0.12, -2.6, (255, 110, 200)), (0.15, -4.1, (90, 200, 255))):
            for y in (-0.122, 0.122):
                a.add("E", (0.36, 0.02, 0.6), (x, y, z), (0, 30, 0), c, "Neon", 0.35)
    else:  # rainbow blade: rainbow bands, angel wings, star pommel
        handle(a, (250, 250, 255), "Foil")
        for k, z in enumerate((0.55, 0.15, -0.25, -0.6)):
            a.add("B", (0.42, 0.42, 0.14), (0, 0, z), (0, 0, 0), RAINBOW[k], "Neon")
        for k in range(3):
            a.add("B", (0.8, 0.28, 0.24), (0, 0, 1.15), (0, k * 60, 0), RAINBOW[(k * 2) % 6], "Neon")
        a.add("S", (0.6, 0.6, 0.6), (0, 0, -1.0), (0, 0, 0), WHITE, "Neon")
        for sd in (-1, 1):
            for k in range(3):
                ang = 10 + k * 28
                r = math.radians(ang)
                a.push((sd * 0.3, 0, -1.0), (0, sd * -ang, 0))
                a.add("B", (1.25 - k * 0.15, 0.24, 0.32), (sd * 0.62, 0, 0), (0, 0, 0), RAINBOW[(k * 2 + (0 if sd > 0 else 1)) % 6], "Neon")
                a.pop()
        for k in range(6):
            a.add("B", (0.9, 0.24, 0.72), (0, 0, -1.55 - k * 0.7), (0, 0, 0), RAINBOW[k], "Neon", 0, "Blade" if k == 2 else None)
        for x in (-0.47, 0.47):
            a.add("B", (0.12, 0.26, 4.3), (x, 0, -3.3), (0, 0, 0), WHITE, "Neon")
        tri(a, -5.41, 1.06, 1.25, 0.24, WHITE, "Neon")
        tri(a, -5.39, 0.6, 0.7, 0.26, RAINBOW[5], "Neon")
    return a.parts


WEAPON_FX = {6: "sparkle", 7: "sparkle", 8: "sparkle", 9: "sparkle", 10: "fire", 11: "stars", 12: "rainbow"}


# ---------- ropes ----------
ROPE_STYLE = [
    # name, radius, thickness, loops, colour 1, colour 2, material, tip
    ("Верёвочка", 0.7, 0.21, 2, (215, 185, 130), (185, 155, 100), "Fabric", "knot"),
    ("Джутовый трос", 0.75, 0.26, 3, (190, 150, 90), (150, 112, 60), "Fabric", "tie"),
    ("Крепкий канат", 0.8, 0.35, 3, (205, 160, 100), (150, 105, 55), "Fabric", "tie2"),
    ("Морской канат", 0.8, 0.31, 3, (60, 115, 215), (240, 245, 250), "Fabric", "ring"),
    ("Стальной трос", 0.8, 0.29, 3, (175, 182, 196), (120, 126, 140), "Metal", "hook"),
    ("Золотой трос", 0.82, 0.31, 3, (255, 200, 45), (255, 236, 150), "Foil", "hookgem"),
    ("Алмазный трос", 0.82, 0.31, 3, (120, 235, 255), (230, 255, 255), "Glass", "crystal"),
    ("Лазерный трос", 0.82, 0.26, 2, (255, 50, 80), (255, 200, 210), "Neon", "laser"),
    ("Космический трос", 0.85, 0.31, 3, (55, 30, 120), (170, 110, 255), "Neon", "star"),
    ("Радужный трос", 0.88, 0.34, 3, None, None, "Neon", "rainbow"),
]


def rope(i):
    name, R, t, loops, c1, c2, mat, tip = ROPE_STYLE[i - 1]
    a = Art()
    a.add("B", (0.4, 0.4, 0.4), (0, 0, 0), (0, 0, 0), (200, 200, 200), "SmoothPlastic", 1, "Handle")
    N = 14
    cy = 0.0
    gap = t * 0.92
    x0 = -(loops - 1) * gap / 2
    for L in range(loops):
        rr = R * (1 - 0.05 * L)
        x = x0 + L * gap
        oy, oz = 0.04 * L * (1 if L % 2 else -1), 0.05 * L
        seglen = 2 * math.pi * rr / N * 1.12
        for k in range(N):
            al = k * 360 / N + L * 9
            r = math.radians(al)
            y, z = cy + oy + rr * math.cos(r), oz + rr * math.sin(r)
            if tip == "rainbow":
                col, m = RAINBOW[k % 6], "Neon"
            elif tip == "star":
                col, m = (c2, "Neon") if k % 3 == 0 else (c1, "SmoothPlastic")
            elif tip == "laser":
                col, m = c1, "Neon"
            else:
                col, m = (c1 if k % 2 == 0 else c2), mat
            tr = 0.1 if mat == "Glass" else 0
            nm = "Coil" if (L == loops - 1 and k == N // 2) else None
            if tip == "laser":
                a.add("C", (seglen, t * 0.5, t * 0.5), (x, y, z), (al + 90, 0, 90), (255, 235, 240) if k % 2 else c1, "Neon", 0, nm)
                a.add("C", (seglen, t, t), (x, y, z), (al + 90, 0, 90), c1, "Glass", 0.55)
            elif tip in ("hook", "hookgem") and mat == "Metal":
                a.add("C", (seglen, t, t * (0.6 if k % 2 else 1)), (x, y, z), (al + 90, 0, 90), col, m, tr, nm)
            else:
                a.add("C", (seglen, t, t), (x, y, z), (al + 90, 0, 90), col, m, tr, nm)
    xe = x0 + (loops - 1) * gap
    bottom = cy - R * (1 - 0.05 * (loops - 1)) + 0.04 * (loops - 1)
    endc = c1 if c1 else RAINBOW[0]
    endm = "Neon" if tip in ("laser", "rainbow") else ("SmoothPlastic" if tip == "star" else mat)
    # loose end hanging down
    for k in range(2):
        a.add("C", (0.42, t, t), (xe + 0.08 + k * 0.08, bottom - 0.15 - k * 0.38, 0.1 + 0.05 * k), (0, 0, 90 - 12), endc if tip != "rainbow" else RAINBOW[(k + 2) % 6], endm)
    ey = bottom - 0.75
    ex = xe + 0.22
    if tip == "knot":
        a.add("S", (t * 1.9, t * 1.9, t * 1.9), (ex, ey + 0.1, 0.15), (0, 0, 0), c2, mat)
    elif tip in ("tie", "tie2"):
        a.add("S", (t * 1.8, t * 1.8, t * 1.8), (ex, ey + 0.1, 0.15), (0, 0, 0), c2, mat)
        a.add("C", (loops * gap + 0.12, t * 1.45, t * 1.45), (0, R - 0.02, 0.05), (0, 0, 0), (170, 50, 40), "Fabric")
        if tip == "tie2":
            a.add("C", (loops * gap + 0.12, t * 1.45, t * 1.45), (0, -R + 0.1, 0.1), (0, 0, 0), (170, 50, 40), "Fabric")
    elif tip == "ring":
        for k in range(8):
            al = k * 45
            r = math.radians(al)
            a.add("C", (0.2, 0.08, 0.08), (ex, ey - 0.1 + 0.24 * math.cos(r), 0.15 + 0.24 * math.sin(r)), (al + 90, 0, 90), (230, 180, 60), "Foil")
    elif tip in ("hook", "hookgem"):
        hc = (110, 115, 130) if tip == "hook" else (255, 215, 80)
        hm = "Metal" if tip == "hook" else "Foil"
        a.add("B", (0.16, 0.5, 0.16), (ex, ey, 0.15), (0, 0, 0), hc, hm)
        a.add("B", (0.16, 0.16, 0.5), (ex, ey - 0.25, -0.02), (0, 0, 0), hc, hm)
        a.add("B", (0.16, 0.32, 0.16), (ex, ey - 0.12, -0.22), (0, 0, 0), hc, hm)
        a.push((ex, ey - 0.02, -0.22), (-90, 0, 0))
        tri(a, 0, 0.16, 0.2, 0.16, lerp(hc, WHITE, 0.3), hm)
        a.pop()
        if tip == "hookgem":
            a.add("S", (0.26, 0.26, 0.26), (ex, ey + 0.32, 0.15), (0, 0, 0), (255, 40, 70), "Neon")
    elif tip == "crystal":
        a.add("B", (0.38, 0.38, 0.38), (ex, ey - 0.05, 0.15), (45, 0, 45), (190, 250, 255), "Neon")
        a.add("B", (0.5, 0.5, 0.5), (ex, ey - 0.05, 0.15), (45, 0, 45), c1, "Glass", 0.4)
    elif tip == "laser":
        a.add("C", (0.5, 0.36, 0.36), (ex, ey + 0.05, 0.15), (0, 0, 90), (90, 95, 110), "Metal")
        a.add("C", (0.1, 0.3, 0.3), (ex, ey - 0.25, 0.15), (0, 0, 90), (255, 220, 230), "Neon")
    else:  # a star on the end: cosmic or rainbow
        for k in range(3):
            col = (255, 235, 120) if tip == "star" else RAINBOW[k * 2]
            a.add("B", (0.6, 0.18, 0.12), (ex, ey - 0.05, 0.15), (0, 0, k * 60), col, "Neon")
        a.add("S", (0.22, 0.22, 0.22), (ex, ey - 0.05, 0.15), (0, 0, 0), WHITE, "Neon")
    if tip == "star":
        for (dy, dz, d) in ((-0.5, 0.6, 0.12), (-1.2, -0.4, 0.1), (-0.9, 0.75, 0.09), (-1.4, 0.3, 0.11)):
            a.add("S", (d, d, d), (x0 - 0.02, cy + dy + 0.5, dz), (0, 0, 0), (255, 250, 220), "Neon")
    outer = 2 * (R + t / 2)
    return a.parts, round(outer, 3)


# ---------- baits ----------
def bait(i):
    a = Art()
    a.add("B", (0.4, 0.4, 0.4), (0, 0, 0), (0, 0, 0), (200, 200, 200), "SmoothPlastic", 1, "Handle")
    if i == 1:  # bread loaf: domed top and score marks
        CRUST, TOP, LIGHT = (205, 140, 70), (225, 160, 80), (250, 215, 150)
        a.add("B", (1.9, 0.62, 1.15), (0, 0.31, 0), (0, 0, 0), CRUST, "Sand")
        a.add("C", (1.9, 1.15, 1.15), (0, 0.7, 0), (0, 0, 0), TOP, "Sand", 0, "Core")
        for sd in (-1, 1):
            a.add("E", (0.5, 1.12, 1.12), (sd * 0.88, 0.56, 0), (0, 0, 0), CRUST, "Sand")
        for x in (-0.55, 0, 0.55):
            a.add("B", (0.14, 0.1, 0.6), (x, 1.24, 0), (0, 35, 0), LIGHT, "SmoothPlastic")
        a.add("E", (0.5, 0.12, 0.3), (-0.4, 1.0, 0.5), (60, 0, 0), (255, 245, 225), "SmoothPlastic")
    elif i == 2:  # carrot: tapered root with ridges and a leafy top, lying at an angle
        OR, OR_D, LEAF = (255, 130, 30), (220, 95, 20), (70, 180, 60)
        a.push((0.1, 0.95, 0), (0, 0, -55))
        for k in range(6):
            d = 0.8 - k * 0.12
            a.add("C", (0.38, d, d), (0, 0.5 - k * 0.33, 0), (0, 0, 90), OR, "SmoothPlastic", 0, "Core" if k == 1 else None)
            if 0 < k < 5:
                a.add("C", (0.05, d + 0.03, d + 0.03), (0, 0.66 - k * 0.33, 0), (0, 0, 90), OR_D, "SmoothPlastic")
        a.add("S", (0.16, 0.16, 0.16), (0, -1.33, 0), (0, 0, 0), OR, "SmoothPlastic")
        a.add("E", (0.78, 0.28, 0.78), (0, 0.7, 0), (0, 0, 0), OR_D, "SmoothPlastic")
        for k, (rz, rx) in enumerate(((0, 0), (22, 0), (-22, 0), (0, 25), (0, -25))):
            a.push((0, 0.8, 0), (rx, 0, rz))
            a.add("B", (0.12, 0.55, 0.12), (0, 0.27, 0), (0, 0, 0), lerp(LEAF, BLACK, 0.2), "SmoothPlastic")
            a.add("E", (0.42, 0.62, 0.16), (0, 0.78, 0), (0, 0, 0), LEAF if k % 2 == 0 else lerp(LEAF, WHITE, 0.2), "SmoothPlastic")
            a.pop()
        a.pop()
    elif i in (3, 7):  # apple and golden apple: shine, stem and leaf
        if i == 3:
            BODY, mat, DIMPLE = (225, 35, 50), "SmoothPlastic", (160, 20, 30)
        else:
            BODY, mat, DIMPLE = (255, 205, 60), "Foil", (215, 150, 20)
        a.add("E", (1.35, 1.22, 1.35), (0, 0.62, 0), (0, 0, 0), BODY, mat, 0, "Core")
        a.add("E", (0.9, 0.5, 0.9), (0, 1.02, 0), (0, 0, 0), BODY, mat)
        a.add("E", (0.42, 0.14, 0.42), (0, 1.22, 0), (0, 0, 0), DIMPLE, mat)
        a.add("E", (0.26, 0.42, 0.12), (0.1, 0.88, 0.62), (-20, 8, 12), (255, 255, 255), "Neon" if i == 7 else "SmoothPlastic", 0.15)
        a.add("B", (0.12, 0.5, 0.12), (0.03, 1.42, 0), (0, 0, -10), (110, 70, 40), "Wood")
        a.add("E", (0.55, 0.12, 0.3), (0.32, 1.52, 0), (0, 0, -25), (80, 190, 70) if i == 3 else (255, 240, 150), "SmoothPlastic" if i == 3 else "Neon")
        if i == 7:
            for k in range(4):
                r = math.radians(k * 90 + 45)
                for j in range(2):
                    a.add("B", (0.28, 0.08, 0.08), (math.cos(r) * 1.0, 0.75 + math.sin(r) * 0.75, 0.2), (0, 0, j * 90), (255, 250, 200), "Neon")
    elif i == 4:  # fish: oval body, light belly, fins, eyes
        BL, BL_D, BELLY = (80, 160, 240), (40, 105, 190), (205, 232, 252)
        a.add("E", (2.0, 0.95, 0.62), (0, 0.62, 0), (0, 0, 0), BL, "SmoothPlastic", 0, "Core")
        a.add("E", (1.55, 0.5, 0.58), (-0.1, 0.42, 0), (0, 0, 0), BELLY, "SmoothPlastic")
        a.add("B", (0.62, 0.62, 0.12), (1.12, 0.62, 0), (0, 0, 45), BL_D, "SmoothPlastic")
        a.add("B", (0.3, 0.7, 0.13), (0.92, 0.62, 0), (0, 0, 0), BL, "SmoothPlastic")
        a.add("W", (0.1, 0.38, 0.85), (0.05, 1.18, 0), (0, 90, 0), BL_D, "SmoothPlastic")
        a.add("W", (0.08, 0.28, 0.5), (0.1, 0.2, 0.18), (180, 90, 0), BL_D, "SmoothPlastic")
        a.add("B", (0.06, 0.55, 0.64), (-0.38, 0.64, 0), (0, 0, 10), BL_D, "SmoothPlastic")
        for z in (-0.25, 0.25):
            a.add("S", (0.32, 0.32, 0.32), (-0.62, 0.74, z), (0, 0, 0), WHITE, "SmoothPlastic")
            a.add("S", (0.17, 0.17, 0.17), (-0.68, 0.76, z * 1.38), (0, 0, 0), (20, 20, 30), "SmoothPlastic")
        a.add("B", (0.12, 0.06, 0.24), (-0.98, 0.52, 0), (0, 0, -20), (30, 50, 90), "SmoothPlastic")
        for k in range(3):
            a.add("E", (0.3, 0.3, 0.05), (0.1 + k * 0.28, 0.75, 0.29), (0, 0, 0), lerp(BL, WHITE, 0.3), "SmoothPlastic")
    elif i == 5:  # cheese: a wedge with holes
        CH, HOLE = (255, 205, 60), (220, 160, 30)
        a.push((0, 0.55, 0), (0, -38, 0))
        a.add("W", (1.4, 1.1, 1.9), (0, 0, 0), (0, 0, 0), CH, "SmoothPlastic", 0, "Core")
        for sd in (-1, 1):
            for (z, y, d) in ((0.55, 0.12, 0.34), (0.05, -0.25, 0.26), (0.6, -0.3, 0.2), (0.7, 0.25, 0.16)):
                a.add("E", (0.04, d, d * 1.1), (sd * 0.71, y, z), (0, 0, 0), HOLE, "SmoothPlastic")
        for (x, y, d) in ((-0.35, 0.15, 0.3), (0.3, -0.2, 0.36), (0.38, 0.32, 0.18), (-0.3, -0.33, 0.2)):
            a.add("E", (d, d, 0.04), (x, y, 0.96), (0, 0, 0), HOLE, "SmoothPlastic")
        a.pop()
    elif i == 6:  # cake: two layers of sponge, cream, pink icing, drips, a cherry and a candle
        SP, CR, PK = (240, 200, 140), (255, 250, 245), (255, 150, 195)
        a.add("C", (0.1, 2.0, 2.0), (0, 0.05, 0), (0, 0, 90), (235, 235, 245), "SmoothPlastic")
        a.add("C", (0.5, 1.6, 1.6), (0, 0.35, 0), (0, 0, 90), SP, "SmoothPlastic")
        a.add("C", (0.12, 1.63, 1.63), (0, 0.66, 0), (0, 0, 90), CR, "SmoothPlastic")
        a.add("C", (0.4, 1.6, 1.6), (0, 0.92, 0), (0, 0, 90), SP, "SmoothPlastic", 0, "Core")
        a.add("C", (0.2, 1.68, 1.68), (0, 1.2, 0), (0, 0, 90), PK, "SmoothPlastic")
        for k in range(10):
            r = math.radians(k * 36 + 10)
            a.add("E", (0.24, 0.36 + (k % 3) * 0.08, 0.24), (math.cos(r) * 0.8, 1.04 - (k % 3) * 0.04, math.sin(r) * 0.8), (0, 0, 0), PK, "SmoothPlastic")
        for k in range(6):
            r = math.radians(k * 60)
            a.add("S", (0.28, 0.28, 0.28), (math.cos(r) * 0.6, 1.37, math.sin(r) * 0.6), (0, 0, 0), CR, "SmoothPlastic")
        a.add("S", (0.46, 0.46, 0.46), (-0.12, 1.55, 0.1), (0, 0, 0), (225, 25, 45), "SmoothPlastic")
        a.add("B", (0.05, 0.36, 0.05), (-0.06, 1.88, 0.1), (0, 0, -18), (80, 140, 50), "SmoothPlastic")
        a.add("S", (0.1, 0.1, 0.1), (-0.25, 1.62, 0.3), (0, 0, 0), WHITE, "Neon")
        a.add("B", (0.14, 0.6, 0.14), (0.35, 1.6, -0.15), (0, 0, 0), (120, 190, 255), "SmoothPlastic")
        for y in (1.42, 1.62, 1.82):
            a.add("B", (0.15, 0.06, 0.15), (0.35, y, -0.15), (0, 0, 0), WHITE, "SmoothPlastic")
        a.add("E", (0.16, 0.3, 0.16), (0.35, 2.05, -0.15), (0, 0, 0), (255, 200, 60), "Neon")
    else:  # star candy: a sweet in a twisted wrapper with a star
        PU, PU_L, WR = (165, 110, 255), (225, 200, 255), (255, 150, 220)
        a.add("E", (1.25, 0.95, 0.95), (0, 0.7, 0), (0, 0, 0), PU, "SmoothPlastic", 0, "Core")
        for k in (-1, 0, 1):
            a.add("E", (0.13, 0.98, 0.98), (k * 0.33, 0.7, 0), (0, 0, 25), PU_L, "SmoothPlastic")
        for sd in (-1, 1):
            a.add("C", (0.3, 0.34, 0.34), (sd * 0.68, 0.7, 0), (0, 0, 0), WR, "SmoothPlastic")
            a.add("E", (0.16, 0.95, 0.8), (sd * 0.92, 0.7, 0), (0, 0, sd * 12), WR, "SmoothPlastic")
            a.add("E", (0.1, 0.6, 0.5), (sd * 1.0, 0.7, 0), (0, 0, sd * 12), lerp(WR, WHITE, 0.4), "SmoothPlastic")
        for k in range(3):
            a.add("B", (0.56, 0.13, 0.06), (0, 0.72, 0.48), (0, 0, k * 60), (255, 235, 90), "Neon")
        for k in range(4):
            r = math.radians(k * 90 + 20)
            a.add("S", (0.12, 0.12, 0.12), (math.cos(r) * 1.15, 0.7 + math.sin(r) * 0.75, 0.25), (0, 0, 0), (255, 250, 210), "Neon")
    return a.parts


BAIT_FX = {7: "glow", 8: "glow"}


def build():
    weapons = [{"parts": weapon(i), "fx": WEAPON_FX.get(i)} for i in range(1, 13)]
    ropes = []
    for i in range(1, 11):
        parts, outer = rope(i)
        ropes.append({"parts": parts, "outer": outer, "fx": "glow" if i >= 7 else None})
    baits = [{"parts": bait(i), "fx": BAIT_FX.get(i)} for i in range(1, 9)]
    return {"weapons": weapons, "ropes": ropes, "baits": baits}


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
            fields = []
            for x in v:
                fields.append('"%s"' % x if isinstance(x, str) else num(x))
            cells.append("\t\t{" + ",".join(fields) + "},")
        extra = ""
        if it.get("fx"):
            extra += ' fx = "%s",' % it["fx"]
        if it.get("outer"):
            extra += " outer = %s," % num(it["outer"])
        out.append("\t{" + extra + "\n" + "\n".join(cells) + "\n\t},")
    return "\n".join(out)


def to_lua(art):
    return ("-- ITEM_ART_BEGIN (generated by tools/item_art.py; do not edit by hand)\n"
            "-- {shape, size xyz, pos xyz, angles xyz (degrees), colour rgb, material, transparency, name}\n"
            "local ART = {}\n"
            "ART.weapons = {\n" + lua_list(art["weapons"]) + "\n}\n"
            "ART.ropes = {\n" + lua_list(art["ropes"]) + "\n}\n"
            "ART.baits = {\n" + lua_list(art["baits"]) + "\n}\n"
            "-- ITEM_ART_END")


if __name__ == "__main__":
    art = build()
    src = open(SERVER, encoding="utf-8").read()
    block = to_lua(art)
    pat = re.compile(r"-- ITEM_ART_BEGIN.*?-- ITEM_ART_END", re.S)
    if not pat.search(src):
        sys.exit("no ITEM_ART markers in EggGame.server.lua")
    src = pat.sub(lambda m: block, src)
    open(SERVER, "w", encoding="utf-8").write(src)
    n = sum(len(x["parts"]) for k in art for x in art[k])
    print("item art written:", n, "parts")
    if len(sys.argv) > 1:
        json.dump(art, open(sys.argv[1], "w"), ensure_ascii=False)
