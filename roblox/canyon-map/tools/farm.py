"""The spawn area in front of world 1 (z < 0): an open snowy lawn between high walls with six pens, pull-up bars and three glowing shops.

Players appear at z = -168 and look toward +Z: pens on both sides, the shops and the red line ahead, then the canyon.
Looking toward +Z, the player's left hand is +X and the right hand is -X.

  z -308..-120  pens, x = 56..150 on both sides, entrances open to the middle
  z -108..-90   six pull-up bars (folder Gym), three on each side of the way to the canyon
  z -113        a round yellow pad in front of every bar: who stands on it buys the bar; the sign with the price is behind the bar
  z -133        stand "update in 00:00:00" (folder UpdateStand), on the right of the way
  z  -84..-30   shops of ropes and baits and leader boards on the left, the selling stall on the right
  z  -34        red line: the end of the safe zone
  z  -13        sign over the edge
  z  -12..0     the edge: yellow and orange tiles; the ropes are thrown from here into all worlds (Config.Edge)
  z    0        cliff, 16 studs down to world 1, and an invisible wall: nobody walks into the worlds
Everything lies in CanyonMap/00_FarmSpawn, so ApplyTextures works here too (textures of worlds 1, 2 and 6).
Falling snow is made on the client: game/WinterClient.client.lua.
The stalls are Shops/RopeShop, BaitShop, SellPets; the shop scripts look for the part Zone in each of them.
"""
import math
import random
from xml.sax.saxutils import escape

import farm_models as F
import spawn_models as S
import winter_models as W
from kit import M, PI, dk, lt
from rbx import RX, RY, RZ, T, Node, part
from terrain import (BASE_BOTTOM, BLOCK, EDGE_X, FIRST_FLOOR, GRASS, LEDGE_TOP, LEDGE_X1, PATH_HALF, PLATEAU_TOP, TexRef, add_drips, box,
                     inner_face, outer_face)
from themes import WORLDS

G = 0.0                       # the lawn; the floor of world 1 is lower, see FIRST_FLOOR
EDGE_ROWS = 3                 # rows of tiles at the cliff, which is at z = 0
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


