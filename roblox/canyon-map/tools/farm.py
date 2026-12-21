"""The spawn area in front of world 1 (z < 0): an open snowy lawn between high walls with six pens, pull-up bars and five glowing shops.

Players appear at z = -168 and look toward +Z: pens on both sides, the shops and the red line ahead, then the canyon.
Looking toward +Z, the player's left hand is +X and the right hand is -X.

  z -308..-120  pens, x = 56..150 on both sides, entrances open to the middle
  z -108..-90   six pull-up bars (folder Gym), three on each side of the way to the canyon
  z  -99..-14   shops of weapons, ropes and baits and leader boards on the left, two selling stalls on the right
  z  -34        red line: the end of the safe zone
  z  -12        sign over the entrance; world 1 starts at z = 0
Everything lies in CanyonMap/00_FarmSpawn, so ApplyTextures works here too (textures of worlds 1, 2 and 6).
Falling snow is made on the client: game/WinterClient.client.lua.
The stalls are Shops/WeaponShop, RopeShop, BaitShop, SellWeapons, SellPets; the shop scripts look for the part Zone in each of them.
"""
import math
import random
from xml.sax.saxutils import escape

import farm_models as F
import winter_models as W
from kit import M, PI, dk, lt
from rbx import RX, RY, RZ, T, Node, part
from terrain import (BASE_BOTTOM, EDGE_X, GRASS, LEDGE_TOP, LEDGE_X1, PATH_HALF, PLATEAU_TOP, TexRef, add_drips, box,
                     inner_face, outer_face)
from themes import WORLDS

G = 0.0                       # the lawn is level with the floor of world 1
RIM_X = 166                   # the lawn ends at the walls
RIM_Z = -308
SOUTH = -320
WALL_TOP = 44.0               # as high as the ledge of the canyon
PEN_X = (56, 150)
ROWS = ((-174, -126), (-232, -184), (-290, -242))
GATE = 26                     # width of a pen entrance
SPAWN = (0, -168)
LINE_Z = -34
RING = 15                     # radius of the light circle of a shop
STALL = 1.22                  # size of a stall
_, _, _, _, DIRT, GRASS1 = WORLDS[0]
GRASS2 = WORLDS[1][5]
SNOW = WORLDS[5][5]
PEN_COLORS = ((84, 168, 250), (255, 146, 48), (255, 208, 64), (72, 190, 92), (232, 70, 66), (176, 112, 240))
BLUE, GREEN, ORANGE = (60, 176, 255), (74, 222, 110), (255, 168, 52)
INK = (30, 26, 44)
FENCE, FENCE_L, SOIL = (112, 62, 44), (138, 80, 56), (150, 84, 52)

FULL = '<UDim2 name="Size"><XS>1</XS><XO>0</XO><YS>1</YS><YO>0</YO></UDim2>'
HEAVY = '<Font name="FontFace"><Family><url>rbxasset://fonts/families/GothamSSm.json</url></Family><Weight>900</Weight><Style>Normal</Style></Font>'


def c3(name, c):
    return '<Color3 name="%s"><R>%.4f</R><G>%.4f</G><B>%.4f</B></Color3>' % ((name,) + tuple(v / 255 for v in c))


def text_label(text, color, ink, size=FULL, pos="", stroke=4, name="Label", extra=""):
    label = Node("TextLabel", name, raw='<string name="Text">%s</string><bool name="TextScaled">true</bool><float name="BackgroundTransparency">1</float>'
                 % escape(text) + HEAVY + size + pos + c3("TextColor3", color) + extra)
    label.add(Node("UIStroke", "Ink", raw='<float name="Thickness">%g</float>' % stroke + c3("Color", ink)))
    return label


def write(p, text, color=(255, 255, 255), ink=INK, faces=("Front",), name="Text", extra=""):
    """text on faces of a board"""
    p.props["text"] = {f: (text, color, ink) for f in faces}
    for f in faces:
        gui = Node("SurfaceGui", name + (f if len(faces) > 1 else ""), raw='<token name="Face">%d</token><token name="SizingMode">1</token><float name="PixelsPerStud">40</float>'
                   '<float name="LightInfluence">0</float><float name="MaxDistance">500</float>' % {"Front": 5, "Back": 2}[f])
        gui.add(text_label(text, color, ink, extra=extra))
        p.add(gui)


def floating(p, text, color, sub, w=26, h=6.4, up=0.0):
    """name that always looks at the player"""
    p.props["float"] = (text, color, INK, w, h, sub, up)
    gui = Node("BillboardGui", "Title", raw='<UDim2 name="Size"><XS>%g</XS><XO>0</XO><YS>%g</YS><YO>0</YO></UDim2><float name="LightInfluence">0</float>'
               '<float name="MaxDistance">320</float><Vector3 name="StudsOffsetWorldSpace"><X>0</X><Y>%g</Y><Z>0</Z></Vector3>' % (w, h, up))
    gui.add(text_label(text, color, INK, '<UDim2 name="Size"><XS>1</XS><XO>0</XO><YS>0.62</YS><YO>0</YO></UDim2>', stroke=3))
    gui.add(text_label(sub, (255, 255, 255), INK, '<UDim2 name="Size"><XS>1</XS><XO>0</XO><YS>0.34</YS><YO>0</YO></UDim2>',
                       '<UDim2 name="Position"><XS>0</XS><XO>0</XO><YS>0.64</YS><YO>0</YO></UDim2>', stroke=2, name="Hint"))
    p.add(gui)


