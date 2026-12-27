"""The bunker of the story. The gate and the lock (01) stand on the level of the street, a slope leads 18 studs down to
the disinfection, the round door and the hall. The plan of the rooms is in tools/plan.py, what stands in them is in
tools/rooms.py, the machines for sale are in tools/machines.py, their prices and names are in game/Builds.lua.
"""
import random

import flicker
import lobby
import machines as M
import plan
import rooms
from lobby import DARK, RUST, alarm, hazard, radiation, shade
from machines import use
from plan import BLACK, BLUE, BY, COLD, DEEP, DOORS, GREEN, INK, IRON, RAMP_A, RED, ROOMS, SECTOR_B, SP, STEEL, T_WALL, WARM, WINDOWS, YELLOW, Room, soft
from scene import CF, PARTS, Node, RX, RY, RZ, T, label, walk

rnd = random.Random(9)
LOCK = Room("lock", 1, "Шлюз", -25.7, 25.7, -18, -1.3, 13)
LOCKED = [i for i, _, _ in SECTOR_B]


# ================================================================ what is seen from the street
def front(root):
    f = root.folder("Front")
    c = (118, 118, 110)
    # the wall of the gate with two loopholes on each side
    for s in (-1, 1):
        f.box("Wall", (4, 14, 3), (s * 9, 7, -0.5), c)
        f.box("Wall", (4, 14, 3), (s * 24, 7, -0.5), c)
        f.box("Wall", (11, 4, 3), (s * 16.5, 2, -0.5), c)
        f.box("Wall", (11, 7.4, 3), (s * 16.5, 10.3, -0.5), c)
        f.box("Wall", (1, 2.6, 3), (s * 16.5, 5.3, -0.5), c)
        soft(f, "box", "Lip", (11.6, 0.4, 3.8), (s * 16.5, 4.0, -0.4), IRON, "Metal")
        soft(f, "box", "Lip", (11.6, 0.4, 3.8), (s * 16.5, 6.7, -0.4), IRON, "Metal")
        hazard(f, T(s * 8.1, 6, 1.06), 12, 1.6, 0.1)
        p = f.box("Pylon", (5, 22, 6), (s * 28.5, 11, 0), DARK)
        soft(p.children and f or f, "box", "Cap", (5.8, 1, 6.8), (s * 28.5, 22.4, 0), c, shadow=True)
        a = f.model("WallLamp", T(s * 11.4, 11, 1.4))
        soft(a, "box", "Case", (1.6, 0.6, 1.4), (0, 0, 0), IRON, "Metal")
        b = soft(a, "box", "Bulb", (1.2, 0.2, 1), (0, -0.36, 0), WARM, "Neon")
        b.light("SpotLight", WARM, 3, 30, angle=110)
    f.box("Lintel", (52, 6, 5), (0, 17, -0.6), DARK)
    f.box("Wall", (14.2, 3.4, 2.6), (0, 12.6, -0.7), c)
    soft(f, "box", "Edge", (54, 1, 6), (0, 20.4, -0.4), c, shadow=True)
    b = soft(f, "box", "Board", (17, 4, 0.4), (0, 17, 2.1), (18, 20, 22), "Metal")
    b.sign("Back", [label("БУНКЕР", 0.04, 0.06, 0.56, 0.88, (236, 232, 220)), label("365", 0.62, 0.06, 0.34, 0.88, (255, 70, 50), name="Day")], glow=1)
    for s in (-1, 1):
        radiation(f, T(s * 14, 17, 2.0), 4.4)


def hill(root):
    hill = root.folder("Hill")
    for s in (-1, 1):
        x = 31.0
        while x < 146:
            w, h = rnd.uniform(13, 20), rnd.uniform(24, 40)
            hill.box("Cliff", (w + 5, h, 22), T(s * (x + w / 2), h / 2 - 2, -8 + rnd.uniform(-2.5, 1.5)) * RY(rnd.uniform(-9, 9)) * RZ(rnd.uniform(-4, 4)), shade((112, 106, 96), rnd.uniform(-0.12, 0.08)), "Rock")
            hill.box("Cliff", (w * 0.7, h * 0.4, 9), T(s * (x + w * rnd.uniform(0.2, 0.8)), h * 0.14, 3) * RY(rnd.uniform(-24, 24)) * RZ(rnd.uniform(-8, 8)), shade((118, 112, 100), rnd.uniform(-0.12, 0.08)), "Rock")
            soft(hill, "box", "Leaf", (w + 7, 2.4, 21), T(s * (x + w / 2), h - 2.4, -8) * RY(rnd.uniform(-9, 9)) * RZ(rnd.uniform(-4, 4)), (84, 98, 62), "Grass")
            x += w
    hill.box("Top", (110, 20, 30), (0, 30, -18), (108, 102, 92), "Rock")
    hill.box("Top", (64, 12, 20), T(6, 44, -20) * RZ(3), (114, 108, 98), "Rock")
    soft(hill, "box", "Leaf", (112, 2, 31), (0, 40.4, -18), (84, 98, 62), "Grass")
    for i in range(11):
        lobby.pine(hill, -96 + i * 19 + rnd.uniform(-5, 5), -14, rnd.uniform(15, 24), (62, 92, 58), 28 if abs(-96 + i * 19) > 56 else 41)


