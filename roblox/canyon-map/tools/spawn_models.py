"""Stalls of the five shops and the six pull-up bars of the spawn area. Used by farm.py.

A stall: origin on the ground in the middle, the front with the counter looks to -Z, about 17 x 9 studs, 15 studs high.
put(weapon, x, y, z, k, rot) places a real model of gear.py as goods.
A bar: two posts at x = +-3.7, the crossbar at y = 8.7; the player hangs behind it (z < 0), so the space between the posts stays empty.
"""
import json
import math
import os

import winter_models as W
from kit import PI, dk, lt
from rbx import CF, RX, RY, RZ, T, part

INK = (34, 30, 48)
WOOD, WOOD_D, WOOD_L = (150, 92, 54), (98, 60, 40), (196, 134, 82)
GOLD, GOLD_D = (255, 206, 72), (214, 146, 40)
STONE, STONE_D, STONE_L = (124, 132, 154), (86, 92, 114), (168, 176, 196)
STEEL, STEEL_D = (166, 178, 204), (74, 82, 108)
WHITE = (250, 250, 252)
SIDE = RY(-PI / 2)                                   # turns the flat side of a weapon to the player


def cyl(m, length, d, pos, color, rot=None, neon=False, name="Block"):
    """cylinder; without a turn it stands upright"""
    k = m.k
    cf = m.cf * T(*(v * k for v in pos)) * (rot or CF()) * RZ(PI / 2)
    return part(m.node, name, (length * k, d * k, d * k), cf, color, collide=False, neon=neon, shape="Cylinder")


FIX = {}                                             # model -> { number of a part: how much bigger it is }, see flicker_fix.py
if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "flicker_fix.json")):
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "flicker_fix.json"), encoding="utf-8") as _f:
        FIX = json.load(_f)


def own_parts(node):
    return [q for q in node.children if q.cls != "Model" and q.name != "Goods"]


def separate(node, name):
    """two faces of different colours in one plane would flicker: such parts are made a hair bigger"""
    parts = own_parts(node)
    for i, d in FIX.get(name, {}).items():
        if int(i) < len(parts):
            p = parts[int(i)]
            p.props["size"] = tuple(v + d for v in p.props["size"])


def seg(m, points, sizes, color, second=None, z=0.0, depth=None, neon=False):
    """bent bar in the x-y plane"""
    for i in range(len(points) - 1):
        (x0, y0), (x1, y1) = points[i], points[i + 1]
        s = sizes[i] if isinstance(sizes, (list, tuple)) else sizes
        L = math.hypot(x1 - x0, y1 - y0) + s * 0.4
        m.b((s, L, depth or s), ((x0 + x1) / 2, (y0 + y1) / 2, z + 0.05 * (i % 2)), second if second and i % 2 else color,
            rot=RZ(-math.atan2(x1 - x0, y1 - y0)), plain=True, neon=neon)


def lantern(m, x, y, z, color=(255, 214, 120), frame=INK):
    m.b((0.16, 0.9, 0.16), (x, y + 1.5, z), frame, plain=True)
    m.b((1.15, 0.3, 1.15), (x, y + 0.95, z), frame, plain=True)
    m.b((0.8, 1.15, 0.8), (x, y + 0.25, z), color, neon=True)
    m.b((1.15, 0.3, 1.15), (x, y - 0.45, z), frame, plain=True)
    for sx in (-0.48, 0.48):
        for sz in (-0.48, 0.48):
            m.b((0.2, 1.2, 0.2), (x + sx, y + 0.25, z + sz), frame, plain=True)


def barrel(m, x, z, color=WOOD, band=STEEL_D, h=2.8, y=0.0):
    for i, (d, dy) in enumerate(((2.0, 0.14), (2.35, 0.5), (2.0, 0.86))):
        cyl(m, h * 0.36, d, (x, y + h * dy, z), color if i != 1 else lt(color, 0.12))
    for dy in (0.31, 0.69):
        cyl(m, 0.24, 2.46, (x, y + h * dy, z), band)


def flat_gems(m, n, y, z, color, gap=1.15, s=0.62):
    """small shining stones that show the level"""
    for i in range(n):
        m.b((s, s, 0.4), ((i - (n - 1) / 2) * gap, y, z), color, rot=RZ(PI / 4), neon=True)


def deck(m, main, edge):
    """steps and floor of a stall"""
    m.b((18.4, 0.5, 10.6), (0, 0.25, 0.6), dk(edge, 0.1))
    m.b((17.4, 0.5, 9.6), (0, 0.7, 0.8), main)


def shelves(m, back, wood, light=None):
    m.b((15.0, 9.4, 0.6), (0, 5.6, 5.0), back, plain=True)
    for y in (6.0, 9.3):
        m.b((14.6, 0.4, 2.0), (0, y, 3.9), wood, plain=True)
        m.b((14.7, 0.22, 0.22), (0, y + 0.04, 2.85), GOLD, plain=True)
        for x in (-6.8, 0, 6.8):
            m.b((0.4, 0.9, 1.3), (x, y - 0.6, 4.1), dk(wood, 0.25), plain=True)
        if light:
            m.b((14.2, 0.16, 0.24), (0, y - 0.3, 3.2), light, neon=True)


def snow_caps(m, spots):
    for i, (w, x, y, z, d) in enumerate(spots):
        m.b((w, 0.55, d), (x, y, z), W.SNOW, plain=True, name="Snow")


# ---------------------------------------------------------------- shops
def arrow(m, x, y, z, length, rot, feather, thick=0.34):
    """an arrow with the head up; x, y, z is its middle"""
    ux, uy = -math.sin(rot), math.cos(rot)
    def at(d): return (x + ux * d, y + uy * d, z)
    m.b((thick, length, thick), at(0), WOOD_L, rot=RZ(rot), plain=True)
    m.b((thick * 2.5, thick * 2.5, thick * 1.2), at(length / 2), STEEL, rot=RZ(rot + PI / 4), plain=True)
    for i in range(3):
        m.b((thick * 3.0, thick * 0.8, thick * 0.7), at(-length / 2 + thick * (0.7 + i * 1.3)), feather if i % 2 == 0 else WHITE, rot=RZ(rot), plain=True)


