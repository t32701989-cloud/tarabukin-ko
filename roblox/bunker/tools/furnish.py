"""Furniture and machines of the bunker. Every function gets a model whose back is at -Z and whose front looks along +Z."""
import math
import random

from plan import BLACK, BLUE, COLD, GREEN, INK, IRON, ORANGE, RED, SP, STEEL, WARM, YELLOW, soft
from scene import CF, RX, RY, RZ, T, label

rnd = random.Random(30)
WHITE, WOOD, PLANK, OLIVE, RUST = (222, 224, 220), (112, 78, 50), (148, 110, 72), (84, 96, 66), (134, 78, 46)
CARTON, SCREEN = (156, 122, 80), (70, 200, 230)
SEALED = ((196, 60, 44), (62, 116, 72), (214, 164, 48), (70, 96, 150), (150, 90, 54))


def shade(c, a):
    return tuple(max(0, min(255, v * (1 + a))) for v in c)


def solid(g, size, at):
    """one simple wall for the feet instead of many small ones"""
    g.box("Коллизия", size, at, (0, 0, 0), SP, t=1, shadow=False)


# ================================================================ light
def lamp(g, x, y, z, turn=0, color=COLD, power=1.3, reach=32, w=7, light=True):
    """an industrial lamp under the ceiling: housing, two tubes, a cage"""
    m = g.model("Светильник", T(x, y, z) * RY(turn))
    for s in (-1, 1):
        soft(m, "box", "Подвес", (0.12, 0.7, 0.12), (s * w * 0.36, 0.5, 0), IRON, "Metal")
    soft(m, "box", "Корпус", (w, 0.34, 1.7), (0, 0.06, 0), (120, 126, 130), "Metal")
    for s in (-1, 1):
        soft(m, "box", "Борт", (w, 0.5, 0.12), T(0, -0.16, s * 0.86) * RX(s * 24), (104, 110, 114), "Metal")
    b = soft(m, "box", "Трубка", (w - 0.6, 0.2, 0.34), (0, -0.2, -0.36), color, "Neon")
    soft(m, "box", "Трубка", (w - 0.6, 0.2, 0.34), (0, -0.2, 0.36), color, "Neon")
    for i in range(3):
        soft(m, "box", "Решётка", (0.08, 0.1, 1.6), (-w / 3 + i * w / 3, -0.42, 0), IRON, "Metal")
    if light:
        b.light("PointLight", color, power, reach)
    return m


def highbay(g, x, y, z, color=COLD, power=2.2, reach=44):
    """a bell lamp for the high hall"""
    m = g.model("Прожектор", T(x, y, z))
    soft(m, "cyl", "Трос", 1.6, 0.14, (0, 1.6, 0), IRON)
    soft(m, "cyl", "Блок", 0.9, 1.1, (0, 0.6, 0), IRON)
    soft(m, "cyl", "Колокол", 0.6, 2.2, (0, 0, 0), (116, 122, 126))
    soft(m, "cyl", "Колокол", 0.5, 3.0, (0, -0.42, 0), (104, 110, 114))
    b = soft(m, "cyl", "Свет", 0.12, 2.5, (0, -0.7, 0), color, "Neon")
    b.light("SpotLight", color, power * 1.3, reach, angle=150, face="Right")
    b.light("PointLight", color, power * 0.42, reach * 0.8)


def alarm(g, f, power=0.9, reach=22):
    """a red emergency lamp in a cage on a wall, f: the wall, +Z looks into the room"""
    m = g.model("Аварийная_лампа", f)
    soft(m, "box", "Плита", (1.5, 1.7, 0.2), (0, 0, 0.1), IRON, "Metal")
    b = soft(m, "ball", "Плафон", 1.05, (0, 0, 0.6), RED, "Neon")
    for a in (0, 90):
        soft(m, "box", "Дуга", (0.1, 1.4, 1.1), T(0, 0, 0.6) * RZ(a), IRON, "Metal", t=0.0)
    b.light("PointLight", RED, power, reach)


def pendant(g, x, y, z, h=3, color=WARM, power=0.9, reach=18):
    m = g.model("Подвесная_лампа", T(x, y, z))
    soft(m, "cyl", "Провод", h, 0.1, (0, h / 2, 0), BLACK, SP)
    soft(m, "cyl", "Абажур", 0.5, 1.5, (0, 0.2, 0), (70, 96, 84), "Metal")
    soft(m, "cyl", "Абажур", 0.4, 2.3, (0, -0.2, 0), (70, 96, 84), "Metal")
    soft(m, "ball", "Лампочка", 0.8, (0, -0.42, 0), color, "Neon").light("PointLight", color, power, reach)


def floor_lamp(g):
    soft(g, "cyl", "Основание", 0.2, 1.6, (0, 0.1, 0), IRON)
    soft(g, "cyl", "Стойка", 5.6, 0.18, (0, 2.9, 0), IRON)
    soft(g, "cyl", "Абажур", 1.5, 2.0, (0, 6, 0), (246, 206, 140), "Neon", t=0.15).light("PointLight", WARM, 0.9, 20)


