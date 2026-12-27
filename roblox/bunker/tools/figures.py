"""Zombies, the trader, the drop, the helicopter and a survivor for the pictures.

A figure stands on y = 0 and looks along -Z. It has the groups Torso, Head, ArmL, ArmR, LegL, LegR; the invisible part
Joint of a group is the point round which the client turns it. ArmL is on the side -X.
"""
import random

from scene import CF, Node, RX, RY, RZ, T, label

IRON, STEEL, DARK, RUST, BONE = (62, 66, 70), (140, 144, 148), (26, 28, 30), (128, 76, 46), (222, 212, 186)
BLOOD, WOOD = (112, 20, 22), (118, 80, 48)
SP = "SmoothPlastic"


def shade(c, a):
    return tuple(max(0, min(255, v * (1 + a))) for v in c)


class Rig:
    def __init__(self, root, name, s=1.0, hip=2.0, chest=2.0, wide=2.0, deep=1.0, lean=0, arm=2.0):
        self.m = root.add(Node("Model", name))
        self.s, self.hip, self.chest, self.wide, self.deep, self.arm = s, hip * s, chest * s, wide * s, deep * s, arm * s
        self.torso = self.group("Torso", CF((0, self.hip, 0)) * RX(-lean))
        top = CF((0, self.hip, 0)) * RX(-lean) * T(0, self.chest, 0)
        self.head = self.group("Head", CF(top.p))
        self.arms, self.legs = {}, {}
        for side, x in (("L", -1), ("R", 1)):
            self.arms[side] = self.group("Arm" + side, CF((top * T(x * (self.wide / 2 + 0.5 * s), -0.4 * s, 0)).p))
            self.legs[side] = self.group("Leg" + side, CF((x * self.wide / 4, self.hip, 0)))

    def group(self, name, at):
        g = self.m.add(Node("Model", name, at))
        g.box("Joint", (0.2, 0.2, 0.2), (0, 0, 0), (0, 0, 0), SP, t=1, solid=False, shadow=False)
        return g


def b(g, name, size, at, color, mat=SP, s=1.0, **k):
    """a box of a figure, sizes are scaled"""
    at = at if isinstance(at, CF) else T(*at)
    at = CF([v * s for v in at.p], at.R)
    k.setdefault("shadow", max(size) * s > 1)
    return g.box(name, tuple(v * s for v in size), at, color, mat, solid=False, **k)


def bl(g, name, d, at, color, mat=SP, s=1.0, **k):
    k.setdefault("shadow", False)
    return g.ball(name, d * s, tuple(v * s for v in at), color, mat, solid=False, **k)


def cy(g, name, length, d, at, color, mat="Metal", axis="y", s=1.0, **k):
    at = at if isinstance(at, CF) else T(*at)
    k.setdefault("shadow", False)
    return g.cyl(name, length * s, d * s, CF([v * s for v in at.p], at.R), color, mat, axis=axis, solid=False, **k)


def zombie_head(g, s, skin, eye, hair=None, size=1.2, jaw=True):
    k = size / 1.2 * s
    b(g, "Head", (1.2, 1.1, 1.15), (0, 0.72, 0), skin, s=k)
    b(g, "Brow", (1.22, 0.2, 0.16), (0, 0.94, -0.56), shade(skin, -0.22), s=k)
    for x in (-0.28, 0.28):
        b(g, "Socket", (0.36, 0.3, 0.06), (x, 0.74, -0.57), (30, 26, 26), s=k)
        b(g, "Eye", (0.18, 0.15, 0.05), (x + 0.02, 0.74, -0.6), eye, "Neon", s=k)
    b(g, "Nose", (0.16, 0.2, 0.1), (0, 0.54, -0.6), shade(skin, -0.4), s=k)
    b(g, "Mouth", (0.76, 0.26, 0.06), (0, 0.3, -0.57), (52, 14, 16), s=k)
    for i in range(5):
        b(g, "Tooth", (0.09, 0.1, 0.05), (-0.28 + i * 0.14, 0.39 if i % 2 else 0.36, -0.61), BONE, s=k)
    if jaw:
        b(g, "Jaw", (0.94, 0.2, 0.9), T(0, 0.1, -0.16) * RX(8), shade(skin, -0.14), s=k)
        for i in range(4):
            b(g, "Tooth", (0.1, 0.12, 0.05), (-0.21 + i * 0.14, 0.23, -0.6), BONE, s=k)
    for x in (-0.64, 0.64):
        b(g, "Ear", (0.1, 0.28, 0.2), (x, 0.66, 0.04), shade(skin, -0.12), s=k)
    if hair:
        b(g, "Hair", (1.26, 0.2, 1.0), (0, 1.32, 0.12), hair, "Fabric", s=k)
        b(g, "Hair", (1.26, 0.7, 0.22), (0, 1.04, 0.56), hair, "Fabric", s=k)
        b(g, "Hair", (0.3, 0.3, 0.2), T(-0.42, 1.2, -0.52) * RZ(16), hair, "Fabric", s=k)