def weapon_stall(m, put, guns, color):
    """armoury: stone pillars with fires, a tiled roof with a shield, racks with guns, a target and a forge"""
    c, c2 = color, dk(color, 0.35)
    deck(m, STONE, STONE_D)
    for i in range(7):                                                 # planks of the floor
        m.b((2.3, 0.16, 6.6), (-7.05 + i * 2.35, 1.0, 1.4), WOOD if i % 2 else dk(WOOD, 0.1), plain=True)
    # counter: iron frame, three blue shields between golden nails
    m.b((14.6, 3.1, 2.4), (0, 2.5, -2.2), WOOD_D)
    m.b((15.2, 0.5, 3.0), (0, 1.15, -2.2), STEEL_D, plain=True)
    for x in (-7.2, -2.45, 2.45, 7.2):
        m.b((0.7, 3.0, 0.5), (x, 2.7, -3.5), STEEL_D, plain=True)
        for y in (1.8, 3.6):
            m.b((0.36, 0.36, 0.2), (x, y, -3.8), GOLD, rot=RZ(PI / 4), plain=True)
    for x in (-4.8, 0, 4.8):
        for k, col, z in ((1.0, GOLD, -3.45), (0.8, c, -3.55), (0.4, WHITE, -3.65)):
            m.b((2.4 * k, 1.5 * k, 0.4), (x, 3.0, z), col, plain=True)
            m.b((1.7 * k, 1.7 * k, 0.38), (x, 2.28 + 0.12 * (1 - k), z), col, rot=RZ(PI / 4), plain=True)
    m.b((16.2, 0.55, 3.7), (0, 4.3, -2.3), STEEL_D, plain=True)
    m.b((15.6, 0.4, 3.2), (0, 4.65, -2.3), WOOD_L, plain=True)
    # stone pillars with a fire on each front one
    for sx in (-1, 1):
        for z, h in ((-3.3, 11.2), (4.7, 12.6)):
            for i in range(5):
                m.b((1.7 if i % 2 else 1.5, h / 5, 1.7 if i % 2 else 1.5), (sx * 8.0, 0.95 + h / 5 * (i + 0.5), z), STONE if i % 2 else STONE_L, plain=True)
        m.b((2.1, 0.5, 2.1), (sx * 8.0, 11.0, -3.3), STEEL_D, plain=True)
        m.b((0.4, 0.4, 1.0), (sx * 8.0, 6.0, -4.5), STEEL_D, plain=True)
        m.b((1.1, 0.5, 1.1), (sx * 8.0, 6.3, -5.1), STEEL_D, plain=True)
        for s, y, col in ((0.85, 6.9, (255, 104, 40)), (0.6, 7.45, (255, 170, 56)), (0.32, 7.95, (255, 236, 140))):
            m.b((s, 0.7, s), (sx * 8.0, y, -5.1), col, rot=RY(PI / 4), neon=True)
    # roof: rows of tiles going down to the front, a crenellated edge
    slope = math.atan2(3.4, 10.4)
    for j in range(5):
        z, y = 5.2 - j * 2.35, 14.6 - j * 0.77
        for i in range(8):
            t = ((i + j) % 3) * 0.09
            m.b((2.42, 0.6, 2.75), (-8.47 + i * 2.42, y + (i % 2) * 0.05, z), (lt(c, t) if j % 2 else dk(c, t + 0.06)), rot=RX(-slope), plain=True, name="Roof")
    m.b((20.0, 0.7, 0.8), (0, 15.1, 6.5), GOLD_D, plain=True)
    m.b((20.2, 0.9, 0.7), (0, 10.55, -5.75), STEEL_D, plain=True)
    for i in range(9):
        m.b((1.2, 0.9, 0.8), (-9.0 + i * 2.25, 11.4, -5.75), STONE if i % 2 else STONE_L, plain=True)
    for i in range(10):
        m.b((0.36, 0.36, 0.2), (-9.0 + i * 2.0, 10.55, -6.12), GOLD, rot=RZ(PI / 4), plain=True)
    snow_caps(m, [(5.2, -5.4, 15.3, 5.0, 2.2), (4.0, 1.6, 15.3, 4.9, 1.9), (3.4, 7.4, 15.25, 5.0, 2.4)])
    # big golden shield over the middle
    for k, col, z in ((1.0, GOLD, -6.0), (0.82, c, -6.12), (0.62, c2, -6.24)):
        m.b((4.6 * k, 2.6 * k, 0.7), (0, 12.6, z), col, plain=True)
        m.b((3.26 * k, 3.26 * k, 0.66), (0, 11.3 + 0.3 * (1 - k), z), col, rot=RZ(PI / 4), plain=True)
    for s in (-1, 1):                                                  # two crossed arrows on it
        arrow(m, 0, 12.0, -6.72 - 0.2 * (s > 0), 3.2, s * 0.7, GOLD, 0.3)
    # back wall with the goods on racks
    shelves(m, dk(c, 0.62), WOOD, lt(c, 0.3))
    bow, crossbow, snow, shotgun, flame, blaster, laser, dragon = guns
    for i, w in enumerate((crossbow, snow, flame)):
        put(w, -4.7 + i * 4.8, 6.0 if w is snow else 6.5, 3.0, 0.92 if w is snow else 1.0, SIDE)
    put(laser, -3.4, 9.9, 3.2, 1.0, SIDE)
    put(blaster, 3.4, 9.9, 3.2, 1.0, SIDE)
    # the counter: a shotgun on a stand and a target with an arrow
    for x in (0.6, 5.0):
        m.b((0.4, 0.9, 1.2), (x, 5.25, -2.6), INK, plain=True)
    put(shotgun, 2.9, 6.1, -2.7, 1.55, SIDE)
    for s in (-1, 1):
        m.b((0.4, 3.4, 0.4), (-5.0 + s * 1.0, 6.1, -2.2), WOOD_D, rot=RZ(s * 0.24), plain=True)
    for k, col, z in ((3.3, WHITE, 0), (2.55, (226, 62, 58), -0.1), (1.75, WHITE, -0.2), (0.95, (226, 62, 58), -0.3)):
        cyl(m, 0.4, k, (-5.0, 7.0, -2.7 + z), col, rot=RX(PI / 2))
    m.b((0.2, 0.2, 1.7), (-4.8, 7.15, -3.9), WOOD_L, plain=True)
    m.b((0.7, 0.16, 0.5), (-4.8, 7.15, -4.6), GOLD, plain=True)
    m.b((0.16, 0.7, 0.5), (-4.8, 7.15, -4.6), GOLD, plain=True)
    # forge with a chimney on the left side, a barrel with arrows on the right one
    m.b((3.6, 4.6, 4.4), (-10.6, 2.3, 2.6), STONE_D)
    m.b((3.0, 3.4, 3.6), (-10.6, 6.2, 2.8), STONE)
    m.b((1.9, 5.4, 1.9), (-10.6, 10.4, 3.2), STONE_D, plain=True)
    m.b((2.5, 0.6, 2.5), (-10.6, 13.2, 3.2), STONE_L, plain=True)
    m.b((2.4, 1.9, 0.5), (-10.6, 2.9, 0.35), INK, plain=True)
    for i, col in enumerate(((255, 96, 40), (255, 160, 52), (255, 226, 120))):
        m.b((1.7 - i * 0.5, 1.3 - i * 0.3, 0.5), (-10.6, 2.65 - i * 0.12, 0.2 - i * 0.12), col, neon=True)
    barrel(m, 10.7, -0.6)
    for i, (dx, r) in enumerate(((-0.5, 0.22), (0.1, -0.12), (0.6, -0.3))):
        arrow(m, 10.7 + dx, 4.0, -0.75 + i * 0.42, 3.4, r + PI, ((226, 62, 58), GOLD, (92, 200, 110))[i], 0.24)
    lantern(m, 0, 8.6, -4.6, (150, 226, 255))