def sparkles(p, color, rate=7, height=3.0):
    """light and slow sparks over a disc (its Right side looks up)"""
    c = tuple(v / 255 for v in color)
    p.add(Node("PointLight", "Glow", raw='<float name="Brightness">1.6</float><float name="Range">22</float><bool name="Shadows">false</bool>' + c3("Color", color)))
    p.add(Node("ParticleEmitter", "Sparks", raw=(
        '<Content name="Texture"><url>rbxasset://textures/particles/sparkles_main.dds</url></Content><float name="Rate">%g</float>'
        '<float name="LightEmission">0.8</float><float name="LightInfluence">0</float><token name="EmissionDirection">0</token>'
        '<NumberRange name="Lifetime">1.6 2.8 </NumberRange><NumberRange name="Speed">%g %g </NumberRange><NumberRange name="RotSpeed">-60 60 </NumberRange>'
        '<NumberSequence name="Size">0 0.2 0 0.4 0.9 0 1 0 0 </NumberSequence><NumberSequence name="Transparency">0 0.2 0 1 1 0 </NumberSequence>'
        '<ColorSequence name="Color">0 %.4f %.4f %.4f 0 1 1 1 1 0 </ColorSequence>') % ((rate, height * 0.7, height * 1.4) + c)))


def disc(parent, name, x, y, z, radius, height, color, transparency=0.0, neon=True):
    """flat round part; Roblox cylinders lie along X"""
    p = part(parent, name, (height, radius * 2, radius * 2), T(x, y + height / 2, z) * RZ(PI / 2), color, collide=False, neon=neon,
             transparency=transparency, shape="Cylinder")
    return p


def lying(x, y, z):
    """frame of a flat board on the ground: its Front looks up, the text is read by a player who walks toward +Z"""
    return T(x, y, z) * RX(PI / 2)


# name, text under it, colors of posts, bar and details; the numbers are in game/Config.lua (Config.Bars)
BARS = (
    ("Деревянный турник", "Сила 0 – 1K · +2", (178, 112, 62), (214, 158, 96), (112, 201, 92)),
    ("Железный турник", "Сила 1K – 10K · +10", (128, 136, 156), (190, 198, 214), (240, 92, 80)),
    ("Ледяной турник", "Сила 10K – 100K · +70", (120, 196, 246), (190, 240, 255), (60, 130, 230)),
    ("Лавовый турник", "Сила 100K – 1M · +500", (82, 56, 60), (255, 130, 50), (255, 176, 60)),
    ("Кристальный турник", "Сила 1M – 10M · +3.5K", (124, 92, 200), (150, 236, 255), (255, 130, 230)),
    ("Драконий турник", "Сила от 10M · +25K", (150, 36, 50), (255, 224, 110), (255, 204, 72)),
)