# ================================================================ pipes, ducts, cables
def pipe(g, a, b, d=0.7, c=BLUE, step=9, name="Труба"):
    """a pipe with rings; a and b are points"""
    soft(g, "rod", name, a, b, d, c, "Metal")
    n = math.dist(a, b)
    v = [(b[i] - a[i]) / n for i in range(3)]
    for k in range(int(n // step) + 1):
        q = min(n - 0.4, 0.6 + k * step)
        p = [a[i] + v[i] * q for i in range(3)]
        soft(g, "rod", "Хомут", p, [p[i] + v[i] * 0.36 for i in range(3)], d + 0.26, IRON, "Metal")


def valve(g, f, c=RED):
    soft(g, "cyl", "Вентиль", 0.18, 1.3, f * T(0, 0, 0.5), c, "Metal", axis="z")
    soft(g, "cyl", "Шток", 0.6, 0.24, f * T(0, 0, 0.3), STEEL, "Metal", axis="z")


def duct(g, a, b, w=2.4, h=1.8, c=(150, 156, 160), step=8, vents=True):
    """a square air duct along x or z, with flanges and grilles"""
    ax = 0 if abs(a[0] - b[0]) > abs(a[2] - b[2]) else 2
    n, mid = abs(a[ax] - b[ax]), [(a[i] + b[i]) / 2 for i in range(3)]
    soft(g, "box", "Воздуховод", (n, h, w) if ax == 0 else (w, h, n), mid, c, "Metal")
    k = max(1, round(n / step))
    for i in range(k + 1):
        p = list(mid)
        p[ax] = min(a[ax], b[ax]) + min(n - 0.12, max(0.12, n * i / k))
        soft(g, "box", "Фланец", (0.24, h + 0.3, w + 0.3) if ax == 0 else (w + 0.3, h + 0.3, 0.24), p, shade(c, -0.25), "Metal")
        if vents and i < k and i % 2 == 0:
            p[ax] += n / k / 2
            soft(g, "box", "Решётка", (2.4, 0.08, w * 0.6) if ax == 0 else (w * 0.6, 0.08, 2.4), (p[0], mid[1] - h / 2 - 0.02, p[2]), BLACK, "DiamondPlate")


def tray(g, a, b, cables=3):
    """a cable tray along x or z"""
    ax = 0 if abs(a[0] - b[0]) > abs(a[2] - b[2]) else 2
    n, mid = abs(a[ax] - b[ax]), [(a[i] + b[i]) / 2 for i in range(3)]
    soft(g, "box", "Лоток", (n, 0.12, 1.3) if ax == 0 else (1.3, 0.12, n), mid, (88, 94, 98), "DiamondPlate")
    for i, c in enumerate((BLACK, (170, 60, 40), (40, 80, 130), (190, 160, 50))[:cables]):
        o = -0.4 + i * 0.36
        p = (mid[0], mid[1] + 0.17, mid[2] + o) if ax == 0 else (mid[0] + o, mid[1] + 0.17, mid[2])
        soft(g, "box", "Кабель", (n, 0.24, 0.24) if ax == 0 else (0.24, 0.24, n), p, c, SP)


def grille(g, f, w=2.6, h=1.6):
    soft(g, "box", "Вентиляция", (w, h, 0.12), f * T(0, 0, 0.06), (96, 102, 106), "Metal")
    for i in range(4):
        soft(g, "box", "Жалюзи", (w - 0.4, 0.16, 0.16), f * T(0, -h * 0.32 + i * h * 0.21, 0.14), BLACK, SP)


def bay(g, w, d):
    """a free place that waits for a machine: corners painted on the floor"""
    for x in (-1, 1):
        for z in (-1, 1):
            soft(g, "box", "Разметка", (1.3, 0.05, 0.22), (x * (w / 2 - 0.65), 0.03, z * (d / 2 - 0.11)), YELLOW, SP)
            soft(g, "box", "Разметка", (0.22, 0.05, 1.3), (x * (w / 2 - 0.11), 0.035, z * (d / 2 - 0.65)), YELLOW, SP)


# ================================================================ on the walls
def extinguisher(g):
    soft(g, "box", "Щит", (1.4, 2.8, 0.12), (0, 4.0, 0.06), (190, 44, 36), SP)
    soft(g, "cyl", "Баллон", 1.7, 0.75, (0, 3.7, 0.5), (206, 40, 32), "Metal")
    soft(g, "cyl", "Клапан", 0.4, 0.3, (0, 4.75, 0.5), BLACK, SP)
    soft(g, "rod", "Шланг", (0.1, 4.8, 0.6), (0.5, 3.6, 0.7), 0.14, BLACK, SP)


def hose(g):
    soft(g, "box", "Шкаф", (2.6, 3.2, 0.7), (0, 4.4, 0.35), (186, 44, 36), "Metal")
    soft(g, "box", "Окно", (1.8, 2.0, 0.08), (0, 4.6, 0.72), (150, 170, 176), "Glass", t=0.35)
    soft(g, "cyl", "Рукав", 0.3, 1.6, (0, 4.6, 0.5), (220, 208, 180), "Fabric", axis="z")
    soft(g, "box", "Буквы", (1.2, 0.5, 0.06), (0, 3.2, 0.73), WHITE, SP).sign("Back", [label("ПК", 0, 0, 1, 1, (186, 44, 36))], glow=0.2)


def phone(g):
    soft(g, "box", "Плита", (1.6, 2.4, 0.2), (0, 5, 0.1), IRON, "Metal")
    soft(g, "box", "Телефон", (1.1, 1.5, 0.5), (0.1, 5, 0.4), (190, 60, 44), SP)
    soft(g, "box", "Трубка", (0.36, 1.5, 0.4), (-0.5, 5, 0.6), BLACK, SP)
    soft(g, "rod", "Шнур", (-0.5, 4.3, 0.6), (0.2, 3.7, 0.4), 0.1, BLACK, SP)


def clock(g):
    soft(g, "cyl", "Корпус", 0.24, 2.2, (0, 9, 0.12), IRON, "Metal", axis="z")
    soft(g, "cyl", "Циферблат", 0.1, 1.9, (0, 9, 0.24), WHITE, SP, axis="z")
    soft(g, "box", "Стрелка", (0.12, 0.8, 0.05), T(0.1, 9.25, 0.31) * RZ(-24), BLACK, SP)
    soft(g, "box", "Стрелка", (0.14, 0.55, 0.05), T(-0.2, 9.0, 0.32) * RZ(80), BLACK, SP)


def poster(g, w, h, y, lines, paper=(204, 190, 152)):
    p = soft(g, "box", "Плакат", (w, h, 0.06), (0, y, 0.03), paper, SP)
    p.sign("Back", lines, glow=0.12)


def notice(g, w=8):
    """a board with papers"""
    soft(g, "box", "Рама", (w, 4.4, 0.24), (0, 6.6, 0.12), WOOD, "Wood")
    soft(g, "box", "Пробка", (w - 0.5, 3.9, 0.1), (0, 6.6, 0.24), (176, 136, 92), "Fabric")
    for i in range(int(w * 1.1)):
        x, y = rnd.uniform(-w / 2 + 0.9, w / 2 - 0.9), rnd.uniform(5.4, 7.8)
        soft(g, "box", "Листок", (rnd.uniform(0.8, 1.2), rnd.uniform(1.0, 1.5), 0.04), T(x, y, 0.3 + i * 0.006) * RZ(rnd.uniform(-8, 8)), rnd.choice((WHITE, (236, 224, 150), (180, 206, 224), (226, 180, 170))), SP)


# ================================================================ seats and tables
def chair(g, c=(84, 104, 116)):
    for x in (-0.65, 0.65):
        for z in (-0.6, 0.6):
            soft(g, "box", "Ножка", (0.16, 1.7, 0.16), (x, 0.85, z), IRON, "Metal")
    soft(g, "box", "Сиденье", (1.6, 0.22, 1.5), (0, 1.8, 0), c, SP, shadow=True)
    soft(g, "box", "Спинка", (1.6, 1.4, 0.2), T(0, 2.9, -0.72) * RX(-7), c, SP, shadow=True)


def office_chair(g, c=(44, 50, 58)):
    for a in (0, 72, 144, 216, 288):
        soft(g, "box", "Луч", (0.2, 0.16, 1.1), RY(a) * T(0, 0.24, 0.55), IRON, "Metal")
    soft(g, "cyl", "Стойка", 1.4, 0.24, (0, 1.0, 0), STEEL)
    soft(g, "box", "Сиденье", (1.9, 0.4, 1.8), (0, 1.85, 0), c, "Fabric", shadow=True)
    soft(g, "box", "Спинка", (1.8, 2.3, 0.36), T(0, 3.5, -0.86) * RX(-8), c, "Fabric", shadow=True)
    for x in (-1.05, 1.05):
        soft(g, "box", "Подлокотник", (0.24, 0.2, 1.2), (x, 2.7, 0), IRON, SP)


def mess_table(g, w=7, c=(150, 154, 152)):
    """a long steel table with chairs around it"""
    g.box("Столешница", (w, 0.24, 3), (0, 3, 0), c, "Metal")
    soft(g, "box", "Кант", (w + 0.1, 0.12, 3.1), (0, 2.86, 0), ORANGE, SP)
    for x in (-w / 2 + 0.8, w / 2 - 0.8):
        soft(g, "box", "Опора", (0.4, 2.7, 0.6), (x, 1.5, 0), IRON, "Metal")
        soft(g, "box", "Лапа", (0.5, 0.2, 2.4), (x, 0.1, 0), IRON, "Metal")
    n = int(w // 2.3)
    for i in range(n):
        x = -w / 2 + w * (i + 0.5) / n
        for s in (-1, 1):
            if rnd.random() < 0.9:
                chair(g.model("Стул", T(x + rnd.uniform(-0.15, 0.15), 0, s * rnd.uniform(2.3, 2.9)) * RY((180 if s > 0 else 0) + rnd.uniform(-14, 14))), rnd.choice(((84, 104, 116), (164, 92, 48))))
            if rnd.random() < 0.6:
                tray_food(g, x, 3.12, s * 0.8, s)


def tray_food(g, x, y, z, s=1):
    soft(g, "box", "Поднос", (1.6, 0.1, 1.1), (x, y + 0.05, z), (110, 60, 50), SP)
    soft(g, "cyl", "Миска", 0.24, 0.7, (x - 0.3, y + 0.2, z), WHITE, SP)
    soft(g, "cyl", "Кружка", 0.4, 0.34, (x + 0.45, y + 0.3, z), rnd.choice(((70, 110, 150), (196, 60, 44), (214, 164, 48))), SP)


def bench(g, w=6, c=(92, 104, 110)):
    g.box("Сиденье", (w, 0.3, 1.5), (0, 1.8, 0), c, "Metal", solid=False)
    for i in range(3):
        soft(g, "box", "Рейка", (w - 0.2, 0.1, 0.36), (0, 2.0, -0.48 + i * 0.48), PLANK, "Wood")
    for x in (-w / 2 + 0.6, w / 2 - 0.6):
        soft(g, "box", "Опора", (0.3, 1.7, 1.3), (x, 0.85, 0), IRON, "Metal")


def desk(g, w=6, comp=True, c=(118, 104, 86)):
    """a table with drawers, a lamp, papers and a computer"""
    g.box("Столешница", (w, 0.26, 2.8), (0, 3, 0), c, "Wood")
    g.box("Тумба", (1.7, 2.8, 2.5), (w / 2 - 1, 1.45, 0), (92, 100, 104), "Metal")
    for y in (0.8, 1.6, 2.4):
        soft(g, "box", "Ящик", (1.5, 0.66, 0.08), (w / 2 - 1, y, 1.27), (112, 120, 124), "Metal")
        soft(g, "box", "Ручка", (0.6, 0.1, 0.1), (w / 2 - 1, y + 0.1, 1.35), IRON, "Metal")
    soft(g, "box", "Опора", (0.2, 2.8, 2.4), (-w / 2 + 0.3, 1.45, 0), (92, 100, 104), "Metal")
    if comp:
        monitor(g, T(-0.5, 3.13, -0.4), 2.4, 1.5)
        soft(g, "box", "Клавиатура", (1.7, 0.1, 0.6), (-0.5, 3.18, 0.7), BLACK, SP)
    soft(g, "box", "Бумаги", (1, 0.08, 1.3), T(-w / 2 + 1, 3.18, 0.3) * RY(12), WHITE, SP)
    soft(g, "cyl", "Кружка", 0.45, 0.4, (1.3, 3.36, 0.5), (196, 60, 44), SP)
    soft(g, "rod", "Лампа", (w / 2 - 0.6, 3.1, -0.8), (w / 2 - 1.0, 4.9, -0.5), 0.14, IRON)
    soft(g, "cyl", "Плафон", 0.5, 0.9, T(w / 2 - 1.2, 4.9, -0.3) * RZ(-20), GREEN, "Metal")


PICTURES = ("graph", "map", "text", "cam", "bars")


def monitor(g, f, w=2.4, h=1.5, what=None, stand=True, color=SCREEN):
    """a screen with a picture out of a few bright pieces; the front is +Z"""
    m = g.model("Монитор", f)
    y = h / 2 + (0.6 if stand else 0)
    if stand:
        soft(m, "box", "Ножка", (0.3, 0.7, 0.2), (0, 0.35, -0.1), BLACK, SP)
        soft(m, "box", "Подставка", (1.0, 0.1, 0.7), (0, 0.05, 0), BLACK, SP)
    soft(m, "box", "Корпус", (w + 0.24, h + 0.24, 0.24), (0, y, 0), (30, 33, 38), SP)
    soft(m, "box", "Экран", (w, h, 0.06), (0, y, 0.13), shade(color, -0.78), "Neon")
    what = what or rnd.choice(PICTURES)
    z = 0.17
    if what == "graph":
        last = (-w * 0.42, y - h * 0.2)
        for i in range(1, 6):
            now = (-w * 0.42 + i * w * 0.168, y + rnd.uniform(-0.3, 0.3) * h)
            soft(m, "rod", "Линия", (*last, z), (*now, z), 0.06, color, "Neon", square=True)
            last = now
    elif what == "bars":
        for i in range(5):
            k = rnd.uniform(0.2, 0.75) * h
            soft(m, "box", "Столбик", (w * 0.1, k, 0.04), (-w * 0.36 + i * w * 0.18, y - h * 0.4 + k / 2, z), (90, 230, 130) if k < h * 0.55 else (250, 170, 60), "Neon")
    elif what == "text":
        for i in range(5):
            k = rnd.uniform(0.3, 0.8) * w
            soft(m, "box", "Строка", (k, h * 0.07, 0.04), (-w * 0.42 + k / 2, y + h * 0.34 - i * h * 0.17, z), color, "Neon")
    elif what == "map":
        for i in range(2):
            soft(m, "box", "Улица", (w * 0.9, 0.05, 0.04), (0, y - h * 0.2 + i * h * 0.4, z), color, "Neon")
            soft(m, "box", "Улица", (0.05, h * 0.9, 0.04), (-w * 0.2 + i * w * 0.4, y, z), color, "Neon")
        soft(m, "box", "Метка", (0.2, 0.2, 0.05), (w * 0.08, y + h * 0.05, z + 0.02), RED, "Neon")
    else:
        soft(m, "box", "Улица", (w * 0.96, h * 0.36, 0.04), (0, y - h * 0.28, z), shade(color, -0.5), "Neon")
        soft(m, "box", "Дом", (w * 0.24, h * 0.5, 0.05), (-w * 0.26, y + h * 0.05, z), shade(color, -0.25), "Neon")
        soft(m, "box", "Дом", (w * 0.2, h * 0.36, 0.05), (w * 0.24, y, z), shade(color, -0.35), "Neon")
    return m


# ================================================================ sleeping
def bed(g, blanket=(74, 96, 124), no=None):
    """a bunk place: the head is at the wall, a shelf and a lamp over it"""
    for x in (-1.85, 1.85):
        soft(g, "box", "Борт", (0.2, 0.9, 7.6), (x, 1.5, 0), (96, 104, 110), "Metal", shadow=True)
    for z, h in ((-3.8, 4), (3.8, 2.6)):
        soft(g, "box", "Спинка", (3.9, 0.24, 0.2), (0, h, z), STEEL, "Metal")
        for x in (-1.85, 1.85):
            soft(g, "box", "Стойка", (0.24, h, 0.24), (x, h / 2, z), STEEL, "Metal")
        for i in range(3):
            soft(g, "box", "Прут", (0.12, h - 1.6, 0.12), (-0.9 + i * 0.9, 1.6 + (h - 1.6) / 2, z), STEEL, "Metal")
    soft(g, "box", "Матрас", (3.5, 0.7, 7.3), (0, 1.95, 0), (196, 190, 172), "Fabric", shadow=True)
    soft(g, "box", "Одеяло", (3.8, 0.28, 4.9), (0, 2.36, 1.1), blanket, "Fabric")
    soft(g, "box", "Отворот", (3.82, 0.3, 0.9), (0, 2.4, -1.4), WHITE, "Fabric")
    soft(g, "box", "Подушка", (2.6, 0.55, 1.4), T(0, 2.55, -2.7) * RX(8) * RY(rnd.uniform(-5, 5)), WHITE, "Fabric")
    solid(g, (3.9, 2.2, 7.6), (0, 1.1, 0))


def nightstand(g, light=True):
    g.box("Тумба", (1.8, 2.1, 1.8), (0, 1.05, 0), (92, 100, 108), "Metal", solid=False)
    for y in (0.7, 1.5):
        soft(g, "box", "Ящик", (1.6, 0.6, 0.08), (0, y, 0.93), (116, 124, 130), "Metal")
    soft(g, "cyl", "Ножка", 0.6, 0.2, (0.3, 2.4, -0.2), IRON)
    b = soft(g, "cyl", "Ночник", 0.8, 1.0, (0.3, 3.0, -0.2), (250, 206, 140), "Neon")
    if light:
        b.light("PointLight", WARM, 0.8, 15)
    soft(g, "box", "Книга", (0.6, 0.2, 0.9), T(-0.5, 2.2, 0.2) * RY(20), rnd.choice(((150, 50, 44), (50, 90, 130))), SP)


def lockers(g, n=3, c=(94, 112, 122), first=1):
    """steel lockers with numbers"""
    for i in range(n):
        x = -n * 1.05 + 1.05 + i * 2.1
        soft(g, "box", "Шкафчик", (2.04, 7.4, 1.9), (x, 3.9, 0), shade(c, rnd.uniform(-0.06, 0.06)), "Metal", shadow=True)
        soft(g, "box", "Дверца", (1.8, 7.0, 0.1), (x, 3.9, 0.96), shade(c, 0.1), "Metal")
        for y in (6.6, 6.3, 6.0):
            soft(g, "box", "Щель", (1.0, 0.1, 0.06), (x, y, 1.02), BLACK, SP)
        soft(g, "box", "Ручка", (0.14, 0.7, 0.2), (x + 0.65, 3.9, 1.08), IRON, "Metal")
        soft(g, "box", "Номер", (0.7, 0.5, 0.06), (x, 5.3, 1.03), YELLOW, SP).sign("Back", [label(str(first + i), 0, 0, 1, 1, BLACK)], glow=0.1)
    solid(g, (n * 2.1, 7.6, 1.9), (0, 3.8, 0))


def partition(g, deep=8.4, h=7):
    """a thin wall between two sleeping places: steel frame and a panel"""
    g.box("Панель", (0.3, h, deep), (0, h / 2 + 0.2, 0), (120, 132, 142), "Metal")
    soft(g, "box", "Кант", (0.44, 0.24, deep + 0.1), (0, h + 0.2, 0), IRON, "Metal")
    soft(g, "box", "Стойка", (0.5, h + 0.3, 0.4), (0, h / 2 + 0.1, deep / 2), IRON, "Metal")
    soft(g, "box", "Полоса", (0.36, 0.3, deep - 0.2), (0, 4.2, -0.1), BLUE, SP)


# ================================================================ kitchen
def steel_counter(g, w=6, d=2.8, doors=True):
    g.box("Тумба", (w, 2.7, d - 0.3), (0, 1.55, 0), (150, 156, 158), "Metal")
    soft(g, "box", "Цоколь", (w - 0.2, 0.3, d - 0.6), (0, 0.15, 0), IRON, "Metal")
    soft(g, "box", "Столешница", (w + 0.1, 0.24, d), (0, 3.0, 0), (186, 190, 192), "Metal", shadow=True)
    if doors:
        n = max(1, round(w / 2))
        for i in range(n):
            x = -w / 2 + w * (i + 0.5) / n
            soft(g, "box", "Дверца", (w / n - 0.16, 2.3, 0.1), (x, 1.6, d / 2 - 0.12), (168, 174, 176), "Metal")
            soft(g, "box", "Ручка", (0.7, 0.12, 0.14), (x, 2.5, d / 2 - 0.02), IRON, "Metal")


def range_(g):
    """the big oven of the canteen"""
    g.box("Корпус", (7, 3.1, 3), (0, 1.55, 0), (140, 146, 150), "Metal")
    for x in (-1.75, 1.75):
        soft(g, "box", "Духовка", (3.1, 1.7, 0.1), (x, 1.3, 1.52), (56, 60, 66), "Metal")
        soft(g, "box", "Стекло", (2.2, 0.9, 0.08), (x, 1.3, 1.58), (240, 130, 50), "Glass", t=0.2)
        soft(g, "box", "Ручка", (2.6, 0.16, 0.2), (x, 2.3, 1.62), STEEL, "Metal")
        for z in (-0.75, 0.7):
            for q in (-0.8, 0.8):
                soft(g, "cyl", "Конфорка", 0.1, 1.2, (x + q, 3.14, z), IRON, "Metal")
    for i in range(6):
        soft(g, "cyl", "Регулятор", 0.16, 0.34, (-2.7 + i * 1.08, 2.75, 1.56), BLACK, SP, axis="z")
    for x, z, d, c in ((-2.5, 0.7, 1.5, STEEL), (1.0, -0.7, 1.3, (170, 104, 62))):
        soft(g, "cyl", "Кастрюля", 1.1, d, (x, 3.72, z), c, "Metal", shadow=True)
        soft(g, "cyl", "Крышка", 0.12, d + 0.1, (x, 4.32, z), shade(c, 0.2), "Metal")


def hood(g, w=8):
    soft(g, "box", "Вытяжка", (w, 0.9, 3.2), (0, 8.2, 0.1), (158, 164, 168), "Metal", shadow=True)
    soft(g, "wedge", "Скат", (w, 1.2, 2.6), (0, 9.25, -0.2), (150, 156, 160), "Metal")
    soft(g, "box", "Фильтр", (w - 0.6, 0.1, 2.6), (0, 7.76, 0.1), IRON, "DiamondPlate")
    soft(g, "box", "Полоска", (w - 1, 0.12, 0.3), (0, 7.74, 1.3), WARM, "Neon")


def big_fridge(g, glass=False):
    g.box("Корпус", (4.2, 8.2, 3.2), (0, 4.2, 0), (186, 194, 198), "Metal")
    for x in (-1.02, 1.02):
        soft(g, "box", "Дверь", (1.94, 7.4, 0.16), (x, 4.2, 1.64), (150, 186, 200) if glass else (204, 210, 212), "Glass" if glass else "Metal", t=0.25 if glass else 0)
        soft(g, "box", "Ручка", (0.16, 1.8, 0.24), (x * 0.24, 4.6, 1.82), IRON, "Metal")
    soft(g, "box", "Табло", (1.2, 0.4, 0.08), (0, 8.1, 1.62), (30, 34, 40), SP).sign("Back", [label("-18°", 0, 0, 1, 1, (120, 220, 255))], glow=1)


def serving(g, w=22):
    """the long counter where food is given out"""
    g.box("Тумба", (w, 3.0, 2.4), (0, 1.5, 0), (120, 98, 74), "WoodPlanks")
    soft(g, "box", "Столешница", (w + 0.3, 0.26, 3.4), (0, 3.12, 0.3), (186, 190, 192), "Metal", shadow=True)
    soft(g, "box", "Рельсы", (w, 0.14, 0.9), (0, 2.9, 2.2), STEEL, "DiamondPlate")
    for x in (-w / 2 + 0.4, 0, w / 2 - 0.4):
        soft(g, "box", "Стойка", (0.2, 3, 0.2), (x, 4.7, -0.6), STEEL, "Metal")
    soft(g, "box", "Полка", (w, 0.16, 1.6), (0, 6.2, -0.1), (170, 196, 204), "Glass", t=0.45)
    for i in range(4):
        x = -w / 2 + 2.6 + i * (w - 5) / 3
        soft(g, "box", "Мармит", (2.6, 0.12, 1.7), (x, 3.3, -0.1), IRON, "Metal")
        soft(g, "box", "Еда", (2.2, 0.16, 1.3), (x, 3.36, -0.1), ((170, 90, 50), (214, 176, 90), (110, 140, 70), (200, 190, 160))[i], "Fabric")
    for i in range(5):
        soft(g, "cyl", "Тарелки", 0.12, 1.1, (w / 2 - 1.2, 6.36 + i * 0.12, 0), WHITE, SP)


# ================================================================ store
def rack(g, w=10, h=9.4, fill="mix", deep=3, levels=3):
    """pallet racks: blue posts, orange beams, goods"""
    n = max(1, round(w / 5))
    for i in range(n + 1):
        for z in (-deep / 2 + 0.15, deep / 2 - 0.15):
            soft(g, "box", "Стойка", (0.3, h, 0.3), (-w / 2 + w * i / n, h / 2, z), (52, 84, 132), "Metal", shadow=True)
    step = (h - 0.6) / levels
    for k in range(levels):
        y = 0.5 + k * step
        soft(g, "box", "Полка", (w, 0.16, deep - 0.2), (0, y, 0), (120, 116, 108), "WoodPlanks", shadow=True)
        soft(g, "box", "Балка", (w, 0.4, 0.16), (0, y - 0.1, deep / 2), ORANGE, "Metal")
        x = -w / 2 + 0.6
        while x < w / 2 - 1.2:
            kind = rnd.choice(("box", "box", "tins", "water", "crate", "gap")) if fill == "mix" else fill
            top = y + 0.08
            if kind == "box":
                s = rnd.uniform(1.5, 2.2)
                if x + s > w / 2 - 0.3:
                    break
                a = rnd.uniform(1.1, min(2.2, step - 0.7))
                m = T(x + s / 2, top + a / 2, rnd.uniform(-0.2, 0.2)) * RY(rnd.uniform(-5, 5))
                c = shade(CARTON, rnd.uniform(-0.12, 0.12))
                soft(g, "box", "Коробка", (s, a, deep - 1), m, c, "Fabric")
                soft(g, "box", "Скотч", (0.3, a + 0.03, deep - 0.97), m, shade(c, 0.25), SP)
                x += s + 0.25
            elif kind == "tins":
                c = rnd.choice(SEALED)
                for i in range(3):
                    if x + i * 0.75 < w / 2 - 0.7:
                        for z in (-0.55, 0.35):
                            soft(g, "cyl", "Банка", 1.0, 0.66, (x + 0.35 + i * 0.75, top + 0.5, z), c, "Metal")
                x += 2.5
            elif kind == "water":
                if x + 1.9 > w / 2 - 0.3:
                    break
                for i in range(2):
                    for z in (-0.6, 0.6):
                        soft(g, "cyl", "Бутыль", 1.5, 0.86, (x + 0.46 + i * 0.95, top + 0.75, z), (96, 170, 220), "Glass", t=0.25)
                        soft(g, "cyl", "Пробка", 0.24, 0.4, (x + 0.46 + i * 0.95, top + 1.6, z), WHITE, SP)
                x += 2.2
            elif kind == "crate":
                if x + 2.2 > w / 2 - 0.3:
                    break
                soft(g, "box", "Ящик", (2.1, 1.3, deep - 0.9), (x + 1.05, top + 0.65, 0), OLIVE, "Metal")
                soft(g, "box", "Крышка", (2.2, 0.2, deep - 0.8), (x + 1.05, top + 1.25, 0), shade(OLIVE, -0.2), "Metal")
                x += 2.5
            else:
                x += 1.6
    solid(g, (w, h, deep), (0, h / 2, 0))


def pallet(g, what="box"):
    for z in (-1.7, 0, 1.7):
        soft(g, "box", "Брус", (4.6, 0.4, 0.5), (0, 0.2, z), WOOD, "Wood")
    soft(g, "box", "Настил", (4.6, 0.16, 4.2), (0, 0.48, 0), PLANK, "WoodPlanks", shadow=True)
    if what == "box":
        for y in range(3):
            for x in (-1.1, 1.1):
                for z in (-1, 1):
                    if y < 2 or rnd.random() < 0.6:
                        soft(g, "box", "Коробка", (2.08, 1.6, 1.9), T(x, 1.4 + y * 1.64, z) * RY(rnd.uniform(-3, 3)), shade(CARTON, rnd.uniform(-0.1, 0.1)), "Fabric", shadow=True)
        soft(g, "box", "Лента", (4.4, 0.2, 4.06), (0, 2.6, 0), (60, 120, 180), SP)
    elif what == "water":
        for x in (-1.4, 0, 1.4):
            for z in (-1.3, 0, 1.3):
                soft(g, "cyl", "Бутыль", 2.2, 1.25, (x, 1.7, z), (96, 170, 220), "Glass", t=0.2, shadow=True)
                soft(g, "cyl", "Горло", 0.5, 0.5, (x, 3.0, z), (60, 110, 170), SP)
    else:
        for x in (-1.0, 1.0):
            for z in (-1.0, 1.0):
                c = rnd.choice(((62, 104, 150), (150, 60, 46), (90, 100, 70)))
                soft(g, "cyl", "Бочка", 3, 1.9, (x, 2.06, z), c, "Metal", shadow=True)
                for y in (1.1, 2.1, 3.1):
                    soft(g, "cyl", "Обруч", 0.14, 2.0, (x, y, z), shade(c, -0.25), "Metal")
    solid(g, (4.6, 4, 4.2), (0, 2, 0))


def jack(g):
    """a hand pallet truck"""
    for x in (-0.7, 0.7):
        soft(g, "box", "Вилы", (0.5, 0.3, 3.6), (x, 0.4, 0.6), ORANGE, "Metal")
    soft(g, "box", "Узел", (1.8, 1.2, 0.8), (0, 0.8, -1.4), ORANGE, "Metal", shadow=True)
    soft(g, "rod", "Рукоять", (0, 1.2, -1.7), (0, 3.8, -2.8), 0.2, IRON)
    soft(g, "box", "Ручка", (1.3, 0.2, 0.2), (0, 3.8, -2.8), BLACK, SP)
    for x in (-0.6, 0.6):
        soft(g, "cyl", "Колесо", 0.3, 0.7, (x, 0.35, -1.5), BLACK, SP, axis="x")


# ================================================================ medicine
def med_bed(g, up=24):
    g.box("Рама", (3.4, 0.4, 7.4), (0, 1.8, 0), (170, 178, 180), "Metal", solid=False)
    for x in (-1.5, 1.5):
        for z in (-3.2, 3.2):
            soft(g, "cyl", "Стойка", 1.4, 0.2, (x, 1.0, z), STEEL)
            soft(g, "cyl", "Колесо", 0.24, 0.6, (x, 0.3, z), BLACK, SP, axis="x")
        soft(g, "box", "Поручень", (0.14, 0.14, 3.2), (x * 1.18, 3.3, 0.2), STEEL, "Metal")
        for z in (-1.2, 1.6):
            soft(g, "box", "Поручень", (0.14, 1.3, 0.14), (x * 1.18, 2.7, z), STEEL, "Metal")
    soft(g, "box", "Матрас", (3.2, 0.6, 4.7), (0, 2.3, 1.2), (226, 230, 228), "Fabric", shadow=True)
    soft(g, "box", "Изголовье", (3.2, 0.6, 2.9), T(0, 2.3 + math.sin(math.radians(up)) * 1.4, -2.4) * RX(up), (226, 230, 228), "Fabric", shadow=True)
    soft(g, "box", "Подушка", (2.4, 0.4, 1.3), T(0, 3.35, -2.8) * RX(up), WHITE, "Fabric")
    soft(g, "box", "Одеяло", (3.3, 0.2, 3.4), (0, 2.66, 1.7), (120, 176, 164), "Fabric")
    solid(g, (3.4, 2.4, 7.4), (0, 1.2, 0))


def drip(g):
    soft(g, "cyl", "Стойка", 6.8, 0.14, (0, 3.5, 0), STEEL)
    for a in (0, 90):
        soft(g, "box", "Крестовина", (1.6, 0.12, 0.16), T(0, 0.12, 0) * RY(a + 20), STEEL, "Metal")
    soft(g, "box", "Перекладина", (1.2, 0.1, 0.1), (0, 6.9, 0), STEEL, "Metal")
    soft(g, "box", "Пакет", (0.6, 1.0, 0.2), (0.45, 6.3, 0), (200, 224, 232), "Glass", t=0.25)


def vitals(g):
    """a trolley with a monitor of the heart"""
    soft(g, "box", "Тележка", (1.8, 0.2, 1.4), (0, 0.6, 0), STEEL, "Metal")
    soft(g, "cyl", "Стойка", 3.4, 0.24, (0, 2.3, 0), STEEL)
    soft(g, "box", "Корзина", (1.6, 0.6, 1.2), (0, 2.4, 0), (190, 200, 200), "Metal")
    monitor(g, T(0, 4, 0), 2.0, 1.4, "graph", False, (90, 240, 130))


def curtain(g, w=8):
    """a rail with a folded curtain"""
    soft(g, "rod", "Карниз", (0, 9, -w / 2), (0, 9, w / 2), 0.14, STEEL)
    for i in range(7):
        soft(g, "box", "Штора", (0.3, 7.2, 0.62), T(0.1 if i % 2 else -0.1, 5.3, -w / 2 + 0.5 + i * 0.52) * RY(24 if i % 2 else -24), (122, 184, 172), "Fabric")


def med_cabinet(g, w=5):
    g.box("Корпус", (w, 7.4, 1.8), (0, 3.7, 0), (224, 228, 228), "Metal")
    n = 2
    for i in range(n):
        x = -w / 4 + i * w / 2
        soft(g, "box", "Стекло", (w / 2 - 0.3, 3.8, 0.1), (x, 5.2, 0.92), (170, 214, 220), "Glass", t=0.35)
        soft(g, "box", "Дверца", (w / 2 - 0.3, 2.6, 0.1), (x, 1.7, 0.92), (236, 240, 240), "Metal")
    soft(g, "box", "Крест", (1.1, 0.34, 0.06), (0, 7.05, 0.94), (206, 44, 40), SP)
    soft(g, "box", "Крест", (0.34, 1.0, 0.08), (0, 7.05, 0.94), (206, 44, 40), SP)
    for y in (3.9, 5.2):
        for i in range(5):
            soft(g, "cyl", "Флакон", 0.8, 0.44, (-w / 2 + 0.6 + i * (w - 1.2) / 4, y, 0.78), rnd.choice(((250, 130, 60), WHITE, (90, 170, 230), (120, 190, 120))), SP)


def surgery(g):
    """the operating table with the big lamp"""
    g.box("Тумба", (1.6, 2.2, 2.2), (0, 1.1, 0), (150, 158, 160), "Metal")
    g.box("Стол", (2.8, 0.5, 7), (0, 2.6, 0), (96, 120, 126), "Fabric")
    soft(g, "box", "Подголовник", (1.8, 0.4, 1.2), (0, 2.8, -3.8), (96, 120, 126), "Fabric")
    for x in (-1.5, 1.5):
        soft(g, "box", "Рейка", (0.12, 0.2, 5), (x, 2.6, 0), STEEL, "Metal")
    soft(g, "cyl", "Штанга", 3.2, 0.3, (0, 11.2, 0), WHITE)
    soft(g, "rod", "Плечо", (0, 9.8, 0), (1.2, 9.0, 0.6), 0.3, WHITE)
    soft(g, "cyl", "Лампа", 0.6, 4.0, (0.4, 8.8, 0.2), WHITE, "Metal")
    for a in range(6):
        p = RY(a * 60).point((1.2, 0, 0))
        soft(g, "cyl", "Отражатель", 0.12, 0.9, (0.4 + p[0], 8.46, 0.2 + p[2]), (240, 248, 255), "Neon")
    soft(g, "cyl", "Отражатель", 0.12, 0.9, (0.4, 8.46, 0.2), (240, 248, 255), "Neon").light("SpotLight", (236, 246, 255), 2.4, 16, angle=80, face="Right")
    t = g.model("Столик", T(3.4, 0, -1))
    soft(t, "box", "Поднос", (2, 0.12, 1.6), (0, 3.2, 0), (190, 196, 198), "Metal")
    soft(t, "cyl", "Стойка", 3.1, 0.2, (0, 1.6, 0), STEEL)
    soft(t, "box", "Основание", (1.6, 0.16, 1.2), (0, 0.2, 0), STEEL, "Metal")
    for i in range(4):
        soft(t, "box", "Инструмент", (0.1, 0.06, 0.9), T(-0.6 + i * 0.4, 3.3, 0) * RY(rnd.uniform(-12, 12)), WHITE, "Metal")


def lightbox(g):
    soft(g, "box", "Рама", (5.4, 3.4, 0.3), (0, 7, 0.15), (200, 206, 208), "Metal")
    for x in (-1.3, 1.3):
        soft(g, "box", "Экран", (2.4, 2.9, 0.08), (x, 7, 0.34), (206, 232, 246), "Neon")
        soft(g, "box", "Снимок", (2.0, 2.5, 0.05), (x, 7, 0.4), (34, 48, 62), SP)
        soft(g, "box", "Кость", (0.24, 2.0, 0.04), (x, 7, 0.44), (190, 214, 226), "Neon")
        for i in range(4):
            soft(g, "box", "Ребро", (1.3 - i * 0.12, 0.13, 0.04), (x, 7.7 - i * 0.36, 0.45), (170, 198, 212), "Neon")


# ================================================================ machines
def big_diesel(g):
    """the old main generator of the shelter: it has stood still since the catastrophe"""
    c = (92, 106, 88)
    g.box("Рама", (15, 0.8, 5.4), (0, 0.4, 0), IRON, "Metal")
    g.box("Двигатель", (7.4, 4.2, 3.8), (-3, 2.9, 0), c, "Metal")
    for i in range(6):
        x = -5.9 + i * 1.16
        soft(g, "box", "Цилиндр", (0.86, 1.2, 1.4), T(x, 5.4, -0.9) * RX(-16), shade(c, 0.14), "Metal", shadow=True)
        soft(g, "box", "Цилиндр", (0.86, 1.2, 1.4), T(x, 5.4, 0.9) * RX(16), shade(c, 0.14), "Metal", shadow=True)
        soft(g, "rod", "Форсунка", (x, 5.9, 1.3), (x, 6.5, 0), 0.16, (170, 104, 62))
        soft(g, "box", "Люк", (0.8, 1.2, 0.12), (x, 2.4, 1.94), shade(c, -0.2), "Metal")
    soft(g, "rod", "Коллектор", (-6.4, 6.5, 0), (0.6, 6.5, 0), 0.8, RUST, "CorrodedMetal")
    soft(g, "cyl", "Маховик", 0.9, 4.6, (1.3, 3, 0), IRON, "Metal", axis="x", shadow=True)
    g.box("Генератор", (4.6, 4, 3.8), (4.6, 2.9, 0), (74, 98, 122), "Metal")
    soft(g, "cyl", "Обмотка", 4.4, 4.2, (4.6, 3, 0), (86, 112, 138), "Metal", axis="x", shadow=True)
    for i in range(5):
        soft(g, "box", "Ребро", (0.2, 4.2, 4.0), (2.8 + i * 0.9, 3, 0), (60, 80, 100), "Metal")
    g.box("Радиатор", (0.9, 5.2, 4.6), (-7.2, 3.4, 0), STEEL, "DiamondPlate")
    soft(g, "cyl", "Вентилятор", 0.2, 3.8, (-7.75, 3.4, 0), BLACK, "Metal", axis="x")
    for a in (0, 45, 90, 135):
        soft(g, "box", "Лопасть", (0.12, 3.6, 0.5), T(-7.9, 3.4, 0) * RX(a), STEEL, "Metal")
    p = soft(g, "box", "Пульт", (2.4, 1.8, 0.5), (4.6, 5.9, 1.2), IRON, "Metal")
    p.sign("Back", [label("НЕТ ПУСКА", 0.05, 0.12, 0.9, 0.4, (255, 90, 60)), label("ДИЗЕЛЬ №1", 0.05, 0.56, 0.9, 0.3, INK)], glow=1)
    soft(g, "rod", "Выхлоп", (-1, 6.8, 0), (-1, 12.6, 0), 1.2, RUST, "CorrodedMetal")
    soft(g, "cyl", "Компенсатор", 1.2, 1.6, (-1, 9.4, 0), STEEL, "Metal")


def switchboard(g, n=3, dead=False):
    """a row of electric cabinets"""
    for i in range(n):
        x = -n * 1.5 + 1.5 + i * 3
        g.box("Щит", (2.9, 8, 1.9), (x, 4, 0), (128, 138, 142), "Metal")
        soft(g, "box", "Дверца", (2.5, 5, 0.12), (x, 3.1, 0.98), (146, 156, 160), "Metal")
        soft(g, "box", "Ручка", (0.2, 0.9, 0.2), (x + 0.9, 3.4, 1.12), BLACK, SP)
        t = soft(g, "wedge", "Знак", (0.06, 0.9, 1.0), T(x - 0.02, 4.7, 1.08) * RY(90), YELLOW, SP)
        for k in range(3):
            on = (90, 240, 120) if not dead and k < 2 else (RED if k == 2 or dead else (60, 66, 70))
            soft(g, "cyl", "Индикатор", 0.12, 0.34, (x - 0.8 + k * 0.8, 6.9, 0.98), on, "Neon", axis="z")
        soft(g, "box", "Прибор", (1.5, 0.7, 0.08), (x, 6.1, 1.0), WHITE, SP)
        soft(g, "box", "Стрелка", (0.06, 0.5, 0.05), T(x, 6.1, 1.06) * RZ(rnd.uniform(-50, 50)), RED, SP)
        soft(g, "rod", "Кабель", (x - 0.5, 8, 0), (x - 0.5, 12.4, 0), 0.4, BLACK, SP)
        soft(g, "rod", "Кабель", (x + 0.5, 8, 0), (x + 0.5, 12.4, 0), 0.4, (150, 56, 40), SP)


def transformer(g):
    g.box("Бак", (6, 5.4, 3.4), (0, 3, 0), (104, 116, 112), "Metal")
    g.box("Рама", (6.6, 0.4, 4), (0, 0.2, 0), IRON, "Metal")
    for i in range(9):
        soft(g, "box", "Радиатор", (0.24, 4.4, 0.9), (-2.6 + i * 0.65, 2.9, 2.0), (90, 102, 98), "Metal")
    for x in (-1.8, 0, 1.8):
        for k in range(3):
            soft(g, "cyl", "Изолятор", 0.34, 1.0 - k * 0.14, (x, 5.9 + k * 0.42, 0), (150, 84, 60), SP)
        soft(g, "rod", "Шина", (x, 7, 0), (x, 12.4, 0), 0.2, (170, 104, 62))
    s = soft(g, "box", "Знак", (2.2, 1.5, 0.08), (0, 3.6, 2.5), YELLOW, SP)
    s.sign("Back", [label("НЕ ВЛЕЗАЙ", 0.04, 0.08, 0.92, 0.4, BLACK), label("УБЬЁТ", 0.04, 0.5, 0.92, 0.42, (190, 30, 24))], glow=0.2)


def fan_unit(g, c=(118, 130, 134)):
    """an air cleaning unit: case, big fan, filters, a duct to the ceiling"""
    g.box("Корпус", (9, 7.6, 4), (0, 3.9, 0), c, "Metal")
    soft(g, "box", "Рама", (9.4, 0.4, 4.3), (0, 0.2, 0), IRON, "Metal")
    soft(g, "cyl", "Обечайка", 0.6, 6, (-1.2, 4.1, 2.1), IRON, "Metal", axis="z")
    soft(g, "cyl", "Тень", 0.62, 5.3, (-1.2, 4.1, 2.12), BLACK, SP, axis="z")
    for a in range(0, 180, 36):
        soft(g, "box", "Лопасть", (5.1, 0.9, 0.16), T(-1.2, 4.1, 2.5) * RZ(a) * RX(16), STEEL, "Metal")
    soft(g, "cyl", "Ступица", 0.3, 1.3, (-1.2, 4.1, 2.62), YELLOW, "Metal", axis="z")
    for y in (2.2, 4.1, 6.0):
        soft(g, "box", "Кассета", (2.0, 1.7, 0.2), (3.2, y, 2.06), (196, 200, 190), "Fabric")
        soft(g, "box", "Ручка", (0.9, 0.16, 0.2), (3.2, y - 0.5, 2.2), IRON, "Metal")
    soft(g, "box", "Короб", (4, 4.4, 2.6), (0, 9.9, -0.4), (150, 156, 160), "Metal", shadow=True)
    soft(g, "box", "Фланец", (4.4, 0.3, 3), (0, 7.9, -0.4), IRON, "Metal")


def drum_filter(g, c=(84, 108, 116)):
    g.cyl("Бак", 7, 3.6, (0, 4.4, 0), c, "Metal")
    for x, z in ((-1.2, -1.2), (1.2, -1.2), (-1.2, 1.2), (1.2, 1.2)):
        soft(g, "box", "Нога", (0.4, 1.2, 0.4), (x, 0.6, z), IRON, "Metal")
    for y in (1.6, 4.4, 7.4):
        soft(g, "cyl", "Обруч", 0.3, 3.8, (0, y, 0), IRON, "Metal")
    soft(g, "ball", "Купол", 3.5, (0, 7.8, 0), shade(c, 0.12), "Metal")
    soft(g, "cyl", "Манометр", 0.2, 1.1, (0, 5.6, 1.9), WHITE, SP, axis="z")
    soft(g, "box", "Стрелка", (0.08, 0.5, 0.04), T(0, 5.7, 2.02) * RZ(-30), RED, SP)
    soft(g, "rod", "Патрубок", (0, 9.4, 0), (0, 12.6, 0), 0.7, BLUE)


def pump(g, c=(60, 100, 150)):
    g.box("Плита", (5, 0.5, 2.6), (0, 0.25, 0), IRON, "Metal")
    soft(g, "cyl", "Мотор", 2.6, 1.9, (-1, 1.6, 0), c, "Metal", axis="x", shadow=True)
    for i in range(5):
        soft(g, "cyl", "Ребро", 0.12, 2.1, (-2 + i * 0.5, 1.6, 0), shade(c, -0.25), "Metal", axis="x")
    soft(g, "cyl", "Улитка", 1.2, 2.5, (1.2, 1.7, 0), c, "Metal", axis="x", shadow=True)
    soft(g, "rod", "Патрубок", (1.2, 2.6, 0), (1.2, 4.4, 0), 0.7, c)
    solid(g, (5, 3, 2.6), (0, 1.5, 0))


def water_line(g):
    """a line of water treatment on a frame: four columns, pipes with valves, a tank of clean water, a small panel"""
    g.box("Рама", (13, 0.6, 3.6), (0, 0.3, 0), IRON, "Metal")
    soft(g, "box", "Кромка", (13.1, 0.16, 3.7), (0, 0.52, 0), YELLOW, "Metal")
    for i, (x, c) in enumerate(((-5, (150, 112, 60)), (-2.4, (84, 126, 108)), (0.2, (70, 118, 160)), (2.8, (176, 190, 196)))):
        g.cyl("Колонна_%d" % (i + 1), 5.4, 2.1, (x, 3.3, 0), c, "Metal")
        soft(g, "ball", "Крышка", 2.05, (x, 6.0, 0), shade(c, 0.12), "Metal")
        for y in (1.4, 5.2):
            soft(g, "cyl", "Обруч", 0.26, 2.3, (x, y, 0), IRON, "Metal")
        soft(g, "cyl", "Манометр", 0.2, 0.8, (x, 4.2, 1.1), WHITE, SP, axis="z")
        soft(g, "box", "Стрелка", (0.06, 0.36, 0.04), T(x, 4.28, 1.22) * RZ(-40 + i * 24), RED, SP)
        soft(g, "rod", "Отвод", (x, 6.8, 0), (x, 7.9, 0), 0.44, STEEL)
    soft(g, "rod", "Коллектор", (-6.2, 7.9, 0), (4, 7.9, 0), 0.6, BLUE)
    soft(g, "rod", "Слив", (-6.2, 1.1, 1.5), (4, 1.1, 1.5), 0.4, GREEN)
    soft(g, "rod", "Стояк", (-6.2, 0.6, 0), (-6.2, 12.6, 0), 0.6, BLUE)
    soft(g, "box", "Стойка", (0.4, 3.6, 0.4), (5.3, 2.2, 0.4), IRON, "Metal")
    p = soft(g, "box", "Экран", (2.2, 1.6, 0.3), (5.3, 4.6, 0.6), IRON, "Metal")
    p.sign("Back", [label("ВОДА", 0.05, 0.06, 0.9, 0.42, (120, 210, 250)), label("ЧИСТО 98%", 0.05, 0.54, 0.9, 0.34, (110, 240, 140), "body")], glow=1.0)
    solid(g, (13, 5, 3.6), (0, 3, 0))


def console(g, w=8, screens=3, c=(64, 74, 84)):
    """a control desk: a sloped panel with buttons and screens; the operator sits in front (+Z)"""
    g.box("Тумба", (w, 2.6, 2.4), (0, 1.3, -0.4), c, "Metal")
    soft(g, "box", "Панель", (w, 0.3, 2.6), T(0, 2.9, 0.3) * RX(14), shade(c, 0.25), "Metal", shadow=True)
    soft(g, "box", "Стойка", (w, 2.4, 0.7), (0, 4, -1.2), shade(c, -0.15), "Metal", shadow=True)
    for i in range(screens):
        monitor(g, T(-w / 2 + w * (i + 0.5) / screens, 3.5, -0.8) * RX(-6), w / screens - 0.5, 1.5, None, False, rnd.choice((SCREEN, (90, 240, 130), (250, 180, 70))))
    f = T(0, 3.09, 0.34) * RX(14)
    for i in range(int(w * 1.6)):
        x = -w / 2 + 0.5 + i * (w - 1) / (int(w * 1.6) - 1)
        for z in (-0.55, 0.05):
            soft(g, "box", "Кнопка", (0.26, 0.14, 0.26), f * T(x, 0, z), rnd.choice(((230, 60, 50), (90, 220, 120), (240, 190, 70), (210, 214, 216), (210, 214, 216), (80, 150, 230))), "Neon" if rnd.random() < 0.4 else SP)
    for x in (-w * 0.3, w * 0.3):
        soft(g, "box", "Рычаг", (0.16, 0.8, 0.16), f * T(x, 0.3, 0.75) * RX(-20), IRON, "Metal")
        soft(g, "ball", "Рукоять", 0.36, f * T(x, 0.7, 0.62), RED, SP)


def server(g, n=2):
    for i in range(n):
        x = -n * 1.25 + 1.25 + i * 2.5
        g.box("Стойка", (2.4, 8.4, 2.6), (x, 4.2, 0), (38, 42, 48), "Metal")
        for k in range(9):
            soft(g, "box", "Блок", (2.0, 0.62, 0.1), (x, 1 + k * 0.82, 1.32), (62, 68, 76), "Metal")
            soft(g, "box", "Огонёк", (0.5, 0.12, 0.06), (x - 0.6 + (k % 3) * 0.2, 1 + k * 0.82, 1.4), rnd.choice(((90, 240, 120), (90, 240, 120), (90, 180, 250), (250, 170, 60))), "Neon")


# ================================================================ rest
def sofa(g, w=8, c=(86, 104, 112)):
    g.box("Основание", (w, 1.5, 3.4), (0, 0.95, 0), shade(c, -0.12), "Fabric")
    n = max(2, round(w / 2.8))
    for i in range(n):
        x = -w / 2 + 0.7 + (w - 1.4) * (i + 0.5) / n
        soft(g, "box", "Подушка", ((w - 1.4) / n - 0.08, 0.6, 2.6), (x, 1.95, 0.3), c, "Fabric", shadow=True)
        soft(g, "box", "Спинка", ((w - 1.4) / n - 0.08, 2.1, 0.8), T(x, 3.1, -1.1) * RX(-10), shade(c, 0.05), "Fabric", shadow=True)
    for x in (-w / 2 + 0.35, w / 2 - 0.35):
        soft(g, "box", "Подлокотник", (0.7, 2.5, 3.4), (x, 1.5, 0), shade(c, -0.18), "Fabric", shadow=True)
    soft(g, "box", "Думка", (1.4, 1.2, 0.5), T(-w / 2 + 1.7, 2.8, -0.4) * RX(-20) * RZ(12), rnd.choice((ORANGE, (200, 170, 90))), "Fabric")


def low_table(g):
    g.box("Столешница", (5, 0.24, 2.6), (0, 1.7, 0), PLANK, "Wood", solid=False)
    soft(g, "box", "Полка", (4.4, 0.14, 2.1), (0, 0.7, 0), PLANK, "Wood")
    for x in (-2.2, 2.2):
        for z in (-1, 1):
            soft(g, "box", "Ножка", (0.24, 1.6, 0.24), (x, 0.8, z), IRON, "Metal")
    for x, c in ((-1.2, (196, 60, 44)), (0.9, (70, 110, 150))):
        soft(g, "cyl", "Кружка", 0.45, 0.42, (x, 2.05, 0.4), c, SP)
    soft(g, "box", "Журнал", (0.9, 0.06, 1.2), T(0.1, 1.86, -0.4) * RY(20), (200, 90, 60), SP)
    soft(g, "box", "Журнал", (0.9, 0.06, 1.2), T(-0.1, 1.92, -0.3) * RY(-8), (70, 130, 160), SP)


def big_tv(g):
    """a wide screen on a low cupboard, with a picture of the world as it was"""
    g.box("Тумба", (11, 1.8, 2.2), (0, 0.9, 0), WOOD, "Wood")
    for i in range(3):
        soft(g, "box", "Дверца", (3.4, 1.4, 0.1), (-3.6 + i * 3.6, 0.95, 1.12), shade(WOOD, 0.2), "Wood")
    soft(g, "box", "Корпус", (9.4, 5.4, 0.4), (0, 5.2, -0.6), BLACK, SP, shadow=True)
    b = soft(g, "box", "Экран", (9, 5, 0.1), (0, 5.2, -0.36), (66, 128, 190), "Neon")
    b.light("SurfaceLight", (130, 180, 230), 1.0, 16, face="Back", angle=100)
    soft(g, "cyl", "Солнце", 0.06, 1.2, (2.6, 6.6, -0.29), (255, 224, 130), "Neon", axis="z")
    soft(g, "box", "Поле", (9, 1.6, 0.06), (0, 3.5, -0.29), (84, 158, 84), "Neon")
    soft(g, "wedge", "Гора", (0.05, 1.8, 3), T(-2.4, 5.2, -0.3) * RY(90), (70, 104, 140), "Neon")
    soft(g, "wedge", "Гора", (0.05, 2.4, 3), T(-0.2, 5.5, -0.31) * RY(-90), (84, 118, 152), "Neon")
    for x in (-4.4, 4.4):
        soft(g, "box", "Колонка", (1.2, 2.2, 1.2), (x, 2.9, 0.1), (40, 42, 46), "Wood")
        soft(g, "cyl", "Динамик", 0.08, 0.8, (x, 2.7, 0.72), (90, 94, 98), SP, axis="z")


def bookshelf(g, w=5):
    g.box("Задник", (w, 7.6, 0.2), (0, 3.8, -0.7), shade(WOOD, -0.15), "Wood", solid=False)
    for x in (-w / 2, w / 2):
        soft(g, "box", "Бок", (0.24, 7.6, 1.6), (x, 3.8, 0), WOOD, "Wood", shadow=True)
    for k in range(5):
        y = 0.2 + k * 1.82
        soft(g, "box", "Полка", (w, 0.2, 1.6), (0, y, 0), WOOD, "Wood", shadow=True)
        x = -w / 2 + 0.3
        while k < 4 and x < w / 2 - 0.6:
            if rnd.random() < 0.16:
                x += rnd.uniform(0.5, 1.1)
                continue
            b, h = rnd.uniform(0.2, 0.4), rnd.uniform(0.95, 1.4)
            soft(g, "box", "Книга", (b, h, 1.0), (x + b / 2, y + 0.1 + h / 2, 0), rnd.choice(((150, 50, 44), (50, 90, 130), (60, 110, 80), (200, 160, 80), (90, 70, 100), (210, 200, 180))), SP)
            x += b + 0.03
    solid(g, (w, 7.6, 1.6), (0, 3.8, 0))


def pool_table(g):
    g.box("Борт", (9, 0.8, 5), (0, 2.8, 0), WOOD, "Wood")
    soft(g, "box", "Сукно", (8.2, 0.1, 4.2), (0, 3.2, 0), (40, 112, 78), "Fabric")
    for x in (-3.8, 3.8):
        for z in (-1.9, 1.9):
            soft(g, "box", "Ножка", (0.7, 2.4, 0.7), (x, 1.2, z), shade(WOOD, -0.2), "Wood")
    for x in (-4.1, 0, 4.1):
        for z in (-2.1, 2.1):
            soft(g, "cyl", "Луза", 0.12, 0.6, (x, 3.2, z), BLACK, SP)
    for i in range(8):
        soft(g, "ball", "Шар", 0.32, (rnd.uniform(-3, 3), 3.4, rnd.uniform(-1.5, 1.5)), rnd.choice((WHITE, (214, 50, 40), (240, 190, 50), (50, 90, 170), (30, 30, 34))), SP)
    soft(g, "rod", "Кий", (-3, 3.45, 1.6), (2.4, 3.5, 0.4), 0.12, PLANK, "Wood")


def window(g, w=14):
    """a picture with light behind it: a view that is no more"""
    y = 7
    for x in (-w / 2, 0, w / 2):
        soft(g, "box", "Рама", (0.4, 6, 0.6), (x, y, 0.3), WHITE, "Wood")
    for q in (-3, 3):
        soft(g, "box", "Рама", (w + 0.4, 0.4, 0.7), (0, y + q, 0.3), WHITE, "Wood")
    b = soft(g, "box", "Небо", (w - 0.2, 5.8, 0.1), (0, y, 0.06), (150, 200, 236), "Neon")
    b.light("SurfaceLight", (190, 220, 246), 1.1, 18, face="Back", angle=110)
    soft(g, "box", "Луг", (w - 0.2, 1.7, 0.1), (0, y - 2.05, 0.1), (110, 170, 84), "Neon")
    for x, h, c in ((-5, 2.2, (120, 150, 176)), (-1.6, 3.0, (106, 138, 166)), (3.4, 2.4, (120, 150, 176))):
        for s in (-1, 1):
            soft(g, "wedge", "Гора", (0.06, h, h * 1.0), T(x + s * h * 0.5, y - 1.2 + h / 2, 0.12 + 0.004 * h) * RY(-90 * s), c, "Neon")
    for x in (-5.8, 4.6, 5.7):
        soft(g, "box", "Ствол", (0.2, 1.0, 0.06), (x, y - 1.2, 0.18), (96, 70, 50), SP)
        soft(g, "cyl", "Крона", 0.08, 1.5, (x, y - 0.3, 0.2), (70, 130, 64), SP, axis="z")
    for s in (-1, 1):
        for i in range(3):
            soft(g, "box", "Занавеска", (0.6, 6.6, 0.24), T(s * (w / 2 + 0.7 - i * 0.5), y, 0.7 + (i % 2) * 0.14), (176, 96, 66), "Fabric")


def plant(g, h=4.5):
    soft(g, "cyl", "Горшок", 1.6, 1.9, (0, 0.8, 0), (150, 92, 66), SP, shadow=True)
    soft(g, "cyl", "Земля", 0.1, 1.6, (0, 1.62, 0), (70, 52, 38), "Ground")
    for i in range(9):
        a = i * 40 + rnd.uniform(-10, 10)
        k = h * rnd.uniform(0.55, 1)
        soft(g, "box", "Лист", (0.5, k * 0.7, 0.1), T(0, 1.6, 0) * RY(a) * RX(rnd.uniform(14, 40)) * T(0, k * 0.35, 0), rnd.choice(((74, 134, 70), (90, 150, 78), (60, 116, 66))), SP)


def rug(g, w, d, c=(140, 66, 54), edge=(206, 170, 110)):
    soft(g, "box", "Ковёр", (w, 0.08, d), (0, 0.05, 0), edge, "Fabric")
    soft(g, "box", "Ковёр", (w - 0.8, 0.1, d - 0.8), (0, 0.06, 0), c, "Fabric")
    soft(g, "box", "Узор", (w - 2.2, 0.12, d - 2.2), (0, 0.07, 0), shade(c, 0.25), "Fabric")
    soft(g, "box", "Узор", (w - 3, 0.14, d - 3), (0, 0.08, 0), c, "Fabric")


def coffee(g):
    """a counter with a coffee machine and a kettle"""
    steel_counter(g, 7, 2.6)
    soft(g, "box", "Кофемашина", (1.8, 2.0, 1.6), (-2, 4.1, -0.2), (40, 44, 50), "Metal", shadow=True)
    soft(g, "box", "Табло", (1.0, 0.4, 0.06), (-2, 4.6, 0.64), (120, 240, 160), "Neon")
    soft(g, "cyl", "Чайник", 1.1, 1.0, (0.4, 3.7, -0.1), (190, 60, 46), "Metal")
    for i in range(3):
        soft(g, "cyl", "Кружка", 0.45, 0.4, (1.8 + i * 0.55, 3.35, 0.2), (WHITE, (70, 110, 150), ORANGE)[i], SP)
    soft(g, "box", "Полка", (6, 0.16, 1.1), (0, 6.4, -0.7), PLANK, "Wood")
    for i in range(6):
        soft(g, "cyl", "Банка", 0.9, 0.6, (-2.4 + i * 0.95, 6.95, -0.7), SEALED[i % 5], SP)


# ================================================================ wash room
def basin(g):
    soft(g, "box", "Раковина", (2.6, 0.7, 2), (0, 2.9, 0), (232, 236, 236), SP, shadow=True)
    soft(g, "box", "Чаша", (2, 0.1, 1.3), (0, 3.22, 0.1), (150, 170, 176), SP)
    soft(g, "rod", "Кран", (0, 3.2, -0.7), (0, 4.0, -0.5), 0.2, STEEL)
    soft(g, "rod", "Кран", (0, 4.0, -0.5), (0, 3.9, 0.1), 0.2, STEEL)
    soft(g, "rod", "Слив", (0, 2.6, -0.2), (0, 0, -0.4), 0.3, STEEL)
    soft(g, "box", "Зеркало", (2.3, 3, 0.1), (0, 6.6, -0.95), (176, 204, 212), "Glass", refl=0.35)
    soft(g, "box", "Подсветка", (2.1, 0.24, 0.24), (0, 8.4, -0.85), (236, 244, 255), "Neon")


def stall(g):
    """a toilet cabin"""
    for x in (-2.3, 2.3):
        g.box("Перегородка", (0.2, 6.6, 5), (x, 3.9, 0), (110, 146, 156), "Metal")
    soft(g, "box", "Дверь", (0.16, 6, 3.4), T(2.1, 3.9, 3.9) * RY(8), (126, 162, 172), "Metal")
    soft(g, "cyl", "Чаша", 1.4, 1.7, (0, 0.8, -0.6), (236, 240, 240), SP)
    soft(g, "cyl", "Сиденье", 0.16, 1.8, (0, 1.56, -0.6), (206, 212, 214), SP)
    soft(g, "box", "Бачок", (1.8, 1.7, 0.8), (0, 2.6, -1.9), (236, 240, 240), SP)
    soft(g, "cyl", "Бумага", 0.5, 0.5, (-2.0, 2.6, 0.4), WHITE, SP, axis="x")


def shower(g):
    for x in (-2.4, 2.4):
        g.box("Перегородка", (0.24, 7, 4.6), (x, 3.6, 0), (150, 176, 180), "Marble")
    soft(g, "box", "Поддон", (4.6, 0.24, 4.6), (0, 0.12, 0), (206, 214, 214), "Marble")
    soft(g, "box", "Слив", (0.8, 0.06, 0.8), (0, 0.28, 0), IRON, "DiamondPlate")
    soft(g, "rod", "Труба", (0, 3, -2.1), (0, 7.6, -2.1), 0.2, STEEL)
    soft(g, "rod", "Труба", (0, 7.6, -2.1), (0, 7.6, -1.1), 0.2, STEEL)
    soft(g, "cyl", "Лейка", 0.2, 1.1, (0, 7.45, -1.0), STEEL)
    for x, c in ((-0.6, RED), (0.6, BLUE)):
        soft(g, "cyl", "Кран", 0.2, 0.5, (x, 3.6, -2.1), c, SP, axis="z")
    soft(g, "rod", "Карниз", (-2.3, 7.1, 2.2), (2.3, 7.1, 2.2), 0.12, STEEL)
    for i in range(4):
        soft(g, "box", "Занавеска", (0.5, 6.0, 0.2), (-2.0 + i * 0.44, 4.0, 2.2 + (i % 2) * 0.14), (196, 214, 220), "Fabric")


def washer(g):
    g.box("Корпус", (3, 3.6, 2.8), (0, 1.8, 0), (222, 226, 228), "Metal")
    soft(g, "cyl", "Люк", 0.2, 2.0, (0, 1.7, 1.42), STEEL, "Metal", axis="z")
    soft(g, "cyl", "Стекло", 0.22, 1.5, (0, 1.7, 1.44), (60, 84, 100), "Glass", axis="z")
    soft(g, "box", "Панель", (2.7, 0.5, 0.08), (0, 3.2, 1.42), (60, 66, 74), SP)


# ================================================================ the lock
def suits(g, n=3):
    """protective suits on hooks"""
    soft(g, "box", "Рейка", (n * 2.6, 0.4, 0.3), (0, 8, -0.4), IRON, "Metal")
    soft(g, "box", "Скамья", (n * 2.6, 0.24, 1.4), (0, 1.6, 0.2), PLANK, "Wood")
    for i in range(n):
        x = -n * 1.3 + 1.3 + i * 2.6
        c = (222, 178, 44) if i % 3 != 1 else (206, 110, 40)
        soft(g, "box", "Костюм", (1.7, 2.6, 0.9), (x, 5.4, 0), c, "Fabric", shadow=True)
        for s in (-1, 1):
            soft(g, "box", "Рукав", (0.6, 2.5, 0.7), T(x + s * 1.1, 5.3, 0) * RZ(s * 7), shade(c, -0.08), "Fabric")
            soft(g, "box", "Штанина", (0.76, 2.4, 0.8), (x + s * 0.44, 3.0, 0), shade(c, -0.05), "Fabric")
        soft(g, "box", "Капюшон", (1.2, 1.3, 1.0), (x, 7.3, 0), c, "Fabric")
        soft(g, "box", "Стекло", (0.9, 0.6, 0.1), (x, 7.35, 0.52), BLACK, "Glass")
        soft(g, "cyl", "Фильтр", 0.4, 0.5, (x, 6.75, 0.6), IRON, SP, axis="z")


def spray(g, w=11):
    """an arch with nozzles that washes everybody who comes in"""
    for s in (-1, 1):
        g.box("Стойка", (0.9, 9, 1.6), (s * w / 2, 4.5, 0), (206, 172, 60), "Metal")
        for y in (2, 3.8, 5.6, 7.4):
            soft(g, "cyl", "Форсунка", 0.5, 0.4, (s * (w / 2 - 0.6), y, 0), STEEL, "Metal", axis="x")
        soft(g, "rod", "Труба", (s * (w / 2 + 0.2), 0, 1.0), (s * (w / 2 + 0.2), 9, 1.0), 0.3, BLUE)
    soft(g, "box", "Балка", (w + 0.9, 1.1, 1.6), (0, 9.4, 0), (206, 172, 60), "Metal", shadow=True)
    for i in range(4):
        soft(g, "cyl", "Форсунка", 0.4, 0.5, (-w * 0.3 + i * w * 0.2, 8.7, 0), STEEL, "Metal")
    soft(g, "box", "Решётка", (w - 1.4, 0.08, 2.4), (0, 0.05, 0), IRON, "DiamondPlate")


def detector(g):
    """a frame that finds metal, with a small lamp"""
    for s in (-1, 1):
        g.box("Стойка", (0.8, 8.4, 2.2), (s * 4, 4.2, 0), (186, 192, 194), SP)
        soft(g, "box", "Полоса", (0.84, 6, 0.3), (s * 4, 4.4, 1.0), (90, 230, 130), "Neon")
    soft(g, "box", "Перемычка", (8.8, 1.2, 2.2), (0, 9, 0), (186, 192, 194), SP, shadow=True)
    p = soft(g, "box", "Табло", (4.4, 0.8, 0.1), (0, 9, 1.14), BLACK, SP)
    p.sign("Back", [label("КОНТРОЛЬ", 0.05, 0.05, 0.9, 0.9, (120, 255, 150))], glow=1)
    p = soft(g, "box", "Табло", (4.4, 0.8, 0.1), T(0, 9, -1.14) * RY(180), BLACK, SP)
    p.sign("Back", [label("КОНТРОЛЬ", 0.05, 0.05, 0.9, 0.9, (120, 255, 150))], glow=1)


def scanner(g):
    """a belt that looks into bags"""
    g.box("Стол", (3, 2.4, 9), (0, 1.2, 0), (120, 128, 132), "Metal")
    soft(g, "box", "Лента", (2.2, 0.12, 9), (0, 2.46, 0), BLACK, "Fabric")
    g.box("Камера", (3.4, 2.8, 3.6), (0, 3.9, 0), (160, 168, 172), "Metal", solid=False)
    for z in (-1.84, 1.84):
        soft(g, "box", "Шторки", (2.1, 1.6, 0.08), (0, 3.3, z), (40, 44, 48), SP)
    soft(g, "box", "Чемодан", (1.6, 1.1, 1.9), (0, 3.06, 3.1), (110, 70, 44), "Fabric")
    monitor(g, T(1.4, 5.4, 0) * RY(90), 2, 1.2, "cam", True, (250, 180, 70))


def vault(g):
    """the round door: a ring in the wall and a leaf of two metres that stands open on its hinge. The hall is at -Z"""
    cy, r = 5.2, 7.0
    for i in range(20):
        a = i * 18
        if math.sin(math.radians(a)) * (r + 0.8) + cy < -0.6:
            continue
        soft(g, "box", "Кольцо", (2.6, 1.5, 3.2), T(0, cy, 0) * RZ(a) * T(0, r + 0.7, 0), (92, 100, 106), "Metal", shadow=True)
        for z in (-1.66, 1.66):
            soft(g, "cyl", "Болт", 0.24, 0.6, T(0, cy, 0) * RZ(a) * T(0, r + 0.8, z), YELLOW if i % 2 else IRON, "Metal", axis="z")
    for s in (-1, 1):                                                 # the corners between the ring and the hole
        soft(g, "box", "Угол", (2.8, 2.8, 1.3), (s * 6.6, 11.6, 0), (110, 116, 118), "Metal")
    leaf = g.model("Створка", T(-8.2, cy, -1.4) * RY(104) * T(7.6, 0, 0))
    leaf.cyl("Диск", 1.8, 13.4, (0, 0, 0), (118, 126, 132), "Metal", axis="z", solid=False)
    soft(leaf, "cyl", "Обод", 1.2, 14.2, (0, 0, 0), (84, 92, 98), "Metal", axis="z", shadow=True)
    for z in (-1, 1):
        soft(leaf, "cyl", "Диск", 0.3, 9.6, (0, 0, z * 1.0), (96, 104, 110), "Metal", axis="z")
        soft(leaf, "cyl", "Диск", 0.3, 4.2, (0, 0, z * 1.2), (196, 150, 46), "Metal", axis="z")
        for a in range(0, 360, 45):
            soft(leaf, "box", "Засов", (0.9, 3.0, 0.4), T(0, 0, z * 1.16) * RZ(a) * T(0, 4.6, 0), STEEL, "Metal")
        for a in (0, 60, 120):
            soft(leaf, "box", "Штурвал", (5.2, 0.4, 0.4), T(0, 0, z * 1.6) * RZ(a), IRON, "Metal")
        soft(leaf, "cyl", "Ступица", 0.7, 1.4, (0, 0, z * 1.6), IRON, "Metal", axis="z")
    for a in range(0, 360, 30):
        soft(leaf, "cyl", "Ригель", 1.0, 0.8, T(0, 0, 0) * RZ(a) * T(0, 7.0, 0), STEEL, "Metal")
    for y in (cy - 3.4, cy + 3.4):
        soft(g, "cyl", "Петля", 2.4, 1.6, (-8.2, y, -1.6), IRON, "Metal", shadow=True)
    solid(leaf, (12.4, 10, 1.8), (0, 0, 0))


__all__ = [n for n in dir() if not n.startswith("_")] + ["range_"]