def bait_stall(m, put, baits, color):
    """sweet shop: a round striped tent, sloping boxes of food, jars, candies on both sides"""
    c, pink, cream, mint = color, (255, 142, 196), (255, 244, 226), (120, 226, 190)
    deck(m, (255, 214, 232), dk(c, 0.25))
    for i in range(6):
        m.b((2.6, 0.14, 6.4), (-6.5 + i * 2.6, 1.0, 1.5), cream if i % 2 else (250, 224, 214), plain=True)
    # counter like a wafer with cream running down
    m.b((14.6, 3.2, 2.4), (0, 2.55, -2.2), (232, 176, 112))
    for x in range(8):
        m.b((0.3, 2.9, 0.3), (-6.65 + x * 1.9, 2.5, -3.5), (196, 134, 78), plain=True)
    for y in (1.7, 3.0):
        m.b((14.4, 0.3, 0.3), (0, y, -3.47), (196, 134, 78), plain=True)
    m.b((16.4, 0.7, 3.8), (0, 4.4, -2.3), pink, plain=True)
    for i in range(11):
        h = (0.9, 1.7, 1.1, 2.1, 0.8)[i % 5]
        m.b((1.44, h, 0.4), (-7.35 + i * 1.47, 4.2 - h / 2, -4.2), pink, plain=True)
        m.b((1.0, 0.7, 0.38), (-7.35 + i * 1.47, 4.2 - h - 0.15, -4.2), pink, plain=True)
    # posts like candy sticks
    for sx in (-1, 1):
        for z, h in ((-3.5, 9.6), (4.7, 9.6)):
            for i in range(8):
                m.b((1.15, h / 8, 1.15), (sx * 7.8, 0.95 + h / 8 * (i + 0.5), z), WHITE if i % 2 else c, rot=RY(i * 0.2), plain=True)
    # the tent: rounds of coloured pieces going up to a golden ball
    n = 16
    for r, y, h, tilt in ((9.3, 11.0, 4.6, 0.62), (6.0, 13.4, 4.2, 0.50), (2.9, 15.0, 3.6, 0.36)):
        for i in range(n):
            a = 2 * PI * i / n
            w = 2 * r * math.tan(PI / n) + 0.24
            m.b((w, 0.6, h), (math.sin(a) * (r - h * 0.33), y, 0.6 + math.cos(a) * (r - h * 0.33) * 0.72), c if i % 2 else WHITE, rot=RY(a) * RX(tilt), plain=True, name="Tent")
    for i in range(n * 2):                                             # scallops with balls
        a = 2 * PI * (i + 0.5) / (n * 2)
        x, z = math.sin(a) * 9.55, 0.6 + math.cos(a) * 9.55 * 0.72
        m.b((1.75, 1.7 + 0.12 * (i % 2), 0.4), (x, 9.3, z), (pink if i % 2 else cream), rot=RY(a), plain=True, name="Tent")
        if i % 2 == 0:
            m.b((0.62, 0.62, 0.62), (x * 1.01, 8.2, z), (255, 222, 110), rot=RY(a + PI / 4), neon=True)
    m.b((1.9, 1.1, 1.9), (0, 16.2, 0.6), GOLD, plain=True)
    m.b((1.3, 1.3, 1.3), (0, 17.1, 0.6), (255, 236, 150), rot=RY(PI / 4), neon=True)
    snow_caps(m, [(3.6, -3.0, 14.75, 2.4, 2.0), (2.8, 3.4, 14.6, 2.2, 1.8)])
    # shelves with jars and the best baits
    shelves(m, (122, 70, 160), (255, 196, 222), (255, 200, 240))
    for i, k in enumerate((6, 7, 8, 9)):
        put(baits[k], -5.4 + i * 3.6, 6.4, 3.4, 1.35, SIDE)
    for i, col in enumerate(((255, 96, 120), (255, 214, 90), (120, 226, 255), (150, 236, 120), (255, 150, 220))):
        x = -5.6 + i * 2.8
        cyl(m, 1.7, 1.6, (x, 10.4, 3.7), (236, 246, 255))
        cyl(m, 1.1, 1.66, (x, 10.15, 3.7), col)
        cyl(m, 0.36, 1.3, (x, 11.4, 3.7), GOLD)
    # sloping boxes with food on the counter
    for x, col, k in ((-5.0, (236, 92, 92), 1), (0, (92, 176, 250), 4), (5.0, (110, 206, 110), 3)):
        m.b((4.3, 0.5, 3.0), (x, 5.35, -2.5), col, rot=RX(-0.28), plain=True)
        for sx in (-1, 1):
            m.b((0.35, 1.1, 2.9), (x + sx * 2.0, 5.71, -2.5), dk(col, 0.2), rot=RX(-0.28), plain=True)
        m.b((4.4, 1.0, 0.35), (x, 5.25, -4.0), dk(col, 0.2), rot=RX(-0.28), plain=True)
        m.b((1.7, 0.7, 0.2), (x, 5.2, -4.3), cream, rot=RX(-0.28), plain=True)
        put(baits[k], x - 0.9, 5.9, -2.9, 0.95, SIDE)
        put(baits[k], x + 1.0, 6.2, -2.0, 0.95, SIDE)
    # lollipops and ice cream on the sides
    for sx, a, b in ((-1, pink, WHITE), (1, mint, WHITE)):
        x = sx * 10.9
        m.b((2.4, 0.8, 2.4), (x, 0.4, -2.4), cream, plain=True)
        m.b((0.5, 6.4, 0.5), (x, 3.9, -2.4), WHITE, plain=True)
        for i in range(12):
            t = 2 * PI * i / 12
            m.b((1.35, 2.2, 0.8), (x + math.sin(t) * 1.25, 8.4 + math.cos(t) * 1.25, -2.4 + 0.02 * (i % 2)), a if i % 2 else b, rot=RZ(-t), plain=True)
        m.b((1.3, 1.3, 1.0), (x, 8.4, -2.4), a, rot=RZ(PI / 4), plain=True)
        m.b((1.8, 0.5, 0.5), (x, 5.3, -2.7), GOLD, plain=True)
        m.b((3.0, 2.2, 3.0), (sx * 10.8, 1.1, 2.4), (190, 128, 82))
        for i, (dx, dz) in enumerate(((-0.7, -0.6), (0.7, -0.5), (0, 0.7), (0.1, 0))):
            col = ((255, 110, 130), (255, 214, 90), (150, 120, 240), (120, 214, 110))[(i + (sx > 0)) % 4]
            m.b((1.2, 1.2, 1.2), (sx * 10.8 + dx, 2.6 + 0.5 * (i == 3), 2.4 + dz), col, rot=RY(i * 0.5) * RX(0.3), plain=True)


