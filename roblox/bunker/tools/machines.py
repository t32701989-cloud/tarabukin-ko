"""The machines that the players build: every function gets a model whose back is at -Z and whose front looks along +Z.
The names and the prices are in game/Builds.lua, the places are in tools/shelter.py."""
import math
import random

import lobby
from lobby import BLACK, CONCRETE, DARK, IRON, OLIVE, RED, RUST, STEEL, WARM, YELLOW, radiation, shade, tin
from plan import soft
from scene import CF, RX, RY, RZ, T, label

SP = "SmoothPlastic"
WOOD, PLANK, WHITE = (104, 74, 48), (140, 102, 66), (226, 224, 214)
H = 13                                                             # the ceiling
rnd = random.Random(9)


def use(g, name, x, y, z):
    g.box("Use_" + name, (1, 1, 1), (x, y, z), (0, 0, 0), SP, t=1, solid=False, shadow=False)


def shelf_big(g, c):
    for x in (-3.4, 3.4):
        soft(g, "box", "Post", (0.3, 9, 3), (x, 4.5, 0), IRON, "Metal", shadow=True)
    cs = (OLIVE, (150, 110, 66), (70, 96, 120), (140, 60, 48), (196, 170, 100))
    for i, y in enumerate((0.5, 3.4, 6.3)):
        soft(g, "box", "Board", (7, 0.26, 3), (0, y, 0), c, "Metal", shadow=True)
        for x in (-2.2, 0, 2.2):
            soft(g, "box", "Box", (1.8, rnd.uniform(1.2, 2.2), 2.2), T(x, y + 1.1, 0) * RY(rnd.uniform(-7, 7)), cs[rnd.randrange(5)], "Fabric")
    g.box("Solid", (7, 9, 3), (0, 4.5, 0), (0, 0, 0), SP, t=1)


def safe(g):
    g.box("Body", (4.4, 6, 3.6), (0, 3, 0), (70, 78, 84), "Metal")
    soft(g, "box", "Door", (3.8, 5.2, 0.3), (0, 3, 1.9), (90, 98, 104), "Metal")
    soft(g, "cyl", "Dial", 0.4, 1.4, (-0.4, 3.4, 2.2), STEEL, "Metal", axis="z")
    for a in (0, 60, 120):
        soft(g, "box", "Spoke", (2, 0.2, 0.2), T(0.8, 2, 2.2) * RZ(a), YELLOW, "Metal")


def pallet(g):
    g.box("Pallet", (7, 0.6, 5), (0, 0.3, 0), PLANK, "WoodPlanks")
    for x, y, z, s in ((-1.8, 0.6, 0, 3), (1.7, 0.6, 0.3, 3.2), (-0.2, 3.7, 0, 2.6)):
        g.box("Crate", (s, s, s), T(x, y + s / 2, z) * RY(rnd.uniform(-9, 9)), shade(PLANK, -0.1), "WoodPlanks")
    soft(g, "box", "Strap", (0.3, 6, 3.6), (-0.2, 3.4, 0.1), (214, 120, 40), "Fabric")


def generator(g, color, big=1.0):
    k = big
    g.box("Base", (8 * k, 0.6, 4.4), (0, 0.3, 0), IRON, "Metal")
    g.box("Engine", (4.6 * k, 3.6 * k, 3.4), (-1.4 * k, 0.6 + 1.8 * k, 0), color, "Metal")
    soft(g, "cyl", "Rotor", 2.6 * k, 3 * k, (2.3 * k, 0.6 + 1.8 * k, 0), STEEL, "Metal", axis="x", shadow=True)
    for i in range(4):
        soft(g, "box", "Fin", (0.3, 2.6 * k, 3.7), ((-3 + i * 0.9) * k, 0.6 + 1.8 * k, 0), shade(color, -0.25), "Metal")
    soft(g, "cyl", "Exhaust", H - 3.4 * k, 0.7, (-3 * k, 3.4 * k + (H - 3.4 * k) / 2, -0.8), RUST, "CorrodedMetal")
    p = soft(g, "box", "Panel", (1.8, 1.6, 0.3), (2.4 * k, 0.6 + 1.8 * k, 1.8 * k), BLACK, SP)
    p.sign("Back", [label("%d кВт" % (10 * k * k), 0.05, 0.2, 0.9, 0.6, (120, 255, 150))], glow=1)
    soft(g, "ball", "Light", 0.5, (1.0 * k, 4.4 * k, 1.5), (90, 240, 120), "Neon")


def gen1(g):
    generator(g, (196, 150, 40))
    use(g, "fuel", 0, 3, 2.6)


def tank(g):
    g.cyl("Body", 8, 4.6, (0, 3.4, 0), (170, 60, 46), "Metal", axis="x")
    for x in (-2.6, 2.6):
        g.box("Leg", (0.6, 1.6, 4), (x, 0.8, 0), IRON, "Metal")
        soft(g, "cyl", "Ring", 0.3, 4.8, (x, 3.4, 0), shade((170, 60, 46), -0.3), "Metal", axis="x")
    s = soft(g, "box", "Label", (3.4, 1.4, 0.1), (0, 3.4, 2.36), WHITE, SP)
    s.sign("Back", [label("ТОПЛИВО", 0.05, 0.1, 0.9, 0.8, (170, 40, 34))], glow=0.3)
    soft(g, "cyl", "Valve", 0.3, 1.2, (0, 6, 0), YELLOW, "Metal")