class Farm:
    def __init__(self, ids=None):
        self.tex = TexRef(ids)
        self.rng = random.Random(11)
        self.root = Node("Folder", "00_FarmSpawn")
        self.ground = self.root.folder("Terrain")
        self.pens = self.root.folder("Pens")
        self.shops = self.root.folder("Shops")
        self.gym = self.root.folder("Gym")
        self.boards = self.root.folder("Leaderboards")
        self.deco = self.root.folder("Decorations")
        self.spawn = self.root.folder("Spawn")
        self.taken = [(-46, 46, -330, 0), (-150, 150, -100, -8)]      # the middle and the shop square stay open
        self.n = {}

    # ------------------------------------------------------------ helpers
    def solid(self, parent, x0, x1, y0, y1, z0, z1, name="Collider"):
        """one invisible box instead of the collision of many small parts"""
        p = box(parent, name, x0, x1, y0, y1, z0, z1, (255, 255, 255))
        p.props["transparency"] = 1.0
        return p

    def put(self, name, fn, x, z, yaw=0.0, k=1.0, y=G, size=None, solid=None):
        """size: (w, d) kept free around the model; solid: (w, h, d) of its collider"""
        self.n[name] = self.n.get(name, 0) + 1
        m = M(self.deco, "%s%02d" % (name, self.n[name]), T(x, y, z) * RY(yaw), k)
        fn(m)
        if size:
            self.taken.append((x - size[0] / 2, x + size[0] / 2, z - size[1] / 2, z + size[1] / 2))
        if solid:
            w, h, d = solid
            self.solid(m.node, x - w / 2, x + w / 2, y, y + h, z - d / 2, z + d / 2)
        return m

    def free(self, x, z, r):
        return not any(x0 - r < x < x1 + r and z0 - r < z < z1 + r for x0, x1, z0, z1 in self.taken)

    # ------------------------------------------------------------ ground and walls
    def build_ground(self):
        for name, x0, x1, z0, z1 in (("Lawn", -RIM_X, RIM_X, RIM_Z, -8), ("LawnEntrance", -PATH_HALF, PATH_HALF, -8, 0)):
            p = box(self.ground, name, x0, x1, G - 8, G, z0, z1, SNOW[0])
            self.tex.put(p, "Top", "w06_grasstop")
        box(self.ground, "Bedrock", -EDGE_X, EDGE_X, BASE_BOTTOM, G - 8, SOUTH, -8, DIRT[1])
        cap = WALL_TOP - GRASS
        for name, x0, x1, z0, z1, faces in (("WallL", RIM_X, EDGE_X, SOUTH, -8, ("Left", "Right", "Front")), ("WallR", -EDGE_X, -RIM_X, SOUTH, -8, ("Left", "Right", "Front")),
                                            ("WallS", -RIM_X, RIM_X, SOUTH, RIM_Z, ("Front", "Back"))):
            d = box(self.ground, name + "Dirt", x0, x1, G - 8, cap, z0, z1, DIRT[0])
            g = box(self.ground, name + "Snow", x0, x1, cap, WALL_TOP, z0, z1, SNOW[0])
            self.tex.put(g, "Top", "w06_grasstop")
            for f in faces:
                self.tex.put(g, f, "w06_grassside")
                self.tex.put(d, f, "w01_dirt")
        for s in (-1, 1):
            self.fringe("z", s * RIM_X, s, RIM_Z, -8)
        self.fringe("x", RIM_Z, -1, -RIM_X, RIM_X)

    def fringe(self, axis, face, out, a0, a1):
        """1-stud band of snow and its drips over a wall"""
        lo, hi = (face - 1, face) if out > 0 else (face, face + 1)
        y0, y1 = WALL_TOP - GRASS, WALL_TOP
        if axis == "z":
            p = box(self.ground, "SnowBand", lo, hi, y0, y1, a0, a1, SNOW[0])
            f = "Left" if out > 0 else "Right"
        else:
            p = box(self.ground, "SnowBand", a0, a1, y0, y1, lo, hi, SNOW[0])
            f = "Front" if out > 0 else "Back"
        self.tex.put(p, f, "w06_grassside")
        self.tex.put(p, "Top", "w06_grasstop")
        add_drips(self.ground, self.tex, "w06_grassside", self.rng, axis, face, out, a0, a1, y0, SNOW[0])

    # ------------------------------------------------------------ pens
    def fence(self, m, a, b, accent, ends=(True, True)):
        """a, b: (x, z) ends along one axis: a strip of soil, posts, two rails, one collider"""
        (x0, z0), (x1, z1) = a, b
        along_x = abs(x1 - x0) > abs(z1 - z0)
        length = abs(x1 - x0) + abs(z1 - z0)
        n = max(1, round(length / 12))
        dx, dz = (x1 - x0) / n, (z1 - z0) / n
        for i in range(n + 1):
            if (i == 0 and not ends[0]) or (i == n and not ends[1]):
                continue
            x, z = x0 + dx * i, z0 + dz * i
            m.b((1.7, 5.4, 1.7), (x, 2.7, z), FENCE, name="Post", plain=True)
            m.b((2.2, 0.6, 2.2), (x, 5.6, z), accent, name="PostCap", plain=True)
            m.b((1.8, 0.5, 1.8), (x, 6.1, z), W.SNOW, name="Snow", plain=True)
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        m.b((length, 0.3, 0.9) if along_x else (0.9, 0.3, length), (cx, 4.8, cz), W.SNOW, name="Snow", plain=True)
        for y, c in ((2.0, FENCE_L), (4.2, FENCE_L)):
            m.b((length, 0.9, 0.7) if along_x else (0.7, 0.9, length), (cx, y, cz), c, name="Rail", plain=True)
        t = 0.85
        self.solid(m.node, min(x0, x1) - t, max(x0, x1) + t, G, G + 5.8, min(z0, z1) - t, max(z0, z1) + t, "FenceCollider")

    def build_pens(self):
        number = 0
        for z0, z1 in ROWS:
            for s in (1, -1):
                number += 1
                accent = PEN_COLORS[number - 1]
                near, far = s * PEN_X[0], s * PEN_X[1]
                mid = (z0 + z1) / 2
                xa, xb = sorted((near, far))
                m = M(self.pens, "Pen%d" % number, T(0, G, 0))
                floor = box(m.node, "Floor", xa, xb, G - 1, G + 0.1, z0, z1, GRASS2[0])
                self.tex.put(floor, "Top", "w02_grasstop")
                # strip of soil under the fence
                for x0, x1, a, b in ((xa - 1.5, xb + 1.5, z0 - 1.5, z0 + 1.5), (xa - 1.5, xb + 1.5, z1 - 1.5, z1 + 1.5),
                                     (far - 1.5, far + 1.5, z0 + 1.5, z1 - 1.5), (near - 1.5, near + 1.5, z0 + 1.5, mid - GATE / 2 + 1.5),
                                     (near - 1.5, near + 1.5, mid + GATE / 2 - 1.5, z1 - 1.5)):
                    q = box(m.node, "Soil", x0, x1, G - 1, G + 0.3, a, b, SOIL)
                    q.props["studs"] = {"Top": "Studs"}
                area = self.solid(m.node, xa + 6, xb - 6, G + 0.1, G + 8.1, z0 + 6, z1 - 6, "Area")
                area.props["collide"] = False
                self.fence(m, (far, z0), (far, z1), accent)
                self.fence(m, (near, z0), (far, z0), accent, (True, False))
                self.fence(m, (near, z1), (far, z1), accent, (True, False))
                self.fence(m, (near, z0), (near, mid - GATE / 2), accent, (False, False))
                self.fence(m, (near, mid + GATE / 2), (near, z1), accent, (False, False))
                # entrance: two tall posts with lanterns, the number on a board beside it
                for d in (-1, 1):
                    z = mid + d * GATE / 2
                    m.b((2.4, 8, 2.4), (near, 4, z), FENCE, name="GatePost", plain=True)
                    m.b((3, 0.7, 3), (near, 8.3, z), accent, name="GatePost", plain=True)
                    m.b((1.7, 1.7, 1.7), (near, 9.5, z), lt(accent, 0.35), neon=True, name="GateLight")
                    m.b((2.2, 0.5, 2.2), (near, 10.5, z), INK, name="GatePost", plain=True)
                    m.b((1.8, 0.6, 1.8), (near, 11, z), W.SNOW, name="Snow", plain=True)
                    self.solid(m.node, near - 1.2, near + 1.2, G, G + 8, z - 1.2, z + 1.2, "PostCollider")
                    board = M(m.node, "Sign", T(near - s * 1.6, G + 5.6, z) * RY(s * PI / 2))
                    if d == -1:
                        board.b((9.4, 3.4, 0.5), (0, 0, 0), INK, name="Frame", plain=True)
                        write(board.b((8.8, 2.8, 0.8), (0, 0, 0), accent, name="Board", plain=True), "ЗАГОН %d" % number)
                self.taken.append((xa - 3, xb + 3, z0 - 3, z1 + 3))

    # ------------------------------------------------------------ shops
    def stall(self, name, x, z, yaw, color, title, hint, goods, emblem):
        """market stall in a circle of light; front to -Z"""
        node = self.shops.model(name)
        ring = disc(node, "RingLight", x, G, z, RING - 0.5, 0.16, lt(color, 0.35), 0.55)
        disc(node, "Haze", x, G, z, RING + 0.7, 0.8, lt(color, 0.35), 0.8)
        n = 32
        for i in range(n):                                        # bright edge of the circle
            a = 2 * PI * i / n
            part(node, "Ring", (2 * RING * math.tan(PI / n) + 0.1, 0.3, 0.8), T(x + math.sin(a) * RING, G + 0.15, z + math.cos(a) * RING) * RY(a),
                 lt(color, 0.3), collide=False, neon=True)
        sparkles(ring, color, 12)
        m = M(node, "Stall", T(x, G, z) * RY(yaw), STALL)
        wood, wood_d, wood_l = F.WOOD, F.WOOD_D, F.WOOD_L
        m.b((17, 0.9, 9), (0, 0.45, 1), wood_d)
        m.b((16, 0.3, 7.8), (0, 0.95, 1), wood_l)
        # counter
        m.b((15.4, 3, 2.6), (0, 2.5, -2.2), wood)
        for i in range(5):
            m.b((2.5, 2.4, 0.4), (-6 + i * 3, 2.5, -3.6), wood_l if i % 2 else lt(wood, 0.12), plain=True)
        m.b((16.4, 0.7, 3.8), (0, 4.35, -2.3), wood_d)
        m.b((16, 0.3, 3.4), (0, 4.8, -2.3), wood_l, plain=True)
        # posts and back wall
        for sx in (-1, 1):
            m.b((1, 11.5, 1), (sx * 7.6, 5.8, -3.4), wood_d)
            m.b((1, 14, 1), (sx * 7.6, 7, 4.6), wood_d)
        m.b((14.4, 8, 0.6), (0, 5, 4.7), dk(color, 0.45), plain=True)
        for y in (6.2, 9.4):
            m.b((14.4, 0.5, 2), (0, y, 3.6), wood, plain=True)
        # striped awning: seven stripes going down to the front, each with a hanging tail
        n = 7
        w = 19 / n
        slope = math.atan2(3.2, 11)
        for i in range(n):
            c = color if i % 2 == 0 else (250, 250, 252)
            sx = -19 / 2 + w * (i + 0.5)
            m.b((w, 0.7, 12.2), (sx, 12.9, 0.1), c, rot=RX(-slope), plain=True, name="Awning")
            m.b((w, 1.9, 0.6), (sx, 10.3, -5.75), c, plain=True, name="Awning")
            m.b((w * 0.6, 0.8, 0.6), (sx, 9.0, -5.75), c, plain=True, name="Awning")
        m.b((19.4, 0.8, 1), (0, 14.7, 5.8), wood_d, plain=True)
        # snow on the roof, lying in uneven steps
        for i, d in enumerate((5.4, 3.6, 6.4, 4.4, 5.6, 3.2, 5.0)):
            t = 5.9 - d / 2
            m.b((w + 0.04, 0.7, d), (-19 / 2 + w * (i + 0.5), 12.9 + 0.6 + t * math.tan(slope), 0.1 + t), W.SNOW, rot=RX(-slope), plain=True, name="Snow")
        # string of lights
        for i in range(8):
            m.b((0.7, 0.7, 0.7), (-8.4 + i * 2.4, 8.2 - 0.35 * (i % 2), -5.7), W.BULBS[i % 5], neon=True)
        goods(m)
        em = M(node, "Emblem", T(x, G + 23, z) * RY(yaw), STALL)
        emblem(em)
        zone = self.solid(node, x - 1, x + 1, G + 3, G + 5, z - 1, z + 1, "Zone")
        zone.props["collide"] = False
        zone.add(Node("ProximityPrompt", "Open", raw='<string name="ActionText">Открыть</string><string name="ObjectText">%s</string>'
                      '<float name="MaxActivationDistance">14</float><bool name="RequiresLineOfSight">false</bool><float name="HoldDuration">0</float>' % escape(title.capitalize())))
        floating(zone, title, lt(color, 0.3), hint, w=30, h=7.4, up=28)
        cx, cz = math.sin(yaw), math.cos(yaw)
        for lx, lz, sx, sy, sz in ((0, -0.4 * STALL, 17 * STALL, 5 * STALL, 7 * STALL), (0, 4.7 * STALL, 16 * STALL, 12 * STALL, 1.4 * STALL)):       # counter with the platform, back wall
            p = part(node, "Collider", (sx, sy, sz), T(x + cx * lz + cz * lx, G + sy / 2, z + cz * lz - cx * lx) * RY(yaw), (255, 255, 255), transparency=1.0)
        self.taken.append((x - RING - 2, x + RING + 2, z - RING - 2, z + RING + 2))

    @staticmethod
    def weapon(m, w, x, y, z, k, rot):
        """a real weapon model as goods or emblem"""
        from rbx import CF
        k *= m.k
        base = T(x * m.k, y * m.k, z * m.k) * rot
        for q in w.parts:
            if min(sorted(q["size"])[1:]) * k < 0.24:
                continue                                          # tiny details are not seen from a distance
            px, py, pz = (v * k for v in q["pos"])
            cf = m.cf * base * T(px, py, pz) * CF((0, 0, 0), q["rot"])
            cls = {"Wedge": True}.get(q["shape"], False)
            part(m.node, "Goods", tuple(max(0.06, v * k) for v in q["size"]), cf, q["color"], wedge=cls, collide=False,
                 shape="Cylinder" if q["shape"] == "Cylinder" else None)

    def coin(self, m, x, y, z, r, rot=None, thick=0.6):
        for c, k, t in (((214, 146, 40), 1.0, thick), ((255, 206, 72), 0.8, thick * 1.35)):
            for i in range(4):
                m.b((r * 2 * k, r * 0.828 * k, t), (x, y, z), c, rot=RZ(i * PI / 4) if rot is None else rot * RZ(i * PI / 4), plain=True)

    def build_shops(self):
        import gear
        import weapons
        shop = weapons.shop()
        knives = {w.name: w for w in shop}
        names = [w.name for w in shop if w.tilt]                 # the blades; guns lie flat
        guns = [w for w in shop if not w.tilt]
        ropes, baits = gear.ropes(), gear.baits()
        side = RY(-PI / 2)                                       # flat side of a blade to the player

        def knife_goods(m):
            for i, n in enumerate(names[:4]):
                self.weapon(m, knives[n], -5.2 + i * 3.45, 6.4, 2.9, 1.25, side)
            m.b((3.4, 1.4, 2.2), (-5, 5.6, -2.2), (92, 104, 132), plain=True)       # whetstone and an anvil block
            m.b((1.6, 0.5, 1.6), (-5, 6.5, -2.2), (164, 176, 200), plain=True)
            self.weapon(m, guns[2], 2.2, 5.6, -2.6, 1.7, side)                        # the shotgun lies on the counter

        def knife_emblem(m):
            self.weapon(m, knives[names[2]], 1.5, -1.6, 0, 2.3, RZ(0.62) * side)
            self.weapon(m, guns[2], -0.4, -1.4, -0.9, 1.7, RZ(0.5) * side)

        def rope_goods(m):
            for i, w in enumerate(ropes[1:5]):
                self.weapon(m, w, -5.2 + i * 3.45, 6.6, 2.9, 1.35, side)
            for x, w in ((-4.6, ropes[2]), (4.6, ropes[6])):                          # two drums of rope
                a, b = w.parts[0]["color"], w.parts[1]["color"]
                for y in (5.2, 7.0):
                    m.b((2.6, 0.3, 2.6), (x, y, -2.3), F.WOOD_L, plain=True)
                for k in range(5):
                    m.b((1.9, 0.3, 1.9), (x, 5.5 + k * 0.3, -2.3), a if k % 2 else b, rot=RY(0.1 * (k % 2)), plain=True)

        def bait_goods(m):
            for i, w in enumerate((baits[7], baits[6], baits[9], baits[3])):
                self.weapon(m, w, -5.1 + i * 3.4, 6.55 if i % 2 else 6.5, 3.0, 1.35, side)
            for x, c, w in ((-4.9, (232, 70, 66), baits[1]), (0, BLUE, baits[4]), (4.9, GREEN, baits[2])):       # crates of food
                m.b((3.6, 0.9, 2.4), (x, 5.4, -2.3), c, plain=True)
                self.weapon(m, w, x, 5.8, -2.5, 1.15, side)

        def coins_goods(m):
            for x, h in ((-5.6, 3), (-3.8, 5), (4.2, 4), (5.9, 2)):
                for i in range(h):
                    p = disc(m.node, "Coin", 0, 0, 0, 0.85 * m.k, 0.36 * m.k, (255, 206, 72) if i % 2 else (232, 166, 48), neon=False)
                    p.props["cf"] = m.cf * T(x * m.k, (5.15 + i * 0.36) * m.k, -2.2 * m.k) * RZ(PI / 2)
            # scales
            m.b((0.5, 3.4, 0.5), (0.2, 6.6, -2.2), F.WOOD_D, plain=True)
            m.b((4.4, 0.4, 0.4), (0.2, 8.2, -2.2), (232, 166, 48), rot=RZ(0.12), plain=True)
            for sx, y in ((-1.9, 6.5), (2.3, 7.0)):
                m.b((1.7, 0.35, 1.7), (sx, y, -2.2), (255, 206, 72), plain=True)
                m.b((0.12, 1.4, 0.12), (sx, y + 0.8, -2.2), INK, plain=True)
            for i, n in enumerate(names[:3]):
                self.weapon(m, knives[n], -4.4 + i * 4.4, 6.4, 2.9, 1.25, side)

        def coin_emblem(m):
            self.coin(m, 0, 0.6, 0, 3.6, thick=1.0)
            for a in (0, PI / 4):
                m.b((2.6, 2.6, 1.5 + a * 0.1), (0, 0.6, 0), (255, 240, 170) if a else (246, 176, 44), rot=RZ(a), plain=True)

        def paw(m, x, y, z, k, color):
            m.b((3.4 * k, 2.6 * k, 1.1 * k), (x, y - 0.9 * k, z), color, plain=True)
            m.b((2.4 * k, 3.4 * k, 1.0 * k), (x, y - 0.8 * k, z), color, plain=True)
            for dx, dy in ((-2.3, 0.9), (-0.85, 2.0), (0.85, 2.0), (2.3, 0.9)):
                m.b((1.25 * k, 1.6 * k, 1.1 * k), (x + dx * k, y + dy * k, z), color, plain=True)

        def pets_goods(m):
            for i, (c, x) in enumerate(((BLUE, -5), ((255, 120, 170), 0), (GREEN, 5))):          # pillows, a bowl and a ball
                m.b((3.6, 0.9, 1.7), (x, 6.9, 3.4), c, plain=True)
                m.b((2.8, 0.4, 1.3), (x, 7.4, 3.4), lt(c, 0.4), plain=True)
            m.b((3, 0.9, 2.4), (-4.6, 5.4, -2.3), RED_BOWL, plain=True)
            m.b((2.3, 0.3, 1.8), (-4.6, 5.9, -2.3), (150, 96, 56), plain=True)
            for i in range(3):
                m.b((1.7, 1.7, 1.7), (4.6, 5.8, -2.3), (255, 208, 64) if i else (232, 70, 66), rot=RY(i * PI / 6) * RX(i * PI / 5), plain=True)
            paw(m, 0, 11.0, 4.2, 0.55, lt(ORANGE, 0.45))

        RED_BOWL = (232, 70, 66)
        self.stall("WeaponShop", 64, -58, 0.22, BLUE, "МАГАЗИН ОРУЖИЯ", "Ножи, дробовик и не только", knife_goods, knife_emblem)
        self.stall("RopeShop", 102, -68, 0.36, (240, 92, 96), "МАГАЗИН ТРОСОВ", "Чем крепче, тем легче ловить", rope_goods,
                   lambda m: self.weapon(m, ropes[9], 0, -1.9, 0, 2.3, side))
        self.stall("BaitShop", 139, -84, 0.52, (176, 104, 240), "МАГАЗИН ПРИМАНОК", "Редкие питомцы любят вкусное", bait_goods,
                   lambda m: self.weapon(m, baits[7], 0, -2.2, 0, 2.5, side))
        self.stall("SellWeapons", -64, -58, -0.22, GREEN, "ПРОДАТЬ ОРУЖИЕ", "Оружие в деньги", coins_goods, coin_emblem)
        self.stall("SellPets", -108, -68, -0.36, ORANGE, "ПРОДАТЬ ПИТОМЦЕВ", "Питомцы в деньги", pets_goods,
                   lambda m: paw(m, 0, 0.6, 0, 1.35, (255, 214, 158)))

    # ------------------------------------------------------------ pull-up bars
    def build_gym(self):
        """Bar1..Bar3 on the left, Bar4..Bar6 on the right, easier ones closer to the way; the part Spot is where the player hangs"""
        for i, (name, sub, post, bar, trim) in enumerate(BARS):
            s = 1 if i < 3 else -1
            x, z = s * (20 + (i % 3) * 15.5), -102 + (i % 3) * 3
            node = self.gym.model("Bar%d" % (i + 1))
            disc(node, "Pad", x, G, z, 5.6, 0.16, lt(trim, 0.2), 0.35)
            disc(node, "PadInside", x, G, z, 5.05, 0.24, dk(trim, 0.45), neon=False)
            m = M(node, "Frame", T(x, G, z))
            for sx in (-1, 1):
                m.b((2.4, 0.7, 3.4), (sx * 3.7, 0.4, 0), dk(post, 0.35))
                m.b((1.0, 9.4, 1.0), (sx * 3.7, 5.0, 0), post, plain=True)
                for y in (1.6, 6.2):
                    m.b((1.3, 0.5, 1.3), (sx * 3.7, y, 0), trim, plain=True)
                m.b((0.6, 3.6, 0.6), (sx * 3.7, 1.9, 1.1), dk(post, 0.2), rot=RX(-0.5), plain=True)
                m.b((1.5, 1.0, 1.5), (sx * 3.7, 9.6, 0), trim, plain=True)
            m.b((7.4, 0.55, 0.55), (0, 8.7, 0), bar, neon=i >= 2, plain=True)
            for sx in (-1, 1):                                                       # soft grips
                m.b((1.3, 0.72, 0.72), (sx * 1.5, 8.7, 0), trim, plain=True)
            m.b((6.4, 0.5, 0.6), (0, 10.0, 0), dk(post, 0.2), plain=True)
            if i == 0:
                for sx in (-1, 1):
                    m.b((1.9, 0.5, 1.9), (sx * 3.7, 10.3, 0), W.SNOW, plain=True, name="Snow")
            elif i == 1:                                                             # round weights of a barbell
                for sx in (-1, 1):
                    m.b((0.5, 2.6, 2.6), (sx * 4.7, 8.7, 0), (58, 62, 80), plain=True)
                    m.b((0.7, 1.6, 1.6), (sx * 4.8, 8.7, 0), trim, plain=True)
            elif i == 2:
                for k in range(6):
                    m.b((0.5, 0.8 + 0.5 * (k % 2), 0.5), (-2.6 + k * 1.04, 9.5 - 0.25 * (k % 2), 0), W.ICE_L, plain=True, name="Icicle")
            elif i == 3:
                for sx in (-1, 1):
                    for w, y, c in ((1.3, 10.5, (255, 104, 40)), (0.9, 11.3, (255, 160, 50)), (0.5, 12.0, (255, 226, 110))):
                        m.b((w, 0.9, w), (sx * 3.7, y, 0), c, rot=RY(PI / 4), neon=True)
            elif i == 4:
                for sx in (-1, 1):
                    for dx, h, a in ((0, 2.6, 0), (0.7, 1.7, -0.35), (-0.7, 1.5, 0.35)):
                        m.b((0.7, h, 0.7), (sx * 3.7 + dx, 9.9 + h / 2, 0), (190, 120, 255) if dx else (120, 236, 255), rot=RZ(a) * RY(PI / 4), neon=True)
            else:                                                                    # dragon head over the bar
                m.b((2.6, 1.7, 2.2), (0, 11.0, -0.2), (232, 60, 56), plain=True)
                m.b((1.8, 0.8, 1.2), (0, 10.7, -1.6), (232, 60, 56), plain=True)
                for sx in (-1, 1):
                    m.b((0.5, 0.6, 0.2), (sx * 0.7, 11.3, -1.35), (255, 244, 150), neon=True)
                    m.b((0.45, 1.6, 0.45), (sx * 0.9, 12.3, 0.4), trim, rot=RX(0.5), plain=True)
                    m.b((3.0, 0.3, 1.6), (sx * 2.6, 11.2, 0.4), (255, 160, 60), rot=RZ(sx * 0.35), plain=True)
            for sx in (-1, 1):
                self.solid(node, x + sx * 3.7 - 0.6, x + sx * 3.7 + 0.6, G, G + 10, z - 0.6, z + 0.6)
            spot = self.solid(node, x - 0.5, x + 0.5, G + 4.4, G + 6.4, z - 0.5, z + 0.5, "Spot")
            spot.props["collide"] = False
            spot.add(Node("ProximityPrompt", "Train", raw='<string name="ActionText">Тренироваться</string><string name="ObjectText">%s</string>'
                          '<float name="MaxActivationDistance">9</float><bool name="RequiresLineOfSight">false</bool><float name="HoldDuration">0</float>' % escape(name)))
            floating(spot, name.split()[0].upper(), lt(trim, 0.35), sub, w=12.5, h=4.4, up=8.6)

    # ------------------------------------------------------------ leader boards, red line, sign over the entrance
    def build_boards(self):
        for i, (name, title, color) in enumerate((("Money", "ТОП: ДЕНЬГИ", (64, 200, 104)), ("Coins", "ТОП: МОНЕТЫ", (255, 184, 48)), ("Strength", "ТОП: СИЛА", (240, 92, 80)))):
            x = 105 + i * 20.5
            m = M(self.boards, name, T(x, G, -30 - i * 3.5) * RY(0.18 + i * 0.05))
            m.b((18, 1.2, 4), (0, 0.6, 0), F.STONE_D)
            for s in (-1, 1):
                m.b((1.4, 25, 1.4), (s * 8.4, 12.5, 0.3), dk(color, 0.25), plain=True)
                m.b((1.9, 1.9, 1.9), (s * 8.4, 25.6, 0.3), lt(color, 0.4), neon=True)
            m.b((17, 18.6, 0.9), (0, 11, 0.2), dk(color, 0.12), plain=True)
            body = m.b((15.4, 17, 0.7), (0, 11, -0.2), (26, 28, 44), name="Rows", plain=True)
            write(body, "\n".join("%d.  —" % (k + 1) for k in range(8)), ink=(12, 12, 20), name="List", extra='<token name="TextXAlignment">0</token>')
            m.b((18.6, 4.6, 1.8), (0, 22.4, 0), dk(color, 0.3), plain=True)
            write(m.b((17.6, 3.7, 2.2), (0, 22.4, 0), color, name="Title", plain=True), title)
            for q, (sx, w, h) in enumerate(((-4.6, 7.6, 1.2), (2.2, 6, 0.9), (6.4, 3.2, 1.3))):
                m.b((w, h, 2.3), (sx, 24.7 + h / 2, 0), W.SNOW, plain=True, name="Snow")
            self.solid(m.node, x - 8.4, x + 8.4, G, G + 24, -31.5 - i * 3.5, -28.5 - i * 3.5)

    def shield(self, x, z):
        m = M(self.deco, "Shield%s" % ("L" if x > 0 else "R"), lying(x, G, z))
        for k, y, c, half in ((1.0, 0.10, (255, 255, 255), 3.4), (0.76, 0.16, BLUE, 3.4), (0.5, 0.22, lt(BLUE, 0.5), 3.4)):
            w = half * 2 * k
            m.b((w, w * 0.62, y * 2), (0, w * 0.22, 0), c, plain=True)
            r = w * 0.7071
            m.b((r, r, y * 2 - 0.02), (0, -w * 0.09, 0), c, rot=RZ(PI / 4), plain=True)

    def build_line(self):
        a = 92
        p = box(self.deco, "SafeLine", -a, a, G, G + 0.24, LINE_Z - 0.7, LINE_Z + 0.7, (255, 56, 56), collide=False)
        p.props["material"] = "Neon"
        p = box(self.deco, "SafeLineLight", -a, a, G, G + 0.12, LINE_Z - 2.2, LINE_Z + 2.2, (255, 120, 110), collide=False)
        p.props["material"], p.props["transparency"] = "Neon", 0.6
        board = part(self.deco, "SafeText", (58, 8, 0.3), lying(0, G + 0.2, -47), (112, 206, 72), collide=False, transparency=1.0)
        write(board, "БЕЗОПАСНАЯ ЗОНА", (70, 156, 255), (20, 44, 104))
        for s in (-1, 1):
            self.shield(s * 34.5, -47)

    def build_sign(self):
        """board that hangs between the two canyon walls"""
        m = M(self.deco, "EntranceSign", T(0, G, -13))
        for y in (31, 39):
            m.b((88, 2, 2), (0, y, 0.4), FENCE)
        for x in (-34, 34):
            m.b((2.4, 12, 2.6), (x, 35, 0.4), dk(FENCE, 0.2))
        m.b((56, 17, 2), (0, 35, 0), dk(FENCE, 0.25))
        m.b((53, 14, 2.6), (0, 35, 0), SOIL)
        for x in (-25, 25):
            for y in (29.5, 40.5):
                m.b((1.4, 1.4, 3), (x, y, 0), (255, 206, 72), plain=True)
        write(m.b((49, 7, 3), (0, 37.4, 0), SOIL, name="Title", plain=True), "СОЛНЕЧНЫЙ ЛУГ", (255, 226, 92))
        write(m.b((49, 3.8, 3), (0, 31, 0), SOIL, name="Sub", plain=True), "МИР 1 · ВХОД В КАНЬОН", (255, 255, 255))
        for i in range(12):
            m.b((4.7, 1.5 + 0.5 * (i % 3), 3), (-25.8 + i * 4.7, 44.1, 0), W.SNOW, plain=True, name="Snow")
        for i in range(17):
            h = (2.4, 1.4, 3.2, 1.8)[i % 4]
            m.b((0.9, h, 0.9), (-26 + i * 3.25, 26.5 - h / 2, 0), W.ICE_L, plain=True, name="Icicle")
            m.b((0.5, 0.9, 0.5), (-26 + i * 3.25, 26.5 - h - 0.4, 0), W.ICE, plain=True, name="Icicle")
        W.light_string(M(m.node, "Lights", T(0, G + 29, -14.8)), 82, 1.5)

    # ------------------------------------------------------------ spawn and decorations
    def build_deco(self):
        r = self.rng
        self.build_line()
        self.build_sign()
        x, z = SPAWN
        ring = disc(self.spawn, "Ring", x, G, z, 11, 0.14, (214, 242, 255))
        disc(self.spawn, "RingInside", x, G, z, 10, 0.2, (126, 206, 255), neon=False)
        disc(self.spawn, "RingMiddle", x, G, z, 7.4, 0.28, (255, 214, 84), neon=False)
        sparkles(ring, (190, 230, 255), 8)
        part(self.spawn, "SpawnLocation", (9, 0.6, 9), T(x, G + 0.2, z) * RY(PI), (255, 250, 232), cls="SpawnLocation", studs={"Top": "Studs"})
        glow = lambda m, c, k: m.node.children[0].add(Node("PointLight", "Glow", raw='<float name="Brightness">1.5</float><float name="Range">%d</float>' % k + c3("Color", c)))
        # the big tree and the snowman on both sides of the canyon entrance
        m = self.put("ChristmasTree", W.christmas_tree, 58, -22.4, 0.0, 1.0, size=(24, 24), solid=(9, 24, 9))
        glow(m, (255, 214, 130), 40)
        self.put("SnowmanBig", W.snowman, -58, -21, 0.12, 1.75, size=(20, 16), solid=(11, 22, 11))
        self.put("Gifts", W.gifts, -79, -23, -0.4, 1.25, size=(9, 9), solid=(7, 3, 6))
        # frozen pond by the wall, a sleigh with a small camp; both on the right
        self.put("Rink", W.rink, -143, -52, PI / 2, 0.82, size=(27, 45))
        self.put("Sleigh", W.sleigh, -92, -103, -0.9, 1.25, size=(20, 20), solid=(10, 6, 11))
        self.put("Snowman", W.snowman, -122, -104, -0.35, 0.8, size=(12, 12), solid=(5, 11, 5))
        self.put("Snowman", W.snowman, 80, -106, 0.5, 0.7, size=(10, 10), solid=(4, 9, 4))
        self.put("Gifts", W.gifts, -108, -112, 0.8, 1.0, size=(9, 9), solid=(7, 3, 6))
        for s in (-1, 1):
            m = self.put("IceCrystals", W.ice_crystals, s * 158, -20, 0.3 * s, 1.2, size=(12, 12), solid=(6, 8, 6))
            glow(m, (130, 214, 255), 22)
            for z in (-118, -180, -237):                          # lamps along the middle of the lawn
                m = self.put("Lamp", W.lamp, s * 50, z, 0, 1.0, size=(5, 5), solid=(2.6, 12, 2.6))
                glow(m, F.GLOW, 26)
            for z in (-208, -266, -296):
                self.put("CandyCane", W.candy_cane, s * 50, z, PI if s > 0 else 0, 1.0, size=(6, 6), solid=(1.6, 9, 1.6))
            self.put("CandyCane", W.candy_cane, s * 86, -46, 0 if s > 0 else PI, 1.15, size=(6, 6), solid=(1.8, 10, 1.8))
            self.put("Fir", W.fir, s * 156, -108, 0.2, 1.0, size=(14, 14), solid=(3, 9, 3))
            if s < 0:
                self.put("Fir", W.fir, -157, -88, 0.5, 0.85, size=(12, 12), solid=(3, 9, 3))
            for z in (-298, -240, -180):
                self.put("FirSmall", W.fir, s * 158, z, 0.4, 0.7, size=(10, 10), solid=(2, 6, 2))
            for z in (-272, -210, -150, -54):
                self.put("Drift", W.drift, s * 159.5, z, PI / 2, r.uniform(0.95, 1.2), size=(9, 13))
        for x in (-120, -84, -36, 0, 36, 84, 120):
            self.put("Drift", W.drift, x, -303, 0, r.uniform(0.9, 1.15), size=(13, 9))
        for x in (-20, 20):
            self.put("Fir", W.fir, x, -297, 0.3, 1.0, size=(14, 14), solid=(3, 9, 3))
        # trees and stones on top of the walls
        small = (("SnowRocks", W.snow_rocks), ("SnowBush", W.snow_bush))
        k = 0
        for s in (-1, 1):
            for i in range(14):
                z = -306 + i * 21.6 + r.uniform(-2, 2)
                name, fn = ("FirTop", W.fir) if i % 3 != 2 else small[k % 2]
                k += i % 3 == 2
                self.put(name, fn, s * 171.6, z, r.uniform(0, 6), r.uniform(0.62, 0.78) * (1.0 if fn is W.fir else 1.4), WALL_TOP)
        for i in range(15):
            name, fn = ("FirTop", W.fir) if i % 3 != 1 else small[i % 2]
            self.put(name, fn, -154 + i * 22 + r.uniform(-2, 2), -314, r.uniform(0, 6), r.uniform(0.62, 0.78) * (1.0 if fn is W.fir else 1.4), WALL_TOP)
        # small heaps of snow, the middle stays empty
        placed = tries = 0
        while placed < 46 and tries < 6000:
            tries += 1
            x, z = r.uniform(-160, 160), r.uniform(-304, -14)
            if self.free(x, z, 3.2):
                placed += 1
                self.put("Mound", W.mound, x, z, r.uniform(0, 6), r.uniform(0.8, 1.5), size=(6, 6))

    def build(self):
        self.build_ground()
        self.build_pens()
        self.build_shops()
        self.build_gym()
        self.build_boards()
        self.build_deco()
        return self.root