def zombie(root, name, skin, shirt, pants, eye, hair=None, s=1.0, hip=2.0, chest=2.0, wide=2.0, deep=1.0, lean=6, arm=2.0, head=1.2, thin=1.0, seed=1):
    rnd = random.Random(seed)
    r = Rig(root, name, s, hip, chest, wide, deep, lean, arm)
    t = r.torso
    dark = shade(shirt, -0.3)
    b(t, "Chest", (wide, chest * 0.96, deep), (0, chest * 0.5, 0), shirt, "Fabric", s)
    b(t, "Neck", (0.6, 0.3, 0.6), (0, chest + 0.02, 0), shade(skin, -0.2), s=s)
    # the torn side with ribs
    b(t, "Hole", (wide * 0.4, chest * 0.44, 0.04), (wide * 0.22, chest * 0.42, -deep / 2 - 0.01), (74, 18, 20), s=s)
    for i in range(3):
        b(t, "Rib", (wide * 0.34, 0.1, 0.07), T(wide * 0.23, chest * (0.3 + i * 0.13), -deep / 2 - 0.04) * RZ(7), BONE, s=s)
    for i in range(4):
        x = -wide / 2 + wide * (i + 0.5) / 4
        b(t, "Rag", (wide / 4 - 0.05, 0.3 + rnd.random() * 0.3, 0.08), T(x, -0.02, -deep / 2 - 0.02) * RZ(rnd.uniform(-8, 8)), dark, "Fabric", s)
        b(t, "Rag", (wide / 4 - 0.05, 0.3 + rnd.random() * 0.3, 0.08), T(x, -0.02, deep / 2 + 0.02) * RZ(rnd.uniform(-8, 8)), dark, "Fabric", s)
    b(t, "Stain", (0.5, 0.7, 0.03), T(-wide * 0.22, chest * 0.7, -deep / 2 - 0.02) * RZ(20), BLOOD, "Fabric", s)
    b(t, "Collar", (wide * 0.62, 0.16, deep + 0.06), (0, chest * 0.97, 0), dark, "Fabric", s)
    zombie_head(r.head, s, skin, eye, hair, head)
    for side, g in r.arms.items():
        w = 0.8 * thin
        b(g, "Sleeve", (w + 0.14, arm * 0.4, w + 0.14), (0, -arm * 0.1, 0), shirt, "Fabric", s)
        b(g, "Tear", (w + 0.16, 0.14, w * 0.6), T(0, -arm * 0.32, 0.1) * RZ(9), dark, "Fabric", s)
        b(g, "Arm", (w, arm * 0.62, w), (0, -arm * 0.52, 0), skin, s=s)
        b(g, "Wound", (0.3, 0.4, 0.04), T(0.05, -arm * 0.5, -w / 2 - 0.01) * RZ(15), BLOOD, s=s)
        b(g, "Hand", (w * 1.02, 0.3, w * 1.02), (0, -arm * 0.88, 0), shade(skin, -0.16), s=s)
        for i in range(3):
            b(g, "Claw", (0.14, 0.34, 0.14), T((i - 1) * w * 0.32, -arm * 1.0, -w * 0.3) * RX(-14), shade(skin, -0.45), s=s)
    for side, g in r.legs.items():
        w = wide / 2 * 0.92 * min(1, thin + 0.1)
        torn = (side == "L") == (seed % 2 == 0)
        long = 0.6 if torn else 0.84
        b(g, "Leg", (w, hip * long, deep * 0.94), (0, -hip * long / 2, 0), pants, "Fabric", s)
        b(g, "Shin", (w * 0.84, hip * 0.9, deep * 0.78), (0, -hip * 0.5, 0), skin, s=s)
        b(g, "Shoe", (w * 1.02, 0.3, deep * 1.24), (0, -hip + 0.16, -0.1), (44, 36, 32), s=s)
        if torn:
            b(g, "Bone", (0.18, 0.4, 0.06), (0.06, -hip * 0.72, -deep * 0.4), BONE, s=s)
        else:
            b(g, "Patch", (0.4, 0.36, 0.04), T(0, -hip * 0.42, -deep * 0.48) * RZ(8), shade(pants, 0.25), "Fabric", s)
    return r


GREEN, GREY, PALE = (118, 142, 92), (124, 132, 124), (150, 158, 128)
EYE_Y, EYE_R, EYE_G = (255, 214, 70), (255, 60, 40), (150, 255, 60)