def rope_stall(m, put, ropes, color):
    """a small pier: masts, a patched sail, a wheel, an anchor and coils of rope"""
    c, NAVY, SAIL = color, (46, 72, 130), (252, 246, 232)
    deck(m, WOOD, WOOD_D)
    for i in range(7):
        m.b((2.3, 0.16, 6.6), (-7.05 + i * 2.35, 1.0, 1.4), WOOD_L if i % 2 else dk(WOOD_L, 0.1), plain=True)
    # counter: side of a boat with a red line and portholes
    m.b((15.0, 3.0, 2.4), (0, 2.5, -2.2), NAVY)
    m.b((15.4, 0.6, 2.7), (0, 1.5, -2.2), c, plain=True)
    m.b((15.4, 0.4, 2.7), (0, 3.5, -2.2), WHITE, plain=True)
    for x in (-5, 0, 5):
        cyl(m, 0.4, 1.9, (x, 2.5, -3.5), GOLD, rot=RX(PI / 2))
        cyl(m, 0.5, 1.35, (x, 2.5, -3.55), (150, 226, 255), rot=RX(PI / 2))
    m.b((16.4, 0.6, 3.8), (0, 4.35, -2.3), WOOD_D, plain=True)
    m.b((15.9, 0.35, 3.3), (0, 4.72, -2.3), WOOD_L, plain=True)
    # masts with rope around them
    for sx in (-1, 1):
        for z, h in ((-3.5, 12.4), (4.7, 14.6)):
            cyl(m, h, 1.15, (sx * 7.8, h / 2 + 0.9, z), WOOD)
            for y in (3.2, 3.6, 4.0, 8.6, 9.0):
                cyl(m, 0.3, 1.5, (sx * 7.8, y + 0.9, z), (232, 200, 140))
            cyl(m, 0.7, 1.6, (sx * 7.8, h + 1.0, z), GOLD)
    # sail: wide waves of cloth with patches
    n = 8
    for i in range(n):
        x = -9.1 + i * 2.6
        col = c if i % 2 == 0 else SAIL
        for j in range(4):
            sag = (0.0, -0.75, -0.8, -0.15)[j]
            m.b((2.6, 0.5, 3.2), (x, 14.3 - j * 1.0 + sag, 5.0 - j * 3.0), col, rot=RX(-0.32 + (0.12, 0.10, -0.08, -0.16)[j]), plain=True, name="Sail")
        m.b((2.6, 1.7, 0.5), (x, 9.75, -5.5), col, plain=True, name="Sail")
        m.b((1.84, 1.84, 0.46), (x, 8.95, -5.5), col, rot=RZ(PI / 4), plain=True, name="Sail")
    m.b((21.2, 0.6, 0.7), (0, 10.75, -5.5), WOOD_D, plain=True)
    m.b((21.2, 0.7, 0.8), (0, 14.95, 6.4), WOOD_D, plain=True)
    m.b((1.8, 0.3, 1.6), (-3.6, 13.15, 1.2), NAVY, rot=RX(-0.3) * RY(0.3), plain=True)
    m.b((1.5, 0.3, 1.5), (4.4, 12.5, -0.6), (255, 206, 90), rot=RX(-0.3) * RY(-0.4), plain=True)
    snow_caps(m, [(4.8, -5.6, 15.05, 4.8, 2.6), (3.8, 0.6, 15.0, 4.9, 2.0), (4.4, 6.4, 15.05, 4.8, 2.8)])
    # ship's wheel over the counter
    for i in range(12):
        t = 2 * PI * i / 12
        m.b((0.62, 1.12, 0.5 + 0.1 * (i % 2)), (math.sin(t) * 1.75, 12.0 + math.cos(t) * 1.75, -6.0), WOOD if i % 2 else GOLD_D, rot=RZ(-t + PI / 2), plain=True)
    for i in range(4):
        m.b((0.36, 5.4, 0.4), (0, 12.0, -6.0 - 0.01 * i), WOOD_L, rot=RZ(i * PI / 4), plain=True)
    cyl(m, 0.8, 1.2, (0, 12.0, -6.05), GOLD, rot=RX(PI / 2))
    # goods
    shelves(m, (44, 60, 104), WOOD, (150, 220, 255))
    for i, k in enumerate((2, 3, 5, 7)):
        put(ropes[k], -5.37 + i * 3.6, 6.81, 3.31 + 0.31 * (i % 2), 1.03, SIDE)
    for x, k in ((-4.8, 2), (0.2, 6), (5.0, 3)):                       # drums of rope
        a, b = ((248, 248, 252), (64, 124, 214)) if k == 2 else ((255, 128, 40), (90, 46, 48)) if k == 6 else ((92, 176, 72), (52, 122, 60))
        cyl(m, 0.3, 3.0, (x, 5.05, -2.4), WOOD_D)
        for i in range(5):
            cyl(m, 0.36, 2.3 + 0.12 * (i % 2), (x, 5.35 + i * 0.36, -2.4), a if i % 2 else b)
        cyl(m, 0.3, 3.0, (x, 7.1, -2.4), WOOD_D)
        cyl(m, 0.5, 0.8, (x, 7.4, -2.4), GOLD)
    # anchor and a lifebuoy on the sides, a barrel and a heap of rope
    m.b((2.6, 1.0, 2.6), (-11.0, 0.5, -2.4), STONE, plain=True)
    m.b((0.7, 6.0, 0.7), (-11.0, 4.0, -2.4), STEEL_D, rot=RZ(0.12), plain=True)
    m.b((3.4, 0.6, 0.6), (-10.75, 5.9, -2.4), WOOD, rot=RZ(0.12), plain=True)
    seg(m, ((-13.2, 3.1), (-12.6, 1.9), (-11.2, 1.35), (-9.8, 2.2), (-9.4, 3.4)), 0.72, STEEL_D, z=-2.4)
    for i in range(8):
        t = 2 * PI * i / 8
        m.b((0.3, 0.62, 0.4), (-10.6 + math.sin(t) * 0.6, 7.5 + math.cos(t) * 0.6, -2.4), STEEL_D, rot=RZ(-t + PI / 2), plain=True)
    barrel(m, 11.0, 2.6, NAVY, GOLD_D)
    for i in range(4):
        cyl(m, 0.46, 3.0 - i * 0.45, (10.9, 0.25 + i * 0.44, -1.8), (232, 200, 140) if i % 2 else (206, 168, 106))
    for i in range(12):
        t = 2 * PI * i / 12
        m.b((0.8, 1.05, 0.7), (8.9 + 0.02 * (i % 2), 6.8 + math.cos(t) * 1.35, 0.8 + math.sin(t) * 1.35), c if i % 3 == 0 else WHITE, rot=RX(t + PI / 2), plain=True)
    lantern(m, 5.4, 8.0, -4.6)
    lantern(m, -5.4, 8.0, -4.6)


