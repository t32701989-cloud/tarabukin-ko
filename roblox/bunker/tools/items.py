"""Everything that a player can carry: food, drinks, medicine, fuel, ammo, loot and the weapons.

A thing stands on y = 0 of its model. A weapon has the part Handle in the palm, it looks along -Z and its top is +Y.
"""
from scene import CF, Node, RX, RY, RZ, T, label

STEEL, IRON, DARK, WHITE = (168, 172, 174), (60, 64, 68), (28, 30, 33), (236, 234, 224)
WOOD, BRASS, GOLD = (124, 82, 48), (196, 150, 66), (250, 196, 52)
SP = "SmoothPlastic"


def shade(c, a):
    return tuple(max(0, min(255, v * (1 + a))) for v in c)


def small(g, how, *a, **k):
    """parts of small things never collide and give no shadow"""
    return getattr(g, how)(*a, solid=False, shadow=False, **k)


def item(root, name):
    return root.add(Node("Model", name))


def text(p, s, color=WHITE, face="Back"):
    p.sign(face, [label(s, 0.04, 0.1, 0.92, 0.8, color)], glow=0.1)


# ---------------------------------------------------------------- shapes
def can(g, color, word, h=1.0, d=0.86, dot=None):
    small(g, "cyl", "Tin", h, d, (0, h / 2, 0), STEEL, "Metal")
    small(g, "cyl", "Rim", 0.07, d + 0.05, (0, h - 0.03, 0), shade(STEEL, 0.1), "Metal")
    small(g, "cyl", "Rim", 0.07, d + 0.05, (0, 0.04, 0), shade(STEEL, -0.1), "Metal")
    small(g, "cyl", "Paper", h * 0.72, d + 0.035, (0, h / 2, 0), color, SP)
    small(g, "cyl", "Band", h * 0.12, d + 0.05, (0, h * 0.24, 0), shade(color, -0.35), SP)
    p = small(g, "box", "Label", (d * 0.62, h * 0.3, 0.05), (0, h * 0.56, d / 2 + 0.005), dot or WHITE, SP)
    text(p, word, shade(color, -0.45))


def bottle(g, color, cap, h=1.5, d=0.62, paper=None, word=None, clear=0.25, mat="Glass"):
    small(g, "cyl", "Body", h * 0.62, d, (0, h * 0.31, 0), color, mat, t=clear)
    small(g, "cyl", "Shoulder", h * 0.12, d * 0.76, (0, h * 0.67, 0), color, mat, t=clear)
    small(g, "cyl", "Neck", h * 0.2, d * 0.4, (0, h * 0.8, 0), color, mat, t=clear)
    small(g, "cyl", "Cap", h * 0.1, d * 0.5, (0, h * 0.94, 0), cap, SP)
    if paper:
        small(g, "cyl", "Paper", h * 0.26, d + 0.03, (0, h * 0.34, 0), paper, SP)
        if word:
            text(small(g, "box", "Label", (d * 0.7, h * 0.17, 0.05), (0, h * 0.34, d / 2 + 0.005), WHITE, SP), word, shade(paper, -0.4))


def soda(g, color, band, word):
    small(g, "cyl", "Body", 0.92, 0.6, (0, 0.5, 0), color, "Metal")
    small(g, "cyl", "Low", 0.08, 0.5, (0, 0.04, 0), STEEL, "Metal")
    small(g, "cyl", "Top", 0.08, 0.5, (0, 0.99, 0), STEEL, "Metal")
    small(g, "box", "Ring", (0.12, 0.03, 0.22), (0, 1.04, 0.04), shade(STEEL, 0.2), "Metal")
    small(g, "cyl", "Band", 0.2, 0.63, (0, 0.52, 0), band, SP)
    text(small(g, "box", "Label", (0.46, 0.2, 0.05), (0, 0.52, 0.3), band, SP), word, shade(color, -0.3))


def carton(g, color, word, size=(0.7, 1.2, 0.5), top=None, straw=False):
    w, h, d = size
    small(g, "box", "Box", size, (0, h / 2, 0), color, SP)
    small(g, "box", "Band", (w + 0.03, h * 0.16, d + 0.03), (0, h * 0.14, 0), shade(color, -0.3), SP)
    text(small(g, "box", "Label", (w * 0.86, h * 0.3, 0.04), (0, h * 0.62, d / 2 + 0.01), WHITE, SP), word, shade(color, -0.45))
    if top:
        for s, turn in ((1, 0), (-1, 180)):
            small(g, "wedge", "Roof", (w, h * 0.2, d / 2), T(0, h * 1.1, -s * d / 4) * RY(turn), top, SP)
        small(g, "box", "Crest", (w, h * 0.09, 0.07), (0, h * 1.22, 0), top, SP)
    if straw:
        small(g, "rod", "Straw", (w * 0.2, h, 0), (w * 0.34, h + 0.4, 0), 0.07, WHITE, SP)


def packet(g, color, word, size=(0.9, 1.15, 0.36), pic=None):
    w, h, d = size
    small(g, "box", "Bag", (w, h * 0.7, d), (0, h / 2, 0), color, SP)
    for y, turn in ((h * 0.925, 0), (h * 0.075, 180)):
        small(g, "wedge", "Edge", (w, h * 0.15, d / 2), T(0, y, -d / 4) * RZ(turn), color, SP)
        small(g, "wedge", "Edge", (w, h * 0.15, d / 2), T(0, y, d / 4) * RY(180) * RZ(turn), color, SP)
        small(g, "box", "Seam", (w, 0.08, 0.06), (0, h * 1.02 if turn == 0 else 0.0, 0), shade(color, 0.3), SP)
    if pic:
        small(g, "cyl", "Picture", 0.05, w * 0.5, (0, h * 0.36, d / 2 + 0.01), pic, SP, axis="z")
    text(small(g, "box", "Label", (w * 0.86, h * 0.24, 0.05), (0, h * 0.68, d / 2 + 0.01), WHITE, SP), word, shade(color, -0.4))