def zombies(root):
    zombie(root, "walker", GREEN, (92, 74, 62), (58, 66, 84), EYE_Y, (52, 42, 34), seed=1)
    # the second look of the first kind
    zombie(root, "walker2", PALE, (64, 86, 104), (84, 74, 58), EYE_Y, (110, 84, 50), seed=2)
    # strong
    r = zombie(root, "strong", (106, 128, 84), (150, 62, 48), (54, 72, 104), EYE_R, None, s=1.12, wide=2.5, deep=1.3, thin=1.25, seed=3)
    s = 1.12
    for x in (-0.72, 0.72):
        b(r.torso, "Strap", (0.26, 1.96, 1.36), (x, 1.0, 0), (54, 72, 104), "Fabric", s)
    b(r.torso, "Bib", (1.3, 0.9, 0.1), (0, 0.62, -0.72), (54, 72, 104), "Fabric", s)
    b(r.torso, "Pipe", (0.24, 2.6, 0.24), T(0.5, 1.5, 0.75) * RZ(24), RUST, "CorrodedMetal", s)
    cy(r.head, "Cap", 0.34, 1.34, (0, 1.36, 0.02), (214, 150, 40), SP, s=s)
    cy(r.head, "Brim", 0.08, 1.7, (0, 1.2, -0.12), (190, 128, 34), SP, s=s)
    # mutant
    r = zombie(root, "mutant", (122, 92, 130), (70, 60, 66), (52, 52, 60), (255, 120, 230), None, s=1.16, wide=2.3, deep=1.4, lean=16, seed=4)
    s = 1.16
    g = r.arms["R"]
    b(g, "Big", (1.5, 1.6, 1.5), (0.4, -0.5, 0), (134, 98, 142), s=s)
    b(g, "Big", (1.7, 1.5, 1.7), (0.45, -1.7, -0.1), (146, 104, 150), s=s)
    b(g, "Fist", (1.9, 0.9, 1.9), (0.45, -2.6, -0.15), (112, 78, 122), s=s)
    for i, (x, y, z, d) in enumerate(((0.9, 0.2, -0.5, 0.7), (1.2, -0.9, 0.3, 0.6), (0.5, -1.4, -0.95, 0.66), (1.15, -2.0, -0.5, 0.5))):
        bl(g, "Lump", d, (x, y, z), (255, 90, 200) if i % 2 == 0 else (166, 118, 168), "Neon" if i % 2 == 0 else SP, s)
    for x, y, z, d in ((-0.6, 1.7, 0.6, 0.9), (0.3, 1.9, 0.7, 1.1), (0.7, 1.2, 0.8, 0.8)):
        bl(r.torso, "Hump", d, (x, y, z), (146, 104, 150), SP, s)
    for x, y in ((-0.3, 1.5), (0.5, 1.66), (0.0, 1.1)):
        b(r.torso, "Spike", (0.2, 0.2, 0.9), T(x, y, 1.1) * RX(-24), BONE, SP, s)
    bl(r.head, "Eye", 0.34, (0.42, 1.08, -0.5), (255, 120, 230), "Neon", s)
    # runner
    r = zombie(root, "runner", (168, 88, 76), (52, 54, 58), (40, 42, 50), EYE_R, None, s=0.98, hip=2.2, wide=1.6, deep=0.8, lean=26, arm=2.4, head=1.05, thin=0.62, seed=5)
    for i in range(5):
        b(r.torso, "Spine", (0.2, 0.2, 0.24), (0, 0.3 + i * 0.36, 0.46), BONE)
    b(r.head, "Hood", (1.3, 0.5, 0.9), (0, 1.1, 0.24), (52, 54, 58), "Fabric", 0.9)
    # armoured
    r = zombie(root, "armored", GREY, (44, 52, 66), (38, 42, 50), EYE_Y, None, s=1.14, wide=2.4, deep=1.3, thin=1.15, seed=6)
    s = 1.14
    b(r.torso, "Vest", (2.5, 1.5, 1.5), (0, 1.12, 0), (36, 42, 52), "Fabric", s)
    p = b(r.torso, "Plate", (1.5, 0.5, 0.12), (0, 1.4, -0.78), (24, 28, 34), SP, s)
    p.sign("Front", [label("ЗАСЛОН", 0.05, 0.1, 0.9, 0.8, (226, 230, 232))], glow=0.1)
    for x in (-0.7, 0, 0.7):
        b(r.torso, "Pouch", (0.5, 0.56, 0.3), (x, 0.56, -0.85), (50, 58, 70), "Fabric", s)
    b(r.head, "Helmet", (1.44, 0.66, 1.44), (0, 1.14, 0.04), (40, 46, 56), "Metal", s)
    b(r.head, "Helmet", (1.44, 0.9, 0.5), (0, 0.6, 0.5), (40, 46, 56), "Metal", s)
    b(r.head, "Visor", (1.3, 0.5, 0.1), T(0, 0.86, -0.74) * RX(-8), (150, 190, 210), "Glass", s, t=0.45)
    for g in r.arms.values():
        b(g, "Shoulder", (1.3, 0.6, 1.3), (0, 0.1, 0), (36, 42, 52), "Metal", s)
        b(g, "Guard", (1.1, 0.7, 0.2), (0, -1.1, -0.52), (36, 42, 52), "Metal", s)
    for g in r.legs.values():
        b(g, "Knee", (0.9, 0.6, 0.2), (0, -1.0, -0.66), (30, 34, 42), "Metal", s)
    b(r.arms["L"], "Shield", (2.5, 3.6, 0.2), T(-0.3, -1.2, -0.95) * RZ(4), (52, 62, 78), "Metal", s)
    b(r.arms["L"], "Window", (1.6, 0.6, 0.24), T(-0.3, -0.1, -0.95) * RZ(4), (150, 190, 210), "Glass", s, t=0.3)
    # toxic
    r = zombie(root, "toxic", (116, 150, 66), (96, 92, 52), (74, 70, 50), EYE_G, None, s=1.1, wide=2.2, deep=1.2, thin=0.9, lean=2, seed=7)
    s = 1.1
    bl(r.torso, "Belly", 2.7, (0, 0.85, -0.45), (132, 170, 74), SP, s, shadow=True)
    for x, y, z, d in ((-0.6, 1.2, -1.45, 0.62), (0.55, 0.7, -1.6, 0.74), (-0.3, 0.2, -1.6, 0.56), (0.3, 1.6, -1.3, 0.44), (0.9, 1.3, -1.1, 0.4)):
        bl(r.torso, "Boil", d, (x, y, z), (170, 255, 70), "Neon", s)
    for x in (-0.3, 0.3):
        cy(r.torso, "Tank", 1.6, 0.6, (x, 1.1, 0.95), (206, 176, 50), "Metal", s=s)
    b(r.head, "Drip", (0.3, 0.7, 0.1), (0.1, -0.12, -0.66), (170, 255, 70), "Neon", s)
    # nightmare
    r = zombie(root, "nightmare", (46, 42, 52), (30, 28, 36), (26, 24, 30), EYE_R, None, s=1.3, hip=2.3, wide=2.0, lean=14, arm=2.9, thin=0.8, seed=8)
    s = 1.3
    for x in (-1, 1):
        for i, (dx, dy, a) in enumerate(((0.5, 1.5, 40), (0.95, 1.95, 14), (1.05, 2.5, -14))):
            b(r.head, "Horn", (0.3 - i * 0.07, 0.7, 0.3 - i * 0.07), T(x * dx, dy, 0) * RZ(-x * a), (70, 24, 24), SP, s)
        for y in (0.5, 1.1, 1.7):
            b(r.torso, "Crack", (0.09, 0.62, 0.04), T(x * 0.3 * y, y, -0.54) * RZ(x * 30), (255, 60, 30), "Neon", s)
    for g in r.arms.values():
        b(g, "Crack", (0.08, 1.1, 0.05), T(0, -1.4, -0.36) * RZ(10), (255, 60, 30), "Neon", s)
        for i in range(3):
            b(g, "Blade", (0.1, 0.9, 0.16), T((i - 1) * 0.24, -3.1, -0.3) * RX(-12), (190, 180, 180), "Metal", s)
    # golem
    r = zombie(root, "golem", (120, 122, 118), (104, 106, 102), (82, 84, 82), (255, 150, 40), None, s=1.5, wide=3.0, deep=1.9, lean=8, thin=1.6, arm=2.3, seed=9)
    s = 1.5
    for x, y, z, w, h, a in ((-0.9, 1.7, 0, 1.4, 0.9, 12), (0.9, 1.6, 0.1, 1.5, 1.1, -9), (0, 0.6, -0.4, 1.9, 0.9, 4), (0.1, 1.5, 0.7, 2.0, 1.3, -6)):
        b(r.torso, "Concrete", (w, h, 1.5), T(x, y, z) * RZ(a), (134, 136, 130), "Concrete", s)
    for x, z, a in ((-1.2, 0.3, 20), (-0.4, 0.8, -12), (0.9, 0.6, -24), (1.3, -0.1, 30)):
        cy(r.torso, "Rebar", 1.7, 0.14, T(x, 2.4, z) * RZ(a), RUST, "CorrodedMetal", s=s)
    for g in r.arms.values():
        b(g, "Block", (1.7, 1.3, 1.7), T(0, -2.0, 0) * RY(12), (134, 136, 130), "Concrete", s)
        b(g, "Block", (1.5, 0.8, 1.5), T(0, 0.05, 0) * RZ(8), (120, 122, 116), "Concrete", s)
    b(r.torso, "Core", (0.8, 0.8, 0.1), T(0, 1.15, -1.0) * RZ(45), (255, 140, 30), "Neon", s)