def gate(root):
    """two leaves that stand closed here and slide 7.4 studs to the sides"""
    g = root.folder("Gate")
    for name, s in (("GateL", -1), ("GateR", 1)):
        m = g.model(name)
        m.box("Leaf", (7.1, 11, 1.2), (s * 3.55, 5.5, -2.7), (104, 110, 104), "Metal")
        for y in (0.7, 5.5, 10.3):
            soft(m, "box", "Rib", (7, 0.8, 0.3), (s * 3.55, y, -2.0), IRON, "Metal")
        for x in (0.5, 6.6):
            soft(m, "box", "Rib", (0.7, 11, 0.32), (s * x, 5.5, -1.99), IRON, "Metal")
        hazard(m, T(s * 3.55, 3.1, -1.98) * RZ(90), 5.4, 1.4, 0.1)
        for y in (1.8, 4.4, 6.6, 9.2):
            for x in (1.2, 5.9):
                soft(m, "cyl", "Bolt", 0.3, 0.5, (s * x, y, -1.95), STEEL, "Metal", axis="z")
        soft(m, "box", "Window", (2.4, 0.7, 1.3), (s * 3.55, 8, -2.7), (150, 190, 200), "Glass", t=0.35)
        soft(m, "cyl", "Wheel", 0.3, 2.4, (s * 3.2, 5, -3.5), RUST, "Metal", axis="z")
    g.box("Block", (14.2, 11, 1), (0, 5.5, -2.7), (0, 0, 0), SP, t=1)
    a = alarm(g, T(-7.2, 12.2, 1.4) * RX(90))
    alarm(g, T(7.2, 12.2, 1.4) * RX(90))
    for name, x, z, turn in (("In", 9.4, -2.4, 180), ("Out", 11.4, 1.3, 0)):
        p = g.model("Panel" + name, T(x, 4.6, z) * RY(turn))
        soft(p, "box", "Case", (1.8, 2.6, 0.5), (0, 0, 0), YELLOW, "Metal")
        soft(p, "cyl", "Button", 0.3, 0.9, (0, 0.5, 0.32), (70, 220, 90), "Neon", axis="z")
        soft(p, "cyl", "Button", 0.3, 0.9, (0, -0.6, 0.32), RED, "Neon", axis="z")
        use(p, "gate", 0, 0, 0.6)

# ================================================================ the rooms
def day_board(m, f):
    b = soft(m, "box", "Экран", (14.4, 3, 0.1), f, (14, 16, 20), SP)
    b.sign("Back", [label("ДЕНЬ", 0.05, 0.08, 0.42, 0.84, INK), label("1", 0.5, 0.02, 0.46, 0.96, (255, 70, 50), name="Day")], glow=1)


def stash(m):
    """the shelves where all players keep their things"""
    for x in (-5, 0, 5):
        soft(m, "box", "Стойка", (0.3, 8, 2.8), (x, 4, 0), IRON, "Metal", shadow=True)
    for y in (0.6, 3, 5.4, 7.8):
        soft(m, "box", "Полка", (10.4, 0.24, 2.8), (0, y, 0), M.PLANK, "WoodPlanks", shadow=True)
    m.box("Коллизия", (10.4, 8, 2.8), (0, 4, 0), (0, 0, 0), SP, t=1)
    for x, y, c in ((-4, 0.7, M.OLIVE), (-1.6, 0.7, (150, 110, 66)), (3, 0.7, (70, 96, 120)), (-3.4, 3.1, (150, 110, 66)), (2.4, 5.5, (150, 110, 66)), (-2.2, 5.5, M.OLIVE)):
        soft(m, "box", "Коробка", (1.9, 1.5, 2), T(x, y + 0.85, 0) * RY(rnd.uniform(-9, 9)), c, "Fabric", shadow=True)
    for x in (0.8, 1.6, 2.4, 3.2):
        M.tin(m, x, 3.1, 0.3, (196, 60, 44))
    s = soft(m, "box", "Вывеска", (6.4, 1.3, 0.2), (0, 9, 1), (22, 27, 32), "Metal")
    s.sign("Back", [label("ОБЩИЙ СКЛАД", 0.05, 0.08, 0.9, 0.84, YELLOW)], glow=0.8)
    use(m, "stash", 0, 3, 2)