def panel(g, w=9, lamps=8):
    g.box("Body", (w, 8, 1.6), (0, 4, 0), (92, 104, 108), "Metal")
    cs = ((90, 240, 120), (250, 80, 60), (250, 200, 60), (90, 180, 250))
    for i in range(lamps):
        x = -w / 2 + w * (i + 0.5) / lamps
        soft(g, "ball", "Light", 0.45, (x, 6.9, 0.8), cs[i % 4], "Neon")
        soft(g, "box", "Dial", (0.8, 0.8, 0.1), (x, 5.5, 0.85), WHITE, SP)
        soft(g, "box", "Hand", (0.08, 0.5, 0.06), T(x, 5.6, 0.92) * RZ(rnd.uniform(-50, 50)), (200, 40, 30), SP)
        soft(g, "box", "Switch", (0.3, 0.8, 0.4), T(x, 3.6, 0.95) * RX(20 if i % 3 else -20), BLACK, SP)
    soft(g, "box", "Desk", (w, 0.4, 2), T(0, 2.4, 1.2) * RX(12), (70, 80, 84), "Metal", shadow=True)


def counter(g, w, c=(150, 116, 78)):
    g.box("Body", (w, 3, 2.6), (0, 1.5, 0), c, "WoodPlanks")
    soft(g, "box", "Top", (w + 0.3, 0.3, 2.9), (0, 3.15, 0), (90, 94, 96), "Marble", shadow=True)


def stove(g):
    counter(g, 7)
    g.box("Stove", (3, 3.36, 2.9), (0, 1.68, 0.05), WHITE, "Metal")
    for x in (-0.7, 0.7):
        for z in (-0.6, 0.6):
            soft(g, "cyl", "Ring", 0.1, 1, (x, 3.38, z), (255, 90, 40) if x > 0 else BLACK, "Neon" if x > 0 else SP)
    soft(g, "cyl", "Pot", 1, 1.3, (0.7, 3.9, 0.6), STEEL, "Metal")
    soft(g, "box", "Oven", (2.2, 1.4, 0.1), (0, 1.5, 1.5), (255, 150, 60), "Neon")
    soft(g, "box", "Hood", (3.6, 1, 2.8), (0, 8, 0), STEEL, "Metal")
    soft(g, "box", "Hood", (1.6, 4.6, 1.6), (0, 10.6, -0.4), STEEL, "Metal")


def fridge(g):
    g.box("Body", (3.6, 7.6, 3), (0, 3.8, 0), (214, 218, 220), "Metal")
    soft(g, "box", "Seam", (3.64, 0.12, 0.1), (0, 5, 1.52), IRON, SP)
    for y in (3.6, 6.2):
        soft(g, "box", "Handle", (0.2, 1.4, 0.3), (-1.3, y, 1.66), IRON, "Metal")
    for x, y, c in ((0.3, 6.6, (250, 200, 60)), (0.9, 6, (90, 180, 250)), (0.2, 4.2, (240, 90, 80))):
        soft(g, "box", "Magnet", (0.5, 0.5, 0.06), T(x, y, 1.55) * RZ(12), c, SP)


def sink(g):
    counter(g, 6)
    soft(g, "box", "Basin", (2.6, 0.1, 1.8), (0, 3.32, 0.1), (60, 90, 110), "Glass")
    soft(g, "rod", "Tap", (0, 3.3, -0.9), (0, 4.6, -0.9), 0.24, STEEL)
    soft(g, "rod", "Tap", (0, 4.6, -0.9), (0, 4.5, 0.2), 0.24, STEEL)
    for i in range(3):
        soft(g, "cyl", "Plate", 0.1, 1, (2, 3.4 + i * 0.12, 0), WHITE, SP)


def dining(g):
    g.box("Top", (9, 0.4, 4.4), (0, 3, 0), WOOD, "Wood")
    for x in (-4, 4):
        g.box("Leg", (0.6, 2.8, 3.6), (x, 1.4, 0), WOOD, "Wood", solid=False)
    soft(g, "box", "Cloth", (3, 0.06, 4.6), (0, 3.24, 0), (170, 52, 44), "Fabric")
    for z in (-3.6, 3.6):
        g.box("Bench", (8, 0.4, 1.4), (0, 1.8, z), PLANK, "WoodPlanks", solid=False)
        soft(g, "box", "Leg", (7, 1.6, 0.4), (0, 0.9, z), WOOD, "Wood")
    for x in (-3, 0, 3):
        soft(g, "cyl", "Plate", 0.1, 1.3, (x, 3.3, 1.2), WHITE, SP)
        soft(g, "cyl", "Mug", 0.6, 0.5, (x + 0.9, 3.5, 1), (200, 120, 50), SP)