GYM_Z = -99
PAD_Z = GYM_Z - 14             # pads where the bars are bought, also in game/Config.lua (Config.BarPad)
PAD_R = 4.4
# name, price and strength for one pull-up, color; the numbers are in game/Config.lua (Config.Bars), the models in spawn_models.py
BARS = (
    ("Деревянный турник", "$50", "+2 силы", (112, 201, 92)),
    ("Железный турник", "$1.2K", "+10 силы", (240, 92, 80)),
    ("Ледяной турник", "$25K", "+70 силы", (60, 130, 230)),
    ("Лавовый турник", "$250K", "+500 силы", (255, 176, 60)),
    ("Кристальный турник", "$2.5M", "+3.5K силы", (255, 130, 230)),
    ("Драконий турник", "$25M", "+25K силы", (255, 204, 72)),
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
        for name, x0, x1, z0, z1 in (("Lawn", -RIM_X, RIM_X, RIM_Z, -8), ("LawnEdge", -PATH_HALF, PATH_HALF, -8, 0)):
            p = box(self.ground, name, x0, x1, G - 8, G, z0, z1, SNOW[0])
            self.tex.put(p, "Top", "w06_grasstop")
        for x0, x1, z0, z1 in ((-EDGE_X, EDGE_X, SOUTH, -8), (-PATH_HALF, PATH_HALF, -8, 0)):
            box(self.ground, "Bedrock", x0, x1, BASE_BOTTOM, G - 8, z0, z1, DIRT[1])
        self.build_edge()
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

    def build_edge(self):
        """the cliff with tiles on its edge; ropes are thrown from here"""
        z0 = -EDGE_ROWS * BLOCK
        box(self.ground, "Edge", -PATH_HALF + 0.05, PATH_HALF - 0.05, G, G + 0.14, z0 + 0.05, -0.05, (255, 214, 48), collide=False).props["studs"] = {"Top": "Studs"}
        for r in range(EDGE_ROWS):
            for i in range(21):
                if (i + r) % 2 == 0:
                    x, z = -PATH_HALF + i * BLOCK, z0 + r * BLOCK
                    box(self.ground, "EdgeTile", x, x + BLOCK, G, G + 0.18, z, z + BLOCK, (255, 160, 28), collide=False).props["studs"] = {"Top": "Studs"}
        for z in (z0 - 0.4, -0.83):
            box(self.ground, "EdgeLine", 0.025 - PATH_HALF, PATH_HALF - 0.025, G, G + 0.26, z, z + 0.8, (255, 255, 255), collide=False).props["material"] = "Neon"
        face = box(self.ground, "CliffFace", 0.05 - PATH_HALF, PATH_HALF - 0.05, FIRST_FLOOR, G - 4, 0, 0.4, DIRT[0], collide=False)
        self.tex.put(face, "Back", "w01_dirt")
        band = box(self.ground, "SnowBand", -PATH_HALF, PATH_HALF, G - 4, G, 0, 1, SNOW[0], collide=False)
        self.tex.put(band, "Back", "w06_grassside")
        self.tex.put(band, "Top", "w06_grasstop")
        add_drips(self.ground, self.tex, "w06_grassside", self.rng, "x", 0, -1, -PATH_HALF, PATH_HALF, G - 4, SNOW[0])
        self.solid(self.ground, -PATH_HALF, PATH_HALF, G, G + 80, -0.6, 0.4, "EdgeWall")
        text = part(self.ground, "EdgeText", (62, 7, 0.3), lying(0, G + 0.2, z0 - 6), (112, 206, 72), collide=False, transparency=1.0)
        write(text, "БРОСАЙ ТРОС ОТСЮДА", (255, 226, 72), (110, 66, 10))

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
    def stall(self, name, x, z, yaw, color, title, hint, body, emblem):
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
        body(m)
        S.separate(m.node, name)
        em = M(node, "Emblem", T(x, G + 26, z) * RY(yaw), STALL)
        emblem(em)
        zone = self.solid(node, x - 1, x + 1, G + 3, G + 5, z - 1, z + 1, "Zone")
        zone.props["collide"] = False
        zone.add(Node("ProximityPrompt", "Open", raw='<string name="ActionText">Открыть</string><string name="ObjectText">%s</string>'
                      '<float name="MaxActivationDistance">14</float><bool name="RequiresLineOfSight">false</bool><float name="HoldDuration">0</float>' % escape(title.capitalize())))
        floating(zone, title, lt(color, 0.3), hint, w=30, h=7.4, up=30.5)
        cx, cz = math.sin(yaw), math.cos(yaw)
        for lx, lz, sx, sy, sz in ((0, -0.4 * STALL, 17 * STALL, 5 * STALL, 7 * STALL), (0, 4.7 * STALL, 16 * STALL, 12 * STALL, 1.4 * STALL)):       # counter with the platform, back wall
            p = part(node, "Collider", (sx, sy, sz), T(x + cx * lz + cz * lx, G + sy / 2, z + cz * lz - cx * lx) * RY(yaw), (255, 255, 255), transparency=1.0)
        self.taken.append((x - RING - 2, x + RING + 2, z - RING - 2, z + RING + 2))

    @staticmethod
    def goods(m, w, x, y, z, k, rot):
        """a real model of gear.py as goods or emblem"""
        from rbx import CF
        k *= m.k
        base = T(x * m.k, y * m.k, z * m.k) * rot
        for q in w.parts:
            if min(sorted(q["size"])[1:]) * k < 0.2:
                continue                                          # tiny details are not seen from a distance
            px, py, pz = (v * k for v in q["pos"])
            cf = m.cf * base * T(px, py, pz) * CF((0, 0, 0), q["rot"])
            cls = {"Wedge": True}.get(q["shape"], False)
            part(m.node, "Goods", tuple(max(0.06, v * k) for v in q["size"]), cf, q["color"], wedge=cls, collide=False, neon=q["name"] == "Glow",
                 shape="Cylinder" if q["shape"] == "Cylinder" else None)

    def coin(self, m, x, y, z, r, rot=None, thick=0.6):
        for c, k, t in (((214, 146, 40), 1.0, thick), ((255, 206, 72), 0.8, thick * 1.35)):
            for i in range(4):
                m.b((r * 2 * k, r * 0.828 * k, t), (x, y, z), c, rot=RZ(i * PI / 4) if rot is None else rot * RZ(i * PI / 4), plain=True)

    def build_shops(self):
        import gear
        ropes, baits = gear.ropes(), gear.baits()
        side = RY(-PI / 2)                                       # flat side of a model to the player

        def put(m):
            return lambda w, x, y, z, k, rot: self.goods(m, w, x, y, z, k, rot)

        def paw(m, x, y, z, k, color):
            m.b((3.4 * k, 2.6 * k, 1.1 * k), (x, y - 0.9 * k, z), color, plain=True)
            m.b((2.4 * k, 3.4 * k, 1.0 * k), (x, y - 0.8 * k, z), color, plain=True)
            for dx, dy in ((-2.3, 0.9), (-0.85, 2.0), (0.85, 2.0), (2.3, 0.9)):
                m.b((1.25 * k, 1.6 * k, 1.1 * k), (x + dx * k, y + dy * k, z), color, plain=True)

        RED = (240, 92, 96)
        self.stall("RopeShop", 74, -62, 0.26, RED, "МАГАЗИН ТРОСОВ", "Чем крепче, тем легче ловить", lambda m: S.rope_stall(m, put(m), ropes, RED),
                   lambda m: self.goods(m, ropes[9], 0, -1.9, 0, 2.3, side))
        self.stall("BaitShop", 120, -76, 0.44, (176, 104, 240), "МАГАЗИН ПРИМАНОК", "Редкие питомцы любят вкусное", lambda m: S.bait_stall(m, put(m), baits, (176, 104, 240)),
                   lambda m: self.goods(m, baits[7], 0, -2.2, 0, 2.5, side))
        self.stall("SellPets", -74, -62, -0.26, ORANGE, "ПРОДАТЬ ПИТОМЦЕВ", "Питомцы в деньги", lambda m: S.pet_stall(m, paw, ORANGE),
                   lambda m: paw(m, 0, 0.6, 0, 1.35, (255, 214, 158)))

    # ------------------------------------------------------------ pull-up bars
    def build_gym(self):
        """Bar1..Bar3 on the left, Bar4..Bar6 on the right, easier ones closer to the way; the part Spot is where the player hangs"""
        for s in (-1, 1):                                        # one rubber floor under the three bars of a side
            a, b = sorted((s * 12.6, s * 58.4))
            for k, (d, c) in enumerate((((0.0), (255, 206, 72)), ((0.5), (52, 58, 84)))):
                p = box(self.gym, "Mat", a + d, b - d, G - 0.5, G + 0.06 + 0.04 * k, GYM_Z - 7.6 + d, GYM_Z + 7.6 - d, c, collide=False)
            for x in (27.75, 43.25):                             # rack with dumbbells between two bars
                S.rack(M(self.gym, "Rack", T(s * x, G + 0.1, GYM_Z + 5.4)))
                self.solid(self.gym, s * x - 1.9, s * x + 1.9, G, G + 3, GYM_Z + 4.6, GYM_Z + 6.2)
            self.taken.append((a - 2, b + 2, GYM_Z - 9, GYM_Z + 9))
        for i, (name, price, gain, trim) in enumerate(BARS):
            s = 1 if i < 3 else -1
            x, z = s * (20 + (i % 3) * 15.5), GYM_Z
            node = self.gym.model("Bar%d" % (i + 1))
            m = M(node, "Frame", T(x, G + 0.1, z))
            S.BAR_MODELS[i](m)
            S.separate(m.node, "Bar%d" % (i + 1))
            for sx in (-1, 1):
                self.solid(node, x + sx * 3.7 - 0.6, x + sx * 3.7 + 0.6, G, G + 10, z - 0.6, z + 0.6)
            spot = self.solid(node, x - 0.5, x + 0.5, G + 4.4, G + 6.4, z - 0.5, z + 0.5, "Spot")
            spot.props["collide"] = False
            spot.add(Node("ProximityPrompt", "Train", raw='<string name="ActionText">Тренироваться</string><string name="ObjectText">%s</string>'
                          '<float name="MaxActivationDistance">9</float><bool name="RequiresLineOfSight">false</bool><float name="HoldDuration">0</float>' % escape(name)))
            self.build_pad(node, x, z, name, price, gain, trim, i)

    def build_pad(self, node, x, z, name, price, gain, trim, i):
        """a round pad: who stands on it buys the bar; behind the bar a sign with the price. The client changes the texts and shows the mark"""
        pad, purple, yellow = node.model("Pad"), (150, 72, 232), (255, 206, 40)
        disc(pad, "Glow", x, G, PAD_Z, PAD_R + 1.0, 0.12, lt(purple, 0.35), 0.45)
        disc(pad, "Rim", x, G, PAD_Z, PAD_R + 0.45, 0.34, purple, neon=False)
        disc(pad, "RimTop", x, G, PAD_Z, PAD_R, 0.42, lt(purple, 0.3), neon=False)
        disc(pad, "Plate", x, G, PAD_Z, PAD_R - 0.35, 0.52, yellow, neon=False).props["studs"] = {"Right": "Studs"}
        self.taken.append((x - 6, x + 6, PAD_Z - 6, PAD_Z + 6))
        m = M(node, "Sign", T(x, G, z + 8.6))
        navy = (24, 32, 78)
        m.b((3.0, 0.8, 3.0), (0, 0.4, 0), F.STONE_D)
        for y in range(6):                                        # post with stripes
            m.b((1.1, 2.4, 1.1), (0, 2.0 + y * 2.4, 0), yellow if y % 2 else navy, plain=True)
        m.b((13.4, 7.4, 0.8), (0, 18.2, 0), yellow, plain=True)
        m.b((12.0, 8.4, 0.84), (0, 18.2, 0.0), yellow, plain=True)
        m.b((12.4, 6.4, 1.2), (0, 18.2, 0), navy, plain=True)
        both = ("Front", "Back")
        write(m.b((11.8, 1.9, 1.5), (0, 20.2, 0), navy, name="Name", plain=True), "%s · %s" % (name.split()[0].upper(), gain.upper()), (120, 255, 90), (8, 40, 12), both)
        write(m.b((11.8, 3.7, 1.5), (0, 17.2, 0), navy, name="Price", plain=True), price, (255, 255, 255), (10, 12, 30), both)
        for sx in (-1, 1):
            m.b((1.2, 1.2, 1.2), (sx * 6.4, 22.2, 0), trim, rot=RZ(PI / 4), neon=True)
        mark = self.solid(node, x - 0.5, x + 0.5, G + 24, G + 25, z + 8.1, z + 9.1, "Mark")      # "!": enough money for this bar
        mark.props["collide"] = False
        gui = Node("BillboardGui", "Alert", raw='<UDim2 name="Size"><XS>5</XS><XO>0</XO><YS>7</YS><YO>0</YO></UDim2><float name="LightInfluence">0</float><bool name="Enabled">false</bool>'
                   '<float name="MaxDistance">400</float><Vector3 name="StudsOffsetWorldSpace"><X>0</X><Y>3</Y><Z>0</Z></Vector3>')
        gui.add(text_label("!", (255, 48, 48), (0, 0, 0), stroke=6))
        mark.add(gui)
        if i == 0:
            mark.props["float"] = ("!", (255, 48, 48), (0, 0, 0), 5, 10.5, "", 3)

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

    def build_update(self):
        """stand with the time until the next update; ShopServer writes the texts from Config.Update"""
        x, z, yaw = -38, -133, -0.7
        node = self.root.folder("UpdateStand")
        m = M(node, "Stand", T(x, G, z) * RY(yaw))
        blue, dark, gold = (52, 92, 214), (24, 34, 84), (255, 206, 72)
        for s in (-1, 1):
            m.b((4.2, 1.2, 4.2), (s * 9.4, 0.6, 0.4), F.STONE_D)
            m.b((3.4, 0.7, 3.4), (s * 9.4, 1.5, 0.4), W.SNOW, plain=True, name="Snow")
            m.b((1.7, 17.4, 1.7), (s * 9.4, 9.9, 0.4), blue, plain=True)
            for k in range(5):                                    # stripes like on a candy cane
                m.b((1.95, 0.8, 1.95), (s * 9.4, 3.4 + k * 3.3, 0.4), (255, 255, 255), rot=RZ(0.3), plain=True)
            m.b((2.4, 0.7, 2.4), (s * 9.4, 18.9, 0.4), dark, plain=True)
            m.b((1.9, 1.9, 1.9), (s * 9.4, 20.1, 0.4), (150, 226, 255), rot=RY(PI / 4), neon=True)
        m.b((21.6, 13.4, 1.0), (0, 11.6, 0.1), dark, plain=True)
        m.b((20.8, 12.6, 1.3), (0, 11.6, 0.1), blue, plain=True)
        m.b((19.8, 11.6, 1.6), (0, 11.6, 0.1), dk(dark, 0.25), plain=True)
        for s in (-1, 1):
            for y in (5.9, 17.3):
                m.b((1.3, 1.3, 1.9), (s * 9.9, y, 0.1), gold, rot=RZ(PI / 4), plain=True)
        write(m.b((18.6, 2.6, 1.9), (0, 15.6, 0.1), blue, name="Title", plain=True), "ОБНОВЛЕНИЕ ЧЕРЕЗ", (255, 255, 255))
        m.b((17.8, 5.4, 1.8), (0, 11.2, 0.1), (8, 10, 24), plain=True)
        write(m.b((17.2, 4.8, 2.1), (0, 11.2, 0.1), (16, 20, 44), name="Time", plain=True), "00:00:00", (120, 255, 90), (6, 40, 10))
        write(m.b((18.6, 1.9, 1.9), (0, 7.2, 0.1), dk(dark, 0.1), name="Sub", plain=True), "Следи за временем!", (255, 222, 96))
        for i, (sx, w, h) in enumerate(((-7.4, 5.4, 1.0), (-2.0, 5.8, 1.5), (3.6, 5.6, 0.9), (8.0, 4.4, 1.3))):
            m.b((w, h, 2.0 + 0.1 * (i % 2)), (sx, 18.3 + h / 2, 0.1), W.SNOW, plain=True, name="Snow")
        for i in range(9):
            h = (1.6, 0.9, 2.1, 1.2)[i % 4]
            m.b((0.6, h, 0.6), (-8 + i * 2, 5.0 - h / 2, 0.1), W.ICE_L, plain=True, name="Icicle")
        S.cyl(m, 1.4, 6.6, (0, 22.6, 0.1), gold, rot=RX(PI / 2))    # a clock on the top
        S.cyl(m, 1.8, 5.4, (0, 22.6, 0.1), (250, 250, 255), rot=RX(PI / 2))
        for i in range(12):
            a = 2 * PI * i / 12
            m.b((0.3, 0.7 if i % 3 == 0 else 0.4, 2.0), (math.sin(a) * 2.1, 22.6 + math.cos(a) * 2.1, 0.1), dark, rot=RZ(-a), plain=True)
        m.b((0.42, 1.7, 2.2), (0, 23.3, 0.1), (232, 60, 60), plain=True)
        m.b((1.3, 0.42, 2.3), (0.5, 22.6, 0.1), dark, plain=True)
        for s in (-1, 1):                                         # its bells
            m.b((1.9, 1.3, 1.3), (s * 2.5, 25.8, 0.1), gold, rot=RZ(-s * 0.7), plain=True)
        for s in (-1, 1):
            cx = x + s * 9.4 * math.cos(yaw)
            cz = z - s * 9.4 * math.sin(yaw) + 0.4
            self.solid(node, cx - 1.2, cx + 1.2, G, G + 18, cz - 1.2, cz + 1.2)
        self.taken.append((x - 11, x + 11, z - 9, z + 9))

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
        write(m.b((49, 3.8, 3), (0, 31, 0), SOIL, name="Sub", plain=True), "МИР 1 · БРОСАЙ ТРОС С КРАЯ", (255, 255, 255))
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
            for z in (-123, -180, -237):                          # lamps along the middle of the lawn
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
        self.build_update()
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
