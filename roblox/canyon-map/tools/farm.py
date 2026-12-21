"""The farm: spawn area in front of world 1 (z < 0). Six empty pens, paths, trees, barn.

Players appear at z = -338 on a hill, look toward +Z and walk through the farm into world 1 at z = 0.
Looking toward +Z, the player's left hand is +X and the right hand is -X.

  z -364..-308  hill with the spawn plaza (top y = 8, all pens in view), stairs down to z = -276
  z -268..-212  pens 1, 2          x = 26..106 on both sides, gates open to the main path; 1, 3, 5 on the left
  z -212..-164  central square, barn on the left, vegetable garden on the right
  z -164..-108  pens 3, 4
  z  -92..-36   pens 5, 6
  z  -36..0     entrance to the canyon: the end wall of the map is open between the ledges
Everything lies in CanyonMap/00_FarmSpawn, so ApplyTextures works here too (textures of worlds 1 and 2).
"""
import math
import random
from xml.sax.saxutils import escape

import farm_models as F
from kit import M, PI, dk, lt
from rbx import RY, T, Node, part
from terrain import (BASE_BOTTOM, EDGE_X, GRASS, LEDGE_TOP, LEDGE_X1, PATH_HALF, PLATEAU_TOP, TexRef, add_drips, box,
                     inner_face, outer_face)
from themes import WORLDS, floor_colors

G = -0.5                      # grass; the paths are half a stud higher and level with the floor of world 1
HILL = 8.0
IN_X = 132                    # half-width of the farm between the green steps
SOUTH = -364
HILL_Z = -308                 # front edge of the hill
PEN_X = (26, 106)
ROWS = ((-268, -212), (-164, -108), (-92, -36))
GATE = 14                     # width of a pen entrance
FENCE = 5.0
SPAWN = (0, -338)
_, _, _, FLOOR1, DIRT, GRASS1 = WORLDS[0]
GRASS2 = WORLDS[1][5]
PEN_COLORS = ((232, 70, 66), (255, 146, 48), (255, 208, 64), (72, 190, 92), (84, 168, 250), (176, 112, 240))

UDIM_FULL = '<UDim2 name="Size"><XS>1</XS><XO>0</XO><YS>1</YS><YO>0</YO></UDim2>'


def c3(name, c):
    return '<Color3 name="%s"><R>%.4f</R><G>%.4f</G><B>%.4f</B></Color3>' % ((name,) + tuple(v / 255 for v in c))


def write(p, text, color=(255, 255, 255), ink=(60, 38, 28), faces=("Front",)):
    """text on faces of a board"""
    p.props["text"] = {f: (text, color, ink) for f in faces}
    for f in faces:
        gui = Node("SurfaceGui", "Text" + f, raw='<token name="Face">%d</token><token name="SizingMode">1</token><float name="PixelsPerStud">40</float>'
                   '<float name="LightInfluence">0</float><float name="MaxDistance">400</float>' % {"Front": 5, "Back": 2}[f])
        label = Node("TextLabel", "Label", raw='<string name="Text">%s</string><bool name="TextScaled">true</bool><float name="BackgroundTransparency">1</float>'
                     '<Font name="FontFace"><Family><url>rbxasset://fonts/families/GothamSSm.json</url></Family><Weight>900</Weight><Style>Normal</Style></Font>'
                     % escape(text) + UDIM_FULL + c3("TextColor3", color))
        label.add(Node("UIStroke", "Ink", raw='<float name="Thickness">4</float>' + c3("Color", ink)))
        gui.add(label)
        p.add(gui)