def pantry(g):
    shelf_big(g, PLANK)
    for i in range(7):
        tin(g, -2.8 + i * 0.95, 9.1, 0.2, ((196, 60, 44), (62, 116, 72), (214, 164, 48))[i % 3])


def bunk(g, c):
    b = lobby.bunk(g, T(0, 0, 0))


def wardrobe(g):
    for x in (-2.4, 0, 2.4):
        g.box("Locker", (2.3, 8, 2.4), (x, 4, 0), (76, 96, 88), "Metal")
        for y in (6.4, 6.8, 7.2):
            soft(g, "box", "Slot", (1.2, 0.12, 0.1), (x, y, 1.22), BLACK, SP)
        soft(g, "box", "Handle", (0.2, 0.9, 0.2), (x + 0.7, 4, 1.28), STEEL, "Metal")


def shower(g):
    g.box("Tray", (5, 0.4, 5), (0, 0.2, 0), WHITE, "Marble")
    for x in (-2.5, 2.5):
        g.box("Glass", (0.2, 8, 5), (x, 4.2, 0), (160, 210, 220), "Glass", t=0.5)
    g.box("Back", (5, 8, 0.2), (0, 4.2, -2.4), (120, 170, 180), "Marble")
    soft(g, "rod", "Pipe", (0, 4, -2.2), (0, 7.6, -2.2), 0.24, STEEL)
    soft(g, "cyl", "Head", 0.2, 1.2, (0, 7.6, -1.6), STEEL, "Metal")


def tv(g):
    g.box("Stand", (6, 2, 2), (0, 1, 0), WOOD, "Wood")
    g.box("Body", (5, 3.6, 1.6), (0, 3.8, 0), BLACK, SP)
    s = soft(g, "box", "Screen", (4.4, 3, 0.1), (0, 3.8, 0.84), (60, 130, 200), "Neon")
    soft(g, "box", "Hill", (4.36, 0.96, 0.14), (0, 2.82, 0.86), (70, 180, 90), "Neon")
    soft(g, "cyl", "Sun", 0.14, 0.8, (1.2, 4.6, 0.86), (255, 220, 90), "Neon", axis="z")
    for x in (-1, 1):
        soft(g, "rod", "Antenna", (0, 5.6, 0), (x * 1.6, 7.6, 0), 0.1, STEEL)


def workbench(g):
    g.box("Top", (9, 0.6, 3), (0, 3.2, 0), WOOD, "WoodPlanks")
    for x in (-4, 4):
        g.box("Leg", (0.7, 3, 2.6), (x, 1.5, 0), IRON, "Metal")
    g.box("Board", (9, 4.6, 0.3), (0, 6.4, -1.3), (74, 88, 82), "Metal")
    for i, (h, c) in enumerate(((1.8, (200, 60, 44)), (2.2, YELLOW), (1.6, STEEL), (2.4, (60, 110, 170)), (1.9, STEEL))):
        x = -3.4 + i * 1.7
        soft(g, "box", "Handle", (0.3, h * 0.6, 0.2), (x, 6, -1.0), c, SP)
        soft(g, "box", "Tool", (0.8, h * 0.4, 0.2), (x, 6 + h * 0.5, -1.0), STEEL, "Metal")
    g.box("Vice", (1.4, 1, 1.6), (2.8, 4, 0.4), (60, 100, 140), "Metal", solid=False)
    soft(g, "box", "Gun", (2.4, 0.3, 0.4), T(-1.4, 3.7, 0.3) * RY(14), IRON, "Metal")
    b = soft(g, "box", "Lamp", (3, 0.2, 0.6), (0, 9.2, -0.4), (255, 226, 170), "Neon")
    b.light("PointLight", (255, 220, 160), 0.8, 14)


def press(g):
    g.box("Base", (5, 2.4, 3.4), (0, 1.2, 0), (84, 98, 62), "Metal")
    for x in (-1.8, 1.8):
        g.box("Post", (0.7, 6, 0.9), (x, 5, 0), IRON, "Metal")
    g.box("Head", (4.6, 1.4, 2.4), (0, 7.6, 0), (84, 98, 62), "Metal")
    soft(g, "cyl", "Ram", 2.6, 1.2, (0, 5.8, 0), STEEL, "Metal")
    for i in range(9):
        soft(g, "cyl", "Round", 0.8, 0.3, (-1.6 + i * 0.4, 2.8, 1.2), (196, 150, 66), "Metal")
    g.box("Box", (2, 1.6, 1.6), (3.4, 0.8, 1.4), OLIVE, "Metal")


def lathe(g):
    g.box("Bed", (8, 2.6, 2.6), (0, 1.3, 0), (76, 110, 96), "Metal")
    g.box("Head", (2.4, 2.4, 2.4), (-2.8, 3.8, 0), (76, 110, 96), "Metal")
    soft(g, "cyl", "Chuck", 0.8, 1.7, (-1.2, 3.8, 0), STEEL, "Metal", axis="x")
    soft(g, "cyl", "Work", 3.2, 0.7, (0.8, 3.8, 0), (196, 150, 66), "Metal", axis="x")
    g.box("Tail", (1.2, 1.8, 1.6), (3.2, 3.5, 0), IRON, "Metal")
    for i in range(3):
        soft(g, "cyl", "Gear", 0.3, 1.3 - i * 0.2, (2.4 + i * 0.2, 0.2 + i * 0.3, 2.2), STEEL, "Metal")