def boss(root):
    """the owner of the surface: day 365"""
    s = 3.0
    r = zombie(root, "boss", (104, 62, 70), (58, 44, 48), (44, 38, 42), (255, 60, 30), None, s=s, wide=3.0, deep=1.8, lean=14, arm=2.5, thin=1.3, head=1.25, seed=10)
    t = r.torso
    for x, y, z, d in ((-1.1, 1.9, 0.4, 1.5), (1.1, 1.9, 0.4, 1.6), (0, 2.0, 0.8, 1.8), (0.9, 1.0, 1.0, 1.2), (-0.9, 0.9, 1.0, 1.1)):
        bl(t, "Hump", d, (x, y, z), (122, 72, 80), SP, s, shadow=True)
    for i, (x, y, a) in enumerate(((-1.2, 2.4, 34), (-0.6, 2.8, 14), (0, 3.0, 0), (0.6, 2.8, -14), (1.2, 2.4, -34))):
        b(t, "Spike", (0.3, 1.5, 0.3), T(x, y, 0.8) * RZ(a) * RX(24), BONE, SP, s)
    for x, y in ((-0.7, 1.4), (0.7, 1.5), (-0.4, 0.8), (0.5, 0.7)):
        b(t, "Crack", (0.1, 0.7, 0.05), T(x, y, -0.93) * RZ(x * 40), (255, 80, 30), "Neon", s)
    core = bl(t, "Heart", 0.9, (0, 1.2, -0.8), (255, 70, 30), "Neon", s)
    core.light("PointLight", (255, 80, 40), 2, 30)
    b(t, "Chain", (3.3, 0.2, 2.0), T(0, 1.4, 0) * RZ(24), IRON, "Metal", s)
    b(t, "Chain", (3.3, 0.2, 2.0), T(0, 0.9, 0) * RZ(-20), IRON, "Metal", s)
    sign = b(t, "Sign", (1.2, 1.2, 0.1), T(-0.6, 0.3, -1.02) * RZ(14), (226, 170, 28), "Metal", s)
    sign.sign("Front", [label("ОПАСНО", 0.06, 0.3, 0.88, 0.4, DARK)], glow=0.2)
    h = r.head
    for x in (-1, 1):
        b(h, "Horn", (0.36, 0.9, 0.36), T(x * 0.72, 1.4, 0) * RZ(-x * 42), (74, 50, 44), SP, s)
        b(h, "Horn", (0.24, 0.9, 0.24), T(x * 1.2, 2.0, -0.1) * RZ(-x * 6), BONE, SP, s)
    for i in range(7):
        cy(h, "Crown", 0.8, 0.1, T(-0.5 + i * 0.17, 1.6, 0.1 * (i % 2)) * RZ((3 - i) * 7), RUST, "CorrodedMetal", s=s)
    for x, y in ((-0.44, 1.04), (0.44, 1.04)):
        b(h, "Eye", (0.14, 0.12, 0.05), (x, y, -0.62), (255, 60, 30), "Neon", s)
    g = r.arms["R"]
    b(g, "Beam", (0.6, 0.6, 5.2), T(0.1, -2.6, -1.2) * RX(10), RUST, "CorrodedMetal", s)
    b(g, "Beam", (1.2, 0.2, 5.0), T(0.1, -2.26, -1.2) * RX(10), RUST, "CorrodedMetal", s)
    b(g, "Block", (1.8, 1.5, 1.4), T(0.1, -2.2, -3.4) * RX(10), (130, 132, 126), "Concrete", s)
    for g in r.arms.values():
        b(g, "Shoulder", (1.7, 0.8, 1.7), T(0, 0.2, 0) * RZ(6), (88, 52, 60), SP, s)
        for i in range(3):
            b(g, "Spike", (0.2, 0.6, 0.2), T((i - 1) * 0.5, 0.8, 0) * RZ((1 - i) * 20), BONE, SP, s)