def jar(g, inside, lid, word=None, h=1.0, d=0.78):
    small(g, "cyl", "Inside", h * 0.7, d * 0.88, (0, h * 0.38, 0), inside, SP)
    small(g, "cyl", "Glass", h * 0.82, d, (0, h * 0.41, 0), (220, 235, 235), "Glass", t=0.7)
    small(g, "cyl", "Lid", h * 0.16, d * 0.9, (0, h * 0.9, 0), lid, "Metal")
    if word:
        text(small(g, "box", "Label", (d * 0.7, h * 0.32, 0.05), (0, h * 0.42, d / 2), WHITE, SP), word, (70, 50, 40))


# ---------------------------------------------------------------- food
def food(r):
    can(item(r, "stew"), (164, 52, 40), "ТУШЁНКА")
    can(item(r, "beans"), (186, 92, 44), "БОБЫ", 0.95)
    can(item(r, "corn"), (222, 178, 46), "КУКУРУЗА", 0.9)
    can(item(r, "peas"), (92, 142, 62), "ГОРОШЕК", 0.9)
    can(item(r, "soup"), (196, 62, 50), "СУП", 1.15, 0.8)
    can(item(r, "sardines"), (58, 110, 156), "САРДИНЫ", 0.46, 1.05)
    can(item(r, "pineapple"), (236, 196, 70), "АНАНАС", 1.05, 0.9, (250, 240, 190))
    g = item(r, "bread")
    small(g, "box", "Loaf", (1.5, 0.62, 0.84), (0, 0.31, 0), (186, 122, 62), SP)
    small(g, "cyl", "Crust", 1.5, 0.84, (0, 0.62, 0), (164, 98, 46), SP, axis="x")
    for x in (-0.45, 0, 0.45):
        small(g, "box", "Cut", (0.08, 0.06, 0.6), T(x, 1.03, 0) * RY(20), (222, 176, 112), SP)
    g = item(r, "baguette")
    small(g, "cyl", "Loaf", 1.9, 0.44, (0, 0.24, 0), (200, 140, 74), SP, axis="x")
    for x in (-0.95, 0.95):
        small(g, "ball", "End", 0.44, (x, 0.24, 0), (190, 128, 66))
    for x in (-0.6, -0.2, 0.2, 0.6):
        small(g, "box", "Cut", (0.07, 0.05, 0.4), T(x, 0.46, 0) * RY(35), (238, 200, 140), SP)
    packet(item(r, "crackers"), (206, 160, 92), "СУХАРИ", pic=(166, 108, 52))
    g = item(r, "cheese")
    small(g, "wedge", "Cheese", (0.8, 0.62, 1.2), (0, 0.31, 0), (248, 200, 70), SP)
    small(g, "box", "Rind", (0.82, 0.64, 0.08), (0, 0.32, 0.6), (214, 130, 44), SP)
    for x, y, z in ((0.41, 0.24, 0.2), (0.41, 0.14, -0.1), (0.41, 0.36, 0.42), (-0.41, 0.2, 0.3)):
        small(g, "cyl", "Hole", 0.03, 0.16, (x, y, z), (212, 158, 44), SP, axis="x")
    g = item(r, "sausage")
    for i, x in enumerate((-0.62, 0, 0.62)):
        small(g, "cyl", "Sausage", 0.52, 0.36, T(x, 0.2, 0.05 * (i % 2)), (168, 62, 48), SP, axis="x")
        for s in (-0.26, 0.26):
            small(g, "ball", "End", 0.36, (x + s, 0.2, 0.05 * (i % 2)), (156, 54, 42))
    for x in (-0.31, 0.31):
        small(g, "box", "String", (0.08, 0.08, 0.08), (x, 0.3, 0), WHITE, SP)

    def round_(name, d, color, leaf=(74, 128, 52), squash=False):
        g = item(r, name)
        small(g, "ball", "Fruit", d, (0, d / 2, 0), color)
        if squash:
            small(g, "ball", "Top", d * 0.66, (0, d * 0.98, 0), color)
        y = d * (1.3 if squash else 1)
        small(g, "rod", "Stem", (0, y - 0.05, 0), (0.05, y + 0.18, 0), 0.08, (90, 62, 40), "Wood")
        small(g, "wedge", "Leaf", (0.16, 0.06, 0.3), T(0.12, y + 0.1, 0) * RY(60), leaf, SP)
    round_("apple", 0.8, (206, 48, 44))
    round_("pear", 0.72, (182, 194, 74), squash=True)
    round_("orange", 0.8, (244, 146, 38))
    g = item(r, "carrot")
    for i, (z, d) in enumerate(((0.45, 0.4), (0.12, 0.33), (-0.2, 0.25), (-0.5, 0.16))):
        small(g, "cyl", "Carrot", 0.36, d, (0, 0.2, z), shade((240, 128, 40), -0.05 * (i % 2)), SP, axis="z")
    for a in (-24, 0, 24):
        small(g, "box", "Top", (0.1, 0.07, 0.5), T(0, 0.24, 0.6) * RY(a) * T(0, 0, 0.25) * RX(-14), (82, 150, 60), "Grass")
    g = item(r, "potato")
    for x, z, d in ((-0.3, 0.1, 0.62), (0.28, 0.14, 0.56), (0.02, -0.3, 0.6)):
        small(g, "ball", "Potato", d, (x, d / 2, z), shade((176, 134, 80), x * 0.3))
    small(g, "ball", "Potato", 0.5, (0, 0.66, 0), (188, 146, 90))
    packet(item(r, "cookies"), (188, 120, 62), "ПЕЧЕНЬЕ", (1.2, 0.7, 0.4), (214, 160, 90))
    g = item(r, "chocolate")
    small(g, "box", "Paper", (0.74, 0.14, 0.9), (0, 0.08, 0.2), (112, 44, 130), SP)
    small(g, "box", "Foil", (0.66, 0.11, 0.2), (0, 0.08, -0.32), (210, 210, 216), "Foil")
    for x in (-0.16, 0.16):
        for z in (-0.5, -0.76):
            small(g, "box", "Piece", (0.29, 0.13, 0.23), (x, 0.08, z), (84, 48, 30), SP)
    text(small(g, "box", "Label", (0.6, 0.04, 0.4), (0, 0.15, 0.24), (240, 200, 80), SP), "ШОКО", (90, 30, 110), "Top")
    packet(item(r, "chips"), (224, 62, 48), "ЧИПСЫ", (1.0, 1.35, 0.46), (246, 202, 84))
    g = item(r, "noodles")
    for i in range(4):
        small(g, "cyl", "Cup", 0.24, 0.66 + i * 0.09, (0, 0.13 + i * 0.23, 0), (236, 226, 206) if i % 2 else (222, 84, 44), SP)
    small(g, "cyl", "Lid", 0.05, 1.0, (0, 0.96, 0), (240, 236, 226), "Foil")
    small(g, "box", "Tab", (0.2, 0.05, 0.24), (0, 0.96, 0.54), (222, 84, 44), SP)
    packet(item(r, "buckwheat"), (120, 88, 58), "ГРЕЧКА", (0.8, 1.2, 0.5))
    jar(item(r, "honey"), (240, 164, 34), (226, 184, 60), "МЁД")
    jar(item(r, "jam"), (150, 26, 50), (206, 60, 60), "ВАРЕНЬЕ")
    g = item(r, "ration")
    small(g, "box", "Box", (1.3, 0.7, 0.9), (0, 0.35, 0), (96, 106, 70), "Fabric")
    small(g, "box", "Strap", (0.16, 0.74, 0.94), (-0.36, 0.36, 0), (62, 66, 46), SP)
    small(g, "box", "Strap", (0.16, 0.74, 0.94), (0.36, 0.36, 0), (62, 66, 46), SP)
    text(small(g, "box", "Label", (0.5, 0.36, 0.05), (0, 0.36, 0.46), (196, 188, 146), SP), "ПАЁК", (50, 50, 36))