def toolwall(g):
    g.box("Rack", (7, 7, 0.4), (0, 5, -1), PLANK, "WoodPlanks")
    for i in range(6):
        x = -2.8 + i * 1.12
        soft(g, "box", "Handle", (0.26, 2.6, 0.2), (x, 4 + (i % 2) * 0.8, -0.7), ((200, 60, 44), YELLOW, WOOD)[i % 3], "Wood")
        soft(g, "box", "Tool", (0.9, 0.6, 0.24), (x, 5.6 + (i % 2) * 0.8, -0.7), STEEL, "Metal")
    g.box("Chest", (4, 2.6, 2), (0, 1.3, 0.4), (190, 50, 42), "Metal")
    for y in (0.8, 1.5, 2.2):
        soft(g, "box", "Drawer", (3.6, 0.1, 0.1), (0, y, 1.44), IRON, "Metal")


def couch(g):
    g.box("Bed", (3.4, 2.4, 7.4), T(0, 1.2, 0), (196, 210, 206), "Metal")
    soft(g, "box", "Soft", (3.46, 0.6, 7.46), (0, 2.62, 0), (90, 170, 150), "Fabric", shadow=True)
    soft(g, "box", "Pillow", (2.6, 0.5, 1.4), (0, 3.1, -2.7), WHITE, "Fabric")
    soft(g, "rod", "Pole", (2.4, 0, -2.6), (2.4, 7.4, -2.6), 0.2, STEEL)
    soft(g, "box", "Drip", (0.8, 1.2, 0.3), (2.4, 7.1, -2.36), (220, 90, 90), "Glass", t=0.2)
    m = soft(g, "box", "Monitor", (0.3, 1.6, 2.2), (-2.6, 5, -2.4), BLACK, SP)
    m.sign("Right", [label("♥ 100", 0.1, 0.2, 0.8, 0.6, (120, 255, 150))], glow=1)
    soft(g, "rod", "Pole", (-2.7, 0, -2.4), (-2.7, 4.4, -2.4), 0.2, STEEL)
    use(g, "heal", 0, 3, 2)


def medcab(g):
    g.box("Body", (6, 7, 2), (0, 3.5, 0), WHITE, "Metal")
    for x in (-1.5, 1.5):
        soft(g, "box", "Glass", (2.6, 4, 0.1), (x, 4.6, 1.04), (170, 220, 220), "Glass", t=0.2)
    for s in ((1.8, 0.5, 0.12), (0.5, 1.8, 0.14)):
        soft(g, "box", "Cross", s, (0, 1.4, 1.06), (214, 48, 44), SP)
    for i in range(5):
        soft(g, "cyl", "Bottle", 1, 0.6, (-2.2 + i * 1.1, 7.5, 0), ((250, 130, 60), WHITE, (90, 170, 230))[i % 3], "Glass")


def lab(g):
    counter(g, 8, WHITE)
    for i, c in enumerate(((120, 255, 150), (255, 110, 200), (110, 190, 255))):
        x = -2.8 + i * 1.5
        soft(g, "ball", "Flask", 1.2, (x, 3.9, 0), c, "Glass", t=0.15)
        soft(g, "cyl", "Neck", 0.8, 0.4, (x, 4.7, 0), c, "Glass", t=0.3)
    g.box("Scope", (1, 1.8, 1.4), (2.6, 4.2, 0), (60, 64, 70), "Metal", solid=False)
    soft(g, "rod", "Tube", (2.6, 5, 0.3), (2.6, 6.2, -0.4), 0.6, BLACK, SP)


def water_filter(g, c):
    g.cyl("Tank", 8, 5, (0, 4.4, 0), c, "Metal")
    soft(g, "ball", "Dome", 5, (0, 8.4, 0), shade(c, 0.12), "Metal", shadow=True)
    for y in (1, 4.4, 7.8):
        soft(g, "cyl", "Ring", 0.4, 5.2, (0, y, 0), IRON, "Metal")
    w = soft(g, "box", "Gauge", (0.8, 5, 0.2), (0, 4.4, 2.56), (90, 200, 255), "Neon")
    soft(g, "rod", "Pipe", (2.4, 1.4, 0), (4.6, 1.4, 0), 0.7, (62, 96, 120), "Metal")
    soft(g, "rod", "Pipe", (0, 10, 0), (0, H, 0), 0.8, (62, 96, 120), "Metal")
    soft(g, "cyl", "Valve", 0.3, 1.5, (3.4, 2.2, 0), RED, "Metal")


def cistern(g):
    g.box("Pool", (8, 5, 5), (0, 2.5, 0), (90, 130, 150), "Glass", t=0.3)
    soft(g, "box", "Water", (7.6, 4, 4.6), (0, 2.1, 0), (50, 130, 190), "Glass", t=0.2)
    for x in (-4, 4):
        for z in (-2.5, 2.5):
            soft(g, "box", "Post", (0.4, 5.4, 0.4), (x, 2.7, z), IRON, "Metal")
    s = soft(g, "box", "Label", (4, 1.2, 0.1), (0, 3, 2.62), WHITE, SP)
    s.sign("Back", [label("ПИТЬЕВАЯ", 0.05, 0.1, 0.9, 0.8, (40, 100, 160))], glow=0.3)