# ================================================================ people
def person(root, name, skin, shirt, pants, hair):
    r = Rig(root, name)
    b(r.torso, "Chest", (2, 2, 1), (0, 1, 0), shirt, "Fabric")
    b(r.torso, "Belt", (2.04, 0.24, 1.04), (0, 0.1, 0), (50, 40, 32))
    b(r.torso, "Buckle", (0.4, 0.26, 0.06), (0, 0.1, -0.53), (214, 170, 60), "Metal")
    b(r.head, "Head", (1.2, 1.2, 1.2), (0, 0.7, 0), skin)
    b(r.head, "Hair", (1.28, 0.4, 1.28), (0, 1.24, 0.03), hair, "Fabric")
    b(r.head, "Hair", (1.28, 0.7, 0.3), (0, 0.9, 0.52), hair, "Fabric")
    for x in (-0.26, 0.26):
        b(r.head, "Eye", (0.14, 0.24, 0.04), (x, 0.76, -0.61), DARK)
    b(r.head, "Mouth", (0.4, 0.06, 0.04), (0, 0.4, -0.61), (120, 60, 50))
    for g in r.arms.values():
        b(g, "Sleeve", (1, 1.1, 1), (0, -0.1, 0), shirt, "Fabric")
        b(g, "Arm", (0.94, 1.0, 0.94), (0, -1.1, 0), skin)
        b(g, "Glove", (1, 0.4, 1), (0, -1.5, 0), (56, 50, 44), "Fabric")
    for g in r.legs.values():
        b(g, "Leg", (0.98, 1.7, 0.98), (0, -0.85, 0), pants, "Fabric")
        b(g, "Boot", (1.02, 0.5, 1.2), (0, -1.75, -0.08), (60, 44, 32))
    return r


def survivor(root):
    r = person(root, "survivor", (226, 176, 138), (176, 58, 46), (62, 74, 98), (74, 48, 32))
    for x in (-0.6, 0.6):
        b(r.torso, "Strap", (0.24, 2.04, 1.08), (x, 1, 0), (70, 78, 50), "Fabric")
    b(r.torso, "Pack", (1.5, 1.7, 0.8), (0, 1.1, 0.9), (88, 100, 62), "Fabric")
    cy(r.torso, "Roll", 1.7, 0.5, (0, 2.2, 0.9), (128, 74, 52), "Fabric", axis="x")
    b(r.head, "Band", (1.3, 0.2, 1.3), (0, 1.0, 0), (60, 90, 130), "Fabric")