def drinks(r):
    bottle(item(r, "water"), (150, 206, 236), (50, 110, 190), 1.4, 0.56, (66, 140, 214), "ВОДА", 0.35)
    g = item(r, "bigwater")
    bottle(g, (140, 200, 236), (40, 90, 170), 1.9, 0.98, (50, 120, 200), "5 ЛИТРОВ", 0.35)
    small(g, "rod", "Handle", (-0.32, 1.72, 0), (0.32, 1.72, 0), 0.1, (40, 90, 170), SP)
    soda(item(r, "cola"), (178, 28, 34), WHITE, "КОЛА")
    soda(item(r, "lemonade"), (240, 206, 50), (92, 162, 70), "ЛИМОН")
    soda(item(r, "orangeade"), (244, 128, 30), WHITE, "АПЕЛЬСИН")
    g = item(r, "energy")
    small(g, "cyl", "Body", 1.2, 0.48, (0, 0.62, 0), (24, 26, 32), "Metal")
    small(g, "cyl", "Top", 0.08, 0.42, (0, 1.25, 0), STEEL, "Metal")
    small(g, "box", "Bolt", (0.12, 0.42, 0.05), T(0.04, 0.78, 0.25) * RZ(-24), (120, 255, 60), "Neon")
    small(g, "box", "Bolt", (0.12, 0.42, 0.05), T(-0.04, 0.5, 0.25) * RZ(-24), (120, 255, 60), "Neon")
    carton(item(r, "applejuice"), (110, 176, 60), "СОК", straw=True, size=(0.62, 0.95, 0.42))
    carton(item(r, "tomatojuice"), (206, 54, 40), "ТОМАТ", top=(206, 54, 40))
    carton(item(r, "milk"), (240, 244, 248), "МОЛОКО", top=(60, 120, 200))
    bottle(item(r, "kefir"), (244, 244, 238), (70, 170, 90), 1.35, 0.6, (90, 190, 110), "КЕФИР", 0, SP)
    g = item(r, "tea")
    small(g, "cyl", "Body", 1.1, 0.56, (0, 0.55, 0), (170, 44, 44), "Metal")
    small(g, "cyl", "Band", 0.12, 0.59, (0, 0.95, 0), STEEL, "Metal")
    small(g, "cyl", "Cup", 0.36, 0.5, (0, 1.28, 0), STEEL, "Metal")
    small(g, "rod", "Handle", (0.36, 0.3, 0), (0.36, 0.8, 0), 0.1, DARK, SP)
    g = item(r, "coffee")
    can(g, (92, 58, 40), "КОФЕ", 1.0, 0.7)
    small(g, "cyl", "Lid", 0.1, 0.74, (0, 1.02, 0), (60, 38, 28), SP)
    bottle(item(r, "mineral"), (90, 176, 130), (230, 230, 230), 1.55, 0.58, (240, 240, 236), "ГАЗ.ВОДА", 0.2)
    bottle(item(r, "kvass"), (110, 62, 26), (226, 184, 60), 1.6, 0.66, (232, 190, 70), "КВАС", 0.1)
    jar(item(r, "compote"), (190, 54, 70), (220, 220, 210), "КОМПОТ", 1.3, 0.9)
    g = item(r, "flask")
    small(g, "cyl", "Body", 0.42, 0.95, (0, 0.52, 0), (84, 94, 62), "Fabric", axis="z")
    small(g, "cyl", "Neck", 0.24, 0.26, (0, 1.08, 0), STEEL, "Metal")
    small(g, "cyl", "Cap", 0.16, 0.32, (0, 1.22, 0), DARK, SP)
    small(g, "box", "Strap", (0.16, 1.0, 0.46), (0, 0.52, 0), (56, 60, 42), SP)
    text(small(g, "box", "Star", (0.3, 0.3, 0.04), (0, 0.55, 0.23), (170, 44, 40), SP), "★", GOLD)