class Farm:
    def __init__(self, ids=None):
        self.tex = TexRef(ids)
        self.rng = random.Random(11)
        self.root = Node("Folder", "00_FarmSpawn")
        self.ground = self.root.folder("Terrain")
        self.paths = self.root.folder("Paths")
        self.pens = self.root.folder("Pens")
        self.deco = self.root.folder("Decorations")
        self.spawn = self.root.folder("Spawn")
        self.path_rects = []               # x0, x1, z0, z1
        self.taken = []                    # rectangles of placed things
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
        for x0, x1, z0, z1 in self.path_rects + self.taken:
            if x0 - r < x < x1 + r and z0 - r < z < z1 + r:
                return False
        return True

    def path(self, name, x0, x1, z0, z1, y=0.0, field=1, thick=1.5):
        p = box(self.paths, name, x0, x1, y - thick, y, z0, z1, floor_colors(1, field)[0])
        self.tex.put(p, "Top", "w01_floor%d" % field)
        self.path_rects.append((x0, x1, z0, z1))
        return p

    # ------------------------------------------------------------ ground and green steps around
    def step(self, name, x0, x1, z0, z1, top, faces):
        """block of earth with a grass cap; faces: visible sides 'L', 'R', 'S' (south side, +Z face), 'outer' sides"""
        cap = 4
        d = box(self.ground, name + "Dirt", x0, x1, -8.5, top - cap, z0, z1, DIRT[0])
        g = box(self.ground, name + "Grass", x0, x1, top - cap, top, z0, z1, GRASS1[0])
        self.tex.put(g, "Top", "w01_grasstop")
        for f in faces:
            self.tex.put(d, f, "w01_dirt")
            self.tex.put(g, f, "w01_grassside")
        return d, g

    def fringe(self, axis, face, out, a0, a1, top):
        """1-stud grass band and drips over a wall"""
        lo, hi = (face - 1, face) if out > 0 else (face, face + 1)
        if axis == "z":
            p = box(self.ground, "GrassBand", lo, hi, top - 4, top, a0, a1, GRASS1[0])
            f = "Left" if out > 0 else "Right"
        else:
            p = box(self.ground, "GrassBand", a0, a1, top - 4, top, lo, hi, GRASS1[0])
            f = "Front" if out > 0 else "Back"
        self.tex.put(p, f, "w01_grassside")
        self.tex.put(p, "Top", "w01_grasstop")
        add_drips(self.ground, self.tex, "w01_grassside", self.rng, axis, face, out, a0, a1, top - 4, GRASS1[0])

    def build_ground(self):
        p = box(self.ground, "FarmGrass", -IN_X, IN_X, G - 8, G, SOUTH, -8, GRASS1[0])
        self.tex.put(p, "Top", "w01_grasstop")
        box(self.ground, "Bedrock", -EDGE_X, EDGE_X, BASE_BOTTOM, G - 8, -412, -8, DIRT[1])
        for s in (-1, 1):
            def X(a, b):
                return (a, b) if s > 0 else (-b, -a)
            self.step("Low" + ("R" if s > 0 else "L"), *X(IN_X, 152), SOUTH, -8, 12, (inner_face(s),))
            self.step("High" + ("R" if s > 0 else "L"), *X(152, EDGE_X), -384, -8, 24, (inner_face(s), outer_face(s)))
            self.fringe("z", s * IN_X, s, SOUTH, -8, 12)
            self.fringe("z", s * 152, s, -384, -8, 24)
        self.step("LowS", -152, 152, -384, SOUTH, 12, ("Back",))
        self.step("HighS", -EDGE_X, EDGE_X, -412, -384, 24, ("Back", "Front", "Left", "Right"))
        self.fringe("x", SOUTH, -1, -IN_X, IN_X, 12)
        self.fringe("x", -384, -1, -152, 152, 24)
        # spawn hill
        d = box(self.ground, "HillDirt", -47.9, 47.9, G - 1, HILL - 1.5, SOUTH, HILL_Z, DIRT[0])
        g = box(self.ground, "HillGrass", -48, 48, HILL - 1.5, HILL - 0.5, SOUTH, HILL_Z, GRASS1[0])
        self.tex.put(g, "Top", "w01_grasstop")
        for f in ("Left", "Right", "Back"):
            self.tex.put(d, f, "w01_dirt")
        for f, x0, x1, z0, z1 in (("Left", -49, -48, SOUTH, HILL_Z), ("Right", 48, 49, SOUTH, HILL_Z), ("Back", -49, -14, HILL_Z, HILL_Z + 1), ("Back", 14, 49, HILL_Z, HILL_Z + 1)):
            b = box(self.ground, "HillBand", x0, x1, HILL - 2, HILL - 0.5, z0, z1, GRASS1[0])
            self.tex.put(b, f, "w01_grassside")
            self.tex.put(b, "Top", "w01_grasstop")

    # ------------------------------------------------------------ paths
    def build_paths(self):
        self.path("SpawnPlaza", -24, 24, -356, -316, HILL)
        self.path("SpawnPath", -12, 12, -316, HILL_Z + 0.1, HILL)
        steps = int(HILL)                                      # steps down, 1 stud each, 4 studs deep
        for i in range(steps - 1):
            top = HILL - 1 - i
            z = HILL_Z + i * 4
            p = self.path("Stair%d" % (i + 1), -12, 12, z, z + 4, top, 2 if i % 2 == 0 else 1, top + 1.5)
            self.tex.put(p, "Back", "w01_floor2")
        for s in (-1, 1):                                      # cheeks of the stairs
            for i in range(4):
                p = box(self.paths, "StairCheek", s * 13.25 - 1.25, s * 13.25 + 1.25, G, HILL - 0.4 - 2 * i, HILL_Z + i * 8, HILL_Z + i * 8 + 8, F.STONE)
                p.props["studs"] = {"Top": "Studs"}
                self.path_rects.append((s * 13.25 - 1.25, s * 13.25 + 1.25, HILL_Z, -276))
        self.path("MainPath1", -12, 12, -280, -208)
        self.path("CentralSquare", -32, 32, -208, -168)
        self.path("MainPath2", -12, 12, -168, -28)
        self.path("CanyonPath1", -28, 28, -28, -16)
        self.path("CanyonPath2", -PATH_HALF, PATH_HALF, -16, 0, thick=8)
        for s, name in ((-1, "GardenPath"), (1, "BarnPath")):
            a, b = sorted((s * 32, s * 104))
            self.path(name, a, b, -194, -182, field=2)
        for i, (z0, z1) in enumerate(ROWS):                    # short paths to the pen gates
            mid = (z0 + z1) / 2
            for s in (-1, 1):
                a, b = sorted((s * 12, s * (PEN_X[0] + 1)))
                self.path("PenPath%d" % (i * 2 + (1 if s > 0 else 2)), a, b, mid - 6, mid + 6, field=2)
        # uneven blocky edges of the main path
        for z0, z1 in ((-272, -212), (-164, -32)):
            for s in (-1, 1):
                z = z0
                while z < z1 - 8:
                    n = self.rng.choice((4, 8, 8, 12))
                    mids = [(a + b) / 2 for a, b in ROWS]
                    if z + n <= z1 and all(z + n < m - 6 or z > m + 6 for m in mids) and self.rng.random() < 0.6:
                        a, b = sorted((s * 12, s * 14))
                        p = self.path("PathEdge", a, b, z, z + n, -0.1, 2)
                    z += n + self.rng.choice((4, 4, 8))
        # stepping stones through the lane between the pens of rows 2 and 3 to the outer meadow
        for s in (-1, 1):
            for i in range(11):
                x = s * (18 + i * 9)
                z = -100 + (1.2 if i % 2 else -1.2)
                w = 5 if i % 3 else 6
                p = box(self.paths, "SteppingStone", x - w / 2, x + w / 2, G - 0.5, G + 0.25, z - 2.5, z + 2.5, lt(F.STONE, 0.12 * (i % 2)))
                p.props["studs"]["Top"] = "Studs"
        self.path_rects.append((-114, 114, -104, -96))
        # inlay of the central square: an eight-pointed star, flat and without collision
        m = M(self.paths, "Inlay", T(0, 0, -188))
        for i in range(4):
            m.b((26, 0.16, 10.77), (0, 0.0, 0), (222, 172, 104), rot=RY(i * PI / 4), plain=True)
            m.b((23, 0.24, 9.5), (0, 0.0, 0), F.CREAM, rot=RY(i * PI / 4), plain=True)
        for i in range(2):
            m.b((13, 0.34 + 0.1 * i, 13), (0, 0.0, 0), (255, 186, 74) if i else (255, 206, 92), rot=RY(i * PI / 4), plain=True)
        m.b((6, 0.56, 6), (0, 0.0, 0), F.LEAF, plain=True)

    # ------------------------------------------------------------ pens
    def fence(self, m, a, b, accent, skip_first=False, skip_last=False):
        """a, b: (x, z) ends along one axis. Posts, two long rails, a picket in every bay, one collider."""
        (x0, z0), (x1, z1) = a, b
        along_x = abs(x1 - x0) > abs(z1 - z0)
        length = abs(x1 - x0) + abs(z1 - z0)
        n = max(1, round(length / 8))
        dx, dz = (x1 - x0) / n, (z1 - z0) / n
        for i in range(n + 1):
            if (i == 0 and skip_first) or (i == n and skip_last):
                continue
            x, z = x0 + dx * i, z0 + dz * i
            m.b((1.5, FENCE + 0.6, 1.5), (x, (FENCE + 0.6) / 2, z), F.WOOD_D, name="Post", plain=True)
            m.b((1.9, 0.5, 1.9), (x, FENCE + 0.8, z), accent, name="PostCap", plain=True)
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        for y in (1.6, 3.9):
            m.b((length, 1.1, 0.6) if along_x else (0.6, 1.1, length), (cx, y, cz), F.WOOD, name="Rail", plain=True)
        for i in range(n):
            x, z = x0 + dx * (i + 0.5), z0 + dz * (i + 0.5)
            m.b((1.6, 4.4, 0.8) if along_x else (0.8, 4.4, 1.6), (x, 2.5, z), F.WOOD_L, name="Picket", plain=True)
        t = 0.75
        self.solid(m.node, min(x0, x1) - t, max(x0, x1) + t, G, G + FENCE + 0.6, min(z0, z1) - t, max(z0, z1) + t, "FenceCollider")

    def gate_leaf(self, m, x, z, angle, s, accent):
        """open leaf, hinged at (x, z), 6 long"""
        r = RY(angle)

        def b(size, along, y, color):
            o = r.point((0, 0, along))
            m.b(size, (x + o[0], y, z + o[2]), color, rot=r, name="GateLeaf", plain=True)
        for along in (0.6, 5.8):
            b((0.8, 4.4, 0.8), along, 2.7, F.WOOD_D)
        for y in (1.2, 2.7, 4.2):
            b((0.5, 0.9, 5.2), 3.2, y, F.WOOD_L)
        b((0.7, 1.4, 1.4), 3.2, 2.7, accent)

    def build_pens(self):
        number = 0
        for z0, z1 in ROWS:
            for s in (1, -1):
                number += 1
                accent = PEN_COLORS[number - 1]
                near, far = s * PEN_X[0], s * PEN_X[1]
                mid = (z0 + z1) / 2
                m = M(self.pens, "Pen%d" % number, T(0, G, 0))
                xa, xb = sorted((near, far))
                floor = box(m.node, "Floor", xa, xb, G - 1, G + 0.1, z0, z1, GRASS2[0])
                self.tex.put(floor, "Top", "w02_grasstop")
                area = self.solid(m.node, xa + 8.5, xb - 8.5, G + 0.1, G + 8.1, z0 + 8, z1 - 8, "Area")
                area.props["collide"] = False
                # fence: back, two sides, front with an opening
                self.fence(m, (far, z0), (far, z1), accent)
                self.fence(m, (near, z0), (far, z0), accent, skip_last=True)
                self.fence(m, (near, z1), (far, z1), accent, skip_last=True)
                self.fence(m, (near, z0), (near, mid - GATE / 2), accent, skip_first=True, skip_last=True)
                self.fence(m, (near, mid + GATE / 2), (near, z1), accent, skip_first=True, skip_last=True)
                # gate posts, beam with a little roof, number
                for d in (-1, 1):
                    z = mid + d * GATE / 2
                    m.b((2.4, 12, 2.4), (near, 6, z), F.WOOD_D, name="GatePost", plain=True)
                    m.b((3.2, 1.4, 3.2), (near, 0.7, z), F.STONE, name="GatePost", plain=True)
                    m.b((3, 0.8, 3), (near, 12.2, z), accent, name="GatePost", plain=True)
                    self.solid(m.node, near - 1.2, near + 1.2, G, G + 12, z - 1.2, z + 1.2, "PostCollider")
                    self.gate_leaf(m, near + s * 1.2, z - d * 0.6, math.atan2(s * 1.0, d * 0.28), s, accent)
                m.b((1.6, 1.6, GATE + 4), (near, 10.6, mid), F.WOOD, name="GateBeam", plain=True)
                sm = M(m.node, "Sign", T(near, G, mid) * RY(s * PI / 2))
                sm.b((11, 4.6, 0.8), (0, 13.6, 0), F.WOOD_D, name="Frame", plain=True)
                board = sm.b((10, 3.6, 1.2), (0, 13.6, 0), accent, name="Board", plain=True)
                write(board, "ЗАГОН %d" % number, faces=("Front", "Back"))
                sm.b((12.4, 0.8, 2.4), (0, 16.3, 0), F.WOOD_L, name="Roof", plain=True)
                # small things only along the back fence and in its corners
                tm = M(m.node, "Trough", T(far - s * 3.6, G + 0.1, mid) * RY(PI / 2))
                F.trough(tm, number % 2 == 1)
                corner = M(m.node, "Corner", T(far - s * 5, G + 0.1, z0 + 5) * RY((0.2 if number % 2 else PI / 2)), 0.9)
                (F.hay_one if number % 2 else lambda q: F.crate(q, 0, 0, F.ORANGE))(corner)
                for i in range(7):                             # tufts close to the fence
                    along = self.rng.uniform(8, 70)
                    side = self.rng.choice((z0 + 2.4, z1 - 2.4))
                    q = M(m.node, "Tuft%d" % (i + 1), T(near + s * along, G + 0.1, side) * RY(self.rng.uniform(0, 6)))
                    F.tuft(q)
                self.taken.append((xa - 2, xb + 2, z0 - 2, z1 + 2))

    # ------------------------------------------------------------ signs
    def arch(self):
        """main entrance"""
        m = M(self.deco, "MainEntrance", T(0, G, -271))
        self.taken.append((-22, 22, -276, -266))
        for s in (-1, 1):
            m.b((6, 3, 6), (s * 17, 1.5, 0), F.STONE)
            m.b((3.4, 20, 3.4), (s * 17, 12, 0), F.WOOD_D)
            m.b((5, 1.2, 5), (s * 17, 21.8, 0), F.RED)
            self.solid(m.node, s * 17 - 3, s * 17 + 3, G, G + 20, -274, -268)
            for i, c in enumerate((F.PINK, F.YELLOW, F.WHITE)):
                m.b((1.6, 1.6, 1.6), (s * 17 + (i - 1) * 1.8, 3.6, -2.4), c, plain=True)
            lm = M(m.node, "Lantern", T(s * 12.6, G + 12.6, -271))
            lm.b((0.3, 2, 0.3), (0, 3.9, 0), (66, 58, 72), plain=True)
            F.lantern(lm, 0)
        m.b((40, 2.4, 2.4), (0, 18.4, 0), F.WOOD)
        m.b((26, 9, 1.4), (0, 23.6, 0), F.WOOD_D)
        board = m.b((24, 7, 2), (0, 23.6, 0), (92, 190, 74), name="Board", plain=True)
        write(board, "ФЕРМА", faces=("Front", "Back"))
        m.roof(30, 5, 3, 28.1, F.RED)
        for i in range(9):
            x = -16 + i * 4
            m.b((3.4, 1.8, 3), (x, 19.8, 0), F.LEAF if i % 2 else F.LEAF_L, plain=True)
            if abs(x) > 12 or i % 2:
                m.b((1.3, 1.3, 1.3), (x, 20.2, -1.8), (F.PINK, F.YELLOW, F.WHITE)[i % 3], plain=True)

    def pointer(self, x, z, boards, name="Signpost"):
        """post with boards; boards: (text, color)"""
        h = 4 + 2.6 * len(boards)
        m = self.put(name, lambda q: (q.b((1.1, h, 1.1), (0, h / 2, 0.8), F.WOOD_D, plain=True), q.b((2.4, 0.8, 2.4), (0, 0.4, 0.8), F.STONE_D, plain=True),
                                      q.b((1.6, 0.6, 1.6), (0, h + 0.2, 0.8), F.YELLOW, plain=True)), x, z, size=(3, 3))
        for i, (text, color) in enumerate(boards):
            y = h - 1.6 - i * 2.6
            m.b((8.4, 2.3, 0.6), (0, y, 0), F.WOOD_D, plain=True)
            write(m.b((7.9, 1.8, 0.9), (0, y, 0), color, name="Board", plain=True), text)

    # ------------------------------------------------------------ decorations
    def build_deco(self):
        r = self.rng
        self.arch()
        # spawn pad
        m = M(self.spawn, "Pad", T(SPAWN[0], HILL, SPAWN[1]))
        for i in range(4):
            m.b((22, 0.3, 9.11), (0, 0, 0), (222, 172, 104), rot=RY(i * PI / 4), plain=True)
            m.b((19, 0.5, 7.87), (0, 0, 0), (112, 206, 72), rot=RY(i * PI / 4), plain=True)
            m.b((15, 0.7, 6.21), (0, 0, 0), (255, 206, 92), rot=RY(i * PI / 4), plain=True)
        part(self.spawn, "SpawnLocation", (9, 0.6, 9), T(SPAWN[0], HILL + 0.2, SPAWN[1]) * RY(PI), (255, 250, 232), cls="SpawnLocation", studs={"Top": "Studs"})
        # hill: benches, lamps, flowers, a board behind the player, flags
        for s in (-1, 1):
            self.put("FlowerBed", F.flower_bed, s * 32, -354, PI / 2, y=HILL - 0.5, size=(4, 11))
            self.put("Bench", F.bench, s * 21, -346, s * PI / 2, y=HILL, size=(4, 9))
            for z in (-353, -319):
                self.put("Lamp", F.lamp, s * 21, z, y=HILL, size=(4, 4), solid=(2.4, 8, 2.4))
            self.put("BlossomTree" if s > 0 else "AppleTree", F.blossom if s > 0 else F.apple, s * 39, -333, r.uniform(0, 6), 0.95, HILL - 0.5, (16, 16), (3, 9, 3))
            self.put("FlowerBush", F.flower_bush, s * 32, -312, y=HILL - 0.5, size=(7, 5))
            self.put("Bush", F.bush if s > 0 else F.berry_bush, s * 42, -358, 0.4 * s, y=HILL - 0.5, size=(9, 9))
        F.flag_line(M(self.deco, "FlagsHill", T(0, HILL + 12, -353)), 42, sag=1.4)
        m = self.put("WelcomeBoard", lambda q: None, 0, -359, y=HILL - 0.5, size=(26, 5))
        for s in (-1, 1):
            m.b((1.6, 11, 1.6), (s * 11, 5.5, 0), F.WOOD_D, plain=True)
            m.b((2.2, 0.7, 2.2), (s * 11, 11.2, 0), F.YELLOW, plain=True)
        m.b((21, 6.4, 0.8), (0, 7, 0), F.WOOD_D, plain=True)
        write(m.b((19.6, 5, 1.3), (0, 7, 0), (92, 190, 74), name="Board", plain=True), "ДОБРО ПОЖАЛОВАТЬ!", faces=("Back",))
        # low meadow beside the hill
        for s in (-1, 1):
            self.put("HayStack", F.hay_stack, s * 70, -312, 0.3 * s, size=(18, 14), solid=(11, 6, 7))
            self.put("Oak" if s > 0 else "Blossom", F.oak if s > 0 else F.blossom, s * 112, -340, 1.0, 1.15, size=(25, 25), solid=(3, 9, 3))
            self.put("Poplar", F.poplar, s * 92, -352, 0, 1.1, size=(11, 11), solid=(3, 9, 3))
            self.put("Poplar", F.poplar, s * 78, -355, 0, 0.95, size=(10, 10), solid=(3, 9, 3))
            self.put("Pine", F.pine, s * 121, -290, 0, 1.0, size=(13, 13), solid=(3, 9, 3))
            self.put("Rocks", F.rocks, s * 58, -334, 0.6, 1.2, size=(8, 8))
        self.put("Cart", F.cart, 94, -298, -0.9, size=(16, 16), solid=(8, 6, 8))
        self.put("Crates", F.crates, -94, -302, 0.2, size=(13, 14), solid=(8, 3, 7))
        self.put("Stump", F.stump, -60, -280, size=(6, 6))
        self.put("Sunflowers", F.sunflower, 54, -282, size=(6, 4))
        # central square
        for s in (-1, 1):
            for z in (-206, -170):
                self.put("Lamp", F.lamp, s * 30, z, size=(4, 4), solid=(2.4, 8, 2.4))
            fm = M(self.deco, "FlagsSquare%s" % ("N" if s > 0 else "S"), T(0, 11.8, -188 + s * 18))
            F.flag_line(fm, 60, sag=1.2)
            self.put("Bench", F.bench, s * 22, -171, 0, size=(9, 3))
            self.put("FlowerBed", F.flower_bed, s * 22, -205.6, 0, size=(10, 4))
        self.put("Barn", F.barn, 118, -188, PI / 2, size=(26, 36), solid=(21, 24, 29))
        self.put("Silo", F.silo, 119, -160, size=(12, 12), solid=(10, 24, 10))
        self.put("HayStack", F.hay_stack, 90, -203.5, 0, 0.8, size=(14, 9), solid=(9, 5, 6))
        self.put("Barrels", F.barrels, 84, -174, 0.1, size=(8, 5), solid=(7, 4, 4))
        self.put("Crates", F.crates, 98, -173, PI, 0.9, size=(8, 7), solid=(7, 3, 6))
        self.put("Garden", F.garden, -118, -188, PI / 2, size=(26, 24), solid=(23, 1.4, 20))
        self.put("WaterTower", F.water_tower, -119, -159, size=(14, 14), solid=(9, 26, 9))
        self.put("Well", F.well, -66, -203, size=(11, 10), solid=(8, 9, 8))
        self.put("Barrels", F.barrels, -90, -173.5, 0.2, size=(8, 5), solid=(7, 4, 4))
        self.put("Sunflowers", F.sunflower, -102, -204, size=(6, 4))
        self.put("Sunflowers", F.sunflower, -108, -205, 0.3, size=(6, 4))
        self.put("Stump", F.stump, 52, -172.5, size=(6, 6))
        # pointers along the main path
        for i, (z0, z1) in enumerate(ROWS):
            a, b = i * 2 + 1, i * 2 + 2
            z = (z0 + z1) / 2 - 12
            self.pointer(18.5, z, [("← ЗАГОН %d" % a, PEN_COLORS[a - 1])])
            self.pointer(-18.5, z, [("ЗАГОН %d →" % b, PEN_COLORS[b - 1])])
        # lamps along the main path
        for z in (-225, -121, -49):        # behind the gates, so that they do not hide the pointers
            for s in (-1, 1):
                self.put("Lamp", F.lamp, s * 19, z, size=(4, 4), solid=(2.4, 8, 2.4))
        # entrance to the canyon
        for s in (-1, 1):
            self.put("Pine", F.pine, s * 63, -21, 0, 1.25, size=(18, 18), solid=(3, 9, 3))
            self.put("Bush", F.bush, s * 46.5, -25.5, 0, 1.0, size=(9, 8))
            self.put("RockTall", F.rock_tall, s * 48.5, -13.5, 0.4, 1.3, size=(8, 7))
            self.put("FlowerBed", F.flower_bed, s * 36, -21, 0, size=(11, 4))
            self.put("AppleTree", F.apple, s * 94, -21, 0.7, 0.95, size=(24, 24), solid=(3, 9, 3))
        self.pointer(-18.5, -32, [("↑ МИР 1", (92, 190, 74)), ("СОЛНЕЧНЫЙ ЛУГ", (255, 176, 56))], "WorldSign")
        # outer meadow behind the pens
        kinds = (("AppleTree", F.apple), ("Oak", F.oak), ("Poplar", F.poplar), ("BlossomTree", F.blossom), ("Pine", F.pine))
        k = 0
        for s in (-1, 1):
            for z in (-262, -240, -218, -132, -108, -84, -60, -38):
                x = s * r.uniform(118.5, 121)
                name, fn = kinds[(k + (s > 0) * 2) % len(kinds)]
                k += 1
                size = 0.9 if fn in (F.apple, F.oak, F.blossom) else 1.05
                if self.free(x, z, 7):
                    self.put(name, fn, x, z, r.uniform(0, 6), size, size=(23, 23), solid=(3, 9, 3))
        # trees and bushes on the green steps
        for s in (-1, 1):
            for i in range(11):
                z = -356 + i * 33 + r.uniform(-4, 4)
                name, fn = kinds[(i * 2 + (s > 0)) % len(kinds)]
                self.put(name, fn, s * r.uniform(163, 167), z, r.uniform(0, 6), r.uniform(1.0, 1.25), 24)
                name, fn = (("Bush", F.bush), ("Rocks", F.rocks), ("BerryBush", F.berry_bush), ("FlowerBush", F.flower_bush))[(i + (s > 0)) % 4]
                self.put(name, fn, s * r.uniform(140, 145), z + 14, r.uniform(0, 6), 1.15, 12)
        for i in range(10):
            x = -146 + i * 32.4 + r.uniform(-4, 4)
            name, fn = kinds[(i * 3) % len(kinds)]
            self.put(name, fn, x, r.uniform(-400, -396), r.uniform(0, 6), r.uniform(1.0, 1.25), 24)
            name, fn = (("Bush", F.bush), ("BerryBush", F.berry_bush), ("RockTall", F.rock_tall))[i % 3]
            if i < 9:
                self.put(name, fn, x + 15, -374, r.uniform(0, 6), 1.15, 12)
        # flowers and grass on the free meadow
        palettes = ((F.PINK, F.WHITE), (F.YELLOW, F.ORANGE), (F.VIOLET, F.PINK), (F.RED, F.YELLOW), (F.BLUE, F.WHITE))
        placed = tries = 0
        while placed < 170 and tries < 6000:
            tries += 1
            x, z = r.uniform(-129, 129), r.uniform(-361, -12)
            if abs(x) < 52 and z < -304:                      # the hill has its own beds
                continue
            if not self.free(x, z, 2.6):
                continue
            placed += 1
            if placed % 5 < 2:
                self.put("Flowers", F.flowers(palettes[placed % len(palettes)]), x, z, r.uniform(0, 6), r.uniform(0.9, 1.15), size=(5.6, 5.6))
            else:
                self.put("Tuft", F.tuft, x, z, r.uniform(0, 6), r.uniform(0.9, 1.3), size=(2, 2))

    def build(self):
        self.build_ground()
        self.build_paths()
        self.build_pens()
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
            g = box(out, "Start%sGrass" % name, x0, x1, top - GRASS, top, -8, 0, GRASS1[0])
            for f in ("Front", inner_face(s)) + ((outer_face(s),) if name == "Plateau" else ()):
                tex.put(d, f, t + "dirt")
                tex.put(g, f, t + "grassside")
            tex.put(g, "Top", t + "grasstop")
            p = box(out, "StartGrassBand", x0, x1, top - GRASS, top, -9, -8, GRASS1[0])
            tex.put(p, "Front", t + "grassside")
            tex.put(p, "Top", t + "grasstop")
            add_drips(out, tex, t + "grassside", rng, "x", -8, 1, x0, x1, top - GRASS, GRASS1[0])
            p = box(out, "StartGrassBand", *X(a - 1, a), top - GRASS, top, -9, 0, GRASS1[0])
            tex.put(p, inner_face(s), t + "grassside")
            tex.put(p, "Front", t + "grassside")
            tex.put(p, "Top", t + "grasstop")
    return out


def build_farm(ids=None):
    farm = Farm(ids)
    root = farm.build()
    return root, canyon_entrance(farm.tex, random.Random(5)), farm


if __name__ == "__main__":
    from rbx import iter_parts
    root, wall, farm = build_farm()
    for f in root.children:
        print(f.name, len(iter_parts(f)))
    print("wall", len(iter_parts(wall)), "all", len(iter_parts(root)))