def trader(root):
    """an old man with a huge pack, a gas mask on the chest and a cart full of goods"""
    r = person(root, "trader", (214, 168, 132), (96, 78, 58), (66, 62, 56), (206, 204, 198))
    t, h = r.torso, r.head
    coat, dark = (104, 82, 58), (74, 58, 42)
    b(t, "Coat", (2.3, 2.1, 1.3), (0, 1.0, 0.02), coat, "Fabric")
    for x in (-0.62, 0.62):
        b(t, "Tail", (1.06, 1.7, 0.2), T(x, -0.7, 0.5) * RX(-6), coat, "Fabric")
        b(t, "Flap", (0.7, 1.5, 0.16), T(x * 1.2, -0.62, -0.6) * RX(6), coat, "Fabric")
        b(t, "Side", (0.18, 1.6, 1.1), (x * 1.8, -0.66, 0), dark, "Fabric")
        b(t, "Lapel", (0.4, 1.2, 0.1), T(x * 0.55, 1.42, -0.67) * RZ(-x * 26), dark, "Fabric")
        b(t, "Pocket", (0.66, 0.6, 0.14), (x, 0.5, -0.68), dark, "Fabric")
    b(t, "Shirt", (0.6, 1.4, 0.06), (0, 1.3, -0.66), (176, 164, 138), "Fabric")
    b(t, "Belt", (2.36, 0.3, 1.38), (0, 0.12, 0.02), (52, 38, 28))
    b(t, "Buckle", (0.5, 0.36, 0.08), (0, 0.12, -0.7), (230, 182, 60), "Metal")
    # a fur collar and a scarf
    for i in range(9):
        x = -1.0 + i * 0.25
        b(t, "Fur", (0.42, 0.42, 0.5), T(x, 2.02 - abs(x) * 0.1, -0.42 + abs(x) * 0.2) * RY(x * 40) * RZ(i * 31), (150, 124, 92), "Fabric")
        b(t, "Fur", (0.42, 0.46, 0.5), T(x, 2.08, 0.52) * RZ(i * 37), (138, 112, 82), "Fabric")
    b(t, "Scarf", (1.5, 0.34, 1.3), (0, 2.1, -0.02), (170, 52, 44), "Fabric")
    b(t, "Scarf", (0.4, 1.2, 0.12), T(0.42, 1.5, -0.76) * RZ(6), (170, 52, 44), "Fabric")
    # a gas mask hangs on the chest
    b(t, "Mask", (0.7, 0.62, 0.4), (-0.42, 1.24, -0.86), (52, 56, 52))
    for x in (-0.18, 0.18):
        cy(t, "Glass", 0.08, 0.26, (-0.42 + x, 1.36, -1.07), (120, 190, 200), "Glass", axis="z")
    cy(t, "Filter", 0.34, 0.36, (-0.42, 1.0, -1.1), (90, 100, 84), "Metal", axis="z")
    # bandolier with vials
    b(t, "Bandolier", (0.3, 2.7, 0.1), T(0.1, 1.0, -0.72) * RZ(-40), (60, 44, 32))
    for i, c in enumerate(((120, 230, 130), (90, 170, 250), (250, 120, 90), (250, 210, 80))):
        k = (i - 1.5) * 0.46
        cy(t, "Vial", 0.4, 0.17, T(0.1 + k * 0.64, 1.0 + k * 0.77, -0.82) * RZ(-40), c, "Neon")
    # beard, moustache, hat with goggles
    grey = (212, 210, 204)
    b(h, "Beard", (1.0, 0.7, 0.34), (0, 0.14, -0.54), grey, "Fabric")
    b(h, "Beard", (0.7, 0.5, 0.3), (0, -0.34, -0.56), shade(grey, -0.08), "Fabric")
    b(h, "Beard", (0.36, 0.34, 0.24), (0, -0.7, -0.58), shade(grey, -0.15), "Fabric")
    for x in (-1, 1):
        b(h, "Moustache", (0.42, 0.18, 0.16), T(x * 0.24, 0.5, -0.68) * RZ(-x * 14), shade(grey, 0.1), "Fabric")
        b(h, "Brow", (0.34, 0.1, 0.1), T(x * 0.27, 0.96, -0.64) * RZ(x * 10), grey, "Fabric")
        b(h, "Sideburn", (0.14, 0.7, 0.5), (x * 0.62, 0.5, -0.2), grey, "Fabric")
    b(h, "Nose", (0.24, 0.34, 0.26), (0, 0.6, -0.7), (206, 142, 112))
    cy(h, "Brim", 0.12, 2.3, T(0, 1.24, -0.04) * RX(-3), (70, 54, 40), "Fabric")
    cy(h, "Hat", 0.66, 1.36, (0, 1.6, 0), (84, 64, 46), "Fabric")
    cy(h, "Band", 0.2, 1.42, (0, 1.4, 0), (170, 52, 44), "Fabric")
    for x in (-0.3, 0.3):
        cy(h, "Goggles", 0.16, 0.5, (x, 1.5, -0.72), (200, 150, 60), "Metal", axis="z")
        cy(h, "Glass", 0.06, 0.38, (x, 1.5, -0.81), (110, 200, 220), "Neon", axis="z")
    b(h, "Feather", (0.1, 0.9, 0.2), T(0.66, 1.9, 0.1) * RZ(-20), (210, 80, 60), "Fabric")
    # arms: gloves without fingers, a watch on every wrist
    for side, g in r.arms.items():
        b(g, "Coat", (1.12, 1.6, 1.12), (0, -0.4, 0), coat, "Fabric")
        b(g, "Cuff", (1.2, 0.3, 1.2), (0, -1.12, 0), (150, 124, 92), "Fabric")
        if side == "R":
            b(g, "Watch", (1.06, 0.14, 1.06), (0, -1.36, 0), (230, 182, 60), "Metal")
    lamp = r.arms["L"]
    cy(lamp, "Lamp", 0.16, 0.66, (0, -1.98, -0.1), IRON)
    glass = cy(lamp, "Flame", 0.6, 0.46, (0, -2.36, -0.1), (255, 190, 90), "Neon")
    glass.light("PointLight", (255, 180, 90), 1.6, 18)
    cy(lamp, "Lamp", 0.16, 0.7, (0, -2.74, -0.1), IRON)
    # the pack
    b(t, "Pack", (2.6, 3.0, 1.5), (0, 1.5, 1.45), (94, 100, 66), "Fabric")
    b(t, "Lid", (2.7, 0.5, 1.7), (0, 3.1, 1.45), (72, 78, 50), "Fabric")
    cy(t, "Roll", 3.0, 0.8, (0, 3.7, 1.4), (150, 84, 60), "Fabric", axis="x")
    for x in (-1.0, 1.0):
        cy(t, "Tie", 0.16, 0.86, (x, 3.7, 1.4), (60, 44, 32), SP, axis="x")
        b(t, "Pouch", (0.5, 1.2, 1.0), (x * 1.5, 1.0, 1.5), (110, 92, 62), "Fabric")
    cy(t, "Pot", 0.7, 0.9, (1.6, 2.3, 1.9), (150, 152, 154), "Metal")
    cy(t, "Pan", 0.14, 1.1, T(-1.62, 2.3, 1.6) * RZ(84), IRON, "Metal")
    b(t, "Handle", (0.14, 0.9, 0.2), (-1.6, 1.4, 1.6), IRON, "Metal")
    b(t, "Rifle", (0.16, 3.4, 0.2), T(-0.7, 2.3, 2.34) * RZ(12), (120, 76, 44), "Wood")
    cy(t, "Barrel", 1.4, 0.12, T(-1.06, 4.2, 2.34) * RZ(12), IRON)