def interior(root, deep):
    """a folder for every room: walls, doors, things"""
    all_ = root.folder("Помещения")
    # the lock on the level of the street
    g = all_.folder("01_Шлюз")
    w = g.folder("Стены")
    wall, dark = plan.CONC, (100, 101, 97)
    w.box("Floor", (52, 1, 20), (0, -0.4, -8.6), (108, 110, 108), shadow=False)
    w.box("Ceiling", (52, 1, 18), (0, 13.5, -9.6), dark)
    for s in (-1, 1):
        w.box("Wall", (T_WALL, 13, 16), (s * 25.35, 6.5, -10), wall)
        w.box("Wall", (17, 13, T_WALL), (s * 16.8, 6.5, -17.65), wall)
        plan.lining(w, T(s * 25, 0, 0) * RY(-90 * s), *sorted((-17.3 * s, -2 * s)), 0, 13, LOCK, True)
        plan.lining(w, T(0, 0, -17.3), *sorted((s * 8.4, s * 25)), 0, 13, LOCK, True)
        soft(w, "box", "Косяк", (0.8, 10.4, 1.7), (s * 8.1, 5.2, -17.65), YELLOW, "Metal")
    w.box("Wall", (17, 3, T_WALL), (0, 11.5, -17.65), wall)
    soft(w, "box", "Перемычка", (17, 0.8, 1.72), (0, 10.3, -17.65), YELLOW, "Metal")
    for z in (-6, -13):
        soft(w, "box", "Beam", (50, 0.8, 1), (0, 12.6, z), dark)
    plan.plate(w, T(0, 11.7, -17.0), 1, "ШЛЮЗ · ВХОД В УБЕЖИЩЕ", 13, 1.8)
    rooms.lock(rooms.Inside(LOCK, g), deep)
    # everything else lies deep
    low = all_.folder("Спуск")
    if deep:
        low.at = T(0, -deep, 0)
        rooms.slope(low)
    folders = {}
    for r in ROOMS:
        g = folders[r.id] = all_.folder(r.folder)
        g.at = T(0, -deep, 0)
        plan.walls(g.folder("Стены"), r)
        o = rooms.Inside(r, g)
        if r.id == "hall":
            rooms.hall(o, day_board)
        elif r.id == "storage":
            rooms.storage(o, stash)
        elif r.sector:
            rooms.sector_b(o)
        else:
            rooms.FILL[r.id](o)
    for d in DOORS:
        g = folders[d[0]]
        plan.door(next((c for c in g.children if c.name == "Двери"), None) or g.folder("Двери"), d)
    for d in WINDOWS:
        plan.sill(next(c for c in folders[d[0]].children if c.name == "Двери"), d)


def plugs(root, deep):
    """the shutters of the rooms that are not opened yet"""
    g = root.folder("Plugs")
    g.at = T(0, -deep, 0)
    for id in LOCKED:
        r = BY[id]
        m = g.model("Door_" + id, T((r.x0 + r.x1) / 2, 0, r.z1))
        m.box("Shutter", (9, 9.6, 0.7), (0, 4.8, 0), (96, 102, 100), "CorrodedMetal")
        for y in range(1, 10, 2):
            soft(m, "box", "Rib", (9, 0.3, 0.2), (0, y, 0.42), IRON, "Metal")
        s = soft(m, "box", "Sign", (5, 2.2, 0.1), (0, 5.2, 0.6), YELLOW, "Metal")
        s.sign("Back", [label("ЗАКРЫТО", 0.06, 0.1, 0.88, 0.8, BLACK)], glow=0.3)