def money_stall(m, put, guns, color):
    """buying-up of weapons: a small bank with columns, a safe, scales and heaps of coins"""
    c, MARBLE = color, (240, 240, 246)
    deck(m, (214, 220, 232), (150, 160, 184))
    m.b((15.0, 3.1, 2.4), (0, 2.5, -2.2), dk(c, 0.45))
    for x in (-5, 0, 5):
        m.b((3.8, 2.0, 0.4), (x, 2.5, -3.45), dk(c, 0.25), plain=True)
        m.b((0.95, 0.95, 0.4), (x, 2.5, -3.65), GOLD, rot=RZ(PI / 4), plain=True)
    m.b((16.4, 0.6, 3.8), (0, 4.35, -2.3), GOLD_D, plain=True)
    m.b((15.9, 0.35, 3.3), (0, 4.72, -2.3), MARBLE, plain=True)
    for sx in (-1, 1):
        for z in (-3.4, 4.7):
            m.b((1.9, 0.6, 1.9), (sx * 7.8, 1.2, z), MARBLE, plain=True)
            cyl(m, 9.2, 1.3, (sx * 7.8, 6.0, z), MARBLE)
            for a in (0, PI / 4):
                m.b((1.36, 9.0, 0.5), (sx * 7.8, 6.0, z), (222, 226, 238), rot=RY(a + PI / 8), plain=True)
            m.b((2.1, 0.7, 2.1), (sx * 7.8, 10.8, z), GOLD, plain=True)
    # beam and a flat triangle roof with a coin
    m.b((19.0, 1.2, 11.4), (0, 11.7, 0.6), MARBLE, plain=True)
    m.b((19.4, 0.4, 11.8), (0, 12.4, 0.6), GOLD, plain=True)
    for s in (-1, 1):
        m.b((10.6, 0.8, 12.0), (s * 4.75, 14.5, 0.6), c, rot=RZ(-s * 0.40), plain=True, name="Roof")
        for i in range(4):
            m.b((0.5, 0.95, 12.1), (s * (1.4 + i * 2.35), 15.65 - (0.2 + i * 2.35) * 0.423, 0.6), lt(c, 0.28), rot=RZ(-s * 0.40), plain=True, name="Roof")
    for i, w in enumerate((16.4, 11.6, 6.8, 2.4)):
        m.b((w, 0.95, 0.8), (0, 13.05 + i * 0.95, -4.6), MARBLE if i % 2 else (226, 230, 242), plain=True)
    m.b((1.4, 0.8, 12.4), (0, 16.65, 0.6), GOLD, plain=True)
    for k, col, z in ((3.0, GOLD_D, -5.1), (2.4, GOLD, -5.25), (1.0, (255, 246, 190), -5.4)):
        cyl(m, 0.5, k, (0, 14.0, z), col, rot=RX(PI / 2))
    snow_caps(m, [(3.6, -7.2, 14.3, 2.6, 4.4), (3.2, 7.3, 14.25, 0.6, 5.0)])
    # shelves: weapons, gold bars
    shelves(m, dk(c, 0.62), (206, 214, 230), (180, 255, 200))
    for i in range(3):
        put(guns[(1, 5, 2)[i]], -4.8 + i * 4.8, 6.7, 3.1, 1.0, SIDE)
    for x in (-4.6, 4.6):
        for i, (dx, y) in enumerate(((-0.9, 0), (0.9, 0), (0, 0.62))):
            m.b((1.6, 0.6, 1.0), (x + dx, 9.85 + y, 3.8), GOLD if i != 1 else (244, 186, 56), plain=True)
    # counter: coins and scales
    for x, h in ((-6.0, 3), (-4.3, 6), (-2.8, 2), (4.4, 5), (6.2, 3)):
        for i in range(h):
            cyl(m, 0.36, 1.5, (x + 0.06 * (i % 2), 5.08 + i * 0.36, -2.4), GOLD if i % 2 else GOLD_D)
    m.b((2.0, 0.4, 1.4), (0.8, 5.1, -2.4), WOOD_D, plain=True)
    m.b((0.4, 3.4, 0.4), (0.8, 6.8, -2.4), GOLD_D, plain=True)
    m.b((4.6, 0.36, 0.36), (0.8, 8.4, -2.4), GOLD, rot=RZ(0.12), plain=True)
    for sx, y in ((-1.3, 6.9), (2.9, 7.4)):
        cyl(m, 0.3, 1.7, (sx, y - 0.3, -2.4), GOLD)
        for d in (-0.6, 0.6):
            m.b((0.1, 1.3, 0.1), (sx + d * 0.6, y + 0.4, -2.4), INK, rot=RZ(d * 0.5), plain=True)
    # safe on the left, a chest on the right
    m.b((3.8, 4.6, 3.6), (-11.0, 2.3, 1.0), STEEL_D)
    m.b((3.1, 3.8, 0.5), (-11.0, 2.35, -1.0), STEEL, plain=True)
    cyl(m, 0.5, 1.7, (-11.0, 2.5, -1.3), STEEL_D, rot=RX(PI / 2))
    for i in range(3):
        m.b((0.26, 2.3, 0.3), (-11.0, 2.5, -1.6), GOLD, rot=RZ(i * PI / 3), plain=True)
    m.b((3.9, 1.8, 2.7), (11.0, 0.9, -1.0), WOOD)
    m.b((3.6, 0.6, 2.4), (11.0, 2.0, -1.0), GOLD, plain=True)
    for i in range(5):
        m.b((0.8, 0.8, 0.3), (9.8 + i * 0.6, 2.45, -1.6 + (i % 2) * 0.9), GOLD if i % 2 else (255, 236, 140), rot=RX(0.6) * RZ(i), plain=True)
    m.b((3.9, 1.9, 0.9), (11.0, 3.2, 0.6), WOOD_D, rot=RX(0.3), plain=True)
    for x in (9.5, 12.5):
        m.b((0.4, 2.0, 2.9), (x, 0.95, -1.0), GOLD_D, plain=True)
    lantern(m, 0, 8.8, -4.0, (190, 255, 200))


def pet_stall(m, paw, color):
    """buying-up of pets: a cosy house with a paw, cushions, bowls, a cat tower and a kennel"""
    c, CREAM = color, (255, 240, 214)
    deck(m, (240, 200, 150), dk(c, 0.3))
    for i in range(7):
        m.b((2.3, 0.16, 6.6), (-7.05 + i * 2.35, 1.0, 1.4), CREAM if i % 2 else (246, 220, 184), plain=True)
    m.b((15.0, 3.1, 2.4), (0, 2.5, -2.2), CREAM)
    m.b((15.3, 0.6, 2.7), (0, 1.2, -2.2), dk(c, 0.2), plain=True)
    for x in (-5, 0, 5):
        cyl(m, 0.4, 2.3, (x, 2.75, -3.45), c, rot=RX(PI / 2))
        paw(m, x, 2.75, -3.75, 0.27, WHITE)
    m.b((16.4, 0.6, 3.8), (0, 4.35, -2.3), dk(c, 0.2), plain=True)
    m.b((15.9, 0.35, 3.3), (0, 4.72, -2.3), CREAM, plain=True)
    for sx in (-1, 1):
        for z in (-3.4, 4.7):
            m.b((1.3, 10.4, 1.3), (sx * 7.8, 5.9, z), WOOD_L, plain=True)
            for y in (2.2, 6.0, 9.6):
                m.b((1.6, 0.5, 1.6), (sx * 7.8, y, z), c, plain=True)
    # thatched roof in three rounds with two ears
    for w, d, y, col in ((21.0, 13.4, 11.4, c), (18.4, 11.4, 12.5, lt(c, 0.16)), (15.0, 8.8, 13.6, c), (10.6, 5.8, 14.6, lt(c, 0.16))):
        m.b((w, 1.2, d - 1.2), (0, y, 0.6), col, plain=True, name="Roof")
        m.b((w - 1.2, 1.2, d), (0, y, 0.6), col, plain=True, name="Roof")
    for i in range(10):
        m.b((1.5, 0.9, 0.5), (-8.8 + i * 1.95, 10.55, -6.1), CREAM if i % 2 else (255, 214, 150), plain=True, name="Roof")
    for sx in (-1, 1):
        for k, col, z in ((1.0, c, 0.0), (0.6, (255, 170, 186), -0.55)):
            for i, w in enumerate((3.6, 2.6, 1.5)):
                m.b((w * k, 1.1 * k, 1.4 if k == 1 else 0.5), (sx * 5.6, 15.0 + (0.45 + i * 1.05) * k + (0 if k == 1 else 0.3), -0.4 + z), col, plain=True)
    paw(m, 0, 13.3, -5.0, 0.62, CREAM)
    snow_caps(m, [(4.6, -3.4, 15.35, 1.6, 2.6), (3.2, 2.6, 15.35, 1.8, 2.0)])
    shelves(m, (150, 92, 60), WOOD_L, (255, 226, 160))
    for i, col in enumerate(((92, 176, 250), (255, 130, 176), (110, 214, 130))):       # beds, bowls, balls
        x = -5.0 + i * 5.0
        m.b((3.8, 0.7, 1.8), (x, 6.6, 3.8), col, plain=True)
        m.b((3.0, 0.5, 1.2), (x, 7.0, 3.8), lt(col, 0.5), plain=True)
        m.b((3.8, 1.3, 0.4), (x, 7.3, 4.5), col, plain=True)
        cyl(m, 0.8, 2.0, (x, 9.9, 3.9), ((255, 206, 72), (232, 80, 76), (150, 110, 240))[i])
        cyl(m, 0.24, 1.6, (x, 10.35, 3.9), (150, 96, 56))
    for x, col in ((-5.2, (232, 70, 66)), (-2.2, (84, 160, 244))):
        cyl(m, 0.9, 2.5, (x, 5.35, -2.4), col)
        cyl(m, 0.3, 2.0, (x, 5.85, -2.4), (166, 108, 62) if x < -3 else (190, 236, 255))
    for i in range(3):
        m.b((1.5, 1.5, 1.5), (2.4, 5.65, -2.4), (255, 208, 64) if i else (232, 70, 66), rot=RY(i * PI / 6) * RX(i * PI / 5), plain=True)
    m.b((2.2, 0.55, 0.6), (5.4, 5.3, -2.4), WHITE, rot=RY(0.3), plain=True)
    for sx in (-1, 1):
        for sz in (-0.35, 0.35):
            m.b((0.7, 0.7, 0.6), (5.4 + sx * 1.15, 5.35, -2.4 + sz - sx * 0.33), WHITE, rot=RY(0.3), plain=True)
    # kennel and a scratching tower
    m.b((4.2, 3.4, 4.0), (11.2, 1.7, 1.2), (232, 120, 84))
    for s in (-1, 1):
        m.b((3.3, 0.6, 4.8), (11.2 + s * 1.25, 4.2, 1.2), dk(c, 0.35), rot=RZ(-s * 0.62), plain=True)
    m.b((2.0, 2.2, 0.4), (11.2, 1.3, -0.85), INK, plain=True)
    m.b((1.2, 1.2, 0.38), (11.2, 2.4, -0.85), INK, rot=RZ(PI / 4), plain=True)
    m.b((2.4, 0.7, 0.4), (11.2, 3.5, -1.0), GOLD, plain=True)
    m.b((3.6, 0.6, 3.6), (-11.0, 0.3, 0.6), (120, 200, 190), plain=True)
    for y, dx in ((2.0, -0.7), (4.6, 0.7), (7.0, -0.2)):
        cyl(m, 2.6, 0.9, (-11.0 + dx, y, 0.6), (232, 200, 140))
        m.b((2.9, 0.45, 2.9), (-11.0 + dx * 0.5, y + 1.4, 0.6), (120, 200, 190), plain=True)
    m.b((0.8, 0.8, 0.8), (-12.2, 4.4, -0.9), (255, 110, 150), rot=RY(PI / 4), plain=True)
    lantern(m, 4.8, 8.2, -4.4)
    lantern(m, -4.8, 8.2, -4.4)