def cart(root):
    """the shop of the trader; the counter looks along -Z"""
    m = root.add(Node("Model", "cart"))
    plank, dark = (134, 92, 56), (92, 62, 38)
    m.box("Body", (9, 0.4, 4), (0, 1.7, 0), plank, "WoodPlanks")
    for x in (-4.3, 4.3):
        m.box("Side", (0.4, 2.2, 4), (x, 2.8, 0), plank, "WoodPlanks")
        m.box("Post", (0.36, 9, 0.36), (x, 6, -1.7), dark, "Wood")
        m.box("Post", (0.36, 9.8, 0.36), (x, 6.4, 1.7), dark, "Wood")
    m.box("Front", (9, 2.0, 0.3), (0, 2.8, -2), plank, "WoodPlanks")
    m.box("Counter", (9.8, 0.3, 1.8), (0, 3.95, -2.2), dark, "Wood")
    m.box("Back", (8.6, 7.4, 0.3), (0, 5.4, 1.8), plank, "WoodPlanks")
    for z in (-1.3, 1.3):
        m.cyl("Axle", 10.4, 0.3, (0, 1.4, z), IRON, "Metal", axis="x")
        for x in (-4.9, 4.9):
            m.cyl("Tyre", 0.7, 2.8, (x, 1.4, z), (34, 34, 36), SP, axis="x")
            m.cyl("Rim", 0.76, 1.5, (x, 1.4, z), (170, 60, 46), "Metal", axis="x", solid=False)
            m.cyl("Hub", 0.84, 0.5, (x, 1.4, z), STEEL, "Metal", axis="x", solid=False)
    # the striped roof
    for i in range(8):
        x = -4.55 + i * 1.3
        m.box("Roof", (1.3, 0.16, 6.2), T(x, 10.9, -0.7) * RX(-9), (176, 50, 42) if i % 2 == 0 else (226, 216, 190), "Fabric", solid=False)
        m.box("Fringe", (1.3, 0.8, 0.1), T(x, 10.0, -3.74) * RX(4), (176, 50, 42) if i % 2 == 0 else (226, 216, 190), "Fabric", solid=False)
    s = m.box("Sign", (6.2, 1.4, 0.24), (0, 9.0, -3.2), (44, 32, 24), "Wood", solid=False)
    s.sign("Front", [label("СКУПЩИК", 0.05, 0.08, 0.9, 0.84, (250, 200, 84))], glow=0.9)
    for x in (-2.8, 2.8):
        m.rod("Rope", (x, 9.7, -3.2), (x, 10.4, -3.2), 0.1, (150, 130, 96), "Fabric", solid=False)
    # lamps on a cord
    for i in range(7):
        x = -4.2 + i * 1.4
        lamp = m.ball("Bulb", 0.4, (x, 9.7 - abs(i % 2) * 0.24, -2.5), (255, 206, 120), "Neon", solid=False, shadow=False)
        if i in (1, 5):
            lamp.light("PointLight", (255, 196, 110), 1.3, 18)
    # goods
    for y in (5.2, 7.2):
        m.box("Shelf", (8.2, 0.2, 1.3), (0, y, 1.1), dark, "Wood", solid=False)
    rnd = random.Random(7)
    colors = ((196, 60, 44), (62, 116, 72), (222, 176, 60), (70, 110, 170), (150, 80, 150), (230, 226, 214))
    for y in (5.3, 7.3):
        x = -3.8
        while x < 3.8:
            c = colors[rnd.randrange(6)]
            k = rnd.random()
            if k < 0.4:
                m.cyl("Tin", 0.9, 0.7, (x, y + 0.45, 1.0), c, "Metal", solid=False, shadow=False)
            elif k < 0.7:
                m.cyl("Bottle", 0.9, 0.5, (x, y + 0.45, 1.1), c, "Glass", solid=False, shadow=False)
                m.cyl("Neck", 0.4, 0.2, (x, y + 1.1, 1.1), c, "Glass", solid=False, shadow=False)
            else:
                m.box("Box", (0.8, 0.8, 0.8), T(x, y + 0.4, 1.1) * RY(rnd.uniform(-20, 20)), c, "Fabric", solid=False, shadow=False)
            x += 0.95
    m.box("Scale", (0.9, 0.5, 0.7), (3.4, 4.35, -2.3), (60, 120, 90), "Metal", solid=False)
    m.box("Plate", (1.2, 0.08, 0.9), (3.4, 4.7, -2.3), STEEL, "Metal", solid=False)
    m.box("Cash", (1.3, 0.7, 0.9), (-3.2, 4.45, -2.2), (150, 46, 40), "Metal", solid=False)
    m.box("Keys", (1.0, 0.1, 0.4), T(-3.2, 4.85, -2.36) * RX(20), (230, 226, 214), SP, solid=False)
    for i, c in enumerate(((250, 196, 52), (250, 196, 52), (230, 170, 40))):
        m.cyl("Coins", 0.3 + i * 0.12, 0.4, (-1.7 + i * 0.46, 4.25 + i * 0.06, -2.4), c, "Metal", solid=False, shadow=False)
    # crates and sacks round the cart
    for x, z, k, a in ((6.6, -0.6, 2.4, 14), (6.9, 1.9, 2, -20), (-6.8, 0.4, 2.2, 24)):
        m.box("Crate", (k, k, k), T(x, k / 2, z) * RY(a), plank, "WoodPlanks")
        m.box("Lid", (k + 0.16, 0.2, k + 0.16), T(x, k + 0.02, z) * RY(a), dark, "Wood", solid=False)
    for x, z in ((-6.4, -2), (-7.6, -1.1)):
        m.ball("Sack", 1.7, (x, 0.7, z), (176, 154, 112), "Fabric", solid=False)
        m.box("Knot", (0.5, 0.5, 0.5), (x, 1.66, z), (150, 126, 88), "Fabric", solid=False)
    m.box("Rug", (8, 0.08, 4.4), (0, 0.06, -5.2), (146, 44, 42), "Fabric", solid=False, shadow=False)
    m.box("Rug", (7, 0.08, 3.4), (0, 0.09, -5.2), (206, 160, 84), "Fabric", solid=False, shadow=False)
    m.box("Rug", (6.4, 0.08, 2.8), (0, 0.12, -5.2), (120, 34, 40), "Fabric", solid=False, shadow=False)