# ================================================================ things to build
LEFT = lambda z: (T(-11, 0, z) * RY(90), (-5.6, z))
RIGHT = lambda z: (T(11, 0, z) * RY(-90), (5.6, z))
BACK = lambda x: (T(x, 0, -15.2), (x, -9.4))
MID = lambda z: (T(0, 0, z), (0, z + 5))
COPPER, TINT, GREEN2 = (170, 104, 62), (74, 118, 150), (84, 130, 96)
AT = lambda r, side, u, depth, pad: (BY[r].side(side, u, depth), pad)
# the room, its pad, the things: name, (frame, place of the pad), builder. These rooms use the coordinates of the plan
PLACES = {
    "storage": ((27.5, -86.5), [("shelf1", AT("storage", "e", -84, 3, (72, -84)), lambda g: M.shelf_big(g, STEEL)), ("shelf2", AT("storage", "e", -92, 3, (72, -92)), lambda g: M.shelf_big(g, STEEL)),
                                ("shelf3", AT("storage", "e", -100, 3, (72, -100)), lambda g: M.shelf_big(g, M.PLANK)), ("shelf4", AT("storage", "e", -108, 3, (72, -108)), lambda g: M.shelf_big(g, M.PLANK)),
                                ("pallet", AT("storage", "s", 44, 5, (44, -105)), M.pallet), ("safe", AT("storage", "n", 71.4, 3.6, (65.4, -82.4)), M.safe)]),
    "generator": ((57, -124.6), [("gen1", AT("generator", "w", -138.6, 4.4, (44, -138.6)), M.gen1), ("panel", AT("generator", "s", 64, 1.6, (64, -163)), M.panel), ("tank", AT("generator", "e", -138.8, 4.6, (71.4, -138.8)), M.tank),
                                 ("gen2", AT("generator", "w", -150.4, 4.4, (44, -150.4)), lambda g: M.generator(g, (62, 110, 150), 1.25)), ("gen3", AT("generator", "s", 45.6, 4.4, (45.6, -160)), lambda g: M.generator(g, (150, 60, 50), 1.5))]),
    "kitchen": ((-27.5, -86.5), [("stove", AT("kitchen", "w", -92.6, 2.9, (-71.6, -92.6)), M.stove), ("fridge", AT("kitchen", "w", -107.4, 3, (-71.6, -107.4)), M.fridge), ("sink", AT("kitchen", "w", -100, 2.9, (-71.6, -100)), M.sink),
                                 ("dining", (T(-42, 0, -106.6), (-42, -99.4)), M.dining), ("pantry", AT("kitchen", "n", -40, 3, (-40, -83)), M.pantry)]),
    "bedroom": ((-57, -124.6), [("bunk1", AT("bedroom", "s", -57.4, 3.6, (-57.4, -162.4)), lambda g: M.bunk(g, 0)), ("bunk2", AT("bedroom", "s", -67.6, 3.6, (-67.6, -162.4)), lambda g: M.bunk(g, 1)),
                                ("wardrobe", AT("bedroom", "w", -138, 2.4, (-73, -138)), M.wardrobe), ("shower", AT("wash", "s", -102.4, 5, (-102.4, -161)), M.shower), ("tv", AT("bedroom", "w", -162.4, 2, (-74.4, -156.6)), M.tv)]),
    "medbay": ((103, -117.6), [("couch", AT("medbay", "n", 118, 7.5, (118, -88)), M.couch), ("medcab", AT("medbay", "e", -98, 2, (118.6, -98)), M.medcab), ("lab", AT("medbay", "w", -102.6, 2.6, (87.4, -102.6)), M.lab)]),
    "water": ((90.6, -149), [("filter1", AT("water", "n", 101.6, 5, (101.6, -138.4)), lambda g: M.water_filter(g, TINT)), ("filter2", AT("water", "n", 109.8, 5, (109.8, -138.4)), lambda g: M.water_filter(g, GREEN2)),
                             ("filter3", AT("water", "n", 118, 5, (118, -138.4)), lambda g: M.water_filter(g, COPPER)), ("cistern", AT("water", "e", -146, 5, (115, -147)), M.cistern)]),
    "radio": ((22, -128.4), [("station", AT("radio", "e", -149, 3, (24.8, -150)), M.station), ("cameras", AT("radio", "e", -160.2, 2.6, (24.8, -160)), M.cameras), ("antenna", (T(29.4, 0, -141.4), (23.4, -141.4)), M.antenna),
                             ("beacon", (T(-29.6, 0, -136.4), (-29.6, -141.8)), M.beacon)]),
    "rest": (None, [("sofa", (T(-103, 0, -81.6) * RY(180), (-103, -87.6)), M.sofa), ("jukebox", AT("rest", "e", -103.4, 2.6, (-87, -103.4)), M.jukebox)]),
}
# the rooms of the sector B have a frame of their own: the door is at +Z, x from -13.5 to 13.5, z from -17.5 to 17.5
SMALL = {
    "workshop": [("bench", BACK(0), M.workbench), ("press", LEFT(-4), M.press), ("lathe", RIGHT(-4), M.lathe), ("toolwall", LEFT(9), M.toolwall)],
    "farm": [("crop1", LEFT(-11), lambda g: M.plants(g, (238, 200, 62))), ("crop2", RIGHT(-11), lambda g: M.plants(g, (240, 140, 50))), ("crop3", LEFT(-2), lambda g: M.plants(g, (196, 158, 104))),
             ("crop4", RIGHT(-2), lambda g: M.plants(g, (206, 52, 44))), ("crop5", LEFT(7), lambda g: M.plants(g, (186, 204, 84))), ("crop6", RIGHT(7), lambda g: M.plants(g, (250, 150, 40))), ("compost", BACK(0), M.compost)],
    "armory": [("rack", BACK(0), M.rack), ("ammostore", LEFT(-3), M.ammo_store), ("armor", RIGHT(-3), M.armor)],
    "battery": [("batt1", LEFT(-7), M.batteries), ("batt2", RIGHT(-7), M.batteries), ("solar", BACK(0), M.solar), ("wind", LEFT(6), M.windmill)],
    "gym": [("treadmill", (LEFT(-4)[0], (-4.2, -4)), M.treadmill), ("weights", RIGHT(-4), M.weights), ("bag", BACK(0), M.bag)],
    "mine": [("drill1", (LEFT(-7)[0], (-4.8, -7)), lambda g: M.drill(g, YELLOW)), ("drill2", (RIGHT(-7)[0], (4.8, -7)), lambda g: M.drill(g, (70, 120, 160))), ("drill3", (T(0, 0, -13.4), (0, 1)), lambda g: M.drill(g, (170, 60, 46)))],
    "reactor": [("core", (T(0, 0, -6), (0, 4.4)), M.reactor), ("control", LEFT(9), lambda g: M.panel(g, 8, 6)), ("cooling", RIGHT(9), M.cooling)],
}
FLOOR = dict(farm=((96, 82, 62), "Ground"), gym=((70, 78, 92), "Fabric"), mine=((92, 82, 72), "Slate"), reactor=((84, 98, 92), "DiamondPlate"), battery=((96, 102, 108), "DiamondPlate"),
             workshop=((112, 108, 100), "Concrete"), armory=((100, 104, 94), "Concrete"))