# ---------------------------------------------------------------- pull-up bars
def pads(m, main, edge, inner):
    """round platform: a shining edge, a dark body, a coloured middle with a star of stripes"""
    cyl(m, 0.16, 12.2, (0, 0.08, 0), edge, neon=True)
    cyl(m, 0.24, 11.4, (0, 0.12, 0), main)
    cyl(m, 0.32, 8.6, (0, 0.16, 0), inner)
    for i in range(12):
        a = 2 * PI * i / 12
        m.b((0.9, 0.38, 0.5), (math.sin(a) * 5.0, 0.17, math.cos(a) * 5.0), edge if i % 3 == 0 else lt(main, 0.25), rot=RY(a), plain=True)


def grips(m, color, band=INK):
    for sx in (-1, 1):
        m.b((1.5, 0.74, 0.74), (sx * 1.55, 8.7, 0), color, plain=True)
        for d in (-0.62, 0, 0.62):
            m.b((0.2, 0.84, 0.84), (sx * 1.55 + d, 8.7, 0), band, plain=True)


def bar_wood(m):
    BARK, LOG, CUT, LEAF = (120, 76, 48), (166, 108, 64), (232, 190, 130), (112, 201, 92)
    pads(m, (96, 66, 46), LEAF, (134, 92, 58))
    for sx in (-1, 1):
        for i, (y, d) in enumerate(((1.7, 1.5), (4.7, 1.32), (7.6, 1.2))):
            cyl(m, 3.0, d, (sx * 3.8, y, 0), LOG if i % 2 else BARK)
        for y in (3.2, 6.2):                                          # rope around the joints
            for k in range(3):
                cyl(m, 0.24, 1.72, (sx * 3.8, y - 0.26 + k * 0.26, 0), (236, 206, 146) if k % 2 else (206, 168, 106))
        m.b((0.62, 4.0, 0.62), (sx * 3.8, 1.8, 1.5), BARK, rot=RX(-0.55), plain=True)
        m.b((0.62, 4.0, 0.62), (sx * 3.8, 1.8, -1.5), BARK, rot=RX(0.55), plain=True)
        cyl(m, 0.24, 1.0, (sx * 3.8, 9.6, 0), CUT)
        for k in range(4):                                            # leaves on the top
            m.b((1.5, 0.28, 0.8), (sx * 3.8 + math.cos(k * PI / 2) * 0.8, 10.7, math.sin(k * PI / 2) * 0.8), LEAF if k % 2 else (74, 160, 72), rot=RY(-k * PI / 2) * RZ(-0.3), plain=True)
    cyl(m, 9.8, 0.62, (0, 8.7, 0), (214, 176, 92), rot=RZ(PI / 2))     # bamboo
    for x in (-4.6, -2.7, 0, 2.7, 4.6):
        cyl(m, 0.3, 0.86, (x, 8.7, 0), (170, 132, 60), rot=RZ(PI / 2))
    grips(m, (112, 170, 76), (70, 116, 52))
    cyl(m, 10.2, 1.0, (0, 10.1, 0), LOG, rot=RZ(PI / 2))
    for sx in (-1, 1):
        cyl(m, 0.3, 0.8, (sx * 5.1, 10.1, 0), CUT, rot=RZ(PI / 2))
        m.b((2.6, 0.45, 1.1), (sx * 2.6, 10.75, 0), W.SNOW, plain=True, name="Snow")
    m.b((2.9, 1.5, 0.5), (0, 10.4, -0.6), CUT, plain=True)
    flat_gems(m, 1, 10.4, -0.9, LEAF)
    # a stump with an axe and stones to lift
    cyl(m, 1.6, 2.4, (-5.4, 0.8, 3.4), BARK)
    cyl(m, 0.2, 2.0, (-5.4, 1.65, 3.4), CUT)
    m.b((0.3, 2.8, 0.3), (-5.2, 2.7, 3.4), LOG, rot=RZ(-0.5), plain=True)
    m.b((1.3, 0.8, 0.3), (-4.7, 3.7, 3.4), STEEL, rot=RZ(-0.5), plain=True)
    for x, z, s in ((5.2, 3.4, 1.7), (4.0, 4.3, 1.1)):
        m.b((s, s * 0.8, s), (x, s * 0.4, z), STONE, rot=RY(0.5), plain=True)


def bar_iron(m):
    A, B, HOT, YEL = (112, 122, 148), (62, 68, 90), (240, 84, 72), (255, 206, 72)
    pads(m, (58, 62, 82), HOT, (88, 94, 118))
    for sx in (-1, 1):
        m.b((2.2, 0.7, 4.4), (sx * 3.8, 0.55, 0), B, plain=True)
        for z in (-1.7, 1.7):
            m.b((0.6, 0.5, 0.6), (sx * 3.8, 1.0, z), YEL, rot=RY(PI / 4), plain=True)
        for dz in (-0.52, 0.52):                                      # lattice post
            m.b((0.5, 9.6, 0.42), (sx * 3.8, 5.4, dz), A, plain=True)
        for k in range(6):
            m.b((0.3, 1.9, 0.3), (sx * 3.8, 1.8 + k * 1.45, 0), HOT if k % 2 else B, rot=RX(0.6 if k % 2 else -0.6), plain=True)
        for y in (1.0, 5.2, 9.9):
            m.b((0.9, 0.5, 1.7), (sx * 3.8, y, 0), B, plain=True)
        # weights on the ends of the bar
        for x, d, w_, col in ((4.75, 3.2, 0.5, HOT), (5.3, 2.5, 0.42, YEL), (5.75, 1.8, 0.36, (84, 160, 244))):
            cyl(m, w_, d, (sx * x, 8.7, 0), col, rot=RZ(PI / 2))
            cyl(m, w_ + 0.12, d * 0.45, (sx * x, 8.7, 0), B, rot=RZ(PI / 2))
        cyl(m, 0.5, 0.9, (sx * 6.2, 8.7, 0), (206, 214, 230), rot=RZ(PI / 2))
    cyl(m, 12.4, 0.5, (0, 8.7, 0), (206, 214, 230), rot=RZ(PI / 2))
    grips(m, (70, 74, 96), HOT)
    # header with warning stripes
    m.b((9.2, 1.5, 0.8), (0, 10.9, 0), B, plain=True)
    for k in range(7):
        m.b((0.62, 1.9, 0.5), (-3.9 + k * 1.3, 10.9, -0.21), YEL if k % 2 == 0 else INK, rot=RZ(-0.5), plain=True)
    m.b((9.4, 0.3, 1.0), (0, 11.75, 0), A, plain=True)
    m.b((9.4, 0.3, 1.0), (0, 10.05, 0), A, plain=True)
    m.b((3.2, 1.3, 0.5), (0, 10.9, -0.42), B, plain=True)
    flat_gems(m, 2, 10.9, -0.75, HOT)
    # dumbbells and a kettlebell
    for x, z, col in ((-5.3, 3.3, HOT), (-3.9, 4.4, YEL)):
        cyl(m, 1.5, 0.36, (x, 0.62, z), (206, 214, 230), rot=RZ(PI / 2))
        for s in (-1, 1):
            cyl(m, 0.6, 1.25, (x + s * 0.75, 0.62, z), B, rot=RZ(PI / 2))
            cyl(m, 0.2, 0.7, (x + s * 1.1, 0.62, z), col, rot=RZ(PI / 2))
    m.b((1.5, 1.3, 1.5), (5.0, 0.75, 3.4), HOT, plain=True)
    seg(m, ((4.5, 1.3), (4.6, 2.1), (5.4, 2.1), (5.5, 1.3)), 0.3, B, z=3.4)