def plants(g, crop):
    g.box("Box", (7, 1.6, 4), (0, 0.8, 0), PLANK, "WoodPlanks")
    soft(g, "box", "Earth", (6.6, 0.2, 3.6), (0, 1.62, 0), (74, 54, 38), "Ground")
    for i in range(4):
        for z in (-0.9, 0.9):
            x = -2.4 + i * 1.6
            for a in (0, 90):
                soft(g, "box", "Plant", (1.1, 1.5, 0.2), T(x, 2.4, z) * RY(a + 20 * i), (86, 156, 66), "Grass")
            soft(g, "ball", "Fruit", 0.5, (x + 0.3, 2.6, z + 0.3), crop)
    for x in (-3.2, 3.2):
        soft(g, "box", "Post", (0.24, 6, 0.24), (x, 4.4, 0), IRON, "Metal")
    b = soft(g, "box", "Grow", (6.6, 0.24, 1), (0, 7.3, 0), (255, 120, 230), "Neon")
    b.light("PointLight", (255, 130, 230), 0.5, 12)


def compost(g):
    g.box("Bin", (4, 4, 4), (0, 2, 0), (84, 98, 62), "WoodPlanks")
    soft(g, "box", "Top", (3.6, 0.4, 3.6), (0, 4, 0), (74, 54, 38), "Ground")
    g.cyl("Tank", 5, 2.6, (3.8, 2.5, 0), (60, 110, 160), "Metal")
    soft(g, "rod", "Hose", (3.8, 5, 0), (0, 4.4, 0), 0.3, BLACK, SP)


def station(g):
    counter(g, 9, (92, 78, 62))
    for x, w in ((-2.6, 3), (0.8, 3.2)):
        g.box("Radio", (w, 2.6, 2), (x, 4.6, -0.2), (70, 82, 74), "Metal", solid=False)
        soft(g, "box", "Scale", (w * 0.7, 0.6, 0.1), (x, 5.3, 0.84), (250, 210, 120), "Neon")
        for k in range(3):
            soft(g, "cyl", "Knob", 0.24, 0.5, (x - w * 0.28 + k * w * 0.28, 4.2, 0.9), BLACK, SP, axis="z")
    soft(g, "box", "Mic", (0.4, 1.4, 0.4), T(3.4, 4, 0.4) * RX(-20), IRON, "Metal")
    soft(g, "cyl", "Chair", 2, 2, (0, 1, 3), (120, 60, 50), "Metal")


def antenna(g):
    g.box("Base", (4, 1, 4), (0, 0.5, 0), CONCRETE)
    for a in range(4):
        soft(g, "rod", "Leg", RY(a * 90).point((1.6, 1, 1.6)), (0, 9, 0), 0.3, STEEL)
    soft(g, "cyl", "Mast", H - 1.4, 0.4, (0, H / 2 + 0.6, 0), STEEL)
    soft(g, "cyl", "Dish", 0.4, 4.4, T(0, 8.4, 1) * RX(24), WHITE, "Metal", axis="z")
    soft(g, "ball", "Light", 0.6, (0, H - 0.4, 0), RED, "Neon")


def cameras(g):
    g.box("Rack", (9, 8, 1), (0, 5, -0.6), IRON, "Metal")
    for i in range(3):
        for k in range(2):
            s = soft(g, "box", "Screen", (2.6, 2, 0.2), (-2.9 + i * 2.9, 4 + k * 2.6, 0.1), (24, 60, 54), "Neon")
            soft(g, "box", "Ground", (2.5, 0.64, 0.26), (-2.9 + i * 2.9, 3.36 + k * 2.6, 0.1), (40, 110, 90), "Neon")
            soft(g, "box", "Shape", (0.4, 0.9, 0.32), (-3.5 + i * 3 + k * 0.4, 3.9 + k * 2.6, 0.1), (120, 255, 190), "Neon")
    g.box("Desk", (9, 0.4, 2.6), (0, 2.6, 1), (92, 78, 62), "Wood")


def beacon(g):
    g.cyl("Base", 1, 4, (0, 0.5, 0), YELLOW, "Metal")
    g.cyl("Body", 4, 2, (0, 3, 0), IRON, "Metal")
    b = soft(g, "cyl", "Lamp", 1.6, 1.8, (0, 5.8, 0), (255, 120, 40), "Neon")
    b.light("PointLight", (255, 130, 50), 0.9, 14)
    soft(g, "cyl", "Cap", 0.4, 2.2, (0, 6.8, 0), IRON, "Metal")