def useful(r):
    g = item(r, "bandage")
    small(g, "cyl", "Roll", 0.6, 0.72, (0, 0.36, 0), WHITE, "Fabric", axis="z")
    small(g, "cyl", "Core", 0.62, 0.24, (0, 0.36, 0), (206, 198, 180), SP, axis="z")
    small(g, "box", "Tail", (0.6, 0.05, 0.58), (0.42, 0.03, 0), WHITE, "Fabric")
    small(g, "box", "Cross", (0.3, 0.03, 0.1), (0.46, 0.07, 0), (214, 44, 44), SP)
    small(g, "box", "Cross", (0.1, 0.035, 0.3), (0.46, 0.07, 0), (214, 44, 44), SP)
    g = item(r, "medkit")
    small(g, "box", "Box", (1.5, 0.95, 0.62), (0, 0.48, 0), (214, 48, 44), SP)
    small(g, "box", "Seam", (1.53, 0.06, 0.65), (0, 0.6, 0), (150, 28, 28), SP)
    small(g, "box", "Handle", (0.56, 0.1, 0.14), (0, 1.12, 0), DARK, SP)
    for s in (-0.23, 0.23):
        small(g, "box", "Handle", (0.1, 0.18, 0.14), (s, 1.02, 0), DARK, SP)
    small(g, "cyl", "Disk", 0.04, 0.62, (0, 0.46, 0.32), WHITE, SP, axis="z")
    small(g, "box", "Cross", (0.42, 0.13, 0.04), (0, 0.46, 0.345), (214, 44, 44), SP)
    small(g, "box", "Cross", (0.13, 0.42, 0.045), (0, 0.46, 0.345), (214, 44, 44), SP)
    g = item(r, "pills")
    small(g, "cyl", "Body", 0.7, 0.5, (0, 0.35, 0), (238, 130, 40), "Glass", t=0.15)
    small(g, "cyl", "Lid", 0.2, 0.56, (0, 0.8, 0), WHITE, SP)
    text(small(g, "box", "Label", (0.4, 0.34, 0.05), (0, 0.34, 0.24), WHITE, SP), "ТАБЛ.", (60, 60, 70))
    g = item(r, "adrenaline")
    small(g, "cyl", "Tube", 0.8, 0.28, (0, 0.16, 0), (120, 240, 160), "Glass", axis="x", t=0.1)
    small(g, "cyl", "Ring", 0.1, 0.4, (-0.42, 0.18, 0), WHITE, SP, axis="x")
    small(g, "cyl", "Rod", 0.4, 0.1, (-0.66, 0.18, 0), STEEL, "Metal", axis="x")
    small(g, "cyl", "Push", 0.07, 0.3, (-0.86, 0.18, 0), WHITE, SP, axis="x")
    small(g, "cyl", "Needle", 0.4, 0.05, (0.6, 0.16, 0), STEEL, "Metal", axis="x")
    g = item(r, "fuel")
    small(g, "box", "Body", (1.3, 1.45, 0.6), (0, 0.73, 0), (192, 44, 36), "Metal")
    for a in (48, -48):
        for z in (-0.31, 0.31):
            small(g, "box", "Rib", (1.3, 0.09, 0.05), T(0, 0.68, z) * RZ(a), (156, 32, 28), "Metal")
    for z in (-0.17, 0, 0.17):
        small(g, "box", "Handle", (0.8, 0.09, 0.09), (-0.12, 1.66, z), (150, 30, 26), "Metal")
    for x in (-0.5, 0.26):
        small(g, "box", "Handle", (0.1, 0.24, 0.42), (x, 1.54, 0), (150, 30, 26), "Metal")
    small(g, "cyl", "Cap", 0.24, 0.3, T(0.5, 1.52, 0) * RZ(-24), DARK, "Metal")
    text(small(g, "box", "Label", (0.7, 0.3, 0.05), (0, 0.24, 0.31), GOLD, SP), "ТОПЛИВО", DARK)
    g = item(r, "battery")
    small(g, "box", "Body", (1.2, 0.8, 0.8), (0, 0.4, 0), (40, 44, 50), SP)
    small(g, "box", "Lid", (1.24, 0.12, 0.84), (0, 0.78, 0), (30, 110, 190), SP)
    for x, c in ((-0.4, (214, 50, 44)), (0.4, (30, 30, 34))):
        small(g, "cyl", "Pole", 0.18, 0.2, (x, 0.92, 0), c, "Metal")
    text(small(g, "box", "Label", (0.8, 0.36, 0.05), (0, 0.38, 0.41), GOLD, SP), "12 V", DARK)

    def ammo(name, box, tip, word, length, d, n):
        g = item(r, name)
        small(g, "box", "Box", (1.2, 0.5, 0.8), (0, 0.25, 0), box, SP)
        small(g, "box", "Inside", (1.06, 0.06, 0.66), (0, 0.49, 0), DARK, SP)
        for i in range(n):
            for z in (-0.2, 0.04):
                x = -0.42 + 0.84 * i / (n - 1)
                small(g, "cyl", "Case", length, d, (x, 0.5 + length / 2, z), BRASS if tip != (200, 50, 40) else tip, "Metal")
                small(g, "cyl", "Tip", length * 0.4, d * 0.7, (x, 0.5 + length * 1.1, z), (190, 110, 60) if tip != (200, 50, 40) else BRASS, "Metal")
        text(small(g, "box", "Label", (0.9, 0.3, 0.05), (0, 0.24, 0.41), WHITE, SP), word, shade(box, -0.5))
    ammo("ammo_small", (60, 104, 150), None, "9 мм", 0.22, 0.13, 6)
    ammo("ammo_shell", (160, 56, 44), (200, 50, 40), "ДРОБЬ", 0.3, 0.2, 4)
    ammo("ammo_big", (86, 98, 62), None, "7,62", 0.4, 0.13, 6)