def drop(root):
    m = root.add(Node("Model", "drop"))
    c = (92, 104, 66)
    m.box("Box", (5, 3.6, 5), (0, 2.1, 0), c, "Metal")
    for y in (0.5, 3.8):
        m.box("Frame", (5.3, 0.4, 5.3), (0, y, 0), shade(c, -0.4), "Metal")
    for x in (-2.55, 2.55):
        for z in (-2.55, 2.55):
            m.box("Corner", (0.4, 3.6, 0.4), (x, 2.1, z), shade(c, -0.4), "Metal", solid=False)
    for face, at, size in (("Back", (0, 2.2, 2.52), (3.4, 1.6, 0.06)), ("Front", (0, 2.2, -2.52), (3.4, 1.6, 0.06))):
        m.box("Label", size, at, (230, 226, 210), SP, solid=False).sign(face, [label("ПОМОЩЬ", 0.05, 0.08, 0.9, 0.84, (180, 44, 40))], glow=0.3)
    for x in (-1.5, 1.5):
        m.box("Belt", (0.4, 3.7, 5.2), (x, 2.12, 0), (214, 120, 40), "Fabric", solid=False)
    m.cyl("Flare", 0.8, 0.3, (0, 4.4, 0), (255, 70, 50), "Neon", solid=False, shadow=False).light("PointLight", (255, 80, 60), 2, 30)
    p = m.model("Parachute")
    for k, (d, y) in enumerate(((13, 15), (11.6, 16.6), (8.4, 17.9), (4.4, 18.7))):
        p.cyl("Cloth", 1.7 - k * 0.2, d, (0, y, 0), (214, 78, 46) if k % 2 == 0 else (232, 226, 208), "Fabric", solid=False)
    for x in (-1, 1):
        for z in (-1, 1):
            p.rod("Rope", (x * 2.4, 4, z * 2.4), (x * 4.4, 14.4, z * 4.4), 0.12, (200, 190, 160), "Fabric", solid=False, shadow=False)


def helicopter(root):
    m = root.add(Node("Model", "helicopter"))
    c, d = (82, 96, 70), (52, 60, 46)
    m.box("Body", (6.4, 6, 14), (0, 4.6, 0), c, "Metal")
    m.box("Roof", (4.6, 1.4, 11), (0, 8.2, 0.6), d, "Metal")
    m.wedge("Nose", (6.4, 4, 4.4), T(0, 5.6, -9.2), (120, 170, 190), "Glass", refl=0.1)
    m.box("Chin", (6.4, 2, 4.4), (0, 2.6, -9.2), c, "Metal")
    for s in (-1, 1):
        m.box("Window", (0.1, 2, 2.6), (s * 3.24, 5.8, -4.6), (120, 170, 190), "Glass", solid=False)
        m.box("Door", (0.1, 4.4, 4.6), (s * 3.24, 4.4, 1.4), (24, 26, 26), SP, solid=False)
        p = m.box("Cross", (0.12, 2, 2), (s * 3.24, 5.4, 5.4), (230, 226, 214), SP, solid=False)
        p.sign("Right" if s > 0 else "Left", [label("365", 0.05, 0.15, 0.9, 0.7, (180, 44, 40))], glow=0.4)
        m.rod("Skid", (s * 3.4, 0.3, -7), (s * 3.4, 0.3, 6), 0.5, IRON)
        for z in (-4, 3.4):
            m.rod("Leg", (s * 3.4, 0.4, z), (s * 2.6, 1.8, z), 0.36, IRON, solid=False)
    m.box("Tail", (2, 2.2, 14), T(0, 6.4, 13) * RX(3), c, "Metal")
    m.box("Fin", (0.5, 5, 2.6), T(0, 9.4, 19.4) * RX(-18), d, "Metal", solid=False)
    m.box("Wing", (7, 0.3, 1.8), (0, 7, 18.4), d, "Metal", solid=False)
    m.cyl("Mast", 1.8, 0.8, (0, 9.6, 0), IRON)
    r = m.model("Rotor", T(0, 10.6, 0))
    r.cyl("Hub", 0.6, 2, (0, 0, 0), IRON, solid=False)
    for a in (0, 90):
        r.box("Blade", (30, 0.16, 1.3), RY(a), DARK, "Metal", solid=False)
    m.ball("Lamp", 0.7, (0, 1.4, -10.4), (255, 250, 220), "Neon", solid=False, shadow=False).light("SpotLight", (255, 244, 214), 5, 60, angle=70, face="Front")
    m.ball("Blink", 0.5, (0, 5.2, 20.6), (255, 50, 40), "Neon", solid=False, shadow=False)


def build():
    z, p = Node("Folder", "Zombies"), Node("Folder", "Figures")
    zombies(z)
    boss(z)
    for f in (survivor, trader, cart, drop, helicopter):
        f(p)
    return z, p


if __name__ == "__main__":
    from scene import walk
    for r in build():
        print({n.name: sum(1 for x in walk(n)) for n in r.children})