# on the level of the street: frame, the place of the pad
STREET = [
    ("spikes", (-12, -9.6), M.spikes), ("wire", (-18, -9.6), M.wire), ("turret1", (12, -9.6), lambda g: M.turret(g, -14, 20.9)), ("turret2", (18, -9.6), lambda g: M.turret(g, 14, 20.9)),
    ("flood", (-12, -14.2), M.floodlights), ("flame", (-18, -14.2), M.flame), ("turret3", (12, -14.2), lambda g: M.turret(g, -24, 20.9)), ("turret4", (18, -14.2), lambda g: M.turret(g, 24, 20.9)),
]
# things with many levels: only a pad and a small board. The gate has its pad in the lock, the others lie deep
LEVELS = [("pack", (-26.6, -108.4)), ("price", (22, -108)), ("damage", None), ("health", (112, -105))]


def hall_lamps(g):
    """rings of light around the columns and long lamps over the middle"""
    for x in (-16, 16):
        for z in (-92, -116):
            for s in (-1, 1):
                soft(g, "box", "Кольцо", (4.6, 0.3, 0.3), (x, 12.6, z + s * 2.15), COLD, "Neon")
                soft(g, "box", "Кольцо", (0.3, 0.3, 4.6), (x + s * 2.15, 12.6, z), COLD, "Neon")
            b = soft(g, "box", "Свет", (0.4, 0.4, 0.4), (x, 12.6, z - 2.6), COLD, "Neon", t=1)
            b.light("PointLight", COLD, 1.1, 34)
    for z in (-86, -122):
        rooms.f.lamp(g, 0, 14.6, z, 0, COLD, 1.4, 38, 12)