def bar_ice(m):
    A, B, L = (122, 196, 246), (60, 132, 232), (222, 246, 255)
    pads(m, (52, 96, 176), (150, 226, 255), (150, 206, 244))
    for sx in (-1, 1):
        for i, (w, h, y) in enumerate(((2.0, 2.0, 1.2), (1.6, 3.2, 3.6), (1.35, 3.0, 6.6), (1.7, 1.6, 8.8))):
            m.b((w, h, w), (sx * 3.8, y, 0), (A, L, A, B)[i], rot=RY(PI / 4 * (i % 2)), plain=True, name="Ice")
        m.b((0.5, 8.6, 0.5), (sx * 3.8 - sx * 0.72, 5.0, -0.3), (240, 252, 255), plain=True)
        for dx, dz, h, r in ((0.9, 1.2, 2.6, 0.3), (-0.6, 1.5, 1.8, -0.25), (1.3, -0.6, 2.0, 0.45), (0.2, -1.4, 1.4, 0.0)):
            m.b((0.72, h, 0.72), (sx * (3.8 + dx), h * 0.45, dz), L if h < 2 else (150, 232, 255), rot=RZ(-sx * r) * RY(PI / 4), neon=h > 2.2, plain=True)
        for dx, h, r in ((0, 2.6, 0), (0.75, 1.7, 0.4), (-0.75, 1.5, -0.4)):
            m.b((0.66, h, 0.66), (sx * 3.8 + dx, 10.0 + h * 0.4, 0), (150, 232, 255) if dx else L, rot=RZ(-r) * RY(PI / 4), neon=dx != 0, plain=True)
    cyl(m, 8.4, 0.6, (0, 8.7, 0), (190, 240, 255), rot=RZ(PI / 2), neon=True)
    grips(m, (44, 96, 200), (190, 236, 255))
    m.b((6.6, 0.9, 1.0), (0, 10.6, 0), A, plain=True)
    m.b((6.8, 0.5, 1.3), (0, 11.2, 0), W.SNOW, plain=True, name="Snow")
    for k in range(7):
        h = (0.9, 1.5, 0.7, 1.2, 0.7, 1.6, 0.8)[k]
        if k in (2, 3, 4):
            h *= 0.6
        m.b((0.46, h, 0.46), (-2.7 + k * 0.9, 10.2 - h / 2, 0.1), W.ICE_L, plain=True, name="Icicle")
    for i in range(3):                                                # snowflake
        m.b((0.4, 3.6, 0.36), (0, 12.9, -0.3 - 0.015 * i), L, rot=RZ(i * PI / 3), neon=True)
    for i in range(6):
        a = i * PI / 3
        m.b((0.7, 0.7, 0.3), (math.sin(a) * 1.25, 12.9 + math.cos(a) * 1.25, -0.32), (110, 206, 255), rot=RZ(-a + PI / 4), plain=True)
    flat_gems(m, 3, 10.6, -0.65, (110, 220, 255), 1.0, 0.5)


def bar_lava(m):
    ROCK, D, HOT, Y = (74, 60, 68), (48, 40, 48), (255, 112, 40), (255, 204, 80)
    pads(m, D, HOT, (92, 58, 56))
    for i in range(5):
        a = 0.6 + 2 * PI * i / 5
        m.b((0.4, 0.4, 2.6), (math.sin(a) * 2.7, 0.16, math.cos(a) * 2.7), HOT, rot=RY(a + 0.3 * (i % 2)), neon=True)
    for sx in (-1, 1):
        for i, (w, h, y, dx, r) in enumerate(((3.0, 1.6, 0.8, 0.1, 0.2), (2.2, 2.4, 2.4, -0.1, 0.6), (1.7, 2.6, 4.7, 0.1, 0.1), (1.5, 2.4, 6.9, -0.05, 0.7), (1.9, 1.5, 8.8, 0, 0.3))):
            m.b((w, h, w), (sx * (3.9 + dx), y, 0), ROCK if i % 2 else D, rot=RY(r * sx), plain=True, name="Rock")
        for y, r, h in ((2.4, 0.5, 1.6), (4.4, -0.4, 1.7), (6.4, 0.5, 1.5), (8.4, -0.3, 1.1)):      # cracks with lava
            m.b((0.26, h, 0.5), (sx * 3.7, y, -0.92 if y > 3.5 else -1.1), HOT if r > 0 else Y, rot=RZ(r), neon=True)
        cyl(m, 0.7, 2.4, (sx * 3.9, 9.9, 0), D)
        cyl(m, 0.3, 2.0, (sx * 3.9, 10.25, 0), HOT, neon=True)
        for w, h, y, col in ((1.5, 1.2, 10.9, (255, 92, 36)), (1.1, 1.2, 11.7, (255, 150, 50)), (0.7, 1.1, 12.5, (255, 216, 96)), (0.34, 0.8, 13.2, (255, 246, 190))):
            m.b((w, h, w), (sx * 3.9 + 0.12 * (y % 1), y, 0), col, rot=RY(PI / 4), neon=True)
        m.b((1.3, 0.9, 1.1), (sx * 5.6, 0.45, 2.6), ROCK, rot=RY(0.4), plain=True)
    cyl(m, 8.4, 0.62, (0, 8.7, 0), (255, 140, 50), rot=RZ(PI / 2), neon=True)
    grips(m, D, Y)
    seg(m, ((-3.1, 10.6), (-1.5, 11.3), (0, 11.5), (1.5, 11.3), (3.1, 10.6)), 1.0, ROCK, D)
    for x, h in ((-2.2, 1.2), (-1.1, 0.7), (1.3, 0.8), (2.3, 1.3)):                                    # drops of lava
        m.b((0.4, h, 0.4), (x, 10.6 - h / 2 + abs(x) * 0.02, -0.2), HOT, neon=True)
        m.b((0.3, 0.5, 0.3), (x, 10.5 - h, -0.2), Y, neon=True)
    m.b((3.6, 1.5, 0.7), (0, 11.6, -0.45), D, plain=True)
    flat_gems(m, 4, 11.6, -0.85, Y, 0.86, 0.48)