def rack(g):
    g.box("Back", (10, 8, 0.4), (0, 5, -1), (66, 78, 54), "Metal")
    for i in range(5):
        x = -4 + i * 2
        soft(g, "box", "Stock", (0.4, 1.8, 0.4), (x, 3.4, -0.5), (146, 84, 42), "Wood")
        soft(g, "box", "Body", (0.44, 1.6, 0.5), (x, 5, -0.5), IRON, "Metal")
        soft(g, "cyl", "Barrel", 2.4, 0.2, (x, 6.9, -0.5), BLACK, "Metal")
    g.box("Shelf", (10.1, 1.2, 2), (0, 1.8, 0), IRON, "Metal")
    use(g, "shop", 0, 4, 2)


def ammo_store(g):
    for x, y, c in ((-2.4, 0, OLIVE), (2.4, 0, OLIVE), (0, 2, (84, 98, 62)), (0, 4, OLIVE)):
        g.box("Case", (4.4, 1.9, 3), (x, y + 0.95, 0), c, "Metal")
        s = soft(g, "box", "Label", (2.4, 0.9, 0.1), (x, y + 0.9, 1.54), shade(c, -0.4), SP)
        s.sign("Back", [label("ПАТРОНЫ", 0.04, 0.1, 0.92, 0.8, (226, 210, 150))], glow=0.2)


def armor(g):
    for x in (-2.4, 2.4):
        soft(g, "cyl", "Stand", 5, 0.4, (x, 2.5, 0), IRON)
        g.box("Vest", (2.6, 2.8, 1.4), (x, 5, 0), (54, 64, 48), "Fabric")
        for k in (-0.7, 0.7):
            soft(g, "box", "Pouch", (0.9, 0.8, 0.4), (x + k, 4.4, 0.86), (70, 82, 60), "Fabric")
        soft(g, "ball", "Helmet", 1.9, (x, 7.4, 0), (54, 64, 48), "Metal", shadow=True)
    g.box("Base", (8, 0.4, 3), (0, 0.2, 0), IRON, "Metal")


def batteries(g):
    for i in range(3):
        for k in range(2):
            x, y = -2.7 + i * 2.7, 0.2 + k * 3.2
            g.box("Cell", (2.4, 2.8, 2.8), (x, y + 1.4, 0), (40, 46, 54), SP)
            soft(g, "box", "Band", (2.44, 0.5, 2.84), (x, y + 2.3, 0), (40, 130, 210), "Neon")
            soft(g, "cyl", "Pole", 0.3, 0.4, (x - 0.6, y + 2.95, 0.6), RED, "Metal")
            soft(g, "cyl", "Pole", 0.3, 0.4, (x + 0.6, y + 2.95, 0.6), YELLOW, "Metal")
    soft(g, "rod", "Cable", (-3, 6.6, 0.6), (3, 6.6, 0.6), 0.2, RED, SP)


def solar(g):
    """the switchboard inside; the panels stand on the hill"""
    panel(g, 6, 4)
    o = g.model("Outside", CF())
    o.at = CF()
    for i in range(4):
        x = -24 + i * 12
        m = o.model("Solar", T(x, 21, 1.6 if False else -1))
        m.box("Panel", (10, 0.4, 6), T(0, 3, 0) * RX(34), (34, 60, 130), "Glass", refl=0.1, solid=False)
        soft(m, "box", "Frame", (10.4, 0.3, 6.4), T(0, 2.8, -0.1) * RX(34), STEEL, "Metal")
        soft(m, "box", "Leg", (0.4, 3, 0.4), (0, 1.4, -1), IRON, "Metal")


def windmill(g):
    generator(g, (90, 150, 160), 0.9)
    o = g.model("Outside", CF())
    o.at = CF()
    for x in (-44, 44):
        m = o.model("Wind", T(x, 30, -8))
        m.cyl("Mast", 26, 1.2, (0, 13, 0), WHITE, "Metal", solid=False)
        soft(m, "box", "Head", (1.6, 1.6, 4), (0, 26, 0.6), WHITE, "Metal")
        b = m.model("Blades", T(0, 26, 3))
        b.box("Axis", (0.6, 0.6, 0.6), (0, 0, 0), IRON, "Metal", solid=False)
        for a in (0, 120, 240):
            soft(b, "box", "Blade", (1.1, 11, 0.3), RZ(a) * T(0, 6, 0), WHITE, "Metal", shadow=True)


def treadmill(g):
    g.box("Deck", (3.4, 0.7, 7), (0, 0.4, 0), IRON, "Metal")
    soft(g, "box", "Belt", (2.6, 0.1, 6.4), (0, 0.8, 0), BLACK, SP)
    for x in (-1.6, 1.6):
        soft(g, "rod", "Post", (x, 0.6, -3), (x, 5, -3.4), 0.3, STEEL)
        soft(g, "rod", "Rail", (x, 4, -3.2), (x, 4, -0.6), 0.3, YELLOW)
    s = soft(g, "box", "Screen", (3, 1.6, 0.3), T(0, 5.2, -3.4) * RX(-20), BLACK, SP)
    s.sign("Back", [label("БЕГИ", 0.1, 0.15, 0.8, 0.7, (120, 255, 150))], glow=1)