def equip(m, r):
    """what a bought room gets: a board that it works, and bright lamps between the old ones"""
    x, z = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
    side, u, w = next((s, u, w) for id, s, u, w, *_ in DOORS if id == r.id and s in ("n", "s", "w") and not (id == "kitchen" and s == "e"))
    b = soft(m, "box", "Табло", (4, 1.4, 0.2), r.side(side, u + (-1 if side != "w" else 1) * (w / 2 + 3.6), 0.2, 7.2), (14, 30, 22), SP)
    b.sign("Back", [label("РАБОТАЕТ", 0.05, 0.1, 0.9, 0.8, (120, 255, 150))], glow=1)
    warm = r.id in ("kitchen", "bedroom")
    c = (255, 232, 204) if warm else COLD
    for s in (-1, 1):
        for q in (-1, 1):
            soft(m, "box", "Панель", (6, 0.16, 1), (x + s * (r.x1 - r.x0) * 0.3, r.h - 0.14, z + q * (r.z1 - r.z0) * 0.3), c, "Neon")
    soft(m, "box", "Свет", (0.4, 0.4, 0.4), (x, r.h - 2, z), c, "Neon", t=1).light("PointLight", c, 1.0, 40)


def pad(g, name, at):
    g.box("Pad_" + name, (5, 0.3, 5), at * T(0, 0.26, 0), (70, 200, 90), "Neon", t=1, solid=False, shadow=False)


def builds(root, deep):
    out = Node("Folder", "Builds")
    pads = root.folder("Pads")
    down = T(0, -deep, 0)
    for name, (px, pz), fn in STREET:
        fn(out.add(Node("Model", name, CF())))
        pad(pads, name, T(px, 0, pz))
    pad(pads, "gate", T(-5.5, 0, -14.2))
    for id, (at, things) in PLACES.items():
        if at:
            equip(out.add(Node("Model", id, down)), BY[id])
            pad(pads, id, down * T(at[0], 0, at[1]))
        for name, (f, (px, pz)), fn in things:
            fn(out.add(Node("Model", name, down * f)))
            pad(pads, name, down * T(px, 0, pz))
    m = out.add(Node("Model", "map", down * T(0, 0, -143.4)))
    M.map_table(m)
    pad(pads, "map", down * T(8.4, 0, -143.4))
    hall_lamps(out.add(Node("Model", "lamps", down)))
    pad(pads, "lamps", down * T(10, 0, -84))
    for id, things in SMALL.items():
        r = BY[id]
        f = down * T((r.x0 + r.x1) / 2, 0, -202)
        pad(pads, id, f * T(0, 0, 21.6))
        m = out.add(Node("Model", id, f))
        soft(m, "box", "Floor", (26.4, 0.12, 34.4), (0, 0.07, 0), *FLOOR[id])
        rooms.f.lamp(m, 0, 12.2, -8, 0, COLD, 1.3, 32)
        rooms.f.lamp(m, 0, 12.2, 8, 0, COLD, 1.3, 32)
        for name, (at, (px, pz)), fn in things:
            fn(out.add(Node("Model", name, f * at)))
            pad(pads, name, f * T(px, 0, pz))
        if id == "workshop":
            pad(pads, "damage", f * T(6.4, 0, -10.4))
    for name, p in LEVELS:
        if p:
            pad(pads, name, down * T(p[0], 0, p[1]))
    return out


def build(deep=DEEP):
    """deep = 0 puts the lower rooms on the level of the street: tools/cells.py makes the map of the walls from it"""
    root = Node("Folder", "Shelter")
    front(root)
    hill(root)
    interior(root, deep)
    gate(root)
    plugs(root, deep)
    out = builds(root, deep)
    if deep:                                                        # no two faces in one plane: they would flicker
        flicker.fix([n for f in (*root.children, out) if f.name not in ("Plugs", "Pads") for n, _, _ in walk(f) if n.cls in PARTS])
    return root, out


if __name__ == "__main__":
    from scene import LIGHTS
    a, b = build()
    n = lambda q, k=PARTS: sum(x.cls in k for x, _, _ in walk(q))
    for c in a.children:
        print(c.name, n(c), n(c, LIGHTS))
        if c.name == "Помещения":
            for q in c.children:
                print("   ", q.name, n(q), n(q, LIGHTS))
    print("Builds", n(b), n(b, LIGHTS))