def bar_crystal(m):
    V, C, P, D = (150, 92, 240), (120, 236, 255), (255, 134, 226), (72, 54, 130)
    pads(m, D, P, (112, 84, 186))
    for sx in (-1, 1):
        for i, (w, h, y, r) in enumerate(((1.7, 5.0, 2.6, 0.06), (1.35, 4.4, 6.6, -0.05), (0.9, 2.4, 9.9, 0.0))):
            col = (V, C, P)[i]
            for a in (0, PI / 4):
                m.b((w, h, w), (sx * 3.8, y, 0), col if a else lt(col, 0.18), rot=RZ(sx * r) * RY(a), neon=i == 1 and a > 0, plain=True, name="Crystal")
        for dx, dz, h, r, col in ((1.2, 0.8, 3.0, 0.42, C), (1.4, -0.7, 2.1, 0.6, P), (-0.3, 1.5, 2.3, -0.1, P), (0.4, -1.5, 1.7, 0.15, V)):
            m.b((0.8, h, 0.8), (sx * (3.8 + dx), h * 0.42, dz), col, rot=RZ(-sx * r) * RY(PI / 4), neon=True)
        for y in (4.7, 8.5):
            cyl(m, 0.36, 2.3, (sx * 3.8, y, 0), GOLD)
    cyl(m, 8.4, 0.56, (0, 8.7, 0), C, rot=RZ(PI / 2), neon=True)
    grips(m, D, P)
    seg(m, ((-3.6, 10.8), (-2.2, 12.0), (0, 12.5), (2.2, 12.0), (3.6, 10.8)), 0.55, GOLD, GOLD_D)
    for a in (0, PI / 4):                                             # stone floating in the arch
        m.b((1.5, 1.5, 1.5), (0, 14.2, 0), P if a else lt(P, 0.4), rot=RX(a) * RZ(PI / 4) * RY(a), neon=True)
    for i in range(6):
        a = i * PI / 3
        m.b((0.42, 0.42, 0.42), (math.sin(a) * 1.9, 14.2 + math.cos(a) * 1.9, 0), C, rot=RZ(PI / 4), neon=True)
    flat_gems(m, 5, 11.0, -0.1, C, 0.95, 0.5)
    m.b((5.2, 0.24, 0.3), (0, 11.0, 0.1), GOLD_D, plain=True)


def bar_dragon(m):
    R, D, L = (220, 48, 50), (136, 26, 44), (255, 116, 84)
    pads(m, (92, 28, 44), GOLD, (190, 52, 54))
    for i in range(8):
        a = PI / 8 + 2 * PI * i / 8
        m.b((0.6, 0.36, 2.0), (math.sin(a) * 2.6, 0.17, math.cos(a) * 2.6), GOLD if i % 2 else GOLD_D, rot=RY(a), plain=True)
    for sx in (-1, 1):
        X = lambda v: sx * v
        # a dragon rises from the ground and looks at the other one over the bar
        path = [(X(5.4), 0.4), (X(4.2), 1.6), (X(3.7), 3.4), (X(3.9), 5.4), (X(4.2), 7.4), (X(4.0), 9.4), (X(3.2), 11.2), (X(2.4), 12.2)]
        seg(m, path, (1.9, 1.8, 1.7, 1.6, 1.5, 1.4, 1.3), R, lt(R, 0.08))
        for i in range(len(path) - 1):
            (x0, y0), (x1, y1) = path[i], path[i + 1]
            r = -math.atan2(x1 - x0, y1 - y0)
            m.b((0.9, 1.5, 0.3), ((x0 + x1) / 2, (y0 + y1) / 2, -0.92 + i * 0.045), (255, 214, 130) if i % 2 else (255, 236, 170), rot=RZ(r), plain=True)
            ox, oy = math.cos(r) * sx, math.sin(r) * sx
            m.b((0.9, 0.9, 0.36), ((x0 + x1) / 2 + ox * 1.05, (y0 + y1) / 2 + oy * 1.05, 0), GOLD, rot=RZ(PI / 4 + r), plain=True)
        hx = X(1.75)
        m.b((2.1, 1.5, 1.9), (hx + X(0.15), 12.7, 0), R, plain=True)
        m.b((1.2, 0.8, 1.4), (hx - X(1.15), 12.75, 0), lt(R, 0.08), plain=True)
        m.b((1.5, 0.4, 1.3), (hx - X(0.95), 12.0, 0), D, rot=RZ(X(0.25)), plain=True)
        m.b((0.5, 0.34, 0.9), (hx - X(1.5), 12.32, 0), (255, 196, 80), neon=True)
        for sz in (-1, 1):
            m.b((0.55, 0.5, 0.2), (hx - X(0.1), 13.0, sz * 0.95), (255, 246, 160), neon=True)
            m.b((0.22, 0.46, 0.24), (hx - X(0.2), 13.0, sz * 0.98), INK, plain=True)
            m.b((0.7, 0.24, 0.3), (hx - X(0.05), 13.42, sz * 0.92), D, rot=RZ(X(-0.3)), plain=True)
            m.b((0.4, 1.7, 0.4), (hx + X(1.0), 13.9, sz * 0.55), GOLD, rot=RZ(X(-0.75)), plain=True)
            m.b((0.18, 0.45, 0.18), (hx - X(1.5), 12.25, sz * 0.5), WHITE, plain=True)
            m.b((0.24, 0.24, 0.24), (hx - X(1.72), 12.98, sz * 0.36), D, plain=True)
        # wing outside
        for i, (h, r) in enumerate(((3.8, 0.95), (3.2, 1.3), (2.4, 1.65))):
            m.b((0.42, h, 0.36), (X(5.2 + math.sin(r) * h * 0.42), 8.0 + math.cos(r) * h * 0.42 - i * 0.5, 0.5), D, rot=RZ(-sx * r), plain=True)
            m.b((1.2, h * 0.8, 0.2), (X(5.1 + math.sin(r) * h * 0.42), 7.4 + math.cos(r) * h * 0.42 - i * 0.5, 0.5 + 0.03 * i), (255, 160, 60), rot=RZ(-sx * r), plain=True)
        cyl(m, 0.6, 1.9, (X(4.1), 8.7, 0), GOLD, rot=RZ(PI / 2))
    cyl(m, 8.2, 0.62, (0, 8.7, 0), (255, 226, 120), rot=RZ(PI / 2), neon=True)
    grips(m, D, GOLD)
    for a in (0, PI / 4):                                             # pearl between the two heads
        m.b((1.3, 1.3, 1.3), (0, 14.6, 0), (255, 246, 190) if a else (255, 206, 90), rot=RX(a) * RZ(PI / 4) * RY(a), neon=True)
    flat_gems(m, 6, 10.45, 0, GOLD, 0.82, 0.44)


def rack(m):
    """two rows of dumbbells"""
    A = (62, 68, 90)
    for sx in (-1, 1):
        m.b((0.4, 2.6, 1.3), (sx * 1.7, 1.3, 0), A, plain=True)
    for y, z in ((0.9, -0.15), (2.0, 0.2)):
        m.b((3.4, 0.24, 1.1), (0, y, z), lt(A, 0.2), plain=True)
        for i, c in enumerate(((240, 84, 72), (255, 206, 72), (84, 160, 244))):
            x = -1.05 + i * 1.05
            cyl(m, 1.1, 0.24, (x, y + 0.42, z), (206, 214, 230), rot=RX(PI / 2))
            for s in (-1, 1):
                cyl(m, 0.32, 0.72, (x, y + 0.42, z + s * 0.42), c, rot=RX(PI / 2))


BAR_MODELS = (bar_wood, bar_iron, bar_ice, bar_lava, bar_crystal, bar_dragon)