def weights(g):
    g.box("Bench", (2.4, 1.4, 6), (0, 1.4, 0), (190, 50, 42), "Fabric")
    for x in (-1.9, 1.9):
        soft(g, "box", "Post", (0.4, 5.4, 0.4), (x, 2.7, -2.2), IRON, "Metal")
    soft(g, "cyl", "Bar", 9, 0.3, (0, 5.4, -2.2), STEEL, "Metal", axis="x")
    for s in (-1, 1):
        for k, d in enumerate((3, 2.6, 2)):
            soft(g, "cyl", "Plate", 0.5, d, (s * (3 + k * 0.6), 5.4, -2.2), ((190, 50, 42), BLACK, YELLOW)[k], "Metal", axis="x", shadow=True)


def bag(g):
    soft(g, "rod", "Chain", (0, H, 0), (0, 9, 0), 0.24, STEEL)
    g.cyl("Bag", 6, 2.6, (0, 6, 0), (180, 48, 40), "Fabric")
    for y in (3.4, 8.6):
        soft(g, "cyl", "Band", 0.6, 2.7, (0, y, 0), BLACK, SP)
    soft(g, "box", "Mat", (8, 0.3, 6), (0, 0.16, 0), (60, 110, 170), "Fabric")


def drill(g, c):
    g.box("Frame", (5, 1, 5), (0, 0.5, 0), IRON, "Metal")
    for x in (-2, 2):
        g.box("Post", (0.6, 10, 0.6), (x, 5, 0), c, "Metal")
    g.box("Motor", (3.4, 3, 3), (0, 8.4, 0), c, "Metal")
    for i in range(6):
        soft(g, "cyl", "Screw", 0.8, 2.4 - i * 0.3, (0, 6.4 - i * 0.9, 0), STEEL if i % 2 else IRON, "Metal")
    for i in range(6):
        a = i * 1.05
        soft(g, "box", "Ore", (1.2, 1, 1.1), T(math.cos(a) * 3, 0.5, math.sin(a) * 3) * RY(i * 40) * RZ(20), (250, 196, 52) if i % 2 else (96, 90, 84), "Slate")


def reactor(g):
    g.cyl("Pit", 1.2, 13, (0, 0.6, 0), DARK, "Metal")
    g.cyl("Core", 8, 6, (0, 5, 0), (90, 110, 104), "Metal")
    b = soft(g, "cyl", "Glow", 5, 6.2, (0, 5, 0), (110, 255, 170), "Neon")
    b.light("PointLight", (110, 255, 170), 1.6, 30)
    for i in range(8):
        soft(g, "box", "Rib", (0.8, 8.4, 0.8), RY(i * 45) * T(0, 5, 3.2), IRON, "Metal", shadow=True)
    soft(g, "cyl", "Cap", 1.4, 7, (0, 9.6, 0), YELLOW, "Metal", shadow=True)
    for i in range(4):
        soft(g, "rod", "Pipe", RY(i * 90 + 45).point((2, 10, 0)), RY(i * 90 + 45).point((5.8, H, 0)), 1, RUST)
    radiation(g, T(0, 5, 3.3), 2.6)


def cooling(g):
    g.box("Body", (8, 6, 4), (0, 3, 0), (110, 130, 140), "Metal")
    for x in (-2, 2):
        soft(g, "cyl", "Fan", 0.3, 3.2, (x, 3.2, 2.05), BLACK, "Metal", axis="z")
        for a in (0, 60, 120):
            soft(g, "box", "Blade", (2.9, 0.5, 0.2), T(x, 3.2, 2.2) * RZ(a), STEEL, "Metal")
    soft(g, "rod", "Pipe", (-4, 5, 0), (-6.6, 5, 0), 0.8, (90, 180, 250), "Neon")


# ---- the hall
def map_table(g):
    g.box("Table", (8, 3, 5), (0, 1.5, 0), WOOD, "Wood")
    soft(g, "box", "Map", (7.4, 0.1, 4.4), (0, 3.06, 0), (190, 178, 132), SP)
    for x, z, w, d, c in ((-2.4, -1, 1.6, 1, (140, 78, 60)), (1.6, -1.2, 2, 0.8, (110, 122, 122)), (-1.2, 1.1, 1.2, 1.2, (84, 130, 60)), (2.4, 1, 1, 1.4, (60, 110, 170))):
        soft(g, "box", "House", (w, 0.3, d), (x, 3.2, z), c, SP)
    soft(g, "box", "Road", (0.4, 0.05, 4.4), (0.3, 3.12, 0), IRON, SP)
    soft(g, "cyl", "Pin", 0.9, 0.16, (1.6, 3.7, -1.2), RED, "Neon")
    b = soft(g, "box", "Lamp", (4, 0.3, 1.2), (0, 9, 0), (255, 226, 170), "Neon")
    b.light("SpotLight", (255, 226, 170), 2, 16, angle=80)
    use(g, "map", 0, 4, 0)


def sofa(g):
    g.box("Seat", (9, 1.6, 3.4), (0, 0.9, 0), (120, 62, 52), "Fabric")
    g.box("Back", (9, 3.6, 1), (0, 2.4, -1.5), (106, 54, 46), "Fabric")
    for x in (-4.6, 4.6):
        g.box("Arm", (1, 2.6, 3.6), (x, 1.4, 0), (106, 54, 46), "Fabric")
    for x, c in ((-2.6, (214, 164, 48)), (2.4, (70, 110, 150))):
        soft(g, "box", "Pillow", (1.8, 1.6, 0.6), T(x, 2.4, -0.7) * RX(-14) * RZ(10), c, "Fabric")
    soft(g, "box", "Rug", (12, 0.08, 7), (0, 0.24, 3), (150, 110, 70), "Fabric")