def loot(r):
    g = item(r, "scrap")
    small(g, "box", "Plate", (1.1, 0.12, 0.8), T(0, 0.12, 0) * RY(20), (130, 84, 56), "CorrodedMetal")
    small(g, "rod", "Pipe", (-0.6, 0.3, -0.2), (0.5, 0.42, 0.24), 0.2, (110, 112, 114), "Metal")
    small(g, "cyl", "Gear", 0.14, 0.6, T(0.1, 0.34, -0.1) * RZ(15), (96, 98, 100), "Metal")
    small(g, "box", "Beam", (0.16, 0.16, 1.1), T(-0.2, 0.5, 0) * RY(-34) * RX(10), (140, 74, 44), "CorrodedMetal")
    g = item(r, "wires")
    for i, c in enumerate(((206, 50, 40), (50, 110, 190), (240, 190, 50))):
        small(g, "cyl", "Coil", 0.16, 0.9 - i * 0.1, (0, 0.1 + i * 0.16, 0), c, SP)
    small(g, "cyl", "Hole", 0.5, 0.4, (0, 0.26, 0), DARK, SP)
    small(g, "rod", "End", (0.4, 0.4, 0), (0.8, 0.1, 0.24), 0.08, (206, 50, 40), SP)
    small(g, "rod", "Copper", (0.8, 0.1, 0.24), (0.96, 0.04, 0.32), 0.05, BRASS, "Metal")
    g = item(r, "tools")
    small(g, "box", "Box", (1.5, 0.6, 0.74), (0, 0.3, 0), (200, 48, 40), "Metal")
    small(g, "box", "Lid", (1.54, 0.12, 0.78), (0, 0.62, 0), (160, 36, 32), "Metal")
    small(g, "rod", "Handle", (-0.44, 0.92, 0), (0.44, 0.92, 0), 0.12, DARK, SP)
    for x in (-0.44, 0.44):
        small(g, "rod", "Handle", (x, 0.66, 0), (x, 0.92, 0), 0.09, DARK, SP)
        small(g, "box", "Lock", (0.2, 0.2, 0.06), (x, 0.52, 0.39), STEEL, "Metal")
    g = item(r, "radio")
    small(g, "box", "Body", (1.4, 0.85, 0.5), (0, 0.43, 0), (136, 78, 44), "Wood")
    small(g, "cyl", "Speaker", 0.04, 0.56, (-0.32, 0.44, 0.26), DARK, SP, axis="z")
    small(g, "box", "Scale", (0.5, 0.2, 0.04), (0.36, 0.6, 0.26), (250, 226, 150), "Neon")
    for x in (0.22, 0.5):
        small(g, "cyl", "Knob", 0.1, 0.17, (x, 0.26, 0.28), BRASS, "Metal", axis="z")
    small(g, "rod", "Antenna", (0.6, 0.85, 0), (0.95, 1.6, 0), 0.05, STEEL, "Metal")
    g = item(r, "clock")
    small(g, "cyl", "Body", 0.36, 0.9, (0, 0.56, 0), (196, 60, 50), "Metal", axis="z")
    small(g, "cyl", "Face", 0.04, 0.74, (0, 0.56, 0.19), WHITE, SP, axis="z")
    small(g, "box", "Hand", (0.06, 0.3, 0.03), (0, 0.68, 0.22), DARK, SP)
    small(g, "box", "Hand", (0.22, 0.06, 0.03), (0.09, 0.56, 0.22), DARK, SP)
    for x in (-0.26, 0.26):
        small(g, "ball", "Bell", 0.3, (x, 1.06, 0), BRASS, "Metal")
        small(g, "rod", "Leg", (x, 0.2, 0), (x * 1.3, 0, 0), 0.09, IRON, "Metal")
    g = item(r, "camera")
    small(g, "box", "Body", (1.1, 0.66, 0.4), (0, 0.33, 0), (40, 42, 46), SP)
    small(g, "box", "Band", (1.12, 0.16, 0.42), (0, 0.58, 0), STEEL, "Metal")
    small(g, "cyl", "Lens", 0.36, 0.5, (0.06, 0.32, 0.34), DARK, "Metal", axis="z")
    small(g, "cyl", "Glass", 0.04, 0.36, (0.06, 0.32, 0.53), (90, 130, 190), "Glass", axis="z")
    small(g, "cyl", "Button", 0.08, 0.14, (0.4, 0.7, 0), (214, 48, 44), "Metal")
    g = item(r, "phone")
    small(g, "box", "Body", (0.66, 0.1, 1.2), (0, 0.06, 0), (34, 36, 42), SP)
    small(g, "box", "Screen", (0.58, 0.03, 1.04), (0, 0.12, 0), (70, 150, 220), "Neon")
    for x, z, c in ((-0.14, -0.3, (90, 220, 110)), (0.14, -0.3, (250, 200, 60)), (-0.14, 0, (240, 90, 80)), (0.14, 0, WHITE)):
        small(g, "box", "Icon", (0.18, 0.03, 0.18), (x, 0.13, z), c, SP)
    g = item(r, "laptop")
    small(g, "box", "Base", (1.4, 0.1, 0.95), (0, 0.06, 0), (120, 124, 130), "Metal")
    small(g, "box", "Keys", (1.2, 0.03, 0.5), (0, 0.12, -0.1), DARK, SP)
    s = small(g, "box", "Lid", (1.4, 0.95, 0.08), T(0, 0.55, -0.6) * RX(-14), (104, 108, 114), "Metal")
    small(g, "box", "Screen", (1.26, 0.8, 0.03), T(0, 0.56, -0.55) * RX(-14), (60, 190, 160), "Neon")
    g = item(r, "chip")
    small(g, "box", "Board", (1.0, 0.08, 0.8), (0, 0.06, 0), (34, 120, 70), SP)
    small(g, "box", "Chip", (0.42, 0.12, 0.42), (0.1, 0.15, 0), DARK, SP)
    for x in (-0.34, -0.22):
        small(g, "cyl", "Can", 0.24, 0.12, (x, 0.2, 0.2), (60, 100, 190), "Metal")
    for i in range(6):
        small(g, "box", "Pin", (0.08, 0.03, 0.14), (-0.36 + i * 0.14, 0.11, -0.34), GOLD, "Metal")
    g = item(r, "coins")
    jar(g, (240, 190, 60), (200, 60, 50))
    small(g, "cyl", "Coin", 0.06, 0.32, (0.56, 0.04, 0.2), GOLD, "Metal")
    small(g, "cyl", "Coin", 0.06, 0.32, T(0.5, 0.1, -0.1) * RZ(12), GOLD, "Metal")
    g = item(r, "book")
    small(g, "box", "Pages", (0.86, 0.26, 1.14), (0.02, 0.19, 0), (236, 226, 200), SP)
    for y in (0.04, 0.34):
        small(g, "box", "Cover", (0.96, 0.05, 1.24), (0, y, 0), (110, 40, 48), "Fabric")
    small(g, "box", "Back", (0.06, 0.34, 1.24), (-0.46, 0.19, 0), (90, 30, 38), "Fabric")
    text(small(g, "box", "Label", (0.6, 0.02, 0.3), (0.04, 0.375, -0.2), GOLD, SP), "КНИГА", (90, 30, 38), "Top")
    g = item(r, "bear")
    fur = (164, 108, 62)
    small(g, "ball", "Body", 0.8, (0, 0.42, 0), fur, "Fabric")
    small(g, "ball", "Belly", 0.5, (0, 0.42, 0.2), (222, 184, 136), "Fabric")
    small(g, "ball", "Head", 0.64, (0, 1.02, 0.04), fur, "Fabric")
    small(g, "ball", "Nose", 0.28, (0, 0.95, 0.3), (222, 184, 136), "Fabric")
    small(g, "ball", "Tip", 0.1, (0, 0.98, 0.43), DARK)
    for s in (-1, 1):
        small(g, "ball", "Ear", 0.26, (s * 0.25, 1.3, 0), fur, "Fabric")
        small(g, "ball", "Eye", 0.09, (s * 0.12, 1.1, 0.32), DARK)
        small(g, "ball", "Arm", 0.34, (s * 0.42, 0.6, 0.1), fur, "Fabric")
        small(g, "ball", "Leg", 0.4, (s * 0.26, 0.2, 0.32), fur, "Fabric")
    g = item(r, "medal")
    small(g, "box", "Ribbon", (0.5, 0.5, 0.06), (0, 1.0, 0), (190, 44, 44), "Fabric")
    small(g, "box", "Ribbon", (0.14, 0.5, 0.07), (0, 1.0, 0), GOLD, "Fabric")
    small(g, "cyl", "Medal", 0.1, 0.66, (0, 0.42, 0), GOLD, "Metal", axis="z")
    text(small(g, "box", "Star", (0.4, 0.4, 0.03), (0, 0.42, 0.06), (230, 170, 40), "Metal"), "★", (150, 90, 10))
    g = item(r, "gold")
    for x, y, z in ((-0.34, 0.16, 0), (0.34, 0.16, 0), (0, 0.46, 0)):
        small(g, "box", "Bar", (0.56, 0.24, 1.1), (x, y, z), GOLD, "Foil", refl=0.15)
        small(g, "box", "Low", (0.62, 0.08, 1.16), (x, y - 0.1, z), shade(GOLD, -0.12), "Foil", refl=0.1)