def canyon_entrance(tex, rng):
    """New start wall of the strip: same earth and grass, but open between the first walls, with the ledges cut like in the
    worlds. It replaces the closed Start* parts of CanyonMap/StripCaps."""
    out = Node("Folder", "StripCaps")
    t = "w01_"
    for s in (-1, 1):
        def X(a, b):
            return (a, b) if s > 0 else (-b, -a)
        for name, a, b, top in (("Ledge", PATH_HALF, LEDGE_X1, LEDGE_TOP), ("Plateau", LEDGE_X1, EDGE_X, PLATEAU_TOP)):
            x0, x1 = X(a, b)
            d = box(out, "Start%sDirt" % name, x0, x1, BASE_BOTTOM, top - GRASS, -8, 0, DIRT[0])
            g = box(out, "Start%sGrass" % name, x0, x1, top - GRASS, top, -8, 0, SNOW[0])
            for f in ("Front", inner_face(s)) + ((outer_face(s),) if name == "Plateau" else ()):
                tex.put(d, f, t + "dirt")
                tex.put(g, f, "w06_grassside")
            tex.put(g, "Top", "w06_grasstop")
            p = box(out, "StartGrassBand", x0, x1, top - GRASS, top, -9, -8, SNOW[0])
            tex.put(p, "Front", "w06_grassside")
            tex.put(p, "Top", "w06_grasstop")
            add_drips(out, tex, "w06_grassside", rng, "x", -8, 1, x0, x1, top - GRASS, SNOW[0])
            p = box(out, "StartGrassBand", *X(a - 1, a), top - GRASS, top, -9, 0, SNOW[0])
            tex.put(p, inner_face(s), "w06_grassside")
            tex.put(p, "Front", "w06_grassside")
            tex.put(p, "Top", "w06_grasstop")
    return out


def build_farm(ids=None):
    farm = Farm(ids)
    root = farm.build()
    return root, canyon_entrance(farm.tex, random.Random(5)), farm


def spawn_position():
    """where the SpawnLocation stands; the installer line in README.md moves the inserted model by it"""
    return SPAWN[0], G + 0.2, SPAWN[1]


if __name__ == "__main__":
    from rbx import iter_parts
    root, wall, farm = build_farm()
    for f in root.children:
        print(f.name, len(iter_parts(f)))
    print("wall", len(iter_parts(wall)), "all", len(iter_parts(root)))