def jukebox(g):
    g.box("Body", (4, 5.4, 2.6), (0, 2.7, 0), (150, 60, 40), "Wood")
    g.cyl("Top", 2.6, 4, (0, 5.4, 0), (150, 60, 40), "Wood", axis="z", solid=False)
    for i, c in enumerate(((255, 90, 90), (255, 200, 70), (90, 230, 140))):
        soft(g, "cyl", "Arc", 0.2 + i * 0.05, 3.6 - i * 0.7, (0, 5.4, 1.24), c, "Neon", axis="z")
    soft(g, "box", "Grill", (3, 2, 0.1), (0, 1.8, 1.32), (240, 190, 90), "Fabric")


# ---- the street in front of the gate
def spikes(g):
    for s in (-1, 1):
        for i in range(4):
            x = s * (11 + i * 4)
            soft(g, "box", "Beam", (3.6, 0.5, 0.5), (x, 0.6, 9), WOOD, "Wood", shadow=True)
            for k in range(3):
                soft(g, "rod", "Spike", (x - 1.2 + k * 1.2, 0.3, 8.6), (x - 1.2 + k * 1.2, 2.6, 11.4), 0.36, PLANK, "Wood", shadow=True)
    for i in range(5):
        soft(g, "box", "Plate", (2.4, 0.16, 2.4), T(-5 + i * 2.5, 0.2, 11 + (i % 2) * 2.4), IRON, "Metal")
        for k in range(4):
            soft(g, "rod", "Nail", (-5.7 + i * 2.5 + (k % 2) * 1.3, 0.2, 10.4 + (i % 2) * 2.4 + (k // 2) * 1.2), (-5.7 + i * 2.5 + (k % 2) * 1.3, 1, 10.4 + (i % 2) * 2.4 + (k // 2) * 1.2), 0.16, STEEL)


def wire(g):
    for s in (-1, 1):
        for i in range(6):
            x = s * (12 + i * 3.4)
            soft(g, "rod", "Post", (x, 0, 16), (x, 4, 16), 0.3, IRON)
            for y in (1, 2.2, 3.4):
                for q in (-14, 14):
                    soft(g, "box", "Wire", (3.6, 0.12, 0.12), T(x + s * 1.7, y, 16) * RZ(q), STEEL, "Metal")
    for i in range(4):
        soft(g, "cyl", "Coil", 0.5, 2, (-4.5 + i * 3, 0.8, 16.4), STEEL, "Metal", axis="x", t=0.4)


def turret(g, x, y, z=0.6):
    m = g.model("Turret", T(x, y, z))
    m.box("Base", (3, 0.8, 3), (0, 0.4, 0), IRON, "Metal", solid=False)
    h = m.model("Head", T(0, 2, 0) * RY(180))
    h.box("Joint", (0.4, 0.4, 0.4), (0, 0, 0), BLACK, SP, solid=False)
    soft(h, "box", "Body", (2, 1.6, 2.6), (0, 0, 0), (96, 110, 72), "Metal", shadow=True)
    for q in (-0.5, 0.5):
        soft(h, "cyl", "Barrel", 2.8, 0.4, (q, 0.1, -2.4), BLACK, "Metal", axis="z")
    soft(h, "ball", "Eye", 0.6, (0, 0.8, -1.2), RED, "Neon")
    soft(h, "box", "Ammo", (1, 1.2, 1.4), (1.5, -0.1, 0.4), OLIVE, "Metal")


def floodlights(g):
    for s in (-1, 1):
        m = g.model("Flood", T(s * 28.5, 23, 1.6))
        soft(m, "box", "Leg", (0.5, 2, 0.5), (0, 0.8, 0), IRON, "Metal")
        soft(m, "box", "Case", (4, 2.6, 1.2), T(0, 2.8, 0.4) * RX(28), IRON, "Metal")
        b = soft(m, "box", "Bulb", (3.6, 2.2, 0.2), T(0, 2.6, 1.05) * RX(28), (255, 250, 230), "Neon")
        b.light("SpotLight", (255, 248, 226), 5, 60, angle=80, face="Back", shadows=True)


def flame(g):
    for s in (-1, 1):
        m = g.model("Flame", T(s * 9, 0, 3.4))
        soft(m, "cyl", "Tank", 3, 1.6, (s * 1.4, 1.6, -0.6), RUST, "Metal")
        soft(m, "rod", "Pipe", (s * 1.4, 2.6, -0.6), (0, 2.6, 1.4), 0.5, IRON)
        soft(m, "cyl", "Nozzle", 1, 0.9, (0, 2.6, 1.6), BLACK, "Metal", axis="z")
        soft(m, "ball", "Pilot", 0.5, (0, 2.6, 2.2), (255, 150, 50), "Neon")