def backpack(r):
    """hangs on the back of a player: the back of the player is at +Z of the pack's front"""
    g = item(r, "backpack")
    c = (88, 100, 62)
    small(g, "box", "Bag", (1.5, 1.7, 0.7), (0, 0.85, 0), c, "Fabric")
    small(g, "box", "Lid", (1.56, 0.4, 0.82), (0, 1.66, 0.02), shade(c, -0.25), "Fabric")
    small(g, "box", "Pocket", (1.0, 0.72, 0.3), (0, 0.5, 0.46), shade(c, 0.1), "Fabric")
    small(g, "cyl", "Roll", 1.7, 0.5, (0, 2.06, 0), (128, 74, 52), "Fabric", axis="x")
    for s in (-1, 1):
        small(g, "box", "Strap", (0.14, 0.5, 0.06), (s * 0.4, 1.36, 0.45), (60, 50, 36), SP)
        small(g, "box", "Buckle", (0.2, 0.12, 0.08), (s * 0.4, 1.12, 0.46), BRASS, "Metal")
        small(g, "box", "Side", (0.3, 0.8, 0.5), (s * 0.86, 0.6, 0), shade(c, -0.1), "Fabric")


# ================================================================ weapons
def weapons(r):
    def gun(name):
        g = r.add(Node("Model", name))
        small(g, "box", "Handle", (0.3, 0.62, 0.36), T(0, -0.08, 0) * RX(-14), (40, 36, 34), SP)
        return g
    g = r.add(Node("Model", "bat"))
    small(g, "cyl", "Handle", 1.2, 0.26, (0, 0, 0), (58, 44, 36), "Fabric")
    small(g, "cyl", "Knob", 0.14, 0.38, (0, -0.62, 0), WOOD, "Wood")
    for i, d in enumerate((0.3, 0.38, 0.46, 0.5)):
        small(g, "cyl", "Wood", 0.6, d, (0, 0.88 + i * 0.58, 0), shade((170, 118, 70), -0.04 * (i % 2)), "Wood")
    for i in range(9):
        a = i * 137
        small(g, "rod", "Nail", (0, 1.6 + i * 0.13, 0), T(0, 1.6 + i * 0.13, 0).point(RY(a).point((0.46, 0.02, 0))), 0.06, STEEL, "Metal")
    g = r.add(Node("Model", "machete"))
    small(g, "box", "Handle", (0.2, 1.0, 0.34), (0, 0, 0), (50, 40, 34), "Wood")
    small(g, "box", "Guard", (0.28, 0.12, 0.5), (0, 0.54, 0), IRON, "Metal")
    small(g, "box", "Blade", (0.09, 2.0, 0.42), (0, 1.58, -0.02), (190, 196, 200), "Metal", refl=0.12)
    small(g, "box", "Edge", (0.04, 2.0, 0.1), (0, 1.58, -0.26), (226, 230, 232), "Metal", refl=0.2)
    small(g, "wedge", "Tip", (0.09, 0.42, 0.5), T(0, 2.78, -0.05) * RY(180), (190, 196, 200), "Metal", refl=0.12)
    for y in (-0.28, 0, 0.28):
        small(g, "cyl", "Rivet", 0.23, 0.08, (0, y, 0.02), BRASS, "Metal", axis="x")
    small(g, "box", "Rag", (0.24, 0.24, 0.38), (0, 0.36, 0), (150, 50, 44), "Fabric")

    g = gun("pistol")
    small(g, "box", "Slide", (0.28, 0.28, 1.35), (0, 0.42, -0.42), (74, 78, 84), "Metal")
    small(g, "box", "Frame", (0.25, 0.16, 1.2), (0, 0.22, -0.38), DARK, "Metal")
    small(g, "cyl", "Barrel", 0.12, 0.14, (0, 0.43, -1.12), DARK, "Metal", axis="z")
    small(g, "box", "Guard", (0.08, 0.06, 0.4), (0, -0.02, -0.38), DARK, "Metal")
    small(g, "box", "Guard", (0.08, 0.2, 0.06), (0, 0.06, -0.56), DARK, "Metal")
    small(g, "box", "Sight", (0.06, 0.07, 0.08), (0, 0.6, -1.0), (240, 90, 60), "Neon")
    for i in range(4):
        small(g, "box", "Grip", (0.3, 0.18, 0.03), (0, 0.44, 0.06 + i * 0.06), IRON, "Metal")

    g = gun("revolver")
    small(g, "box", "Frame", (0.24, 0.5, 0.8), (0, 0.32, -0.3), (150, 154, 160), "Metal", refl=0.1)
    small(g, "cyl", "Drum", 0.52, 0.46, (0, 0.36, -0.42), (120, 124, 130), "Metal", axis="z", refl=0.1)
    small(g, "cyl", "Barrel", 1.3, 0.2, (0, 0.46, -1.2), (160, 164, 170), "Metal", axis="z", refl=0.1)
    small(g, "box", "Rib", (0.09, 0.16, 1.26), (0, 0.34, -1.2), (130, 134, 140), "Metal")
    small(g, "box", "Hammer", (0.08, 0.26, 0.14), T(0, 0.62, 0.12) * RX(24), IRON, "Metal")
    small(g, "box", "Guard", (0.08, 0.06, 0.4), (0, -0.02, -0.38), (150, 154, 160), "Metal")
    small(g, "box", "Grip", (0.33, 0.6, 0.3), T(0, -0.1, 0.02) * RX(-18), WOOD, "Wood")
    small(g, "box", "Sight", (0.05, 0.1, 0.12), (0, 0.6, -1.78), GOLD, "Metal")

    g = gun("shotgun")
    for x in (-0.12, 0.12):
        small(g, "cyl", "Barrel", 2.6, 0.24, (x, 0.4, -1.5), (84, 88, 94), "Metal", axis="z")
        small(g, "cyl", "Hole", 0.04, 0.16, (x, 0.4, -2.81), DARK, SP, axis="z")
    small(g, "box", "Frame", (0.4, 0.42, 0.7), (0, 0.34, -0.2), (130, 134, 140), "Metal")
    small(g, "box", "Fore", (0.44, 0.26, 1.1), (0, 0.2, -1.1), (140, 86, 46), "Wood")
    small(g, "box", "Stock", (0.3, 0.4, 0.9), T(0, 0.14, 0.52) * RX(12), (140, 86, 46), "Wood")
    small(g, "box", "Butt", (0.32, 0.6, 0.5), T(0, 0.0, 1.1) * RX(8), (128, 76, 40), "Wood")
    small(g, "box", "Pad", (0.34, 0.62, 0.08), T(0, -0.04, 1.38) * RX(8), DARK, SP)
    small(g, "box", "Tape", (0.47, 0.2, 0.2), (0, 0.4, -1.9), (170, 170, 160), "Fabric")

    g = gun("smg")
    small(g, "box", "Body", (0.34, 0.44, 1.5), (0, 0.42, -0.3), (66, 70, 76), "Metal")
    small(g, "cyl", "Barrel", 0.6, 0.18, (0, 0.44, -1.3), DARK, "Metal", axis="z")
    small(g, "cyl", "Muffler", 0.5, 0.32, (0, 0.44, -1.7), IRON, "Metal", axis="z")
    small(g, "box", "Magazine", (0.2, 1.0, 0.3), T(0, -0.24, -0.62) * RX(8), IRON, "Metal")
    small(g, "rod", "Stock", (0, 0.5, 0.4), (0, 0.44, 1.16), 0.1, IRON, "Metal")
    small(g, "box", "Butt", (0.12, 0.5, 0.1), (0, 0.32, 1.18), IRON, "Metal")
    small(g, "box", "Rail", (0.16, 0.08, 0.8), (0, 0.68, -0.4), DARK, "Metal")
    small(g, "box", "Stripe", (0.36, 0.08, 0.6), (0, 0.5, -0.5), (240, 170, 40), SP)

    g = gun("rifle")
    small(g, "box", "Body", (0.34, 0.46, 1.4), (0, 0.42, -0.36), (58, 62, 66), "Metal")
    small(g, "box", "Cover", (0.28, 0.14, 1.2), (0, 0.7, -0.3), (74, 78, 82), "Metal")
    small(g, "cyl", "Barrel", 1.5, 0.15, (0, 0.46, -2.0), DARK, "Metal", axis="z")
    small(g, "cyl", "Gas", 0.9, 0.12, (0, 0.64, -1.5), IRON, "Metal", axis="z")
    small(g, "box", "Fore", (0.36, 0.34, 0.9), (0, 0.44, -1.4), (146, 84, 42), "Wood")
    for i, (y, z, a) in enumerate(((-0.02, -0.66, 8), (-0.32, -0.74, 18), (-0.58, -0.88, 30))):
        small(g, "box", "Magazine", (0.2, 0.4, 0.42), T(0, y, z) * RX(a), (110, 66, 36) if i < 9 else IRON, "Metal")
    small(g, "box", "Stock", (0.26, 0.42, 1.2), T(0, 0.26, 0.92) * RX(7), (146, 84, 42), "Wood")
    small(g, "box", "Butt", (0.28, 0.5, 0.08), T(0, 0.2, 1.54) * RX(7), IRON, "Metal")
    small(g, "box", "Sight", (0.06, 0.26, 0.08), (0, 0.66, -2.5), IRON, "Metal")
    small(g, "cyl", "Muzzle", 0.26, 0.22, (0, 0.46, -2.8), IRON, "Metal", axis="z")

    g = gun("sniper")
    small(g, "box", "Body", (0.32, 0.4, 1.6), (0, 0.4, -0.3), (86, 96, 66), "Metal")
    small(g, "cyl", "Barrel", 2.6, 0.17, (0, 0.46, -2.3), DARK, "Metal", axis="z")
    small(g, "box", "Brake", (0.3, 0.2, 0.36), (0, 0.46, -3.6), IRON, "Metal")
    small(g, "box", "Fore", (0.34, 0.3, 1.2), (0, 0.32, -1.6), (86, 96, 66), SP)
    small(g, "cyl", "Scope", 1.3, 0.28, (0, 0.86, -0.4), DARK, "Metal", axis="z")
    for z, d in ((-1.06, 0.4), (0.26, 0.36)):
        small(g, "cyl", "Lens", 0.26, d, (0, 0.86, z), DARK, "Metal", axis="z")
    small(g, "cyl", "Glass", 0.03, 0.32, (0, 0.86, -1.2), (110, 170, 250), "Neon", axis="z")
    for z in (-0.7, 0):
        small(g, "box", "Mount", (0.14, 0.2, 0.14), (0, 0.68, z), IRON, "Metal")
    small(g, "box", "Stock", (0.28, 0.5, 1.3), T(0, 0.22, 1.0) * RX(6), (86, 96, 66), SP)
    small(g, "box", "Cheek", (0.3, 0.14, 0.7), (0, 0.56, 0.9), DARK, SP)
    small(g, "box", "Magazine", (0.22, 0.5, 0.5), (0, 0.04, -0.62), IRON, "Metal")
    for s in (-1, 1):
        small(g, "rod", "Leg", (s * 0.1, 0.2, -2.1), (s * 0.46, -0.6, -2.4), 0.08, IRON, "Metal")


def build():
    root = Node("Folder", "Items")
    for f in (food, drinks, useful, loot, backpack):
        f(root)
    guns = Node("Folder", "Weapons")
    weapons(guns)
    return root, guns


if __name__ == "__main__":
    a, b = build()
    print([(n.name, len(n.children)) for n in a.children + b.children])
